# Day 17 · Query performance

Finance runs the annual payroll report before every review, and Matchday Operations wants to search a list of turnstile scans that grows with every match. Both teams ask the same thing: is the database doing more work than it needs to? Today I ask PostgreSQL to show me its plan, and compare what it expected with what happened. Then I test one index in a schema that I can throw away.

[SQL for today](day-17.sql) · [Lab script](../database/scenarios/day17_lab.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

This is the first day of Phase 4, where the work moves from answers to the way they are produced: how much work a query does, which rows a control should refuse, and how money is paid out safely. The queries are familiar. The new skill is checking what happens around them.

## Objective

By the end of today you can read a query plan from your own server and say which step reads each table. You can compare the rows PostgreSQL expected with the rows it found. You can also add an index, test whether it helps one question, and explain when reading the whole table is the right choice.

## One-minute recap

On [Day 16](day-16.md) I followed revenue and costs month by month. A month spine kept the empty months, and explicit window frames gave me running totals and rolling averages. One idea from that day comes back in a new form:

- The forecast was fixed first, and only then compared with the actual month I had held back. A query plan works the same way. PostgreSQL estimates the rows before it runs a query, and today I compare the estimate with the real count.

Three more come from earlier days:

- The player payroll report in D08-Q01, from [Day 08](day-08.md), joins 9,564 payroll rows to their contracts and clubs, and returns 32 rows. I use it again in the first two exercises.
- `generate_series`, from D11-Q01 on [Day 11](day-11.md), returns a list of values from a start to an end. Today it makes 500,000 rows.
- A percentage needs a clear denominator, as in D03-Q03 on [Day 03](day-03.md). Today the denominator is the number of rows in a table.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. The first two exercises only read. The last three build a practice table in a separate schema called `vl_lab`, and each one removes it again. The tables in `vl` do not change.

1. In DBeaver, open [day-17.sql](day-17.sql) and check that the editor uses your `victors_league` connection. Use **Auto-commit** mode, because the scripts control their own transactions.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select
    current_setting('server_version') as server_version,
    (
        select count(*)
        from pg_catalog.pg_namespace
        where nspname = 'vl_lab'
    ) as lab_schemas;
```

You should see one row. Write down the version, because plans can differ between versions. `lab_schemas` should be 0. If it is 1, an earlier practice run is still there. Remove it with the clean-up line further down.

3. Now ask for your first plan:

```sql
explain
select *
from vl.club;
```

`explain` returns text in a column called `QUERY PLAN`, not clubs. In the test run, on both versions, it was a single line: a `Seq Scan` on `club` with `rows=32`. The line names a step, then a table, then four figures in brackets:

| Figure | Meaning |
| --- | --- |
| `cost=` first number | Estimated work before this step can return its first row |
| `cost=` second number | Estimated work to return all its rows |
| `rows=` | How many rows PostgreSQL expects this step to return |
| `width=` | The expected size of one row, in bytes |

**Do not expect your plans to match the ones on this page.** Costs, buffers and times depend on the machine, the PostgreSQL version and what is already in memory. The steps can differ too. One thing must match: the rows that a query returns, and how many there are. So I say what to look for in your plan, and then read mine.

The plans here come from one run on PostgreSQL 16. The same statements also ran on PostgreSQL 18, and I say where its plan was different. That was a small test server with most pages already in memory, so its times say nothing about your machine.

The whole lab is also in one file, [day17_lab.sql](../database/scenarios/day17_lab.sql), if you would like to go through it one step at a time. Some of its SQL is laid out differently from the SQL in this lesson. It builds the same 500,000 rows with the same arithmetic, and tests the same two filters:

| Steps in the lab script | What they do | Exercise |
| --- | --- | --- |
| 1 and 3 | Build the table, then add an index | D17-Q03 |
| 2 and 4 | Show the plan and the answer, before and after the index | D17-Q04 |
| 5 and 6 | Try a wide filter, and measure the index | D17-Q05 |
| 7 | Remove the lab | All three |

If you stop halfway through the lab script, D17-Q04 or D17-Q05, run this to clean up:

```sql
drop schema if exists vl_lab cascade;
```

As before, **Standard** is the answer I would keep at work, and **Overkill** looks at the same question with extra checks. When the answer is a plan, the two grids will not match line for line.

| Exercise | Jump to an answer |
| --- | --- |
| [D17-Q01 · Read a query plan](#d17-q01--read-a-query-plan) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D17-Q02 · Compare estimated and actual rows](#d17-q02--compare-estimated-and-actual-rows) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D17-Q03 · Add an index in a disposable schema](#d17-q03--add-an-index-in-a-disposable-schema) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D17-Q04 · Compare plans before and after the index](#d17-q04--compare-plans-before-and-after-the-index) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D17-Q05 · Write a performance diagnosis](#d17-q05--write-a-performance-diagnosis) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D17-Q01 · Read a query plan

### Purpose

**Level:** Expert · **You need:** the payroll report from D08-Q01, and inner joins from Day 06

> "We run the 2026 player payroll report before every review. Before anyone calls it slow, show me what the database does to produce it: which tables it reads, how it joins them and where it adds up." — Head of Financial Systems

The measure is the work in each step, as PostgreSQL estimates it. An analyst reads the plan first, because it shows which step to question before anybody changes the query.

### Before you start

- **Data:** the clean installed database, with payroll closed for all of 2026.
- **Open:** `vl.player_payroll`, `vl.player_contract` and `vl.club`.
- **One row represents** one line of the plan. A step can take several lines.
- **Columns to expect:** `QUERY PLAN`.

A **query plan** is the list of steps PostgreSQL has chosen to answer a query. The part of PostgreSQL that chooses it is the **planner**. Each step is a **node**. A node takes rows from the nodes below it, does one job, and passes rows up.

### Your turn

Show the plan for the D08-Q01 Standard query without running the report. Find the three steps that read tables, the two joins, the step that groups by club, and the sort.

<details>
<summary>Hint 1</summary>

The report returns clubs and money. If you see clubs in the grid, did you ask for the plan or for the report?

</details>

<details>
<summary>Hint 2</summary>

Write one word in front of the whole query. Then read the result from the most indented lines outwards.

</details>

**Check yourself:** the plan should name each of the three tables in a step that reads it. The figure `rows=` on the top line is the number of clubs that PostgreSQL expects, and the report itself returns 32.

### Standard solution

```sql
explain
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
```

- `explain` goes in front of a complete query. It prints the plan and does not run the query, so you get no clubs and no money.
- The rest is the D08-Q01 Standard answer, unchanged.

**How to read it.** Look at the shape in your own grid, where each `->` is a node and its indent shows its parent. Rows flow from the most indented lines outwards, so start there. The top line is the last step.

| Words in the plan | What the step does |
| --- | --- |
| `Seq Scan` | Reads the whole table and tests each row against the filter |
| `Index Scan` | Finds the rows through an index, then fetches each one from the table |
| `Index Only Scan` | Takes the values from the index, and visits the table only where it must |
| `Bitmap Index Scan` with `Bitmap Heap Scan` | Collects the places of all matching rows from an index first, then visits those pages of the table |
| `Hash Join` | Puts one input in a look-up table in memory (the `Hash` step), then checks each row of the other against it |
| `Merge Join` | Walks through two sorted inputs side by side |
| `Nested Loop` | Runs its second input again for each row of the first |
| `HashAggregate`, `GroupAggregate`, `Aggregate` | Groups rows and adds them up |
| `Sort` | Puts rows in order |
| `Parallel Seq Scan` | Reads the whole table, with several processes sharing the pages |
| `Gather` | Collects rows from parallel workers, which share a large job |

A **sequential scan** is the full name for `Seq Scan`. A **parallel worker** is an extra process that helps with one query. PostgreSQL may use workers on a large table and leave them out on a small one.

Find the reading step for each table and write down its type. Then find the joins. Your server can choose any of the three join types, and the order of the tables can differ. Finally, find the aggregate and the sort above them.

**DBeaver can show it too.** Its command is **Explain Execution Plan**. I type `explain` myself, because then I can see which options I asked for.

**A common mistake:** reading the cost as milliseconds. Cost is a figure in the planner's own units, for comparing one plan with another. It is easy to miss, because both look like small decimal numbers. To catch it, look at the names: plain `explain` shows `cost`, and only a query that has run can show `actual time`. D17-Q02 puts the two side by side.

### Overkill solution

```sql
-- Step 1: how big does PostgreSQL think each table is?
select
    table_info.relname as table_name,
    cast(table_info.reltuples as bigint) as estimated_rows,
    table_info.relpages as estimated_pages
from pg_catalog.pg_class as table_info
where table_info.oid in (
    to_regclass('vl.player_payroll'),
    to_regclass('vl.player_contract'),
    to_regclass('vl.club')
)
order by
    table_info.reltuples desc,
    table_info.relname;

-- Step 2: which indexes could it choose from?
select
    table_index.tablename as table_name,
    table_index.indexname as index_name,
    table_index.indexdef as index_definition
from pg_catalog.pg_indexes as table_index
where table_index.schemaname = 'vl'
    and table_index.tablename in ('player_payroll', 'player_contract', 'club')
order by
    table_index.tablename desc,
    table_index.indexname;

-- Step 3: what is the shape of the plan, without the numbers?
explain (costs off)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;

-- Answer: the full plan, with the columns each step passes on
explain (verbose, settings)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
```

Step 1 shows what the planner starts from. `pg_catalog` is the **catalogue**, the set of tables in which PostgreSQL describes your database. In `pg_class`, each table and each index has one row. `reltuples` is the stored estimate of its rows, and `relpages` its size in **pages**, the 8 kB blocks in which PostgreSQL stores data. `to_regclass` turns a name into the ID used there.

In this run the estimates were 9,564 payroll rows, 824 contracts and 32 clubs. Payroll takes 81 pages, contracts 8 and clubs one. The installation stored these figures when it ran `analyze`, which D17-Q02 explains.

<!-- verified-output:D17-Q01:overkill-step-1 -->
| table_name | estimated_rows | estimated_pages |
| --- | ---: | ---: |
| player_payroll | 9564 | 81 |
| player_contract | 824 | 8 |
| club | 32 | 1 |

3 rows.
<!-- /verified-output -->

An **index** of the kind used here is a sorted copy of one or more columns, with pointers to the rows. It can also hold a calculation on a column. Step 2 lists the 12 that exist on these tables: three on payroll, three on contracts and six on clubs. Nine belong to a primary key or a unique constraint, and the other three were created by name. The planner may use them. It does not have to.

<!-- verified-output:D17-Q01:overkill-step-2 -->
| table_name | index_name | index_definition |
| --- | --- | --- |
| player_payroll | player_payroll_grain_uq | CREATE UNIQUE INDEX player_payroll_grain_uq ON vl.player_payroll USING btree (player_contract_id, period_id) |
| player_payroll | player_payroll_period_ix | CREATE INDEX player_payroll_period_ix ON vl.player_payroll USING btree (period_id) |
| player_payroll | player_payroll_pkey | CREATE UNIQUE INDEX player_payroll_pkey ON vl.player_payroll USING btree (player_payroll_id) |
| player_contract | player_contract_club_ix | CREATE INDEX player_contract_club_ix ON vl.player_contract USING btree (club_id, start_date, end_date) |
| player_contract | player_contract_pkey | CREATE UNIQUE INDEX player_contract_pkey ON vl.player_contract USING btree (player_contract_id) |
| player_contract | player_contract_start_uq | CREATE UNIQUE INDEX player_contract_start_uq ON vl.player_contract USING btree (player_id, start_date) |
| club | club_club_code_uq | CREATE UNIQUE INDEX club_club_code_uq ON vl.club USING btree (club_code) |
| club | club_contact_email_uq | CREATE UNIQUE INDEX club_contact_email_uq ON vl.club USING btree (contact_email) |
| club | club_home_stadium_id_uq | CREATE UNIQUE INDEX club_home_stadium_id_uq ON vl.club USING btree (home_stadium_id) |
| club | club_name_normalised_uq | CREATE UNIQUE INDEX club_name_normalised_uq ON vl.club USING btree (lower(regexp_replace(club_name, '\\s+'::text, ' '::text, 'g'::text))) |

First 10 of 12 rows.
<!-- /verified-output -->

Step 3 turns the figures off with `costs off`. What remains is the shape, which is easier to describe to someone else.

<!-- verified-output:D17-Q01:overkill-step-3 -->
```text
Sort
  Sort Key: (sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost))) DESC, club.club_id
  ->  HashAggregate
        Group Key: club.club_id
        ->  Hash Join
              Hash Cond: (contract.club_id = club.club_id)
              ->  Hash Join
                    Hash Cond: (payroll.player_contract_id = contract.player_contract_id)
                    ->  Seq Scan on player_payroll payroll
                          Filter: ((period_id >= 202601) AND (period_id <= 202612))
                    ->  Hash
                          ->  Seq Scan on player_contract contract
              ->  Hash
                    ->  Seq Scan on club
