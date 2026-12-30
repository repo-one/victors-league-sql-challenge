# Day 16 · Trends and a simple forecast

The Chief Financial Officer wants the year on one page, month by month, up to the end of November. Then comes the harder question: what should December bring in? Today I build trends that keep their empty months, add running totals and rolling averages, and fix a forecast before I look at the answer.

[SQL for today](day-16.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can build a monthly trend in which an empty month still has a row. You can write a running total and a rolling average with a stated window, and check both by hand. You can also make a forecast from a fixed method, compare it with the actual, and say which lines missed and what the data can explain.

## One-minute recap

On [Day 15](day-15.md) I combined seven sources into one income ledger and one cost ledger. Four ideas from it come back today:

- `union all` keeps two rows that look the same, where `union` would merge them. I use it to add a total line in D16-Q05.
- `intersect` and `except` compared two lists of months. Owls FC had costs in June 2026 and no income. Today that month has to stay in the trend.
- Activity, a real zero and an unknown figure are three different things. `vl.club_return` tells them apart.
- The organiser's own report and the report for the whole competition answer different questions. A transfer between owners cancels in the combined one. So I say whose money I am counting: one club, or the 32 clubs together, without distributions.

From [Day 14](day-14.md), remember that a window function puts a figure beside each row and keeps the row. From D10-Q03, remember `lag()`, which reads a value from the row before.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-16.sql](day-16.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.reporting_period
where financial_year = 2026
order by period_id;
```

You should see 12 months, one on each row, from 202601 to 202612. Look at `close_date`, the day the books closed. It is the last day of the month in 11 of them. December closed early, on 28 December.

**The cut-off for today** is 30 November 2026, coded `NOV_CLOSE` in `vl.named_date`. A month belongs in a trend if it closed on or before that date. That gives 11 months, from January to November.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. D16-Q05 is the Phase 3 checkpoint, and its Standard answer has three queries to run in turn.

| Exercise | Jump to an answer |
| --- | --- |
| [D16-Q01 · Show the monthly revenue trend](#d16-q01--show-the-monthly-revenue-trend) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D16-Q02 · Show the monthly cost trend](#d16-q02--show-the-monthly-cost-trend) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D16-Q03 · Calculate cumulative revenue](#d16-q03--calculate-cumulative-revenue) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D16-Q04 · Calculate a rolling cost average](#d16-q04--calculate-a-rolling-cost-average) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D16-Q05 · Deliver the financial pack and a forecast](#d16-q05--deliver-the-financial-pack-and-a-forecast) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D16-Q01 · Show the monthly revenue trend

### Purpose

**Level:** Advanced · **You need:** the left join from D06-Q03, `coalesce` from D07-Q02 and `lag()` from D10-Q03

> "Show me Owls FC's income for each month from January to November 2026, and how it moved from one month to the next. If a month is empty, I want to see it, and I want to know why it's empty." — Club Finance Manager

The measure is recognised external income in GBP, by month, with the change on the month before. An analyst uses a trend like this to spot the month that needs a question.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.reporting_period`, `vl.v_income_recognised`, `vl.club_return` and `vl.named_date`.
- **One row represents** one month that closed by 30 November 2026.
- **Columns to expect:** `month_start`, `recognised_income`, `change_on_previous_month`, `return_note`.

Owls FC is club 408. `return_note` says whether the club's monthly return was received, was a nil return, or is missing.

### Your turn

Return the income of club 408 for each month from January to November 2026. Add the change on the previous month and a note about the return. Sort by month.

<details>
<summary>Hint 1</summary>

Which table has a row for every month, whether or not a club earned anything in it?

</details>

<details>
<summary>Hint 2</summary>

Add up the income by month in a CTE. Left join it to `vl.reporting_period`, and turn a missing total into 0.00. Use `lag()` after that, not before.

</details>

**Check yourself:** you should have 11 rows. June should show 0.00, and the change in July should be above zero.

### Standard solution

```sql
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    cross join cut_off
    where income.owner_id = 408
        and income.movement_class = 'external'
        and income.recognised_on <= cut_off.as_of_date
    group by income.period_id
),
month_trend as (
    select
        calendar.period_id,
        calendar.period_start as month_start,
        coalesce(month_income.recognised_income, 0.00) as recognised_income
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_income
        on month_income.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_trend.month_start,
    month_trend.recognised_income,
    month_trend.recognised_income
        - lag(month_trend.recognised_income) over (order by month_trend.month_start)
        as change_on_previous_month,
    case
        when monthly.return_status = 'submitted' then 'Return received'
        when monthly.return_status = 'nil' then 'Nil return'
        else 'Return missing'
    end as return_note
from month_trend
left join vl.club_return as monthly
    on monthly.period_id = month_trend.period_id
    and monthly.club_id = 408
order by month_trend.month_start;
```

- `cut_off` holds one date, so the date code is written once.
- `month_income` adds up the income of club 408 by month. It has no row for June, because the view has no June rows for this club.
- `month_trend` starts from `vl.reporting_period`. A complete list of dates or months that other tables are joined to is called a **date spine**. The left join keeps each month of the spine, with or without income.
- `coalesce(..., 0.00)` turns the missing June total into zero. That is safe here because `return_note` shows the reason beside it.
- `lag(...) over (order by month_start)` reads the income of the row before. The rows now include June, so the row before is also the month before.
- The first change is NULL, because the list starts in January and has no earlier row.
- The last join reads `vl.club_return`, which has one row for each club and month.

**A common mistake:** building the trend from the income rows alone. The query runs, and the result looks tidy, but June is not in it. July is then compared with May, and shows a fall of £635,851.59. Against June it is a rise of £636,764.69. The missing row changes the story, and there is no error.

To catch it, compare the number of rows with the number of months you asked for. Step 1 below runs the mistake, and Step 2 counts both.

### Overkill solution

```sql
-- Step 1: what does the trend look like without the calendar?
with month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    where income.owner_id = 408
        and income.movement_class = 'external'
        and income.period_id between 202601 and 202611
    group by income.period_id
)
select
    month_income.period_id,
    month_income.recognised_income,
    month_income.recognised_income
        - lag(month_income.recognised_income) over (order by month_income.period_id)
        as change_on_previous_row
from month_income
order by month_income.period_id;

-- Step 2: how many months should there be, and what should they add up to?
select
    (
        select count(*)
        from vl.reporting_period as calendar
        where calendar.period_id between 202601 and 202611
    ) as months_in_calendar,
    count(distinct income.period_id) as months_with_income,
    sum(income.amount) as income_to_cut_off
from vl.v_income_recognised as income
where income.owner_id = 408
    and income.movement_class = 'external'
    and income.period_id between 202601 and 202611;

-- Step 3: across all clubs, which monthly returns are nil or missing?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    (
        select coalesce(sum(income.amount), 0.00)
        from vl.v_income_recognised as income
        where income.owner_id = monthly.club_id
            and income.period_id = monthly.period_id
            and income.movement_class = 'external'
    ) as income_recorded
from vl.club_return as monthly
where monthly.period_id between 202601 and 202611
    and monthly.return_status <> 'submitted'
order by
    monthly.club_id,
    monthly.period_id;

-- Answer: the same trend, joining each month to the month before it
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_start,
        calendar.period_end,
        monthly.return_status,
        coalesce(sum(income.amount), 0.00) as recognised_income
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.club_return as monthly
        on monthly.period_id = calendar.period_id
        and monthly.club_id = 408
    left join vl.v_income_recognised as income
        on income.period_id = calendar.period_id
        and income.owner_id = 408
        and income.movement_class = 'external'
    where calendar.financial_year = 2026
    group by
        calendar.period_start,
        calendar.period_end,
        monthly.return_status
)
select
    this_month.period_start as month_start,
    this_month.recognised_income,
    this_month.recognised_income
        - previous_month.recognised_income as change_on_previous_month,
    case
        when this_month.return_status = 'submitted' then 'Return received'
        when this_month.return_status = 'nil' then 'Nil return'
        else 'Return missing'
    end as return_note
from month_trend as this_month
left join month_trend as previous_month
    on previous_month.period_end = this_month.period_start - 1
order by this_month.period_start;
```

Step 1 is the trend without the calendar. It has ten rows, and 202605 is followed by 202607. The heading says `change_on_previous_row`, because that is what `lag()` gives when a month is missing.

<!-- verified-output:D16-Q01:overkill-step-1 -->
| period_id | recognised_income | change_on_previous_row |
| ---: | ---: | ---: |
| 202601 | 1187828.74 | [NULL] |
| 202602 | 1221718.95 | 33890.21 |
| 202603 | 1248196.37 | 26477.42 |
| 202604 | 1174852.91 | -73343.46 |
| 202605 | 1272616.28 | 97763.37 |
| 202607 | 636764.69 | -635851.59 |
| 202608 | 1199291.28 | 562526.59 |
| 202609 | 2870980.51 | 1671689.23 |
| 202610 | 2052273.92 | -818706.59 |
| 202611 | 1226372.50 | -825901.42 |

10 rows.
<!-- /verified-output -->

Step 2 counts. The calendar has 11 months, and the income view has rows in 10 of them. The income adds up to £14,090,896.15, so the 11 rows of the answer should add up to that too.

<!-- verified-output:D16-Q01:overkill-step-2 -->
| months_in_calendar | months_with_income | income_to_cut_off |
| ---: | ---: | ---: |
| 11 | 10 | 14090896.15 |

1 row.
<!-- /verified-output -->

Step 3 asks which empty or incomplete months are known zeros. Up to November, two returns out of 352 were not normal submissions:

- Owls FC (408) sent a `nil` return for June. No other income was recorded, so June is a real 0.00.
- Kanaryalar FC (307) is `missing` for August. The view still has £1,307,638.89 for it, all from sponsorship agreements. The merchandise and domestic income are unknown, so that figure is a minimum.

<!-- verified-output:D16-Q01:overkill-step-3 -->
| club_id | period_id | return_status | income_recorded |
| ---: | ---: | --- | ---: |
| 307 | 202608 | missing | 1307638.89 |
| 408 | 202606 | nil | 0.00 |

2 rows.
<!-- /verified-output -->

The answer leaves `lag()` out. It joins each month to the one that ended the day before it began: `previous_month.period_end = this_month.period_start - 1`. That join looks for a date, so it cannot slide back to May.

**What it costs:** three more queries, and a self-join in place of one short window. I would keep `lag()` on a list of months I trust, and keep Step 2 beside it.

### Verified results

Both answers return 11 rows and four columns in the same sequence, sorted by `month_start`. The previews show the first ten, January to October.

Standard:

<!-- verified-output:D16-Q01:standard -->
| month_start | recognised_income | change_on_previous_month | return_note |
| --- | ---: | ---: | --- |
| 2026-01-01 | 1187828.74 | [NULL] | Return received |
| 2026-02-01 | 1221718.95 | 33890.21 | Return received |
| 2026-03-01 | 1248196.37 | 26477.42 | Return received |
| 2026-04-01 | 1174852.91 | -73343.46 | Return received |
| 2026-05-01 | 1272616.28 | 97763.37 | Return received |
| 2026-06-01 | 0.00 | -1272616.28 | Nil return |
| 2026-07-01 | 636764.69 | 636764.69 | Return received |
| 2026-08-01 | 1199291.28 | 562526.59 | Return received |
| 2026-09-01 | 2870980.51 | 1671689.23 | Return received |
| 2026-10-01 | 2052273.92 | -818706.59 | Return received |

First 10 of 11 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D16-Q01:overkill -->
| month_start | recognised_income | change_on_previous_month | return_note |
| --- | ---: | ---: | --- |
| 2026-01-01 | 1187828.74 | [NULL] | Return received |
| 2026-02-01 | 1221718.95 | 33890.21 | Return received |
| 2026-03-01 | 1248196.37 | 26477.42 | Return received |
| 2026-04-01 | 1174852.91 | -73343.46 | Return received |
| 2026-05-01 | 1272616.28 | 97763.37 | Return received |
| 2026-06-01 | 0.00 | -1272616.28 | Nil return |
| 2026-07-01 | 636764.69 | 636764.69 | Return received |
| 2026-08-01 | 1199291.28 | 562526.59 | Return received |
| 2026-09-01 | 2870980.51 | 1671689.23 | Return received |
| 2026-10-01 | 2052273.92 | -818706.59 | Return received |

First 10 of 11 rows.
<!-- /verified-output -->

### What it means

Income ran between £1.17 million and £1.27 million a month from January to May. June was a confirmed zero, and July came back at £636,764.69. September is the highest month at £2,870,980.51, and £1,539,603.50 of that is ticket income from two home matches.

The Club Finance Manager has two things to follow up. June is explained by the nil return, so the question is why the club had nothing to report. September depends on home matches, so it is not a level to expect each month. October had one, and income fell by £818,706.59.

The trend says when income moved. It does not say why.

### Could we simplify or skip this?

**You can skip the left join, and group the income rows directly, if** the club has income in each month of the range. No constraint in this database guarantees that. The nearest thing is `returns_complete`, in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql). It confirms a return line for each club and month, and a line can still say `nil`.

