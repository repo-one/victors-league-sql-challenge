# Day 15 · Consolidated reporting

The Finance Director wants one report for the whole competition. Income from outside and the costs of running everything sit in seven tables. An eighth holds 33 payments from the organiser to the clubs. The organiser and the 32 clubs each report on their own. Today I stack the seven sources into one ledger for income and one for costs. Then I check them against the finished views and build a report for the clubs, the organiser and everyone together.

[SQL for today](day-15.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can stack different sources into one list without losing or repeating an event. You can compare two lists of months, and you can keep activity, zero and unknown apart in a report. You can also explain why a payment between two owners counts in their own reports and disappears from the combined one.

## One-minute recap

On [Day 14](day-14.md) I looked inside payroll. Window functions put a club total beside each row without collapsing the rows. They also ranked players within their club, and set a salary beside the average for its position. The last exercise compared employment cost with income, month by month. Two ideas from that day come back:

- A payroll row costs base pay, bonus, one-off pay and employer cost together. Player and staff pay sit in separate tables.
- A month with no income needs a reason beside it. `vl.club_return` says whether the club confirmed a zero or sent nothing.

Three more come from earlier days:

- `union all` stacks rows with the same shape, as in D09-Q01.
- From [Day 07](day-07.md), an income view is a finished stack of several sources, and the money each row describes has one owner.
- From D09-Q05, `except` returns the rows of one list that are not in another.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-15.sql](day-15.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select
    contract_ref,
    partner_id,
    category_code,
    start_date,
    end_date,
    total_value
from vl.commercial_contract
where owner_id = 203
order by contract_ref;
```

You should see four sponsorship agreements for Leões FC. The last two have the same dates and the same value, £9,570,000, but different partners. Keep them in mind for D15-Q01.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

| Exercise | Jump to an answer |
| --- | --- |
| [D15-Q01 · Combine the income streams](#d15-q01--combine-the-income-streams) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D15-Q02 · Combine the cost sources](#d15-q02--combine-the-cost-sources) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D15-Q03 · Compare the months in income and costs](#d15-q03--compare-the-months-in-income-and-costs) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D15-Q04 · Build the consolidated club report](#d15-q04--build-the-consolidated-club-report) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D15-Q05 · Build the organiser's income and cost report](#d15-q05--build-the-organisers-income-and-cost-report) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D15-Q01 · Combine the income streams

### Purpose

**Level:** Advanced · **You need:** `union all` from D09-Q01, and recognised income from D05-Q01

> "Agreements, monthly returns and ticket sales reach us as three separate files. Please put all our 2026 income from outside the league into one ledger. Then show me what each stream adds up to." — Group Financial Controller

The measure is external recognised income in GBP, for all 33 owners, from January to December 2026. External means that the money came from outside: from sponsors, broadcasters and fans, not from the league to a club. An analyst builds a ledger like this so that each later report starts from the same rows.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_contract_recognition`, `vl.club_monthly_income`, `vl.ticket_sale`, `vl.fixture` and `vl.reporting_period`. The first one spreads each row of `vl.commercial_contract` over its months.
- **One row represents** one income event inside the ledger: an agreement in a month, a club's monthly stream, or a ticket category at a match. In the answer, one row is one stream.
- **Columns to expect:** `source_table`, `category_code`, `income_events`, `total_income`.

A **ledger** is one list of money events in a common shape. Here the shape is source, owner, category, month and amount.

### Your turn

Stack the three sources into one ledger. Then return the number of events and the total for each source and category in 2026. Sort by total, highest first, then by category.

<details>
<summary>Hint 1</summary>

For each source, ask who owns the money, what kind it is, and in which month it was earned. Which of those are missing from `vl.ticket_sale`?

</details>

<details>
<summary>Hint 2</summary>

Write three `select` blocks with the same five columns in the same sequence, joined by `union all`, inside a CTE. For tickets, `vl.fixture` gives the owner and the date, and `vl.reporting_period` turns the date into a month.

</details>

**Check yourself:** you should have eight rows. The `income_events` column should add up to 2,757.

### Standard solution

```sql
with revenue_ledger as (
    select
        'commercial_contract' as source_table,
        owner_id,
        category_code,
        period_id,
        amount
    from vl.v_contract_recognition
    where period_status = 'closed'
    union all
    select
        'club_monthly_income' as source_table,
        club_id as owner_id,
        category_code,
        period_id,
        amount
    from vl.club_monthly_income
    union all
    select
        'ticket_sale' as source_table,
        fixture.ticket_owner_id as owner_id,
        'ticketing' as category_code,
        period.period_id,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    inner join vl.reporting_period as period
        on fixture.match_date between period.period_start and period.period_end
    where fixture.fixture_status = 'completed'
)
select
    source_table,
    category_code,
    count(*) as income_events,
    sum(amount) as total_income
from revenue_ledger
where period_id between 202601 and 202612
group by
    source_table,
    category_code
order by total_income desc, category_code;
```

- The first block takes the agreements, already spread evenly over their months. `period_status = 'closed'` leaves out future months.
- The second block takes merchandise and domestic operations as the clubs reported them.
- The third block works out net ticket receipts. The owner is `ticket_owner_id`, because the organiser owns the tickets of the final.
- `union all` stacks the blocks and keeps each row, even one that looks like another.
- The last part filters the year once, for all three sources, and then adds up.

`union all` matches columns by position, not by name. If a text column lands on an amount, PostgreSQL refuses with error `42804`: `UNION types text and numeric cannot be matched`. If you swap the owner and the period in the second block only, both are whole numbers and there is no error. The answer then has six rows, because the year filter reads a club ID as a month and drops the monthly returns.

**A common mistake:** writing `union` instead of `union all`. `union` compares whole rows and keeps one of each set of identical ones. Club sponsorship falls from 1,415 events to 1,403, and its total by £4,785,000. The other seven rows are unchanged and there is no error, so it is easy to miss. To catch it, ask which rows look the same once the agreement is left out:

```sql
select
    recognition.owner_id,
    recognition.category_code,
    recognition.period_id,
    recognition.amount,
    count(*) as events,
    min(contract.contract_ref) as first_agreement,
    max(contract.contract_ref) as second_agreement
from vl.v_contract_recognition as recognition
inner join vl.commercial_contract as contract
    on contract.contract_id = recognition.contract_id
where recognition.period_id between 202601 and 202612
group by
    recognition.owner_id,
    recognition.category_code,
    recognition.period_id,
    recognition.amount
having count(*) > 1
order by
    recognition.owner_id,
    recognition.period_id;
```

An empty result would mean that no agreement rows can merge. Here there are 12 rows, one for each month of 2026, all for owner 203.

### Overkill solution

```sql
-- Step 1: how much would the ledger lose if identical rows were merged?
with revenue_ledger as (
    select
        'commercial_contract' as source_table,
        recognition.owner_id,
        recognition.category_code,
        recognition.period_id,
        recognition.amount
    from vl.v_contract_recognition as recognition
    where recognition.period_id between 202601 and 202612
    union all
    select
        'club_monthly_income' as source_table,
        monthly.club_id as owner_id,
        monthly.category_code,
        monthly.period_id,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.period_id between 202601 and 202612
    union all
    select
        'ticket_sale' as source_table,
        fixture.ticket_owner_id as owner_id,
        'ticketing' as category_code,
        period.period_id,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    inner join vl.reporting_period as period
        on fixture.match_date between period.period_start and period.period_end
    where fixture.fixture_status = 'completed'
        and period.period_id between 202601 and 202612
),
merged_ledger as (
    select distinct
        revenue_ledger.source_table,
        revenue_ledger.owner_id,
        revenue_ledger.category_code,
        revenue_ledger.period_id,
        revenue_ledger.amount
    from revenue_ledger
)
select
    (select count(*) from revenue_ledger) as rows_kept_by_union_all,
    (select count(*) from merged_ledger) as rows_kept_by_union,
    (select sum(revenue_ledger.amount) from revenue_ledger) as total_with_union_all,
    (select sum(merged_ledger.amount) from merged_ledger) as total_with_union;

-- Step 2: which rows look the same once the agreement is left out?
select
    recognition.owner_id,
    recognition.category_code,
    recognition.period_id,
    recognition.amount,
    count(*) as events,
    min(contract.contract_ref) as first_agreement,
    max(contract.contract_ref) as second_agreement
from vl.v_contract_recognition as recognition
inner join vl.commercial_contract as contract
    on contract.contract_id = recognition.contract_id
where recognition.period_id between 202601 and 202612
group by
    recognition.owner_id,
    recognition.category_code,
    recognition.period_id,
    recognition.amount
having count(*) > 1
order by
    recognition.owner_id,
    recognition.period_id;

-- Step 3: is that one agreement entered twice, or two agreements?
select
    contract.contract_ref,
    contract.owner_id,
    partner.partner_name,
    contract.signed_on,
    contract.start_date,
    contract.end_date,
    contract.total_value
from vl.commercial_contract as contract
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
where contract.contract_ref in ('CL203-C-03', 'CL203-C-04')
order by contract.contract_ref;

-- Step 4: does my ledger match the finished income view, event by event?
with revenue_ledger as (
    select
        'commercial_contract' as source_table,
        concat(recognition.contract_id, ':', recognition.period_id) as source_key,
        recognition.amount
    from vl.v_contract_recognition as recognition
    where recognition.period_id between 202601 and 202612
    union all
    select
        'club_monthly_income' as source_table,
        concat(monthly.club_id, ':', monthly.period_id, ':', monthly.category_code) as source_key,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.period_id between 202601 and 202612
    union all
    select
        'ticket_sale' as source_table,
        concat(ticket.fixture_id, ':', ticket.ticket_category_code) as source_key,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
),
finished_view as (
    select
        income.source_table,
        income.source_key,
        income.movement_class,
        income.amount
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
)
select
    coalesce(finished_view.movement_class, 'not in the view') as movement_class,
    count(revenue_ledger.source_key) as events_in_my_ledger,
    count(finished_view.source_key) as events_in_the_view,
    count(*) filter (
        where revenue_ledger.amount <> finished_view.amount
    ) as amounts_that_differ,
    coalesce(sum(revenue_ledger.amount), 0.00) as total_in_my_ledger,
    coalesce(sum(finished_view.amount), 0.00) as total_in_the_view
from revenue_ledger
full join finished_view
    on finished_view.source_table = revenue_ledger.source_table
    and finished_view.source_key = revenue_ledger.source_key
group by coalesce(finished_view.movement_class, 'not in the view')
order by events_in_the_view desc;

-- Answer: the same summary, with the monthly amounts worked out from the agreements
with agreement as (
    select
        contract.contract_id,
        contract.category_code,
        contract.start_date,
        contract.end_date,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
),
agreement_month as (
    select
        agreement.contract_id,
        agreement.category_code,
        agreement.total_value,
        agreement.term_months,
        period.period_id,
        12 * (extract(year from period.period_start) - extract(year from agreement.start_date))
            + extract(month from period.period_start)
            - extract(month from agreement.start_date)
            + 1 as month_no
    from agreement
    inner join vl.reporting_period as period
        on period.period_start between agreement.start_date and agreement.end_date
    where period.period_id between 202601 and 202612
),
revenue_ledger as (
    select
        'commercial_contract' as source_table,
        concat(agreement_month.contract_id, ':', agreement_month.period_id) as source_key,
        agreement_month.category_code,
        round(agreement_month.total_value * agreement_month.month_no / agreement_month.term_months, 2)
            - round(agreement_month.total_value * (agreement_month.month_no - 1) / agreement_month.term_months, 2) as amount
    from agreement_month
    union all
    select
        'club_monthly_income' as source_table,
        concat(monthly.club_id, ':', monthly.period_id, ':', monthly.category_code) as source_key,
        monthly.category_code,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.period_id between 202601 and 202612
    union all
    select
        'ticket_sale' as source_table,
        concat(ticket.fixture_id, ':', ticket.ticket_category_code) as source_key,
        'ticketing' as category_code,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
)
select
    revenue_ledger.source_table,
    revenue_ledger.category_code,
    count(distinct revenue_ledger.source_key) as income_events,
    sum(revenue_ledger.amount) as total_income
from revenue_ledger
group by
    revenue_ledger.source_table,
    revenue_ledger.category_code
order by
    total_income desc,
    revenue_ledger.category_code;
```

Step 1 measures the damage. `select distinct` over the stacked ledger has the same effect as `union`. It keeps 2,745 of the 2,757 rows and loses £4,785,000.

<!-- verified-output:D15-Q01:overkill-step-1 -->
| rows_kept_by_union_all | rows_kept_by_union | total_with_union_all | total_with_union |
| ---: | ---: | ---: | ---: |
| 2757 | 2745 | 2983736866.00 | 2978951866.00 |

1 row.
<!-- /verified-output -->

Step 2 shows where the 12 rows would go from. Each line stands for two events, and `union` would keep one of them. In each month of 2026, Leões FC has two amounts of £398,750 with the same owner, category and month. The table stops at October, and November and December are the same.

<!-- verified-output:D15-Q01:overkill-step-2 -->
| owner_id | category_code | period_id | amount | events | first_agreement | second_agreement |
| ---: | --- | ---: | ---: | ---: | --- | --- |
| 203 | club_sponsorship | 202601 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202602 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202603 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202604 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202605 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202606 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202607 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202608 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202609 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202610 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |

First 10 of 12 rows.
<!-- /verified-output -->

Step 3 shows why both are real. `CL203-C-03` is with Umbrelis Logistics and `CL203-C-04` is with Sundermoss Travel. They were signed on different days by different partners. They happen to share a value and a term, so their monthly amounts match. The ledger shape leaves the partner out, and that is why the rows look like copies.

<!-- verified-output:D15-Q01:overkill-step-3 -->
| contract_ref | owner_id | partner_name | signed_on | start_date | end_date | total_value |
| --- | ---: | --- | --- | --- | --- | ---: |
| CL203-C-03 | 203 | Umbrelis Logistics | 2024-11-22 | 2025-01-01 | 2026-12-31 | 9570000.00 |
| CL203-C-04 | 203 | Sundermoss Travel | 2024-10-21 | 2025-01-01 | 2026-12-31 | 9570000.00 |

2 rows.
<!-- /verified-output -->

Step 4 is the first time today that I open the finished view. Now each event carries a `source_key`, and a **full join** matches the two lists. A full join keeps unmatched rows from both sides, so an event missing from either list stays visible. All 2,757 external events are in both lists, and no amount differs. The view also holds 33 transfers from the organiser to clubs, worth £41,500,000. I left those out on purpose, and D15-Q05 deals with them.

<!-- verified-output:D15-Q01:overkill-step-4 -->
| movement_class | events_in_my_ledger | events_in_the_view | amounts_that_differ | total_in_my_ledger | total_in_the_view |
| --- | ---: | ---: | ---: | ---: | ---: |
| external | 2757 | 2757 | 0 | 2983736866.00 | 2983736866.00 |
| distribution | 0 | 32 | 0 | 0.00 | 40000000.00 |
| operating_transfer | 0 | 1 | 0 | 0.00 | 1500000.00 |

3 rows.
<!-- /verified-output -->

The answer goes one level deeper and works out each monthly amount from `vl.commercial_contract`. It finds the length of the agreement in months. Each month is then the rounded total so far, less the rounded total up to the month before. That way the months add up to the exact value of the agreement.

**What it costs:** four more queries and a rounding rule that now lives in two places. I would keep Step 4 as a regular check and leave the monthly calculation to the view.

### Verified results

Both answers return eight rows and four columns in the same sequence, sorted by `total_income` with the highest first, then by `category_code`.

Standard:

<!-- verified-output:D15-Q01:standard -->
| source_table | category_code | income_events | total_income |
| --- | --- | ---: | ---: |
| club_monthly_income | domestic_operations | 382 | 1411145191.53 |
| commercial_contract | club_sponsorship | 1415 | 670478333.34 |
| club_monthly_income | merchandise | 382 | 327932906.13 |
| ticket_sale | ticketing | 500 | 320180435.00 |
| commercial_contract | broadcast_rights | 24 | 180000000.00 |
| commercial_contract | title_sponsorship | 6 | 45000000.00 |
| commercial_contract | commercial_partnership | 36 | 25000000.00 |
| commercial_contract | licensing | 12 | 4000000.00 |

8 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D15-Q01:overkill -->
| source_table | category_code | income_events | total_income |
| --- | --- | ---: | ---: |
| club_monthly_income | domestic_operations | 382 | 1411145191.53 |
| commercial_contract | club_sponsorship | 1415 | 670478333.34 |
| club_monthly_income | merchandise | 382 | 327932906.13 |
| ticket_sale | ticketing | 500 | 320180435.00 |
| commercial_contract | broadcast_rights | 24 | 180000000.00 |
| commercial_contract | title_sponsorship | 6 | 45000000.00 |
| commercial_contract | commercial_partnership | 36 | 25000000.00 |
| commercial_contract | licensing | 12 | 4000000.00 |

8 rows.
<!-- /verified-output -->

### What it means

The largest line is domestic operations at £1,411,145,191.53. That is income the clubs earn outside the Victors League. Ticketing, at £320,180,435.00, is fourth. The whole ledger is £2,983,736,866.00, so domestic operations is 47.3% of it. The Group Financial Controller can see that this total describes the clubs' wider business, not only the competition.

The ledger covers what was reported. The two monthly streams have 382 events each, and 32 clubs times 12 months would be 384. One club confirmed a month with nothing to report. Another did not send its return for August 2026, so both streams, and the total, may be too low. D15-Q04 shows which club is which. Money that moves from the organiser to clubs is not in this ledger at all.

### Could we simplify or skip this?

**You can skip the three blocks if** you trust `vl.v_income_recognised`. Filter it on `movement_class = 'external'` and the same eight rows come back. What proves it is `proof_1_view_totals_match_sources`, in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql), which compares each source total with the view.

