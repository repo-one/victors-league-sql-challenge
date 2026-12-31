# Day 20 · Prepare the payments

The amounts are worked out and nobody has been paid. Before the league pays anyone, the finance desk wants a schedule, a look at a part-paid batch, and a full rehearsal. Today I run that rehearsal, try to break it on purpose, and then undo all of it.

This is a simulation inside a teaching database. There is no bank and no real money, and a "payment" is a row that a function records.

[SQL for today](day-20.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can prepare a payment schedule and say who is still owed money at a given date. You can show what a payment control refuses, and which rule refused it. You can also rehearse a full payment run, reconcile it to the penny and leave nothing behind.

## One-minute recap

On [Day 19](day-19.md) I calculated what each club has earned. Four ideas from it come back today:

- An entitlement is calculated from the results and the rule table. It starts with an award for taking part, then adds group wins and draws.
- A stage award counts once for each club at each stage, even when the tie has two legs. The two finalist awards exclude each other, so one club cannot receive both.
- Approved adjustments change the amount. A proposed adjustment waits outside the total.
- The total is reconciled to the approved pool, which is a limit and not a payment.

Two more come from [Day 18](day-18.md). `rollback` undoes every change to the rows since `begin`. After an error, `rollback to savepoint` lets me carry on inside the same transaction.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. The five settlement tables must be empty.

1. In DBeaver, open [day-20.sql](day-20.sql) and check that the editor uses your `victors_league` connection.
2. Check that the connection is in **Auto-commit** mode. If the transaction menu on the toolbar offers **Switch to auto-commit**, choose it. The scripts open and close their own transactions.
3. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select
    (select count(*) from vl.settlement_batch) as batches,
    (select count(*) from vl.settlement_obligation) as obligations,
    (select count(*) from vl.settlement_obligation_component) as components,
    (select count(*) from vl.settlement_payment) as payments,
    (select count(*) from vl.settlement_event) as events;
```

You should see one row with five zeros. Keep this query, because it is also how you check that today left no settlement rows behind.

If a number is above zero, a settlement was saved earlier. Run the whole of [reset_settlement.sql](../database/maintenance/reset_settlement.sql) and check again. It empties these five tables, restarts their numbering and touches no other table.

### Four states, four words

| State | What it means | Where it lives |
| --- | --- | --- |
| **Calculated** | The rules say this club has earned the amount | `vl.v_club_entitlement`, a view |
| **Proposed** | The amount is frozen in a batch and waits for a decision | `vl.settlement_obligation`, status `proposed` |
| **Approved** | Someone other than the proposer has agreed that it may be paid | The same row, status `approved` |
| **Paid** | Payments are recorded for the whole amount | Rows in `vl.settlement_payment`, and status `paid` |

A **batch** is one payment run for the season. An **obligation** is one club's amount in it. Between approved and paid, a batch or an obligation can also be `partially_paid`.

### The four functions

I do not type payments by hand today. Four functions do the work, and each one checks before it writes:

| Function | What it does | The same call again |
| --- | --- | --- |
| `vl.propose_settlement` | Freezes the calculated amounts into a batch | `already_proposed` |
| `vl.approve_settlement` | Checks the batch again and approves it | `already_approved` |
| `vl.pay_obligation` | Pays one instalment to one club | `already_paid`, and 0.00 |
| `vl.settle_batch` | Pays every balance that is still open | `already_settled`, and 0.00 |

You call a function in `from`, like a table, and it returns one row. The usual date in the calls is 28 December 2026, stored in `vl.named_date` as `SETTLEMENT`. I type it because it is part of the instruction.

Today you repeat three of these calls and see the answer. You do not repeat an approval, so `already_approved` comes from the source of the function and not from a result below.

### If a transaction is stuck or left open

In D20-Q03, three calls in the Standard answer and five in the Overkill are refused on purpose. After each refusal, PostgreSQL accepts nothing else in that transaction until you roll back.

To recover in DBeaver:

1. Close the error message. If the next line in the script is `rollback to savepoint ...;`, run it and carry on.
2. If you are lost, place the cursor in a line that says `rollback;` and choose **SQL Editor > Execute SQL query**. Then start the exercise again from `begin;`.
3. After that rollback, run the set-up query. Five zeros mean that no batch was saved.
4. If the connection still refuses, right-click it in the **Database Navigator** and choose **Invalidate/Reconnect**. DBeaver closes the connection and opens a new one, and PostgreSQL discards any change that was not committed.

Do not walk away from an open transaction. Each of these functions locks the row of the prize pool, and keeps it locked until the transaction ends.

The automated run tests this with two sessions that pay the same batch at once. One paid it. The other waited about two seconds, until the first had committed, and then answered `already_settled`.

For D20-Q03, Q04 and Q05, run one statement at a time, from top to bottom. As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

| Exercise | Jump to an answer |
| --- | --- |
| [D20-Q01 · Prepare the payment schedule](#d20-q01--prepare-the-payment-schedule) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D20-Q02 · Find outstanding and partial payments](#d20-q02--find-outstanding-and-partial-payments) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D20-Q03 · Test the payment controls](#d20-q03--test-the-payment-controls) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D20-Q04 · Make the practice payments](#d20-q04--make-the-practice-payments) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D20-Q05 · Reconcile proposed, approved and paid](#d20-q05--reconcile-proposed-approved-and-paid) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D20-Q01 · Prepare the payment schedule

### Purpose

**Level:** Expert · **You need:** the entitlements from Day 19, and a running total from D16-Q03

> "Give me the payment schedule for the 2026 season, calculated on 28 December. I need each club, the ruleset, the amount, and what is left in the pool as we go down the list." — Head of Treasury

The measure is the calculated net amount in GBP for each club. An analyst sends this list for review before anything is proposed, while a mistake is still easy to correct.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_entitlement`, `vl.prize_ruleset` and `vl.prize_pool`. Overkill also opens `vl.season_entry`, `vl.v_entitlement_component`, `vl.prize_adjustment`, `vl.fixture` and `vl.v_funding_headroom`.
- **One row represents** one club that should be paid.
- **Columns to expect:** `club_id`, `payee`, `ruleset_ref`, `calculation_date`, `calculated_gross`, `adjustment_amount`, `calculated_net`, `pool_left`.

A schedule is still a calculation. Nothing in this exercise is proposed, approved or paid.

### Your turn

Return one row for each club, with the ruleset, the calculation date and the calculated amounts. Add the part of the pool that is left after each club. Sort by `club_id`.

<details>
<summary>Hint 1</summary>

The pool is one amount and the schedule has many rows. What do you take away from the pool on the third row?

</details>

<details>
<summary>Hint 2</summary>

Start from `vl.v_club_entitlement`. Join the pool on `season_id`, then subtract `sum(...) over (order by ...)` from its limit.

</details>

**Check yourself:** you should have 32 rows. The last `pool_left` should be £7,412,345.67, so the schedule adds up to £92,587,654.33, the same total as D19-Q05.

### Standard solution

```sql
select
    entitlement.club_id,
    club.club_name as payee,
    ruleset.ruleset_ref,
    cut_off.as_of_date as calculation_date,
    entitlement.gross_amount as calculated_gross,
    round(entitlement.adjustment_amount, 2) as adjustment_amount,
    entitlement.net_amount as calculated_net,
    pool.approved_amount - sum(entitlement.net_amount) over (
        order by entitlement.club_id
    ) as pool_left
from vl.v_club_entitlement as entitlement
inner join vl.club as club
    on club.club_id = entitlement.club_id
inner join vl.prize_ruleset as ruleset
    on ruleset.ruleset_id = entitlement.ruleset_id
inner join vl.prize_pool as pool
    on pool.season_id = entitlement.season_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
order by entitlement.club_id;
```

- `vl.v_club_entitlement` has one row per club, with the gross award, the approved adjustments and the net amount.
- The join to `vl.prize_ruleset` shows which version of the rules priced the awards.
- `round(..., 2)` shows an adjustment of zero as `0.00`, like the other amounts. It changes no value here.
- `sum(...) over (order by ...)` is a running total. The pool limit less that total is what remains.
- `cut_off.as_of_date` puts the calculation date on every row, so a printed schedule carries it too. It is a label here: it does not filter the results or the adjustments.

**A common mistake:** adding up every row of `vl.prize_adjustment` without looking at `status`. The adjustments then come to −£187,345.67 instead of −£112,345.67.

The extra £75,000.00 is a charge against Reds FC that is still under appeal. Nothing warns you, because the total still fits the pool. To catch it, list the adjustments with their status, as Step 3 does below.

### Overkill solution

```sql
-- Step 1: are the rules and the pool approved, and is every match played?
select
    ruleset.ruleset_ref,
    ruleset.status as ruleset_status,
    pool.pool_status,
    pool.approved_amount as pool_limit,
    headroom.funding_headroom,
    (
        select count(*)
        from vl.fixture as fixture
        where fixture.fixture_status = 'scheduled'
    ) as matches_left
from vl.prize_ruleset as ruleset
inner join vl.prize_pool as pool
    on pool.season_id = ruleset.season_id
inner join vl.v_funding_headroom as headroom
    on headroom.season_id = ruleset.season_id;

-- Step 2: does every eligible club appear once, with something to pay?
select
    count(*) as eligible_entries,
    count(entitlement.club_id) as rows_with_entitlement,
    count(distinct entitlement.club_id) as different_payees,
    count(*) filter (where entitlement.net_amount > 0) as amounts_above_zero
from vl.season_entry as entry
left join vl.v_club_entitlement as entitlement
    on entitlement.season_id = entry.season_id
    and entitlement.club_id = entry.club_id
where entry.entry_status = 'eligible';

-- Step 3: which adjustments are in the schedule, and which must wait?
select
    adjustment.adjustment_ref,
    club.club_name,
    adjustment.amount,
    adjustment.status as adjustment_status,
    case
        when adjustment.status = 'approved' then 'in the schedule'
        else 'left out'
    end as treatment
from vl.prize_adjustment as adjustment
inner join vl.club as club
    on club.club_id = adjustment.club_id
order by adjustment.adjustment_ref;

-- Step 4: does the total fit the pool, and is there enough cash?
select
    sum(entitlement.net_amount) as calculated_total,
    pool.approved_amount as pool_limit,
    pool.approved_amount - sum(entitlement.net_amount) as pool_left,
    headroom.funding_headroom,
    headroom.funding_headroom - sum(entitlement.net_amount) as headroom_left
from vl.v_club_entitlement as entitlement
inner join vl.prize_pool as pool
    on pool.season_id = entitlement.season_id
inner join vl.v_funding_headroom as headroom
    on headroom.season_id = entitlement.season_id
group by
    pool.approved_amount,
    headroom.funding_headroom;

-- Answer: the same schedule, built from the entry list, the awards and the adjustments
with award as (
    select
        component.season_id,
        component.ruleset_id,
        component.club_id,
        sum(component.amount) as gross_amount
    from vl.v_entitlement_component as component
    group by
        component.season_id,
        component.ruleset_id,
        component.club_id
),
adjustment_total as (
    select
        adjustment.season_id,
        adjustment.club_id,
        sum(adjustment.amount) as adjustment_amount
    from vl.prize_adjustment as adjustment
    where adjustment.status = 'approved'
    group by
        adjustment.season_id,
        adjustment.club_id
),
schedule as (
    select
        entry.season_id,
        entry.club_id,
        award.ruleset_id,
        award.gross_amount,
        coalesce(adjustment_total.adjustment_amount, 0.00) as adjustment_amount,
        award.gross_amount + coalesce(adjustment_total.adjustment_amount, 0.00) as net_amount
    from vl.season_entry as entry
    left join award
        on award.season_id = entry.season_id
        and award.club_id = entry.club_id
    left join adjustment_total
        on adjustment_total.season_id = entry.season_id
        and adjustment_total.club_id = entry.club_id
    where entry.entry_status = 'eligible'
)
select
    schedule.club_id,
    club.club_name as payee,
    ruleset.ruleset_ref,
    cut_off.as_of_date as calculation_date,
    schedule.gross_amount as calculated_gross,
    schedule.adjustment_amount,
    schedule.net_amount as calculated_net,
    pool.approved_amount - sum(schedule.net_amount) over (
        order by schedule.club_id
    ) as pool_left
from schedule
inner join vl.club as club
    on club.club_id = schedule.club_id
left join vl.prize_ruleset as ruleset
    on ruleset.ruleset_id = schedule.ruleset_id
inner join vl.prize_pool as pool
    on pool.season_id = schedule.season_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
order by schedule.club_id;
```

Step 1 checks the permissions. The ruleset and the pool are both approved, and no match is left to play.

`funding_headroom` is the cash the organiser can commit to prizes, after unpaid costs and a reserve. It is £100,836,866.00.

<!-- verified-output:D20-Q01:overkill-step-1 -->
| ruleset_ref | ruleset_status | pool_status | pool_limit | funding_headroom | matches_left |
| --- | --- | --- | ---: | ---: | ---: |
| VL2026-RULES-V1 | approved | approved | 100000000.00 | 100836866.00 | 0 |

1 row.
<!-- /verified-output -->

Step 2 checks the recipients. All 32 eligible entries have an entitlement, the 32 payees are different clubs, and every amount is above zero.

<!-- verified-output:D20-Q01:overkill-step-2 -->
| eligible_entries | rows_with_entitlement | different_payees | amounts_above_zero |
| ---: | ---: | ---: | ---: |
| 32 | 32 | 32 | 32 |

1 row.
<!-- /verified-output -->

Step 3 lists the four adjustments. Three are approved and in the schedule. The one for Reds FC is proposed, so it is left out.

<!-- verified-output:D20-Q01:overkill-step-3 -->
| adjustment_ref | club_name | amount | adjustment_status | treatment |
| --- | --- | ---: | --- | --- |
| ADJ-2026-001 | Roten Bullen FC | -150000.00 | approved | in the schedule |
| ADJ-2026-002 | Schwaben FC | 50000.00 | approved | in the schedule |
| ADJ-2026-003 | Blauw-Zwart FC | -12345.67 | approved | in the schedule |
| ADJ-2026-004 | Reds FC | -75000.00 | proposed | left out |

4 rows.
<!-- /verified-output -->

Step 4 compares the total with two limits. The pool is a decision and the headroom is cash, so passing one does not mean passing the other. The schedule fits both, with £7,412,345.67 left in the pool and £8,249,211.67 of headroom.

<!-- verified-output:D20-Q01:overkill-step-4 -->
| calculated_total | pool_limit | pool_left | funding_headroom | headroom_left |
| ---: | ---: | ---: | ---: | ---: |
| 92587654.33 | 100000000.00 | 7412345.67 | 100836866.00 | 8249211.67 |

1 row.
<!-- /verified-output -->

The answer starts from the entry list instead of the entitlement view. An eligible club with no award would still have a row here, with an empty amount. In the Standard answer that club would be missing.

**What it costs:** four more queries and three CTEs. Steps 2 and 3 are the ones to keep. The total can look right while a club is missing, or while a charge is too early.

### Verified results

Both answers return 32 rows and eight columns in the same sequence, sorted by `club_id`.

Standard:

<!-- verified-output:D20-Q01:standard -->
| club_id | payee | ruleset_ref | calculation_date | calculated_gross | adjustment_amount | calculated_net | pool_left |
| ---: | --- | --- | --- | ---: | ---: | ---: | ---: |
| 101 | Roten FC | VL2026-RULES-V1 | 2026-12-28 | 3100000.00 | 0.00 | 3100000.00 | 96900000.00 |
| 102 | Merengues FC | VL2026-RULES-V1 | 2026-12-28 | 2700000.00 | 0.00 | 2700000.00 | 94200000.00 |
| 103 | Rouge-et-Bleu FC | VL2026-RULES-V1 | 2026-12-28 | 2000000.00 | 0.00 | 2000000.00 | 92200000.00 |
| 104 | Reds FC | VL2026-RULES-V1 | 2026-12-28 | 3700000.00 | 0.00 | 3700000.00 | 88500000.00 |
| 105 | Nerazzurri FC | VL2026-RULES-V1 | 2026-12-28 | 3200000.00 | 0.00 | 3200000.00 | 85300000.00 |
| 106 | Citizens FC | VL2026-RULES-V1 | 2026-12-28 | 1950000.00 | 0.00 | 1950000.00 | 83350000.00 |
| 107 | Gunners FC | VL2026-RULES-V1 | 2026-12-28 | 4500000.00 | 0.00 | 4500000.00 | 78850000.00 |
| 108 | Blaugrana FC | VL2026-RULES-V1 | 2026-12-28 | 4700000.00 | 0.00 | 4700000.00 | 74150000.00 |
| 201 | Schwarzgelben FC | VL2026-RULES-V1 | 2026-12-28 | 1850000.00 | 0.00 | 1850000.00 | 72300000.00 |
| 202 | Giallorossi FC | VL2026-RULES-V1 | 2026-12-28 | 6850000.00 | 0.00 | 6850000.00 | 65450000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D20-Q01:overkill -->
| club_id | payee | ruleset_ref | calculation_date | calculated_gross | adjustment_amount | calculated_net | pool_left |
| ---: | --- | --- | --- | ---: | ---: | ---: | ---: |
| 101 | Roten FC | VL2026-RULES-V1 | 2026-12-28 | 3100000.00 | 0.00 | 3100000.00 | 96900000.00 |
| 102 | Merengues FC | VL2026-RULES-V1 | 2026-12-28 | 2700000.00 | 0.00 | 2700000.00 | 94200000.00 |
| 103 | Rouge-et-Bleu FC | VL2026-RULES-V1 | 2026-12-28 | 2000000.00 | 0.00 | 2000000.00 | 92200000.00 |
| 104 | Reds FC | VL2026-RULES-V1 | 2026-12-28 | 3700000.00 | 0.00 | 3700000.00 | 88500000.00 |
| 105 | Nerazzurri FC | VL2026-RULES-V1 | 2026-12-28 | 3200000.00 | 0.00 | 3200000.00 | 85300000.00 |
| 106 | Citizens FC | VL2026-RULES-V1 | 2026-12-28 | 1950000.00 | 0.00 | 1950000.00 | 83350000.00 |
| 107 | Gunners FC | VL2026-RULES-V1 | 2026-12-28 | 4500000.00 | 0.00 | 4500000.00 | 78850000.00 |
| 108 | Blaugrana FC | VL2026-RULES-V1 | 2026-12-28 | 4700000.00 | 0.00 | 4700000.00 | 74150000.00 |
| 201 | Schwarzgelben FC | VL2026-RULES-V1 | 2026-12-28 | 1850000.00 | 0.00 | 1850000.00 | 72300000.00 |
| 202 | Giallorossi FC | VL2026-RULES-V1 | 2026-12-28 | 6850000.00 | 0.00 | 6850000.00 | 65450000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Roten FC, club 101, is first on the list with £3,100,000.00. After that one amount, £96,900,000.00 of the pool is left.

The Head of Treasury can see that the whole schedule fits the £100,000,000.00 limit. The £7,412,345.67 at the end is what the awards and the approved adjustments leave of that limit.

The limit of this list is its status. It says what the rules and the approved adjustments give, and nobody has agreed to pay it.

### Could we simplify or skip this?

**You can skip the check for repeated payees if** you propose the batch through `vl.propose_settlement`. The unique constraint `settlement_obligation_club_uq` refuses the same club twice in one batch.

**If that were not true,** a repeated club could be paid twice, and the total might still fit the pool. Keep the check for missing clubs in any case. The function reads the same entitlement view, so a club missing from the view would be missing from the batch too.

### Try one more thing

Show the clubs whose amount was adjusted:

```sql
select
    club.club_name,
    entitlement.gross_amount as calculated_gross,
    entitlement.adjustment_amount,
    entitlement.net_amount as calculated_net
from vl.v_club_entitlement as entitlement
inner join vl.club as club
    on club.club_id = entitlement.club_id
where entitlement.adjustment_amount <> 0
order by entitlement.club_id;
```

To verify it, check that you have three rows: Blauw-Zwart FC, Roten Bullen FC and Schwaben FC. Their adjustments add up to −£112,345.67.

**You can now** prepare a payment schedule, and explain why a schedule that fits the pool is not yet permission to pay.

## D20-Q02 · Find outstanding and partial payments

### Purpose

**Level:** Expert · **You need:** the left join from D06-Q03, `case` from D05-Q05, and a cut-off date from Day 11

> "In the practice batch, who was still owed money at the close of 28 December 2026, and how much? Tell me who is part paid and who we never approved." — Accounts Payable Manager

The measure is the outstanding amount in GBP: approved, less what was paid by the cut-off. An analyst uses it to decide which payments still have to go out.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl_practice.obligation` and `vl_practice.payment`.
- **One row represents** one club's practice obligation.
- **Columns to expect:** `club_id`, `club_name`, `approved_on`, `practice_amount`, `payments_made`, `paid_amount`, `outstanding_amount`, `payment_state`.

**This is a separate picture.** The schema `vl_practice` holds a small, invented batch that stopped halfway. Its amounts have nothing to do with the schedule in D20-Q01, and you only read it.

**Two rules, agreed before we start:** a payment counts if it is dated on or before the cut-off. An amount that nobody approved is not outstanding, because it may not be paid yet.

### Your turn

Return one row for each practice obligation, with the number of payments and the amount paid by the `SETTLEMENT` date. Add the outstanding amount and a state. Sort by the outstanding amount, largest first, then by `club_id`.

<details>
<summary>Hint 1</summary>

One club has an approval and no payment at all. Will your join keep it?

</details>

<details>
<summary>Hint 2</summary>

Left join the payments, and put the date test in the `on` part of the join. Then test the states in order: not approved, no payment, part of the amount, all of it.

</details>

**Check yourself:** you should have six rows, and `outstanding_amount` should add up to £3,749,999.50. Three clubs show `0.00`, for two different reasons.

### Standard solution

```sql
select
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    obligation.net_amount as practice_amount,
    count(payment.payment_ref) as payments_made,
    coalesce(sum(payment.amount), 0.00) as paid_amount,
    case
        when obligation.approved_on is null then 0.00
        else obligation.net_amount - coalesce(sum(payment.amount), 0.00)
    end as outstanding_amount,
    case
        when obligation.approved_on is null then 'not approved'
        when count(payment.payment_ref) = 0 then 'approved, unpaid'
        when sum(payment.amount) < obligation.net_amount then 'part paid'
        else 'paid'
    end as payment_state
from vl_practice.obligation as obligation
inner join vl.club as club
    on club.club_id = obligation.club_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
left join vl_practice.payment as payment
    on payment.obligation_id = obligation.obligation_id
    and payment.paid_on <= cut_off.as_of_date
group by
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    obligation.net_amount
order by outstanding_amount desc, obligation.club_id;
```

- `left join` keeps an obligation with no payment.
- `payment.paid_on <= cut_off.as_of_date` sits in the join. It decides which payments are matched, and it does not remove an obligation.
- `count(payment.payment_ref)` counts payments, so a club without one shows 0.
- `coalesce(..., 0.00)` turns "no payments" into a paid amount of zero.
- `case` reads from the top and stops at the first match. The approval test comes first, so an unapproved club is not called unpaid.

**A common mistake:** moving the date test to a `where` line. A club without a payment has no payment date, so the test is not true and the row goes.

You then have four rows instead of six. Red Devils FC disappears, and so does Gule Horde FC, which is owed the most. The outstanding total falls to £2,249,999.50.

To catch it, compare the number of rows with the number of obligations, which is six.

### Overkill solution

```sql
-- Step 1: what was left after each payment, and which payments count at the cut-off?
select
    payment.payment_ref,
    payment.paid_on,
    payment.amount,
    obligation.net_amount - sum(payment.amount) over (
        partition by payment.obligation_id
        order by payment.instalment_no
    ) as balance_after,
    case
        when payment.paid_on <= cut_off.as_of_date then 'counts'
        else 'after the cut-off'
    end as at_cut_off
from vl_practice.payment as payment
inner join vl_practice.obligation as obligation
    on obligation.obligation_id = payment.obligation_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
order by payment.payment_ref;

-- Step 2: even with every payment counted, is a club overpaid or paid without approval?
with paid as (
    select
        payment.obligation_id,
        sum(payment.amount) as paid_amount
    from vl_practice.payment as payment
    group by payment.obligation_id
)
select
    count(*) as obligations,
    count(paid.obligation_id) as obligations_with_payment,
    count(*) filter (where paid.paid_amount > obligation.net_amount) as overpaid,
    count(*) filter (
        where paid.paid_amount > 0
            and obligation.approved_on is null
    ) as paid_without_approval
from vl_practice.obligation as obligation
left join paid
    on paid.obligation_id = obligation.obligation_id;

-- Step 3: what should the outstanding column add up to, by a route with no join?
select
    control.not_approved_total,
    control.approved_total,
    control.paid_total,
    control.approved_total - control.paid_total as outstanding_total
from (
    select
        (
            select sum(obligation.net_amount)
            from vl_practice.obligation as obligation
            where obligation.approved_on is null
        ) as not_approved_total,
        (
            select sum(obligation.net_amount)
            from vl_practice.obligation as obligation
            where obligation.approved_on is not null
        ) as approved_total,
        (
            select sum(payment.amount)
            from vl_practice.payment as payment
            where payment.paid_on <= (
                select dates.as_of_date
                from vl.named_date as dates
                where dates.date_code = 'SETTLEMENT'
            )
        ) as paid_total
) as control;

-- Answer: stack what is owed and what is paid, then add up each club once
with movement as (
    select
        obligation.obligation_id,
        obligation.net_amount as owed,
        0.00 as paid,
        0 as payment_rows
    from vl_practice.obligation as obligation
    union all
    select
        payment.obligation_id,
        0.00 as owed,
        payment.amount as paid,
        1 as payment_rows
    from vl_practice.payment as payment
    where payment.paid_on <= (
        select dates.as_of_date
        from vl.named_date as dates
        where dates.date_code = 'SETTLEMENT'
    )
),
balance as (
    select
        movement.obligation_id,
        sum(movement.owed) as practice_amount,
        sum(movement.payment_rows) as payments_made,
        sum(movement.paid) as paid_amount
    from movement
    group by movement.obligation_id
)
select
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    balance.practice_amount,
    balance.payments_made,
    balance.paid_amount,
    case
        when obligation.approved_on is null then 0.00
        else balance.practice_amount - balance.paid_amount
    end as outstanding_amount,
    case
        when obligation.approved_on is null then 'not approved'
        when balance.payments_made = 0 then 'approved, unpaid'
        when balance.paid_amount < balance.practice_amount then 'part paid'
        else 'paid'
    end as payment_state
from balance
inner join vl_practice.obligation as obligation
    on obligation.obligation_id = balance.obligation_id
inner join vl.club as club
    on club.club_id = obligation.club_id
order by
    outstanding_amount desc,
    obligation.club_id;
```

Step 1 lists the seven payments with the balance after each one. `PRACTICE-105-02` is dated on the cut-off itself, so it counts. `PRACTICE-404-02` is dated one day later, so it does not.

<!-- verified-output:D20-Q02:overkill-step-1 -->
| payment_ref | paid_on | amount | balance_after | at_cut_off |
| --- | --- | ---: | ---: | --- |
| PRACTICE-101-01 | 2026-12-22 | 2000000.00 | 0.00 | counts |
| PRACTICE-105-01 | 2026-12-22 | 900000.00 | 900000.00 | counts |
| PRACTICE-105-02 | 2026-12-28 | 900000.00 | 0.00 | counts |
| PRACTICE-202-01 | 2026-12-22 | 1000000.00 | 2000000.00 | counts |
| PRACTICE-202-02 | 2026-12-28 | 750000.50 | 1249999.50 | counts |
| PRACTICE-404-01 | 2026-12-23 | 600000.00 | 1000000.00 | counts |
| PRACTICE-404-02 | 2026-12-29 | 1000000.00 | 0.00 | after the cut-off |

7 rows.
<!-- /verified-output -->

Step 2 looks for two faults that a balance can hide. No club was paid more than its amount, and no club was paid without approval. It counts all seven payments, including the late one.

<!-- verified-output:D20-Q02:overkill-step-2 -->
| obligations | obligations_with_payment | overpaid | paid_without_approval |
| ---: | ---: | ---: | ---: |
| 6 | 4 | 0 | 0 |

1 row.
<!-- /verified-output -->

Step 3 reaches the total without joining the two tables. Approved £9,900,000.00, less paid £6,150,000.50, leaves £3,749,999.50. The £1,700,000.00 that nobody approved stands beside it.

<!-- verified-output:D20-Q02:overkill-step-3 -->
| not_approved_total | approved_total | paid_total | outstanding_total |
| ---: | ---: | ---: | ---: |
| 1700000.00 | 9900000.00 | 6150000.50 | 3749999.50 |

1 row.
<!-- /verified-output -->

The answer stacks what is owed and what is paid with `union all`, and then adds up each club once. No join between payments and obligations comes before the sum, so a join cannot repeat an amount.

**What it costs:** three more queries and three CTEs. Step 2 is the one to keep. An overpaid club would have a negative balance, and that would make the outstanding total look smaller.

### Verified results

Both answers return six rows and eight columns in the same sequence, sorted by `outstanding_amount` from the largest, then by `club_id`.

Standard:

<!-- verified-output:D20-Q02:standard -->
| club_id | club_name | approved_on | practice_amount | payments_made | paid_amount | outstanding_amount | payment_state |
| ---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| 303 | Gule Horde FC | 2026-12-21 | 1500000.00 | 0 | 0.00 | 1500000.00 | approved, unpaid |
| 202 | Giallorossi FC | 2026-12-21 | 3000000.00 | 2 | 1750000.50 | 1249999.50 | part paid |
| 404 | Kitrinomavri FC | 2026-12-21 | 1600000.00 | 1 | 600000.00 | 1000000.00 | part paid |
| 101 | Roten FC | 2026-12-21 | 2000000.00 | 1 | 2000000.00 | 0.00 | paid |
| 105 | Nerazzurri FC | 2026-12-21 | 1800000.00 | 2 | 1800000.00 | 0.00 | paid |
| 206 | Red Devils FC | [NULL] | 1700000.00 | 0 | 0.00 | 0.00 | not approved |

6 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D20-Q02:overkill -->
| club_id | club_name | approved_on | practice_amount | payments_made | paid_amount | outstanding_amount | payment_state |
| ---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| 303 | Gule Horde FC | 2026-12-21 | 1500000.00 | 0 | 0.00 | 1500000.00 | approved, unpaid |
| 202 | Giallorossi FC | 2026-12-21 | 3000000.00 | 2 | 1750000.50 | 1249999.50 | part paid |
| 404 | Kitrinomavri FC | 2026-12-21 | 1600000.00 | 1 | 600000.00 | 1000000.00 | part paid |
| 101 | Roten FC | 2026-12-21 | 2000000.00 | 1 | 2000000.00 | 0.00 | paid |
| 105 | Nerazzurri FC | 2026-12-21 | 1800000.00 | 2 | 1800000.00 | 0.00 | paid |
| 206 | Red Devils FC | [NULL] | 1700000.00 | 0 | 0.00 | 0.00 | not approved |

6 rows.
<!-- /verified-output -->

### What it means

Kitrinomavri FC had £1,600,000.00 approved and £600,000.00 paid by the cut-off, so £1,000,000.00 was still open. A payment for exactly that amount is dated the next day. On 28 December the money was owed, and on 29 December it was not.

Roten FC and Red Devils FC both show `0.00` outstanding. Roten FC is paid in full. Red Devils FC has no approval, so nothing may be paid yet.

The Accounts Payable Manager has three clubs with a balance and one missing approval to ask about. The table cannot say why the approval is missing.

### Could we simplify or skip this?

**You can skip the sum, and join the payment directly, if** an obligation can have no more than one payment. A unique constraint on `obligation_id` alone would guarantee that.

The constraint here is `vl_practice_payment_obligation_id_instalment_no_uq`. It covers the obligation and the instalment number together, so several instalments are allowed.

**If you skipped the sum anyway,** Nerazzurri FC would have two rows, each with £900,000.00 paid and £900,000.00 open. It is in fact paid in full. Keep the sum wherever part payments are possible.

### Try one more thing

Move the cut-off back to 22 December. In the Standard query, replace `cut_off.as_of_date` in the payment join with `date '2026-12-22'`.

To verify it, check that the outstanding column adds up to £6,000,000.00. Kitrinomavri FC should now say `approved, unpaid`, because its first payment came on 23 December.

**You can now** state a balance at a date, and tell a paid club from one that nobody approved.

## D20-Q03 · Test the payment controls

### Purpose

**Level:** Expert · **You need:** a savepoint from D17-Q03, an expected error from Day 18, and the four functions in today's set-up

> "Before the 2026 run, show me what happens if someone repeats a call, skips the approval, changes an amount or goes over the limit. A repeat should do no harm, and I want to see the others refused." — Head of Internal Audit

The measure is the outcome of each attempt: accepted, harmless, or refused with a code. An analyst keeps the list as evidence that the controls were tested, not only described.

### Before you start

- **Data:** the clean installed database, with the five settlement tables empty.
- **Open:** `vl.settlement_batch`, `vl.settlement_obligation`, `vl.settlement_payment` and `vl.settlement_event`. Two tests also change `vl.prize_pool` or `vl.opening_cash`, and undo it.
- **One row represents** the outcome of one call. In the answer, it is the practice batch.
- **Columns to expect:** `batch_status`, `obligations`, `approved_amount`, `payments`, `paid_amount`, `events`.
- **What will change:** inside the transaction, a batch called `VL2026-PRACTICE` is proposed, approved and part paid. After the rollback, no row is different.
- **How to reset:** run `rollback;`, then the set-up query. It should show five zeros.

The set-up query does not look at the pool or the opening cash. To check those, run Step 1 of the D20-Q01 Overkill solution. It should show a pool of £100,000,000.00 and a headroom of £100,836,866.00.

If they differ, a test `update` was saved because the `begin;` was missed. `reset_settlement.sql` does not repair that. Use the full reset in [How to run the exercises](../documentation/execution_guide.md).

The error codes come from the functions themselves:

| Code | Meaning |
| --- | --- |
| `VL100` | The batch or the season is in the wrong state |
| `VL101` | The frozen amounts no longer match the calculation |
| `VL102` | Over the pool limit, or more than the club is owed |
| `VL103` | Not enough cash |
| `VL104` | A reference or instalment conflicts with what is recorded |
| `VL105` | Not authorised, or a detail that is not allowed |

### Your turn

Open a transaction and propose the batch twice. Then try to pay it without approval, approve it with an altered amount, and approve it with a pool that is one penny too small. Go back to a savepoint after each refusal.

Now approve the batch properly and pay club 101 an instalment of £100,000.50, twice. Read the state of the batch and roll back.

<details>
<summary>Hint 1</summary>

A repeat and a refusal are not the same. Which of your calls should return a row, and which should stop with an error?

</details>

<details>
<summary>Hint 2</summary>

Set `savepoint batch_proposed;` straight after the proposals. `rollback to savepoint batch_proposed;` clears the error, and it also undoes the change you made for the test.

</details>

**Check yourself:** the refusals should give `VL100`, `VL101` and `VL102`. At the end, the batch should have one payment of £100,000.50, not two, and three events.

### Standard solution

```sql
begin;

-- Step 1: propose a practice batch
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

-- Step 2: a repeat of the same proposal changes nothing
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

savepoint batch_proposed;

-- Missing approval. Expect error VL100: a proposed batch cannot be paid
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer');

rollback to savepoint batch_proposed;

-- Altered amount: someone adds one pound to club 101 after the proposal
update vl.settlement_obligation
set gross_amount = gross_amount + 1.00,
    net_amount = net_amount + 1.00
where club_id = 101;

-- Expect error VL101: the frozen amount no longer matches the calculation
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

rollback to savepoint batch_proposed;

-- Over the limit: make the pool one penny smaller than the batch
update vl.prize_pool
set approved_amount = (select sum(net_amount) from vl.settlement_obligation) - 0.01
where pool_id = 1;

-- Expect error VL102: the batch is over the approved pool
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

rollback to savepoint batch_proposed;

-- Step 3: with the changes undone, a second person can approve
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

-- Step 4: pay club 101 a first instalment
select outcome, payee_count, total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer');

-- Step 5: a repeat of the same instalment pays nothing
select outcome, payee_count, total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer');

-- Answer: what the refusals and repeats left in the batch
select
    batch_status,
    (select count(*) from vl.settlement_obligation) as obligations,
    (select sum(net_amount) from vl.settlement_obligation) as approved_amount,
    (select count(*) from vl.settlement_payment) as payments,
    (select sum(amount) from vl.settlement_payment) as paid_amount,
    (select count(*) from vl.settlement_event) as events
from vl.settlement_batch
where batch_ref = 'VL2026-PRACTICE';

rollback;
```

- `from vl.propose_settlement(...)` calls the function with a reference, a date and a name. It returns one row with the outcome, the number of clubs and the total.
- `savepoint batch_proposed` marks a good state to return to.
- The `update` on `vl.settlement_obligation` plays the part of someone who edits a frozen amount. I change the table by hand here to test the control, not to pay anyone.
- The `update` on `vl.prize_pool` makes the limit one penny smaller than the batch.
- Each `rollback to savepoint` removes the error and the test change together.
- `vl.pay_obligation(...)` needs the batch, the club, the instalment number, the amount, the date and a name.

This is what each attempt did in the test run:

| Attempt | Result | What decides it |
| --- | --- | --- |
| Propose twice | `already_proposed` | The function finds the same reference and date |
| Pay without approval | Refused, `VL100` | The batch is still `proposed` |
| Approve an altered amount | Refused, `VL101` | A fresh calculation disagrees by £1.00 |
| Approve over the limit | Refused, `VL102` | £92,587,654.33 is more than £92,587,654.32 |
| Pay the instalment twice | `already_paid`, 0.00 | Same number, amount and date |

The three refusals came with these messages:

- `VL100`: "Batch VL2026-PRACTICE is proposed, so it cannot be paid"
- `VL101`: "An obligation no longer matches the calculated entitlement"
- `VL102`: "Batch total 92587654.33 is over the approved pool 92587654.32"

**A common mistake:** altering the amount and then calling `vl.settle_batch` while the batch is still `proposed`. The call is refused, so the test looks successful.

But the function tests the status before the amounts. It stops at the missing approval with `VL100` and never reaches the amounts. To catch it, compare the code with the one you expected, not only the fact that something failed.

### Overkill solution

```sql
begin;

-- Step 1: propose a practice batch
select proposal.outcome, proposal.payee_count, proposal.total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as proposal;

savepoint batch_proposed;

-- Expect error VL105: the person who proposed the batch cannot approve it
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as approval;

rollback to savepoint batch_proposed;

-- Too little cash: take ten million pounds out of the organiser's opening cash
update vl.opening_cash
set amount = amount - 10000000.00
where entity_id = 1;

-- Expect error VL103: the batch is over the available cash
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

rollback to savepoint batch_proposed;

-- Step 2: with the cash back, a second person can approve
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

savepoint batch_approved;

-- Expect error VL105: the payment date is one day before the approval
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-27', 'Payments Officer') as settlement;

rollback to savepoint batch_approved;

-- Expect error VL102: one penny more than club 101 is owed
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 3100000.01, date '2026-12-28', 'Payments Officer') as instalment;