**If you assumed it here,** June would vanish and July would point the wrong way. A reader could notice the gap in a table of 11 rows. In a chart with a line drawn from May to July, it is much harder to see. I keep the spine in any report by month.

### Try one more thing

Change `408` to `307` in both places. To verify it, check that you still have 11 rows, and that August says `Return missing` with £1,307,638.89 beside it. That month is not a zero, and it is not complete either.

**You can now** build a trend that keeps its empty months, and say whether an empty month is zero or unknown.

## D16-Q02 · Show the monthly cost trend

### Purpose

**Level:** Advanced · **You need:** the date spine from D16-Q01, and operating costs from D05-Q02

> "Now the same months for Owls FC's costs. Split out pay, because I can't change that quickly. And use the month the cost belongs to, not the month we paid the bill." — Club Finance Manager

The measure is recognised operating cost in GBP, by month, split into employment cost and other costs. An analyst names the basis first: **recognised**, by the date a cost was incurred, or paid, by the date the cash left.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.reporting_period`, `vl.v_expense_recognised` and `vl.named_date`. Overkill also opens `vl.expense`, `vl.expense_payment`, and the payroll and contract tables for players and staff.
- **One row represents** one month that closed by 30 November 2026.
- **Columns to expect:** `month_start`, `employment_cost`, `other_costs`, `operating_costs`, `change_on_previous_month`.

Employment cost is the two categories `player_wages` and `staff_wages`, as in D14-Q05. Distributions are left out, as they were on Day 05.

### Your turn

Return the two kinds of cost and their total for club 408, for each month from January to November 2026. Add the change on the previous month. Sort by month.

<details>
<summary>Hint 1</summary>

A travel bill is dated 26 October and paid on 22 November. Which month's trend does it belong to on the basis you were asked for?

</details>

<details>
<summary>Hint 2</summary>

Reuse the shape of D16-Q01. In the first CTE, add up all costs once, and the two pay categories once more with `filter (where ...)`.

</details>

**Check yourself:** you should have 11 rows, the same months as in D16-Q01. The highest total should be in September.

### Standard solution

```sql
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_cost as (
    select
        cost.period_id,
        sum(cost.amount) filter (
            where cost.category_code in ('player_wages', 'staff_wages')
        ) as employment_cost,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    cross join cut_off
    where cost.owner_id = 408
        and cost.movement_class <> 'distribution'
        and cost.recognised_on <= cut_off.as_of_date
    group by cost.period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_cost.employment_cost, 0.00) as employment_cost,
        coalesce(month_cost.operating_costs, 0.00) as operating_costs
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_cost
        on month_cost.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_start,
    employment_cost,
    operating_costs - employment_cost as other_costs,
    operating_costs,
    operating_costs
        - lag(operating_costs) over (order by month_start)
        as change_on_previous_month
from month_trend
order by month_start;
```

- `month_cost` gives one row per month. The `filter` keeps the pay categories for `employment_cost`, and the second `sum` takes every cost.
- `recognised_on <= as_of_date` uses the date the cost was incurred, not the date it was paid.
- `month_trend` is the same spine as before, so this trend can sit beside the income trend, month for month.
- `other_costs` is worked out as a difference. The two parts then have to add up to the total.
- `lag(operating_costs)` compares with the month before.

**A common mistake:** using payment dates by accident. For November, the club's costs outside payroll were £257,860.10, and the cash paid for such costs was £710,400.40. On the cash basis November is the highest of the 11 months. On the recognised basis it is the lowest.

Both figures are correct, and each answers a different question. To catch the mix-up, put the two side by side, as Step 1 does below.

### Overkill solution

```sql
-- Step 1: how far apart are the cost of a month and the cash paid in it?
with recognised as (
    select
        cost.period_id,
        sum(cost.amount) as cost_recognised
    from vl.v_expense_recognised as cost
    where cost.owner_id = 408
        and cost.source_table = 'expense'
    group by cost.period_id
),
paid as (
    select
        calendar.period_id,
        sum(payment.amount) as cash_paid
    from vl.expense_payment as payment
    inner join vl.expense as expense
        on expense.expense_id = payment.expense_id
    inner join vl.reporting_period as calendar
        on payment.paid_on between calendar.period_start and calendar.period_end
    where expense.owner_id = 408
    group by calendar.period_id
)
select
    calendar.period_id,
    coalesce(recognised.cost_recognised, 0.00) as cost_recognised,
    coalesce(paid.cash_paid, 0.00) as cash_paid,
    coalesce(recognised.cost_recognised, 0.00)
        - coalesce(paid.cash_paid, 0.00) as difference
from vl.reporting_period as calendar
left join recognised
    on recognised.period_id = calendar.period_id
left join paid
    on paid.period_id = calendar.period_id
where calendar.period_id between 202601 and 202611
order by calendar.period_id;