**If that were not true,** the view could differ from its sources with no error. The check knows only the sources written into it, so a source added next year could be missing from both. Each report built on the view would then be too low. The rebuild is still worth running when a new source arrives.

### Try one more thing

Add `and owner_id = 203` to the last `where`. You should get four rows, with 48 sponsorship events. To verify the effect of the two matching agreements, change both `union all` lines to `union`: the events fall to 36.

**You can now** stack different sources in one shape, and explain why two identical rows can be two real events.

## D15-Q02 · Combine the cost sources

### Purpose

**Level:** Advanced · **You need:** the ledger from D15-Q01, and payroll cost from Day 08

> "Now do the same for costs. Payroll, match officials and supplier bills all come from different places, and last time someone counted the matchday costs twice. I want each cost in there once." — Group Financial Controller

The measure is external operating cost in GBP, for all 33 owners, from January to December 2026. An analyst decides first which table is allowed to supply each category. That is easier than looking for double counting afterwards.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.expense`, `vl.player_payroll`, `vl.staff_payroll`, `vl.fixture_official`, the two contract tables, `vl.fixture` and `vl.reporting_period`.
- **One row represents** one cost event inside the ledger: a bill, a person's monthly pay, or one official at one match. In the answer, one row is one source and category.
- **Columns to expect:** `source_table`, `category_code`, `cost_events`, `total_cost`.

### Your turn

Stack the four cost sources into one ledger. Return the number of events and the total for each source and category in 2026. Sort by total, highest first, then by category.

<details>
<summary>Hint 1</summary>

Look at the values of `category_code` in `vl.expense`. Are wages or match officials there? Are security and catering?

</details>

<details>
<summary>Hint 2</summary>

Write four blocks. The payroll blocks add up four pay columns and find the owner through the contract. The officials' block has a fixed owner, 1, because the organiser pays all of them.

</details>

**Check yourself:** you should have 17 rows, and `cost_events` should add up to 19,222.

### Standard solution

```sql
with cost_ledger as (
    select
        'expense' as source_table,
        cost.owner_id,
        cost.category_code,
        period.period_id,
        cost.amount
    from vl.expense as cost
    inner join vl.reporting_period as period
        on cost.expense_date between period.period_start and period.period_end
    union all
    select
        'player_payroll' as source_table,
        contract.club_id as owner_id,
        'player_wages' as category_code,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    union all
    select
        'staff_payroll' as source_table,
        contract.employer_id as owner_id,
        'staff_wages' as category_code,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    union all
    select
        'fixture_official' as source_table,
        1 as owner_id,
        'official_fees' as category_code,
        period.period_id,
        duty.fee_amount as amount
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    inner join vl.reporting_period as period
        on fixture.match_date between period.period_start and period.period_end
    where fixture.fixture_status = 'completed'
)
select
    source_table,
    category_code,
    count(*) as cost_events,
    sum(amount) as total_cost