rollback to savepoint batch_approved;

-- Step 3: pay club 101 a first instalment
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer') as instalment;

savepoint instalment_paid;

-- Expect error VL104: the same instalment number with another amount
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 200000.00, date '2026-12-28', 'Payments Officer') as instalment;

rollback to savepoint instalment_paid;

-- Step 4: which actions did the audit trail keep?
select
    event.event_type,
    event.event_on,
    event.actor,
    event.detail
from vl.settlement_event as event
order by event.event_id;

-- Answer: what the refusals left in the batch
select
    batch.batch_status,
    (select count(*) from vl.settlement_obligation as obligation) as obligations,
    (select sum(obligation.net_amount) from vl.settlement_obligation as obligation) as approved_amount,
    (select count(*) from vl.settlement_payment as payment) as payments,
    (select sum(payment.amount) from vl.settlement_payment as payment) as paid_amount,
    (select count(*) from vl.settlement_event as event) as events
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-PRACTICE';

rollback;
```

These are five other attempts, so running both answers tests eight refusals. Step 1 proposes the batch again, because this block starts from a clean state.

<!-- verified-output:D20-Q03:overkill-step-1 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| proposed | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

The first two attempts happen before approval:

| Attempt | Code | What the function compares | Message |
| --- | --- | --- | --- |
| The Settlement Analyst approves their own proposal | `VL105` | The approver's name with the proposer's | "The person who proposed a batch cannot approve it" |
| Ten million pounds less in opening cash | `VL103` | £92,587,654.33 with a headroom of £90,836,866.00 | "Batch total 92587654.33 is over the available cash 90836866.00" |

In the second one the pool still has room, and the cash does not. That shows why the function tests both. Step 2 then approves the batch with the cash back in place.

<!-- verified-output:D20-Q03:overkill-step-2 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| approved | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

Two more attempts follow the approval:

| Attempt | Code | What the function compares | Message |
| --- | --- | --- | --- |
| Pay with a date one day before the approval | `VL105` | The payment date with the approval date | "Payment date 2026-12-27 is before approval on 2026-12-28" |
| Pay club 101 one penny too much | `VL102` | £3,100,000.01 with the £3,100,000.00 it is owed | "This would pay club 101 more than it is owed" |

Step 3 pays the instalment. Then I send instalment 1 again with £200,000.00. It is refused with `VL104` and the message "Instalment 1 was already paid with different details". A repeat with another amount is not a repeat.

<!-- verified-output:D20-Q03:overkill-step-3 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| instalment_paid | 1 | 100000.50 |

1 row.
<!-- /verified-output -->

Step 4 reads the audit trail. It holds three events: proposed, approved and partially paid. The refused attempts are not there. Each one stopped with an error before the line that writes its event.

<!-- verified-output:D20-Q03:overkill-step-4 -->
| event_type | event_on | actor | detail |
| --- | --- | --- | --- |
| proposed | 2026-12-28 | Settlement Analyst | 32 obligations, net 92587654.33 |
| approved | 2026-12-28 | Finance Director | 32 obligations, net 92587654.33 |
| partially_paid | 2026-12-28 | Payments Officer | Club 101, instalment 1, 100000.50 |

3 rows.
<!-- /verified-output -->

So `vl.settlement_event` is a record of what succeeded. If Internal Audit wants a list of failed attempts, it has to come from somewhere else.

**What it costs:** a long block with three savepoints. The penny tests are the ones to keep. A limit that stops a million pounds too much might still miss a penny.

### Verified results

Both answers return one row and six columns, read just before the rollback. The refused calls show an error and no grid.

The repeat of the proposal, from Standard Step 2:

<!-- verified-output:D20-Q03:standard-step-2 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| already_proposed | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

The repeat of the instalment, from Standard Step 5:

<!-- verified-output:D20-Q03:standard-step-5 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| already_paid | 0 | 0.00 |

1 row.
<!-- /verified-output -->

Standard:

<!-- verified-output:D20-Q03:standard -->
| batch_status | obligations | approved_amount | payments | paid_amount | events |
| --- | ---: | ---: | ---: | ---: | ---: |
| partially_paid | 32 | 92587654.33 | 1 | 100000.50 | 3 |

1 row.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D20-Q03:overkill -->
| batch_status | obligations | approved_amount | payments | paid_amount | events |
| --- | ---: | ---: | ---: | ---: | ---: |
| partially_paid | 32 | 92587654.33 | 1 | 100000.50 | 3 |

1 row.
<!-- /verified-output -->

After the rollback, the automated check reads the tables again. They are empty, and the pool limit and the opening cash show the same amounts as before the block:

<!-- verified-output:D20-Q03:standard-check-after -->
| batches | obligations | payments | paid_amount | events | pool_limit | organiser_opening_cash |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 0 | 0 | 0 | 0.00 | 0 | 100000000.00 | 40000000.00 |

1 row.
<!-- /verified-output -->

### What it means

The row says `partially_paid`, with one payment of £100,000.50 against an approved £92,587,654.33. I sent the instalment for Roten FC, club 101, twice, and one payment was recorded.

Internal Audit can sign off these cases. Repeating the proposal and the instalment changed nothing, and each of the eight faults was refused with the code I expected.

There are limits. `vl.approve_settlement` compares two names, so the same name cannot propose and approve. It cannot know who is really typing. The two payment functions record the payer's name and compare it with nobody's, so they do not stop the approver from paying.

They also guard only the route through the functions. Someone with write access could still change a table directly, as my own test did.

### Could we simplify or skip this?

**You can skip your own check of the pool and the cash before paying if** the payment goes through `vl.settle_batch` or `vl.pay_obligation`. Before either one records a payment, it calls `vl.assert_settlement_valid`. That compares the amounts, the pool limit and the headroom again.

**If someone typed the payment into the table instead,** those comparisons would not run. The constraints on `vl.settlement_payment` refuse some faults, such as a repeated reference, or an amount of zero or less. None of them looks at what the club is owed.

Keep the schedule check from D20-Q01 anyway. It shows a problem before the run and not during it.

### Try one more thing

Can a batch be cancelled after a payment? Run the Standard block up to Step 5. Before the `rollback;`, run this:

```sql
select outcome, payee_count, total_amount
from vl.cancel_settlement('VL2026-PRACTICE', 'Finance Director');
```

To verify it, look at the code. The source of the function refuses a part-paid batch with `VL100` and "Batch VL2026-PRACTICE has payments, so it cannot be cancelled". The automated run does not make this call, so your own screen is the evidence. Then run `rollback;` and the set-up query, and look for five zeros.

**You can now** test a control on purpose, and explain why the code matters as much as the refusal.

## D20-Q04 · Make the practice payments

### Purpose

**Level:** Expert · **You need:** a transaction from D17-Q03, and the functions from D20-Q03

> "Rehearse the whole 2026 payment run. Show me all 32 payments with their references, and then show me that the rehearsal has gone." — Finance Director

The measure is the paid amount in GBP for each club, beside the amount approved. An analyst rehearses the run so that the first full attempt is not the one that counts.

### Before you start

- **Data:** the clean installed database, with the five settlement tables empty.
- **Open:** `vl.settlement_batch`, `vl.settlement_obligation` and `vl.settlement_payment`.
- **One row represents** one simulated payment to one club.
- **Columns to expect:** `payment_ref`, `club_name`, `instalment_no`, `paid_on`, `approved_amount`, `paid_amount`, `obligation_status`.
- **What will change:** inside the transaction, one batch with 32 obligations, their frozen awards, 32 payments and three events. After the rollback, none of these rows is left.
- **How to reset:** run `rollback;`, then the set-up query. If it does not show five zeros, run [reset_settlement.sql](../database/maintenance/reset_settlement.sql).

### Your turn

Open a transaction. Propose the batch `VL2026-PRACTICE`, approve it as a second person, and pay it with `vl.settle_batch`. List the payments in order of reference, and roll back.

<details>
<summary>Hint 1</summary>

Which three states does the batch pass through, and which function moves it to each one?

</details>

<details>
<summary>Hint 2</summary>

A payment holds an `obligation_id` and no club. Join `vl.settlement_obligation` to reach the approved amount, and `vl.club` for the name.

</details>

**Check yourself:** the three calls should return `proposed`, `approved` and `settled`, each with 32 clubs and £92,587,654.33. The register should have 32 rows. After the rollback, the set-up query should show five zeros.

### Standard solution

```sql
begin;