```
<!-- /verified-output -->

None of the 12 indexes appears in this plan. PostgreSQL read all three tables from end to end.

The answer is the full plan with two options. `verbose` adds an `Output:` line with the columns each step passes on. It also adds `Inner Unique: true` to both joins here: a payroll row can match one contract at most, and a contract one club. `settings` adds a `Settings:` line at the end if a setting that affects planning has been changed from its default. This run shows no such line, so none had been. If yours has one, read it before you compare the plans.

**What it costs:** one plan becomes two queries and two plans. I would keep the Standard answer for a quick look. The options are for a plan that I send to somebody who cannot see my server.

### Verified results

Both answers return a plan in one column, in the order PostgreSQL prints it. For this report PostgreSQL 16 and 18 gave the same plans, down to the last figure. Yours can still differ in its numbers or its shape.

Standard:

<!-- verified-output:D17-Q01:standard -->
```text
Sort  (cost=523.10..523.18 rows=32 width=177)
  Sort Key: (sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost))) DESC, club.club_id
  ->  HashAggregate  (cost=521.58..522.30 rows=32 width=177)
        Group Key: club.club_id
        ->  Hash Join  (cost=28.26..306.39 rows=9564 width=37)
              Hash Cond: (contract.club_id = club.club_id)
              ->  Hash Join  (cost=26.54..276.24 rows=9564 width=24)
                    Hash Cond: (payroll.player_contract_id = contract.player_contract_id)
                    ->  Seq Scan on player_payroll payroll  (cost=0.00..224.46 rows=9564 width=24)
                          Filter: ((period_id >= 202601) AND (period_id <= 202612))
                    ->  Hash  (cost=16.24..16.24 rows=824 width=8)
                          ->  Seq Scan on player_contract contract  (cost=0.00..16.24 rows=824 width=8)
              ->  Hash  (cost=1.32..1.32 rows=32 width=17)
                    ->  Seq Scan on club  (cost=0.00..1.32 rows=32 width=17)
```
<!-- /verified-output -->

Overkill:

<!-- verified-output:D17-Q01:overkill -->
```text
Sort  (cost=523.10..523.18 rows=32 width=177)
  Output: club.club_id, club.club_name, (sum(payroll.base_pay)), (sum(payroll.bonus_pay)), (sum(payroll.one_off_pay)), (sum(payroll.employer_cost)), (sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost)))
  Sort Key: (sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost))) DESC, club.club_id
  ->  HashAggregate  (cost=521.58..522.30 rows=32 width=177)
        Output: club.club_id, club.club_name, sum(payroll.base_pay), sum(payroll.bonus_pay), sum(payroll.one_off_pay), sum(payroll.employer_cost), sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost))
        Group Key: club.club_id
        ->  Hash Join  (cost=28.26..306.39 rows=9564 width=37)
              Output: club.club_id, club.club_name, payroll.base_pay, payroll.bonus_pay, payroll.one_off_pay, payroll.employer_cost
              Inner Unique: true
              Hash Cond: (contract.club_id = club.club_id)
              ->  Hash Join  (cost=26.54..276.24 rows=9564 width=24)
                    Output: payroll.base_pay, payroll.bonus_pay, payroll.one_off_pay, payroll.employer_cost, contract.club_id
                    Inner Unique: true
                    Hash Cond: (payroll.player_contract_id = contract.player_contract_id)
                    ->  Seq Scan on vl.player_payroll payroll  (cost=0.00..224.46 rows=9564 width=24)
                          Output: payroll.player_payroll_id, payroll.player_contract_id, payroll.period_id, payroll.base_pay, payroll.bonus_pay, payroll.one_off_pay, payroll.employer_cost, payroll.paid_on
                          Filter: ((payroll.period_id >= 202601) AND (payroll.period_id <= 202612))
                    ->  Hash  (cost=16.24..16.24 rows=824 width=8)
                          Output: contract.player_contract_id, contract.club_id
                          ->  Seq Scan on vl.player_contract contract  (cost=0.00..16.24 rows=824 width=8)
                                Output: contract.player_contract_id, contract.club_id
              ->  Hash  (cost=1.32..1.32 rows=32 width=17)
                    Output: club.club_id, club.club_name
                    ->  Seq Scan on vl.club  (cost=0.00..1.32 rows=32 width=17)
                          Output: club.club_id, club.club_name
