# Database architecture

This page explains how the database is organised and why. For columns, see the [data dictionary](../DATA_DICTIONARY.md). For diagrams, see [entity relationships](entity_relationships.md).

## Schemas

| Schema | Holds | Why it is separate |
| --- | --- | --- |
| `vl` | The course data, views and functions | Valid rows only. Every report reads from here |
| `vl_staging` | Import rows with deliberate faults | It has no foreign keys, so bad references can be loaded and found. Nothing is copied into `vl` |
| `vl_practice` | A small part-paid settlement | Day 20 needs part payments, but the real settlement tables must start empty |
| `vl_lab` | One large table for Day 17 | Created and dropped by the Day 17 script. It is not part of the install |

No extensions are needed.

## Install order

| Files | Content | Why in this place |
| --- | --- | --- |
| `00` | The database, with fixed `en-GB` sort rules | Creating a database cannot be part of a transaction |
| `01`–`04` | Schemas, tables, rules, indexes | Rules exist before any data, so bad data cannot load |
| `05`, `06` | Seeded facts | Match data needs clubs and contracts first |
| `07` | Views and functions | They read the tables |
| `08` | Payroll, broadcast shares and venue hire | Calculated in SQL from the facts and views |
| `09` | Staging, practice and control totals | Kept apart from the main data |

Each file from `01` to `09` is one transaction, so a failure leaves nothing half loaded. The resets are in `maintenance/`, so they cannot be run by mistake as an install step.

## Facts are stored once and reports are views

A common design posts every amount into one movement table. That creates a second copy, which can be posted twice or fall out of date. Here the reports read the source tables through views:

```mermaid
flowchart LR
    A[Agreements, tickets, club income] --> I[v_income_recognised]
    B[Costs, payroll, official fees] --> E[v_expense_recognised]
    T[Transfers and approved prizes] --> I
    T --> E
    I --> M[v_finance_movement]
    E --> M
    M --> R[Club and organiser reports]
```

`v_finance_movement` has one row per recognised event, with its owner, category, period and source key. You can trace any total back to the rows behind it. Cash has its own view, `v_cash_movement`, because it moves on different dates.

The cost is speed. A view recalculates each time, which is acceptable at this size. A larger system might store the result and would then need a control to prove that it is current.

`movement_class` separates three kinds of event:

| Class | Example | Counts in |
| --- | --- | --- |
| `external` | Sponsorship, wages | Operating result and the consolidated view |
| `operating_transfer` | Final venue hire | Operating result, but not the consolidated view |
| `distribution` | Broadcast shares, prizes | Post-distribution result only |

## How reconciliation is proved

| Proof | What it tests |
| --- | --- |
| 1. Totals match | The total for each source in `v_finance_movement` matches a direct sum of that source table |
| 2. No repeats | Direction, source table and source key are unique together |
| 3. One source per category | Every movement comes from the one table its category allows. A rule on `expense` also refuses payroll, official fees and transfers |
| 4. Independent totals | Totals calculated in Python match PostgreSQL's own, to the penny |

`integrity_check()` runs all four. The fourth matters most, because the two calculations share no code.

The other check functions are:

| Function | What it does |
| --- | --- |
| `scenario_check()` | Confirms that the planted cases lessons rely on are present |
| `negative_control()` | Tries fifteen invalid changes and passes only if each is refused with the expected error |
| `settlement_control()` | Runs a whole settlement with its refusals and a retry, then undoes it |

## Looking back in time

| Function | Returns |
| --- | --- |
| `fixture_as_of(date)` | The fixture list at the end of that date. Later scores are hidden, and so are knockout clubs that were not yet known |
| `group_standing_as_of(date)` | The group tables at the end of that date, including clubs that had not played |

They only read, so there is no need for a second copy of the season. `v_group_standing` is the same function at the settlement date. For money, filter on the date that fits the question: recognised, due, received or paid.

The bracket is the one place where a derived fact is stored. Knockout fixtures need clubs when they are loaded, so `knockout_tie` holds them. A check then works each club out from the results and compares.

## Settlement functions