-- Step 1: propose. The calculated amounts are frozen into a batch
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

-- Step 2: approve, as a second person
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

-- Step 3: pay every outstanding balance in the batch
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer');

-- Answer: the payment register, while the transaction is open
select
    payment.payment_ref,
    club.club_name,
    payment.instalment_no,
    payment.paid_on,
    obligation.net_amount as approved_amount,
    payment.amount as paid_amount,
    obligation.obligation_status
from vl.settlement_payment as payment
inner join vl.settlement_obligation as obligation
    on obligation.obligation_id = payment.obligation_id
inner join vl.club as club
    on club.club_id = obligation.club_id
order by payment.payment_ref;

rollback;
```

- `vl.propose_settlement` freezes the calculated amounts. The approval and the payment both compare them with a fresh calculation, and refuse a difference with `VL101`.
- `vl.approve_settlement` needs a different name from the proposer.
- `vl.settle_batch` records one payment for each open balance. It also moves the obligations and the batch to `paid`, so I do not update a status by hand.
- `payment_ref` is made from the batch, the club and the instalment number. `VL2026-PRACTICE-101-01` is the first payment to club 101.
- `rollback` removes the payments, the obligations, the batch and the events together.

**A common mistake:** starting at the first call and missing the `begin;`. In **Auto-commit** mode, each call is then saved as soon as it finishes. The `rollback;` at the end then finds nothing to undo.

The practice batch would stay in the tables. The source of `vl.propose_settlement` allows one live batch for each pool, so it refuses a proposal under another reference with `VL104`. The automated run does not make this mistake, so I describe it from the source.

To catch it, run the set-up query after the rollback. If it shows anything but zeros, run `reset_settlement.sql`.

### Overkill solution

```sql
-- Step 1: is there a batch or a payment before I start?
select
    (select count(*) from vl.settlement_batch as batch) as batches,
    (select count(*) from vl.settlement_payment as payment) as payments;