```
<!-- /verified-output -->

### What it means

Start at the step that reads `player_payroll`. That is where the money comes from, and it is the largest of the three tables. The contract and club tables only add a club to each payment.

The Head of Financial Systems now has a picture to discuss: read three tables, join twice, group by club, sort. In this run on PostgreSQL 16, each table was read by a `Seq Scan`, and both joins were a `Hash Join`. A `HashAggregate` grouped the clubs, and a `Sort` put them in order. If the report ever becomes slow, the first question is which of those steps does the work.

There is one hint. The step that reads payroll has an estimated cost of 224.46, against 16.24 for contracts and 1.32 for clubs. The plan cannot settle the question yet. The figures in it are estimates, and nothing has run.

### Could we simplify or skip this?

**You can skip the join to `vl.club` if** the reader is happy with `club_id` and does not need the name. The contract already holds `club_id`, and that takes one table out of the plan.

Two rules protect the totals. The column `player_contract.club_id` cannot be NULL, and the foreign key `player_contract_club_id_fk` refuses a contract for a club that does not exist. So the inner join removes no rows. `club_id` is the primary key of `vl.club`, so the join repeats none either.

**If that were not true,** the join would be dropping or repeating payments, and removing it would change the totals with no error. Keep the join for a report that people read. The name is worth one small table.

### Try one more thing

Remove the join to `vl.club`. Take the ID from `contract.club_id`, drop the name, and change `group by` and `order by` to match. Explain it again.

To verify it, check that the plan reads two tables and has one join. In the test run that was one `Hash Join` on both versions. Then run the query without `explain`. You should have the same 32 totals in the same order as D08-Q01.

**You can now** ask for a plan without running the query, and name the steps that read, join, group and sort.

## D17-Q02 · Compare estimated and actual rows

### Purpose

**Level:** Expert · **You need:** the plan from D17-Q01

> "An estimate is a guess. Run the 2026 payroll report once. Show me what it really read at each step, next to what the database expected." — Head of Financial Systems

The measures are estimated rows, actual rows, loops and buffers for each step. An analyst compares the first two, because the planner chose the plan from its estimates.

### Before you start

- **Data:** the clean installed database, with payroll closed for all of 2026.
- **Open:** the same three tables as in D17-Q01.
- **One row represents** one line of the plan, now with the results of a real run.
- **Columns to expect:** `QUERY PLAN`.

### Your turn

Run the payroll report inside `explain`, so that each step shows its estimate and its actual figures. Ask for the buffers as well.

<details>
<summary>Hint 1</summary>

Plain `explain` does not run the query. What would PostgreSQL have to do before it could tell you how many rows each step found?

</details>

<details>
<summary>Hint 2</summary>

The options go in brackets after `explain`, separated by a comma. You need two: one runs the query and measures it, and the other counts the pages it touched.

</details>

**Check yourself:** each step that ran should have two sets of brackets, one with `cost=` and one with `actual`. The top line should show 32 actual rows, one for each club.

### Standard solution

```sql
explain (analyze, buffers)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
```

- `analyze` runs the query, measures each step, and throws the result rows away. You see the plan, not the clubs.
- `buffers` counts the pages each step used. A page that is used twice counts twice. PostgreSQL 18 includes it with `analyze` even if you leave it out. PostgreSQL 16 does not, so I write it.

**Because this form runs the query, use it with care.** A report that takes ten minutes will take about as long here. If you put `explain (analyze)` in front of an `insert`, `update` or `delete`, the rows change. Today I use it only on queries that read.

Now read one node at a time:

| Look for | What it tells you |
| --- | --- |
| `rows=` in the first brackets | The estimate, made before the query ran |
| `rows=` in the second brackets | The actual rows, as an average for each loop |
| `loops=` | How many times this step ran. Multiply the actual rows by it for the total |
| `Rows Removed by Filter` | Rows that were read and then rejected, also for each loop. The line is missing if there were none |
| `hit=` after `Buffers: shared` | Pages found in PostgreSQL's own memory |
| `read=` after `Buffers: shared` | Pages that had to be fetched from outside that memory |

A parent's buffers and time include those of its children, so do not add up every line. The `Buffers` line under `Planning` is separate. It counts the pages used to make the plan. PostgreSQL 18 prints actual rows with two decimals, and 16 prints whole numbers.

**A common mistake:** forgetting the loops. If a nested loop finds one contract for each payroll row, its inner step shows `rows=1`, with `loops=` in the thousands. That step looks tiny and may be most of the work. To catch it, multiply the two figures, and compare the total with a plain count, as Step 1 below does.

### Overkill solution

```sql
-- Step 1: how many rows should each stage hold?
select
    (
        select count(*)
        from vl.player_payroll as payroll
    ) as payroll_rows,
    (
        select count(*)
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as rows_in_period,
    count(*) as rows_after_joins,
    count(distinct club.club_id) as clubs
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612;

-- Step 2: what does the planner know about the payroll columns?
select
    column_stats.attname as column_name,
    column_stats.n_distinct as distinct_estimate,
    column_stats.null_frac as null_share
from pg_catalog.pg_stats as column_stats
where column_stats.schemaname = 'vl'
    and column_stats.tablename = 'player_payroll'
    and column_stats.attname in ('period_id', 'player_contract_id')
order by column_stats.attname;

-- Step 3: what did the planner expect, before anything ran?
explain
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;

-- Answer: the same plan with actual rows, loops and buffers, and no clock
explain (analyze, buffers, timing off, summary off)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
```

Step 1 counts the rows with ordinary queries, so I know the true figures before I open the plan. The payroll table has 9,564 rows, and all 9,564 are inside the period. The joins keep 9,564, and they belong to 32 clubs. The plans under Verified results show the same 9,564 at the step that reads payroll and at both joins, with `loops=1` each time. Look for that figure in your own plan, after multiplying by the loops.

<!-- verified-output:D17-Q02:overkill-step-1 -->
| payroll_rows | rows_in_period | rows_after_joins | clubs |
| ---: | ---: | ---: | ---: |
| 9564 | 9564 | 9564 | 32 |

1 row.
<!-- /verified-output -->

Step 2 looks at the **statistics** behind the estimates. When `analyze` runs as a statement of its own, PostgreSQL samples a table and stores a summary of its columns. The view `pg_stats` shows it. A positive `n_distinct` is an estimated number of different values. A negative one is a share of the rows, so -1 means that every value is different. The table has 12 months, and the estimate for `period_id` in this run is exactly 12. For `player_contract_id` it is 821 different contracts. Neither column has NULLs.

<!-- verified-output:D17-Q02:overkill-step-2 -->
| column_name | distinct_estimate | null_share |
| --- | ---: | ---: |
| period_id | 12 | 0 |
| player_contract_id | 821 | 0 |

2 rows.
<!-- /verified-output -->

Step 3 is plain `explain`, the estimate on its own. Compare it with the first set of brackets in the answer, line by line. In this run they are the same, because `analyze` measures the plan and does not choose another one.

<!-- verified-output:D17-Q02:overkill-step-3 -->
```text
Sort  (cost=523.10..523.18 rows=32 width=177)
  Sort Key: (sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost))) DESC, club.club_id
  ->  HashAggregate  (cost=521.58..522.30 rows=32 width=177)
        Group Key: club.club_id
        ->  Hash Join  (cost=28.26..306.39 rows=9564 width=37)
              Hash Cond: (contract.club_id = club.club_id)
              ->  Hash Join  (cost=26.54..276.24 rows=9564 width=24)
                    Hash Cond: (payroll.player_contract_id = contract.player_contract_id)
                    ->  Seq Scan on player_payroll payroll  (cost=0.00..224.46 rows=9564 width=24)
                          Filter: ((period_id >= 202601) AND (period_id <= 202612))
                    ->  Hash  (cost=16.24..16.24 rows=824 width=8)
                          ->  Seq Scan on player_contract contract  (cost=0.00..16.24 rows=824 width=8)
              ->  Hash  (cost=1.32..1.32 rows=32 width=17)
                    ->  Seq Scan on club  (cost=0.00..1.32 rows=32 width=17)
```
<!-- /verified-output -->

The answer leaves the clock out. `timing off` removes the time from each step, and `summary off` removes the planning and execution times at the end. Rows and loops remain, and they are easier to compare between two runs than milliseconds.

**What it costs:** three extra queries. Step 1 is worth it when an estimate looks wrong. Otherwise the Standard answer is enough.

### Verified results

Both answers return a plan in one column. The report behind it still returns 32 rows, and so must yours. The costs, times and buffers can differ.

Standard:

<!-- verified-output:D17-Q02:standard -->
```text
Sort  (cost=523.10..523.18 rows=32 width=177) (actual time=9.473..9.478 rows=32 loops=1)
  Sort Key: (sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost))) DESC, club.club_id
  Sort Method: quicksort  Memory: 27kB
  Buffers: shared hit=96
  ->  HashAggregate  (cost=521.58..522.30 rows=32 width=177) (actual time=9.408..9.431 rows=32 loops=1)
        Group Key: club.club_id
        Batches: 1  Memory Usage: 80kB
        Buffers: shared hit=90
        ->  Hash Join  (cost=28.26..306.39 rows=9564 width=37) (actual time=0.240..4.701 rows=9564 loops=1)
              Hash Cond: (contract.club_id = club.club_id)
              Buffers: shared hit=90
              ->  Hash Join  (cost=26.54..276.24 rows=9564 width=24) (actual time=0.209..3.105 rows=9564 loops=1)
                    Hash Cond: (payroll.player_contract_id = contract.player_contract_id)
                    Buffers: shared hit=89
                    ->  Seq Scan on player_payroll payroll  (cost=0.00..224.46 rows=9564 width=24) (actual time=0.005..1.035 rows=9564 loops=1)
                          Filter: ((period_id >= 202601) AND (period_id <= 202612))
                          Buffers: shared hit=81
                    ->  Hash  (cost=16.24..16.24 rows=824 width=8) (actual time=0.188..0.189 rows=824 loops=1)
                          Buckets: 1024  Batches: 1  Memory Usage: 41kB
                          Buffers: shared hit=8
                          ->  Seq Scan on player_contract contract  (cost=0.00..16.24 rows=824 width=8) (actual time=0.004..0.077 rows=824 loops=1)
                                Buffers: shared hit=8
              ->  Hash  (cost=1.32..1.32 rows=32 width=17) (actual time=0.019..0.019 rows=32 loops=1)
                    Buckets: 1024  Batches: 1  Memory Usage: 10kB
                    Buffers: shared hit=1
                    ->  Seq Scan on club  (cost=0.00..1.32 rows=32 width=17) (actual time=0.008..0.011 rows=32 loops=1)
                          Buffers: shared hit=1
Planning:
  Buffers: shared hit=381
Planning Time: 1.225 ms
Execution Time: 9.602 ms
```
<!-- /verified-output -->

Overkill:

<!-- verified-output:D17-Q02:overkill -->
```text
Sort  (cost=523.10..523.18 rows=32 width=177) (actual rows=32 loops=1)
  Sort Key: (sum((((payroll.base_pay + payroll.bonus_pay) + payroll.one_off_pay) + payroll.employer_cost))) DESC, club.club_id
  Sort Method: quicksort  Memory: 27kB
  Buffers: shared hit=93
  ->  HashAggregate  (cost=521.58..522.30 rows=32 width=177) (actual rows=32 loops=1)
        Group Key: club.club_id
        Batches: 1  Memory Usage: 80kB
        Buffers: shared hit=90
        ->  Hash Join  (cost=28.26..306.39 rows=9564 width=37) (actual rows=9564 loops=1)
              Hash Cond: (contract.club_id = club.club_id)
              Buffers: shared hit=90
              ->  Hash Join  (cost=26.54..276.24 rows=9564 width=24) (actual rows=9564 loops=1)
                    Hash Cond: (payroll.player_contract_id = contract.player_contract_id)
                    Buffers: shared hit=89
                    ->  Seq Scan on player_payroll payroll  (cost=0.00..224.46 rows=9564 width=24) (actual rows=9564 loops=1)
                          Filter: ((period_id >= 202601) AND (period_id <= 202612))
                          Buffers: shared hit=81
                    ->  Hash  (cost=16.24..16.24 rows=824 width=8) (actual rows=824 loops=1)
                          Buckets: 1024  Batches: 1  Memory Usage: 41kB
                          Buffers: shared hit=8
                          ->  Seq Scan on player_contract contract  (cost=0.00..16.24 rows=824 width=8) (actual rows=824 loops=1)
                                Buffers: shared hit=8
              ->  Hash  (cost=1.32..1.32 rows=32 width=17) (actual rows=32 loops=1)
                    Buckets: 1024  Batches: 1  Memory Usage: 10kB
                    Buffers: shared hit=1
                    ->  Seq Scan on club  (cost=0.00..1.32 rows=32 width=17) (actual rows=32 loops=1)
                          Buffers: shared hit=1