| Function | What it does | If you repeat it |
| --- | --- | --- |
| `propose_settlement` | Freezes all 32 entitlements and their awards into a batch | Returns `already_proposed` |
| `approve_settlement` | Checks the batch again and approves it | Returns `already_approved` |
| `settle_batch` | Pays every outstanding balance | Returns `already_settled`, 0 payments, 0.00 |
| `pay_obligation` | Pays one agreed instalment to one club | The same details return `already_paid`. Different details are refused |
| `cancel_settlement` | Cancels a batch that has no payments | Returns `already_cancelled` |

Proposing, approving and paying all call `assert_settlement_valid`. It checks that the ruleset is approved, that the frozen awards and amounts match a fresh calculation, and that the total is within both the pool and the funding headroom.

### Failure and rollback

A failed check raises an error. The functions never commit, so the caller owns the transaction. When a call fails, its rows and audit entries are undone together. `settlement_event` therefore records successful changes only.

| Code | Meaning |
| --- | --- |
| `VL100` | The batch or season is in the wrong state |
| `VL101` | The frozen amounts no longer match the calculation |
| `VL102` | The amount is over the pool limit, or over what the club is owed |
| `VL103` | There is not enough cash |
| `VL104` | A reference is unknown, already used or repeated with different details |
| `VL105` | Not authorised, or a detail is not allowed, such as self-approval |

### Locking order

Two people could try to pay the same batch at the same moment. The functions lock rows with `select … for update`, always in this order:

1. the `prize_pool` row
2. the `settlement_batch` row
3. the `settlement_obligation` rows, by club ID

Using one order means that two sessions cannot each hold a lock that the other one needs. The batch state is read after the lock. The second session waits, then sees that the batch is `paid` and returns `already_settled`. This works at PostgreSQL's default isolation level. `propose_settlement` locks only the pool, because its batch does not exist yet.

### What this does not protect against

The functions are the safe route, not the only one. Someone with write access can still change the tables directly. A production system would also restrict permissions, so that users could call the functions but not edit the tables.

## Why the important constraints exist

| Rule | Constraint or index | What it prevents |
| --- | --- | --- |
| A club cannot play itself | `fixture_not_self` | An impossible match |
| Group and knockout matches have different fields | `fixture_shape` | A knockout match with a group letter, or a group match with a leg |
| Both clubs belong to the stated group | `fixture_home_group_fk`, `fixture_away_group_fk` | A match between two groups |
| Each group pairing happens once at each ground | `fixture_group_pair_uq` | A duplicate match that adds extra points |
| Ticket money goes to the home club, or to the organiser at the final | `fixture_ticket_owner_ok` | Income credited to the wrong owner |
| One attendance row per match | Primary key of `attendance` | Attendance counted twice in a join |
| Valid tickets cannot exceed those offered | `ticket_sale_quantities_ok` | Overselling |
| A shootout has two different scores | `fixture_result_shootout_ok` | A shootout with no winner |
| One payroll row per contract and month | `player_payroll_grain_uq`, `staff_payroll_grain_uq` | Paying a month twice |
| Only permitted categories in `expense` | `expense_category_ok` | Payroll or fees counted twice |
| A receipt without an instalment needs a note | `receipt_unallocated_note` | Unexplained cash |
| A missing return has no submission date | `club_return_date_ok` | Unknown mistaken for zero |
| One approved ruleset per season | `prize_ruleset_one_approved_uq` | Two sets of prize rules in force |
| An approved adjustment names who approved it and when | `prize_adjustment_authority` | Unauthorised deductions |
| The approver is not the proposer | `settlement_batch_two_people` | One person controlling a payment |
| One live batch per pool | `settlement_batch_one_live_uq` | The same pool spent twice |
| Net is gross plus adjustments, and not negative | `settlement_obligation_sum`, `settlement_obligation_not_negative` | A wrong or negative amount owed |
| One award per trigger | Primary key of `settlement_obligation_component` | Two legs earning two stage awards |
| Payment references and instalment numbers are unique | `settlement_payment_payment_ref_uq`, `settlement_payment_instalment_uq` | A repeated payment |

### Rules that a constraint cannot express

Some rules compare several rows, which an ordinary constraint cannot do. `integrity_check()` tests them instead:

- employment contracts for one person do not overlap
- instalments add up to the value of the agreement
- payments do not exceed the cost, instalment or obligation
- attendance fits within usable capacity, and usable capacity within the stadium
- attendance agrees with tickets sold, refunded, free and unused
- each knockout club is the one the results say it should be

These checks find a problem after the event. A constraint prevents it.