begin;

-- Step 2: propose
select proposal.outcome, proposal.payee_count, proposal.total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as proposal;

-- Step 3: approve, as a second person
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

-- Step 4: pay every outstanding balance in the batch
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 5: what happens if someone runs the payment again?
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 6: do the statuses and the audit trail tell the same story?
select
    batch.batch_status,
    batch.proposed_by,
    batch.approved_by,
    (
        select count(*)
        from vl.settlement_obligation as obligation
        where obligation.batch_id = batch.batch_id
            and obligation.obligation_status = 'paid'
    ) as obligations_paid,
    (
        select count(*)
        from vl.settlement_event as event
        where event.batch_id = batch.batch_id
            and event.event_type = 'paid'
    ) as paid_events
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-PRACTICE';

-- Answer: start from who should be paid, then look for each expected reference
with expected as (
    select
        entitlement.club_id,
        concat('VL2026-PRACTICE-', entitlement.club_id, '-01') as payment_ref
    from vl.v_club_entitlement as entitlement
)
select
    expected.payment_ref,
    club.club_name,
    payment.instalment_no,
    payment.paid_on,
    obligation.net_amount as approved_amount,
    payment.amount as paid_amount,
    obligation.obligation_status
from expected
inner join vl.club as club
    on club.club_id = expected.club_id