Planning:
  Buffers: shared hit=28
```
<!-- /verified-output -->

**Reading this run.** Start with the three tables. Each was read by a `Seq Scan`, and each estimate was exact: 9,564, 824 and 32. The scans used 81, 8 and 1 pages, which makes the 90 on the aggregate line. All of them were `hit`, so nothing had to be fetched from outside PostgreSQL's memory.

The top line says 96 buffers in the first plan and 93 in the second. The same report on the same server need not give the same count twice. I do not read much into a gap of three pages.

PostgreSQL 18 chose the same steps, with the same estimates, actual rows and buffers for the report itself. Its times, its pages for planning and the memory of the `HashAggregate` were different.

### What it means

Find the step that reads `player_payroll`. In this run it is a `Seq Scan` with 9,564 rows expected and 9,564 found. The report needs all 9,564 rows of that table to produce 32 totals, about 299 payments for each club. The date filter removes nothing, because the table holds only 2026.

So an index on the month cannot reduce the rows. One exists, `player_payroll_period_ix`, and it can only lead to the same 9,564 rows. PostgreSQL read the whole table instead, all 81 pages of it. That is a sensible choice and not a fault.

Then compare the estimates. Here they match the actual rows at every step, from 9,564 at the scan to 32 at the top, so the planner had good information. If yours are ten times apart or more, I would refresh the statistics before I touched the query. A single run says little about time: the first run may fetch pages that the second finds in memory.

### Could we simplify or skip this?

**You can skip the row counts in Step 1 if** the joins cannot add or remove rows. Here they cannot. The foreign keys `player_payroll_player_contract_id_fk` and `player_contract_club_id_fk` guarantee a match, neither column can be NULL, and both joins look up a primary key.

**If that were not true,** the counts below and above a join could differ, and the plan alone would not say whether that was right. Keep Step 1 for any join to a table that can hold several matching rows.

### Try one more thing

Change the filter to `payroll.period_id = 202612` and run the Standard answer again. Check whether the way PostgreSQL reads `player_payroll` has changed, and compare the buffers of that step with 81.

To verify the rows, count them:

```sql
select count(*) as december_rows
from vl.player_payroll
where period_id = 202612;
```

You should get 797, one twelfth of the table. The step that reads payroll should show the same total, after multiplying by the loops.

In the test run, both versions switched to `player_payroll_period_ix`, with a `Bitmap Index Scan` under a `Bitmap Heap Scan`. The estimate was 797 and so was the actual figure. But that step used 83 buffers, two more than reading the whole table, because December rows sit on all 81 pages. An index in the plan does not always mean fewer pages. D17-Q05 comes back to this.

**You can now** compare an estimate with what happened, and explain why `explain (analyze)` must be used with care.

## D17-Q03 · Add an index in a disposable schema

### Purpose

**Level:** Expert · **You need:** the list of indexes from D17-Q01, and `generate_series` from D11-Q01

> "On a match day we keep asking about one gate at one match, and the scan list will only grow. Try an index that serves that question. Do it somewhere safe, and show me that you can take it away again." — Head of Matchday Operations

The measure is which indexes exist, before, during and after the test. An analyst tries an index on a practice copy first, because on a live table each new row takes more work once the index is there.

### Before you start

- **Data:** the clean installed database. The practice table is built from its 125 fixtures.
- **Open:** `vl.fixture`. The table `vl_lab.ticket_scan` does not exist yet.
- **One row represents** one invented scan of a ticket at a gate in `vl_lab.ticket_scan`, and one index in the answer.
- **Columns to expect:** `index_name`, `index_definition`.
- **What will change:** a schema, a table of 500,000 rows and an index are created inside a transaction. Nothing in `vl` changes.
- **How to reset:** the last line, `rollback;`, removes all of it. If the script stops early, run `rollback;` on its own.

A **transaction** is a group of statements that succeed or fail together. `begin` opens it. `rollback` cancels everything since then, and `commit` would keep it. Day 18 looks at transactions more closely.

The scans are made up by arithmetic, so everyone gets the same rows. They do not agree with the attendance figures of the course, and they are not meant to.

### Your turn

Inside a transaction, build the scan table in a new schema called `vl_lab`. Add one index for questions about one gate at one match. List the indexes on the table, then roll everything back.

<details>
<summary>Hint 1</summary>

The question fixes two columns to one value each. Could one index cover both?

</details>

<details>
<summary>Hint 2</summary>

`create index name on table (first_column, second_column)` keeps the entries sorted by the first column, and by the second within it. Put the match first, so that the index also suits a question about a whole match.

</details>

**Check yourself:** you should see two indexes inside the transaction, one for the primary key and one of your own. After the rollback there should be no `vl_lab` schema at all.

### Standard solution

Select the whole block, from `begin;` to `rollback;`, and choose **SQL Editor > Execute SQL script**.

```sql
begin;

-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

-- Add an index for one gate at one match
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Answer: the indexes on the lab table, inside the transaction
select
    indexname as index_name,
    indexdef as index_definition
from pg_catalog.pg_indexes
where schemaname = 'vl_lab'
order by indexname;

rollback;
```

- `begin` opens the transaction, so that one `rollback` can undo every step below it.
- `drop schema if exists ... cascade` clears an earlier practice run. If there is none, PostgreSQL gives a notice and carries on.
- `create schema` and `create table` make the empty table. `scan_id` is its primary key, which gives it one index already.
- `match_list` numbers the 125 fixtures from 0 to 124. `%` gives the remainder of a division, so the scans take each match in turn.
- Every match gets 4,000 scans, shared between 20 gates. That makes 200 for each gate at each match.
- `create index` names the index, the table and the two columns.
- `analyze` samples the new table and stores its statistics. Without them the planner has less to go on.
- The answer reads `pg_indexes`, the catalogue view of indexes.

**Which questions does this index serve?** Its entries are sorted by match, then by gate. All the entries for gate 3 at match 1007 sit together, and so do all the entries for match 1007. The entries for gate 3 at every match are spread through the whole index, so that filter has no single place to go. D17-Q05 shows what two versions of PostgreSQL did with that filter.

**A common mistake:** treating a new index as proof of a faster query. The index exists, the script gave no error, and it is easy to stop there. The planner may still not use it. To catch it, look for the index name in the plan of the query it was made for, as D17-Q04 does.

### Overkill solution

Run this one as a script too, from `begin;` to the final `rollback;`.

```sql
begin;

-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

analyze vl_lab.ticket_scan;

-- Step 1: what share of the table does the filter want?
select
    count(*) as rows_in_table,
    count(*) filter (
        where scan.fixture_id = 1007
            and scan.entry_gate = 3
    ) as rows_wanted,
    round(
        100.0 * count(*) filter (
            where scan.fixture_id = 1007
                and scan.entry_gate = 3
        ) / count(*),
        2
    ) as percent_wanted
from vl_lab.ticket_scan as scan;

-- Step 2: which indexes exist already?
select
    lab_index.indexname as index_name,
    lab_index.indexdef as index_definition
from pg_catalog.pg_indexes as lab_index
where lab_index.schemaname = 'vl_lab'
order by lab_index.indexname;

-- Add an index for one gate at one match
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 3: how much space does the new index take?
select
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan')) as table_size,
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan_fixture_gate_ix')) as index_size;

-- Practise removing the index alone, with a way back
savepoint before_drop;

drop index vl_lab.ticket_scan_fixture_gate_ix;

-- Step 4: did dropping the index touch the rows?
select
    (
        select count(*)
        from vl_lab.ticket_scan as scan
    ) as rows_in_table,
    (
        select count(*)
        from pg_catalog.pg_indexes as lab_index
        where lab_index.schemaname = 'vl_lab'
    ) as indexes_left;

rollback to savepoint before_drop;

-- Answer: the indexes on the lab table, with the new one back
select
    lab_index.indexname as index_name,
    lab_index.indexdef as index_definition
from pg_catalog.pg_indexes as lab_index
where lab_index.schemaname = 'vl_lab'
order by lab_index.indexname;

