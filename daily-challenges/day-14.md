# Day 14 · Payroll detail and windows

On Day 08 I gave the finance desk one player payroll figure for each club for 2026. Now the follow-up questions arrive. Which month was unusual? Who is on the same salary as whom? Is a striker's pay high for a striker? Most of the answers need the detail and a wider figure on the same row, and that is what a window function gives me.

[SQL for today](day-14.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can put a total, an average or a rank beside each row without losing the row. You can say exactly which rows that figure was worked out from, and check it with `group by`. You can also explain why a repeated total must not be added up.

## One-minute recap

On [Day 13](day-13.md) I worked out matchday contribution: net ticket receipts less the costs with the same owner and the same match. Three ideas from it come back today:

- Add up each side to one row per match before joining. Today I add up payroll to one row per club and month before I compare it with anything.
- A total and a per-match figure can rank the same stadiums differently. So I name the measure, and I say what it is compared with.
- A busy ground can still have weaker economics. One figure alone can hide the reason, and today a ratio does the same.

Matchday contribution left out payroll. From [Day 08](day-08.md), remember that payroll cost has four parts: base pay, bonuses, one-off pay and employer cost. Employment cost is that figure for players and staff together. From [Day 09](day-09.md), remember that a window function looks across related rows and keeps every row, and that `partition by` starts again for each group.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-14.sql](day-14.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select
    club_id,
    player_name,
    annual_base_salary,
    count(*) over (partition by club_id) as contracts_in_club
from vl.v_player_contract
where club_id in (104, 304)
order by
    club_id,
    player_contract_id
limit 5;
```

You should see five Reds FC players, one on each row, and `contracts_in_club` should be 25 on all of them. Only five rows are on screen, but the count is 25. The window did its work before `limit` cut the list.

With `group by club_id` you would get the 25 as well, but the player names would be gone. That is the difference to hold on to today:

| | Rows you get back | Use it when |
| --- | --- | --- |
| `group by` | One for each group | The reader wants the summary |
| A window | Every row that `where` kept | The reader wants the detail with the summary beside it |

For every windowed figure I ask two questions. Which rows is it worked out from? I call those rows the **comparison population**. And does `group by` give the same figure?

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. Today Overkill builds each windowed figure a second time without a window.

| Exercise | Jump to an answer |
| --- | --- |
| [D14-Q01 · Show payroll detail beside the club total](#d14-q01--show-payroll-detail-beside-the-club-total) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D14-Q02 · Break down staff costs by month](#d14-q02--break-down-staff-costs-by-month) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D14-Q03 · Rank the best-paid players in each club](#d14-q03--rank-the-best-paid-players-in-each-club) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D14-Q04 · Compare salaries with the position average](#d14-q04--compare-salaries-with-the-position-average) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D14-Q05 · Track employment costs against income](#d14-q05--track-employment-costs-against-income) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D14-Q01 · Show payroll detail beside the club total

### Purpose

**Level:** Advanced · **You need:** player payroll cost from D08-Q01, and window functions from D09-Q04

> "Show me the player payroll of Reds FC and Partenopei FC for each month of 2026. Put the club's total for the year on every line, so I can see how much of it each month used." — League Finance Manager

The measure is player payroll cost in GBP for each month, with its share of the club's year. An analyst keeps the months because a yearly total cannot show when the cost moved.

### Before you start

- **Data:** the clean installed database, with payroll closed for all of 2026.
- **Open:** `vl.player_payroll`, `vl.player_contract` and `vl.club`.
- **One row represents** one player contract in one month in `vl.player_payroll`, and one club in one month in the answer.
- **Columns to expect:** `club_id`, `club_name`, `period_id`, `player_payroll_cost`, `club_year_total`, `pct_of_year`.

**The comparison population** is the 12 months of the same club, 202601 to 202612. The two clubs are never mixed.

### Your turn

Return one row for each club and month with the month's cost and the club's total for the year. Add the month's share, to one decimal place. Reds FC is 104 and Partenopei FC is 304. Sort by `club_id` and `period_id`.

<details>
<summary>Hint 1</summary>

The payroll table has 300 rows for each of these clubs. How many rows should each club have in the answer, and which step gets you there?

</details>

<details>
<summary>Hint 2</summary>

Add up payroll by club and month in a CTE. Then select from it and write `sum(...) over (partition by ...)` to repeat the club's total on each month.

</details>

**Check yourself:** you should have 24 rows, 12 for each club. `club_year_total` should show only two different amounts, and they should match these clubs in D08-Q01.

### Standard solution

```sql
with payroll_by_month as (
    select
        contract.club_id,
        payroll.period_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
        and contract.club_id in (104, 304)
    group by
        contract.club_id,
        payroll.period_id
)
select
    club.club_id,
    club.club_name,
    payroll_by_month.period_id,
    payroll_by_month.player_payroll_cost,
    sum(payroll_by_month.player_payroll_cost) over (
        partition by payroll_by_month.club_id
    ) as club_year_total,
    round(
        100 * payroll_by_month.player_payroll_cost
        / sum(payroll_by_month.player_payroll_cost) over (
            partition by payroll_by_month.club_id
        ),
        1
    ) as pct_of_year
from payroll_by_month
inner join vl.club as club
    on club.club_id = payroll_by_month.club_id
order by
    club.club_id,
    payroll_by_month.period_id;
```

- `payroll_by_month` uses `group by` to bring 600 payroll rows down to 24, one for each club and month.
- `sum(...) over (...)` adds up without merging. All 24 rows are still there afterwards.
- `partition by payroll_by_month.club_id` sets the comparison population: the rows with the same club. Each club gets its own total.
- The share divides the month by the same windowed sum. I round once, at the end.

Without `over`, the sum would need a `group by`. PostgreSQL refuses to put a plain `sum` beside a detail column. The error is 42803, and it says that the column "must appear in the GROUP BY clause or be used in an aggregate function".

I leave `order by` out of these brackets on purpose. With `order by payroll_by_month.period_id` inside them, `sum` would add up only the months so far. Reds FC would show £8,581,875 in January, £17,163,750 in February, and the full £105,604,500 only in December. That is a running total, and Day 16 covers it.

**A common mistake:** adding up `club_year_total`. It is on 12 rows, so its sum is 12 times the real total. A spreadsheet or a report tool may add up every number column by itself, and the grid gives no warning.

A repeated total is context. Read it across the row, and never add it down the column. To catch the mistake, compare the two sums, as Step 3 below does.

### Overkill solution

```sql
-- Step 1: how many payroll rows, contracts and months are behind each club?
select
    contract.club_id,
    count(*) as payroll_rows,
    count(distinct payroll.player_contract_id) as contracts_paid,
    count(distinct payroll.period_id) as months_covered
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
where payroll.period_id between 202601 and 202612
    and contract.club_id in (104, 304)
group by contract.club_id
order by contract.club_id;

-- Step 2: what does group by say each club total should be?
select
    contract.club_id,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as club_year_total
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
where payroll.period_id between 202601 and 202612
    and contract.club_id in (104, 304)
group by contract.club_id
order by contract.club_id;

-- Step 3: what happens if somebody adds up the repeated total?
with payroll_by_month as (
    select
        contract.club_id,
        payroll.period_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
        and contract.club_id in (104, 304)
    group by
        contract.club_id,
        payroll.period_id
),
month_with_total as (
    select
        payroll_by_month.club_id,
        payroll_by_month.player_payroll_cost,
        sum(payroll_by_month.player_payroll_cost) over (
            partition by payroll_by_month.club_id
        ) as club_year_total
    from payroll_by_month
)
select
    month_with_total.club_id,
    count(*) as month_rows,
    sum(month_with_total.player_payroll_cost) as months_added_up,
    sum(month_with_total.club_year_total) as wrong_total
from month_with_total
group by month_with_total.club_id
order by month_with_total.club_id;

-- Answer: the same rows, with the total made by group by and joined back
with payroll_by_month as (
    select
        contract.club_id,
        payroll.period_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
        and contract.club_id in (104, 304)
    group by
        contract.club_id,
        payroll.period_id
),
payroll_by_club as (
    select
        payroll_by_month.club_id,
        sum(payroll_by_month.player_payroll_cost) as club_year_total
    from payroll_by_month
    group by payroll_by_month.club_id
)
select
    club.club_id,
    club.club_name,
    payroll_by_month.period_id,
    payroll_by_month.player_payroll_cost,
    payroll_by_club.club_year_total,
    round(
        100 * payroll_by_month.player_payroll_cost
        / payroll_by_club.club_year_total,
        1
    ) as pct_of_year
from payroll_by_month
inner join payroll_by_club
    on payroll_by_club.club_id = payroll_by_month.club_id
inner join vl.club as club
    on club.club_id = payroll_by_month.club_id
order by
    club.club_id,
    payroll_by_month.period_id;
```

Step 1 describes the detail. Each club has 300 payroll rows: 25 contracts for 12 months.

<!-- verified-output:D14-Q01:overkill-step-1 -->
| club_id | payroll_rows | contracts_paid | months_covered |
| ---: | ---: | ---: | ---: |
| 104 | 300 | 25 | 12 |
| 304 | 300 | 25 | 12 |

2 rows.
<!-- /verified-output -->

Step 2 is the `group by` check. It returns two rows, £105,604,500 and £19,885,800. The windowed total in the Standard answer shows the same two amounts.

<!-- verified-output:D14-Q01:overkill-step-2 -->
| club_id | club_year_total |
| ---: | ---: |
| 104 | 105604500.00 |
| 304 | 19885800.00 |

2 rows.
<!-- /verified-output -->

Step 3 is wrong on purpose in its last column. The months add up to the correct total. The repeated totals add up to £1,267,254,000 for Reds FC, which is 12 times its real cost.

<!-- verified-output:D14-Q01:overkill-step-3 -->
| club_id | month_rows | months_added_up | wrong_total |
| ---: | ---: | ---: | ---: |
| 104 | 12 | 105604500.00 | 1267254000.00 |
| 304 | 12 | 19885800.00 | 238629600.00 |

2 rows.
<!-- /verified-output -->

The answer does without a window. `payroll_by_club` has one row per club, and the join puts that row beside each of its months. The join is safe because one side has one row per club. Standard gets the same total from `over (partition by ...)`, without the extra CTE and join.

**What it costs:** three more queries, a second CTE and a join. I would keep Step 2 at work, because it is short and it tests the total that every share is divided by.

### Verified results

Both answers return 24 rows and six columns in the same sequence, sorted by `club_id`, then `period_id`. The tables show the first ten, which are Reds FC from January to October.

Standard:

<!-- verified-output:D14-Q01:standard -->
| club_id | club_name | period_id | player_payroll_cost | club_year_total | pct_of_year |
| ---: | --- | ---: | ---: | ---: | ---: |
| 104 | Reds FC | 202601 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202602 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202603 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202604 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202605 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202606 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202607 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202608 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202609 | 9455875.00 | 105604500.00 | 9.0 |
| 104 | Reds FC | 202610 | 9455875.00 | 105604500.00 | 9.0 |

First 10 of 24 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D14-Q01:overkill -->
| club_id | club_name | period_id | player_payroll_cost | club_year_total | pct_of_year |
| ---: | --- | ---: | ---: | ---: | ---: |
| 104 | Reds FC | 202601 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202602 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202603 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202604 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202605 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202606 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202607 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202608 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202609 | 9455875.00 | 105604500.00 | 9.0 |
| 104 | Reds FC | 202610 | 9455875.00 | 105604500.00 | 9.0 |

First 10 of 24 rows.
<!-- /verified-output -->

### What it means

Look at August and September for Reds FC. The month's cost goes from £8,581,875 to £9,455,875, and its share of the year from 8.1% to 9.0%. September is the first month of the competition, and the extra £874,000 is win bonuses with their employer cost.

Scroll down to Partenopei FC. Its player cost is £1,657,150 in all 12 months, or 8.3% each time. One monthly figure describes that club's player pay for 2026. For Reds FC, the League Finance Manager needs a separate line for bonuses.

The shares are rounded, so they add up to 99.9 for Reds FC and 99.6 for Partenopei FC. Use the amounts, not the shares, if the total has to be exact. The figures also leave out staff, who come next.

### Could we simplify or skip this?

**You can skip the CTE `payroll_by_month` if** the source already has one row per club and month. Then the window can read the table directly. A unique constraint on the club and the period together would prove it.

This table does not have that guarantee. `player_payroll_grain_uq` allows one row per contract and month, and each of these clubs has 25 contracts.

**If you skipped it today,** you would get 300 rows for each club. The club total on them would still be right, but each share would be one contract's month, not the club's. Nothing would fail, so check the row count.

### Try one more thing

Change `partition by payroll_by_month.club_id` to `partition by payroll_by_month.period_id` in both places. The total now covers the two clubs in one month, so `club_year_total` and `pct_of_year` are no longer good names.

To verify it, compare the two January rows. Both should show 10239025.00, with shares of 83.8 and 16.2. You should still have 24 rows.

**You can now** put a subtotal beside its detail, and explain why nobody should add it up.

## D14-Q02 · Break down staff costs by month

### Purpose

**Level:** Advanced · **You need:** staff payroll cost from D08-Q02

> "Partenopei FC spent almost £9 million on staff in 2026. Give me the months, January to December, and keep regular pay apart from anything that was paid once." — People Operations Manager

The measure is staff payroll cost in GBP by month, in its four parts. An analyst separates **recurring pay**, which comes back every month, from one-off items, because the first is the better guide to next month.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.staff_payroll` and `vl.staff_contract`. Overkill also opens `vl.reporting_period`.
- **One row represents** one staff contract in one month in `vl.staff_payroll`, and one month in the answer.
- **Columns to expect:** `period_id`, `contracts_paid`, `base_pay`, `bonus_pay`, `one_off_pay`, `employer_cost`, `staff_payroll_cost`.

This exercise has no window. The request asks for months and nothing below them, so `group by` is the right tool.

### Your turn

Return one row for each month of 2026 for the staff of Partenopei FC (304). Show the number of contracts paid, the four parts and their total. Sort by `period_id`.

<details>
<summary>Hint 1</summary>

D08-Q02 had one row per club. What do you need to group by to get one row per month instead?

</details>

<details>
<summary>Hint 2</summary>

Filter on `contract.employer_id = 304`, and group by `payroll.period_id`. Give each part its own `sum`.

</details>

**Check yourself:** you should have 12 rows, and one month should stand out. The 12 totals should add up to 8976900.00, the figure for this club in D08-Q02.

### Standard solution

```sql
select
    payroll.period_id,
    count(*) as contracts_paid,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and payroll.period_id between 202601 and 202612
group by payroll.period_id
order by payroll.period_id;
```

- `contract.employer_id = 304` keeps the club's staff. The payroll table itself has no club column.
- `group by payroll.period_id` makes one row per month.
- `count(*)` counts payroll rows. The constraint `staff_payroll_grain_uq` allows one row per contract and month, so this is the number of contracts paid.
- The four sums keep recurring pay, bonuses, one-off pay and employer cost apart. The last sum adds all four.

**A common mistake:** quoting the average month. The year divided by 12 is £748,075, and no month looks like that. Eleven months are below £190,000 and October is above £7 million. To catch it, look at the months before you divide, and split the unusual one as Step 3 below does.

A second trap is `contracts_paid`. It rises from 14 to 15 in October, but the club did not add a job. One manager left and another arrived, so the same job was paid on two contracts.

### Overkill solution

```sql
-- Step 1: which managers were paid in October, and for which days?
select
    contract.staff_contract_id,
    contract.role_code,
    contract.start_date,
    contract.end_date,
    payroll.base_pay,
    payroll.one_off_pay,
    payroll.employer_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and contract.role_code = 'manager'
    and payroll.period_id = 202610
order by contract.start_date;

-- Step 2: do the four parts reach the yearly total, and is employer cost 15% on every row?
select
    count(*) as payroll_rows,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost,
    count(*) filter (
        where payroll.employer_cost <> round(
            0.15 * (payroll.base_pay + payroll.bonus_pay + payroll.one_off_pay),
            2
        )
    ) as rows_not_at_15_pct
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and payroll.period_id between 202601 and 202612;

-- Step 3: how much of October came from the one-off payment and the employer cost on it?
select
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as october_cost,
    sum(round(1.15 * payroll.one_off_pay, 2)) as from_one_off,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) - sum(round(1.15 * payroll.one_off_pay, 2)) as everything_else
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and payroll.period_id = 202610;

-- Answer: the same months, starting from the calendar so that a gap would show
with staff_month as (
    select
        payroll.period_id,
        count(*) as contracts_paid,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where contract.employer_id = 304
    group by payroll.period_id
)
select
    calendar.period_id,
    staff_month.contracts_paid,
    staff_month.base_pay,
    staff_month.bonus_pay,
    staff_month.one_off_pay,
    staff_month.employer_cost,
    staff_month.base_pay + staff_month.bonus_pay
        + staff_month.one_off_pay
        + staff_month.employer_cost as staff_payroll_cost
from vl.reporting_period as calendar
left join staff_month
    on staff_month.period_id = calendar.period_id
where calendar.period_id between 202601 and 202612
order by calendar.period_id;
```

Step 1 opens October. The club paid two managers. The first left on 14 October, with £28,000 for 14 days and a one-off payment of £6,000,000. The second started on 15 October, with £42,500 for 17 days. Each has a **part month**, shared out by calendar days.

<!-- verified-output:D14-Q02:overkill-step-1 -->
| staff_contract_id | role_code | start_date | end_date | base_pay | one_off_pay | employer_cost |
| ---: | --- | --- | --- | ---: | ---: | ---: |
| 267 | manager | 2022-07-01 | 2026-10-14 | 28000.00 | 6000000.00 | 904200.00 |
| 489 | manager | 2026-10-15 | [NULL] | 42500.00 | 0.00 | 6375.00 |

2 rows.
<!-- /verified-output -->

Step 2 checks the parts. The four sums reach the yearly total, £8,976,900, and none of the 169 rows breaks the 15% rule for employer cost.

<!-- verified-output:D14-Q02:overkill-step-2 -->
| payroll_rows | base_pay | bonus_pay | one_off_pay | employer_cost | staff_payroll_cost | rows_not_at_15_pct |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 169 | 1806000.00 | 0.00 | 6000000.00 | 1170900.00 | 8976900.00 | 0 |

1 row.
<!-- /verified-output -->

Step 3 splits October. The one-off payment and the employer cost on it come to £6,900,000. Everything else is £179,064.59. That sits between September, £169,289.59, and November, £187,114.57.

`1.15 *` works here because Step 2 confirmed the 15% rule on every row.

<!-- verified-output:D14-Q02:overkill-step-3 -->
| october_cost | from_one_off | everything_else |
| ---: | ---: | ---: |
| 7079064.59 | 6900000.00 | 179064.59 |

1 row.
<!-- /verified-output -->

The answer starts from `vl.reporting_period`, which has one row for each month. The left join adds the payroll. A month without payroll would appear with `[NULL]` in it, where the Standard answer would leave it out.

**What it costs:** three more queries and a join to the calendar. Step 3 is the one I would send with the report, because it answers the next question before anyone asks.

### Verified results

Both answers return 12 rows and seven columns in the same sequence, sorted by `period_id`. The tables show the first ten, January to October.

Standard:

<!-- verified-output:D14-Q02:standard -->
| period_id | contracts_paid | base_pay | bonus_pay | one_off_pay | employer_cost | staff_payroll_cost |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 202601 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202602 | 14 | 147208.32 | 0.00 | 0.00 | 22081.25 | 169289.57 |
| 202603 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202604 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202605 | 14 | 147208.32 | 0.00 | 0.00 | 22081.25 | 169289.57 |
| 202606 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202607 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202608 | 14 | 147208.32 | 0.00 | 0.00 | 22081.25 | 169289.57 |
| 202609 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202610 | 15 | 155708.34 | 0.00 | 6000000.00 | 923356.25 | 7079064.59 |

First 10 of 12 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D14-Q02:overkill -->
| period_id | contracts_paid | base_pay | bonus_pay | one_off_pay | employer_cost | staff_payroll_cost |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 202601 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202602 | 14 | 147208.32 | 0.00 | 0.00 | 22081.25 | 169289.57 |
| 202603 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202604 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202605 | 14 | 147208.32 | 0.00 | 0.00 | 22081.25 | 169289.57 |
| 202606 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202607 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202608 | 14 | 147208.32 | 0.00 | 0.00 | 22081.25 | 169289.57 |
| 202609 | 14 | 147208.34 | 0.00 | 0.00 | 22081.25 | 169289.59 |
| 202610 | 15 | 155708.34 | 0.00 | 6000000.00 | 923356.25 | 7079064.59 |

First 10 of 12 rows.
<!-- /verified-output -->

### What it means

Read the last row shown, October. Base pay is £155,708.34, close to the £147,208.34 of September. The total is £7,079,064.59, and £6,900,000 of that is one payment with the employer cost on it.

The People Operations Manager can use the recurring part to plan. Scroll down to November and December, where base pay is about £162,708. That is about £15,500 a month more than in September, because the new manager's salary is higher than the old one's.

`bonus_pay` is 0.00 in every month. In this model, a manager earns a bonus for each match won on goals, and this club has none in 2026.

The grid says what was paid, not why. It cannot tell you whether the £6,000,000 was agreed in the old contract or settled later.

### Could we simplify or skip this?

**You can skip the calendar, as Standard does, if** the club had payroll in every month. The check `payroll_rows_complete` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) supports that. It compares the number of payroll rows with the number of months that the contracts cover, for all staff together. It does not look at one club, so I still count the 12 rows.