-- Step 2: what does each source contribute, and does every month have a cost?
select
    cost.source_table,
    cost.movement_class,
    count(*) as cost_rows,
    count(distinct cost.period_id) as months_with_cost,
    sum(cost.amount) as cost_to_cut_off
from vl.v_expense_recognised as cost
where cost.owner_id = 408
    and cost.period_id between 202601 and 202611
group by
    cost.source_table,
    cost.movement_class
order by cost.source_table;

-- Answer: the same trend, built from the three source tables
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
calendar_month as (
    select
        calendar.period_id,
        calendar.period_start,
        calendar.period_end
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
),
cost_line as (
    select
        payroll.period_id,
        'employment' as cost_type,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where contract.club_id = 408
    union all
    select
        payroll.period_id,
        'employment' as cost_type,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where contract.employer_id = 408
    union all
    select
        calendar_month.period_id,
        'other' as cost_type,
        expense.amount
    from vl.expense as expense
    inner join calendar_month
        on expense.expense_date between calendar_month.period_start and calendar_month.period_end
    where expense.owner_id = 408
),
month_total as (
    select
        calendar_month.period_start as month_start,
        coalesce(
            sum(cost_line.amount) filter (where cost_line.cost_type = 'employment'),
            0.00
        ) as employment_cost,
        coalesce(
            sum(cost_line.amount) filter (where cost_line.cost_type = 'other'),
            0.00
        ) as other_costs
    from calendar_month
    left join cost_line
        on cost_line.period_id = calendar_month.period_id
    group by calendar_month.period_start
)
select
    month_total.month_start,
    month_total.employment_cost,
    month_total.other_costs,
    month_total.employment_cost + month_total.other_costs as operating_costs,
    month_total.employment_cost + month_total.other_costs
        - lag(month_total.employment_cost + month_total.other_costs) over (
            order by month_total.month_start
        ) as change_on_previous_month
from month_total
order by month_total.month_start;
```

Step 1 compares cost and cash for bills, which are the costs held in `vl.expense`. Payroll is left out. In 11 months the two bases do not agree once. In September £294,137.10 more was incurred than paid. In November £452,540.30 more was paid than incurred, and £636,874.23 of the cash settled October bills.

<!-- verified-output:D16-Q02:overkill-step-1 -->
| period_id | cost_recognised | cash_paid | difference |
| ---: | ---: | ---: | ---: |
| 202601 | 272115.70 | 59318.99 | 212796.71 |
| 202602 | 274941.60 | 314515.74 | -39574.14 |
| 202603 | 276849.72 | 217021.54 | 59828.18 |
| 202604 | 273614.90 | 337705.92 | -64091.02 |
| 202605 | 270729.44 | 247986.91 | 22742.53 |
| 202606 | 261148.39 | 289132.48 | -27984.09 |
| 202607 | 260220.88 | 276888.94 | -16668.06 |
| 202608 | 375337.67 | 205097.48 | 170240.19 |
| 202609 | 815863.42 | 521726.32 | 294137.10 |
| 202610 | 742624.73 | 702122.00 | 40502.73 |

First 10 of 11 rows.
<!-- /verified-output -->

November is the row to compare with the mistake above:

<!-- verified-output:D16-Q02:overkill-step-1 rows=last -->
| period_id | cost_recognised | cash_paid | difference |
| ---: | ---: | ---: | ---: |
| 202611 | 257860.10 | 710400.40 | -452540.30 |

Row 11 of 11.
<!-- /verified-output -->

Step 2 lists what the total is made of. Three sources contribute, and each has a cost in all 11 months. So no month is empty here, and the spine changes nothing today. I know that because I counted.

<!-- verified-output:D16-Q02:overkill-step-2 -->
| source_table | movement_class | cost_rows | months_with_cost | cost_to_cut_off |
| --- | --- | ---: | ---: | ---: |
| expense | external | 84 | 11 | 4081306.55 |
| player_payroll | external | 275 | 11 | 7327416.65 |
| staff_payroll | external | 154 | 11 | 1205870.83 |

3 rows.
<!-- /verified-output -->

The answer does not use the view. It stacks the two payroll tables and the bills with `union all`, as in D15-Q02. Then it joins the stack to the calendar once and adds up each kind of cost.

**What it costs:** two more queries, and an answer that repeats the four parts of payroll cost twice. It is a good test of the view and a poor report to maintain.

### Verified results

Both answers return 11 rows and five columns in the same sequence, sorted by `month_start`. The previews show the first ten, January to October.

Standard:

<!-- verified-output:D16-Q02:standard -->
| month_start | employment_cost | other_costs | operating_costs | change_on_previous_month |
| --- | ---: | ---: | ---: | ---: |
| 2026-01-01 | 766762.52 | 272115.70 | 1038878.22 | [NULL] |
| 2026-02-01 | 766762.46 | 274941.60 | 1041704.06 | 2825.84 |
| 2026-03-01 | 766762.52 | 276849.72 | 1043612.24 | 1908.18 |
| 2026-04-01 | 766762.52 | 273614.90 | 1040377.42 | -3234.82 |
| 2026-05-01 | 766762.46 | 270729.44 | 1037491.90 | -2885.52 |
| 2026-06-01 | 766762.52 | 261148.39 | 1027910.91 | -9580.99 |
| 2026-07-01 | 766762.52 | 260220.88 | 1026983.40 | -927.51 |
| 2026-08-01 | 766762.46 | 375337.67 | 1142100.13 | 115116.73 |
| 2026-09-01 | 865662.52 | 815863.42 | 1681525.94 | 539425.81 |
| 2026-10-01 | 766762.52 | 742624.73 | 1509387.25 | -172138.69 |

First 10 of 11 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D16-Q02:overkill -->
| month_start | employment_cost | other_costs | operating_costs | change_on_previous_month |
| --- | ---: | ---: | ---: | ---: |
| 2026-01-01 | 766762.52 | 272115.70 | 1038878.22 | [NULL] |
| 2026-02-01 | 766762.46 | 274941.60 | 1041704.06 | 2825.84 |
| 2026-03-01 | 766762.52 | 276849.72 | 1043612.24 | 1908.18 |
| 2026-04-01 | 766762.52 | 273614.90 | 1040377.42 | -3234.82 |
| 2026-05-01 | 766762.46 | 270729.44 | 1037491.90 | -2885.52 |
| 2026-06-01 | 766762.52 | 261148.39 | 1027910.91 | -9580.99 |
| 2026-07-01 | 766762.52 | 260220.88 | 1026983.40 | -927.51 |
| 2026-08-01 | 766762.46 | 375337.67 | 1142100.13 | 115116.73 |
| 2026-09-01 | 865662.52 | 815863.42 | 1681525.94 | 539425.81 |
| 2026-10-01 | 766762.52 | 742624.73 | 1509387.25 | -172138.69 |

First 10 of 11 rows.
<!-- /verified-output -->

### What it means

Employment cost is £766,762.46 or £766,762.52 in ten of the 11 months. September is the exception, at £865,662.52. The payroll tables show why: £86,000 of win bonuses, plus the 15% employer cost on them.

Other costs move with the matches. August's total rises by £115,116.73, before a ball is kicked. Of that, £89,988.35 is travel and accommodation for the first away match, on 1 September. Both bills are dated 31 August. The rest is general overheads.

The Club Finance Manager can plan for a steady base and a match season on top of it. June is worth a second look beside D16-Q01: the club had £1,027,910.91 of costs and no income.

The trend shows cost, not cash. It does not say when the money left the bank.

### Could we simplify or skip this?

**You can skip the calendar here if** the club has a cost in each month. Step 2 shows that it does, for this club and these months. No constraint guarantees it for another club or year.

**If that were not true,** the empty month would drop out, and `lag()` would compare the wrong two months, as in D16-Q01. The calendar costs one short CTE, so I keep it. It also keeps the income and cost trends the same length.

### Try one more thing

Change `408` to `304`, which is Partenopei FC. To verify it, check that October shows £10,458,167.26, up by £7,303,676.45. Employment cost makes up £6,909,775.00 of the rise. D14-Q02 found the reason: a one-off payment that cost £6,900,000 with the employer cost on it.

**You can now** put costs on the same months as income, and name the basis before you compare.

## D16-Q03 · Calculate cumulative revenue

### Purpose

**Level:** Advanced · **You need:** the date spine from D16-Q01, and `sum(...) over` from D14-Q01

> "How much had Roten FC brought in by the end of each month, from January to November 2026? I want to see the year build up, and the last figure has to match the ledger." — Head of Financial Planning

The measure is **cumulative income**: recognised external income in GBP from 1 January to the end of each month. An analyst uses it to say how far through the year's income a club was at the end of any month.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.reporting_period`, `vl.v_income_recognised` and `vl.named_date`. Overkill also opens `vl.club_return`.
- **One row represents** one month that closed by 30 November 2026.
- **Columns to expect:** `month_start`, `recognised_income`, `cumulative_income`.

Roten FC is club 101.

### Your turn

Return the income of club 101 for each month from January to November 2026, with the total from January up to and including that month. Sort by month.

<details>
<summary>Hint 1</summary>