from cost_ledger
where period_id between 202601 and 202612
group by
    source_table,
    category_code
order by total_cost desc, category_code;
```

- The `vl.expense` block brings its own category, so one block supplies 14 of them. Matchday costs such as security and catering are among them.
- The payroll blocks give one row for each contract and month. The joins to the contracts only find the owner.
- The last block prices the officials. They are paid by the organiser at all 125 matches, so the owner is written as 1.
- The year filter comes last and covers all four sources.

**A common mistake:** adding a fifth block for matchday costs, from `vl.expense` where `fixture_id` is filled in. It looks like a missing source, but those bills are already in the first block. There are still 17 rows and no error. The total rises by £73,581,228.13, to £2,581,237,633.27. To catch it, count the events and the different keys for each source:

```sql
with cost_event as (
    select
        'expense' as source_table,
        cost.expense_ref as source_key
    from vl.expense as cost
    where cost.expense_date between date '2026-01-01' and date '2026-12-31'
    union all
    select
        'player_payroll' as source_table,
        concat(payroll.player_contract_id, ':', payroll.period_id) as source_key
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'staff_payroll' as source_table,
        concat(payroll.staff_contract_id, ':', payroll.period_id) as source_key
    from vl.staff_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'fixture_official' as source_table,
        concat(duty.fixture_id, ':', duty.official_role) as source_key
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
)
select
    cost_event.source_table,
    count(*) as cost_events,
    count(distinct cost_event.source_key) as different_keys
from cost_event
group by cost_event.source_table
order by cost_event.source_table;
```

The two counts should match on each line. With the fifth block in place, `expense` shows 3,928 events and only 3,176 different keys.

### Overkill solution

```sql
-- Step 1: is any event in the ledger twice?
with cost_event as (
    select
        'expense' as source_table,
        cost.expense_ref as source_key
    from vl.expense as cost
    where cost.expense_date between date '2026-01-01' and date '2026-12-31'
    union all
    select
        'player_payroll' as source_table,
        concat(payroll.player_contract_id, ':', payroll.period_id) as source_key
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'staff_payroll' as source_table,
        concat(payroll.staff_contract_id, ':', payroll.period_id) as source_key
    from vl.staff_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'fixture_official' as source_table,
        concat(duty.fixture_id, ':', duty.official_role) as source_key
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
)
select
    cost_event.source_table,
    count(*) as cost_events,
    count(distinct cost_event.source_key) as different_keys
from cost_event
group by cost_event.source_table
order by cost_event.source_table;

-- Step 2: does the category register name the table I used for each category?
with category_used as (
    select distinct
        'expense' as source_table,
        cost.category_code
    from vl.expense as cost
    union all
    select
        'player_payroll' as source_table,
        'player_wages' as category_code
    union all
    select
        'staff_payroll' as source_table,
        'staff_wages' as category_code
    union all
    select
        'fixture_official' as source_table,
        'official_fees' as category_code
)
select
    count(*) as categories_used,
    count(distinct category_used.category_code) as different_categories,
    count(*) filter (
        where register.source_table = category_used.source_table
    ) as same_table_in_register
from category_used
inner join vl.finance_category as register
    on register.category_code = category_used.category_code;

-- Step 3: where are the matchday costs already?
select
    case
        when cost.fixture_id is null then 'Not linked to a match'
        else 'Linked to a match'
    end as cost_type,
    count(*) as cost_events,
    sum(cost.amount) as total_cost
from vl.expense as cost
where cost.expense_date between date '2026-01-01' and date '2026-12-31'
group by
    case
        when cost.fixture_id is null then 'Not linked to a match'
        else 'Linked to a match'
    end
order by cost_type;

-- Step 4: does my ledger match the finished expense view, event by event?
with cost_ledger as (
    select
        'expense' as source_table,
        cost.expense_ref as source_key,
        cost.amount
    from vl.expense as cost
    where cost.expense_date between date '2026-01-01' and date '2026-12-31'
    union all
    select
        'player_payroll' as source_table,
        concat(payroll.player_contract_id, ':', payroll.period_id) as source_key,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'staff_payroll' as source_table,
        concat(payroll.staff_contract_id, ':', payroll.period_id) as source_key,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.staff_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'fixture_official' as source_table,
        concat(duty.fixture_id, ':', duty.official_role) as source_key,
        duty.fee_amount as amount
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
),
finished_view as (
    select
        cost.source_table,
        cost.source_key,
        cost.movement_class,
        cost.amount
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
)
select
    coalesce(finished_view.movement_class, 'not in the view') as movement_class,
    count(cost_ledger.source_key) as events_in_my_ledger,
    count(finished_view.source_key) as events_in_the_view,
    count(*) filter (
        where cost_ledger.amount <> finished_view.amount
    ) as amounts_that_differ,
    coalesce(sum(cost_ledger.amount), 0.00) as total_in_my_ledger,
    coalesce(sum(finished_view.amount), 0.00) as total_in_the_view
from cost_ledger
full join finished_view
    on finished_view.source_table = cost_ledger.source_table
    and finished_view.source_key = cost_ledger.source_key
group by coalesce(finished_view.movement_class, 'not in the view')
order by events_in_the_view desc;

-- Answer: the same summary, adding up each source first and stacking the totals
with expense_total as (
    select
        cost.category_code,
        count(*) as cost_events,
        sum(cost.amount) as total_cost
    from vl.expense as cost
    where cost.expense_date between date '2026-01-01' and date '2026-12-31'
    group by cost.category_code
),
player_total as (
    select
        count(*) as cost_events,
        sum(payroll.base_pay) + sum(payroll.bonus_pay)
            + sum(payroll.one_off_pay) + sum(payroll.employer_cost) as total_cost
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
),
staff_total as (
    select
        count(*) as cost_events,
        sum(payroll.base_pay) + sum(payroll.bonus_pay)
            + sum(payroll.one_off_pay) + sum(payroll.employer_cost) as total_cost
    from vl.staff_payroll as payroll
    where payroll.period_id between 202601 and 202612
),
official_total as (
    select
        count(*) as cost_events,
        sum(duty.fee_amount) as total_cost
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
)
select
    'expense' as source_table,
    expense_total.category_code,
    expense_total.cost_events,
    expense_total.total_cost
from expense_total
union all
select
    'player_payroll' as source_table,
    'player_wages' as category_code,
    player_total.cost_events,
    player_total.total_cost
from player_total
union all
select
    'staff_payroll' as source_table,
    'staff_wages' as category_code,
    staff_total.cost_events,
    staff_total.total_cost
from staff_total
union all
select
    'fixture_official' as source_table,
    'official_fees' as category_code,
    official_total.cost_events,
    official_total.total_cost
from official_total
order by
    total_cost desc,
    category_code;