**If that were not true,** the Standard answer would have fewer than 12 rows and no message. It is easy to miss in a list of period codes. Keep the calendar when a report runs every month without a person reading it.

### Try one more thing

Change `304` to `104` to see Reds FC. To verify it, check that you have 12 rows, 14 contracts in each, and no one-off pay. `bonus_pay` should be 10000.00 in September, October and November. Those add up to the 30000.00 in D08-Q02.

**You can now** separate a regular cost from a single event, and explain why an average month can mislead.

## D14-Q03 · Rank the best-paid players in each club

### Purpose

**Level:** Advanced · **You need:** `rank` from D09-Q04, and as-of dates from D04-Q01

> "Contract talks start in January. For each club, who had the two highest salaries on 28 December 2026? If players are on the same money, I want to see all of them." — Head of Player Contracts

The measure is `annual_base_salary`: the contracted GBP for a full year, before bonuses and employer cost. An analyst names the measure because a player with many win bonuses could lead a different list.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_player_contract`, and `vl.named_date` for the date.
- **One row represents** one contract in the view. In the answer, one row is one player at one club.
- **Columns to expect:** `club_id`, `club_name`, `salary_rank`, `player_id`, `player_name`, `position_name`, `annual_base_salary`, `players_on_salary`.

**The comparison population** is every player at the same club whose contract covers 28 December 2026 (`SETTLEMENT`) and whose salary is known. Three loan players have no salary recorded, because their parent clubs have not disclosed it. They cannot be ranked.

**Peers**, in this exercise, are players at the same club on the same salary.

### Your turn

Rank the players inside each club by salary, highest first, and keep ranks 1 and 2. Show how many players at the club are on that exact salary. Sort by `club_id`, `salary_rank` and `player_id`.

<details>
<summary>Hint 1</summary>

If two players share second place, how many rows should that club have? Which numbering function lets a place repeat?

</details>

<details>
<summary>Hint 2</summary>

Use `rank()` in a CTE, with a partition for each club. Beside it, use `count(*)` with a partition for each club and salary. Filter on the rank outside the CTE.

</details>

**Check yourself:** 32 clubs with two players each would be 64 rows. You should have 66, because two clubs have a shared second place.

### Standard solution

```sql
with ranked as (
    select
        club_id,
        club_name,
        rank() over (
            partition by club_id
            order by annual_base_salary desc
        ) as salary_rank,
        player_id,
        player_name,
        position_name,
        annual_base_salary,
        count(*) over (
            partition by
                club_id,
                annual_base_salary
        ) as players_on_salary
    from vl.v_player_contract
    where annual_base_salary is not null
        and (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        ) between start_date and end_date
)
select
    club_id,
    club_name,
    salary_rank,
    player_id,
    player_name,
    position_name,
    annual_base_salary,
    players_on_salary