For the March row, which months belong in the total? And for April?

</details>

<details>
<summary>Hint 2</summary>

On Day 14, `sum(...) over (partition by ...)` gave the same total on each row. Now put an `order by` inside the brackets, and say where the window starts and stops.

</details>

**Check yourself:** the first cumulative figure should be the same as January's income. The last should match a plain `sum` of all 11 months: £200,084,705.98.

### Standard solution

```sql
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    cross join cut_off
    where income.owner_id = 101
        and income.movement_class = 'external'
        and income.recognised_on <= cut_off.as_of_date
    group by income.period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_income.recognised_income, 0.00) as recognised_income
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_income
        on month_income.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_start,
    recognised_income,
    sum(recognised_income) over (
        order by month_start
        rows between unbounded preceding and current row
    ) as cumulative_income
from month_trend
order by month_start;
```

- `month_trend` is the spine from D16-Q01 with a different club.
- `sum(...) over (...)` adds up a window of rows and keeps each row. A total that grows from row to row is a **running total**.
- `order by month_start` inside the brackets puts the window in time order.
- `rows between unbounded preceding and current row` is the **window frame**: the rows of the window that count for the current row. In words: from the first row, up to and including this one.
- The last `order by` sorts the result. It is separate from the one inside the window.

**A common mistake:** leaving the frame out. PostgreSQL then uses a default frame that also takes in any row tied with the current one. Here each month has its own date, so the answer happens to be the same. That is why the habit is easy to miss.

The default shows itself when dates repeat. To catch it, run Step 2 below on single income rows. Six of them share one date, and all six show the full total.

### Overkill solution

```sql
-- Step 1: what should the last cumulative figure be, and is any return missing?
select
    sum(income.amount) as income_to_cut_off,
    count(distinct income.period_id) as months_with_income,
    (
        select count(*)
        from vl.club_return as monthly
        where monthly.club_id = 101
            and monthly.period_id between 202601 and 202611
            and monthly.return_status = 'missing'
    ) as missing_returns
from vl.v_income_recognised as income
where income.owner_id = 101
    and income.movement_class = 'external'
    and income.period_id between 202601 and 202611;

-- Step 2: what happens if I leave out the frame and the dates repeat?
select
    income.recognised_on,
    income.category_code,
    income.amount,
    sum(income.amount) over (
        order by income.recognised_on
    ) as total_without_frame,
    sum(income.amount) over (
        order by
            income.recognised_on,
            income.category_code,
            income.source_key
        rows between unbounded preceding and current row
    ) as total_with_frame
from vl.v_income_recognised as income
where income.owner_id = 101
    and income.movement_class = 'external'
    and income.period_id = 202601
order by
    income.recognised_on,
    income.category_code,
    income.source_key;

-- Answer: the same running total, with group by and no window
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_start,
        coalesce(sum(income.amount), 0.00) as recognised_income
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.v_income_recognised as income
        on income.period_id = calendar.period_id
        and income.owner_id = 101
        and income.movement_class = 'external'
    where calendar.financial_year = 2026
    group by calendar.period_start
)
select
    this_month.period_start as month_start,
    this_month.recognised_income,
    sum(month_so_far.recognised_income) as cumulative_income
from month_trend as this_month
inner join month_trend as month_so_far
    on month_so_far.period_start <= this_month.period_start
group by
    this_month.period_start,
    this_month.recognised_income
order by this_month.period_start;
```

Step 1 sets the control total. Income to the cut-off is £200,084,705.98, from 11 months, and no return is missing. The last row of the answer has to match it.

<!-- verified-output:D16-Q03:overkill-step-1 -->
| income_to_cut_off | months_with_income | missing_returns |
| ---: | ---: | ---: |
| 200084705.98 | 11 | 0 |

1 row.
<!-- /verified-output -->

Step 2 looks at the six income rows of January, all recognised on 31 January. Without a frame, each row shows £16,351,652.28, because the six rows are tied on the date. With `rows` and a sort that has no ties, the total grows line by line and reaches the same figure.

<!-- verified-output:D16-Q03:overkill-step-2 -->
| recognised_on | category_code | amount | total_without_frame | total_with_frame |
| --- | --- | ---: | ---: | ---: |
| 2026-01-31 | club_sponsorship | 2975000.00 | 16351652.28 | 2975000.00 |
| 2026-01-31 | club_sponsorship | 1841666.67 | 16351652.28 | 4816666.67 |
| 2026-01-31 | club_sponsorship | 1416666.67 | 16351652.28 | 6233333.34 |
| 2026-01-31 | club_sponsorship | 850000.00 | 16351652.28 | 7083333.34 |
| 2026-01-31 | domestic_operations | 7255251.03 | 16351652.28 | 14338584.37 |
| 2026-01-31 | merchandise | 2013067.91 | 16351652.28 | 16351652.28 |

6 rows.
<!-- /verified-output -->

The answer has no window. It joins each month to itself and to all the months before it, then adds them up with `group by`. January meets one row, and November meets 11.

**What it costs:** two more queries and a join that grows quickly: 11 months make 66 pairs. The window reads the list in order and is shorter to write. I use the join to check that I understand the frame.

### Verified results

Both answers return 11 rows and three columns in the same sequence, sorted by `month_start`. The previews show the first ten, January to October.

Standard:

<!-- verified-output:D16-Q03:standard -->
| month_start | recognised_income | cumulative_income |
| --- | ---: | ---: |
| 2026-01-01 | 16351652.28 | 16351652.28 |
| 2026-02-01 | 16371047.94 | 32722700.22 |
| 2026-03-01 | 16890660.60 | 49613360.82 |
| 2026-04-01 | 16581054.92 | 66194415.74 |
| 2026-05-01 | 16882804.01 | 83077219.75 |
| 2026-06-01 | 12543506.91 | 95620726.66 |
| 2026-07-01 | 13194083.11 | 108814809.77 |
| 2026-08-01 | 18568450.60 | 127383260.37 |
| 2026-09-01 | 27426288.05 | 154809548.42 |
| 2026-10-01 | 22235176.30 | 177044724.72 |

First 10 of 11 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D16-Q03:overkill -->
| month_start | recognised_income | cumulative_income |
| --- | ---: | ---: |
| 2026-01-01 | 16351652.28 | 16351652.28 |
| 2026-02-01 | 16371047.94 | 32722700.22 |
| 2026-03-01 | 16890660.60 | 49613360.82 |
| 2026-04-01 | 16581054.92 | 66194415.74 |
| 2026-05-01 | 16882804.01 | 83077219.75 |
| 2026-06-01 | 12543506.91 | 95620726.66 |
| 2026-07-01 | 13194083.11 | 108814809.77 |
| 2026-08-01 | 18568450.60 | 127383260.37 |
| 2026-09-01 | 27426288.05 | 154809548.42 |
| 2026-10-01 | 22235176.30 | 177044724.72 |

First 10 of 11 rows.
<!-- /verified-output -->

The last row, November, is the one that has to match the control total:

<!-- verified-output:D16-Q03:standard rows=last -->
| month_start | recognised_income | cumulative_income |
| --- | ---: | ---: |
| 2026-11-01 | 23039981.26 | 200084705.98 |

Row 11 of 11.
<!-- /verified-output -->

### What it means

By the end of June, Roten FC had recognised £95,620,726.66. By the end of October it was £177,044,724.72. So four months brought in £81,423,998.06, against £95,620,726.66 for the six before them.

D05-Q01 gave £220,000,000.00 for the full year. So the first six months brought in 43.5% of it, and £19,915,294.02 was left for December. The Head of Financial Planning can see that half the calendar year is not half the income. September is the highest month, at £27,426,288.05.

A cumulative line hides weak months, because it can go flat but cannot fall while income is zero or more. Read it beside the monthly column.

### Could we simplify or skip this?

**You can skip the frame if** no two rows share a sort value. Here the unique constraint `reporting_period_period_start_uq` guarantees it: no two months in the calendar have the same first day, and the trend has one row for each.

**If that were not true,** tied rows would all show the total at the end of the tie. The last figure would still match the control total, so that check would not warn you. The frame is one line, and I write it each time.

### Try one more thing

Change `101` to `408`. To verify it, check that May and June both show £6,105,213.25, because June added nothing. The last row should show £14,090,896.15, the control total from D16-Q01.

**You can now** write a running total with a stated frame, and check its first and last rows.

## D16-Q04 · Calculate a rolling cost average

### Purpose

**Level:** Advanced · **You need:** the window frame from D16-Q03, and `avg(...) over` from D14-Q04

> "Roten FC's monthly costs jump about. Give me a three-month average for each month from January to November 2026, so I can see the direction. And tell me where you don't have three months yet." — Head of Financial Planning