```

Step 1 is the check from the last section. All four sources have as many different keys as events.

<!-- verified-output:D15-Q02:overkill-step-1 -->
| source_table | cost_events | different_keys |
| --- | ---: | ---: |
| expense | 3176 | 3176 |
| fixture_official | 625 | 625 |
| player_payroll | 9564 | 9564 |
| staff_payroll | 5857 | 5857 |

4 rows.
<!-- /verified-output -->

Step 2 looks for a second kind of overlap: the same category arriving from two tables. `vl.finance_category` names the one table that may supply each category. All 17 categories are different, and all 17 come from the table in the register.

<!-- verified-output:D15-Q02:overkill-step-2 -->
| categories_used | different_categories | same_table_in_register |
| ---: | ---: | ---: |
| 17 | 17 | 17 |

1 row.
<!-- /verified-output -->

Step 3 shows where the matchday costs are. `vl.expense` holds 752 bills linked to a match, worth £73,581,228.13. That is the amount the fifth block would have counted twice. It includes the travel and accommodation of the visiting clubs.

<!-- verified-output:D15-Q02:overkill-step-3 -->
| cost_type | cost_events | total_cost |
| --- | ---: | ---: |
| Linked to a match | 752 | 73581228.13 |
| Not linked to a match | 2424 | 652314460.34 |

2 rows.
<!-- /verified-output -->

Step 4 compares the ledger with the finished view, using the full join from D15-Q01. All 19,222 external events are in both, and no amount differs. The view's other 33 events are the transfers again, this time on the paying side.

<!-- verified-output:D15-Q02:overkill-step-4 -->
| movement_class | events_in_my_ledger | events_in_the_view | amounts_that_differ | total_in_my_ledger | total_in_the_view |
| --- | ---: | ---: | ---: | ---: | ---: |
| external | 19222 | 19222 | 0 | 2507656405.14 | 2507656405.14 |
| distribution | 0 | 32 | 0 | 0.00 | 40000000.00 |
| operating_transfer | 0 | 1 | 0 | 0.00 | 1500000.00 |

3 rows.
<!-- /verified-output -->

The answer adds up each source first and stacks four small summaries instead of 19,222 rows. It drops the owner and the month, so it cannot answer a question about one club or one month.

**What it costs:** four more queries. The answer stacks only 17 rows, but the full ledger in the Standard version is easier to reuse. You can filter it by owner or month without rewriting it.

### Verified results

Both answers return 17 rows and four columns in the same sequence, sorted by `total_cost` with the highest first, then by `category_code`. The tables show the first ten.

Standard:

<!-- verified-output:D15-Q02:standard -->
| source_table | category_code | cost_events | total_cost |
| --- | --- | ---: | ---: |
| player_payroll | player_wages | 9564 | 1646531091.67 |
| expense | administration | 396 | 165918801.96 |
| staff_payroll | staff_wages | 5857 | 133167125.00 |
| expense | stadium_maintenance | 384 | 116871122.27 |
| expense | marketing | 396 | 110279695.63 |
| expense | technology | 396 | 79774928.73 |
| expense | insurance | 396 | 60356156.26 |
| expense | equipment | 384 | 56550577.39 |
| expense | broadcast_production | 12 | 38163178.10 |
| expense | security | 137 | 24972519.00 |

First 10 of 17 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D15-Q02:overkill -->
| source_table | category_code | cost_events | total_cost |
| --- | --- | ---: | ---: |
| player_payroll | player_wages | 9564 | 1646531091.67 |
| expense | administration | 396 | 165918801.96 |
| staff_payroll | staff_wages | 5857 | 133167125.00 |
| expense | stadium_maintenance | 384 | 116871122.27 |
| expense | marketing | 396 | 110279695.63 |
| expense | technology | 396 | 79774928.73 |
| expense | insurance | 396 | 60356156.26 |
| expense | equipment | 384 | 56550577.39 |
| expense | broadcast_production | 12 | 38163178.10 |
| expense | security | 137 | 24972519.00 |

First 10 of 17 rows.
<!-- /verified-output -->

### What it means

Player wages cost £1,646,531,091.67, which is 65.7% of the £2,507,656,405.14 in the whole ledger. The next line, administration, is £165,918,801.96, about a tenth of the wages. The Group Financial Controller learns where a cost review would matter most.

These rows look alike more often than the income rows did. With `union`, the 625 fees for match officials would shrink to 16 rows, because the ledger holds only four different fees in four different months. The 9,564 player rows would fall to 9,241, and the 5,857 staff rows to 5,749. People on the same pay are ordinary business, not an error.

The ledger covers 2026 only, because the database has no cost rows for 2025. It also leaves out one operating cost on purpose: £1,500,000 the organiser paid a club to hire the ground for the final. It is a transfer between two owners, so it belongs in D15-Q05.

### Could we simplify or skip this?

**You can skip Step 2 if** no bill can carry the category for wages or officials' fees. The check constraint `expense_category_ok` guarantees that. It accepts 14 categories, and `player_wages`, `staff_wages` and `official_fees` are not among them.

**If that were not true,** a wage bill entered in both places could raise costs with no error. The constraint does not stop someone booking wages under `administration`, so a review of large bills is still worthwhile.

### Try one more thing

Add `and owner_id = 1` to the last `where`. You should get 14 rows for the organiser. To verify it, add up `total_cost`: £116,900,000.00, the same as the organiser's external costs in `vl.v_expense_recognised`.

**You can now** combine cost sources, and show that no event is in the ledger twice.

## D15-Q03 · Compare the months in income and costs

### Purpose

**Level:** Advanced · **You need:** `except` from D09-Q05

> "Before I compare Owls FC's income with its costs, tell me whether both cover the same months. I don't want to divide 24 months by 12." — Club Finance Analyst

The measure is presence, not money: which months have at least one row of income, and which have at least one cost. The period is everything recorded, from January 2025 to December 2026. An analyst runs this check before calculating a result or a ratio.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised` and `vl.v_expense_recognised`. Owls FC is owner 408.
- **One row represents** one month that appears in at least one of the two lists.
- **Columns to expect:** `found_in`, `period_id`.

`union`, `intersect` and `except` are **set operations**: they compare whole rows from two queries. **`intersect`** keeps the rows that appear in both.

### Your turn

List each month for Owls FC and say whether it is in `Costs only`, `In both` or `Income only`. Sort by `found_in`, then by month.

<details>
<summary>Hint 1</summary>

Three lists answer the question. Does it matter which list comes first when you use `intersect`? And when you use `except`?

</details>

<details>
<summary>Hint 2</summary>

Make one CTE for the income months and one for the cost months. Use `except` twice, once in each direction, and `intersect` once. Then label the three results and stack them.

</details>

**Check yourself:** you should have 24 rows, one for each month of 2025 and 2026.

### Standard solution

```sql
with income_month as (
    select period_id
    from vl.v_income_recognised
    where owner_id = 408
),
cost_month as (
    select period_id
    from vl.v_expense_recognised
    where owner_id = 408
),
costs_only as (
    select period_id
    from cost_month
    except
    select period_id
    from income_month
),
in_both as (
    select period_id
    from income_month
    intersect
    select period_id
    from cost_month
),
income_only as (
    select period_id
    from income_month
    except
    select period_id
    from cost_month
)
select
    'Costs only' as found_in,
    period_id
from costs_only
union all
select
    'In both' as found_in,
    period_id
from in_both
union all
select
    'Income only' as found_in,
    period_id
from income_only
order by found_in, period_id;
```

- `income_month` and `cost_month` hold one column each, so whole rows can be compared. With the amount included, two months would match only if income and costs were the same.
- `except` works in one direction, so it appears twice with the lists swapped.
- `intersect` gives the same result either way round.
- Neither needs `distinct`. Both return each different row once.
- The final `union all` is safe, because a month can be in only one of the three lists.

I keep each set operation in its own CTE. In one long chain, `intersect` runs before `union` and `except`, which is easy to forget.

**A common mistake:** running `except` in one direction only. Income `except` costs returns the 12 months of 2025 and looks complete. It says nothing about June 2026, which has costs and no income. To catch it, swap the two queries and run it again: the second direction returns 202606.

### Overkill solution

```sql
-- Step 1: how many rows go into each list, and how many different months?
select
    'Costs' as list_name,
    count(*) as rows_in_view,
    count(distinct cost.period_id) as different_months,
    min(cost.period_id) as first_month,
    max(cost.period_id) as last_month
from vl.v_expense_recognised as cost
where cost.owner_id = 408
union all
select
    'Income' as list_name,
    count(*) as rows_in_view,
    count(distinct income.period_id) as different_months,
    min(income.period_id) as first_month,
    max(income.period_id) as last_month
from vl.v_income_recognised as income
where income.owner_id = 408
order by list_name;

-- Step 2: across all 33 owners, who has costs in a month with no income?
with costs_only as (
    select
        cost.owner_id,
        cost.period_id
    from vl.v_expense_recognised as cost
    except
    select
        income.owner_id,
        income.period_id
    from vl.v_income_recognised as income
)
select
    cost_owner.entity_name,
    count(*) as months,
    min(costs_only.period_id) as first_month,
    max(costs_only.period_id) as last_month
from costs_only
inner join vl.entity as cost_owner
    on cost_owner.entity_id = costs_only.owner_id
group by
    cost_owner.entity_id,
    cost_owner.entity_name
order by cost_owner.entity_id;

-- Step 3: can a month be in both lists and still be incomplete?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    (
        select count(*)
        from vl.v_income_recognised as income
        where income.owner_id = monthly.club_id
            and income.period_id = monthly.period_id
    ) as income_rows,
    (
        select count(*)
        from vl.v_expense_recognised as cost
        where cost.owner_id = monthly.club_id
            and cost.period_id = monthly.period_id
    ) as cost_rows
from vl.club_return as monthly
where monthly.period_id between 202601 and 202612
    and monthly.return_status <> 'submitted'
order by monthly.club_id;

-- Answer: the same list, starting from the calendar instead of the two views
with income_month as (
    select distinct income.period_id
    from vl.v_income_recognised as income
    where income.owner_id = 408
),
cost_month as (
    select distinct cost.period_id
    from vl.v_expense_recognised as cost
    where cost.owner_id = 408
)
select
    case
        when income_month.period_id is null then 'Costs only'
        when cost_month.period_id is null then 'Income only'
        else 'In both'
    end as found_in,
    period.period_id
from vl.reporting_period as period
left join income_month
    on income_month.period_id = period.period_id
left join cost_month
    on cost_month.period_id = period.period_id
where income_month.period_id is not null
    or cost_month.period_id is not null
order by
    found_in,
    period.period_id;
```