from ranked
where salary_rank <= 2
order by
    club_id,
    salary_rank,
    player_id;
```

- `where` runs first. It keeps contracts that cover the date and have a known salary, so the window sees only those.
- `rank() over (...)` starts again for each club. Players on the same salary share a rank.
- `count(*) over (...)` has two columns in its partition, so it counts the rows with the same club **and** the same salary. A 1 means that no other ranked player at the club is on it.
- The rank is made in a CTE and filtered outside it. PostgreSQL works out windows after `where`, so `where` cannot use `salary_rank` in the same `select`. The error is 42703, `column "salary_rank" does not exist`. Writing `rank() over (...)` inside `where` is refused too, with 42P20, `window functions are not allowed in WHERE`.

**A common mistake:** leaving out `annual_base_salary is not null`. By default, PostgreSQL puts NULL first in a descending sort, so an unknown salary takes rank 1. The two loan players at Blauw-Zwart FC would push both of its best-paid players off the list.

The result still has 66 rows, so the count does not help. To catch it, look for `[NULL]` at the top of a club, as Step 2 below does.

### Overkill solution

```sql
-- Step 1: who is in the comparison, and who cannot be ranked?
select
    count(*) as players_on_date,
    count(contract.annual_base_salary) as players_ranked,
    count(*) - count(contract.annual_base_salary) as salary_not_disclosed,
    count(distinct contract.club_id) as clubs
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date;