The measure is a **rolling average**: the mean operating cost in GBP of a month and the two before it. An analyst uses it to calm a jumpy line, and says how many months are behind each figure.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.reporting_period`, `vl.v_expense_recognised` and `vl.named_date`. Overkill also opens `vl.v_income_recognised`.
- **One row represents** one month that closed by 30 November 2026.
- **Columns to expect:** `month_start`, `operating_costs`, `months_in_window`, `rolling_average`, `window_note`.

### Your turn

Return the operating costs of club 101 for each month from January to November 2026. Add the average of the last three months, the number of months in it, and a note when there are fewer than three. Sort by month.

<details>
<summary>Hint 1</summary>

The March window holds January, February and March. What is in the January window?

</details>

<details>
<summary>Hint 2</summary>

The frame no longer starts at the first row. It starts two rows back: `rows between 2 preceding and current row`. Use the same frame with `count(*)`.

</details>

**Check yourself:** you should have 11 rows, and the first two should say `Short window`. Add up the first three costs, divide by 3, and compare with the March average.

### Standard solution

```sql
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_cost as (
    select
        cost.period_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    cross join cut_off
    where cost.owner_id = 101
        and cost.movement_class <> 'distribution'
        and cost.recognised_on <= cut_off.as_of_date
    group by cost.period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_cost.operating_costs, 0.00) as operating_costs
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_cost
        on month_cost.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
),
rolling as (
    select
        month_start,
        operating_costs,
        count(*) over (
            order by month_start
            rows between 2 preceding and current row
        ) as months_in_window,
        avg(operating_costs) over (
            order by month_start
            rows between 2 preceding and current row
        ) as average_cost
    from month_trend
)
select
    month_start,
    operating_costs,
    months_in_window,
    round(average_cost, 2) as rolling_average,
    case
        when months_in_window < 3 then 'Short window'
        else 'Three months'
    end as window_note
from rolling
order by month_start;
```

- `month_cost` and `month_trend` are the steps from D16-Q02, for club 101 and with one total.
- `rows between 2 preceding and current row` is the frame. In words: this row and the two before it, so three rows at most.
- `avg(...) over (...)` works out the mean of the rows in the frame. At the start of the list it averages what there is.
- `count(*) over (...)` uses the same frame, and shows how many months that was.
- `window_note` turns the count into words, so nobody reads January as a three-month figure.
- `round` is in the last step, so the average keeps its full precision until then.

**A common mistake:** forgetting that the frame counts rows, not months. If a month is missing from the list, "two rows back" reaches further into the past. The average still looks normal.

Roten FC has a cost in each month, so its figures cannot show this. Owls FC's income can, because June has no rows. To catch it, compare the average with and without the calendar, as Step 2 does below.

### Overkill solution

```sql
-- Step 1: what do the first three months average, with no window at all?
select
    count(distinct cost.period_id) as months,
    sum(cost.amount) as three_month_cost,
    round(sum(cost.amount) / 3, 2) as average_by_hand
from vl.v_expense_recognised as cost
where cost.owner_id = 101
    and cost.movement_class <> 'distribution'
    and cost.period_id between 202601 and 202603;

-- Step 2: what does the frame do when a month is not in the list?
with month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    where income.owner_id = 408
        and income.movement_class = 'external'
        and income.period_id between 202601 and 202611
    group by income.period_id
),
without_calendar as (
    select
        month_income.period_id,
        min(month_income.period_id) over (
            order by month_income.period_id
            rows between 2 preceding and current row
        ) as first_month_in_frame,
        avg(month_income.recognised_income) over (
            order by month_income.period_id
            rows between 2 preceding and current row
        ) as average_of_rows
    from month_income
),
with_calendar as (
    select
        calendar.period_id,
        avg(coalesce(month_income.recognised_income, 0.00)) over (
            order by calendar.period_id
            rows between 2 preceding and current row
        ) as average_of_months
    from vl.reporting_period as calendar
    left join month_income
        on month_income.period_id = calendar.period_id
    where calendar.period_id between 202601 and 202611
)
select
    with_calendar.period_id,
    without_calendar.first_month_in_frame,
    round(without_calendar.average_of_rows, 2) as average_of_rows,
    round(with_calendar.average_of_months, 2) as average_of_months
from with_calendar
left join without_calendar
    on without_calendar.period_id = with_calendar.period_id
where with_calendar.period_id between 202605 and 202609
order by with_calendar.period_id;

-- Answer: the same average, finding each window by date
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_start,
        coalesce(sum(cost.amount), 0.00) as operating_costs
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.v_expense_recognised as cost
        on cost.period_id = calendar.period_id
        and cost.owner_id = 101
        and cost.movement_class <> 'distribution'
    where calendar.financial_year = 2026
    group by calendar.period_start
)
select
    this_month.period_start as month_start,
    this_month.operating_costs,
    count(*) as months_in_window,
    round(sum(window_month.operating_costs) / count(*), 2) as rolling_average,
    case
        when count(*) < 3 then 'Short window'
        else 'Three months'
    end as window_note
from month_trend as this_month
inner join month_trend as window_month
    on window_month.period_start <= this_month.period_start
    and window_month.period_start >= this_month.period_start - interval '2 months'
group by
    this_month.period_start,
    this_month.operating_costs