Step 1 describes the two lists. The costs cover 12 months and the income 23, so they cannot match.

<!-- verified-output:D15-Q03:overkill-step-1 -->
| list_name | rows_in_view | different_months | first_month | last_month |
| --- | ---: | ---: | ---: | ---: |
| Costs | 558 | 12 | 202601 | 202612 |
| Income | 59 | 23 | 202501 | 202612 |

2 rows.
<!-- /verified-output -->

Step 2 asks the same question of all 33 owners, comparing owner and month together. Two appear. The organiser has costs from January to June 2026 and no income. Its one 2025 agreement ended in December, and the next ones begin in July. Owls FC has one month, June.

<!-- verified-output:D15-Q03:overkill-step-2 -->
| entity_name | months | first_month | last_month |
| --- | ---: | ---: | ---: |
| Victors League Organisation | 6 | 202601 | 202606 |
| Owls FC | 1 | 202606 | 202606 |

2 rows.
<!-- /verified-output -->

Step 3 tests the limit of the method. Kanaryalar FC (307) has three rows of income in August 2026, so that month counts as present. Those rows are sponsorship. Its return is `missing`, so its merchandise and domestic income for the month are not known. A set check sees whether a month is there, not whether all of it is.

<!-- verified-output:D15-Q03:overkill-step-3 -->
| club_id | period_id | return_status | income_rows | cost_rows |
| ---: | ---: | --- | ---: | ---: |
| 307 | 202608 | missing | 3 | 47 |
| 408 | 202606 | nil | 0 | 45 |

2 rows.
<!-- /verified-output -->

The answer starts from `vl.reporting_period`, the calendar, and looks for each month on both sides. The two tests on the labels do the work of `intersect` and `except`.

**What it costs:** three more queries. The calendar version is longer, but it is the one to extend. You can join totals to it, while the set version has already thrown the amounts away. For actual totals, start from a calendar or a common grain. Set operations only tell you whether the lists agree.

### Verified results

Both answers return 24 rows and two columns in the same sequence, sorted by `found_in` and then by `period_id`. The tables show the first ten.

Standard:

<!-- verified-output:D15-Q03:standard -->
| found_in | period_id |
| --- | ---: |
| Costs only | 202606 |
| In both | 202601 |
| In both | 202602 |
| In both | 202603 |
| In both | 202604 |
| In both | 202605 |
| In both | 202607 |
| In both | 202608 |
| In both | 202609 |
| In both | 202610 |

First 10 of 24 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D15-Q03:overkill -->
| found_in | period_id |
| --- | ---: |
| Costs only | 202606 |
| In both | 202601 |
| In both | 202602 |
| In both | 202603 |
| In both | 202604 |
| In both | 202605 |
| In both | 202607 |
| In both | 202608 |
| In both | 202609 |
| In both | 202610 |

First 10 of 24 rows.
<!-- /verified-output -->

### What it means

The first row is June 2026, the one month in which Owls FC had costs and no income. Eleven months are in both lists. The table above shows nine of them, and November and December follow in your own grid. The last 12 rows are the months of 2025, with income only.

So the analyst should compare 2026 with 2026 and leave 2025 out. The [financial model](../FINANCIAL_MODEL.md#recognised-due-and-cash) says why: monthly costs for 2025 are not held. The gap is in the records. It does not mean that the club spent nothing.

June is different, and the two lists cannot explain it. The club's own return can: in Step 3 it is `nil`, which means that the club confirmed a zero. The next exercise builds on that.

### Could we simplify or skip this?

**You can skip the search for empty income months if** `vl.club_return` has a line for each club and month. For Owls FC it names June 2026 as `nil` in a single row. What proves it is `returns_complete`, in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql): 768 lines, which is 32 clubs times 24 months. The primary key stops a club from having two lines for one month.

**If that were not true,** a month with no line would not appear in that search, and nothing would tell you. Keep the set check for costs and for the organiser, because the returns cover neither.

### Try one more thing

Change `408` to `1` in both places, to see the organiser. You should get 24 rows again: six `Costs only`, six `In both` and 12 `Income only`. To verify it, compare the first group with the organiser's line in Step 2: both run from 202601 to 202606.

**You can now** compare two lists in both directions, and say what presence does not prove.

## D15-Q04 · Build the consolidated club report

### Purpose

**Level:** Advanced · **You need:** the three states from D08-Q05, and the months from D15-Q03

> "One line for each club, please, with 2025 beside 2026. If a figure is zero, I need to know the club said so. If we don't know, don't show me a number." — Finance Director

