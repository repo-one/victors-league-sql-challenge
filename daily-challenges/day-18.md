# Day 18 · Financial controls

Two files for December 2026 came from outside, one of costs and one of receipts. They wait in a separate area, away from the checked tables. Before anything is loaded, the finance desk wants to know what is wrong with them.

Today I look for repeats, unknown clubs, broken references and a total that does not agree. Then I try to put bad rows into the real table and watch the database refuse them.

[SQL for today](day-18.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can say which lines of a file are repeated and which point at nothing. You can trace a difference to the penny. You can also run a change that fails and get out of the stuck transaction. Then you can show that the cost table has the same count and total as before.

## One-minute recap

On [Day 17](day-17.md) I looked at how PostgreSQL does its work. Four ideas from it help today:

- `explain` shows a plan with estimates and runs nothing. `explain (analyze)` runs the statement and shows the actual rows beside the estimates. Whether a statement really runs matters even more today, because some of them write.
- An index can help when a query wants a small part of a large table. When it wants most of the rows, reading the whole table can be the right plan. Today's files have 60 and 40 rows, so I think about correctness and leave speed alone.
- Two plans were fair to compare only when they returned the same rows. Today I compare the state of a table before and after a change in the same way.
- D17-Q03 built its index inside a transaction and rolled it back. Today the transaction protects the books, and I look at what happens when a statement in it fails.

Three older ideas do most of the work:

- The anti-join from [Day 06](day-06.md) finds rows without a partner.
- `row_number` from [Day 09](day-09.md) numbers the rows within a group.
- A control total from [Day 07](day-07.md) comes from another source, so it can disagree with mine.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. D18-Q01, Q03 and Q04 only read. D18-Q02 and Q05 also try to write, and undo everything.

1. In DBeaver, open [day-18.sql](day-18.sql) and check that the editor uses your `victors_league` connection.
2. Check that the connection is in **Auto-commit** mode. If the transaction menu on the toolbar offers **Switch to auto-commit**, choose it. The scripts open and close their own transactions.
3. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl_staging.import_control
order by import_file;
```

You should see two rows, one for each file. The sender of the cost file said to expect 57 rows and £663,470.55. The sender of the receipts file said 40 rows and £2,054,799.35.

### Where the files are

**Staging** is a holding area for data that nobody has checked yet. Here it is the schema `vl_staging`. Its tables have no foreign keys, so a line that points at nothing can still be stored and looked at.

The checked tables, which I call the books, are in `vl`.

The rule for today is simple: I examine and explain staged lines, and I do not correct them in place. If I changed a line, the file would no longer show what the sender sent.

### How a transaction works

A transaction, from D17-Q03, is a group of statements that succeed or fail together.

| Statement | What it does |
| --- | --- |
| `begin;` | Opens a transaction. Changes after it are not permanent until `commit` |
| `rollback;` | Ends it and undoes every change since `begin` |
| `commit;` | Ends it and keeps the changes. Today I do not use it |

### If a statement fails

Some statements today fail on purpose. The comment above each one gives the five-character error code to expect.

After an error inside a transaction, PostgreSQL refuses every further query until you roll back. The code is then 25P02, with this message:

```text
current transaction is aborted, commands ignored until end of transaction block
```

You can roll back the whole transaction, or go back to a savepoint, as the Overkill solutions do.

To recover in DBeaver:

1. Read the first error, not the last one. Note its code, and the constraint or column it names.
2. Close the message. Place the cursor in the line `rollback;` and choose **SQL Editor > Execute SQL query**.
3. Run `select count(*) from vl.expense;`. If you get a number and not an error, the connection is no longer stuck. The number should be 3,176, the original row count.
4. If the connection still refuses, right-click it in the **Database Navigator** and choose **Invalidate/Reconnect**. DBeaver closes the connection and opens a new one, and PostgreSQL discards any change that was not committed.

DBeaver also has a setting called **Rollback on error**, under **Window > Preferences > Connections > Errors and Timeouts**. It is off by default. If it is on and you work in manual commit mode, DBeaver rolls back after an error, and you will not see 25P02.

For D18-Q02 and Q05, run one statement at a time, from top to bottom. Then you can see which one failed. If you stop halfway, run `rollback;` before you leave.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

| Exercise | Jump to an answer |
| --- | --- |
| [D18-Q01 · Find repeated cost records](#d18-q01--find-repeated-cost-records) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D18-Q02 · Find costs with an unknown club](#d18-q02--find-costs-with-an-unknown-club) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D18-Q03 · Classify unmatched receipts](#d18-q03--classify-unmatched-receipts) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D18-Q04 · Reconcile a file with its control total](#d18-q04--reconcile-a-file-with-its-control-total) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D18-Q05 · Prove that a rollback protects the data](#d18-q05--prove-that-a-rollback-protects-the-data) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D18-Q01 · Find repeated cost records

### Purpose

**Level:** Expert · **You need:** `group by` from D03-Q05 and `having` from D05-Q04

> "Has any cost in the December 2026 file been sent to us twice? Tell me which lines, and how much money we would count twice." — Accounts Payable Manager

The measure is the number of excess rows and their amount in GBP. If a cost arrived twice, one row is right and one is excess. An analyst runs this check before loading, because a cost loaded twice overstates what the club spent.

### Before you start

- **Data:** the clean installed database. The file holds costs dated December 2026.
- **Open:** `vl_staging.expense_import`.
- **One row represents** one line received in the table, and one repeated cost in the answer.
- **Columns to expect:** `supplier_ref`, `club_code`, `expense_date`, `amount`, `times_received`, `excess_rows`, `excess_amount`, `first_row_id`, `last_row_id`.

**A decision before we start:** what makes two lines the same cost? `import_row_id` cannot say, because every line gets a new number on arrival. I need a **business key**, a set of columns that identifies the event in the real world.

Today the key is `supplier_ref`, `club_code`, `expense_date` and `amount`. When all four match, I treat the lines as one cost sent more than once. When the amount matches and the reference does not, I count two costs.

### Your turn

Return one row for each cost that arrived more than once. Show how many times it came, the excess rows and amount, and the first and last line number. Sort by excess amount, largest first, then by `supplier_ref`.

<details>
<summary>Hint 1</summary>

If you put all the lines with the same key in one pile, how high is a normal pile? How many lines in a higher pile are too many?

</details>

<details>
<summary>Hint 2</summary>

Group by the four key columns and keep the groups with `having count(*) > 1`. The excess is `count(*) - 1`.

</details>

**Check yourself:** you should have three rows with one excess line each. The excess amounts should add up to £16,635.65. `SUP-7005` and `SUP-7006` should not be there.

### Standard solution

```sql
select
    supplier_ref,
    club_code,
    expense_date,
    amount,
    count(*) as times_received,
    count(*) - 1 as excess_rows,
    (count(*) - 1) * amount as excess_amount,
    min(import_row_id) as first_row_id,
    max(import_row_id) as last_row_id
from vl_staging.expense_import
group by
    supplier_ref,
    club_code,
    expense_date,
    amount
having count(*) > 1
order by excess_amount desc, supplier_ref;
```

- `group by` lists the four columns of the business key, so each group is one cost.
- `having count(*) > 1` keeps the costs that arrived more than once.
- `count(*) - 1` leaves one good line in each group and counts the rest as excess.
- `min(import_row_id)` and `max(import_row_id)` say where to look in the file.

**A common mistake:** leaving the reference and the date out of the key, and grouping by club, category and amount. The query then returns four rows instead of three. The extra one is two medical invoices of £4,800.00 for `P2-07`.

Those two have different supplier references and different dates, so by our key they are two costs. Calling one a repeat could leave a real invoice unpaid.

To catch it, count the different references inside each group, as Step 2 does below.

### Overkill solution

```sql
-- Step 1: how many lines arrived, and how many different supplier references?
select
    count(*) as lines_received,
    count(staged.supplier_ref) as lines_with_reference,
    count(distinct staged.supplier_ref) as different_references
from vl_staging.expense_import as staged;

-- Step 2: which costs look alike when the key leaves out the reference and the date?
select
    staged.club_code,
    staged.category_code,
    staged.amount,
    count(*) as lines_received,
    count(distinct staged.supplier_ref) as different_references,
    count(distinct staged.expense_date) as different_dates
from vl_staging.expense_import as staged
group by
    staged.club_code,
    staged.category_code,
    staged.amount
having count(*) > 1
order by
    different_references desc,
    staged.amount desc;

-- Step 3: does a repeated reference always arrive with the same details?
with reference_summary as (
    select
        staged.supplier_ref,
        count(*) as lines_received,
        count(distinct concat(
            staged.club_code, '|',
            staged.category_code, '|',
            staged.fixture_id, '|',
            staged.expense_date, '|',
            staged.amount, '|',
            staged.description
        )) as different_versions
    from vl_staging.expense_import as staged
    group by staged.supplier_ref
)
select
    count(*) as repeated_references,
    count(*) filter (where reference_summary.different_versions = 1) as with_same_details,
    count(*) filter (where reference_summary.different_versions > 1) as with_other_details
from reference_summary
where reference_summary.lines_received > 1;

-- Answer: number the copies of each cost, then report every copy after the first
with numbered as (
    select
        staged.import_row_id,
        staged.supplier_ref,
        staged.club_code,
        staged.expense_date,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
)
select
    numbered.supplier_ref,
    numbered.club_code,
    numbered.expense_date,
    numbered.amount,
    count(*) as times_received,
    count(*) filter (where numbered.copy_no > 1) as excess_rows,
    sum(numbered.amount) filter (where numbered.copy_no > 1) as excess_amount,
    min(numbered.import_row_id) as first_row_id,
    max(numbered.import_row_id) as last_row_id
from numbered
group by
    numbered.supplier_ref,
    numbered.club_code,
    numbered.expense_date,
    numbered.amount
having max(numbered.copy_no) > 1
order by
    excess_amount desc,
    numbered.supplier_ref;
```

Step 1 compares lines with references. There are 60 lines, every one has a reference, and 57 references are different. So three lines carry a reference that has been used before.

<!-- verified-output:D18-Q01:overkill-step-1 -->
| lines_received | lines_with_reference | different_references |
| ---: | ---: | ---: |
| 60 | 60 | 57 |

1 row.
<!-- /verified-output -->

Step 2 is the check from the common mistake. It returns four groups of costs that look alike.

In the first, `P2-07`, two lines have two references and two dates. In the other three, both lines share one reference and one date.

<!-- verified-output:D18-Q01:overkill-step-2 -->
| club_code | category_code | amount | lines_received | different_references | different_dates |
| --- | --- | ---: | ---: | ---: | ---: |
| P2-07 | medical | 4800.00 | 2 | 2 | 2 |
| P3-02 | marketing | 12500.00 | 2 | 1 | 1 |
| P3-03 | stadium_maintenance | 3275.40 | 2 | 1 | 1 |
| P3-08 | stadium_maintenance | 860.25 | 2 | 1 | 1 |

4 rows.
<!-- /verified-output -->

Step 3 looks for a problem that my key could miss. If a supplier sent a corrected amount under the same reference, the four-column key would see two costs.

So I join the other six details of each line into one text with `concat` and count the versions of each reference. All three repeated references have a single version.

<!-- verified-output:D18-Q01:overkill-step-3 -->
| repeated_references | with_same_details | with_other_details |
| ---: | ---: | ---: |
| 3 | 3 | 0 |

1 row.
<!-- /verified-output -->

The answer numbers the copies of each cost with `row_number`. Copy 1 is the line to keep, and every later copy is excess. That gives the same three rows, and it also gives each line a number I can use again in D18-Q04.

**What it costs:** three more queries and a window function where `group by` was enough. Step 3 is the one to keep, because it covers the case the key leaves open.

### Verified results

Both answers return three rows and nine columns in the same sequence, sorted by `excess_amount` from the largest, then by `supplier_ref`.

Standard:

<!-- verified-output:D18-Q01:standard -->
| supplier_ref | club_code | expense_date | amount | times_received | excess_rows | excess_amount | first_row_id | last_row_id |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| SUP-7001 | P3-02 | 2026-12-13 | 12500.00 | 2 | 1 | 12500.00 | 24 | 58 |
| SUP-7002 | P3-03 | 2026-12-11 | 3275.40 | 2 | 1 | 3275.40 | 14 | 59 |
| SUP-7003 | P3-08 | 2026-12-02 | 860.25 | 2 | 1 | 860.25 | 34 | 60 |

3 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D18-Q01:overkill -->
| supplier_ref | club_code | expense_date | amount | times_received | excess_rows | excess_amount | first_row_id | last_row_id |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| SUP-7001 | P3-02 | 2026-12-13 | 12500.00 | 2 | 1 | 12500.00 | 24 | 58 |
| SUP-7002 | P3-03 | 2026-12-11 | 3275.40 | 2 | 1 | 3275.40 | 14 | 59 |
| SUP-7003 | P3-08 | 2026-12-02 | 860.25 | 2 | 1 | 860.25 | 34 | 60 |

3 rows.
<!-- /verified-output -->

### What it means

`SUP-7001` came as line 24 and again as line 58, both for £12,500.00. The three excess lines are 58, 59 and 60, the last three in the file. That pattern suggests the end of the file was filled with lines sent before, which is a question for the sender.

The Accounts Payable Manager can hold lines 58, 59 and 60, and keep lines 24, 14 and 34 for the next checks. The three held lines are worth £16,635.65.

The limit is in the key. It finds lines that match on all four columns. It would not find one invoice sent under two references.

### Could we simplify or skip this?

**You can skip the search for repeats if** a unique constraint covers the business key, because the second copy is then refused on arrival. The staging table has no such constraint. The books have one: `expense_expense_ref_uq` on `vl.expense` refuses a second row with the same `expense_ref`.

**If that were not true,** the three lines could be loaded as new costs, with no error. Keep the check on the staged file even with the constraint. A constraint stops the load at a bad line, and this query lists all of them first.

### Try one more thing

Look at the honest pair directly:

```sql
select
    import_row_id,
    supplier_ref,
    club_code,
    expense_date,
    amount
from vl_staging.expense_import
where club_code = 'P2-07'
    and amount = 4800.00
order by supplier_ref;
```

To verify it, check that you have two rows: `SUP-7005`, dated 4 December, and `SUP-7006`, dated 11 December.

**You can now** define a repeated cost by its business key, and explain why the same amount alone is not enough.

## D18-Q02 · Find costs with an unknown club

### Purpose

**Level:** Expert · **You need:** the left join and anti-join from D06-Q03, and the recovery steps in today's set-up

> "Which costs in the December 2026 file cannot be charged to a club we know? And if somebody loaded one by mistake, would the books accept it?" — Financial Controller

The measure is the number of staged costs with no club on the register. An analyst sends the list back to the sender, because a guess could put the cost in the wrong club's accounts.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl_staging.expense_import`, `vl.club` and `vl.expense`.
- **One row represents** one staged line in the answer.
- **Columns to expect:** `import_row_id`, `supplier_ref`, `club_code`, `problem`, `expense_date`, `amount`.
- **What will change:** nothing. Standard tries one insert into `vl.expense`, and PostgreSQL refuses it with 23503. Overkill tries two, refused with 23503 and 23502.
- **How to reset:** run `rollback;`. The table should still have 3,176 rows.

A club code holds the pot and the slot, and `club_id` is made from the same digits. `P1-01` is club 101, so `P2-09` would be club 209.

### Your turn

List the staged costs whose club code is missing or not on the register. Say which problem each one has, and sort by `supplier_ref`. Then open a transaction, try to insert `SUP-7056` into `vl.expense` for owner 209, and roll back.

<details>
<summary>Hint 1</summary>

A missing code and a wrong code are two problems. Does your filter find both? What does `=` do when one side is NULL?

</details>

<details>
<summary>Hint 2</summary>

Left join `vl.club` on `club_code` and keep the rows where `club_id` is NULL. For the insert, write `insert into ... select ...`, and give 209 as the owner.

</details>

**Check yourself:** you should have three rows worth £9,786.35 in all, and one of them has no code. The insert should fail with 23503.

### Standard solution

```sql
-- Answer: staged costs whose club code is missing or not on the register
select
    staged.import_row_id,
    staged.supplier_ref,
    staged.club_code,
    case
        when staged.club_code is null then 'no club code'
        else 'code not on register'
    end as problem,
    staged.expense_date,
    staged.amount
from vl_staging.expense_import as staged
left join vl.club as club
    on club.club_code = staged.club_code
where club.club_id is null
order by staged.supplier_ref;

begin;

-- Expect error 23503: P2-09 would be club 209, and nobody has that ID
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
select
    (select max(expense_id) + 1 from vl.expense),
    supplier_ref,
    209,
    category_code,
    expense_date,
    amount,
    description
from vl_staging.expense_import
where supplier_ref = 'SUP-7056';

rollback;
```

- `left join` keeps every staged line and adds the club where the code matches.
- `where club.club_id is null` keeps the lines that found no club. A missing code matches nothing, so that line is kept too.
- `case` separates the two problems, because the sender has to answer a different question for each.
- `insert into vl.expense (...)` names the columns to fill. The `select` below it supplies one row, taken from the staged line.
- `max(expense_id) + 1` gives the next free ID. This table has no automatic numbering.
- `209` is the club that the code asks for.

The refusal comes from the foreign key `expense_owner_id_fk`, and the message names it:

```text
insert or update on table "expense" violates foreign key constraint "expense_owner_id_fk"
Key (owner_id)=(209) is not present in table "entity".
```

The constraint points at `vl.entity`, the list of the organiser and the 32 clubs. It does not point at `vl.club`. It refuses an owner that is not among those 33 IDs. Any ID on the list would pass, including 1, the organiser.

The staged line sits happily in `vl_staging`, and the same line is refused in `vl`. The difference is the constraint, not the data.

**A common mistake:** writing the search as `club_code not in (select club_code from vl.club)`. It returns two rows and drops `SUP-7057`, the line with no code.

As D02-Q05 showed, a comparison with NULL is never true, so the filter does not keep the row. To catch it, count the lines with a missing code separately, as Step 1 does below.

### Overkill solution

```sql
-- Step 1: how do the 60 lines split between known and unknown clubs?
select
    count(*) as lines_received,
    count(club.club_id) as club_found,
    count(*) filter (where staged.club_code is null) as no_club_code,
    count(*) filter (
        where staged.club_code is not null
            and club.club_id is null
    ) as code_not_on_register
from vl_staging.expense_import as staged
left join vl.club as club
    on club.club_code = staged.club_code;

-- Step 2: how many unknown clubs would "not in" have found?
select count(*) as found_by_not_in
from vl_staging.expense_import as staged
where staged.club_code not in (
    select club.club_code
    from vl.club as club
);

begin;

savepoint before_refused_row;

-- Expect error 23503: P5-01 would be club 501, and nobody has that ID
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
select
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    staged.supplier_ref,
    501,
    staged.category_code,
    staged.expense_date,
    staged.amount,
    staged.description
from vl_staging.expense_import as staged
where staged.supplier_ref = 'SUP-7055';

rollback to savepoint before_refused_row;

-- Expect error 23502: with no code, the look-up finds no club and returns NULL
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
select
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    staged.supplier_ref,
    (select club.club_id from vl.club as club where club.club_code = staged.club_code),
    staged.category_code,
    staged.expense_date,
    staged.amount,
    staged.description
from vl_staging.expense_import as staged
where staged.supplier_ref = 'SUP-7057';

rollback to savepoint before_refused_row;

-- Step 3: did either refused row reach the books?
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    count(*) filter (
        where expense.expense_ref in ('SUP-7055', 'SUP-7057')
    ) as refused_rows_found
from vl.expense as expense;

rollback;

-- Answer: the same three costs, found by asking whether a club exists
select
    staged.import_row_id,
    staged.supplier_ref,
    staged.club_code,
    case
        when staged.club_code is null then 'no club code'
        else 'code not on register'
    end as problem,
    staged.expense_date,
    staged.amount
from vl_staging.expense_import as staged
where not exists (
    select 1
    from vl.club as club
    where club.club_code = staged.club_code
)
order by staged.supplier_ref;
```

Step 1 accounts for every line. Of the 60, 57 found a club, one has no code, and two have a code that is not on the register.

<!-- verified-output:D18-Q02:overkill-step-1 -->
| lines_received | club_found | no_club_code | code_not_on_register |
| ---: | ---: | ---: | ---: |
| 60 | 57 | 1 | 2 |

1 row.
<!-- /verified-output -->

Step 2 runs the common mistake and gets 2 instead of 3. No error warns you about the missing line.

<!-- verified-output:D18-Q02:overkill-step-2 -->
| found_by_not_in |
| ---: |
| 2 |

1 row.
<!-- /verified-output -->

Then come two refused inserts in one transaction. The savepoint from D17-Q03 helps here. `rollback to savepoint` undoes the work after the marker, clears the error and leaves the transaction open.

| Line | What I send as owner | Error | What refuses it |
| --- | --- | --- | --- |
| `SUP-7055`, code `P5-01` | 501 | 23503 | The foreign key `expense_owner_id_fk` |
| `SUP-7057`, no code | NULL, from a look-up that finds no club | 23502 | `owner_id` is `not null` |

For 501, the message is the same as in Standard, with `Key (owner_id)=(501)`. For the NULL, it names the column instead of a constraint:

```text
null value in column "owner_id" of relation "expense" violates not-null constraint
```

The second row matters. This foreign key does not refuse a NULL. Without the `not null` rule on `owner_id`, a cost with no owner could be stored.

Step 3 reads `vl.expense` while the transaction is still open. The table has 3,176 rows and £725,895,688.47, and neither reference is there.

<!-- verified-output:D18-Q02:overkill-step-3 -->
| expense_rows | expense_total | refused_rows_found |
| ---: | ---: | ---: |
| 3176 | 725895688.47 | 0 |

1 row.
<!-- /verified-output -->

The answer uses `not exists`. It asks, for each line, whether any club has this code. With a NULL code no club matches, so the line is kept.

**What it costs:** a longer block, and one savepoint that I return to twice. In return I know that two different rules guard the owner, and what each one covers.

### Verified results

Both answers return three rows and six columns in the same sequence, sorted by `supplier_ref`. In the `.sql` file, Standard gives the answer first and Overkill gives it last.

The automated check also read `vl.expense` before and after each block, and found 3,176 rows and £725,895,688.47 every time. It could not look inside the Standard transaction after the error. The reading in Step 3 comes from Overkill, where the savepoint keeps the transaction usable.

Standard:

<!-- verified-output:D18-Q02:standard -->
| import_row_id | supplier_ref | club_code | problem | expense_date | amount |
| ---: | --- | --- | --- | --- | ---: |
| 13 | SUP-7055 | P5-01 | code not on register | 2026-12-09 | 2310.75 |
| 28 | SUP-7056 | P2-09 | code not on register | 2026-12-06 | 6480.00 |
| 45 | SUP-7057 | [NULL] | no club code | 2026-12-01 | 995.60 |

3 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D18-Q02:overkill -->
| import_row_id | supplier_ref | club_code | problem | expense_date | amount |
| ---: | --- | --- | --- | --- | ---: |
| 13 | SUP-7055 | P5-01 | code not on register | 2026-12-09 | 2310.75 |
| 28 | SUP-7056 | P2-09 | code not on register | 2026-12-06 | 6480.00 |
| 45 | SUP-7057 | [NULL] | no club code | 2026-12-01 | 995.60 |

3 rows.
<!-- /verified-output -->

### What it means

`SUP-7055` asks for `P5-01`, and there is no fifth pot. `SUP-7056` asks for `P2-09`, and each pot has eight clubs. `SUP-7057` has no code at all.

The controller can ask the sender about three named lines, worth £9,786.35 in all.

It is tempting to read `P2-09` as a slip for `P2-08`. The data cannot confirm that, and Verdiblancos FC would pay if the guess were wrong.

The foreign key has a limit too. It refuses an owner that is not in `vl.entity`. If `SUP-7056` were sent with owner 208 by mistake, this constraint would accept it, because it cannot know whose invoice it was.

### Could we simplify or skip this?

**You can skip the anti-join if** the staging table has its own foreign key from `club_code` to `vl.club`. The unique constraint `club_club_code_uq` would allow one. That still lets a NULL through, so you would also need `not null`.

**If that were not true,** and nobody checked, a single load into `vl.expense` would stop at the first bad owner and report only that one. You could fix it, load again and meet the next. Keep the staging table open and the anti-join in place, because the list shows every unknown club at once.

### Try one more thing

Test another reference in the same way. Do all staged costs use a category we know?

```sql
select
    staged.import_row_id,
    staged.supplier_ref,
    staged.category_code
from vl_staging.expense_import as staged
left join vl.finance_category as category
    on category.category_code = staged.category_code
where category.category_code is null
order by staged.supplier_ref;
```

To verify it, check that the result is empty. Then remove the `where` line and count 60 rows. Now you know that the filter made the result empty, not an empty table.

**You can now** find a reference that points at nothing, and name the rule that keeps it out of the books.

## D18-Q03 · Classify unmatched receipts

### Purpose

**Level:** Expert · **You need:** the anti-join from D18-Q02, and `union all` from D09-Q01

> "Some December 2026 money has no contract beside it. Which receipts are simply waiting for a reference, and which ones quote a reference that does not exist? Please include the ones already in our books." — Head of Commercial Finance

The measure is the number of receipts without a match, by the reason for the gap. An analyst separates the reasons because one needs patience and the other needs a phone call.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl_staging.receipt_import`, `vl.commercial_contract`, `vl.receipt` and `vl.business_partner`.
- **One row represents** one receipt that has no match.
- **Columns to expect:** `finding`, `record_state`, `receipt_ref`, `reference_sent`, `payer_name`, `received_on`, `amount`.

**The rule, agreed before we start:**

| Finding | When it applies |
| --- | --- |
| `invalid reference` | A reference was sent, and no contract has it |
| `optional gap` | No link is recorded, and there is a note |
| `gap without a reason` | No link is recorded, and there is no note |

An **optional link** is one that may be empty. A sponsor can pay on account, before anyone knows which invoice the money settles.

The staged file links a receipt to a contract by `contract_ref`. The books link it to one instalment by `instalment_id`. Both may be empty.

### Your turn

List the unmatched receipts from the staged file and from the books together, each with its finding. Call the first group `staged` and the second `booked`. Sort by `finding`, `record_state` and `receipt_ref`.

<details>
<summary>Hint 1</summary>

After a left join, an empty reference and a wrong reference both find no contract. Which column still tells them apart?

</details>

<details>
<summary>Hint 2</summary>

Write the staged half first, with a `case` that tests `contract_ref` and then `receipt_note`. Add the booked receipts where `instalment_id` is NULL with `union all`.

</details>

**Check yourself:** you should have seven rows: two invalid references and five optional gaps. Three of the seven are booked. No row should say `gap without a reason`.

### Standard solution

```sql
select
    case
        when staged.contract_ref is not null then 'invalid reference'
        when staged.receipt_note is not null then 'optional gap'
        else 'gap without a reason'
    end as finding,
    'staged' as record_state,
    staged.receipt_ref,
    staged.contract_ref as reference_sent,
    staged.payer_name,
    staged.received_on,
    staged.amount
from vl_staging.receipt_import as staged
left join vl.commercial_contract as contract
    on contract.contract_ref = staged.contract_ref
where contract.contract_id is null
union all
select
    'optional gap' as finding,
    'booked' as record_state,
    receipt.receipt_ref,
    null as reference_sent,
    partner.partner_name as payer_name,
    receipt.received_on,
    receipt.amount
from vl.receipt as receipt
inner join vl.business_partner as partner
    on partner.partner_id = receipt.partner_id
where receipt.instalment_id is null
order by finding, record_state, receipt_ref;
```

- The `left join` and `where contract.contract_id is null` keep the staged receipts that found no contract, for either reason.
- `case` tests `contract_ref` first. If a reference was sent and found nothing, it is invalid, whatever the note says.
- The second `when` accepts an empty reference only if there is a note.
- The booked half needs no `case`. The check constraint `receipt_unallocated_note` refuses a receipt that has neither an instalment nor a note.
- `null as reference_sent` keeps the columns in line, because `union all` needs the same number of columns on both sides.

**A common mistake:** labelling every unmatched line as an error, because `contract_id` is NULL on all of them. The staged file then shows four invalid references instead of two. Two sponsors who sent a note could then get a complaint.

To catch it, count the empty references and the wrong ones separately, as Step 1 does below.

### Overkill solution

```sql
-- Step 1: how do the 40 staged receipts split?
select
    count(*) as lines_received,
    count(contract.contract_id) as contract_found,
    count(*) filter (where staged.contract_ref is null) as no_reference,
    count(*) filter (
        where staged.contract_ref is not null
            and contract.contract_id is null
    ) as reference_not_found
from vl_staging.receipt_import as staged
left join vl.commercial_contract as contract
    on contract.contract_ref = staged.contract_ref;

-- Step 2: is every gap explained, in the file and in the books?
select
    'booked' as record_state,
    count(*) as receipts,
    count(*) filter (where receipt.instalment_id is null) as gaps,
    count(*) filter (
        where receipt.instalment_id is null
            and receipt.receipt_note is null
    ) as gaps_without_a_reason
from vl.receipt as receipt
union all
select
    'staged' as record_state,
    count(*) as receipts,
    count(*) filter (where staged.contract_ref is null) as gaps,
    count(*) filter (
        where staged.contract_ref is null
            and staged.receipt_note is null
    ) as gaps_without_a_reason
from vl_staging.receipt_import as staged
order by record_state;

-- Step 3: where the contract was found, is the payer the partner who signed it?
select
    count(*) as contracts_found,
    count(*) filter (where partner.partner_name = staged.payer_name) as payer_is_partner
from vl_staging.receipt_import as staged
inner join vl.commercial_contract as contract
    on contract.contract_ref = staged.contract_ref
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id;

-- Answer: stack both sources first, then write the rule once
with receipt_link as (
    select
        'staged' as record_state,
        staged.receipt_ref,
        staged.contract_ref as reference_sent,
        exists (
            select 1
            from vl.commercial_contract as contract
            where contract.contract_ref = staged.contract_ref
        ) as link_found,
        staged.payer_name,
        staged.received_on,
        staged.amount,
        staged.receipt_note
    from vl_staging.receipt_import as staged
    union all
    select
        'booked' as record_state,
        receipt.receipt_ref,
        null as reference_sent,
        receipt.instalment_id is not null as link_found,
        partner.partner_name as payer_name,
        receipt.received_on,
        receipt.amount,
        receipt.receipt_note
    from vl.receipt as receipt
    inner join vl.business_partner as partner
        on partner.partner_id = receipt.partner_id
)
select
    case
        when receipt_link.reference_sent is not null then 'invalid reference'
        when receipt_link.receipt_note is not null then 'optional gap'
        else 'gap without a reason'
    end as finding,
    receipt_link.record_state,
    receipt_link.receipt_ref,
    receipt_link.reference_sent,
    receipt_link.payer_name,
    receipt_link.received_on,
    receipt_link.amount
from receipt_link
where not receipt_link.link_found
order by
    finding,
    receipt_link.record_state,
    receipt_link.receipt_ref;
```

Step 1 splits the staged file. Of the 40 receipts, 36 found a contract, two sent no reference, and two sent one that does not exist.

<!-- verified-output:D18-Q03:overkill-step-1 -->
| lines_received | contract_found | no_reference | reference_not_found |
| ---: | ---: | ---: | ---: |
| 40 | 36 | 2 | 2 |

1 row.
<!-- /verified-output -->

Step 2 looks at the gaps in both places. The books hold 902 receipts with three gaps, and the staged file holds 40 with two. Every gap has a note, so `gaps_without_a_reason` is zero in both.

<!-- verified-output:D18-Q03:overkill-step-2 -->
| record_state | receipts | gaps | gaps_without_a_reason |
| --- | ---: | ---: | ---: |
| booked | 902 | 3 | 0 |
| staged | 40 | 2 | 0 |

2 rows.
<!-- /verified-output -->

Step 3 tests the 36 that did match. A reference can exist and still belong to somebody else. So I compare the payer in the file with the partner on the contract, and all 36 agree.

<!-- verified-output:D18-Q03:overkill-step-3 -->
| contracts_found | payer_is_partner |
| ---: | ---: |
| 36 | 36 |

1 row.
<!-- /verified-output -->

The answer puts both sources into one list first, with a true or false column called `link_found`. After that, the rule for the finding is written in a single place.

**What it costs:** three more queries, and a CTE that carries every receipt before it filters. Step 3 is the one to keep. A wrong reference that happens to exist would pass Steps 1 and 2. Step 3 catches it if the contract belongs to another partner.

### Verified results

Both answers return seven rows and seven columns in the same sequence, sorted by `finding`, `record_state` and `receipt_ref`.

Standard:

<!-- verified-output:D18-Q03:standard -->
| finding | record_state | receipt_ref | reference_sent | payer_name | received_on | amount |
| --- | --- | --- | --- | --- | --- | ---: |
| invalid reference | staged | IMP-8017 | VL-C-9999 | Jorvanta Logistics | 2026-12-13 | 46515.30 |
| invalid reference | staged | IMP-8034 | VL-C-0000 | Ombrelune Hotels | 2026-12-13 | 13767.99 |
| optional gap | booked | RCPT-00900 | [NULL] | Hazelmarch Logistics | 2026-12-09 | 250000.00 |
| optional gap | booked | RCPT-00901 | [NULL] | Copperlaith Motors | 2026-11-20 | 75000.00 |
| optional gap | booked | RCPT-00902 | [NULL] | Quenbyrook Paints | 2026-12-14 | 40000.00 |
| optional gap | staged | IMP-8009 | [NULL] | Vintermoor Eyewear | 2026-12-23 | 41131.18 |
| optional gap | staged | IMP-8023 | [NULL] | Glimmerholt Sportswear | 2026-12-20 | 52329.99 |

7 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D18-Q03:overkill -->
| finding | record_state | receipt_ref | reference_sent | payer_name | received_on | amount |
| --- | --- | --- | --- | --- | --- | ---: |
| invalid reference | staged | IMP-8017 | VL-C-9999 | Jorvanta Logistics | 2026-12-13 | 46515.30 |
| invalid reference | staged | IMP-8034 | VL-C-0000 | Ombrelune Hotels | 2026-12-13 | 13767.99 |
| optional gap | booked | RCPT-00900 | [NULL] | Hazelmarch Logistics | 2026-12-09 | 250000.00 |
| optional gap | booked | RCPT-00901 | [NULL] | Copperlaith Motors | 2026-11-20 | 75000.00 |
| optional gap | booked | RCPT-00902 | [NULL] | Quenbyrook Paints | 2026-12-14 | 40000.00 |
| optional gap | staged | IMP-8009 | [NULL] | Vintermoor Eyewear | 2026-12-23 | 41131.18 |
| optional gap | staged | IMP-8023 | [NULL] | Glimmerholt Sportswear | 2026-12-20 | 52329.99 |

7 rows.
<!-- /verified-output -->

### What it means

Jorvanta Logistics sent £46,515.30 with the reference `VL-C-9999`, and no agreement has that reference. Ombrelune Hotels sent £13,767.99 with `VL-C-0000`. Those two need a call.

Vintermoor Eyewear sent £41,131.18 with no reference and a note that says one will follow. That is a gap, not a fault. The three booked rows, `RCPT-00900` to `RCPT-00902`, are similar. Their notes say that the payment is on account and not yet matched to an instalment.

The Head of Commercial Finance can chase two receipts today and leave five in a waiting list. The list does not say how long a gap may stay open. That is a policy question, and somebody should answer it.

### Could we simplify or skip this?

**You can skip the test for a missing reason if** you read only the books. The check constraint `receipt_unallocated_note` refuses a row where both `instalment_id` and `receipt_note` are NULL. It does not judge the note: any text passes.

**If that were not true,** a receipt could sit in the books with no link and no explanation. Without a note, the row alone could not show whether it was a payment on account or an error. The staged file has no such constraint, so keep the test there.

### Try one more thing

Could the payer's name fill the gap? List the agreements that cover 28 December 2026 for the two sponsors who sent no reference:

```sql
select
    partner.partner_name,
    contract.contract_ref,
    contract.owner_id,
    contract.end_date
from vl.commercial_contract as contract
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
where partner.partner_name in ('Glimmerholt Sportswear', 'Vintermoor Eyewear')
    and (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
order by partner.partner_name, contract.contract_ref;
```

To verify it, check that you have four rows, two for each sponsor, and that the owner is a different club on every row. The name narrows the search, but it cannot choose the club.

**You can now** tell an empty optional link from a broken one, and explain why they need different treatment.

## D18-Q04 · Reconcile a file with its control total

### Purpose

**Level:** Expert · **You need:** the repeated lines from D18-Q01, and the running total from D16-Q03

> "The December 2026 cost file does not agree with the total the sender gave us. Which rows explain the difference, to the penny? I will not sign off a difference that is only nearly explained." — Financial Controller

The measure is the amount still unexplained in GBP, and it has to reach zero. An analyst uses this list to explain the difference before anyone decides whether to load the file.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl_staging.expense_import` and `vl_staging.import_control`. Overkill also opens `vl_staging.receipt_import`.
- **One row represents** one staged line that helps to explain the difference.
- **Columns to expect:** `import_row_id`, `supplier_ref`, `reason`, `rows_over`, `amount_over`, `rows_left`, `amount_left`.

**One fact from outside the database:** the sender looked up one invoice for us. `SUP-7004` was for £1,450.00. The file says £1,540.00, with two digits swapped.

This confirmation is a given of the exercise. No table holds it, so no query can check it.

`rows_over` and `amount_over` say how much each line adds to the difference. `rows_left` and `amount_left` say what is still unexplained after that line.

### Your turn

Compare the file with its control total. Then list the lines that explain the difference, with a reason for each and the amount still left after it. Sort by `amount_over`, largest first, then by `import_row_id`.

<details>
<summary>Hint 1</summary>

The file has three rows too many. Once those are explained, is the money explained as well?

</details>

<details>
<summary>Hint 2</summary>

Work out the difference in one CTE. In another, stack the repeated lines from D18-Q01 and the mistyped invoice. Then subtract a running total: `sum(...) over (order by ...)`.

</details>

**Check yourself:** the file is over by three rows and £16,725.65. You should have four rows, and the last `amount_left` should be `0.00`.

### Standard solution

```sql
with file_difference as (
    select
        control.import_file,
        count(*) - control.expected_rows as rows_over,
        sum(staged.amount) - control.expected_amount as amount_over
    from vl_staging.import_control as control
    inner join vl_staging.expense_import as staged
        on staged.import_file = control.import_file
    group by
        control.import_file,
        control.expected_rows,
        control.expected_amount
),
numbered as (
    select
        import_file,
        import_row_id,
        supplier_ref,
        amount,
        row_number() over (
            partition by supplier_ref, club_code, expense_date, amount
            order by import_row_id
        ) as copy_no
    from vl_staging.expense_import
),
finding as (
    select
        import_file,
        import_row_id,
        supplier_ref,
        'repeated line' as reason,
        1 as rows_over,
        amount as amount_over
    from numbered
    where copy_no > 1
    union all
    select
        import_file,
        import_row_id,
        supplier_ref,
        'mistyped amount' as reason,
        0 as rows_over,
        amount - 1450.00 as amount_over
    from vl_staging.expense_import
    where supplier_ref = 'SUP-7004'
)
select
    finding.import_row_id,
    finding.supplier_ref,
    finding.reason,
    finding.rows_over,
    finding.amount_over,
    file_difference.rows_over - sum(finding.rows_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as rows_left,
    file_difference.amount_over - sum(finding.amount_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as amount_left
from finding
inner join file_difference
    on file_difference.import_file = finding.import_file
order by finding.amount_over desc, finding.import_row_id;
```

- `file_difference` compares the lines received with what the sender said to expect. It returns one row: 3 rows and £16,725.65 over.
- `numbered` gives each copy of a cost its number, using the business key from D18-Q01.
- `finding` stacks the explanations. A repeated line adds one row and its full amount. The mistyped line adds no row, and only the £90.00 between £1,540.00 and £1,450.00.
- `sum(...) over (order by ...)` is a running total. It grows with each row, so the difference less the running total is what remains.
- `import_row_id` finishes the window's sort, so two equal amounts would still be counted one at a time.

Follow `amount_left` down the grid: £4,225.65, £950.25, £90.00 and £0.00.

**A common mistake:** choosing the row that makes the sum work. After the repeats, £90.00 is left, so you look for an amount that could be £90.00 too high.

`SUP-7004` fits. So do `SUP-7038`, `SUP-7039` and `SUP-7051`. For `SUP-7051`, £11,763.78 could be a slip for £11,673.78, and the last line would also reach £0.00.

Choosing a row because it fits is the mistake. A zero shows that the arithmetic is complete. It does not show that you blamed the right invoice. To catch it, list every row that fits, as Step 3 does below, and ask for evidence before you choose.

### Overkill solution

```sql
-- Step 1: does each file agree with the count and total its sender gave?
with received as (
    select
        staged.import_file,
        staged.amount
    from vl_staging.expense_import as staged
    union all
    select
        staged.import_file,
        staged.amount
    from vl_staging.receipt_import as staged
)
select
    control.import_file,
    control.expected_rows,
    count(received.import_file) as rows_received,
    count(received.import_file) - control.expected_rows as rows_over,
    control.expected_amount,
    sum(received.amount) as amount_received,
    sum(received.amount) - control.expected_amount as amount_over
from vl_staging.import_control as control
left join received
    on received.import_file = control.import_file
group by
    control.import_file,
    control.expected_rows,
    control.expected_amount
order by control.import_file;

-- Step 2: how much is left once the repeated lines are taken out?
with numbered as (
    select
        staged.import_file,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
)
select
    count(*) as rows_without_repeats,
    count(*) - control.expected_rows as rows_left,
    sum(numbered.amount) as amount_without_repeats,
    sum(numbered.amount) - control.expected_amount as amount_left
from numbered
inner join vl_staging.import_control as control
    on control.import_file = numbered.import_file
where numbered.copy_no = 1
group by
    control.expected_rows,
    control.expected_amount;

-- Step 3: which amounts would fall by exactly 90.00 if two neighbouring digits were swapped?
select
    staged.import_row_id,
    staged.supplier_ref,
    staged.amount,
    staged.amount - 90.00 as amount_if_swapped
from vl_staging.expense_import as staged
where floor(staged.amount / 100) % 10 - floor(staged.amount / 10) % 10 = 1
order by staged.supplier_ref;

-- Step 4: do the corrected lines rebuild the sender's count and total?
with numbered as (
    select
        staged.import_file,
        staged.supplier_ref,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
),
corrected as (
    select
        numbered.import_file,
        case
            when numbered.supplier_ref = 'SUP-7004' then 1450.00
            else numbered.amount
        end as amount
    from numbered
    where numbered.copy_no = 1
)
select
    count(*) as corrected_rows,
    control.expected_rows,
    sum(corrected.amount) as corrected_amount,
    control.expected_amount
from corrected
inner join vl_staging.import_control as control
    on control.import_file = corrected.import_file
group by
    control.expected_rows,
    control.expected_amount;

-- Answer: compare every line with what it should have been, and keep the ones that differ
with numbered as (
    select
        staged.import_file,
        staged.import_row_id,
        staged.supplier_ref,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
),
line_check as (
    select
        numbered.import_file,
        numbered.import_row_id,
        numbered.supplier_ref,
        case
            when numbered.copy_no > 1 then 'repeated line'
            when numbered.supplier_ref = 'SUP-7004' then 'mistyped amount'
        end as reason,
        case
            when numbered.copy_no > 1 then 0
            else 1
        end as rows_expected,
        numbered.amount as amount_received,
        case
            when numbered.copy_no > 1 then 0.00
            when numbered.supplier_ref = 'SUP-7004' then 1450.00
            else numbered.amount
        end as amount_expected
    from numbered
),
file_difference as (
    select
        control.import_file,
        count(*) - control.expected_rows as rows_over,
        sum(line_check.amount_received) - control.expected_amount as amount_over
    from line_check
    inner join vl_staging.import_control as control
        on control.import_file = line_check.import_file
    group by
        control.import_file,
        control.expected_rows,
        control.expected_amount
),
finding as (
    select
        line_check.import_file,
        line_check.import_row_id,
        line_check.supplier_ref,
        line_check.reason,
        1 - line_check.rows_expected as rows_over,
        line_check.amount_received - line_check.amount_expected as amount_over
    from line_check
    where line_check.rows_expected = 0
        or line_check.amount_received <> line_check.amount_expected
)
select
    finding.import_row_id,
    finding.supplier_ref,
    finding.reason,
    finding.rows_over,
    finding.amount_over,
    file_difference.rows_over - sum(finding.rows_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as rows_left,
    file_difference.amount_over - sum(finding.amount_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as amount_left
from finding
inner join file_difference
    on file_difference.import_file = finding.import_file
order by
    finding.amount_over desc,
    finding.import_row_id;
```

Step 1 checks both files. The cost file is over by three rows and £16,725.65. The receipts file agrees exactly, with 40 rows and £2,054,799.35.

The receipts file still holds the two invalid references from D18-Q03. A control total tests the count and the sum. It says nothing about where the money belongs.

<!-- verified-output:D18-Q04:overkill-step-1 -->
| import_file | expected_rows | rows_received | rows_over | expected_amount | amount_received | amount_over |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| expenses_2026_12.csv | 57 | 60 | 3 | 663470.55 | 680196.20 | 16725.65 |
| receipts_2026_12.csv | 40 | 40 | 0 | 2054799.35 | 2054799.35 | 0.00 |

2 rows.
<!-- /verified-output -->

Step 2 takes out the repeats. The count now agrees, at 57 rows, and the amount is still £90.00 over. If I had checked only the count, I would have stopped too early.

<!-- verified-output:D18-Q04:overkill-step-2 -->
| rows_without_repeats | rows_left | amount_without_repeats | amount_left |
| ---: | ---: | ---: | ---: |
| 57 | 0 | 663560.55 | 90.00 |

1 row.
<!-- /verified-output -->

Step 3 tests one kind of typing slip, two neighbouring digits in the wrong order. A swap between the hundreds and the tens moves an amount by £90.00 when the digits differ by one. The query picks out each digit with `floor` and `%`, which returns the remainder of a division.

Four invoices fit: `SUP-7004`, `SUP-7038`, `SUP-7039` and `SUP-7051`. Correcting any one of them would remove exactly £90.00. The database alone cannot choose between them. The amount the sender confirmed, £1,450.00 for `SUP-7004`, does that.

<!-- verified-output:D18-Q04:overkill-step-3 -->
| import_row_id | supplier_ref | amount | amount_if_swapped |
| ---: | --- | ---: | ---: |
| 12 | SUP-7004 | 1540.00 | 1450.00 |
| 27 | SUP-7038 | 3651.07 | 3561.07 |
| 1 | SUP-7039 | 21872.70 | 21782.70 |
| 2 | SUP-7051 | 11763.78 | 11673.78 |

4 rows.
<!-- /verified-output -->

Step 4 works in the other direction. It builds the corrected list, with one line for each cost and £1,450.00 for `SUP-7004`. That gives 57 rows and £663,470.55, the same as the sender's figures.

The correction happens in the query, and the staged line keeps its original amount.

<!-- verified-output:D18-Q04:overkill-step-4 -->
| corrected_rows | expected_rows | corrected_amount | expected_amount |
| ---: | ---: | ---: | ---: |
| 57 | 57 | 663470.55 | 663470.55 |

1 row.
<!-- /verified-output -->

The answer compares each of the 60 lines with what it should have been, and keeps the lines that differ. Standard stacks two lists of findings. Here one list holds all the rules, so each line can have only one reason.

**What it costs:** four more queries and a much longer answer. Step 3 is the one to keep, because it shows that a guess would have had four rows to choose from.

### Verified results

Both answers return four rows and seven columns in the same sequence, sorted by `amount_over` from the largest, then by `import_row_id`.

Standard:

<!-- verified-output:D18-Q04:standard -->
| import_row_id | supplier_ref | reason | rows_over | amount_over | rows_left | amount_left |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 58 | SUP-7001 | repeated line | 1 | 12500.00 | 2 | 4225.65 |
| 59 | SUP-7002 | repeated line | 1 | 3275.40 | 1 | 950.25 |
| 60 | SUP-7003 | repeated line | 1 | 860.25 | 0 | 90.00 |
| 12 | SUP-7004 | mistyped amount | 0 | 90.00 | 0 | 0.00 |

4 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D18-Q04:overkill -->
| import_row_id | supplier_ref | reason | rows_over | amount_over | rows_left | amount_left |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 58 | SUP-7001 | repeated line | 1 | 12500.00 | 2 | 4225.65 |
| 59 | SUP-7002 | repeated line | 1 | 3275.40 | 1 | 950.25 |
| 60 | SUP-7003 | repeated line | 1 | 860.25 | 0 | 90.00 |
| 12 | SUP-7004 | mistyped amount | 0 | 90.00 | 0 | 0.00 |

4 rows.
<!-- /verified-output -->

### What it means

Lines 58, 59 and 60 are repeats and explain £16,635.65. Line 12 explains the last £90.00, and it is the sender's confirmation that says it was mistyped. Together they come to £16,725.65. On that evidence, the controller can sign off the difference.

Signing off the difference is not the same as accepting the file. The sender's own 57 rows include the three costs with an unknown club from D18-Q02. Those are in the control total, so this check cannot find them.

### Could we simplify or skip this?

**You can skip tracing single lines if** the count and the amount both agree with a control total that somebody else worked out. `vl_staging.import_control` holds the sender's figures, so it is a separate source.

**If you relied on that alone,** two mistakes that cancel each other would pass, and so would a correct amount charged to the wrong club. The receipts file shows the same weakness: its total agrees, and two of its references do not exist. Keep the checks from D18-Q02 and Q03 beside the total, even when it agrees.

### Try one more thing

How much of the corrected file could be loaded? In Step 4, add this below `from vl_staging.expense_import as staged`:

```sql
    inner join vl.club as club
        on club.club_code = staged.club_code
```

To verify it, check that `corrected_rows` is 54 and `corrected_amount` is £653,684.20. That is £9,786.35 less than the control total, the amount of the three costs from D18-Q02.

**You can now** trace a difference to the rows behind it, and explain why reaching zero still needs evidence.

## D18-Q05 · Prove that a rollback protects the data

### Purpose

**Level:** Expert · **You need:** a transaction and a savepoint from D17-Q03, and the refused insert from D18-Q02

> "Before we load anything for the 2026 year end, show me that a failed load leaves the books exactly as they were. I want the figures before, during and after." — Head of Internal Audit

The measure is the state of `vl.expense`: its row count, its total and the number of practice rows. An analyst keeps the three readings as evidence that the test left nothing behind.

### Before you start

- **Data:** the clean installed database, with 3,176 costs totalling £725,895,688.47.
- **Open:** `vl.expense`. Overkill also opens `vl.control_total` and `vl.v_expense_recognised`.
- **One row represents** the whole expense table at one moment.
- **Columns to expect:** `expense_rows`, `expense_total`, `test_rows`.
- **What will change:** inside the transaction, one practice cost of £1,250.00 is added with the reference `TEST-D18`. Overkill also adds `TEST-D18-B` for a moment. Afterwards, nothing.
- **How to reset:** run `rollback;`. If `test_rows` is not 0 afterwards, the insert ran outside a transaction. Then run `delete from vl.expense where expense_ref in ('TEST-D18', 'TEST-D18-B');` and repeat the last query. Stop only when it shows 3,176 rows and 0 practice rows. The automated run did not need this `delete`, so it has not been tested there.

### Your turn

Read the three figures. Open a transaction, insert the practice cost for club 101, and read them again.

Now insert the same cost a second time and watch it fail. Roll back, and read the figures once more.

<details>
<summary>Hint 1</summary>

The first insert succeeds and the second fails. When you roll back, which of the two is undone?

</details>

<details>
<summary>Hint 2</summary>

Use the same `select` three times, so the readings can be compared. Put `begin;` after the first one and `rollback;` before the last.

</details>

**Check yourself:** inside the transaction you should see 3,177 rows and £725,896,938.47. The second insert should fail with 23505. The last reading should be the same as the first.

### Standard solution

```sql
-- Step 1: the books before I touch them
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    count(*) filter (where expense_ref = 'TEST-D18') as test_rows
from vl.expense;

begin;

-- A good row: PostgreSQL accepts it
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense_id) + 1 from vl.expense),
    'TEST-D18',
    101,
    'equipment',
    (select as_of_date from vl.named_date where date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

-- Step 2: inside the transaction, the good row is there
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    count(*) filter (where expense_ref = 'TEST-D18') as test_rows
from vl.expense;

-- A bad row. Expect error 23505: the reference TEST-D18 is already used
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense_id) + 1 from vl.expense),
    'TEST-D18',
    101,
    'equipment',
    (select as_of_date from vl.named_date where date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

-- Expect error 25P02: after a failure, even a simple count is refused
select count(*) as expense_rows
from vl.expense;

rollback;

-- Answer: the books after the rollback, the same as in Step 1
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    count(*) filter (where expense_ref = 'TEST-D18') as test_rows
from vl.expense;
```

- Step 1 is the state to return to.
- `begin` opens the transaction, and the first insert succeeds inside it.
- `values (...)` lists one row by hand. The date comes from `vl.named_date`, so the block does not depend on the calendar.
- Step 2 shows the good row. My own transaction can see it. Another connection could not, because nothing is committed.
- The second insert repeats the reference. The unique constraint `expense_expense_ref_uq` refuses it with 23505. The message reads `duplicate key value violates unique constraint "expense_expense_ref_uq"`.
- The count after it is refused as well, with 25P02. That is the stuck state from today's set-up: the query is fine, but the transaction has failed.
- `rollback` ends the transaction. The good row goes too, because a full `rollback` undoes everything since `begin`.

If you run the block one statement at a time, you meet two errors. Close each message and carry on to the next statement. `rollback;` works even in the stuck state.

**A common mistake:** typing a fixed ID such as `1` in the second insert, instead of `max(expense_id) + 1`. ID 1 already belongs to `EXP-00001`, and the primary key `expense_pkey` allows each ID once.

That row would break two rules, the one on the ID and the one on the reference. A repeated primary key and a repeated unique value share the code 23505. So the code alone would not show that the reference had been tested.

To catch it, read the constraint name in the message, not only the code. It should be `expense_expense_ref_uq`.

### Overkill solution

```sql
-- Step 1: do the books agree with the total worked out before installation?
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    (
        select control.expected_value
        from vl.control_total as control
        where control.control_name = 'expense_total'
    ) as installed_total
from vl.expense as expense;

begin;

-- A good row: PostgreSQL accepts it
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

savepoint good_row_in;

-- Expect error 23505: the reference TEST-D18 is already used
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

rollback to savepoint good_row_in;

-- Expect error 23514: an amount must be above zero
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18-B',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    0.00,
    'Day 18 practice cost'
);

rollback to savepoint good_row_in;

-- The same cost under another reference: PostgreSQL accepts this one
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18-B',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

-- Step 2: which practice rows are in the table now?
select
    expense.expense_ref,
    expense.owner_id,
    expense.category_code,
    expense.expense_date,
    expense.amount
from vl.expense as expense
where expense.expense_ref in ('TEST-D18', 'TEST-D18-B')
order by expense.expense_ref;

rollback to savepoint good_row_in;

-- Step 3: back at the savepoint, what is left inside the transaction?
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    count(*) filter (where expense.expense_ref = 'TEST-D18') as test_rows
from vl.expense as expense;

rollback;

-- Step 4: does the cost view agree with the installed total?
select
    count(*) as rows_in_view,
    sum(recognised.amount) as total_in_view,
    sum(recognised.amount) - (
        select control.expected_value
        from vl.control_total as control
        where control.control_name = 'expense_total'
    ) as difference
from vl.v_expense_recognised as recognised
where recognised.source_table = 'expense';

-- Answer: the books after the rollback
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    count(*) filter (where expense.expense_ref = 'TEST-D18') as test_rows
from vl.expense as expense;
```

Step 1 compares the books with `vl.control_total`, which holds totals worked out outside PostgreSQL before the installation. Both say £725,895,688.47, so I start from a known state.

<!-- verified-output:D18-Q05:overkill-step-1 -->
| expense_rows | expense_total | installed_total |
| ---: | ---: | ---: |
| 3176 | 725895688.47 | 725895688.47 |

1 row.
<!-- /verified-output -->

The savepoint `good_row_in` comes straight after the good row. Now a refusal costs me only the work after the marker, and I can test several bad rows in one transaction:

| What I send | What happens | What decides it |
| --- | --- | --- |
| `TEST-D18` a second time | Refused, 23505 | `expense_expense_ref_uq` |
| `TEST-D18-B` with £0.00 | Refused, 23514 | The check constraint `expense_amount_ok` |
| `TEST-D18-B` with £1,250.00 | Accepted | It breaks no constraint on the table |

The message for the second case is `new row for relation "expense" violates check constraint "expense_amount_ok"`. That constraint requires an amount above zero.

Step 2 shows the third case. Both rows are in the table, with the same club, date, category and amount.

The database protects the reference, not the event behind it. A supplier who sends one invoice under two references gets past the constraint. The four-column key in D18-Q01 would miss it too. The looser search in Step 2 of that Overkill can list the pair, and then a person has to decide.

<!-- verified-output:D18-Q05:overkill-step-2 -->
| expense_ref | owner_id | category_code | expense_date | amount |
| --- | ---: | --- | --- | ---: |
| TEST-D18 | 101 | equipment | 2026-12-28 | 1250.00 |
| TEST-D18-B | 101 | equipment | 2026-12-28 | 1250.00 |

2 rows.
<!-- /verified-output -->

Step 3 goes back to the savepoint. The second reference has gone and the good row is still there: 3,177 rows and one practice row.

<!-- verified-output:D18-Q05:overkill-step-3 -->
| expense_rows | expense_total | test_rows |
| ---: | ---: | ---: |
| 3177 | 725896938.47 | 1 |

1 row.
<!-- /verified-output -->

Step 4 runs after the rollback and reads the same costs through the view `vl.v_expense_recognised`. It has 3,176 rows from the expense table, and the difference from the installed total is zero.

<!-- verified-output:D18-Q05:overkill-step-4 -->
| rows_in_view | total_in_view | difference |
| ---: | ---: | ---: |
| 3176 | 725895688.47 | 0.00 |

1 row.
<!-- /verified-output -->

**What it costs:** a long block, with one savepoint that I return to three times. In real work I would use a savepoint when one bad line should not cost me the whole load. For a payment run I would not, because there all or nothing is the point.

### Verified results

Both answers return one row and three columns, read after the rollback. The first two tables are the readings before and during the transaction. The second was taken before the failed insert, because nothing can be read after it until the rollback.

Before, from Standard Step 1:

<!-- verified-output:D18-Q05:standard-step-1 -->
| expense_rows | expense_total | test_rows |
| ---: | ---: | ---: |
| 3176 | 725895688.47 | 0 |

1 row.
<!-- /verified-output -->

During, from Standard Step 2:

<!-- verified-output:D18-Q05:standard-step-2 -->
| expense_rows | expense_total | test_rows |
| ---: | ---: | ---: |
| 3177 | 725896938.47 | 1 |

1 row.
<!-- /verified-output -->

After, Standard:

<!-- verified-output:D18-Q05:standard -->
| expense_rows | expense_total | test_rows |
| ---: | ---: | ---: |
| 3176 | 725895688.47 | 0 |

1 row.
<!-- /verified-output -->

After, Overkill:

<!-- verified-output:D18-Q05:overkill -->
| expense_rows | expense_total | test_rows |
| ---: | ---: | ---: |
| 3176 | 725895688.47 | 0 |

1 row.
<!-- /verified-output -->

### What it means

The table had 3,176 costs before the test and 3,176 after it, and the total is the same to the penny. In between, the good row was really there, with £1,250.00 more in the total. So the last reading shows that something was undone, not that nothing happened.

Internal Audit can use this as a pattern for the year-end load: read the state, change it inside a transaction, and read it again. If one line is refused and the load is rolled back, the lines before it do not stay behind. Here that was `TEST-D18`.

The test has limits. It reads one table, and it compares a count and a total. A change that left both the same would need a check of the rows themselves.

### Could we simplify or skip this?

**You can skip the reading after the rollback if** you are certain that both `begin` and `rollback` ran. PostgreSQL then undoes every row changed between them, and you do not need to prove it each time.

**If that were not true,** each insert would be saved the moment it ran, because the connection is in **Auto-commit** mode. The later `rollback` would find nothing to undo. The PostgreSQL manual says that it gives a warning and has no other effect. The practice cost would stay in the books.

Keep the last reading whenever you run statements one at a time, because `begin` is easy to miss.

### Try one more thing

Can payroll be entered as a cost? Run `begin;`. Then change `'equipment'` to `'player_wages'` in the first insert of the Standard block, and run that insert.

The check constraint `expense_category_ok` accepts 14 operating cost categories, and `player_wages` is not one of them, because payroll has its own tables. The [integrity checks](../database/checks/integrity_checks.sql) try a very similar row. Their result line `rejects_payroll_as_expense` shows 23514 and the name of this constraint. Look for the same two things in your message.

To verify that nothing stayed, run `rollback;` and the last query. You should see 3,176 rows and no practice row.

**You can now** run a change that fails, recover from it, and show with three readings that the count and total are unchanged.

## Reflection

Today four checks looked at two files, and no single one found everything. The total agreed for a file with broken references. With the repeats out, the count agreed while £90.00 was still wrong.

The habit I am keeping is to write down what a check can see, and then ask what it cannot.

Before you close DBeaver, explain to someone, or write down, why an empty contract reference and `VL-C-9999` are not the same problem. Then say why the rollback removed the good row, when only the second insert had failed.

**Optional next action:** run `rollback;` once more on its own. The PostgreSQL manual says that a `rollback` with no open transaction gives a warning and has no other effect. Look at what DBeaver shows you. Then run the count from the set-up once more, and check that it says 3,176.

## Next: Day 19

Next I work out what each club has earned under the prize rules. The rules turn results into money, from taking part and group results to the stages reached and the final. I build each club's entitlement from those rules and reconcile it to the approved pool.

The day only reads, so nothing needs resetting once your last transaction is rolled back.