rollback;
```

Step 1 asks whether an index makes sense before I build it. **Selectivity** is the share of the rows that a filter keeps. This one keeps 200 of 500,000, or 0.04%, so it is very selective.

<!-- verified-output:D17-Q03:overkill-step-1 -->
| rows_in_table | rows_wanted | percent_wanted |
| ---: | ---: | ---: |
| 500000 | 200 | 0.04 |

1 row.
<!-- /verified-output -->

Step 2 lists the indexes that exist already. There is one, `ticket_scan_pkey`, on `scan_id`. It cannot find a match or a gate.

<!-- verified-output:D17-Q03:overkill-step-2 -->
| index_name | index_definition |
| --- | --- |
| ticket_scan_pkey | CREATE UNIQUE INDEX ticket_scan_pkey ON vl_lab.ticket_scan USING btree (scan_id) |

1 row.
<!-- /verified-output -->

Step 3 shows the price in space. The new index is about a sixth of the size of the table. PostgreSQL 16 and 18 gave the same two sizes. Yours could be slightly different.

<!-- verified-output:D17-Q03:overkill-step-3 -->
| table_size | index_size |
| --- | --- |
| 21 MB | 3376 kB |

1 row.
<!-- /verified-output -->

Step 4 practises the removal. A **savepoint** is a marker inside a transaction that you can return to. After `drop index` the table still has its 500,000 rows, and one index is left. `rollback to savepoint` then brings the index back, without cancelling the rest.

<!-- verified-output:D17-Q03:overkill-step-4 -->
| rows_in_table | indexes_left |
| ---: | ---: |
| 500000 | 1 |

1 row.
<!-- /verified-output -->

So there are three ways out: `drop index` for one index, `drop schema ... cascade` for the whole lab, and `rollback` for everything since `begin`.

**What it costs:** four extra queries and one savepoint. Step 1 is the one I would keep, because it can tell me not to build the index.

### Verified results

Both answers return two rows and two columns, sorted by `index_name`.

Standard:

<!-- verified-output:D17-Q03:standard -->
| index_name | index_definition |
| --- | --- |
| ticket_scan_fixture_gate_ix | CREATE INDEX ticket_scan_fixture_gate_ix ON vl_lab.ticket_scan USING btree (fixture_id, entry_gate) |
| ticket_scan_pkey | CREATE UNIQUE INDEX ticket_scan_pkey ON vl_lab.ticket_scan USING btree (scan_id) |

2 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D17-Q03:overkill -->
| index_name | index_definition |
| --- | --- |
| ticket_scan_fixture_gate_ix | CREATE INDEX ticket_scan_fixture_gate_ix ON vl_lab.ticket_scan USING btree (fixture_id, entry_gate) |
| ticket_scan_pkey | CREATE UNIQUE INDEX ticket_scan_pkey ON vl_lab.ticket_scan USING btree (scan_id) |

2 rows.
<!-- /verified-output -->

The rollback matters as much as the answer. This query counts what is in the lab schema:

```sql
select
    (
        select count(*)
        from pg_catalog.pg_namespace
        where nspname = 'vl_lab'
    ) as lab_schemas,
    (
        select count(*)
        from pg_catalog.pg_tables
        where schemaname = 'vl_lab'
    ) as lab_tables,
    (
        select count(*)
        from pg_catalog.pg_indexes
        where schemaname = 'vl_lab'
    ) as lab_indexes;
```

Inside the transaction it finds one schema, one table and two indexes:

<!-- verified-output:D17-Q03:standard-check-inside -->
| lab_schemas | lab_tables | lab_indexes |
| ---: | ---: | ---: |
| 1 | 1 | 2 |

1 row.
<!-- /verified-output -->

After the rollback all three counts are 0:

<!-- verified-output:D17-Q03:standard-check-after -->
| lab_schemas | lab_tables | lab_indexes |
| ---: | ---: | ---: |
| 0 | 0 | 0 |

1 row.
<!-- /verified-output -->

### What it means

Read the row for `ticket_scan_fixture_gate_ix`. Its definition ends with the two columns in brackets, the match first and the gate second. That order says which questions it was built for.

The Head of Matchday Operations can see a trial that left nothing behind. The decision to add the index to a real table is still open, because nobody has yet shown that it helps.

A practice run also has a limit. On a live table, a plain `create index` makes anyone who wants to change a row wait until it has finished. PostgreSQL has `create index concurrently` for that case. It does more work, and it cannot run inside a transaction.

### Could we simplify or skip this?

**You can skip a new index if** an existing one already starts with the columns in your filter. Payroll is an example. The unique constraint `player_payroll_grain_uq` covers `player_contract_id` and then `period_id`, and PostgreSQL built an index to enforce it. A question about one contract is already served.

The list in Step 2 of D17-Q01 proves it: read the column order in `index_definition`. **If that were not true,** the server might have to read the whole table to find one contract's payments. A second index on the same columns would add cost and little else. Check the list before each new index.

### Try one more thing

Swap the two columns in the Standard answer, so that the index starts with `entry_gate`. Decide which question it now serves best. This variation was not part of the test run, so I give no result for it.

To verify it, read the order of the columns at the end of `index_definition`. Say which entries now sit together: those of one gate, or those of one match? Then run the count of lab objects above to check that the rollback left nothing behind.

**You can now** create an index for a named question, and remove it in three different ways.

## D17-Q04 · Compare plans before and after the index

### Purpose

**Level:** Expert · **You need:** reading actual rows, loops and buffers from D17-Q02, and the index from D17-Q03

> "Show me the scans at gate 3 for match 1007, with and without your index. I want to see that the answer is the same, and what changed in the work." — Head of Matchday Operations

The measures are the number of scans, and the average number of seconds that people arrived before kick-off. The comparison is between two plans for the same question. An analyst checks the answer first, because a faster wrong answer is no use.

### Before you start

- **Data:** the clean installed database. The exercise builds its own copy of `vl_lab.ticket_scan`.
- **Open:** nothing yet. The table exists only while the exercise runs.
- **One row represents** one line in each plan, and the whole question in the answer.
- **Columns to expect:** `QUERY PLAN` in the two plans, then `scans` and `average_seconds_early`.
- **What will change:** the schema `vl_lab` is created and then dropped. There is no transaction this time, so each step is saved as it runs.
- **How to reset:** the last line drops the schema. If you stop early, run `drop schema if exists vl_lab cascade;`.

### Your turn

Build the table without the index. Get the plan and the answer for gate 3 at match 1007. Add the index, then get both again.

<details>
<summary>Hint 1</summary>

If two things change between your two plans, which one made the difference? Keep the question word for word the same.

</details>

<details>
<summary>Hint 2</summary>

Use `explain (analyze, buffers)` and then the same query without it. Put `create index` and `analyze` between the two pairs.

</details>

**Check yourself:** both answers should show 200 scans and an average of 3606.00 seconds.

### Standard solution

Run it one statement at a time the first time, so that you can read each plan before you go on. To run it all, select the block and choose **SQL Editor > Execute SQL script**.

```sql
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

analyze vl_lab.ticket_scan;

-- Step 1: the plan before the index
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Step 2: the answer before the index
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Add the index
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 3: the plan after the index
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Answer: the same question, after the index
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Remove the lab
drop schema vl_lab cascade;
```

- The first part builds the table from D17-Q03, without the new index.
- Step 1 measures the question, and Step 2 returns its answer. They are two separate runs, because `explain (analyze)` does not show the result.
- `create index` is the only change to the table. The second `analyze` takes a new sample, so the estimates can move a little too.
- Step 3 and the answer repeat the same two statements.
- `drop schema ... cascade` removes the schema and everything in it.

**What to look for in Step 1.** The table has no index on the match or the gate, so PostgreSQL has to read all 500,000 rows. In this run it used a `Parallel Seq Scan` with a `Gather` above it. Yours may show a plain `Seq Scan`. Look at `Rows Removed by Filter`. Across all loops it should come to about 499,800, which is every row except the 200 you want.

With parallel workers, that line and both `rows=` figures are for each process. Multiply the actual rows by `loops=` before you compare them with 200. An average is rounded, so the total can be slightly off.

<!-- verified-output:D17-Q04:standard-step-1 -->
```text
Finalize Aggregate  (cost=8115.48..8115.49 rows=1 width=40) (actual time=27.497..31.090 rows=1 loops=1)
  Buffers: shared hit=2703
  ->  Gather  (cost=8115.36..8115.47 rows=1 width=40) (actual time=27.373..31.077 rows=2 loops=1)
        Workers Planned: 1
        Workers Launched: 1
        Buffers: shared hit=2703
        ->  Partial Aggregate  (cost=7115.36..7115.37 rows=1 width=40) (actual time=24.786..24.787 rows=1 loops=2)
              Buffers: shared hit=2703
              ->  Parallel Seq Scan on ticket_scan  (cost=0.00..7114.76 rows=119 width=4) (actual time=0.029..24.759 rows=100 loops=2)
                    Filter: ((fixture_id = 1007) AND (entry_gate = 3))
                    Rows Removed by Filter: 249900
                    Buffers: shared hit=2703
Planning:
  Buffers: shared hit=44
Planning Time: 0.176 ms
Execution Time: 31.121 ms
```
<!-- /verified-output -->

**Reading this run.** One worker helped the main process, so `loops=2`. Each found 100 rows and removed 249,900, which makes 200 kept and 499,800 rejected. Each process added up its own rows in the `Partial Aggregate`, and the `Finalize Aggregate` put the two parts together. The scan used 2,703 buffers.

The estimate of 119 needs care. It is also for each process, but with one worker PostgreSQL divides the total by 1.7 and not by 2. It expects the main process to spend part of its time collecting rows. So 119 stands for about 202 rows in all, close to the real 200. PostgreSQL 18 chose the same steps, with an estimate of 118 and the same 2,703 buffers.

Your plan may look different. The answer must not:

<!-- verified-output:D17-Q04:standard-step-2 -->
| scans | average_seconds_early |
| ---: | ---: |
| 200 | 3606.00 |

1 row.
<!-- /verified-output -->

**What to look for in Step 3.** Search the plan for `ticket_scan_fixture_gate_ix`.

- **If it is there,** the planner chose the index, as it did in this run. Here the step is a `Bitmap Index Scan` under a `Bitmap Heap Scan`. Yours may be an `Index Scan`. Compare the first `Buffers` line, near the top of the plan, with the one from Step 1.
- **If it is not there,** the planner judged another way cheaper. That did not happen on PostgreSQL 16 or 18 in the test run. Check that `analyze` ran after the rows were loaded, and that the filter still names both columns.

The filter keeps 0.04% of the rows, which gives the index a good chance. It is still the planner's choice, and not a guarantee.

<!-- verified-output:D17-Q04:standard-step-3 -->
```text
Aggregate  (cost=610.71..610.72 rows=1 width=40) (actual time=0.420..0.420 rows=1 loops=1)
  Buffers: shared hit=203 read=3
  ->  Bitmap Heap Scan on ticket_scan  (cost=6.40..609.74 rows=193 width=4) (actual time=0.089..0.384 rows=200 loops=1)
        Recheck Cond: ((fixture_id = 1007) AND (entry_gate = 3))
        Heap Blocks: exact=200
        Buffers: shared hit=203 read=3
        ->  Bitmap Index Scan on ticket_scan_fixture_gate_ix  (cost=0.00..6.35 rows=193 width=0) (actual time=0.064..0.065 rows=200 loops=1)
              Index Cond: ((fixture_id = 1007) AND (entry_gate = 3))
              Buffers: shared hit=3 read=3