order by this_month.period_start;
```

Step 1 is the hand check. January, February and March add up to £44,167,923.35. Divided by 3, that is £14,722,641.12. The March row of the answer has to match it.

<!-- verified-output:D16-Q04:overkill-step-1 -->
| months | three_month_cost | average_by_hand |
| ---: | ---: | ---: |
| 3 | 44167923.35 | 14722641.12 |

1 row.
<!-- /verified-output -->

Step 2 runs the mistake on Owls FC's income, for May to September:

- `average_of_rows` has no calendar behind it. June has no row at all. July's window starts at 202604, so it averages April, May and July and gives £1,028,077.96.
- `average_of_months` starts from the calendar. July's window is May, June and July, with 0.00 for June, and gives £636,460.32.

By September both windows hold July, August and September, and the two averages agree again.

<!-- verified-output:D16-Q04:overkill-step-2 -->
| period_id | first_month_in_frame | average_of_rows | average_of_months |
| ---: | ---: | ---: | ---: |
| 202605 | 202603 | 1231888.52 | 1231888.52 |
| 202606 | [NULL] | [NULL] | 815823.06 |
| 202607 | 202604 | 1028077.96 | 636460.32 |
| 202608 | 202605 | 1036224.08 | 612018.66 |
| 202609 | 202607 | 1569012.16 | 1569012.16 |

5 rows.
<!-- /verified-output -->

The answer finds each window by date. It joins a month to the months that start no earlier than two months before it, with `this_month.period_start - interval '2 months'`. Then `sum` divided by `count(*)` gives the mean.

**What it costs:** two more queries and a self-join. In return, the window is defined by dates, so a missing row cannot stretch it. With a full calendar underneath, the frame is enough.

### Verified results

Both answers return 11 rows and five columns in the same sequence, sorted by `month_start`. The previews show the first ten, January to October.

Standard:

<!-- verified-output:D16-Q04:standard -->
| month_start | operating_costs | months_in_window | rolling_average | window_note |
| --- | ---: | ---: | ---: | --- |
| 2026-01-01 | 14622004.45 | 1 | 14622004.45 | Short window |
| 2026-02-01 | 14809552.89 | 2 | 14715778.67 | Short window |
| 2026-03-01 | 14736366.01 | 3 | 14722641.12 | Three months |
| 2026-04-01 | 14879655.61 | 3 | 14808524.84 | Three months |
| 2026-05-01 | 14769541.70 | 3 | 14795187.77 | Three months |
| 2026-06-01 | 14837967.74 | 3 | 14829055.02 | Three months |
| 2026-07-01 | 14900805.97 | 3 | 14836105.14 | Three months |
| 2026-08-01 | 15002494.79 | 3 | 14913756.17 | Three months |
| 2026-09-01 | 17953162.61 | 3 | 15952154.46 | Three months |
| 2026-10-01 | 17059857.49 | 3 | 16671838.30 | Three months |

First 10 of 11 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D16-Q04:overkill -->
| month_start | operating_costs | months_in_window | rolling_average | window_note |
| --- | ---: | ---: | ---: | --- |
| 2026-01-01 | 14622004.45 | 1 | 14622004.45 | Short window |
| 2026-02-01 | 14809552.89 | 2 | 14715778.67 | Short window |
| 2026-03-01 | 14736366.01 | 3 | 14722641.12 | Three months |
| 2026-04-01 | 14879655.61 | 3 | 14808524.84 | Three months |
| 2026-05-01 | 14769541.70 | 3 | 14795187.77 | Three months |
| 2026-06-01 | 14837967.74 | 3 | 14829055.02 | Three months |
| 2026-07-01 | 14900805.97 | 3 | 14836105.14 | Three months |
| 2026-08-01 | 15002494.79 | 3 | 14913756.17 | Three months |
| 2026-09-01 | 17953162.61 | 3 | 15952154.46 | Three months |
| 2026-10-01 | 17059857.49 | 3 | 16671838.30 | Three months |

First 10 of 11 rows.
<!-- /verified-output -->

The last row is November:

<!-- verified-output:D16-Q04:standard rows=last -->
| month_start | operating_costs | months_in_window | rolling_average | window_note |
| --- | ---: | ---: | ---: | --- |
| 2026-11-01 | 15501034.56 | 3 | 16838018.22 | Three months |

Row 11 of 11.
<!-- /verified-output -->

### What it means

Look at August and September. The monthly cost jumps by £2,950,667.82, from £15,002,494.79 to £17,953,162.61. The rolling average moves by £1,038,398.29, from £14,913,756.17 to £15,952,154.46.

That is its use and its limit. It calms a single month, and it reacts late. In November the cost fell to £15,501,034.56, yet the average reached its highest point, £16,838,018.22. September and October were still in the window.

The Head of Financial Planning can use the average for direction. For "what happened last month?", the monthly column is the one to read. January and February are not three-month figures, and the note says so.

### Could we simplify or skip this?

**You can skip `months_in_window` and the note if** the calendar starts two months before the first row you show, and those months have real figures. Each visible row would then have a full window.

Income has real rows for 2025. Costs do not. The table comment on `vl.expense` says it holds operating costs of 2026, and the payroll tables cover 2026 as well.

**If you started the cost calendar in November 2025 anyway,** `coalesce` would show 0.00 for two months whose costs are unknown. January's average would be a third of the true level, with a count of 3 beside it. The short window is the honest answer, so I keep the label.

### Try one more thing

Make it a six-month average. Change `2 preceding` to `5 preceding` in both windows, `< 3` to `< 6`, and the label to `'Six months'`. To verify it, check that the first five rows now say `Short window`, and that June shows £14,775,848.07.

**You can now** write a rolling average, check one row by hand, and label the rows that do not have a full window.

## D16-Q05 · Deliver the financial pack and a forecast

### Purpose

**Level:** Advanced · **You need:** the four exercises above, and the first forecast from D12-Q05; this is the Phase 3 checkpoint

> "Give me the year to the end of November 2026 for all 32 clubs on one page. Then forecast December's income using nothing after 30 November, and once December has closed, show me how far out you were." — Chief Financial Officer

There are two measures. The pack shows recognised external income, operating costs and the result, by month. The forecast is expected external income for December 2026, by stream, in GBP.

An analyst uses the second part to learn how much trust a method deserves. That works only if the method is fixed before the answer is known.

### Before you start

- **Data:** the clean installed database, with December 2026 closed.
- **Open:** `vl.reporting_period`, `vl.v_income_recognised`, `vl.v_expense_recognised`, `vl.club_return` and `vl.named_date`. Overkill also opens `vl.fixture` and `vl.finance_category`.
- **One row represents** one month in Step 1. In Step 2 and the answer it is one income stream, and the answer adds a row for the total.
- **Columns to expect:** `income_stream`, `forecast_cut_off`, `method`, `forecast_income`, `actual_income`, `variance`, `variance_pct`, `variance_label`.

**The method, fixed before we start:**

- For each stream, December is the average of the last three closed months: September, October and November 2026.
- It uses income recognised by 30 November 2026, for the 32 clubs, without distributions.
- It assumes that December is like those three months. It makes no allowance for the season or for the match calendar.
- 30 November is the cut-off of the figures, not the day the forecast could have been run. The last November return arrived on 17 December, so a complete run was not possible before then.

December is the **held-out** month: a period whose actual figure exists, and which the forecast is not allowed to read. **Variance** is the actual less the forecast. Below zero means less income than expected.

### Your turn

Build three results, in this order:

1. The pack: income, costs, result and cumulative income by month, with the number of missing returns.
2. The forecast for December, by stream, with its base months and its method.
3. The same forecast beside the December actual, with the variance and a total line. Sort by stream, with the total last.

<details>
<summary>Hint 1</summary>

If someone changed a December figure tomorrow, which of your three results should change?

</details>

<details>
<summary>Hint 2</summary>

Take the last three closed months from the calendar: sort it from the latest, and use `limit 3`. Put the forecast in one CTE and the December actual in another. Let them meet in the last step.

</details>

**Check yourself:** the pack should have 11 rows, the forecast four and the comparison five. The forecast total should be £315,356,917.42. Work it out before you look at December.

### Standard solution

```sql
-- Step 1: the pack, for all 32 clubs, up to the cut-off
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    cross join cut_off
    where income.owner_id <> 1
        and income.movement_class = 'external'
        and income.recognised_on <= cut_off.as_of_date
    group by income.period_id
),
month_cost as (
    select
        cost.period_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    cross join cut_off
    where cost.owner_id <> 1
        and cost.movement_class <> 'distribution'
        and cost.recognised_on <= cut_off.as_of_date
    group by cost.period_id
),
month_return as (
    select
        period_id,
        count(*) filter (where return_status = 'missing') as missing_returns
    from vl.club_return
    group by period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_income.recognised_income, 0.00) as recognised_income,
        coalesce(month_cost.operating_costs, 0.00) as operating_costs,
        month_return.missing_returns
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_income
        on month_income.period_id = calendar.period_id
    left join month_cost
        on month_cost.period_id = calendar.period_id
    left join month_return
        on month_return.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_start,
    recognised_income,
    operating_costs,
    case
        when missing_returns = 0 then recognised_income - operating_costs
    end as operating_result,
    sum(recognised_income) over (
        order by month_start
        rows between unbounded preceding and current row
    ) as cumulative_income,
    missing_returns
from month_trend
order by month_start;

-- Step 2: the forecast for December, fixed before any December figure is read
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
base_month as (
    select calendar.period_id
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.close_date <= cut_off.as_of_date
    order by calendar.period_id desc
    limit 3
)
select
    income.category_code as income_stream,
    round(sum(income.amount) / 3, 2) as forecast_income,
    min(income.period_id) as first_base_month,
    max(income.period_id) as last_base_month,
    'Average of the last three closed months' as method
from vl.v_income_recognised as income
inner join base_month
    on base_month.period_id = income.period_id
where income.owner_id <> 1
    and income.movement_class = 'external'
group by income.category_code
order by income.category_code;

-- Answer: the same forecast beside the December actual that was held back
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
base_month as (
    select calendar.period_id
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.close_date <= cut_off.as_of_date
    order by calendar.period_id desc
    limit 3
),
forecast as (
    select
        income.category_code as income_stream,
        round(sum(income.amount) / 3, 2) as forecast_income
    from vl.v_income_recognised as income
    inner join base_month
        on base_month.period_id = income.period_id
    where income.owner_id <> 1
        and income.movement_class = 'external'
    group by income.category_code
),
held_out as (
    select
        category_code as income_stream,
        sum(amount) as actual_income
    from vl.v_income_recognised
    where owner_id <> 1
        and movement_class = 'external'
        and period_id = 202612
    group by category_code
),
stream_line as (
    select
        forecast.income_stream,
        forecast.forecast_income,
        coalesce(held_out.actual_income, 0.00) as actual_income
    from forecast
    left join held_out
        on held_out.income_stream = forecast.income_stream
),
report_line as (
    select
        income_stream,
        forecast_income,
        actual_income
    from stream_line
    union all
    select
        'total' as income_stream,
        sum(forecast_income) as forecast_income,
        sum(actual_income) as actual_income
    from stream_line
)
select
    report_line.income_stream,
    cut_off.as_of_date as forecast_cut_off,
    'Average of the last three closed months' as method,
    report_line.forecast_income,
    report_line.actual_income,
    report_line.actual_income - report_line.forecast_income as variance,
    round(
        100 * (report_line.actual_income - report_line.forecast_income)
        / nullif(report_line.forecast_income, 0),
        1
    ) as variance_pct,
    case
        when report_line.actual_income > report_line.forecast_income then 'Above forecast'
        when report_line.actual_income < report_line.forecast_income then 'Below forecast'
        else 'On forecast'
    end as variance_label