The measures are income recorded for each club in 2025 and 2026, and its operating costs and operating result for 2026, in GBP. Income includes the hire fee for the final and leaves out the broadcast distribution, as in the [financial model](../FINANCIAL_MODEL.md#measures). Prizes are not in it either: they are distributions too, and none is approved until Day 21. An analyst labels the data before showing a result, because a blank and a zero lead to different phone calls.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.club`, `vl.v_income_recognised`, `vl.v_expense_recognised` and `vl.club_return`.
- **One row represents** one club.
- **Columns to expect:** `club_id`, `club_name`, `income_2025`, `status_2025`, `income_2026`, `status_2026`, `nil_months_2026`, `costs_2026`, `operating_result_2026`.

Three states need three labels:

| Label | What it means here | What the report shows |
| --- | --- | --- |
| `Activity` | All 12 returns are in, and there is income | The amount |
| `Zero` | All 12 returns are in, and there is none | 0.00 |
| `Unknown` | At least one return is missing | NULL |

### Your turn

Build the report for all 32 clubs. Give no income or result for a year with a missing return. Sort by `status_2025` in descending order, then by the number of nil months in 2026 with the highest first, then by club ID.

<details>
<summary>Hint 1</summary>

Two clubs have no income rows at all in 2025. Which table can tell you whether that is a real zero?

</details>

<details>
<summary>Hint 2</summary>

Make one CTE each for income, costs and returns, with one row for each club. In the last one, count the months whose status is not `missing`. Show an amount only when that count is 12.

</details>

**Check yourself:** you should have 32 rows. In 2025, one club is `Zero`, one is `Unknown` and 30 have `Activity`.

### Standard solution

```sql
with income_total as (
    select
        owner_id,
        sum(amount) filter (where period_id between 202501 and 202512) as income_2025,
        sum(amount) filter (where period_id between 202601 and 202612) as income_2026
    from vl.v_income_recognised
    where movement_class <> 'distribution'
    group by owner_id
),
cost_total as (
    select
        owner_id,
        sum(amount) as costs_2026
    from vl.v_expense_recognised
    where movement_class <> 'distribution'
        and period_id between 202601 and 202612
    group by owner_id
),
return_total as (
    select
        club_id,
        count(*) filter (
            where return_status <> 'missing'
                and period_id between 202501 and 202512
        ) as known_months_2025,
        count(*) filter (
            where return_status <> 'missing'
                and period_id between 202601 and 202612
        ) as known_months_2026,
        count(*) filter (
            where return_status = 'nil'
                and period_id between 202601 and 202612
        ) as nil_months_2026
    from vl.club_return
    group by club_id
)
select
    club.club_id,
    club.club_name,
    case
        when return_total.known_months_2025 = 12
            then coalesce(income_total.income_2025, 0.00)
    end as income_2025,
    case
        when return_total.known_months_2025 = 12
            and coalesce(income_total.income_2025, 0.00) = 0 then 'Zero'
        when return_total.known_months_2025 = 12 then 'Activity'
        else 'Unknown'
    end as status_2025,
    case
        when return_total.known_months_2026 = 12
            then coalesce(income_total.income_2026, 0.00)
    end as income_2026,
    case
        when return_total.known_months_2026 = 12
            and coalesce(income_total.income_2026, 0.00) = 0 then 'Zero'
        when return_total.known_months_2026 = 12 then 'Activity'
        else 'Unknown'
    end as status_2026,
    return_total.nil_months_2026,
    cost_total.costs_2026,
    case
        when return_total.known_months_2026 = 12
            then coalesce(income_total.income_2026, 0.00) - cost_total.costs_2026
    end as operating_result_2026
from vl.club as club
left join income_total
    on income_total.owner_id = club.club_id
left join cost_total
    on cost_total.owner_id = club.club_id
left join return_total
    on return_total.club_id = club.club_id
order by status_2025 desc, nil_months_2026 desc, club.club_id;
```

- The three CTEs each bring one source to one row for each club. The joins at the end therefore cannot repeat a row.
- `movement_class <> 'distribution'` leaves the broadcast money out on both sides, so the result is an operating result.
- `known_months_2025` counts returns that arrived, `nil` ones included. I count what I have instead of what is missing. A club with no lines in `vl.club_return` would then become `Unknown`, not `Zero`.
- The `case` for the amount has no `else`, so an unknown year is NULL.
- `coalesce` runs only after the 12 returns are confirmed. At that point, no rows really does mean zero.

`costs_2026` stays visible for each club, because costs do not depend on the return.

**A common mistake:** deciding from the money alone, with `coalesce(sum(amount), 0.00)` and nothing else. Kanaryalar FC and Sang et Or FC then both show 0.00 for 2025 and look the same. To catch it, look at the number of rows behind each amount:

```sql
select
    club.club_id,
    club.club_name,
    count(income.source_key) filter (
        where income.period_id between 202501 and 202512
    ) as rows_2025,
    coalesce(sum(income.amount) filter (
        where income.period_id between 202501 and 202512
    ), 0.00) as recorded_2025,
    count(income.source_key) filter (
        where income.period_id between 202601 and 202612
    ) as rows_2026,
    coalesce(sum(income.amount) filter (
        where income.period_id between 202601 and 202612
    ), 0.00) as recorded_2026
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.movement_class <> 'distribution'
where club.club_id in (307, 406, 408)
group by
    club.club_id,
    club.club_name
order by club.club_id;
```

Clubs 307 and 406 both have no rows in 2025. The money cannot tell them apart, so the answer has to come from the returns.

### Overkill solution

```sql
-- Step 1: which clubs did not send twelve normal returns in a year?
select
    monthly.club_id,
    period.financial_year,
    count(*) filter (where monthly.return_status = 'submitted') as submitted_months,
    count(*) filter (where monthly.return_status = 'nil') as nil_months,
    count(*) filter (where monthly.return_status = 'missing') as missing_months
from vl.club_return as monthly
inner join vl.reporting_period as period
    on period.period_id = monthly.period_id
group by
    monthly.club_id,
    period.financial_year
having count(*) filter (where monthly.return_status = 'submitted') < 12
order by
    monthly.club_id,
    period.financial_year;

-- Step 2: what does the income view alone say about those three clubs?
select
    club.club_id,
    club.club_name,
    count(income.source_key) filter (
        where income.period_id between 202501 and 202512
    ) as rows_2025,
    coalesce(sum(income.amount) filter (
        where income.period_id between 202501 and 202512
    ), 0.00) as recorded_2025,
    count(income.source_key) filter (
        where income.period_id between 202601 and 202612
    ) as rows_2026,
    coalesce(sum(income.amount) filter (
        where income.period_id between 202601 and 202612
    ), 0.00) as recorded_2026
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.movement_class <> 'distribution'
where club.club_id in (307, 406, 408)
group by
    club.club_id,
    club.club_name
order by club.club_id;

-- Step 3: do the 2026 totals match the yearly club view?
with club_total as (
    select
        club.club_id,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            where income.owner_id = club.club_id
                and income.movement_class <> 'distribution'
                and income.period_id between 202601 and 202612
        ) as income_2026,
        (
            select sum(cost.amount)
            from vl.v_expense_recognised as cost
            where cost.owner_id = club.club_id
                and cost.movement_class <> 'distribution'
                and cost.period_id between 202601 and 202612
        ) as costs_2026
    from vl.club as club
)
select
    count(*) as clubs_compared,
    count(*) filter (
        where club_total.income_2026 = summary.external_income + summary.transfer_income
    ) as income_agrees,
    count(*) filter (
        where club_total.costs_2026 = summary.operating_costs
    ) as costs_agree,
    count(*) filter (where summary.missing_months > 0) as clubs_with_missing_months
from club_total
inner join vl.v_club_financial_year as summary
    on summary.club_id = club_total.club_id
    and summary.financial_year = 2026;

-- Answer: the same report, with a label on every club and month before adding up
with monthly_income as (
    select
        income.owner_id,
        income.period_id,
        sum(income.amount) as amount
    from vl.v_income_recognised as income
    where income.movement_class <> 'distribution'
    group by
        income.owner_id,
        income.period_id
),
monthly_cost as (
    select
        cost.owner_id,
        cost.period_id,
        sum(cost.amount) as amount
    from vl.v_expense_recognised as cost
    where cost.movement_class <> 'distribution'
    group by
        cost.owner_id,
        cost.period_id
),
club_month as (
    select
        club.club_id,
        club.club_name,
        period.financial_year,
        monthly.return_status,
        case
            when monthly.return_status is null
                or monthly.return_status = 'missing' then 'Unknown'
            when coalesce(monthly_income.amount, 0.00) = 0 then 'Zero'
            else 'Activity'
        end as month_status,
        coalesce(monthly_income.amount, 0.00) as income_amount,
        monthly_cost.amount as cost_amount
    from vl.club as club
    cross join vl.reporting_period as period
    left join vl.club_return as monthly
        on monthly.club_id = club.club_id
        and monthly.period_id = period.period_id
    left join monthly_income
        on monthly_income.owner_id = club.club_id
        and monthly_income.period_id = period.period_id
    left join monthly_cost
        on monthly_cost.owner_id = club.club_id
        and monthly_cost.period_id = period.period_id
    where period.period_status = 'closed'
),
club_year as (
    select
        club_month.club_id,
        club_month.club_name,
        club_month.financial_year,
        case
            when count(*) filter (where club_month.month_status = 'Unknown') > 0 then 'Unknown'
            when count(*) filter (where club_month.month_status = 'Activity') = 0 then 'Zero'
            else 'Activity'
        end as year_status,
        count(*) filter (where club_month.return_status = 'nil') as nil_months,
        sum(club_month.income_amount) as income_amount,
        sum(club_month.cost_amount) as cost_amount
    from club_month
    group by
        club_month.club_id,
        club_month.club_name,
        club_month.financial_year
)
select
    this_year.club_id,
    this_year.club_name,
    case
        when last_year.year_status <> 'Unknown' then last_year.income_amount
    end as income_2025,
    last_year.year_status as status_2025,
    case
        when this_year.year_status <> 'Unknown' then this_year.income_amount
    end as income_2026,
    this_year.year_status as status_2026,
    this_year.nil_months as nil_months_2026,
    this_year.cost_amount as costs_2026,
    case
        when this_year.year_status <> 'Unknown'
            then this_year.income_amount - this_year.cost_amount
    end as operating_result_2026
from club_year as this_year
inner join club_year as last_year
    on last_year.club_id = this_year.club_id
    and last_year.financial_year = 2025
where this_year.financial_year = 2026
order by
    status_2025 desc,
    nil_months_2026 desc,
    this_year.club_id;
```

Step 1 reads the returns. Kanaryalar FC sent none in 2025 and missed one in 2026. Sang et Or FC sent 12 nil returns in 2025. Owls FC sent one in 2026, for the June you met in D15-Q03.

<!-- verified-output:D15-Q04:overkill-step-1 -->
| club_id | financial_year | submitted_months | nil_months | missing_months |
| ---: | ---: | ---: | ---: | ---: |
| 307 | 2025 | 0 | 0 | 12 |
| 307 | 2026 | 11 | 0 | 1 |
| 406 | 2025 | 0 | 12 | 0 |
| 408 | 2026 | 11 | 1 | 0 |

4 rows.
<!-- /verified-output -->

Step 2 is the check from the last section. It also shows £71,000,000 recorded for Kanaryalar FC in 2026. That amount is what was recorded. The merchandise and domestic income for August are not in it.

<!-- verified-output:D15-Q04:overkill-step-2 -->
| club_id | club_name | rows_2025 | recorded_2025 | rows_2026 | recorded_2026 |
| ---: | --- | ---: | ---: | ---: | ---: |
| 307 | Kanaryalar FC | 0 | 0.00 | 78 | 71000000.00 |
| 406 | Sang et Or FC | 0 | 0.00 | 60 | 27000000.00 |
| 408 | Owls FC | 24 | 11820512.59 | 34 | 15500000.00 |

3 rows.
<!-- /verified-output -->

Step 3 compares the 2026 totals with `vl.v_club_financial_year`. Income and costs agree for all 32 clubs, and one of them has a missing month. The view still calculates a result for that club: £71,000,000.00 less £61,139,351.75 is £9,860,648.25. So the label has to come from `missing_months`.

<!-- verified-output:D15-Q04:overkill-step-3 -->
| clubs_compared | income_agrees | costs_agree | clubs_with_missing_months |
| ---: | ---: | ---: | ---: |
| 32 | 32 | 32 | 1 |

1 row.
<!-- /verified-output -->

The answer gives each club and month one of the same three labels before adding up the year. `club_month` has 768 rows, and `club_year` has 64. One `Unknown` month makes the year `Unknown`.

**What it costs:** three more queries, a cross join and four CTEs. The monthly labels are worth it when someone asks which month caused the gap. For one line a club, the Standard answer is enough.

### Verified results

Both answers return 32 rows and nine columns in the same sequence. The sort is `status_2025` in descending order, `nil_months_2026` with the highest first, then `club_id`. The tables show the first ten.

Standard:

<!-- verified-output:D15-Q04:standard -->
| club_id | club_name | income_2025 | status_2025 | income_2026 | status_2026 | nil_months_2026 | costs_2026 | operating_result_2026 |
| ---: | --- | ---: | --- | ---: | --- | ---: | ---: | ---: |
| 406 | Sang et Or FC | 0.00 | Zero | 27000000.00 | Activity | 0 | 25689193.60 | 1310806.40 |
| 307 | Kanaryalar FC | [NULL] | Unknown | [NULL] | Unknown | 0 | 61139351.75 | [NULL] |
| 408 | Owls FC | 11820512.59 | Activity | 15500000.00 | Activity | 1 | 13661282.75 | 1838717.25 |
| 101 | Roten FC | 177075044.63 | Activity | 220000000.00 | Activity | 0 | 183811214.90 | 36188785.10 |
| 102 | Merengues FC | 165245496.35 | Activity | 205000000.00 | Activity | 0 | 175792522.80 | 29207477.20 |
| 103 | Rouge-et-Bleu FC | 157355270.06 | Activity | 190000000.00 | Activity | 0 | 166008197.39 | 23991802.61 |
| 104 | Reds FC | 102336052.36 | Activity | 130000000.00 | Activity | 0 | 133635097.31 | -3635097.31 |
| 105 | Nerazzurri FC | 123675880.04 | Activity | 150000000.00 | Activity | 0 | 132855065.18 | 17144934.82 |
| 106 | Citizens FC | 152932949.75 | Activity | 186500000.00 | Activity | 0 | 155875925.78 | 30624074.22 |
| 107 | Gunners FC | 121477400.82 | Activity | 165000000.00 | Activity | 0 | 132855065.18 | 32144934.82 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D15-Q04:overkill -->
| club_id | club_name | income_2025 | status_2025 | income_2026 | status_2026 | nil_months_2026 | costs_2026 | operating_result_2026 |
| ---: | --- | ---: | --- | ---: | --- | ---: | ---: | ---: |
| 406 | Sang et Or FC | 0.00 | Zero | 27000000.00 | Activity | 0 | 25689193.60 | 1310806.40 |
| 307 | Kanaryalar FC | [NULL] | Unknown | [NULL] | Unknown | 0 | 61139351.75 | [NULL] |
| 408 | Owls FC | 11820512.59 | Activity | 15500000.00 | Activity | 1 | 13661282.75 | 1838717.25 |
| 101 | Roten FC | 177075044.63 | Activity | 220000000.00 | Activity | 0 | 183811214.90 | 36188785.10 |
| 102 | Merengues FC | 165245496.35 | Activity | 205000000.00 | Activity | 0 | 175792522.80 | 29207477.20 |
| 103 | Rouge-et-Bleu FC | 157355270.06 | Activity | 190000000.00 | Activity | 0 | 166008197.39 | 23991802.61 |
| 104 | Reds FC | 102336052.36 | Activity | 130000000.00 | Activity | 0 | 133635097.31 | -3635097.31 |
| 105 | Nerazzurri FC | 123675880.04 | Activity | 150000000.00 | Activity | 0 | 132855065.18 | 17144934.82 |
| 106 | Citizens FC | 152932949.75 | Activity | 186500000.00 | Activity | 0 | 155875925.78 | 30624074.22 |
| 107 | Gunners FC | 121477400.82 | Activity | 165000000.00 | Activity | 0 | 132855065.18 | 32144934.82 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

The first three rows show the three states:

- Sang et Or FC has `Zero` for 2025, confirmed by 12 nil returns. Its £27,000,000 in 2026 is a start, so there is no growth rate to quote.
- Kanaryalar FC is `Unknown` in both years. Its 2026 costs are £61,139,351.75, and it gets no 2026 result until the August return arrives.
- Owls FC has `Activity` in both years, with one nil month in 2026. That June adds nothing, and the year is complete.

The Finance Director can chase one club. The other 31 have sent or confirmed all 24 months. The report has no 2025 result, because monthly costs for 2025 are not held.

### Could we simplify or skip this?

**You can skip the count of returns if** you read `missing_months` from `vl.v_club_financial_year`, which already holds it for each club and year. It is right as long as each club has a line for each month. `returns_complete`, in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql), confirms that.