-- Step 2: what would the ranking say if the unknown salaries stayed in?
with ranked as (
    select
        contract.club_id,
        rank() over (
            partition by contract.club_id
            order by contract.annual_base_salary desc
        ) as salary_rank,
        contract.player_id,
        contract.player_name,
        contract.contract_type,
        contract.annual_base_salary
    from vl.v_player_contract as contract
    where contract.club_id in (207, 402)
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
)
select
    ranked.club_id,
    ranked.salary_rank,
    ranked.player_id,
    ranked.player_name,
    ranked.contract_type,
    ranked.annual_base_salary
from ranked
where ranked.salary_rank <= 2
order by
    ranked.club_id,
    ranked.salary_rank,
    ranked.player_id;

-- Step 3: at a club with a shared salary, how do three ways of numbering differ?
with numbered as (
    select
        contract.player_id,
        contract.player_name,
        contract.annual_base_salary,
        rank() over (
            order by contract.annual_base_salary desc
        ) as salary_rank,
        dense_rank() over (
            order by contract.annual_base_salary desc
        ) as salary_level,
        row_number() over (
            order by contract.annual_base_salary desc, contract.player_id
        ) as list_position
    from vl.v_player_contract as contract
    where contract.club_id = 104
        and contract.annual_base_salary is not null
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
)
select
    numbered.player_id,
    numbered.player_name,
    numbered.annual_base_salary,
    numbered.salary_rank,
    numbered.salary_level,
    numbered.list_position
from numbered
where numbered.list_position <= 5
order by numbered.list_position;

-- Step 4: does group by find the same highest salary at every club?
with ranked as (
    select
        contract.club_id,
        contract.annual_base_salary,
        rank() over (
            partition by contract.club_id
            order by contract.annual_base_salary desc
        ) as salary_rank
    from vl.v_player_contract as contract
    where contract.annual_base_salary is not null
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
),
highest as (
    select
        contract.club_id,
        max(contract.annual_base_salary) as highest_salary
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
    group by contract.club_id
)
select
    count(distinct ranked.club_id) as clubs_checked,
    count(*) filter (where ranked.salary_rank = 1) as players_ranked_first,
    count(*) filter (
        where ranked.salary_rank = 1
            and ranked.annual_base_salary <> highest.highest_salary
    ) as first_but_not_highest,
    count(*) filter (where ranked.salary_rank <= 2) as rows_in_answer
from ranked
inner join highest
    on highest.club_id = ranked.club_id;

-- Answer: the same ranks, found by counting better-paid colleagues
with squad as (
    select
        contract.club_id,
        contract.club_name,
        contract.player_id,
        contract.player_name,
        contract.position_name,
        contract.annual_base_salary
    from vl.v_player_contract as contract
    where contract.annual_base_salary is not null
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
),
compared as (
    select
        squad.player_id,
        count(*) filter (
            where colleague.annual_base_salary > squad.annual_base_salary
        ) as better_paid,
        count(*) filter (
            where colleague.annual_base_salary = squad.annual_base_salary
        ) as players_on_salary
    from squad
    inner join squad as colleague
        on colleague.club_id = squad.club_id
    group by squad.player_id
)
select
    squad.club_id,
    squad.club_name,
    compared.better_paid + 1 as salary_rank,
    squad.player_id,
    squad.player_name,
    squad.position_name,
    squad.annual_base_salary,
    compared.players_on_salary
from squad
inner join compared
    on compared.player_id = squad.player_id
where compared.better_paid < 2
order by
    squad.club_id,
    salary_rank,
    squad.player_id;
```

Step 1 counts the population. On the date there are 800 players at 32 clubs. I can rank 797, and three salaries are not disclosed.

<!-- verified-output:D14-Q03:overkill-step-1 -->
| players_on_date | players_ranked | salary_not_disclosed | clubs |
| ---: | ---: | ---: | ---: |
| 800 | 797 | 3 | 32 |

1 row.
<!-- /verified-output -->

Step 2 is the mistake, run on purpose for the two clubs with unknown salaries. At Blauw-Zwart FC (207) two loan players share rank 1, and no known salary is left. At Belasí FC (402) the loan player is first. Catarina Teles, who has the highest known salary, drops to second.

<!-- verified-output:D14-Q03:overkill-step-2 -->
| club_id | salary_rank | player_id | player_name | contract_type | annual_base_salary |
| ---: | ---: | ---: | --- | --- | ---: |
| 207 | 1 | 364 | Igor Guimarães | loan_in | [NULL] |
| 207 | 1 | 372 | Gergő Papp | loan_in | [NULL] |
| 402 | 1 | 649 | Franco Cabrera | loan_in | [NULL] |
| 402 | 2 | 647 | Catarina Teles | permanent | 1530000.00 |

4 rows.
<!-- /verified-output -->

Step 3 looks at Reds FC, where two players are on £9,500,000. There are three ways to number them:

- `rank` gives 1, 2, 2, 4, 5. It is one more than the number of players ahead, so it skips 3.
- `dense_rank`, from Day 10, gives 1, 2, 2, 3, 4. It counts the salary levels.
- `row_number` gives 1, 2, 3, 4, 5. For the tie, `player_id` decides, and an ID is no reason to put one player above another.

With `row_number`, the answer would have 64 rows. One player on the shared salary would be missing at each of two clubs.

<!-- verified-output:D14-Q03:overkill-step-3 -->
| player_id | player_name | annual_base_salary | salary_rank | salary_level | list_position |
| ---: | --- | ---: | ---: | ---: | ---: |
| 99 | Harry Duckworth | 11400000.00 | 1 | 1 | 1 |
| 92 | Freddie Bramley | 9500000.00 | 2 | 2 | 2 |
| 95 | Henrique Freitas | 9500000.00 | 2 | 2 | 3 |
| 98 | Óscar Pastor | 6640000.00 | 4 | 3 | 4 |
| 100 | Emily Kershaw | 5700000.00 | 5 | 4 | 5 |

5 rows.
<!-- /verified-output -->

Step 4 is the `group by` check. `max` finds the highest salary at each club without a window. All 32 players with rank 1 are on it.

<!-- verified-output:D14-Q03:overkill-step-4 -->
| clubs_checked | players_ranked_first | first_but_not_highest | rows_in_answer |
| ---: | ---: | ---: | ---: |
| 32 | 32 | 0 | 66 |

1 row.
<!-- /verified-output -->

The answer ranks without a window, as in D09-Q04. It joins each player to every player at the same club and counts those with a higher salary. Nobody ahead means rank 1. The same join counts the players on each salary.

**What it costs:** four more queries, and a join that compares each player with every ranked player at the club, 25 at most. That is fine for 797 players. The window is shorter and easier to read, so I would keep Standard with Step 1 beside it.

### Verified results

Both answers return 66 rows and eight columns in the same sequence, sorted by `club_id`, `salary_rank` and `player_id`. The tables show the first ten. The shared salary at Reds FC (104) is in rows 8 and 9.

Standard:

<!-- verified-output:D14-Q03:standard -->
| club_id | club_name | salary_rank | player_id | player_name | position_name | annual_base_salary | players_on_salary |
| ---: | --- | ---: | ---: | --- | --- | ---: | ---: |
| 101 | Roten FC | 1 | 21 | Jeroen Hendrickx | Left winger | 10470000.00 | 1 |
| 101 | Roten FC | 2 | 16 | Chidi Okafor | Central midfielder | 10250000.00 | 1 |
| 102 | Merengues FC | 1 | 50 | Rubén Hinojosa | Striker | 14000000.00 | 1 |
| 102 | Merengues FC | 2 | 47 | Jaime Peñalver | Right winger | 13500000.00 | 1 |
| 103 | Rouge-et-Bleu FC | 1 | 75 | Manon Quesnel | Striker | 14000000.00 | 1 |
| 103 | Rouge-et-Bleu FC | 2 | 66 | Julien Bonnefoy | Central midfielder | 10810000.00 | 1 |
| 104 | Reds FC | 1 | 99 | Harry Duckworth | Striker | 11400000.00 | 1 |
| 104 | Reds FC | 2 | 92 | Freddie Bramley | Attacking midfielder | 9500000.00 | 2 |
| 104 | Reds FC | 2 | 95 | Henrique Freitas | Left winger | 9500000.00 | 2 |
| 105 | Nerazzurri FC | 1 | 121 | Elena Hinojosa | Left winger | 8270000.00 | 1 |

First 10 of 66 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D14-Q03:overkill -->
| club_id | club_name | salary_rank | player_id | player_name | position_name | annual_base_salary | players_on_salary |
| ---: | --- | ---: | ---: | --- | --- | ---: | ---: |
| 101 | Roten FC | 1 | 21 | Jeroen Hendrickx | Left winger | 10470000.00 | 1 |
| 101 | Roten FC | 2 | 16 | Chidi Okafor | Central midfielder | 10250000.00 | 1 |
| 102 | Merengues FC | 1 | 50 | Rubén Hinojosa | Striker | 14000000.00 | 1 |
| 102 | Merengues FC | 2 | 47 | Jaime Peñalver | Right winger | 13500000.00 | 1 |
| 103 | Rouge-et-Bleu FC | 1 | 75 | Manon Quesnel | Striker | 14000000.00 | 1 |
| 103 | Rouge-et-Bleu FC | 2 | 66 | Julien Bonnefoy | Central midfielder | 10810000.00 | 1 |
| 104 | Reds FC | 1 | 99 | Harry Duckworth | Striker | 11400000.00 | 1 |
| 104 | Reds FC | 2 | 92 | Freddie Bramley | Attacking midfielder | 9500000.00 | 2 |
| 104 | Reds FC | 2 | 95 | Henrique Freitas | Left winger | 9500000.00 | 2 |
| 105 | Nerazzurri FC | 1 | 121 | Elena Hinojosa | Left winger | 8270000.00 | 1 |

First 10 of 66 rows.
<!-- /verified-output -->

### What it means

At Reds FC, Harry Duckworth has the highest salary, £11,400,000. Freddie Bramley and Henrique Freitas share second place on £9,500,000, and `players_on_salary` shows 2 for both.

The Head of Player Contracts could prepare those two talks together. A rise for one changes the comparison for the other.

The list compares salaries, not value. It leaves out bonuses and age, and it ranks a striker against a left winger as if their jobs were the same. For Blauw-Zwart FC and Belasí FC it is a list of known salaries, because a loan player there could earn more.

### Could we simplify or skip this?

**You can skip `annual_base_salary is not null` if** you keep only permanent contracts with `contract_type = 'permanent'`. The constraint `player_contract_salary_ok` proves that the two filters keep the same rows. It refuses a permanent contract without a salary, and a `loan_in` contract with one.

**If that were not true,** a permanent player without a salary would take first place at the club, with no error. I still prefer the salary test, because it says what the ranking needs.

### Try one more thing

Change `<= 2` to `<= 3`. To verify it, check that you have 96 rows. Then find Reds FC. It should still have three rows, with ranks 1, 2 and 2, because the next player has rank 4.

**You can now** rank inside each club, and explain who was left out of the ranking and why.

## D14-Q04 · Compare salaries with the position average

### Purpose

**Level:** Advanced · **You need:** the CTE pattern from D14-Q03

> "Reds FC say their salaries are normal for each position. On 28 December 2026, how far was each of their players from the league average for the same position?" — Head of Financial Regulation

The measure is the difference in GBP between a player's `annual_base_salary` and the average for the position. An analyst compares by position because average pay differs between positions, as Step 1 below shows.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_player_contract`, and `vl.named_date` for the date.
- **One row represents** one contract in the view, and one Reds FC player in the answer.
- **Columns to expect:** `player_id`, `player_name`, `position_name`, `annual_base_salary`, `position_average`, `difference`, `salaries_in_average`.