from report_line
cross join cut_off
order by report_line.income_stream;
```

Run the three queries one at a time.

**Step 1, the pack,** puts today's tools on one page:

- `month_income`, `month_cost` and `month_return` each have one row per month, so the joins cannot repeat a figure.
- `owner_id <> 1` leaves out the organiser. `movement_class` leaves out the £40 million the organiser shared with the clubs on 30 November.
- `operating_result` appears when no return is missing. August has one missing, so its result is NULL, as in D05-Q05.
- `cumulative_income` uses the frame from D16-Q03. August adds only what was recorded, so from August on the total is a minimum.

<!-- verified-output:D16-Q05:standard-step-1 -->
| month_start | recognised_income | operating_costs | operating_result | cumulative_income | missing_returns |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2026-01-01 | 207156095.74 | 188853952.40 | 18302143.34 | 207156095.74 | 0 |
| 2026-02-01 | 205992396.43 | 189302761.60 | 16689634.83 | 413148492.17 | 0 |
| 2026-03-01 | 211917071.98 | 189278886.91 | 22638185.07 | 625065564.15 | 0 |
| 2026-04-01 | 205526383.91 | 189263573.02 | 16262810.89 | 830591948.06 | 0 |
| 2026-05-01 | 209184429.11 | 189628259.44 | 19556169.67 | 1039776377.17 | 0 |
| 2026-06-01 | 136868052.41 | 189529275.74 | -52661223.33 | 1176644429.58 | 0 |
| 2026-07-01 | 136790393.11 | 189445377.49 | -52654984.38 | 1313434822.69 | 0 |
| 2026-08-01 | 209913474.15 | 190845506.88 | [NULL] | 1523348296.84 | 1 |
| 2026-09-01 | 327531090.40 | 227202562.79 | 100328527.61 | 1850879387.24 | 0 |
| 2026-10-01 | 330107304.83 | 237666146.23 | 92441158.60 | 2180986692.07 | 0 |

First 10 of 11 rows.
<!-- /verified-output -->

The last row, November, closes the pack:

<!-- verified-output:D16-Q05:standard-step-1 rows=last -->
| month_start | recognised_income | operating_costs | operating_result | cumulative_income | missing_returns |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2026-11-01 | 288432357.01 | 214332007.29 | 74100349.72 | 2469419049.08 | 0 |

Row 11 of 11.
<!-- /verified-output -->

**Step 2, the forecast,** is where the method is fixed:

- `base_month` takes the three latest months that had closed by the cut-off.
- The inner join keeps the income of those months. December closed on 28 December, after the cut-off, so 202612 is not one of them. No December row can join.
- `sum(...) / 3` divides by three months. A month without income would count as zero.
- `first_base_month`, `last_base_month` and `method` write the assumptions into the result.

<!-- verified-output:D16-Q05:standard-step-2 -->
| income_stream | forecast_income | first_base_month | last_base_month | method |
| --- | ---: | ---: | ---: | --- |
| club_sponsorship | 55896250.00 | 202609 | 202611 | Average of the last three closed months |
| domestic_operations | 133364978.24 | 202609 | 202611 | Average of the last three closed months |
| merchandise | 26514613.68 | 202609 | 202611 | Average of the last three closed months |
| ticketing | 99581075.50 | 202609 | 202611 | Average of the last three closed months |

4 rows.
<!-- /verified-output -->

**The answer** repeats the forecast without a change, and reads December in a separate CTE:

- `held_out` is the first place where period 202612 appears.
- `stream_line` left joins the actual to the forecast, so a forecast stream stays even if December had none of it.
- `union all` adds the total line. It adds up the rounded lines above it, so the page adds up. That makes it 1p more than the average of the unrounded total, £315,356,917.41.
- `variance_pct` divides by the forecast, with `nullif` in case a forecast is zero.
- `total` comes last because it sorts after `ticketing`. That is luck. Overkill sorts by a line number instead.

**A common mistake:** letting December into its own forecast. If `base_month` filters on `period_status = 'closed'` instead of the cut-off, the three latest months are October, November and December. The forecast becomes £290,873,537.59 and the variance shrinks to −12.6%.

It looks like a better method. It is a method that has seen the answer. To catch it, print the base months beside the forecast, as Step 2 does. The last one should be before the month you predict.

### Overkill solution

```sql
-- Step 1: what is the forecast built on, and is any of it unknown or from December?
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
base_month as (
    select calendar.period_id
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.close_date <= cut_off.as_of_date
    order by calendar.period_id desc
    limit 3
)
select
    base_month.period_id,
    (
        select max(income.recognised_on)
        from vl.v_income_recognised as income
        where income.period_id = base_month.period_id
            and income.owner_id <> 1
            and income.movement_class = 'external'
    ) as latest_income_date,
    count(*) as club_returns,
    count(*) filter (where monthly.return_status = 'missing') as missing_returns,
    max(monthly.submitted_on) as last_return_arrived
from base_month
inner join vl.club_return as monthly
    on monthly.period_id = base_month.period_id
group by base_month.period_id
order by base_month.period_id;

-- Step 2: how would the same method have done in the months before the cut-off?
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_id,
        coalesce(sum(income.amount), 0.00) as actual_income
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.v_income_recognised as income
        on income.period_id = calendar.period_id
        and income.owner_id <> 1
        and income.movement_class = 'external'
    where calendar.financial_year = 2026
    group by calendar.period_id
),
back_test as (
    select
        month_trend.period_id,
        month_trend.actual_income,
        count(*) over (
            order by month_trend.period_id
            rows between 3 preceding and 1 preceding
        ) as months_in_base,
        avg(month_trend.actual_income) over (
            order by month_trend.period_id
            rows between 3 preceding and 1 preceding
        ) as average_before
    from month_trend
)
select
    back_test.period_id,
    round(back_test.average_before, 2) as forecast_income,
    back_test.actual_income,
    round(
        100 * (back_test.actual_income - back_test.average_before)
        / nullif(back_test.average_before, 0),
        1
    ) as variance_pct
from back_test
where back_test.months_in_base = 3
order by back_test.period_id;

-- Step 3: now that the forecast is fixed, what does the match calendar say?
with hosted_match as (
    select
        calendar.period_id,
        count(*) as matches_hosted_by_clubs
    from vl.fixture as fixture
    inner join vl.reporting_period as calendar
        on fixture.match_date between calendar.period_start and calendar.period_end
    where fixture.ticket_owner_id <> 1
    group by calendar.period_id
),
ticket_income as (
    select
        income.period_id,
        sum(income.amount) as club_ticket_income
    from vl.v_income_recognised as income
    where income.owner_id <> 1
        and income.category_code = 'ticketing'
    group by income.period_id
)
select
    hosted_match.period_id,
    hosted_match.matches_hosted_by_clubs,
    ticket_income.club_ticket_income
from hosted_match
left join ticket_income
    on ticket_income.period_id = hosted_match.period_id
order by hosted_match.period_id;

-- Answer: the same comparison, from one grid of streams and months
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
numbered_month as (
    select
        calendar.period_id,
        calendar.close_date <= cut_off.as_of_date as is_before_cut_off,
        row_number() over (
            partition by calendar.close_date <= cut_off.as_of_date
            order by calendar.period_id desc
        ) as months_back
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.financial_year = 2026
),
stream as (
    select category.category_code
    from vl.finance_category as category
    where category.category_code in (
        'club_sponsorship', 'domestic_operations', 'merchandise', 'ticketing'
    )
),
month_grid as (
    select
        stream.category_code,
        numbered_month.period_id,
        numbered_month.is_before_cut_off,
        coalesce(sum(income.amount), 0.00) as month_income
    from stream
    cross join numbered_month
    left join vl.v_income_recognised as income
        on income.category_code = stream.category_code
        and income.period_id = numbered_month.period_id
        and income.owner_id <> 1
        and income.movement_class = 'external'
    where numbered_month.months_back <= 3
    group by
        stream.category_code,
        numbered_month.period_id,
        numbered_month.is_before_cut_off
),
stream_line as (
    select
        month_grid.category_code,
        round(
            avg(month_grid.month_income) filter (where month_grid.is_before_cut_off),
            2
        ) as forecast_income,
        sum(month_grid.month_income) filter (
            where not month_grid.is_before_cut_off
        ) as actual_income
    from month_grid
    group by month_grid.category_code
),
report_line as (
    select
        1 as line_order,
        stream_line.category_code as income_stream,
        stream_line.forecast_income,
        stream_line.actual_income
    from stream_line
    union all
    select
        2 as line_order,
        'total' as income_stream,
        sum(stream_line.forecast_income) as forecast_income,
        sum(stream_line.actual_income) as actual_income
    from stream_line
)
select
    report_line.income_stream,
    cut_off.as_of_date as forecast_cut_off,
    'Average of the last three closed months' as method,
    report_line.forecast_income,
    report_line.actual_income,
    report_line.actual_income - report_line.forecast_income as variance,
    round(
        100 * (report_line.actual_income - report_line.forecast_income)
        / nullif(report_line.forecast_income, 0),
        1
    ) as variance_pct,
    case
        when report_line.actual_income > report_line.forecast_income then 'Above forecast'
        when report_line.actual_income < report_line.forecast_income then 'Below forecast'
        else 'On forecast'
    end as variance_label
from report_line
cross join cut_off
order by
    report_line.line_order,
    report_line.income_stream;