left join vl.settlement_obligation as obligation
    on obligation.club_id = expected.club_id
left join vl.settlement_payment as payment
    on payment.payment_ref = expected.payment_ref
order by expected.payment_ref;

rollback;
```

Step 1 is the state before the rehearsal: no batch and no payment.

<!-- verified-output:D20-Q04:overkill-step-1 -->
| batches | payments |
| ---: | ---: |
| 0 | 0 |

1 row.
<!-- /verified-output -->

Steps 2, 3 and 4 make the same three calls as the Standard answer.

<!-- verified-output:D20-Q04:overkill-step-2 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| proposed | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

<!-- verified-output:D20-Q04:overkill-step-3 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| approved | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

<!-- verified-output:D20-Q04:overkill-step-4 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| settled | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

Step 5 runs the payment again, as someone might after a slow screen. The function reads the status, finds `paid`, and answers `already_settled` with 0 payments and 0.00.

<!-- verified-output:D20-Q04:overkill-step-5 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| already_settled | 0 | 0.00 |

1 row.
<!-- /verified-output -->

Step 6 compares three records of the same fact. The batch says `paid`, all 32 obligations say `paid`, and there is one `paid` event. The second call added no event.

<!-- verified-output:D20-Q04:overkill-step-6 -->
| batch_status | proposed_by | approved_by | obligations_paid | paid_events |
| --- | --- | --- | ---: | ---: |
| paid | Settlement Analyst | Finance Director | 32 | 1 |

1 row.
<!-- /verified-output -->

The answer comes from the other side. It starts from the 32 clubs that should be paid, builds the reference that each payment should have, and looks for it. A missing payment would show as an empty amount. In the Standard answer it would not show at all.

**What it costs:** three more checks and a longer join. Step 5 is the one to keep, because a repeated run is an easy mistake to make.

### Verified results

Both answers return 32 rows and seven columns in the same sequence, sorted by `payment_ref`.

Standard:

<!-- verified-output:D20-Q04:standard -->
| payment_ref | club_name | instalment_no | paid_on | approved_amount | paid_amount | obligation_status |
| --- | --- | ---: | --- | ---: | ---: | --- |
| VL2026-PRACTICE-101-01 | Roten FC | 1 | 2026-12-28 | 3100000.00 | 3100000.00 | paid |
| VL2026-PRACTICE-102-01 | Merengues FC | 1 | 2026-12-28 | 2700000.00 | 2700000.00 | paid |
| VL2026-PRACTICE-103-01 | Rouge-et-Bleu FC | 1 | 2026-12-28 | 2000000.00 | 2000000.00 | paid |
| VL2026-PRACTICE-104-01 | Reds FC | 1 | 2026-12-28 | 3700000.00 | 3700000.00 | paid |
| VL2026-PRACTICE-105-01 | Nerazzurri FC | 1 | 2026-12-28 | 3200000.00 | 3200000.00 | paid |
| VL2026-PRACTICE-106-01 | Citizens FC | 1 | 2026-12-28 | 1950000.00 | 1950000.00 | paid |
| VL2026-PRACTICE-107-01 | Gunners FC | 1 | 2026-12-28 | 4500000.00 | 4500000.00 | paid |
| VL2026-PRACTICE-108-01 | Blaugrana FC | 1 | 2026-12-28 | 4700000.00 | 4700000.00 | paid |
| VL2026-PRACTICE-201-01 | Schwarzgelben FC | 1 | 2026-12-28 | 1850000.00 | 1850000.00 | paid |
| VL2026-PRACTICE-202-01 | Giallorossi FC | 1 | 2026-12-28 | 6850000.00 | 6850000.00 | paid |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D20-Q04:overkill -->
| payment_ref | club_name | instalment_no | paid_on | approved_amount | paid_amount | obligation_status |
| --- | --- | ---: | --- | ---: | ---: | --- |
| VL2026-PRACTICE-101-01 | Roten FC | 1 | 2026-12-28 | 3100000.00 | 3100000.00 | paid |
| VL2026-PRACTICE-102-01 | Merengues FC | 1 | 2026-12-28 | 2700000.00 | 2700000.00 | paid |
| VL2026-PRACTICE-103-01 | Rouge-et-Bleu FC | 1 | 2026-12-28 | 2000000.00 | 2000000.00 | paid |
| VL2026-PRACTICE-104-01 | Reds FC | 1 | 2026-12-28 | 3700000.00 | 3700000.00 | paid |
| VL2026-PRACTICE-105-01 | Nerazzurri FC | 1 | 2026-12-28 | 3200000.00 | 3200000.00 | paid |
| VL2026-PRACTICE-106-01 | Citizens FC | 1 | 2026-12-28 | 1950000.00 | 1950000.00 | paid |
| VL2026-PRACTICE-107-01 | Gunners FC | 1 | 2026-12-28 | 4500000.00 | 4500000.00 | paid |
| VL2026-PRACTICE-108-01 | Blaugrana FC | 1 | 2026-12-28 | 4700000.00 | 4700000.00 | paid |
| VL2026-PRACTICE-201-01 | Schwarzgelben FC | 1 | 2026-12-28 | 1850000.00 | 1850000.00 | paid |
| VL2026-PRACTICE-202-01 | Giallorossi FC | 1 | 2026-12-28 | 6850000.00 | 6850000.00 | paid |

First 10 of 32 rows.
<!-- /verified-output -->

The automated check reads the tables twice more. Inside the transaction:

<!-- verified-output:D20-Q04:standard-check-inside -->
| batches_paid | obligations_paid | payments | paid_amount | events |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 32 | 32 | 92587654.33 | 3 |

1 row.
<!-- /verified-output -->

After the rollback:

<!-- verified-output:D20-Q04:standard-check-after -->
| batches_paid | obligations_paid | payments | paid_amount | events |
| ---: | ---: | ---: | ---: | ---: |
| 0 | 0 | 0 | 0.00 | 0 |

1 row.
<!-- /verified-output -->

### What it means

`VL2026-PRACTICE-103-01` is the payment to Rouge-et-Bleu FC. £2,000,000.00 was approved and £2,000,000.00 was paid, and the obligation says `paid`.

The Finance Director now knows that the full run works with today's data, from the proposal to the last club. The rehearsal is gone, so the final run can start from empty tables.

A rollback removes the rows. It does not turn back the counters that number them, so the next batch would not get the number 1. The tables are as empty as they were, but the counters are not where they were.

Both `reset_settlement.sql` and the setup script for Day 21 restart the counters. The results show `payment_ref` and not the internal ID, so a different number would change nothing you see.

A rehearsal has a limit too. It shows that the run works now. If a result, a rule or the cash changed before the final run, the outcome could differ.

### Could we simplify or skip this?

**You can skip updating the statuses yourself if** every payment goes through `vl.settle_batch` or `vl.pay_obligation`. Each writes the payment and the statuses in the same call, so both are kept or neither is.

**If someone recorded payments without the statuses,** the batch would still say `approved`. A colleague who read the status could think that nobody had been paid. Keep Step 6 when more than one route can write to these tables.

### Try one more thing

Run the Standard block again and stop before the `rollback;`. Then ask the report view what it sees:

```sql
select
    payment_status,
    count(*) as clubs,
    sum(amount_paid) as paid_amount,
    sum(outstanding) as outstanding_amount