**The comparison population** is every player in the same position at all 32 clubs, on a contract that covers 28 December 2026 (`SETTLEMENT`). It includes the player and their teammates. `avg` ignores NULL, so the three undisclosed salaries are out.

So the population has 797 salaries, and the answer has one squad. Keeping those two apart is the whole exercise.

### Your turn

Return each Reds FC player with their salary, the league average for the position, the difference and the number of salaries in that average. Sort by the difference, highest first, then by `player_id`.

<details>
<summary>Hint 1</summary>

If you keep only club 104 first, whose salaries are left for the average?

</details>

<details>
<summary>Hint 2</summary>

Work out `avg(...) over (partition by position_code)` in a CTE that reads every club. Choose the club outside it.

</details>

**Check yourself:** you should have 25 rows. `salaries_in_average` should be 63 or higher on every row.

### Standard solution

```sql
with compared as (
    select
        club_id,
        player_id,
        player_name,
        position_name,
        annual_base_salary,
        round(
            avg(annual_base_salary) over (partition by position_code),
            2
        ) as position_average,
        count(annual_base_salary) over (
            partition by position_code
        ) as salaries_in_average
    from vl.v_player_contract
    where (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    ) between start_date and end_date
)
select
    player_id,
    player_name,
    position_name,
    annual_base_salary,
    position_average,
    annual_base_salary - position_average as difference,
    salaries_in_average
from compared
where club_id = 104
order by
    difference desc,
    player_id;
```

- The CTE reads all the clubs on the date. Nothing in it mentions Reds FC.
- `avg(...) over (partition by position_code)` works out one average for each position and repeats it on every player there.
- `count(annual_base_salary) over (...)` counts the salaries behind that average. It skips NULL, as `avg` does.
- `where club_id = 104` comes after the CTE. It chooses what to show, and the averages do not move.
- A positive `difference` means that the player is above the average.

**A common mistake:** putting `club_id = 104` inside the CTE. `where` runs before the window, so the average would cover Reds FC only. You still get 25 rows with believable amounts, but the club is being compared with itself.

Harry Duckworth would be £2,850,000 above average, not £8,711,777.78. To catch it, look at `salaries_in_average`. It would fall to 2, 3 or 4. Step 2 below shows both averages side by side.

### Overkill solution

```sql
-- Step 1: what does group by give for each position, and which salaries are missing?
select
    contract.position_code,
    contract.position_name,
    count(*) as players_on_date,
    count(contract.annual_base_salary) as salaries_in_average,
    round(avg(contract.annual_base_salary), 2) as position_average
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.position_code,
    contract.position_name
order by contract.position_code;

-- Step 2: how different is the average if only this club is compared?
select
    contract.position_code,
    count(*) filter (where contract.club_id = 104) as club_players,
    round(
        avg(contract.annual_base_salary) filter (where contract.club_id = 104),
        2
    ) as club_only_average,
    round(avg(contract.annual_base_salary), 2) as position_average
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by contract.position_code
order by contract.position_code;

-- Step 3: do the window and group by agree on every row, at every club?
with windowed as (
    select
        contract.position_code,
        round(
            avg(contract.annual_base_salary) over (
                partition by contract.position_code
            ),
            2
        ) as window_average
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
),
grouped as (
    select
        contract.position_code,
        round(avg(contract.annual_base_salary), 2) as group_average
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
    group by contract.position_code
)
select
    count(*) as rows_compared,
    count(distinct windowed.position_code) as positions,
    count(*) filter (
        where windowed.window_average <> grouped.group_average
    ) as rows_that_differ
from windowed
inner join grouped
    on grouped.position_code = windowed.position_code;

-- Answer: the same comparison, with the averages in their own step
with squad_on_date as (
    select
        contract.club_id,
        contract.player_id,
        contract.player_name,
        contract.position_code,
        contract.position_name,
        contract.annual_base_salary
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
),
position_salary as (
    select
        squad_on_date.position_code,
        round(avg(squad_on_date.annual_base_salary), 2) as position_average,
        count(squad_on_date.annual_base_salary) as salaries_in_average
    from squad_on_date
    group by squad_on_date.position_code
)
select
    squad_on_date.player_id,
    squad_on_date.player_name,
    squad_on_date.position_name,
    squad_on_date.annual_base_salary,
    position_salary.position_average,
    squad_on_date.annual_base_salary
        - position_salary.position_average as difference,
    position_salary.salaries_in_average
from squad_on_date
inner join position_salary
    on position_salary.position_code = squad_on_date.position_code
where squad_on_date.club_id = 104
order by
    difference desc,
    squad_on_date.player_id;
```