Planning:
  Buffers: shared hit=11 read=1
Planning Time: 0.188 ms
Execution Time: 0.450 ms
```
<!-- /verified-output -->

**Reading this run.** The index named the places of the 200 rows, and the `Bitmap Heap Scan` fetched them from 200 pages of the table. The index itself took six more. That makes 206 buffers, 203 `hit` and 3 `read`, where Step 1 used 2,703. The planner expected 193 rows and found 200. The `Gather` has gone too, so one process did all the work.

PostgreSQL 18 chose the same steps and also used 206 buffers. It expected 200 rows. It prints one extra line, `Index Searches: 1`.

**A common mistake:** comparing two execution times and reporting the difference as the gain. The first run of a query may have to fetch pages that later runs find in memory. The second plan can then look faster for a reason that has nothing to do with the index. It is easy to miss, because the time is the last line and the easiest to quote. To catch it, run each plan twice, and compare the total of `hit` and `read`. That total counts pages used, wherever they were. Here it fell from 2,703 to 206, and no clock was needed to see it.

### Overkill solution

```sql
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

analyze vl_lab.ticket_scan;

-- Step 1: which server and which settings produced these plans?
select
    current_setting('server_version') as server_version,
    current_setting('shared_buffers') as shared_buffers,
    current_setting('random_page_cost') as random_page_cost,
    current_setting('max_parallel_workers_per_gather') as workers_per_gather;

-- Step 2: what do the statistics say about the two filter columns?
select
    column_stats.attname as column_name,
    column_stats.n_distinct as distinct_estimate
from pg_catalog.pg_stats as column_stats
where column_stats.schemaname = 'vl_lab'
    and column_stats.tablename = 'ticket_scan'
    and column_stats.attname in ('fixture_id', 'entry_gate')
order by column_stats.attname;

-- Keep the answer from before the index
create table vl_lab.answer_before as
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Step 3: the plan before the index, without the clock
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Add the index
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 4: the plan after the index, without the clock
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Answer: did the index change the answer?
with answer_after as (
    select
        count(*) as scans,
        round(avg(scan.seconds_early), 2) as average_seconds_early
    from vl_lab.ticket_scan as scan
    where scan.fixture_id = 1007
        and scan.entry_gate = 3
)
select
    answer_before.scans as scans_before,
    answer_after.scans as scans_after,
    answer_before.average_seconds_early as average_before,
    answer_after.average_seconds_early as average_after,
    case
        when answer_before.scans = answer_after.scans
            and answer_before.average_seconds_early = answer_after.average_seconds_early then 'yes'
        else 'no'
    end as same_answer
from vl_lab.answer_before as answer_before
cross join answer_after;

-- Remove the lab
drop schema vl_lab cascade;
```

Step 1 records the conditions, because a plan without them is hard to compare later. The version matters, and so do three settings:

- `shared_buffers` is the memory PostgreSQL keeps for pages.
- `random_page_cost` is the planner's price for jumping to one page.
- `max_parallel_workers_per_gather` is the most workers one `Gather` may use.

<!-- verified-output:D17-Q04:overkill-step-1 -->
| server_version | shared_buffers | random_page_cost | workers_per_gather |
| --- | --- | ---: | ---: |
| 16.16 (Debian 16.16-1.pgdg13+1) | 128MB | 4 | 2 |

1 row.
<!-- /verified-output -->

Step 2 shows the statistics. There are 125 matches and 20 gates in the table, and both estimates are exact in this run. The planner can combine the two columns: 500,000 rows divided by 125 and then by 20 is 200. Its estimates below come close to that, but not to the row. They rest on a sample, and each `analyze` takes a new one. In a parallel step the estimate is for each process, so it is lower.

<!-- verified-output:D17-Q04:overkill-step-2 -->
| column_name | distinct_estimate |
| --- | ---: |
| entry_gate | 20 |
| fixture_id | 125 |

2 rows.
<!-- /verified-output -->

`create table ... as` then saves the first answer in the lab. It also means that the query has run once before the first plan is measured.

Steps 3 and 4 are the two plans without the clock. Rows, loops and buffers are what I want to compare. In Step 3 the scan expected 118 rows for each process and found 100, twice.

<!-- verified-output:D17-Q04:overkill-step-3 -->
```text
Finalize Aggregate  (cost=8115.47..8115.48 rows=1 width=40) (actual rows=1 loops=1)
  Buffers: shared hit=2703
  ->  Gather  (cost=8115.35..8115.46 rows=1 width=40) (actual rows=2 loops=1)
        Workers Planned: 1
        Workers Launched: 1
        Buffers: shared hit=2703
        ->  Partial Aggregate  (cost=7115.35..7115.36 rows=1 width=40) (actual rows=1 loops=2)
              Buffers: shared hit=2703
              ->  Parallel Seq Scan on ticket_scan scan  (cost=0.00..7114.76 rows=118 width=4) (actual rows=100 loops=2)
                    Filter: ((fixture_id = 1007) AND (entry_gate = 3))
                    Rows Removed by Filter: 249900
                    Buffers: shared hit=2703
```
<!-- /verified-output -->

<!-- verified-output:D17-Q04:overkill-step-4 -->
```text
Aggregate  (cost=605.01..605.02 rows=1 width=40) (actual rows=1 loops=1)
  Buffers: shared hit=203 read=3
  ->  Bitmap Heap Scan on ticket_scan scan  (cost=6.38..604.05 rows=191 width=4) (actual rows=200 loops=1)
        Recheck Cond: ((fixture_id = 1007) AND (entry_gate = 3))
        Heap Blocks: exact=200
        Buffers: shared hit=203 read=3
        ->  Bitmap Index Scan on ticket_scan_fixture_gate_ix  (cost=0.00..6.33 rows=191 width=0) (actual rows=200 loops=1)
              Index Cond: ((fixture_id = 1007) AND (entry_gate = 3))
              Buffers: shared hit=3 read=3
Planning:
  Buffers: shared hit=11 read=1
```
<!-- /verified-output -->

In Step 4 the planner expected 191 rows, and the index led to 200. The buffers are the same as in the Standard run: 2,703 before and 206 after. PostgreSQL 18 gave the same two totals.

The answer puts the saved figures beside the new ones and compares them in SQL, so that nobody has to do it by eye.

**What it costs:** a second table for the saved answer, and two more queries about the server and the statistics. I would record Step 1 every time I share a plan. The saved answer is worth it when a result has many rows and cannot be checked at a glance.

### Verified results

The Standard answer returns one row and two columns. The Overkill answer returns one row with both sets of figures, and `same_answer` says `yes`.

Standard:

<!-- verified-output:D17-Q04:standard -->
| scans | average_seconds_early |
| ---: | ---: |
| 200 | 3606.00 |

1 row.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D17-Q04:overkill -->
| scans_before | scans_after | average_before | average_after | same_answer |
| ---: | ---: | ---: | ---: | --- |
| 200 | 200 | 3606.00 | 3606.00 | yes |

1 row.
<!-- /verified-output -->

### What it means

Gate 3 had 200 scans for match 1007, on average 3,606 seconds before kick-off. That is about an hour. The figure is the same with and without the index, because an index changes how rows are found and not which rows match.

What the index can change is the work. In this run on PostgreSQL 16 it did:

| | Before the index | After the index |
| --- | --- | --- |
| How the table was read | `Parallel Seq Scan` | `Bitmap Heap Scan`, led by the new index |
| Rows it had to look at | 500,000 | 200 |
| Buffers for the whole query | 2,703 | 206 |

Write down the same three things from your own two plans. Those are the figures to give the Head of Matchday Operations, with the version and settings beside them.

The limit is that this is one question on one server, on invented data that nobody else was using. A busy server with less free memory can behave differently.

### Could we simplify or skip this?

**You can skip the second `analyze` if** the index is on plain columns and the rows have not changed since the first one. Statistics describe the columns of the table, and they were already stored before the index existed. The view `pg_stats` lists them by table and column.

**If that were not true,** the planner could be working from old or missing statistics, and could choose a poor plan. There would be no error. The clue would be a gap between estimated and actual rows. After a large load, or for an index on a calculation such as `lower(club_name)`, run `analyze`. I keep it in the script, because it is quick and I may add rows later.

### Try one more thing

The course's own tables are small. Try a selective question on one of them:

```sql
explain (analyze, buffers)
select
    fixture_id,
    match_date,
    group_code