from vl.v_club_settlement
group by payment_status;
```

To verify it, compare the row with the check inside the transaction above: 32 obligations with status `paid`, and £92,587,654.33 paid. The view reads the same tables, so it should give one `paid` row with 32 clubs, that amount, and nothing outstanding. The automated run does not test this version.

Run `rollback;` and then this query again. The status should now be `not proposed`, with 32 clubs and nothing paid. That version was tested.

**You can now** run a payment batch from proposal to payment, repeat it safely, and undo the whole rehearsal.

## D20-Q05 · Reconcile proposed, approved and paid

### Purpose

**Level:** Expert · **You need:** the payment run from D20-Q04, and a reconciliation from D18-Q04

> "For the 2026 practice run, put the pool beside what we proposed, approved and paid, and show what is left. Then show me that the amounts agree to the penny." — Financial Controller

The measure is the difference between two amounts in GBP. An analyst closes the run when each difference is 0.00, or when named rows explain it.

### Before you start

- **Data:** the clean installed database, with the five settlement tables empty.
- **Open:** `vl.settlement_obligation`, `vl.settlement_obligation_component`, `vl.settlement_payment`, `vl.prize_adjustment`, `vl.prize_pool` and `vl.v_club_entitlement`.
- **One row represents** one comparison.
- **Columns to expect:** `check_no`, `comparison`, `first_amount`, `second_amount`, `difference`.
- **What will change:** inside the transaction, the same practice run as in D20-Q04. This exercise makes its own, so you do not need the last one.
- **How to reset:** run `rollback;`, then the set-up query.

### Your turn

Open a transaction, then propose, approve and pay the batch. Show the pool, the amount in each state and what is left over. Then compare the amounts in pairs, one row for each pair, and roll back.

<details>
<summary>Hint 1</summary>

Which table or view would you ask for each state? If one amount was calculated from another, what can their comparison find?

</details>

<details>
<summary>Hint 2</summary>

Put all the totals into one CTE with one row. Then write one `select` for each comparison and stack them with `union all`.

</details>

**Check yourself:** you should have four comparisons, each with a difference of 0.00. The part of the pool left over should be £7,412,345.67.

### Standard solution

```sql
begin;