Step 1 is the `group by` check, with one row for each of the ten positions in use. Three positions have one player more than they have salaries: central midfielder, right winger and striker. Those are the three loan players.

<!-- verified-output:D14-Q04:overkill-step-1 -->
| position_code | position_name | players_on_date | salaries_in_average | position_average |
| --- | --- | ---: | ---: | ---: |
| AM | Attacking midfielder | 96 | 96 | 1977750.00 |
| CB | Centre-back | 128 | 128 | 1311953.13 |
| CM | Central midfielder | 96 | 95 | 1774610.53 |
| DM | Defensive midfielder | 64 | 64 | 1640890.63 |
| GK | Goalkeeper | 96 | 96 | 1099708.33 |
| LB | Left-back | 64 | 64 | 1274093.75 |
| LW | Left winger | 64 | 64 | 2357843.75 |
| RB | Right-back | 64 | 64 | 1788359.38 |
| RW | Right winger | 64 | 63 | 2398412.70 |
| ST | Striker | 64 | 63 | 2688222.22 |

10 rows.
<!-- /verified-output -->

Step 2 shows what the wrong population does. The two Reds FC strikers average £8,550,000, and the league's strikers £2,688,222.22. In nine of the ten positions the club's own average is higher. Only its goalkeepers are below the league.

<!-- verified-output:D14-Q04:overkill-step-2 -->
| position_code | club_players | club_only_average | position_average |
| --- | ---: | ---: | ---: |
| AM | 3 | 5273333.33 | 1977750.00 |
| CB | 4 | 1950000.00 | 1311953.13 |
| CM | 3 | 3976666.67 | 1774610.53 |
| DM | 2 | 1955000.00 | 1640890.63 |
| GK | 3 | 980000.00 | 1099708.33 |
| LB | 2 | 2200000.00 | 1274093.75 |
| LW | 2 | 5605000.00 | 2357843.75 |
| RB | 2 | 2270000.00 | 1788359.38 |
| RW | 2 | 4950000.00 | 2398412.70 |
| ST | 2 | 8550000.00 | 2688222.22 |

10 rows.
<!-- /verified-output -->

Step 3 compares the window with `group by` on all 800 rows. No row differs.

<!-- verified-output:D14-Q04:overkill-step-3 -->
| rows_compared | positions | rows_that_differ |
| ---: | ---: | ---: |
| 800 | 10 | 0 |

1 row.
<!-- /verified-output -->

The answer gives the averages their own CTE, with one row per position, and joins them back. You can run `position_salary` alone and see the ten figures. The club filter is in the last step, as in Standard.

**What it costs:** three more queries, one more CTE and a join. I would choose this version when the averages are published as a table of their own. For one report, the window is enough.

### Verified results

Both answers return 25 rows and seven columns in the same sequence, sorted by `difference` with the highest first, then by `player_id`. The tables show the first ten, which are all above the average.

Standard:

<!-- verified-output:D14-Q04:standard -->
| player_id | player_name | position_name | annual_base_salary | position_average | difference | salaries_in_average |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 99 | Harry Duckworth | Striker | 11400000.00 | 2688222.22 | 8711777.78 | 63 |
| 92 | Freddie Bramley | Attacking midfielder | 9500000.00 | 1977750.00 | 7522250.00 | 96 |
| 95 | Henrique Freitas | Left winger | 9500000.00 | 2357843.75 | 7142156.25 | 64 |
| 98 | Óscar Pastor | Right winger | 6640000.00 | 2398412.70 | 4241587.30 | 63 |
| 91 | Igor Barros | Central midfielder | 5650000.00 | 1774610.53 | 3875389.47 | 95 |
| 79 | Tomás Bettencourt | Centre-back | 5000000.00 | 1311953.13 | 3688046.87 | 128 |
| 90 | Oliver Fairclough | Central midfielder | 5340000.00 | 1774610.53 | 3565389.47 | 95 |
| 100 | Emily Kershaw | Striker | 5700000.00 | 2688222.22 | 3011777.78 | 63 |
| 83 | Samuel Clayton | Left-back | 3220000.00 | 1274093.75 | 1945906.25 | 64 |
| 93 | Obinna Okafor | Attacking midfielder | 3830000.00 | 1977750.00 | 1852250.00 | 96 |

First 10 of 25 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D14-Q04:overkill -->
| player_id | player_name | position_name | annual_base_salary | position_average | difference | salaries_in_average |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 99 | Harry Duckworth | Striker | 11400000.00 | 2688222.22 | 8711777.78 | 63 |
| 92 | Freddie Bramley | Attacking midfielder | 9500000.00 | 1977750.00 | 7522250.00 | 96 |
| 95 | Henrique Freitas | Left winger | 9500000.00 | 2357843.75 | 7142156.25 | 64 |
| 98 | Óscar Pastor | Right winger | 6640000.00 | 2398412.70 | 4241587.30 | 63 |
| 91 | Igor Barros | Central midfielder | 5650000.00 | 1774610.53 | 3875389.47 | 95 |
| 79 | Tomás Bettencourt | Centre-back | 5000000.00 | 1311953.13 | 3688046.87 | 128 |
| 90 | Oliver Fairclough | Central midfielder | 5340000.00 | 1774610.53 | 3565389.47 | 95 |
| 100 | Emily Kershaw | Striker | 5700000.00 | 2688222.22 | 3011777.78 | 63 |
| 83 | Samuel Clayton | Left-back | 3220000.00 | 1274093.75 | 1945906.25 | 64 |
| 93 | Obinna Okafor | Attacking midfielder | 3830000.00 | 1977750.00 | 1852250.00 | 96 |

First 10 of 25 rows.
<!-- /verified-output -->

### What it means

Compare rows 6 and 7. Oliver Fairclough, a central midfielder, earns £5,340,000. Tomás Bettencourt, a centre-back, earns less, £5,000,000. Yet Bettencourt is further above the average, by £3,688,046.87 against £3,565,389.47. The league average is £1,311,953.13 for centre-backs and £1,774,610.53 for central midfielders.

At Reds FC, 15 of the 25 players are above the average for their position. The Head of Financial Regulation can ask the club about those contracts first, starting with the four attacking players at the top.

An average has limits. A few very high salaries can pull it up. It also mixes large clubs with small ones. Step 2 shows that the club's own average is above the league's in nine positions of ten, not that it pays too much.

### Could we simplify or skip this?

**You can skip the CTE, and use one plain `select`, if** the answer shows every player in the population. Then no filter comes after the window. What proves it is the query itself: PostgreSQL applies `where` before it works out a window.

**If someone later added a club filter to that query,** the averages would change without any message. That is the mistake above. Keep the CTE whenever the rows you show and the rows you compare are different.

You can also trust that each player counts in one position only. `position_code` is a single `not null` column in `vl.player`, and `player_position_code_fk` refuses a code that is not on the agreed list.

### Try one more thing

Change `104` to `207` to see Blauw-Zwart FC. To verify it, check that you have 25 rows. The two loan players should come first, with `[NULL]` as salary and difference, because PostgreSQL puts NULL first in a descending sort. They still have a position average beside them, because the average comes from other players.

**You can now** compare one person with a group, and explain why the filter for the report must not reach the average.

## D14-Q05 · Track employment costs against income

### Purpose

**Level:** Advanced · **You need:** the ratio rule from D08-Q05, and `cross join` from Day 07

> "Your yearly ratios are useful, but they hide the bad months. For Partenopei FC, Kanaryalar FC and Owls FC, show me employment cost against income for each month of 2026. Where did something unusual happen?" — Chief Financial Officer

The measures are employment cost, its size against the club's average month, and its share of external income in the same month. An analyst uses this breakdown to find **when** a cost moved.