**If that were not true,** a club with no line for a month would show no missing months, and its result would look firm. Reading the view's `operating_result` without that column has the same effect. Keep the label in anything you send out.

### Try one more thing

Add a column with the broadcast distribution each club received in 2026: a CTE like `income_total`, but with `movement_class = 'distribution'`. To verify it, check that you still have 32 rows and that the new column adds up to £40,000,000.00.

**You can now** say whether an empty figure means zero or unknown, and name the table that tells you.

## D15-Q05 · Build the organiser's income and cost report

### Purpose

**Level:** Advanced · **You need:** distributions and operating transfers from D05-Q01, and the ledgers from D15-Q01 and D15-Q02

> "Show me what the league made in 2026 in its own right. Next to it, show me what the whole competition made, league and clubs together, without counting the same pound twice." — Finance Director

The measures are external income, operating result and post-distribution result, in GBP, from January to December 2026. An analyst shows the two views side by side, because each answers a different question.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_finance_movement`. It holds both ledgers in one list, with income positive and costs negative.
- **One row represents** one line of the statement.
- **Columns to expect:** `line_no`, `line_name`, `organiser`, `clubs`, `whole_competition`.

An **entity view** is the report of one owner on its own. Money it sends to a club lowers its result. A **consolidated view** treats several owners as one. A payment between them leaves one pocket and enters another, so it has no effect on the total.

### Your turn

Return six lines: external income, external operating costs, operating transfers, operating result, distributions and post-distribution result. Give each an amount for the organiser, for the clubs together and for the whole competition.

<details>
<summary>Hint 1</summary>

The organiser paid £1,500,000 to hire a ground. In how many rows of the view does that payment appear, and with which signs?

</details>

<details>
<summary>Hint 2</summary>

Use `case` on `movement_class` and `direction` to give each row a line number. Add up by line, then stack two more rows for the results. The operating result adds up lines 1 to 3.

</details>

**Check yourself:** you should have six rows. Lines 3 and 5 should be 0.00 for the whole competition.

### Standard solution

```sql
with movement_line as (
    select
        case
            when movement_class = 'external' and direction = 'income' then 1
            when movement_class = 'external' and direction = 'expense' then 2
            when movement_class = 'operating_transfer' then 3
            when movement_class = 'distribution' then 5
        end as line_no,
        owner_id,
        signed_amount
    from vl.v_finance_movement
    where period_id between 202601 and 202612
),
statement_line as (
    select
        line_no,
        sum(signed_amount) filter (where owner_id = 1) as organiser,
        sum(signed_amount) filter (where owner_id <> 1) as clubs,
        sum(signed_amount) as whole_competition
    from movement_line
    group by line_no
    union all
    select
        4 as line_no,
        sum(signed_amount) filter (where owner_id = 1) as organiser,
        sum(signed_amount) filter (where owner_id <> 1) as clubs,
        sum(signed_amount) as whole_competition
    from movement_line
    where line_no <= 3
    union all
    select
        6 as line_no,
        sum(signed_amount) filter (where owner_id = 1) as organiser,
        sum(signed_amount) filter (where owner_id <> 1) as clubs,
        sum(signed_amount) as whole_competition
    from movement_line
)
select
    line_no,
    case
        when line_no = 1 then 'External income'
        when line_no = 2 then 'External operating costs'
        when line_no = 3 then 'Operating transfers'
        when line_no = 4 then 'Operating result'
        when line_no = 5 then 'Distributions'
        when line_no = 6 then 'Post-distribution result'
    end as line_name,
    organiser,
    clubs,
    whole_competition
from statement_line
order by line_no;
```

- `movement_line` sorts the 2026 rows into four lines. Numbers 4 and 6 are left free for the results.
- `filter (where owner_id = 1)` gives the organiser, and `<> 1` gives the 32 clubs.
- `whole_competition` has no filter, so both sides of each transfer are in it, and they cancel. In the other two columns only one side is present, so nothing cancels there.
- The two extra blocks add up the detail rows again. Line 4 stops before distributions, and line 6 includes them.

**A common mistake:** adding up the income of all 33 reports and calling it the competition's income. The clubs' share of the broadcast money is in there twice: once when the league earns it, and once when the clubs receive it. So is the hire fee for the final. To catch it, split the income by class:

```sql
select
    sum(income.amount) as every_income_row,
    sum(income.amount) filter (where income.movement_class = 'external') as external_income,
    sum(income.amount) filter (where income.movement_class <> 'external') as counted_twice
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612;
```

The full sum is £3,025,236,866.00, and £41,500,000.00 of it is counted twice.

### Overkill solution

```sql
-- Step 1: does every transfer have two sides that cancel?
with transfer_pair as (
    select
        movement.source_key,
        movement.movement_class,
        count(*) as sides,
        sum(movement.signed_amount) filter (where movement.direction = 'expense') as paid_side,
        sum(movement.signed_amount) filter (where movement.direction = 'income') as received_side
    from vl.v_finance_movement as movement
    where movement.movement_class <> 'external'
        and movement.period_id between 202601 and 202612
    group by
        movement.source_key,
        movement.movement_class
)
select
    transfer_pair.movement_class,
    count(*) as transfers,
    count(*) filter (
        where transfer_pair.sides = 2
            and transfer_pair.paid_side + transfer_pair.received_side = 0
    ) as transfers_that_cancel,
    sum(transfer_pair.paid_side) as paid,
    sum(transfer_pair.received_side) as received,
    sum(transfer_pair.paid_side) + sum(transfer_pair.received_side) as left_over
from transfer_pair
group by transfer_pair.movement_class
order by transfer_pair.movement_class;

-- Step 2: which categories make up the organiser's own operating result?
select
    movement.direction,
    category.category_name,
    sum(movement.signed_amount) as signed_amount
from vl.v_finance_movement as movement
inner join vl.finance_category as category
    on category.category_code = movement.category_code
where movement.owner_id = 1
    and movement.movement_class <> 'distribution'
    and movement.period_id between 202601 and 202612
group by
    movement.direction,
    category.category_name
order by
    movement.direction desc,
    abs(sum(movement.signed_amount)) desc,
    category.category_name;