-- Step 1: propose
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

-- Step 2: approve, as a second person
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

-- Step 3: pay every outstanding balance in the batch
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer');

-- Step 4: the pool, the amount in each state, and what is left over
with total as (
    select
        (select approved_amount from vl.prize_pool) as pool_limit,
        (select sum(net_amount) from vl.v_club_entitlement) as calculated_amount,
        (select sum(net_amount) from vl.settlement_obligation) as proposed_amount,
        (
            select sum(net_amount)
            from vl.settlement_obligation
            where obligation_status in ('approved', 'partially_paid', 'paid')
        ) as approved_amount,
        (select sum(amount) from vl.settlement_payment) as paid_amount
)
select
    pool_limit,
    calculated_amount,
    proposed_amount,
    approved_amount,
    paid_amount,
    pool_limit - approved_amount as left_over
from total;

-- Answer: four comparisons that should each end on 0.00
with total as (
    select
        (select sum(net_amount) from vl.v_club_entitlement) as calculated_amount,
        (select sum(amount) from vl.settlement_obligation_component) as frozen_awards,
        (select sum(amount) from vl.prize_adjustment where status = 'approved') as adjustments,
        (select sum(net_amount) from vl.settlement_obligation) as proposed_amount,
        (
            select coalesce(sum(net_amount), 0.00)
            from vl.settlement_obligation
            where obligation_status in ('approved', 'partially_paid', 'paid')
        ) as approved_amount,
        (select coalesce(sum(amount), 0.00) from vl.settlement_payment) as paid_amount
)
select
    1 as check_no,
    'calculated against proposed' as comparison,
    calculated_amount as first_amount,
    proposed_amount as second_amount,
    calculated_amount - proposed_amount as difference
from total
union all
select
    2 as check_no,
    'awards plus adjustments against proposed' as comparison,
    frozen_awards + adjustments as first_amount,
    proposed_amount as second_amount,
    frozen_awards + adjustments - proposed_amount as difference
from total
union all
select
    3 as check_no,
    'proposed against approved' as comparison,
    proposed_amount as first_amount,
    approved_amount as second_amount,
    proposed_amount - approved_amount as difference
from total
union all
select
    4 as check_no,
    'approved against paid' as comparison,
    approved_amount as first_amount,
    paid_amount as second_amount,
    approved_amount - paid_amount as difference
from total
order by check_no;

rollback;
```

- Steps 1, 2 and 3 repeat the practice run, because each exercise is complete in itself.
- `total` holds each amount once, in a single row, so the comparisons all use the same figures.
- `obligation_status in (...)` counts an amount as approved once it has passed approval, whether or not it is paid yet.
- `frozen_awards` adds up the single awards that were frozen with the proposal. With the approved adjustments, they should rebuild the proposed amount.
- `union all` stacks one row for each comparison, and `check_no` keeps them in order.

The four comparisons do not look for the same thing:

| Check | What a difference could mean |
| --- | --- |
| 1 | The calculation changed after the proposal, or a club is missing |
| 2 | An obligation does not match the awards and adjustments behind it |
| 3 | Some obligations are not approved |
| 4 | Some approved money is not paid, or too much was |

**A common mistake:** calculating the leftover as pool less paid, and then checking that paid plus leftover makes the pool. The difference is 0.00 with any amounts, even wrong ones, because the leftover was defined that way.

To catch it, ask where each side comes from. If one side was calculated from the other, the row tests nothing. That is why the leftover is in Step 4 and not among the comparisons.

### Overkill solution

```sql
begin;

-- Step 1: propose
select proposal.outcome, proposal.payee_count, proposal.total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as proposal;

-- Step 2: approve, as a second person
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

-- Step 3: pay one instalment only, to stop halfway
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer') as instalment;

-- Step 4: halfway, do the open balances explain the gap between approved and paid?
with club_balance as (
    select
        obligation.club_id,
        obligation.net_amount as approved_amount,
        coalesce(sum(payment.amount), 0.00) as paid_amount
    from vl.settlement_obligation as obligation
    left join vl.settlement_payment as payment
        on payment.obligation_id = obligation.obligation_id
    group by
        obligation.club_id,
        obligation.net_amount
)
select
    sum(club_balance.approved_amount) as approved_amount,
    sum(club_balance.paid_amount) as paid_amount,
    sum(club_balance.approved_amount) - sum(club_balance.paid_amount) as gap,
    count(*) filter (
        where club_balance.approved_amount > club_balance.paid_amount
    ) as clubs_with_balance,
    sum(club_balance.approved_amount - club_balance.paid_amount) filter (
        where club_balance.approved_amount > club_balance.paid_amount
    ) as balances_total
from club_balance;