D08-Q05 answered a different question. It gave each of the 32 clubs one row for the year, with a ratio for 31 of them, for comparing clubs. Here each club has 12 rows, and I compare it with itself.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.player_payroll`, `vl.player_contract`, `vl.staff_payroll`, `vl.staff_contract`, `vl.v_income_recognised`, `vl.reporting_period`, `vl.club_return` and `vl.club`. Overkill also opens `vl.v_expense_recognised`.
- **One row represents** one club in one month.
- **Columns to expect:** `club_id`, `club_name`, `period_id`, `employment_cost`, `pct_of_average_month`, `external_income`, `cost_pct_of_income`, `ratio_status`.

**The comparison population** for the average month is the 12 months of the same club. An unusually expensive month is one of the 12, so it raises the average it is measured against.

The rule for the ratio is the one from D08-Q05, applied to a month:

| Situation | Ratio | `ratio_status` |
| --- | --- | --- |
| The return for the month is `missing` | NULL | `Income incomplete` |
| The return arrived, and the income is zero | NULL | `No income` |
| The return arrived, and there is income | A percentage | `Measured` |

### Your turn

Return one row for each month of 2026 at clubs 304, 307 and 408, with the columns above. Show both percentages to one decimal place. Sort by `club_id` and `period_id`.

<details>
<summary>Hint 1</summary>

One of these clubs had a month with no income rows at all. Which table should the query start from so that the month still appears?

</details>

<details>
<summary>Hint 2</summary>

Cross join the clubs to the calendar, then left join one CTE for employment cost and one for income. Use `avg(...) over (partition by ...)` for the average month.

</details>

**Check yourself:** 3 clubs × 12 months is 36 rows. One row should be `No income`, one `Income incomplete`, and 34 `Measured`.

### Standard solution

```sql
with payroll_line as (
    select
        contract.club_id,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    union all
    select
        contract.employer_id as club_id,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
),
employment as (
    select
        club_id,
        period_id,
        sum(line_cost) as employment_cost
    from payroll_line
    group by
        club_id,
        period_id
),
revenue as (
    select
        owner_id,
        period_id,
        sum(amount) as external_income
    from vl.v_income_recognised
    where movement_class = 'external'
    group by
        owner_id,
        period_id
)
select
    club.club_id,
    club.club_name,
    calendar.period_id,
    employment.employment_cost,
    round(
        100 * employment.employment_cost
        / avg(employment.employment_cost) over (partition by club.club_id),
        1
    ) as pct_of_average_month,
    coalesce(revenue.external_income, 0.00) as external_income,
    case
        when monthly.return_status <> 'missing' then round(
            100 * employment.employment_cost
            / nullif(revenue.external_income, 0),
            1
        )
    end as cost_pct_of_income,
    case
        when monthly.return_status = 'missing' then 'Income incomplete'
        when coalesce(revenue.external_income, 0) = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from vl.club as club
cross join vl.reporting_period as calendar
inner join vl.club_return as monthly
    on monthly.club_id = club.club_id
    and monthly.period_id = calendar.period_id
left join employment
    on employment.club_id = club.club_id
    and employment.period_id = calendar.period_id
left join revenue
    on revenue.owner_id = club.club_id
    and revenue.period_id = calendar.period_id
where club.club_id in (304, 307, 408)
    and calendar.period_id between 202601 and 202612
order by
    club.club_id,
    calendar.period_id;
```

- `payroll_line` stacks player and staff payroll with `union all`, as D08-Q03 did. `employment` adds the lines up by club and month.
- `revenue` does the same for income from outside the league.
- The cross join makes every pair of club and month, whatever the other sources hold. This is the frame for the report.
- `vl.club_return` has one row per club and month, and says whether the income is complete.
- `avg(...) over (partition by club.club_id)` is the club's average month. The outer `where` runs first, so the average covers 2026 only.
- The first `case` gives no ratio when the return is missing, and `nullif` gives none when the income is zero. The second `case` says which of the two it was.

**A common mistake:** starting from the income, or using `inner join` to it. Owls FC has no income rows in June, so June disappears. You get 35 rows, and nothing on the page says that a month is missing. To catch it, count the months in each source, as Step 1 below does.

A second mistake is averaging the 12 monthly ratios to get the year. For Partenopei FC that gives 71.6, and the ratio for the year is 74.0. A small month and a large month get the same weight in the average. For the headline, divide the yearly totals.

### Overkill solution

```sql
-- Step 1: for each club, how many months does each source cover?
select
    club.club_id,
    (
        select count(*)
        from vl.reporting_period as calendar
        where calendar.period_id between 202601 and 202612
    ) as months_in_calendar,
    (
        select count(distinct cost.period_id)
        from vl.v_expense_recognised as cost
        where cost.owner_id = club.club_id
            and cost.category_code in ('player_wages', 'staff_wages')
            and cost.period_id between 202601 and 202612
    ) as months_with_payroll,
    (
        select count(distinct income.period_id)
        from vl.v_income_recognised as income
        where income.owner_id = club.club_id
            and income.movement_class = 'external'
            and income.period_id between 202601 and 202612
    ) as months_with_income,
    (
        select count(*)
        from vl.club_return as monthly
        where monthly.club_id = club.club_id
            and monthly.return_status = 'missing'
            and monthly.period_id between 202601 and 202612
    ) as missing_returns
from vl.club as club
where club.club_id in (304, 307, 408)
order by club.club_id;

-- Step 2: what does group by say the year and the average month should be?
select
    cost.owner_id as club_id,
    sum(cost.amount) as employment_cost_for_year,
    round(sum(cost.amount) / count(distinct cost.period_id), 2) as average_month
from vl.v_expense_recognised as cost
where cost.owner_id in (304, 307, 408)
    and cost.category_code in ('player_wages', 'staff_wages')
    and cost.period_id between 202601 and 202612
group by cost.owner_id
order by cost.owner_id;

-- Step 3: which months have no ratio, and what do we know about them?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    monthly.submitted_on,
    (
        select coalesce(sum(income.amount), 0.00)
        from vl.v_income_recognised as income
        where income.owner_id = monthly.club_id
            and income.period_id = monthly.period_id
            and income.movement_class = 'external'
    ) as income_recorded
from vl.club_return as monthly
where monthly.club_id in (304, 307, 408)
    and monthly.period_id between 202601 and 202612
    and monthly.return_status <> 'submitted'
order by
    monthly.club_id,
    monthly.period_id;

-- Step 4: what changed at Partenopei FC between September and November?
select
    cost.period_id,
    sum(cost.amount) filter (
        where cost.category_code = 'player_wages'
    ) as player_payroll_cost,
    sum(cost.amount) filter (
        where cost.category_code = 'staff_wages'
    ) as staff_payroll_cost,
    sum(cost.amount) as employment_cost
from vl.v_expense_recognised as cost
where cost.owner_id = 304
    and cost.category_code in ('player_wages', 'staff_wages')
    and cost.period_id between 202609 and 202611
group by cost.period_id
order by cost.period_id;

-- Answer: the same months, from the cost view, with the average joined back
with cost_by_month as (
    select
        cost.owner_id,
        cost.period_id,
        sum(cost.amount) as employment_cost
    from vl.v_expense_recognised as cost
    where cost.category_code in ('player_wages', 'staff_wages')
        and cost.period_id between 202601 and 202612
    group by
        cost.owner_id,
        cost.period_id
),
cost_by_club as (
    select
        cost_by_month.owner_id,
        avg(cost_by_month.employment_cost) as average_month
    from cost_by_month
    group by cost_by_month.owner_id
),
income_by_month as (
    select
        income.owner_id,
        income.period_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.movement_class = 'external'
        and income.period_id between 202601 and 202612
    group by
        income.owner_id,
        income.period_id
),
ratio_input as (
    select
        monthly.club_id,
        monthly.period_id,
        monthly.return_status,
        cost_by_month.employment_cost,
        cost_by_club.average_month,
        coalesce(income_by_month.external_income, 0.00) as external_income
    from vl.club_return as monthly
    left join cost_by_month
        on cost_by_month.owner_id = monthly.club_id
        and cost_by_month.period_id = monthly.period_id
    left join cost_by_club
        on cost_by_club.owner_id = monthly.club_id
    left join income_by_month
        on income_by_month.owner_id = monthly.club_id
        and income_by_month.period_id = monthly.period_id
    where monthly.club_id in (304, 307, 408)
        and monthly.period_id between 202601 and 202612
)
select
    club.club_id,
    club.club_name,
    ratio_input.period_id,
    ratio_input.employment_cost,
    round(
        100 * ratio_input.employment_cost / ratio_input.average_month,
        1
    ) as pct_of_average_month,
    ratio_input.external_income,
    case
        when ratio_input.return_status = 'missing' then null
        when ratio_input.external_income = 0 then null
        else round(
            100 * ratio_input.employment_cost / ratio_input.external_income,
            1
        )
    end as cost_pct_of_income,
    case
        when ratio_input.return_status = 'missing' then 'Income incomplete'
        when ratio_input.external_income = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from ratio_input
inner join vl.club as club
    on club.club_id = ratio_input.club_id
order by
    club.club_id,
    ratio_input.period_id;