from vl.fixture
where fixture_id = 1007;
```

`vl.fixture` has a primary key on `fixture_id`, so an index exists. It also has only 125 rows. Look at which kind of scan your server chose. In the test run, both versions left the index alone and used a `Seq Scan`. It rejected 124 rows, kept one and used 2 buffers. The whole table is only two pages, so an index has almost nothing to save.

To verify it, check that the top line shows one actual row. This statement only reads, so there is nothing to clean up.

**You can now** compare two plans fairly, and show that the answer stayed the same.

## D17-Q05 · Write a performance diagnosis

### Purpose

**Level:** Expert · **You need:** the plans from D17-Q04, and percentages from D03-Q03

> "Do we add this index to the live system or not? Give me half a page. Say what you measured, what the index costs us, and when it will not help." — Head of Matchday Operations

The measures are the share of rows each filter keeps, the plan for each, and the space the index takes. An analyst writes the diagnosis in words, because the person who decides may not read a plan.

### Before you start

- **Data:** the clean installed database. The exercise builds its own copy of `vl_lab.ticket_scan`, with the index.
- **Open:** your notes from D17-Q04.
- **One row represents** one filter in the answer.
- **Columns to expect:** `filter_used`, `rows_kept`, `percent_of_table`.
- **What will change:** the schema `vl_lab` is created and then dropped.
- **How to reset:** the last line drops the schema. If you stop early, run `drop schema if exists vl_lab cascade;`.

### Your turn

Collect the evidence for two filters: gate 3 at match 1007, and all scans at gates 1 to 18. Get the plan for each, the size of the index, and the share of the table each filter keeps. Then write your diagnosis.

<details>
<summary>Hint 1</summary>

There are 20 gates. If you want the scans from 18 of them, how much of the table do you need?

</details>

<details>
<summary>Hint 2</summary>

Run `explain (analyze, buffers)` once for each filter. For the shares, divide the rows a filter keeps by the rows in the table. Stack the two results with `union all`.

</details>

**Check yourself:** the narrow filter should keep 200 rows and the wide one 450,000.

### Standard solution

```sql
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 1: the plan for a narrow filter
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Step 2: the plan for a wide filter
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where entry_gate <= 18;

-- Step 3: what the index costs in space
select
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan')) as table_size,
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan_fixture_gate_ix')) as index_size;

-- Answer: how much of the table does each filter keep?
select
    'one gate at one match' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3
union all
select
    'gates 1 to 18' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan
where entry_gate <= 18
order by rows_kept;

-- Remove the lab
drop schema vl_lab cascade;
```

- The build is the same as before, with the index in place from the start.
- Steps 1 and 2 ask the same question with two filters, so only the filter differs.
- `pg_relation_size` returns the size in bytes, and `pg_size_pretty` makes it readable.
- The answer has one row for each filter. `100.0` makes the division keep its decimals.

Step 1 is the narrow filter. Find out whether the index is named, and compare the estimated and actual rows.

<!-- verified-output:D17-Q05:standard-step-1 -->
```text
Aggregate  (cost=650.28..650.30 rows=1 width=40) (actual time=0.345..0.346 rows=1 loops=1)
  Buffers: shared hit=203 read=3
  ->  Bitmap Heap Scan on ticket_scan  (cost=6.55..649.24 rows=208 width=4) (actual time=0.065..0.320 rows=200 loops=1)
        Recheck Cond: ((fixture_id = 1007) AND (entry_gate = 3))
        Heap Blocks: exact=200
        Buffers: shared hit=203 read=3
        ->  Bitmap Index Scan on ticket_scan_fixture_gate_ix  (cost=0.00..6.50 rows=208 width=0) (actual time=0.044..0.044 rows=200 loops=1)
              Index Cond: ((fixture_id = 1007) AND (entry_gate = 3))
              Buffers: shared hit=3 read=3
Planning:
  Buffers: shared hit=41 read=1
Planning Time: 0.210 ms
Execution Time: 0.371 ms
```
<!-- /verified-output -->

In this run the index is named. The planner expected 208 rows and found 200, and the query used 206 buffers. PostgreSQL 18 chose the same steps, expected 198 rows and also used 206.

Step 2 is the wide filter. It needs 450,000 of the 500,000 rows. **Here, reading the whole table is the right outcome.** The index holds the match and the gate, but not `seconds_early`. Each matching row would still have to be fetched from the table. Going through the index would add work to a job that needs nearly every row.

<!-- verified-output:D17-Q05:standard-step-2 -->
```text
Finalize Aggregate  (cost=8701.50..8701.51 rows=1 width=40) (actual time=61.250..65.201 rows=1 loops=1)
  Buffers: shared hit=2703
  ->  Gather  (cost=8701.38..8701.49 rows=1 width=40) (actual time=61.096..65.185 rows=2 loops=1)
        Workers Planned: 1
        Workers Launched: 1
        Buffers: shared hit=2703
        ->  Partial Aggregate  (cost=7701.38..7701.39 rows=1 width=40) (actual time=58.766..58.767 rows=1 loops=2)
              Buffers: shared hit=2703
              ->  Parallel Seq Scan on ticket_scan  (cost=0.00..6379.47 rows=264382 width=4) (actual time=0.013..35.019 rows=225000 loops=2)
                    Filter: (entry_gate <= 18)
                    Rows Removed by Filter: 25000
                    Buffers: shared hit=2703
Planning:
  Buffers: shared hit=3
Planning Time: 0.053 ms
Execution Time: 65.229 ms
```
<!-- /verified-output -->

In this run the index exists, and the plan does not mention it. PostgreSQL used a `Parallel Seq Scan` and 2,703 buffers. Two processes each kept 225,000 rows and removed 25,000. The estimate was 264,382 for each process. Multiplied by 1.7, as in D17-Q04, that is about 449,000 against a true 450,000. PostgreSQL 18 chose the same steps and used the same number of buffers.

Step 3 is the space the index takes: 3,376 kB beside a table of 21 MB. That is only part of its cost. Each new scan at a turnstile must also be added to the index. Nothing here measures that part.

<!-- verified-output:D17-Q05:standard-step-3 -->
| table_size | index_size |
| --- | --- |
| 21 MB | 3376 kB |

1 row.
<!-- /verified-output -->

**A common mistake:** reading `Seq Scan` as a fault, and adding an index to make it go away. It is easy to do, because the narrow filter seems to teach exactly that lesson. To catch it, work out the share of rows the filter keeps before you look at the plan. If it is most of the table, an index has little to skip. The Overkill answer shows that a small share does not settle it either.

### Overkill solution

```sql
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 1: one gate at one match uses both index columns
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Step 2: one match uses the first index column
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007;

-- Step 3: one gate uses the second index column alone
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.entry_gate = 3;

-- Step 4: gates 1 to 18 keep most of the table
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.entry_gate <= 18;

-- Step 5: how large is each object, in pages of 8 kB?
select
    lab_object.relname as object_name,
    lab_object.relpages as estimated_pages,
    pg_size_pretty(pg_relation_size(lab_object.oid)) as object_size
from pg_catalog.pg_class as lab_object
where lab_object.oid in (
    to_regclass('vl_lab.ticket_scan'),
    to_regclass('vl_lab.ticket_scan_pkey'),
    to_regclass('vl_lab.ticket_scan_fixture_gate_ix')
)
order by lab_object.relname;

-- Answer: how much of the table does each of the four filters keep?
select
    'one gate at one match' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3
union all
select
    'one match' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
union all
select
    'one gate' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.entry_gate = 3
union all
select
    'gates 1 to 18' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.entry_gate <= 18
order by rows_kept;

-- Remove the lab
drop schema vl_lab cascade;
```

This version adds the cases in between. The four steps use the index columns in different ways, and the clock is off so that the plans are easier to compare. For each one, ask whether the index is named, and how many buffers the first `Buffers` line shows.

Step 1 fixes both columns, as before. The planner expected 202 rows and found 200, with 206 buffers.

<!-- verified-output:D17-Q05:overkill-step-1 -->
```text
Aggregate  (cost=633.41..633.42 rows=1 width=40) (actual rows=1 loops=1)
  Buffers: shared hit=203 read=3
  ->  Bitmap Heap Scan on ticket_scan scan  (cost=6.49..632.40 rows=202 width=4) (actual rows=200 loops=1)
        Recheck Cond: ((fixture_id = 1007) AND (entry_gate = 3))
        Heap Blocks: exact=200
        Buffers: shared hit=203 read=3
        ->  Bitmap Index Scan on ticket_scan_fixture_gate_ix  (cost=0.00..6.44 rows=202 width=0) (actual rows=200 loops=1)
              Index Cond: ((fixture_id = 1007) AND (entry_gate = 3))
              Buffers: shared hit=3 read=3
Planning:
  Buffers: shared hit=41 read=1
```
<!-- /verified-output -->

Step 2 fixes the match only. It is the first column of the index, so its 4,000 entries sit together there. Now compare the buffers with the 2,703 pages of the table.

<!-- verified-output:D17-Q05:overkill-step-2 -->
```text
Aggregate  (cost=2952.89..2952.91 rows=1 width=40) (actual rows=1 loops=1)
  Buffers: shared hit=2706 read=3
  ->  Bitmap Heap Scan on ticket_scan scan  (cost=47.34..2932.94 rows=3990 width=4) (actual rows=4000 loops=1)
        Recheck Cond: (fixture_id = 1007)
        Heap Blocks: exact=2703
        Buffers: shared hit=2706 read=3
        ->  Bitmap Index Scan on ticket_scan_fixture_gate_ix  (cost=0.00..46.35 rows=3990 width=0) (actual rows=4000 loops=1)
              Index Cond: (fixture_id = 1007)
              Buffers: shared hit=3 read=3