-- Step 5: pay every balance that is still open
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 6: does every club agree on its own, not only the totals?
with paid as (
    select
        payment.obligation_id,
        count(*) as payments,
        sum(payment.amount) as paid_amount
    from vl.settlement_payment as payment
    group by payment.obligation_id
)
select
    count(*) as clubs_checked,
    sum(paid.payments) as payments,
    count(*) filter (where paid.payments > 1) as clubs_with_two_payments,
    count(*) filter (
        where paid.paid_amount is distinct from obligation.net_amount
    ) as clubs_that_differ
from vl.settlement_obligation as obligation
left join paid
    on paid.obligation_id = obligation.obligation_id;

-- Answer: the same four comparisons, with every amount brought to one row per club first
with award as (
    select
        obligation.club_id,
        sum(component.amount) as frozen_awards
    from vl.settlement_obligation as obligation
    inner join vl.settlement_obligation_component as component
        on component.obligation_id = obligation.obligation_id
    group by obligation.club_id
),
adjustment_total as (
    select
        adjustment.club_id,
        sum(adjustment.amount) as adjustments
    from vl.prize_adjustment as adjustment
    where adjustment.status = 'approved'
    group by adjustment.club_id
),
paid as (
    select
        obligation.club_id,
        sum(payment.amount) as paid_amount
    from vl.settlement_payment as payment
    inner join vl.settlement_obligation as obligation
        on obligation.obligation_id = payment.obligation_id
    group by obligation.club_id
),
club_amount as (
    select
        entitlement.net_amount as calculated_amount,
        coalesce(award.frozen_awards, 0.00)
            + coalesce(adjustment_total.adjustments, 0.00) as rebuilt_amount,
        coalesce(obligation.net_amount, 0.00) as proposed_amount,
        case
            when obligation.obligation_status in ('approved', 'partially_paid', 'paid')
                then obligation.net_amount
            else 0.00
        end as approved_amount,
        coalesce(paid.paid_amount, 0.00) as paid_amount
    from vl.v_club_entitlement as entitlement
    left join vl.settlement_obligation as obligation
        on obligation.club_id = entitlement.club_id
    left join award
        on award.club_id = entitlement.club_id
    left join adjustment_total
        on adjustment_total.club_id = entitlement.club_id
    left join paid
        on paid.club_id = entitlement.club_id
),
comparison_line as (
    select
        1 as check_no,
        'calculated against proposed' as comparison,
        club_amount.calculated_amount as first_amount,
        club_amount.proposed_amount as second_amount
    from club_amount
    union all
    select
        2 as check_no,
        'awards plus adjustments against proposed' as comparison,
        club_amount.rebuilt_amount as first_amount,
        club_amount.proposed_amount as second_amount
    from club_amount
    union all
    select
        3 as check_no,
        'proposed against approved' as comparison,
        club_amount.proposed_amount as first_amount,
        club_amount.approved_amount as second_amount
    from club_amount
    union all
    select
        4 as check_no,
        'approved against paid' as comparison,
        club_amount.approved_amount as first_amount,
        club_amount.paid_amount as second_amount
    from club_amount
)
select
    comparison_line.check_no,
    comparison_line.comparison,
    sum(comparison_line.first_amount) as first_amount,
    sum(comparison_line.second_amount) as second_amount,
    sum(comparison_line.first_amount) - sum(comparison_line.second_amount) as difference
from comparison_line
group by
    comparison_line.check_no,
    comparison_line.comparison
order by comparison_line.check_no;

rollback;
```

This version stops halfway on purpose. Steps 1 and 2 propose and approve the batch, and Step 3 pays one instalment of £100,000.50 to club 101.

<!-- verified-output:D20-Q05:overkill-step-1 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| proposed | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

<!-- verified-output:D20-Q05:overkill-step-2 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| approved | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

<!-- verified-output:D20-Q05:overkill-step-3 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| instalment_paid | 1 | 100000.50 |

1 row.
<!-- /verified-output -->

Step 4 reads the position there. Approved less paid is £92,487,653.83, so check 4 would not be zero yet. That is not a fault. The 32 open balances add up to the same amount, so they explain the whole gap.

<!-- verified-output:D20-Q05:overkill-step-4 -->
| approved_amount | paid_amount | gap | clubs_with_balance | balances_total |
| ---: | ---: | ---: | ---: | ---: |
| 92587654.33 | 100000.50 | 92487653.83 | 32 | 92487653.83 |

1 row.
<!-- /verified-output -->

Step 5 pays the rest. `vl.settle_batch` pays £92,487,653.83, not the full £92,587,654.33, because it subtracts the instalment first.

<!-- verified-output:D20-Q05:overkill-step-5 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| settled | 32 | 92487653.83 |

1 row.
<!-- /verified-output -->

Step 6 compares club by club. There are 33 payments for 32 clubs, because club 101 has two. No club differs from its approved amount.

This matters because totals can hide a pair of mistakes. If one club received £500 too much and another £500 too little, check 4 would still show 0.00.

<!-- verified-output:D20-Q05:overkill-step-6 -->
| clubs_checked | payments | clubs_with_two_payments | clubs_that_differ |
| ---: | ---: | ---: | ---: |
| 32 | 33 | 1 | 0 |

1 row.
<!-- /verified-output -->

The answer brings each amount to one row per club first, and adds up afterwards. It starts from the clubs that should be paid, so it reaches the same totals by a different route.

**What it costs:** a payment in two parts, two more grids and a long answer. Step 6 is the one to keep beside the totals.

### Verified results

Both answers return four rows and five columns in the same sequence, sorted by `check_no`.

The amounts in each state, from Standard Step 4:

<!-- verified-output:D20-Q05:standard-step-4 -->
| pool_limit | calculated_amount | proposed_amount | approved_amount | paid_amount | left_over |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 100000000.00 | 92587654.33 | 92587654.33 | 92587654.33 | 92587654.33 | 7412345.67 |

1 row.
<!-- /verified-output -->

Standard:

<!-- verified-output:D20-Q05:standard -->
| check_no | comparison | first_amount | second_amount | difference |
| ---: | --- | ---: | ---: | ---: |
| 1 | calculated against proposed | 92587654.33 | 92587654.33 | 0.00 |
| 2 | awards plus adjustments against proposed | 92587654.33 | 92587654.33 | 0.00 |
| 3 | proposed against approved | 92587654.33 | 92587654.33 | 0.00 |
| 4 | approved against paid | 92587654.33 | 92587654.33 | 0.00 |

4 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D20-Q05:overkill -->
| check_no | comparison | first_amount | second_amount | difference |
| ---: | --- | ---: | ---: | ---: |
| 1 | calculated against proposed | 92587654.33 | 92587654.33 | 0.00 |
| 2 | awards plus adjustments against proposed | 92587654.33 | 92587654.33 | 0.00 |
| 3 | proposed against approved | 92587654.33 | 92587654.33 | 0.00 |
| 4 | approved against paid | 92587654.33 | 92587654.33 | 0.00 |

4 rows.
<!-- /verified-output -->

After the rollback:

<!-- verified-output:D20-Q05:standard-check-after -->
| batches_paid | obligations_paid | approved_amount | paid_amount |
| ---: | ---: | ---: | ---: |
| 0 | 0 | 0.00 | 0.00 |

1 row.
<!-- /verified-output -->

### What it means

Read check 4 first. £92,587,654.33 was approved and £92,587,654.33 was paid, so the total shows nothing left to pay. The other three rows end on the same amount.

The leftover of £7,412,345.67 is a different kind of figure. It is not a mismatch between two records. The pool is a limit, and the awards with their approved adjustments came to less than the limit.

The Financial Controller can close the rehearsal. The checks cannot say whether the rules were fair or the results were right. They say that the total did not change between the calculation and the payment.

### Could we simplify or skip this?

**You can skip the club-by-club check in Step 6 if** every payment was made by `vl.settle_batch`. It pays each club its approved amount less what that club has already received.

**If payments came by another route,** one club could be overpaid while another was short, and the totals could still agree. Keep Step 6 whenever more than one person or program can record payments.

### Try one more thing

Look at a run that stops after approval. Run the Standard block again, and leave out the call in Step 3.

To verify it, look at the fourth comparison. With no payments, paid is 0.00 there, so the difference should be the whole £92,587,654.33. The 32 unpaid obligations explain it. The first three do not read the payments, so they should still show 0.00.

In Step 4, `paid_amount` should be `[NULL]`, because that query adds up no rows and has no `coalesce`. The automated run does not test this version, so I worked it out from the SQL. Finish with `rollback;`.

**You can now** reconcile a payment run, and tell a real check from a sum that has to be right.

## Reflection

Today the same total moved through four states. It was calculated, proposed, approved and paid, and then the rehearsal was gone. The amount did not change, but what I was allowed to do with it did.

The habit I am keeping is to name the state whenever I name an amount. "We owe" and "we paid" can be the same number on two different days.

Before you close DBeaver, explain to someone, or write down, why a repeated payment returned a row while a changed payment returned an error. Then say what a second person adds that a second look does not.

**Optional next action:** run the set-up query one last time. Five zeros mean that today left no settlement rows behind.

## Next: Day 21

Next I settle the season in [Day 21](day-21.md). I work out the final classification, read the winner from the final, and pay the approved batch through one controlled function. Then I build the closing reports.

You do not need to keep anything from today. Day 21 starts with its own setup script, which empties the settlement tables, restarts their counters and prepares an approved batch for you. Before you run it, make sure that no transaction from today is still open.