```

Step 1 counts the months in each source. Payroll covers 12 at all three clubs. Income covers 11 at Owls FC (408). Kanaryalar FC (307) has income in all 12, but one return is missing.

<!-- verified-output:D14-Q05:overkill-step-1 -->
| club_id | months_in_calendar | months_with_payroll | months_with_income | missing_returns |
| ---: | ---: | ---: | ---: | ---: |
| 304 | 12 | 12 | 12 | 0 |
| 307 | 12 | 12 | 12 | 1 |
| 408 | 12 | 12 | 11 | 0 |

3 rows.
<!-- /verified-output -->

Step 2 is the `group by` check, read from the cost view. The yearly costs match D08-Q05: £28,862,700 at Partenopei FC, for example. Its average month is £2,405,225. The window divides by the same average, before any rounding.

<!-- verified-output:D14-Q05:overkill-step-2 -->
| club_id | employment_cost_for_year | average_month |
| ---: | ---: | ---: |
| 304 | 28862700.00 | 2405225.00 |
| 307 | 44046150.00 | 3670512.50 |
| 408 | 9300050.00 | 775004.17 |

3 rows.
<!-- /verified-output -->

Step 3 lists the months without a ratio. There are two, and they are different:

- Kanaryalar FC has a `missing` return for August. The £1,307,638.89 shown is only the part we know.
- Owls FC sent a `nil` return for June. The zero is confirmed, and a share of zero is undefined.

<!-- verified-output:D14-Q05:overkill-step-3 -->
| club_id | period_id | return_status | submitted_on | income_recorded |
| ---: | ---: | --- | --- | ---: |
| 307 | 202608 | missing | [NULL] | 1307638.89 |
| 408 | 202606 | nil | 2026-07-06 | 0.00 |

2 rows.
<!-- /verified-output -->

Step 4 explains October at Partenopei FC. Player cost is the same in all three months. Staff cost goes from £169,289.59 to £7,079,064.59 and back to £187,114.57. This is the manager change from D14-Q02.

<!-- verified-output:D14-Q05:overkill-step-4 -->
| period_id | player_payroll_cost | staff_payroll_cost | employment_cost |
| ---: | ---: | ---: | ---: |
| 202609 | 1657150.00 | 169289.59 | 1826439.59 |
| 202610 | 1657150.00 | 7079064.59 | 8736214.59 |
| 202611 | 1657150.00 | 187114.57 | 1844264.57 |

3 rows.
<!-- /verified-output -->

The answer uses no window. Costs come from `vl.v_expense_recognised`, which is built on the same payroll tables, and the average month has its own CTE. The list starts from `vl.club_return`, which already holds every club and month.

**What it costs:** four more queries and four CTEs. I would keep Step 3 with the report, because a reader may ask about each empty ratio.

### Verified results

Both answers return 36 rows and eight columns in the same sequence, sorted by `club_id`, then `period_id`. The tables show the first ten, Partenopei FC from January to October. Scroll down in your own grid for the two labelled months.

Standard:

<!-- verified-output:D14-Q05:standard -->
| club_id | club_name | period_id | employment_cost | pct_of_average_month | external_income | cost_pct_of_income | ratio_status |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | --- |
| 304 | Partenopei FC | 202601 | 1826439.59 | 75.9 | 2962342.71 | 61.7 | Measured |
| 304 | Partenopei FC | 202602 | 1826439.57 | 75.9 | 2881131.56 | 63.4 | Measured |
| 304 | Partenopei FC | 202603 | 1826439.59 | 75.9 | 2978783.14 | 61.3 | Measured |
| 304 | Partenopei FC | 202604 | 1826439.59 | 75.9 | 2863671.91 | 63.8 | Measured |
| 304 | Partenopei FC | 202605 | 1826439.57 | 75.9 | 2934158.01 | 62.2 | Measured |
| 304 | Partenopei FC | 202606 | 1826439.59 | 75.9 | 1836604.01 | 99.4 | Measured |
| 304 | Partenopei FC | 202607 | 1826439.59 | 75.9 | 1869154.38 | 97.7 | Measured |
| 304 | Partenopei FC | 202608 | 1826439.57 | 75.9 | 2995278.63 | 61.0 | Measured |
| 304 | Partenopei FC | 202609 | 1826439.59 | 75.9 | 4814238.25 | 37.9 | Measured |
| 304 | Partenopei FC | 202610 | 8736214.59 | 363.2 | 6594042.46 | 132.5 | Measured |

First 10 of 36 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D14-Q05:overkill -->
| club_id | club_name | period_id | employment_cost | pct_of_average_month | external_income | cost_pct_of_income | ratio_status |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | --- |
| 304 | Partenopei FC | 202601 | 1826439.59 | 75.9 | 2962342.71 | 61.7 | Measured |
| 304 | Partenopei FC | 202602 | 1826439.57 | 75.9 | 2881131.56 | 63.4 | Measured |
| 304 | Partenopei FC | 202603 | 1826439.59 | 75.9 | 2978783.14 | 61.3 | Measured |
| 304 | Partenopei FC | 202604 | 1826439.59 | 75.9 | 2863671.91 | 63.8 | Measured |
| 304 | Partenopei FC | 202605 | 1826439.57 | 75.9 | 2934158.01 | 62.2 | Measured |
| 304 | Partenopei FC | 202606 | 1826439.59 | 75.9 | 1836604.01 | 99.4 | Measured |
| 304 | Partenopei FC | 202607 | 1826439.59 | 75.9 | 1869154.38 | 97.7 | Measured |
| 304 | Partenopei FC | 202608 | 1826439.57 | 75.9 | 2995278.63 | 61.0 | Measured |
| 304 | Partenopei FC | 202609 | 1826439.59 | 75.9 | 4814238.25 | 37.9 | Measured |
| 304 | Partenopei FC | 202610 | 8736214.59 | 363.2 | 6594042.46 | 132.5 | Measured |

First 10 of 36 rows.
<!-- /verified-output -->

### What it means

Three months have a high ratio at Partenopei FC, for two reasons. In June and July, the ratio jumps to 99.4 and 97.7, but `pct_of_average_month` stays at 75.9. The cost did not move. The income fell, from £2,934,158.01 in May to £1,836,604.01 in June.

In October, the ratio is 132.5 and the cost is 363.2% of the average month. Income was the highest of the year, and the cost still passed it. That is the unusual movement the Chief Financial Officer asked for, and £6,900,000 of it is one payment with its employer cost.

So I read the two percentages together. The ratio alone cannot say which side moved.

Income arrives unevenly, so one month above 100 is not a verdict on a club. Partenopei FC's ratio for the year is 74.0. Further down your grid, Kanaryalar FC shows 100.2 in June and July, and Owls FC 120.4 in July, with costs just below their average month.

The two empty ratios do not mean the same thing. Owls FC confirmed that it had no income in June. Kanaryalar FC's return for August is missing, so its full income is unknown, and the £1,307,638.89 is only a part.

From January to September, Partenopei FC shows 75.9 and not 100, because October lifts the average. I do not judge a trend from this grid. Day 16 does that, with a proper window for it.

### Could we simplify or skip this?

**You can skip the cross join, and start from `vl.club_return`, if** that table has a row for every club and month. The Overkill answer does this. The primary key on `club_id` and `period_id` stops a repeated month. The check `returns_complete` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) looks for 768 rows, which is 32 clubs for 24 months.

**If that were not true,** a month without a return row would vanish from the report. Standard would lose it too, because it uses an inner join to the same table. The count of 36 is the quickest way to notice.

### Try one more thing

Change `avg(employment.employment_cost)` to `max(employment.employment_cost)`, and rename the column `pct_of_highest_month`. To verify it, find the one 100.0 at each club. It should be October for Partenopei FC, and September for the other two. The remaining months at Partenopei FC should show 20.9 or 21.1.

**You can now** find an unusual month, and say whether the cost moved or the income did.

## Reflection

Today I kept the detail and put the wider figure beside it. The habit I am keeping is to write down the comparison population before I write `over`. Which date, which clubs, and are the unknown salaries in or out? Then I run one `group by` to check the figure.

Before you close DBeaver, explain to someone, or write down, why the club filter in D14-Q04 has to come after the average.

**Optional next action:** change `(104, 304)` in D14-Q01 to `(101, 102)`. The two totals should be 128627500.00 and 125397150.00, the first two rows of D08-Q01.

## Next: Day 15

Next I build [consolidated reports](day-15.md) from several sources. I look at what `union` removes and `union all` keeps, and I use `intersect` and `except` to compare two sets of months. The rule from D14-Q05 comes back as well, in a report that keeps a confirmed zero apart from a missing return. Nothing needs resetting before you start.