-- Step 3: how much is counted twice if every income row is added up?
select
    sum(income.amount) as every_income_row,
    sum(income.amount) filter (where income.movement_class = 'external') as external_income,
    sum(income.amount) filter (where income.movement_class <> 'external') as counted_twice
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612;

-- Answer: the same statement, from one standalone report for each of the 33 owners
with entity_movement as (
    select
        income.owner_id,
        income.movement_class,
        'income' as direction,
        income.amount as signed_amount
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
    union all
    select
        cost.owner_id,
        cost.movement_class,
        'expense' as direction,
        -cost.amount as signed_amount
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
),
entity_report as (
    select
        report_owner.entity_id,
        report_owner.entity_type,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'external'
                and entity_movement.direction = 'income'
        ), 0.00) as external_income,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'external'
                and entity_movement.direction = 'expense'
        ), 0.00) as external_costs,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'operating_transfer'
        ), 0.00) as operating_transfers,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'distribution'
        ), 0.00) as distributions
    from vl.entity as report_owner
    left join entity_movement
        on entity_movement.owner_id = report_owner.entity_id
    group by
        report_owner.entity_id,
        report_owner.entity_type
),
report_line as (
    select
        1 as line_no,
        'External income' as line_name,
        entity_report.entity_type,
        entity_report.external_income as amount
    from entity_report
    union all
    select
        2 as line_no,
        'External operating costs' as line_name,
        entity_report.entity_type,
        entity_report.external_costs as amount
    from entity_report
    union all
    select
        3 as line_no,
        'Operating transfers' as line_name,
        entity_report.entity_type,
        entity_report.operating_transfers as amount
    from entity_report
    union all
    select
        4 as line_no,
        'Operating result' as line_name,
        entity_report.entity_type,
        entity_report.external_income + entity_report.external_costs
            + entity_report.operating_transfers as amount
    from entity_report
    union all
    select
        5 as line_no,
        'Distributions' as line_name,
        entity_report.entity_type,
        entity_report.distributions as amount
    from entity_report
    union all
    select
        6 as line_no,
        'Post-distribution result' as line_name,
        entity_report.entity_type,
        entity_report.external_income + entity_report.external_costs
            + entity_report.operating_transfers + entity_report.distributions as amount
    from entity_report
)
select
    report_line.line_no,
    report_line.line_name,
    sum(report_line.amount) filter (where report_line.entity_type = 'organiser') as organiser,
    sum(report_line.amount) filter (where report_line.entity_type = 'club') as clubs,
    sum(report_line.amount) as whole_competition
from report_line
group by
    report_line.line_no,
    report_line.line_name
order by report_line.line_no;
```

Step 1 tests the transfers one by one, by reference. All 33 have two sides that cancel: 32 distributions worth £40,000,000.00 and one ground hire worth £1,500,000.00. Nothing is left over. Checking each reference is stronger than checking the total, where two errors could hide each other.

<!-- verified-output:D15-Q05:overkill-step-1 -->
| movement_class | transfers | transfers_that_cancel | paid | received | left_over |
| --- | ---: | ---: | ---: | ---: | ---: |
| distribution | 32 | 32 | -40000000.00 | 40000000.00 | 0.00 |
| operating_transfer | 1 | 1 | -1500000.00 | 1500000.00 | 0.00 |

2 rows.
<!-- /verified-output -->

Step 2 opens up the organiser's column. Five kinds of income and 15 kinds of cost add up to its operating result, £141,836,866.00. The table shows the first ten of the 20 rows. The £1,500,000.00 hire of the ground is further down your own list.

<!-- verified-output:D15-Q05:overkill-step-2 -->
| direction | category_name | signed_amount |
| --- | --- | ---: |
| income | Broadcast rights | 180000000.00 |
| income | Title sponsorship | 45000000.00 |
| income | Commercial partnerships | 25000000.00 |
| income | Ticketing | 6236866.00 |
| income | Licensing | 4000000.00 |
| expense | Broadcast production | -38163178.10 |
| expense | Marketing | -15700000.00 |
| expense | Technology | -13800000.00 |
| expense | Event operations | -10000000.00 |
| expense | Staff wages | -9346050.00 |

First 10 of 20 rows.
<!-- /verified-output -->

Step 3 is the check from the last section.

<!-- verified-output:D15-Q05:overkill-step-3 -->
| every_income_row | external_income | counted_twice |
| ---: | ---: | ---: |
| 3025236866.00 | 2983736866.00 | 41500000.00 |

1 row.
<!-- /verified-output -->

The answer writes a small report for each of the 33 owners first, and then adds the reports together. The separate reports stay as they are, and the combined one is built from them.

**What it costs:** three more queries, and a third CTE with six stacked blocks. Keep `entity_report` if someone wants the statement for one club. For the summary, the Standard answer is easier to check.

### Verified results

Both answers return six rows and five columns in the same sequence, sorted by `line_no`.

Standard:

<!-- verified-output:D15-Q05:standard -->
| line_no | line_name | organiser | clubs | whole_competition |
| ---: | --- | ---: | ---: | ---: |
| 1 | External income | 260236866.00 | 2723500000.00 | 2983736866.00 |
| 2 | External operating costs | -116900000.00 | -2390756405.14 | -2507656405.14 |
| 3 | Operating transfers | -1500000.00 | 1500000.00 | 0.00 |
| 4 | Operating result | 141836866.00 | 334243594.86 | 476080460.86 |
| 5 | Distributions | -40000000.00 | 40000000.00 | 0.00 |
| 6 | Post-distribution result | 101836866.00 | 374243594.86 | 476080460.86 |

6 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D15-Q05:overkill -->
| line_no | line_name | organiser | clubs | whole_competition |
| ---: | --- | ---: | ---: | ---: |
| 1 | External income | 260236866.00 | 2723500000.00 | 2983736866.00 |
| 2 | External operating costs | -116900000.00 | -2390756405.14 | -2507656405.14 |
| 3 | Operating transfers | -1500000.00 | 1500000.00 | 0.00 |
| 4 | Operating result | 141836866.00 | 334243594.86 | 476080460.86 |
| 5 | Distributions | -40000000.00 | 40000000.00 | 0.00 |
| 6 | Post-distribution result | 101836866.00 | 374243594.86 | 476080460.86 |

6 rows.
<!-- /verified-output -->

### What it means

The two views answer two questions:

- **How did the league do?** Read `organiser`. It made an operating result of £141,836,866.00. After sharing £40,000,000.00 with the clubs, £101,836,866.00 was left.
- **How did the competition do with the outside world?** Read `whole_competition`. The result is £476,080,460.86, both before and after distributions. The £40,000,000.00 lowers the organiser's column and raises the clubs' column by the same amount, so only the last column stays the same.

The Finance Director should use the first column for the league's own year, and the last for what all 33 owners made together. Neither is cash in the bank, so neither says what the league can afford to pay.

Three limits apply:

- **A missing return.** The `clubs` and `whole_competition` columns include all of Kanaryalar FC's costs, but not its merchandise and domestic income for August. Both results are provisional until that return arrives. The `organiser` column is not affected.
- **No prizes yet.** No batch has been approved. Prizes are settled on Day 21 and will then join line 5. They will lower the organiser's column, raise the clubs' column and leave the last one as it is.
- **2026 only.** The database holds income for 2025 but no cost rows, so the same statement for 2025 would show income with no costs.

Two finished reports are released with this lesson, and both follow the same definitions:

- [competition_revenue.sql](../reports/competition_revenue.sql) lists the organiser's 2026 income in five categories and a total, beside the budget and the cash received. Its recognised total is line 1 of the `organiser` column, £260,236,866.00.
- [competition_expenses.sql](../reports/competition_expenses.sql) lists its 2026 operating costs in 15 categories and a total, beside the budget. Its recognised total is £118,400,000.00. That is lines 2 and 3 together: £116,900,000.00 of external costs, and £1,500,000.00 on its own line, `Venue hire paid`.

### Could we simplify or skip this?

**You can skip the transfer rows if** you want only the consolidated view. Filter on `movement_class = 'external'`, and both sides of each transfer drop out together. This works because each side is read from the same row of `vl.internal_transfer`, and the class comes from `vl.transfer_type`.

**If that were not true,** say because each side typed in its own amount, the filter would hide any mismatch. A total of 0.00 from both sides is evidence, while a filter is an assumption. Keep Step 1 wherever two teams record the same payment.

### Try one more thing

Write one query on `vl.v_finance_movement` for 2026 with `movement_class = 'external'`, and return the income, the costs and their sum. To verify it, compare the sum with line 4 of `whole_competition`: £476,080,460.86.

**You can now** build an entity view and a consolidated view, and say which one answers a question.

## Reflection

Today seven tables became two ledgers. With the transfers added, the ledgers became one statement. The habit I am keeping is to ask what makes a row unique before I combine anything. Two rows that look the same can be two sponsors, and two rows that look different can be the two sides of one payment.

Look at the £40,000,000 in D15-Q05. It is negative in one column, positive in the next and 0.00 in the last. Before you close DBeaver, explain why to someone, or write it down.

**Optional next action:** run [competition_revenue.sql](../reports/competition_revenue.sql) and find the line for ticketing, £6,236,866.00. Explain why it is so much smaller than the £320,180,435.00 in D15-Q01.

## Next: Day 16

Next I look at trends and a simple forecast. I start from a full list of months, so that an empty one stays in the report, and add running totals and rolling averages. Then I fix a forecast before I compare it with the actual figure. Nothing needs resetting before you start.