```
<!-- /verified-output -->

In this run the index was used, and it saved no pages. The planner expected 3,990 rows and found 4,000. They sat on 2,703 pages, which is every page of the table. With six pages of the index, that makes 2,709 buffers.

The way the table was filled explains it. The scans take the 125 matches in turn, so the rows of one match are 125 rows apart. A page holds about 185 rows, so no page is without one. The index did spare PostgreSQL from testing the other 496,000 rows. PostgreSQL 18 chose the same steps and used the same 2,709 buffers.

Step 3 fixes the gate only. It keeps 25,000 rows, and their entries are spread over all 125 matches in the index. This is the case I would not guess, and the two versions did not agree on it. Here is PostgreSQL 16:

<!-- verified-output:D17-Q05:overkill-step-3 -->
```text
Finalize Aggregate  (cost=7453.90..7453.92 rows=1 width=40) (actual rows=1 loops=1)
  Buffers: shared hit=2703
  ->  Gather  (cost=7453.79..7453.90 rows=1 width=40) (actual rows=2 loops=1)
        Workers Planned: 1
        Workers Launched: 1
        Buffers: shared hit=2703
        ->  Partial Aggregate  (cost=6453.79..6453.80 rows=1 width=40) (actual rows=1 loops=2)
              Buffers: shared hit=2703
              ->  Parallel Seq Scan on ticket_scan scan  (cost=0.00..6379.47 rows=14863 width=4) (actual rows=12500 loops=2)
                    Filter: (entry_gate = 3)
                    Rows Removed by Filter: 237500
                    Buffers: shared hit=2703
```
<!-- /verified-output -->

PostgreSQL 16 did not use the index. It read the whole table with two processes and 2,703 buffers. Each process kept 12,500 rows, where the planner expected 14,863. Multiplied by 1.7, that is about 25,300 rows for the true 25,000.

PostgreSQL 18 answered the same question from the same rows with a `Bitmap Heap Scan` led by `ticket_scan_fixture_gate_ix`. It used 720 buffers: 339 for the table and 381 for the index. Its plan says `Index Searches: 126`, where the other index plans say 1. PostgreSQL 18 added a way to skip through an index when the first column is missing from the filter. Those repeated searches are that method at work.

Why only 339 pages of the table for 25,000 rows? The gate changes after every 125 scans, so the rows of one gate sit in runs of 125 neighbours. One match keeps fewer rows than one gate, and they sit on many more pages. The share of rows matters, and so does where the rows are.

Step 4 is the wide filter again. The index is not named, and the plan has the same steps as in the Standard answer.

<!-- verified-output:D17-Q05:overkill-step-4 -->
```text
Finalize Aggregate  (cost=8701.01..8701.02 rows=1 width=40) (actual rows=1 loops=1)
  Buffers: shared hit=2703
  ->  Gather  (cost=8700.89..8701.00 rows=1 width=40) (actual rows=2 loops=1)
        Workers Planned: 1
        Workers Launched: 1
        Buffers: shared hit=2703
        ->  Partial Aggregate  (cost=7700.89..7700.90 rows=1 width=40) (actual rows=1 loops=2)
              Buffers: shared hit=2703
              ->  Parallel Seq Scan on ticket_scan scan  (cost=0.00..6379.47 rows=264284 width=4) (actual rows=225000 loops=2)
                    Filter: (entry_gate <= 18)
                    Rows Removed by Filter: 25000
                    Buffers: shared hit=2703
Planning:
  Buffers: shared hit=3
```
<!-- /verified-output -->

Step 5 lists the table and its two indexes, with their size in pages. Compare the pages of the table with the buffers in Step 4. In this run both are 2,703, because the scan used each page of the table once. PostgreSQL 18 gave the same pages and sizes.

<!-- verified-output:D17-Q05:overkill-step-5 -->
| object_name | estimated_pages | object_size |
| --- | ---: | --- |
| ticket_scan | 2703 | 21 MB |
| ticket_scan_fixture_gate_ix | 422 | 3376 kB |
| ticket_scan_pkey | 1374 | 11 MB |

3 rows.
<!-- /verified-output -->

**What it costs:** two more plans to read, and two more filters to explain. It is worth it when people will use the table in several ways. For one fixed question, the Standard answer is enough.

### Verified results

The Standard answer returns two rows and the Overkill answer four, both sorted by `rows_kept`. The two filters they share have the same figures. The plans are above, beside the steps that produced them.

Standard:

<!-- verified-output:D17-Q05:standard -->
| filter_used | rows_kept | percent_of_table |
| --- | ---: | ---: |
| one gate at one match | 200 | 0.04 |
| gates 1 to 18 | 450000 | 90.00 |

2 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D17-Q05:overkill -->
| filter_used | rows_kept | percent_of_table |
| --- | ---: | ---: |
| one gate at one match | 200 | 0.04 |
| one match | 4000 | 0.80 |
| one gate | 25000 | 5.00 |
| gates 1 to 18 | 450000 | 90.00 |

4 rows.
<!-- /verified-output -->

### What it means

Now write the half page. These are the questions I answer, in this order. The middle column is the same for everyone who runs the lab. The last column comes from your own notes and plans.

| Question | What the lab fixes | What you add |
| --- | --- | --- |
| **Row grain:** what is one row, and what does the reader want? | One row is one scan. The request wants one gate at one match | Whether anyone needs single scans at all |
| **Selectivity:** what share does the filter keep? | 200 rows, or 0.04%. The wide filter keeps 450,000, or 90% | The filters your own users run most |
| **Statistics:** were the estimates good? | The true counts are 200 and 450,000 | The two estimates from your plans |
| **Scan type:** how was the table read? | Before the index, the whole table had to be read | The step in your plan with the index, for each filter |
| **Work:** what changed? | The answer did not | The buffers before and after, from D17-Q04, with the version |
| **Cost of keeping it:** who pays? | Space, and extra work for each new scan | The size of the index, and how often rows arrive |

Then finish with a recommendation in two sentences. This shape works whatever your plans say:

> "For one gate at one match, the index [did / did not] reduce the pages used, from … to …, on PostgreSQL … . I recommend [adding it / leaving it out], because this question is asked … times a day and … scans arrive on a match day."

**The diagnosis for this run.** Here is the same exercise done with the plans on this page. They come from PostgreSQL 16.16, with the settings listed in D17-Q04. Write yours before you compare.

| Filter | Share kept | What PostgreSQL 16 did | Buffers | Did the index earn its keep? |
| --- | ---: | --- | ---: | --- |
| One gate at one match | 0.04% | Used the index | 206 | Yes. Without it, D17-Q04 needed 2,703 |
| One match | 0.80% | Used the index | 2,709 | Not in pages. The whole table is 2,703 |
| One gate | 5.00% | Read the whole table | 2,703 | Not used. PostgreSQL 18 did use it, with 720 |
| Gates 1 to 18 | 90.00% | Read the whole table | 2,703 | Not used, and that was the right outcome |

> "For one gate at one match, the index did reduce the pages used, from 2,703 to 206, on PostgreSQL 16.16. It takes 3,376 kB, about a sixth of the size of the table, and each new scan must be added to it. I recommend adding it if this question is asked often on a match day. The lab cannot tell us how often that is, or how much it slows the turnstiles."

The estimates were good. For the narrow filter the planner expected 208 rows and found 200. For the wide one it expected about 449,000 in all and found 450,000. So the choice to read the whole table was not a mistake caused by old statistics.

**What holds in general:**

- An index changes how rows are found, and not which rows match.
- It takes space, and it has to be kept up to date.
- A filter that keeps most of a table leaves an index little to skip.
- The pages saved depend on where the matching rows sit, as well as on how many there are.

**What only this run showed:** the buffer counts, the sizes, the types of scan, and which version used the index for one gate. Another server, version or table could give other answers.

Keep a line for what the index will not do. The report for gates 1 to 18 needs 90% of the rows. Reading the whole table is right, and I would not add an index for it.

The row grain can matter more than any index. Operations may only ever ask for totals by gate and match. A summary with 2,500 rows, 125 matches by 20 gates, could then answer without reading a single scan.

The limit is the data. These scans are invented and spread evenly over the gates. At a real stadium some gates can be much busier, so a filter can be selective at one gate and not at another.

### Could we simplify or skip this?

**You can skip the index if** the narrow question is asked rarely, or not at all. PostgreSQL counts how often each index is used. Here is that count for the indexes on payroll:

```sql
select
    indexrelname as index_name,
    idx_scan as times_used
from pg_catalog.pg_stat_user_indexes
where schemaname = 'vl'
    and relname = 'player_payroll'
order by indexrelname;
```

The evidence is `times_used`, watched over a normal period such as a month. Your figures depend on what you have run, and a reset of the statistics sets them back to zero.

**If that were not true,** and people did ask it often, each question could go back to reading the whole table. That is Step 1 of D17-Q04. There would be no error to warn you, only more work on a match day. A low count is not enough to drop every index either. One that enforces a primary key or a unique constraint is needed even if no query reads it.

### Try one more thing

Change the wide filter to `entry_gate <= 2` in Step 2 and in the answer of the Standard solution. Change its label to `gates 1 and 2` as well. This variation was not part of the test run, so I give no result for it. Work out what you expect first: every gate has the same number of scans, and you now want 2 gates of 20.

To verify it, compare `rows_kept` and `percent_of_table` in the second row of the answer with your own figures. Then look at the plan. Is the index named, and how do the buffers compare with those for gates 1 to 18? Afterwards, check that the lab is gone with the count from D17-Q03.

**You can now** explain in plain words whether an index is worth keeping, and when reading the whole table is right.

## Reflection

Today I looked at the work behind an answer. The habit I am keeping is to ask what share of the rows a query needs before I ask why it reads them all. Then I ask how many pages those rows sit on. After that, I compare estimated and actual rows, and leave the clock for last.

Before you close DBeaver, explain to someone, or write down, why the index on the payroll month cannot reduce the rows in the annual report. Then say what you would check before adding an index to a table that people are using.

**Optional next action:** pick a query you wrote on an earlier day and put `explain` in front of it. Name each step that reads a table, and find the one that expects the most rows.

## Next: Day 18

Next I turn to financial controls in [Day 18](day-18.md). It looks for repeated records and invalid references, and checks a file against its control total. The transaction you met today comes back too, when a rollback protects the books. Before you start, check that `vl_lab` is gone. Nothing else needs resetting.