```

Step 1 inspects the base. The latest income is dated 30 November, and none of the 96 returns is missing. One date needs an explanation: the last November return arrived on 17 December.

That is why the method calls 30 November the cut-off of the figures. Going by the returns, a complete version of this forecast was possible from 17 December, before December closed on the 28th.

<!-- verified-output:D16-Q05:overkill-step-1 -->
| period_id | latest_income_date | club_returns | missing_returns | last_return_arrived |
| ---: | --- | ---: | ---: | --- |
| 202609 | 2026-09-30 | 32 | 0 | 2026-10-18 |
| 202610 | 2026-10-31 | 32 | 0 | 2026-11-18 |
| 202611 | 2026-11-30 | 32 | 0 | 2026-12-17 |

3 rows.
<!-- /verified-output -->

Step 2 runs the same method on earlier months, which is called a **back-test**. The frame is new: `rows between 3 preceding and 1 preceding` means the three rows before this one, without this one. A month is therefore not part of its own forecast.

It gives eight tests, April to November. January to March are left out, because each has fewer than three months before it in this list. April and May came within 1.5%. Five of the other six missed by more than 25%.

- **September** came out at +103.2%. June and July, the two lowest months, were in its base, and September brought the first ticket income.
- **November** came out at −0.3%, which looks excellent. I read it as luck. Its base mixed August, at £209,913,474.15, with two months above £327 million, and the average happened to land near the actual.

So one close test does not show that the method is reliable. August also has a missing return. The September, October and November forecasts, and the August actual, are therefore too low by an unknown amount.

<!-- verified-output:D16-Q05:overkill-step-2 -->
| period_id | forecast_income | actual_income | variance_pct |
| ---: | ---: | ---: | ---: |
| 202604 | 208355188.05 | 205526383.91 | -1.4 |
| 202605 | 207811950.77 | 209184429.11 | 0.7 |
| 202606 | 208875961.67 | 136868052.41 | -34.5 |
| 202607 | 183859621.81 | 136790393.11 | -25.6 |
| 202608 | 160947624.88 | 209913474.15 | 30.4 |
| 202609 | 161190639.89 | 327531090.40 | 103.2 |
| 202610 | 224744985.89 | 330107304.83 | 46.9 |
| 202611 | 289183956.46 | 288432357.01 | -0.3 |

8 rows.
<!-- /verified-output -->

Step 3 comes after the forecast is fixed, and looks at the largest miss, ticketing. Clubs hosted 48 matches in September, 48 in October and 24 in November. In December they hosted four, the semi-finals. The final is left out, because its ticket income belongs to the organiser.

<!-- verified-output:D16-Q05:overkill-step-3 -->
| period_id | matches_hosted_by_clubs | club_ticket_income |
| ---: | ---: | ---: |
| 202609 | 48 | 110262719.00 |
| 202610 | 48 | 114673245.50 |
| 202611 | 24 | 73807262.00 |
| 202612 | 4 | 15200342.50 |

4 rows.
<!-- /verified-output -->

The answer builds one grid of streams and months, and splits it at the cut-off with a true-or-false column. A stream with no income in a month would have a row with 0.00. `line_order` keeps the total last on purpose.

**What it costs:** three more queries and a longer answer. Step 1 and Step 2 are worth keeping. Both could be run from 17 December, before December closed, and they warn the reader how far off the method can be.

### Verified results

Both answers return five rows and eight columns in the same sequence: four streams in alphabetical order, then the total.

Standard:

<!-- verified-output:D16-Q05:standard -->
| income_stream | forecast_cut_off | method | forecast_income | actual_income | variance | variance_pct | variance_label |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| club_sponsorship | 2026-11-30 | Average of the last three closed months | 55896250.00 | 55619583.31 | -276666.69 | -0.5 | Below forecast |
| domestic_operations | 2026-11-30 | Average of the last three closed months | 133364978.24 | 132725193.13 | -639785.11 | -0.5 | Below forecast |
| merchandise | 2026-11-30 | Average of the last three closed months | 26514613.68 | 50535831.98 | 24021218.30 | 90.6 | Above forecast |
| ticketing | 2026-11-30 | Average of the last three closed months | 99581075.50 | 15200342.50 | -84380733.00 | -84.7 | Below forecast |
| total | 2026-11-30 | Average of the last three closed months | 315356917.42 | 254080950.92 | -61275966.50 | -19.4 | Below forecast |

5 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D16-Q05:overkill -->
| income_stream | forecast_cut_off | method | forecast_income | actual_income | variance | variance_pct | variance_label |
| --- | --- | --- | ---: | ---: | ---: | ---: | --- |
| club_sponsorship | 2026-11-30 | Average of the last three closed months | 55896250.00 | 55619583.31 | -276666.69 | -0.5 | Below forecast |
| domestic_operations | 2026-11-30 | Average of the last three closed months | 133364978.24 | 132725193.13 | -639785.11 | -0.5 | Below forecast |
| merchandise | 2026-11-30 | Average of the last three closed months | 26514613.68 | 50535831.98 | 24021218.30 | 90.6 | Above forecast |
| ticketing | 2026-11-30 | Average of the last three closed months | 99581075.50 | 15200342.50 | -84380733.00 | -84.7 | Below forecast |
| total | 2026-11-30 | Average of the last three closed months | 315356917.42 | 254080950.92 | -61275966.50 | -19.4 | Below forecast |

5 rows.
<!-- /verified-output -->

### What it means

**The pack.** June and July each show a loss of almost £52.7 million. Income fell to about £137 million a month, while costs stayed above £189 million. August has no result, because one return is missing. By 30 November the clubs had recognised at least £2,469,419,049.08.

**The forecast** was £315,356,917.42, and December brought in £254,080,950.92. That is £61,275,966.50 below the forecast, or −19.4%. For a budget, that is a poor forecast.

The lines say more than the total:

- **Ticketing** was £84,380,733.00 below. The three base months averaged 40 matches hosted by clubs. December had four.
- **Merchandise** was £24,021,218.30 above, or +90.6%. December 2025 was also 88.6% above the average of the three months before it, so the data held a warning before the cut-off. It does not say why. Christmas shopping is my guess.
- **Club sponsorship** was 0.5% below. One agreement, worth £276,666.67 a month, ended on 30 November. That accounts for the miss, to within 2p.
- **Domestic operations** was also 0.5% below. From September to December it stayed between £131.0 million and £135.8 million a month.

The two large misses point in opposite directions. Together they come to £108,401,951.30, but in the total they net to £60,359,514.70. So −19.4% hides a ticketing miss of −84.7% and a merchandise miss of +90.6%.

The Chief Financial Officer should not use this method for ticketing or merchandise. It came close for the other two streams, but that is one month's evidence.

**The limits:**

- The database holds one season of this competition, so there is no earlier December with matches to learn from.
- Ticket income follows the fixtures, and the method ignores them. Both semi-finals were set by 25 November, so the four matches that clubs would host in December were known at the cut-off.
- One comparison is one result. It does not measure how accurate the method will be next time.
- December 2026 closed on 28 December. The [financial model](../FINANCIAL_MODEL.md) says that it still holds a full month of contract income, payroll and overheads. That is an assumption.

I leave the forecast as it was. A better method is a new forecast, for a month whose actual I have not seen.

### Could we simplify or skip this?

**You can skip working out the forecast again in the answer if** it was saved when it was made, with its cut-off and its method. This database has no table for that, so the query has to repeat it.

**If you rely on repeating it,** a correction to November's income would change the forecast without a trace. The variance would then compare December with a forecast nobody made. At work I would save the four lines on the day, in a table or a dated file.

You can also skip the average for club sponsorship, because the agreements are signed. D12-Q05 reads that income from `vl.v_contract_recognition`, where the agreement that ended on 30 November has no December row. I keep the average for income that has no schedule.

### Try one more thing

In the answer, use six months instead of three: change `limit 3` to `limit 6` and `/ 3` to `/ 6`, and correct the `method` text. To verify it, check that the total variance is now £15,807,172.26, or +6.6%.

Then read the lines. Merchandise is still 74.8% above and ticketing 69.5% below, and domestic operations is now 28.0% above. The total is closer because the misses above and below cancel more. Choosing six months now, after seeing December, would be the common mistake in a new form.

**You can now** fix a forecast, test it against a month it has not seen, and explain a miss line by line.

## Phase 3 recap

That was the checkpoint, and the end of Phase 3. Here is what each day added:

| Day | What I can do now | The question I ask first |
| --- | --- | --- |
| 11 | Keep contracted, due, recognised and received apart | Which of the four amounts is this? |
| 12 | Test dates and project from signed schedules | On which date, and does the last day count? |
| 13 | Work out what a match contributes | Does the cost belong to the owner of the income? |
| 14 | Put a wider figure beside each row | Compared with which rows? |
| 15 | Combine many sources into one report | Is it one event, two events, or a transfer? |
| 16 | Build trends and test a forecast | Is each month there, and what did I know at the time? |

If you can write D16-Q05 with only the hints, you are ready for Phase 4. If one part felt shaky, repeat the exercise that introduced it: the calendar in D16-Q01, windows in D14-Q01, or the first forecast in D12-Q05.

## Reflection

Today the most useful row was an empty one, and the most useful forecast was one that missed. The habit I am keeping is to start from the list of months, and to write down the method before I look at the result.

Before you close DBeaver, explain to someone, or write down, why July rises in one version of D16-Q01 and falls in the other. Then explain why −0.3% for November was not enough reason to trust the December forecast.

**Optional next action:** change `'NOV_CLOSE'` to `'SETTLEMENT'` in D16-Q01, so that the cut-off is 28 December. You should have 12 rows, and December should show £1,409,103.85.

## Next: Day 17

Next I start Phase 4 with [query performance](day-17.md). Today's reports read the same large views several times, and I never asked how PostgreSQL does it. I learn to read a plan with `explain`, compare the estimated rows with the actual ones, and work out what an index is for. Nothing needs resetting before you start.
