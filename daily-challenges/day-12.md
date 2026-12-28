# Day 12 · Sponsorship timing

The Head of Partnerships at the Victors League is planning for the new year. Which sponsors are active on 30 November 2026? Which agreements have ended, and which have not begun? What income do the signed agreements give next quarter, and what falls due for payment?

Every answer today depends on a date. So I name the date first, and I say whether the last day counts.

[SQL for today](day-12.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can sort agreements into active, expired and future on any date. You can show that the three groups add up to the whole list, and group dated income by month. You can also rank sponsors by a stated definition of value, and turn signed schedules into a first forecast of income and payments due.

## One-minute recap

On [Day 11](day-11.md) I followed the broadcast money from the signed agreements to each club's share. The shares added up to the penny. Four ideas from it come back today:

- One agreement has four figures: contracted, due, recognised and received. I name the one I am using.
- I add up each source to one row per agreement before I join it, so that several receipts cannot repeat an amount.
- At a cut-off date, an unpaid instalment is overdue if its due date has arrived, and open if it has not.
- D11-Q01 counted the months of a term from the year and month of its two dates, with 1 added for the last month.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-12.sql](day-12.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.commercial_contract
where owner_id = 101
order by start_date, contract_ref
limit 5;
```

You should see five agreements, all of them for Roten FC. Find `signed_on`, `start_date` and `end_date`. Today's exercises depend on those three dates.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

**What counts as sponsorship today:** three categories of agreement. The league holds `title_sponsorship` and `commercial_partnership`, and the clubs hold `club_sponsorship`. Broadcast rights and licensing are left out.

| Exercise | Jump to an answer |
| --- | --- |
| [D12-Q01 · List active sponsors on a date](#d12-q01--list-active-sponsors-on-a-date) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D12-Q02 · Separate expired and future agreements](#d12-q02--separate-expired-and-future-agreements) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D12-Q03 · Show sponsorship income by month](#d12-q03--show-sponsorship-income-by-month) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D12-Q04 · Find the highest-value sponsors](#d12-q04--find-the-highest-value-sponsors) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D12-Q05 · Estimate next quarter's sponsorship](#d12-q05--estimate-next-quarters-sponsorship) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D12-Q01 · List active sponsors on a date

### Purpose

**Level:** Advanced · **You need:** `between` on two date columns from D04-Q01, and joins from Day 06

> "Which sponsorship agreements were active on 30 November 2026, for the league and for every club? Put the ones that end soonest at the top, because those are the renewals I need to discuss." — Head of Partnerships

The measure is the list of agreements whose term covers 30 November 2026, with the last day included. An analyst shows the days left beside each one, so the reader can see how close the end is.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.commercial_contract`, `vl.business_partner` for the sponsor, `vl.entity` for the recipient, and `vl.named_date` for the date.
- **One row represents** one agreement. A sponsor with two active agreements has two rows.
- **Columns to expect:** `contract_ref`, `sponsor_name`, `paid_to`, `start_date`, `end_date`, `days_left`.

**A decision before we start:** `end_date` is the last day covered. An agreement that ends on 30 November is still active on 30 November, with 0 days left. It is not active on 1 December. The code for the report date is `NOV_CLOSE`.

### Your turn

Return the sponsorship agreements that are active on the report date, with the number of days left. Sort by end date, then by agreement reference.

<details>
<summary>Hint 1</summary>

What must be true of the first day and the last day of a term if the report date is inside it?

</details>

<details>
<summary>Hint 2</summary>

Put the report date in a CTE with one row, and `cross join` it to the agreements. Then you can test the date and also subtract it from `end_date`.

</details>

**Check yourself:** you should have 125 rows. The first should be `CL201-C-04`, with 0 days left.

### Standard solution

```sql
with report_date as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    contract.start_date,
    contract.end_date,
    contract.end_date - report_date.as_of_date as days_left
from vl.commercial_contract as contract
cross join report_date
inner join vl.business_partner as sponsor
    on sponsor.partner_id = contract.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = contract.owner_id
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and report_date.as_of_date between contract.start_date and contract.end_date
order by
    contract.end_date,
    contract.contract_ref;
```

- `report_date` is a CTE with one row and one column, so the date code is written once.
- `cross join report_date` puts that date beside every agreement. It cannot repeat a row, because `date_code` is the primary key of `vl.named_date` and matches one row at most.
- `contract.end_date - report_date.as_of_date` is **date arithmetic**. Taking one date from another gives a whole number of days.
- The first inner join adds the sponsor's name. The second adds the club or the league that receives the money.
- `category_code in (...)` keeps the three kinds of sponsorship.
- `between` keeps both ends of the range, so the last day counts.

If you misspell the date code, `report_date` is empty. The cross join then has nothing to pair with, and you get no rows and no error.

**A common mistake:** treating the end date as the first day without cover, and writing `<` in place of `<=`. The list then has 124 rows. The one that goes missing is the most urgent one on the page. To catch it, count the agreements under both rules, and again for the next day:

```sql
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    count(*) filter (
        where report_date.as_of_date between contract.start_date and contract.end_date
    ) as active_on_date,
    count(*) filter (
        where report_date.as_of_date >= contract.start_date
            and report_date.as_of_date < contract.end_date
    ) as active_if_end_excluded,
    count(*) filter (
        where report_date.as_of_date + 1 between contract.start_date and contract.end_date
    ) as active_next_day
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship');
```

Adding 1 to a date gives the next day. When the first two counts differ, some agreement ends on the report date itself, and the rule for the last day decides the answer.

### Overkill solution

```sql
-- Step 1: how much does the rule for the last day change the count?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    count(*) filter (
        where report_date.as_of_date between contract.start_date and contract.end_date
    ) as active_on_date,
    count(*) filter (
        where report_date.as_of_date >= contract.start_date
            and report_date.as_of_date < contract.end_date
    ) as active_if_end_excluded,
    count(*) filter (
        where report_date.as_of_date + 1 between contract.start_date and contract.end_date
    ) as active_next_day
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship');

-- Step 2: which agreement has its last day on the report date?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    contract.start_date,
    contract.end_date,
    contract.end_date + 1 as first_day_without
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and contract.end_date = report_date.as_of_date
order by contract.contract_ref;

-- Step 3: how many different sponsors and recipients are behind the active agreements?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    count(*) as active_agreements,
    count(distinct contract.partner_id) as different_sponsors,
    count(distinct contract.owner_id) as different_recipients
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and report_date.as_of_date between contract.start_date and contract.end_date;

-- Answer: the same list, choosing companies by type and testing each end of the term
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    contract.start_date,
    contract.end_date,
    contract.end_date - report_date.as_of_date as days_left
from vl.commercial_contract as contract
cross join report_date
inner join vl.business_partner as sponsor
    on sponsor.partner_id = contract.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = contract.owner_id
where sponsor.partner_type = 'sponsor'
    and contract.start_date <= report_date.as_of_date
    and contract.end_date >= report_date.as_of_date
order by
    contract.end_date,
    contract.contract_ref;
```

Step 1 is the check from the last section. There are 125 active agreements on 30 November if the last day counts, and 124 if it does not. On 1 December there are 124.

<!-- verified-output:D12-Q01:overkill-step-1 -->
| active_on_date | active_if_end_excluded | active_next_day |
| ---: | ---: | ---: |
| 125 | 124 | 124 |

1 row.
<!-- /verified-output -->

Step 2 names the agreement that makes the difference. `CL201-C-04` has its last day on 30 November, and `first_day_without` is 1 December.

<!-- verified-output:D12-Q01:overkill-step-2 -->
| contract_ref | start_date | end_date | first_day_without |
| --- | --- | --- | --- |
| CL201-C-04 | 2025-12-01 | 2026-11-30 | 2026-12-01 |

1 row.
<!-- /verified-output -->

Step 3 separates agreements from sponsors. The 125 agreements come from 67 different sponsors, and pay 32 recipients: the league and 31 clubs. If someone asks how many sponsors were active on 30 November, the answer is 67, not 125.

<!-- verified-output:D12-Q01:overkill-step-3 -->
| active_agreements | different_sponsors | different_recipients |
| ---: | ---: | ---: |
| 125 | 67 | 32 |

1 row.
<!-- /verified-output -->

The answer changes two things. It chooses the companies by `partner_type`, not the agreements by category. It also tests the two ends of the term on separate lines, so both `<=` and `>=` can be seen.

**What it costs:** three more queries. The `partner_type` route depends on every sponsor being recorded under the right type, and no constraint compares that type with the category of the agreement. I would keep the category in the report and use the type as a check.

### Verified results

Both answers return 125 rows and six columns in the same sequence, sorted by `end_date`, then by `contract_ref`. The previews show the first ten.

Standard:

<!-- verified-output:D12-Q01:standard -->
| contract_ref | sponsor_name | paid_to | start_date | end_date | days_left |
| --- | --- | --- | --- | --- | ---: |
| CL201-C-04 | Zellimar Insurance | Schwarzgelben FC | 2025-12-01 | 2026-11-30 | 0 |
| CL101-C-03 | Dunmarrow Telecom | Roten FC | 2025-01-01 | 2026-12-31 | 31 |
| CL101-C-05 | Corvessa Foods | Roten FC | 2026-01-01 | 2026-12-31 | 31 |
| CL102-C-03 | Drovenna Motors | Merengues FC | 2025-01-01 | 2026-12-31 | 31 |
| CL102-C-05 | Quarrendale Motors | Merengues FC | 2026-01-01 | 2026-12-31 | 31 |
| CL103-C-03 | Kestrowen Eyewear | Rouge-et-Bleu FC | 2025-01-01 | 2026-12-31 | 31 |
| CL103-C-05 | Ulverstrand Payments | Rouge-et-Bleu FC | 2026-01-01 | 2026-12-31 | 31 |
| CL104-C-03 | Pendrossa Telecom | Reds FC | 2025-01-01 | 2026-12-31 | 31 |
| CL104-C-05 | Ashvarren Foods | Reds FC | 2026-01-01 | 2026-12-31 | 31 |
| CL105-C-03 | Dewhallow Paints | Nerazzurri FC | 2025-01-01 | 2026-12-31 | 31 |

First 10 of 125 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D12-Q01:overkill -->
| contract_ref | sponsor_name | paid_to | start_date | end_date | days_left |
| --- | --- | --- | --- | --- | ---: |
| CL201-C-04 | Zellimar Insurance | Schwarzgelben FC | 2025-12-01 | 2026-11-30 | 0 |
| CL101-C-03 | Dunmarrow Telecom | Roten FC | 2025-01-01 | 2026-12-31 | 31 |
| CL101-C-05 | Corvessa Foods | Roten FC | 2026-01-01 | 2026-12-31 | 31 |
| CL102-C-03 | Drovenna Motors | Merengues FC | 2025-01-01 | 2026-12-31 | 31 |
| CL102-C-05 | Quarrendale Motors | Merengues FC | 2026-01-01 | 2026-12-31 | 31 |
| CL103-C-03 | Kestrowen Eyewear | Rouge-et-Bleu FC | 2025-01-01 | 2026-12-31 | 31 |
| CL103-C-05 | Ulverstrand Payments | Rouge-et-Bleu FC | 2026-01-01 | 2026-12-31 | 31 |
| CL104-C-03 | Pendrossa Telecom | Reds FC | 2025-01-01 | 2026-12-31 | 31 |
| CL104-C-05 | Ashvarren Foods | Reds FC | 2026-01-01 | 2026-12-31 | 31 |
| CL105-C-03 | Dewhallow Paints | Nerazzurri FC | 2025-01-01 | 2026-12-31 | 31 |

First 10 of 125 rows.
<!-- /verified-output -->

### What it means

The first row is Zellimar Insurance and its agreement with Schwarzgelben FC. It is still active, and today is its last day. The rest of the preview has 31 days left, because those agreements end on 31 December 2026.

The Head of Partnerships can work down the list in order. `CL201-C-04` needs a call today. The next 64 rows all end on 31 December, so those renewals have 31 days.

"Active" says that the term covers the date. It does not say that the sponsor has paid, or that it wants to renew.

### Could we simplify or skip this?

**You can skip a rule for blank dates if** every agreement has a start and an end. This table guarantees it: `start_date` and `end_date` are both `not null`, and the check constraint `commercial_contract_months_ok` refuses a start that is not before its end.

**If that were not true,** an agreement with no end date would drop out of the list. A comparison with NULL is never true, so `between` would leave it out with no warning. In a register that allows open-ended agreements, agree what a blank end date means before you write the filter.

You still need to ask whether the last day counts. The constraint cannot tell you that. The column comment on `end_date` does: "Last day covered (inclusive), always a month end."

### Try one more thing

Change the code to `'SETTLEMENT'`, which stands for 28 December 2026. To verify it, check that you have 124 rows, that `CL201-C-04` has gone, and that the first row shows 3 days left.

**You can now** list what is active on any date, and say whether the last day is included.

## D12-Q02 · Separate expired and future agreements

### Purpose

**Level:** Advanced · **You need:** the date test from D12-Q01, and `case` from Day 05

> "Some agreements in the register weren't active on 30 November 2026. Which have ended, and which haven't started yet? Please don't put the two in one pile. One is a sponsor to win back, and the other is money to come." — Head of Partnerships

The measure is a status for each agreement on 30 November 2026: active, expired or future. An analyst gives the two inactive groups different names, because they lead to different actions.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.commercial_contract`, `vl.business_partner`, `vl.entity` and `vl.named_date`.
- **One row represents** one agreement that is not active on the report date.
- **Columns to expect:** `agreement_status`, `contract_ref`, `sponsor_name`, `paid_to`, `signed_on`, `start_date`, `end_date`.

**Three definitions before we start.** On the report date, an agreement is:

- **expired** if its last day is before that date
- **future** if its first day is after that date
- **active** in every other case, with both ends included.

### Your turn

Give each sponsorship agreement a status on 30 November 2026, and return those that are expired or future. Show the future ones first, then sort by agreement reference.

<details>
<summary>Hint 1</summary>

An agreement that is not active fails one of two tests. Which of its two dates tells you which test it failed?

</details>

<details>
<summary>Hint 2</summary>

Write the status with `case` in a CTE: one line for `end_date`, one for `start_date`, and `else` for the rest. Then filter on the status in the outer query.

</details>

**Check yourself:** you should have 29 rows, and the first two should be future. Add the 125 active agreements from D12-Q01, and you should reach every sponsorship agreement in the register: 154.

### Standard solution

```sql
with report_date as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
dated_agreement as (
    select
        contract.contract_ref,
        contract.partner_id,
        contract.owner_id,
        contract.signed_on,
        contract.start_date,
        contract.end_date,
        case
            when contract.end_date < report_date.as_of_date then 'expired'
            when contract.start_date > report_date.as_of_date then 'future'
            else 'active'
        end as agreement_status
    from vl.commercial_contract as contract
    cross join report_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
)
select
    dated_agreement.agreement_status,
    dated_agreement.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    dated_agreement.signed_on,
    dated_agreement.start_date,
    dated_agreement.end_date
from dated_agreement
inner join vl.business_partner as sponsor
    on sponsor.partner_id = dated_agreement.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = dated_agreement.owner_id
where dated_agreement.agreement_status <> 'active'
order by
    dated_agreement.agreement_status desc,
    dated_agreement.contract_ref;
```

- `case` asks its questions in order and stops at the first one that is true.
- `end_date < as_of_date` is strict. An agreement that ends on the report date does not pass, so it stays active, as in D12-Q01.
- `start_date > as_of_date` is strict too. An agreement that starts on the report date is already active.
- `else 'active'` takes what is left.
- `where agreement_status <> 'active'` sits in the outer query, because the status does not exist until the CTE has been worked out.
- `agreement_status desc` puts `future` before `expired`, because the words are sorted from Z to A.

**A common mistake:** using only two groups, active and "not active", and calling the second one expired. All 29 agreements then look like lost sponsors, and two of them have not even begun. To catch it, count each group with its own test, and check that nothing is left over:

```sql
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
status_count as (
    select
        count(*) as all_agreements,
        count(*) filter (
            where report_date.as_of_date between contract.start_date and contract.end_date
        ) as active,
        count(*) filter (where contract.end_date < report_date.as_of_date) as expired,
        count(*) filter (where contract.start_date > report_date.as_of_date) as future
    from vl.commercial_contract as contract
    cross join report_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
)
select
    status_count.all_agreements,
    status_count.active,
    status_count.expired,
    status_count.future,
    status_count.all_agreements
        - status_count.active
        - status_count.expired
        - status_count.future as left_over
from status_count;
```

`left_over` should be 0. If it is above zero, some agreement has no group. If it is below zero, some agreement is in two.

### Overkill solution

```sql
-- Step 1: do active, expired and future add up to the whole list?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
status_count as (
    select
        count(*) as all_agreements,
        count(*) filter (
            where report_date.as_of_date between contract.start_date and contract.end_date
        ) as active,
        count(*) filter (where contract.end_date < report_date.as_of_date) as expired,
        count(*) filter (where contract.start_date > report_date.as_of_date) as future
    from vl.commercial_contract as contract
    cross join report_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
)
select
    status_count.all_agreements,
    status_count.active,
    status_count.expired,
    status_count.future,
    status_count.all_agreements
        - status_count.active
        - status_count.expired
        - status_count.future as left_over
from status_count;

-- Step 2: were the future agreements already signed on the report date?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    contract.signed_on,
    contract.start_date,
    report_date.as_of_date - contract.signed_on as days_since_signing,
    contract.start_date - report_date.as_of_date as days_until_start
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and contract.start_date > report_date.as_of_date
order by contract.contract_ref;

-- Step 3: which expired agreements have no active one between the same two parties?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
sponsorship as (
    select
        contract.contract_ref,
        contract.partner_id,
        contract.owner_id,
        contract.start_date,
        contract.end_date,
        report_date.as_of_date
    from vl.commercial_contract as contract
    cross join report_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
)
select
    expired.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    expired.end_date
from sponsorship as expired
inner join vl.business_partner as sponsor
    on sponsor.partner_id = expired.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = expired.owner_id
left join sponsorship as active
    on active.partner_id = expired.partner_id
    and active.owner_id = expired.owner_id
    and active.as_of_date between active.start_date and active.end_date
where expired.end_date < expired.as_of_date
    and active.contract_ref is null
order by expired.contract_ref;

-- Answer: the same list, built from two separate questions
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
sponsorship as (
    select
        contract.contract_ref,
        sponsor.partner_name as sponsor_name,
        recipient.entity_name as paid_to,
        contract.signed_on,
        contract.start_date,
        contract.end_date
    from vl.commercial_contract as contract
    inner join vl.business_partner as sponsor
        on sponsor.partner_id = contract.partner_id
    inner join vl.entity as recipient
        on recipient.entity_id = contract.owner_id
    where sponsor.partner_type = 'sponsor'
),
not_active as (
    select
        'expired' as agreement_status,
        sponsorship.*
    from sponsorship
    cross join report_date
    where sponsorship.end_date < report_date.as_of_date
    union all
    select
        'future' as agreement_status,
        sponsorship.*
    from sponsorship
    cross join report_date
    where sponsorship.start_date > report_date.as_of_date
)
select
    not_active.agreement_status,
    not_active.contract_ref,
    not_active.sponsor_name,
    not_active.paid_to,
    not_active.signed_on,
    not_active.start_date,
    not_active.end_date
from not_active
order by
    not_active.agreement_status desc,
    not_active.contract_ref;
```

Step 1 is the check from the last section. The three groups are counted by three separate tests: 125 active, 27 expired and 2 future. Together they make 154, which is the whole list, so `left_over` is 0.

<!-- verified-output:D12-Q02:overkill-step-1 -->
| all_agreements | active | expired | future | left_over |
| ---: | ---: | ---: | ---: | ---: |
| 154 | 125 | 27 | 2 | 0 |

1 row.
<!-- /verified-output -->

Step 2 asks whether the two future agreements were real on the report date. Both had been signed: `CL206-C-06` 77 days earlier, and `VL-C-0015` only 10 days earlier. Both start on 1 January 2027, 32 days later.

<!-- verified-output:D12-Q02:overkill-step-2 -->
| contract_ref | signed_on | start_date | days_since_signing | days_until_start |
| --- | --- | --- | ---: | ---: |
| CL206-C-06 | 2026-09-14 | 2027-01-01 | 77 | 32 |
| VL-C-0015 | 2026-11-20 | 2027-01-01 | 10 | 32 |

2 rows.
<!-- /verified-output -->

Step 3 looks behind the word "expired". It joins the list to itself, and looks for an active agreement between the same sponsor and the same recipient. Of the 27 expired agreements, 26 have one. The one without is `VL-C-0014`, between Firstlight Orrery and the league.

<!-- verified-output:D12-Q02:overkill-step-3 -->
| contract_ref | sponsor_name | paid_to | end_date |
| --- | --- | --- | --- |
| VL-C-0014 | Firstlight Orrery | Victors League Organisation | 2025-12-31 |

1 row.
<!-- /verified-output -->

The answer asks two separate questions and stacks the results with `union all`. There is no `else` in it, so an agreement appears only if it passes the test for its own label.

**What it costs:** three more queries and three CTEs. Step 1 takes one row to read, and I would keep it beside any report that splits a list into groups.

### Verified results

Both answers return 29 rows and seven columns in the same sequence, sorted by `agreement_status` from Z to A, then by `contract_ref`. The previews show the first ten.

Standard:

<!-- verified-output:D12-Q02:standard -->
| agreement_status | contract_ref | sponsor_name | paid_to | signed_on | start_date | end_date |
| --- | --- | --- | --- | --- | --- | --- |
| future | CL206-C-06 | Oakhasp Telecom | Red Devils FC | 2026-09-14 | 2027-01-01 | 2028-12-31 |
| future | VL-C-0015 | Marrowfield Solar | Victors League Organisation | 2026-11-20 | 2027-01-01 | 2027-12-31 |
| expired | CL101-C-04 | Corvessa Foods | Roten FC | 2024-11-21 | 2025-01-01 | 2025-12-31 |
| expired | CL102-C-04 | Quarrendale Motors | Merengues FC | 2024-09-05 | 2025-01-01 | 2025-12-31 |
| expired | CL103-C-04 | Ulverstrand Payments | Rouge-et-Bleu FC | 2024-09-14 | 2025-01-01 | 2025-12-31 |
| expired | CL104-C-04 | Ashvarren Foods | Reds FC | 2024-10-21 | 2025-01-01 | 2025-12-31 |
| expired | CL105-C-04 | Yarrowdene Furniture | Nerazzurri FC | 2024-10-16 | 2025-01-01 | 2025-12-31 |
| expired | CL106-C-04 | Tamberlow Payments | Citizens FC | 2024-10-15 | 2025-01-01 | 2025-12-31 |
| expired | CL107-C-04 | Zorabelle Energy | Gunners FC | 2024-10-24 | 2025-01-01 | 2025-12-31 |
| expired | CL108-C-04 | Mistravel Energy | Blaugrana FC | 2024-09-13 | 2025-01-01 | 2025-12-31 |

First 10 of 29 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D12-Q02:overkill -->
| agreement_status | contract_ref | sponsor_name | paid_to | signed_on | start_date | end_date |
| --- | --- | --- | --- | --- | --- | --- |
| future | CL206-C-06 | Oakhasp Telecom | Red Devils FC | 2026-09-14 | 2027-01-01 | 2028-12-31 |
| future | VL-C-0015 | Marrowfield Solar | Victors League Organisation | 2026-11-20 | 2027-01-01 | 2027-12-31 |
| expired | CL101-C-04 | Corvessa Foods | Roten FC | 2024-11-21 | 2025-01-01 | 2025-12-31 |
| expired | CL102-C-04 | Quarrendale Motors | Merengues FC | 2024-09-05 | 2025-01-01 | 2025-12-31 |
| expired | CL103-C-04 | Ulverstrand Payments | Rouge-et-Bleu FC | 2024-09-14 | 2025-01-01 | 2025-12-31 |
| expired | CL104-C-04 | Ashvarren Foods | Reds FC | 2024-10-21 | 2025-01-01 | 2025-12-31 |
| expired | CL105-C-04 | Yarrowdene Furniture | Nerazzurri FC | 2024-10-16 | 2025-01-01 | 2025-12-31 |
| expired | CL106-C-04 | Tamberlow Payments | Citizens FC | 2024-10-15 | 2025-01-01 | 2025-12-31 |
| expired | CL107-C-04 | Zorabelle Energy | Gunners FC | 2024-10-24 | 2025-01-01 | 2025-12-31 |
| expired | CL108-C-04 | Mistravel Energy | Blaugrana FC | 2024-09-13 | 2025-01-01 | 2025-12-31 |

First 10 of 29 rows.
<!-- /verified-output -->

### What it means

The first two rows are money to come. Oakhasp Telecom begins with Red Devils FC on 1 January 2027, and Marrowfield Solar begins with the league on the same day. The next eight rows are expired agreements, and all of them ended on 31 December 2025.

An expired agreement is not the same as a lost sponsor. Corvessa Foods is on the third row, and it also has an active agreement with Roten FC in D12-Q01. Of the 27 expired agreements, Step 3 leaves one name for the "win back" call: Firstlight Orrery.

Step 3 matches the company and the recipient. It does not say whether the new agreement has the same terms as the old one.

### Could we simplify or skip this?

**You can skip a test on `signed_on` if** no agreement in the list was signed after the report date. For active and expired agreements, the check constraint `commercial_contract_signed_ok` guarantees it: an agreement must be signed on or before its first day. For future agreements no constraint does, so Step 2 checks them.

**If that were not true,** the report would show knowledge that nobody had on the day. Move the date back to 28 October 2026 and `VL-C-0015` is still listed as future, although it was signed on 20 November. Keep the test whenever the report date is in the past.

### Try one more thing

Change the code to `'GROUP_END'`, which stands for 28 October 2026. You still get 29 rows. Then add this line under the `category_code` line in the CTE:

```sql
        and contract.signed_on <= report_date.as_of_date
```

To verify it, check that you have 28 rows, and that `VL-C-0015` has gone.

**You can now** split a list by date into groups that do not overlap, and show that they add up to the whole.

## D12-Q03 · Show sponsorship income by month

### Purpose

**Level:** Advanced · **You need:** `sum(...) filter` and `coalesce` from Day 07

> "Please show sponsorship income for each month of 2026, with the league and Roten FC side by side. I want to see when it's earned, and I want the months to add up to the year." — Financial Controller

The measure is recognised sponsorship income in GBP, by month, from 1 January to 31 December 2026 with both dates included. An analyst uses a monthly view to see when an income stream begins, and why one half of the year differs from the other.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised`. The league is owner 1 and Roten FC is owner 101.
- **One row represents** one month in the answer. In the view, one row is one agreement in one month.
- **Columns to expect:** `income_month`, `league_income`, `roten_income`.

The view has a column called `recognised_on`, which is the day that month's books closed. Those dates are different every month. To group by month, they must first become one date per month.

### Your turn

Return the 12 months of 2026 with the sponsorship income of the league and of Roten FC. Show each month as its first day, and show 0.00 where there is no income. Sort by month.

<details>
<summary>Hint 1</summary>

Two dates in the same month should end up in the same group. What could you turn both of them into?

</details>

<details>
<summary>Hint 2</summary>

`date_trunc('month', recognised_on)` goes back to the start of the month. Group by it, and use one filtered `sum` for each owner.

</details>

**Check yourself:** you should have 12 rows. The league should show 0.00 for the first six. Its year should add up to £70,000,000.00, which is the £45.0m and £25.0m of sponsorship and partnerships in the [central budget](../FINANCIAL_MODEL.md#central-budget).

### Standard solution

```sql
select
    date_trunc('month', recognised_on)::date as income_month,
    coalesce(sum(amount) filter (where owner_id = 1), 0.00) as league_income,
    coalesce(sum(amount) filter (where owner_id = 101), 0.00) as roten_income
from vl.v_income_recognised
where owner_id in (1, 101)
    and category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and recognised_on between date '2026-01-01' and date '2026-12-31'
group by date_trunc('month', recognised_on)::date
order by income_month;
```

- `date_trunc('month', recognised_on)` cuts a date back to the first moment of its month. This is a **date expression**: a calculation that turns one date into another value. It works for `'quarter'` and `'year'` too.
- `::date` is a cast, as in D03-Q03. Given a date, `date_trunc` returns a `timestamp with time zone`, which holds a time as well. The cast leaves only the date.
- The two sums use the same rows and one `filter` each, so the league and the club share a row for each month.
- `coalesce(..., 0.00)` shows zero when the league had no agreement in that month. The zero policy from D07-Q02 applies, because every agreement is in one register.
- `between date '2026-01-01' and date '2026-12-31'` keeps the whole year, first and last day included. The word `date` in front tells PostgreSQL that the text is a date.
- `group by` repeats the date expression, because that is what makes one group per month.

**A common mistake:** grouping by `extract(month from recognised_on)`, with no year in the grouping or in the filter. That gives a number from 1 to 12, so January 2025 and January 2026 fall into the same group.

You still get 12 tidy rows. But the league's total becomes £72,000,000.00, not £70,000,000.00. Roten FC's becomes £157,930,000.00, not £85,000,000.00. Both now hold 2025 and 2026 together. To catch it, compare the months with a yearly total found another way, as Step 2 does below.

### Overkill solution

```sql
-- Step 1: what does date_trunc do to each closing date in 2026?
select
    period.period_id,
    period.period_end,
    period.close_date,
    period.period_end - period.close_date as days_early,
    date_trunc('month', period.close_date)::date as income_month
from vl.reporting_period as period
where period.close_date between date '2026-01-01' and date '2026-12-31'
order by period.close_date desc;

-- Step 2: do the months add up to the year, by a second route?
with by_date as (
    select
        income.owner_id,
        count(distinct date_trunc('month', income.recognised_on)) as months_with_income,
        sum(income.amount) as total_of_months
    from vl.v_income_recognised as income
    where income.owner_id in (1, 101)
        and income.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and income.recognised_on between date '2026-01-01' and date '2026-12-31'
    group by income.owner_id
),
by_agreement as (
    select
        recognition.owner_id,
        sum(recognition.amount) as year_total
    from vl.v_contract_recognition as recognition
    where recognition.owner_id in (1, 101)
        and recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
)
select
    recipient.entity_name,
    by_date.months_with_income,
    by_date.total_of_months,
    by_agreement.year_total,
    by_date.total_of_months - by_agreement.year_total as difference
from by_date
inner join by_agreement
    on by_agreement.owner_id = by_date.owner_id
inner join vl.entity as recipient
    on recipient.entity_id = by_date.owner_id
order by by_date.owner_id;

-- Answer: the same months, starting from the calendar
with month_income as (
    select
        recognition.owner_id,
        recognition.period_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    group by
        recognition.owner_id,
        recognition.period_id
)
select
    period.period_start as income_month,
    coalesce(league.sponsorship_income, 0.00) as league_income,
    coalesce(roten.sponsorship_income, 0.00) as roten_income
from vl.reporting_period as period
left join month_income as league
    on league.period_id = period.period_id
    and league.owner_id = 1
left join month_income as roten
    on roten.period_id = period.period_id
    and roten.owner_id = 101
where period.financial_year = 2026
order by period.period_start;
```

Step 1 shows the date expression at work on the 12 closing dates, with the latest month at the top. December 2026 closed early, on 28 December, which is 3 days before the month ended. `date_trunc` still sends it to 1 December.

The preview leaves out the last two rows, February and January.

<!-- verified-output:D12-Q03:overkill-step-1 -->
| period_id | period_end | close_date | days_early | income_month |
| ---: | --- | --- | ---: | --- |
| 202612 | 2026-12-31 | 2026-12-28 | 3 | 2026-12-01 |
| 202611 | 2026-11-30 | 2026-11-30 | 0 | 2026-11-01 |
| 202610 | 2026-10-31 | 2026-10-31 | 0 | 2026-10-01 |
| 202609 | 2026-09-30 | 2026-09-30 | 0 | 2026-09-01 |
| 202608 | 2026-08-31 | 2026-08-31 | 0 | 2026-08-01 |
| 202607 | 2026-07-31 | 2026-07-31 | 0 | 2026-07-01 |
| 202606 | 2026-06-30 | 2026-06-30 | 0 | 2026-06-01 |
| 202605 | 2026-05-31 | 2026-05-31 | 0 | 2026-05-01 |
| 202604 | 2026-04-30 | 2026-04-30 | 0 | 2026-04-01 |
| 202603 | 2026-03-31 | 2026-03-31 | 0 | 2026-03-01 |

First 10 of 12 rows.
<!-- /verified-output -->

Step 2 is the reconciliation. One route picks the year by date, from the reporting view. The other picks it by `period_id`, from `vl.v_contract_recognition`.

They agree: £70,000,000.00 for the league, from 6 months, and £85,000,000.00 for Roten FC, from 12. Both differences are 0.00.

<!-- verified-output:D12-Q03:overkill-step-2 -->
| entity_name | months_with_income | total_of_months | year_total | difference |
| --- | ---: | ---: | ---: | ---: |
| Victors League Organisation | 6 | 70000000.00 | 70000000.00 | 0.00 |
| Roten FC | 12 | 85000000.00 | 85000000.00 | 0.00 |

2 rows.
<!-- /verified-output -->

The answer starts from the calendar. `vl.reporting_period` has one row for each month, so a month appears even if nobody earned anything in it. Then two left joins look for the league's income and the club's.

**What it costs:** two more queries, a CTE and two left joins. The Standard answer has 12 rows only because Roten FC earns something every month. Choose the league alone, and it would have six. If every month must appear, start from the calendar.

### Verified results

Both answers return 12 rows and three columns in the same sequence, sorted by `income_month`. The previews show January to October.

Standard:

<!-- verified-output:D12-Q03:standard -->
| income_month | league_income | roten_income |
| --- | ---: | ---: |
| 2026-01-01 | 0.00 | 7083333.34 |
| 2026-02-01 | 0.00 | 7083333.32 |
| 2026-03-01 | 0.00 | 7083333.34 |
| 2026-04-01 | 0.00 | 7083333.34 |
| 2026-05-01 | 0.00 | 7083333.32 |
| 2026-06-01 | 0.00 | 7083333.34 |
| 2026-07-01 | 11666666.66 | 7083333.34 |
| 2026-08-01 | 11666666.68 | 7083333.32 |
| 2026-09-01 | 11666666.66 | 7083333.34 |
| 2026-10-01 | 11666666.66 | 7083333.34 |

First 10 of 12 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D12-Q03:overkill -->
| income_month | league_income | roten_income |
| --- | ---: | ---: |
| 2026-01-01 | 0.00 | 7083333.34 |
| 2026-02-01 | 0.00 | 7083333.32 |
| 2026-03-01 | 0.00 | 7083333.34 |
| 2026-04-01 | 0.00 | 7083333.34 |
| 2026-05-01 | 0.00 | 7083333.32 |
| 2026-06-01 | 0.00 | 7083333.34 |
| 2026-07-01 | 11666666.66 | 7083333.34 |
| 2026-08-01 | 11666666.68 | 7083333.32 |
| 2026-09-01 | 11666666.66 | 7083333.34 |
| 2026-10-01 | 11666666.66 | 7083333.34 |

First 10 of 12 rows.
<!-- /verified-output -->

### What it means

Look at June and July. The league goes from £0.00 to £11,666,666.66, because its 2026 agreements all begin on 1 July. Roten FC earns about £7.08 million in every month shown. From July the league has the larger month. The club still has the larger year, as Step 2 shows: £85,000,000.00 against £70,000,000.00.

The Financial Controller can use this to explain the league's empty first half: no sponsorship agreement of the league covered those months. The pennies move a little from month to month. Each agreement is spread evenly and rounded, and the months still add up to the exact total.

This is income as it is earned. It does not show when the sponsors paid.

### Could we simplify or skip this?

**You can skip `date_trunc` and group by `period_id` if** the source already holds a month key. This view does. The check constraint `reporting_period_id_matches` makes each `period_id` agree with the year and month of its first day, so 202607 can only be July 2026.

**If that were not true,** a mistyped period could put a month's income in the wrong place, and the year would still add up. You need the date expression as soon as the source has a plain date and no month key. `due_date` in D12-Q05 is one of those.

`date_trunc` needs a date or a time value. If you give it `period_id`, PostgreSQL refuses with error 42883: `function date_trunc(unknown, integer) does not exist`. To PostgreSQL, 202607 is only a number.

### Try one more thing

Change `'month'` to `'quarter'` in both places. To verify it, check that you have four rows, dated 1 January, 1 April, 1 July and 1 October. The league should show 0.00 twice and then £35,000,000.00 twice, and Roten FC should show £21,250,000.00 in each.

**You can now** group any date by month or quarter, and show that the parts add up to the year.

## D12-Q04 · Find the highest-value sponsors

### Purpose

**Level:** Advanced · **You need:** CTEs from Day 06, and the months of a term from D11-Q01

> "Who are our ten highest-value sponsors, counting the league and all the clubs together? Use what we earned from them in 2026. Put the whole value of their agreements next to it, because that's the number people quote." — Commercial Director

The measure is recognised income in 2026 for each sponsor, in GBP. An analyst has to settle what "value" means first. The totals of a three-year agreement and a six-month one do not cover the same length of time.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.commercial_contract`, `vl.v_contract_recognition` and `vl.business_partner`.
- **One row represents** one sponsor, with all its sponsorship agreements that cover any part of 2026.
- **Columns to expect:** `sponsor_name`, `agreements`, `contracted_value`, `annual_value`, `recognised_in_2026`.

**Three meanings of "value":**

- Contracted value is the total for the whole term, however long it is.
- **Annual value** is that total turned into a rate for 12 months.
- Recognised in 2026 is the part that belongs to this year.

The request names the third one, so that is the one I rank by. The other two are there to be compared.

### Your turn

Return the ten sponsors with the most income recognised in 2026, with their number of agreements and the other two values. Sort by the 2026 income, highest first, then by sponsor name.

<details>
<summary>Hint 1</summary>

A sponsor can have agreements with more than one club. What should one row represent before you rank anything?

</details>

<details>
<summary>Hint 2</summary>

Add up the 2026 income to one row per agreement in a CTE. Work out the months of each term in another. Join them, then group by sponsor.

</details>

**Check yourself:** you should have ten rows, with Calderhythe Bank first. Its three values should all be different from those of Emberwyke Travel, which has the largest contracted value.

### Standard solution

```sql
with income_in_year as (
    select
        contract_id,
        sum(amount) as recognised_in_2026
    from vl.v_contract_recognition
    where category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and period_id between 202601 and 202612
    group by contract_id
),
agreement as (
    select
        contract.contract_id,
        contract.partner_id,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
)
select
    sponsor.partner_name as sponsor_name,
    count(*) as agreements,
    sum(agreement.total_value) as contracted_value,
    round(sum(agreement.total_value * 12 / agreement.term_months), 2) as annual_value,
    sum(income_in_year.recognised_in_2026) as recognised_in_2026
from income_in_year
inner join agreement
    on agreement.contract_id = income_in_year.contract_id
inner join vl.business_partner as sponsor
    on sponsor.partner_id = agreement.partner_id
group by
    sponsor.partner_id,
    sponsor.partner_name
order by
    recognised_in_2026 desc,
    sponsor_name
limit 10;
```

- `income_in_year` has one row for each agreement with income in 2026. Adding up here first means that 12 monthly rows cannot repeat the contracted value 12 times.
- `extract(year from ...)` and `extract(month from ...)` take the parts of a date. Together they count the months of the term, and `+ 1` includes the last month.
- `total_value * 12 / term_months` is the annual value. `round` is applied once, to the sponsor's total.
- The inner join keeps only agreements with income in 2026. The 29 expired and future agreements from D12-Q02 have none, so they drop out.
- `group by` brings all of a sponsor's agreements into one row, whichever club or league they pay.
- `limit 10` cuts between Wexcombevale Furniture, with £16,520,000.00, and the 11th sponsor, with £15,708,333.34. There is no tie at the cut.

**A common mistake:** sorting the register by `total_value` and calling the top row the highest-value sponsor.

```sql
select
    contract_ref,
    start_date,
    end_date,
    total_value
from vl.commercial_contract
where category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
order by
    total_value desc,
    contract_ref
limit 3;
```

All three rows are agreements that run for three years. The largest one-year income, from Calderhythe Bank, is not there. The list is easy to believe, because the amounts are real. To catch it, put the length of the term beside the amount, or rank by each definition as Step 2 does below.

### Overkill solution

```sql
-- Step 1: what are the three values of each agreement under the shared framework?
with agreement as (
    select
        contract.contract_id,
        contract.contract_ref,
        contract.partner_id,
        contract.owner_id,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
    where contract.framework_ref = 'FW-2025-01'
)
select
    agreement.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    agreement.term_months,
    agreement.total_value as contracted_value,
    round(agreement.total_value * 12 / agreement.term_months, 2) as annual_value,
    (
        select sum(recognition.amount)
        from vl.v_contract_recognition as recognition
        where recognition.contract_id = agreement.contract_id
            and recognition.period_id between 202601 and 202612
    ) as recognised_in_2026
from agreement
inner join vl.business_partner as sponsor
    on sponsor.partner_id = agreement.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = agreement.owner_id
order by agreement.contract_ref;

-- Step 2: how does the ranking change with the definition of value?
with income_in_year as (
    select
        recognition.contract_id,
        sum(recognition.amount) as recognised_in_2026
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.contract_id
),
agreement as (
    select
        contract.contract_id,
        contract.partner_id,
        contract.framework_ref,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
),
sponsor_value as (
    select
        agreement.partner_id,
        count(agreement.framework_ref) as framework_agreements,
        sum(agreement.total_value) as contracted_value,
        sum(agreement.total_value * 12 / agreement.term_months) as annual_value,
        sum(income_in_year.recognised_in_2026) as recognised_in_2026
    from income_in_year
    inner join agreement
        on agreement.contract_id = income_in_year.contract_id
    group by agreement.partner_id
),
ranked as (
    select
        sponsor_value.partner_id,
        sponsor_value.framework_agreements,
        rank() over (order by sponsor_value.contracted_value desc) as contracted_rank,
        rank() over (order by round(sponsor_value.annual_value, 2) desc) as annual_rank,
        rank() over (order by sponsor_value.recognised_in_2026 desc) as recognised_rank
    from sponsor_value
)
select
    sponsor.partner_name as sponsor_name,
    ranked.contracted_rank,
    ranked.annual_rank,
    ranked.recognised_rank
from ranked
inner join vl.business_partner as sponsor
    on sponsor.partner_id = ranked.partner_id
where ranked.contracted_rank <= 3
    or ranked.annual_rank <= 3
    or ranked.recognised_rank <= 3
    or ranked.framework_agreements > 0
order by
    ranked.recognised_rank,
    sponsor.partner_name;

-- Step 3: does the income of all sponsors add up to the reporting view?
with sponsor_income as (
    select
        recognition.partner_id,
        sum(recognition.amount) as recognised_in_2026
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.partner_id
),
figure as (
    select
        count(*) as sponsors,
        sum(sponsor_income.recognised_in_2026) as total_of_sponsors,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            where income.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
                and income.period_id between 202601 and 202612
        ) as control_total
    from sponsor_income
)
select
    figure.sponsors,
    figure.total_of_sponsors,
    figure.control_total,
    figure.total_of_sponsors - figure.control_total as difference
from figure;

-- Answer: the same ten, from two lists with one row per sponsor
with agreement as (
    select
        contract.partner_id,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and contract.start_date <= date '2026-12-31'
        and contract.end_date >= date '2026-01-01'
),
sponsor_value as (
    select
        agreement.partner_id,
        count(*) as agreements,
        sum(agreement.total_value) as contracted_value,
        round(sum(agreement.total_value * 12 / agreement.term_months), 2) as annual_value
    from agreement
    group by agreement.partner_id
),
sponsor_income as (
    select
        recognition.partner_id,
        sum(recognition.amount) as recognised_in_2026
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.partner_id
)
select
    sponsor.partner_name as sponsor_name,
    sponsor_value.agreements,
    sponsor_value.contracted_value,
    sponsor_value.annual_value,
    sponsor_income.recognised_in_2026
from sponsor_value
inner join sponsor_income
    on sponsor_income.partner_id = sponsor_value.partner_id
inner join vl.business_partner as sponsor
    on sponsor.partner_id = sponsor_value.partner_id
order by
    sponsor_income.recognised_in_2026 desc,
    sponsor.partner_name
limit 10;
```

Step 1 opens up one sponsor. Abberquill Insurance signed with three clubs under a shared reference, `FW-2025-01`. The agreement for each club has its own value, so nothing is counted twice when they are added.

Each runs for 24 months, so its annual value is half of its contracted value. Together they make £24,090,000 contracted, £12,045,000 a year and £12,045,000 recognised in 2026.

<!-- verified-output:D12-Q04:overkill-step-1 -->
| contract_ref | sponsor_name | paid_to | term_months | contracted_value | annual_value | recognised_in_2026 |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| CL108-C-03 | Abberquill Insurance | Blaugrana FC | 24 | 13180000.00 | 6590000.00 | 6590000.00 |
| CL207-C-03 | Abberquill Insurance | Blauw-Zwart FC | 24 | 5790000.00 | 2895000.00 | 2895000.00 |
| CL403-C-03 | Abberquill Insurance | Schwaben FC | 24 | 5120000.00 | 2560000.00 | 2560000.00 |

3 rows.
<!-- /verified-output -->

Step 2 ranks all 67 sponsors three times. It shows any sponsor in the top three on any measure, and the framework sponsor as well.

Emberwyke Travel is first by contracted value and second by the other two. Calderhythe Bank goes from ninth to first. Abberquill Insurance goes from 27th to 24th.

<!-- verified-output:D12-Q04:overkill-step-2 -->
| sponsor_name | contracted_rank | annual_rank | recognised_rank |
| --- | ---: | ---: | ---: |
| Calderhythe Bank | 9 | 1 | 1 |
| Emberwyke Travel | 1 | 2 | 2 |
| Brantholm Energy | 2 | 3 | 3 |
| Ambrosk Energy | 3 | 4 | 4 |
| Abberquill Insurance | 27 | 24 | 24 |

5 rows.
<!-- /verified-output -->

Look at the annual value of Calderhythe Bank in the answer. It is £90,000,000, twice what the bank agreed to pay. Its agreement lasts six months, and a rate for 12 months doubles it. The figure is a fair speed and a false total.

Step 3 adds up the 2026 income of all 67 sponsors and compares it with the reporting view. Both show £740,478,333.34. That is the £70,000,000.00 of the league and the £670,478,333.34 of the clubs from D07-Q03.

<!-- verified-output:D12-Q04:overkill-step-3 -->
| sponsors | total_of_sponsors | control_total | difference |
| ---: | ---: | ---: | ---: |
| 67 | 740478333.34 | 740478333.34 | 0.00 |

1 row.
<!-- /verified-output -->

The answer builds two lists with one row per sponsor, one for the terms and one for the income, and joins them. It finds the agreements for 2026 with two dates: a term touches the year if it starts by 31 December and ends on or after 1 January.

**What it costs:** three more queries and a third CTE. The overlap test is useful when you have no monthly view to lean on.

### Verified results

Both answers return ten rows and five columns in the same sequence, sorted by `recognised_in_2026` with the highest first, then by `sponsor_name`.

Standard:

<!-- verified-output:D12-Q04:standard -->
| sponsor_name | agreements | contracted_value | annual_value | recognised_in_2026 |
| --- | ---: | ---: | ---: | ---: |
| Calderhythe Bank | 1 | 45000000.00 | 90000000.00 | 45000000.00 |
| Emberwyke Travel | 2 | 111600000.00 | 37950000.00 | 37950000.00 |
| Brantholm Energy | 2 | 77190000.00 | 25730000.00 | 25730000.00 |
| Ambrosk Energy | 2 | 69190000.00 | 23063333.33 | 23063333.33 |
| Galtivar Travel | 2 | 45050000.00 | 22950000.00 | 22950000.00 |
| Larkspire Insurance | 1 | 62800000.00 | 20933333.33 | 20933333.34 |
| Dunmarrow Telecom | 2 | 40740000.00 | 20370000.00 | 20370000.00 |
| Hazelmarch Logistics | 2 | 55800000.00 | 18600000.00 | 18600000.00 |
| Ivorstane Logistics | 2 | 50320000.00 | 17246666.67 | 17246666.66 |
| Wexcombevale Furniture | 2 | 30810000.00 | 16520000.00 | 16520000.00 |

10 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D12-Q04:overkill -->
| sponsor_name | agreements | contracted_value | annual_value | recognised_in_2026 |
| --- | ---: | ---: | ---: | ---: |
| Calderhythe Bank | 1 | 45000000.00 | 90000000.00 | 45000000.00 |
| Emberwyke Travel | 2 | 111600000.00 | 37950000.00 | 37950000.00 |
| Brantholm Energy | 2 | 77190000.00 | 25730000.00 | 25730000.00 |
| Ambrosk Energy | 2 | 69190000.00 | 23063333.33 | 23063333.33 |
| Galtivar Travel | 2 | 45050000.00 | 22950000.00 | 22950000.00 |
| Larkspire Insurance | 1 | 62800000.00 | 20933333.33 | 20933333.34 |
| Dunmarrow Telecom | 2 | 40740000.00 | 20370000.00 | 20370000.00 |
| Hazelmarch Logistics | 2 | 55800000.00 | 18600000.00 | 18600000.00 |
| Ivorstane Logistics | 2 | 50320000.00 | 17246666.67 | 17246666.66 |
| Wexcombevale Furniture | 2 | 30810000.00 | 16520000.00 | 16520000.00 |

10 rows.
<!-- /verified-output -->

### What it means

Calderhythe Bank is the highest-value sponsor of 2026, with £45,000,000.00 from one agreement. Emberwyke Travel has more than twice as much under contract, at £111,600,000.00, but £37,950,000.00 of it belongs to 2026.

The Commercial Director now has one sentence that holds up: "by income recognised in 2026". The two names lead to different conversations. The only agreement with Calderhythe Bank ends on 31 December 2026, so it brings no income in 2027 unless a new one is signed.

The ranking covers income, not cash and not goodwill. It leaves out the two future agreements from D12-Q02, because they earn nothing in 2026.

### Could we simplify or skip this?

**You can skip counting days if** every agreement covers whole months. The check constraint `commercial_contract_months_ok` guarantees it: a term must start on the first day of a month and end on the last day of one.

**If that were not true,** an agreement that began on 15 March would count as a full month. Its annual value would then be too low, and nothing would warn you. You would need the number of days, and a decision about how to share out a part month.

You cannot skip the grouping by sponsor. No constraint limits a company to one agreement, and a framework sponsor has several on purpose.

### Try one more thing

Change the sort to `contracted_value desc, sponsor_name`. To verify it, check that Emberwyke Travel is first and Calderhythe Bank is ninth. Istravel Payments and Lumivarra Furniture should now be on the list, and Dunmarrow Telecom and Wexcombevale Furniture should not.

**You can now** rank by one stated definition of value, and explain why another definition gives another order.

## D12-Q05 · Estimate next quarter's sponsorship

### Purpose

**Level:** Advanced · **You need:** recognised and due from Day 11, and `date_trunc` from D12-Q03

> "What sponsorship income can we expect from January to March 2027, for the league and for the clubs? Count only what was signed by 30 November 2026. And tell me what's due to be paid in those months, because I plan the cash." — Head of Treasury

The measure is expected sponsorship income in GBP, month by month, with the payments due in the same month beside it. This is a **forecast**: a projection made on a fixed date from stated assumptions. It is an expectation from signed schedules, not a result.

Keep three things apart. **Expected income** is what the agreements will earn in a month if they run as signed. **Amount due** is what the schedule asks sponsors to pay in that month. Cash received is what reaches the bank, and this forecast does not predict it.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.commercial_contract`, `vl.v_contract_recognition`, `vl.contract_instalment` and `vl.reporting_period`.
- **One row represents** one month and one type of recipient: `club` or `organiser`.
- **Columns to expect:** `income_month`, `period_status`, `recipient_type`, `agreements`, `expected_income`, `amount_due`, `signed_by`, `assumption`.

**The assumptions, agreed before we start:**

- Count only agreements signed on or before 30 November 2026, the date coded `NOV_CLOSE`.
- An agreement that ends is not renewed.
- An agreement that is running continues to its last day, on the signed terms.

The columns `signed_by` and `assumption` carry these in the result, so the assumptions travel with the figures.

**How far it can go:** March 2027. `vl.reporting_period` stops there, so the income view has no later month, although some agreements run on.

### Your turn

Return the expected income and the amount due for each month from January to March 2027, for clubs and for the organiser. Include the status of the month, the signing cut-off and the assumption. Sort by month, then by recipient type.

<details>
<summary>Hint 1</summary>

Income is spread over every month of a term, and payments fall on set days. Can one month have the first and none of the second?

</details>

<details>
<summary>Hint 2</summary>

Make one CTE for the signed agreements. Build two more from it, for income by month and for instalments by month, and add up each one. Then left join the payments to the income.

</details>

**Check yourself:** you should have six rows, and `period_status` should say `future` on all of them. January should be the only month with an amount due.

### Standard solution

```sql
with signed_agreement as (
    select
        contract.contract_id,
        recipient.entity_type as recipient_type,
        report_date.as_of_date as signed_by
    from vl.commercial_contract as contract
    inner join vl.entity as recipient
        on recipient.entity_id = contract.owner_id
    inner join vl.named_date as report_date
        on report_date.date_code = 'NOV_CLOSE'
        and contract.signed_on <= report_date.as_of_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
),
month_income as (
    select
        recognition.period_id,
        signed_agreement.recipient_type,
        signed_agreement.signed_by,
        count(*) as agreements,
        sum(recognition.amount) as expected_income
    from signed_agreement
    inner join vl.v_contract_recognition as recognition
        on recognition.contract_id = signed_agreement.contract_id
    where recognition.period_id between 202701 and 202703
    group by
        recognition.period_id,
        signed_agreement.recipient_type,
        signed_agreement.signed_by
),
month_due as (
    select
        date_trunc('month', instalment.due_date)::date as due_month,
        signed_agreement.recipient_type,
        sum(instalment.amount) as amount_due
    from signed_agreement
    inner join vl.contract_instalment as instalment
        on instalment.contract_id = signed_agreement.contract_id
    where instalment.due_date between date '2027-01-01' and date '2027-03-31'
    group by
        date_trunc('month', instalment.due_date)::date,
        signed_agreement.recipient_type
)
select
    period.period_start as income_month,
    period.period_status,
    month_income.recipient_type,
    month_income.agreements,
    month_income.expected_income,
    coalesce(month_due.amount_due, 0.00) as amount_due,
    month_income.signed_by,
    'No renewals or early endings' as assumption
from month_income
inner join vl.reporting_period as period
    on period.period_id = month_income.period_id
left join month_due
    on month_due.due_month = period.period_start
    and month_due.recipient_type = month_income.recipient_type
order by
    period.period_start,
    month_income.recipient_type;
```

**Know the limit of this answer.** It starts from income. If a month has a payment due but no income for that type of recipient, this query drops the payment, with no error. On 30 November 2026 nothing is dropped. With the cut-off at 28 October 2026 it loses £1,000,000.00 due to the organiser, and the Overkill answer keeps it. The two queries agree on this date, but they are not interchangeable.

- `signed_agreement` applies the cut-off: `signed_on <= as_of_date`, with 30 November itself included.
- `month_income` reads `vl.v_contract_recognition`, which already spreads each agreement over its months. The view includes the months that have not happened yet, and marks them `future`.
- `month_due` adds up the instalments. `date_trunc` turns each due date into the first day of its month, so it can meet the calendar.
- Income and payments are each added up to one row per month and recipient type before the join. An agreement with one payment and three months of income cannot repeat anything.
- The left join keeps a month with income and no payment, and `coalesce` shows 0.00.
- `'No renewals or early endings' as assumption` writes the same words on every row.

**A common mistake:** taking the last month and multiplying by three. December 2026 has £67,286,249.97 of sponsorship income, so that gives £201,858,749.91. The signed agreements give £117,022,499.99. The 64 agreements that end on 31 December are still inside the first figure. The method feels careful, because it starts from a real figure. To catch it, count the agreements in both quarters:

```sql
select
    date_trunc('quarter', period.period_start)::date as quarter_start,
    period.period_status,
    count(distinct recognition.contract_id) as agreements,
    sum(recognition.amount) as sponsorship_income
from vl.v_contract_recognition as recognition
inner join vl.reporting_period as period
    on period.period_id = recognition.period_id
where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and period.period_start between date '2026-10-01' and date '2027-03-31'
group by
    date_trunc('quarter', period.period_start)::date,
    period.period_status
order by quarter_start;
```

The number of agreements falls from 125 to 62, so December is not a safe guide to January.

### Overkill solution

```sql
-- Step 1: how does next quarter compare with this one?
select
    date_trunc('quarter', period.period_start)::date as quarter_start,
    period.period_status,
    count(distinct recognition.contract_id) as agreements,
    sum(recognition.amount) as sponsorship_income
from vl.v_contract_recognition as recognition
inner join vl.reporting_period as period
    on period.period_id = recognition.period_id
where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and period.period_start between date '2026-10-01' and date '2027-03-31'
group by
    date_trunc('quarter', period.period_start)::date,
    period.period_status
order by quarter_start;

-- Step 2: which payments due next quarter belong to an agreement that has ended?
select
    contract.contract_ref,
    contract.end_date,
    instalment.invoice_ref,
    instalment.due_date,
    instalment.amount
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and instalment.due_date between date '2027-01-01' and date '2027-03-31'
    and contract.end_date < date '2027-01-01'
order by
    instalment.due_date,
    instalment.invoice_ref;

-- Step 3: how punctual were the payments due in 2026, as known on the report date?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
banked as (
    select
        receipt.instalment_id,
        sum(receipt.amount) as amount_received,
        max(receipt.received_on) as last_received_on
    from vl.receipt as receipt
    cross join report_date
    where receipt.received_on <= report_date.as_of_date
    group by receipt.instalment_id
)
select
    count(*) as instalments_due,
    count(*) filter (
        where banked.amount_received = instalment.amount
            and banked.last_received_on <= instalment.due_date
    ) as paid_by_due_date,
    count(*) filter (
        where banked.amount_received = instalment.amount
            and banked.last_received_on > instalment.due_date
    ) as paid_late,
    count(*) filter (
        where coalesce(banked.amount_received, 0.00) < instalment.amount
    ) as not_fully_paid,
    sum(instalment.amount - coalesce(banked.amount_received, 0.00)) as amount_overdue,
    round(
        avg(banked.last_received_on - instalment.due_date) filter (
            where banked.amount_received = instalment.amount
                and banked.last_received_on > instalment.due_date
        ), 1
    ) as average_days_late
from vl.contract_instalment as instalment
cross join report_date
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
left join banked
    on banked.instalment_id = instalment.instalment_id
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and instalment.due_date between date '2026-01-01' and report_date.as_of_date;

-- Answer: the same forecast, working out each month from the signed terms
with signed_agreement as (
    select
        contract.contract_id,
        contract.start_date,
        contract.end_date,
        contract.total_value,
        recipient.entity_type as recipient_type,
        report_date.as_of_date as signed_by,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
    inner join vl.entity as recipient
        on recipient.entity_id = contract.owner_id
    inner join vl.named_date as report_date
        on report_date.date_code = 'NOV_CLOSE'
        and contract.signed_on <= report_date.as_of_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
),
agreement_month as (
    select
        period.period_start,
        signed_agreement.recipient_type,
        signed_agreement.signed_by,
        signed_agreement.total_value,
        signed_agreement.term_months,
        12 * (extract(year from period.period_start) - extract(year from signed_agreement.start_date))
            + extract(month from period.period_start)
            - extract(month from signed_agreement.start_date)
            + 1 as month_no
    from signed_agreement
    inner join vl.reporting_period as period
        on period.period_start between signed_agreement.start_date and signed_agreement.end_date
    where period.period_start between date '2027-01-01' and date '2027-03-31'
),
forecast_line as (
    select
        agreement_month.period_start,
        agreement_month.recipient_type,
        agreement_month.signed_by,
        'income' as line_type,
        round(agreement_month.total_value * agreement_month.month_no / agreement_month.term_months, 2)
            - round(agreement_month.total_value * (agreement_month.month_no - 1) / agreement_month.term_months, 2) as amount
    from agreement_month
    union all
    select
        date_trunc('month', instalment.due_date)::date as period_start,
        signed_agreement.recipient_type,
        signed_agreement.signed_by,
        'due' as line_type,
        instalment.amount
    from signed_agreement
    inner join vl.contract_instalment as instalment
        on instalment.contract_id = signed_agreement.contract_id
    where instalment.due_date between date '2027-01-01' and date '2027-03-31'
)
select
    forecast_line.period_start as income_month,
    period.period_status,
    forecast_line.recipient_type,
    count(*) filter (where forecast_line.line_type = 'income') as agreements,
    sum(forecast_line.amount) filter (where forecast_line.line_type = 'income') as expected_income,
    coalesce(sum(forecast_line.amount) filter (where forecast_line.line_type = 'due'), 0.00) as amount_due,
    forecast_line.signed_by,
    'No renewals or early endings' as assumption
from forecast_line
inner join vl.reporting_period as period
    on period.period_start = forecast_line.period_start
group by
    forecast_line.period_start,
    period.period_status,
    forecast_line.recipient_type,
    forecast_line.signed_by
order by
    forecast_line.period_start,
    forecast_line.recipient_type;
```

Step 1 is the check from the last section. The October quarter has 125 agreements and £202,412,083.34. The January quarter has 62 agreements and £117,022,499.99, which is 42% less. Of the 125, 65 have ended by 31 December and two new ones begin. The database holds the October quarter as closed. On 30 November, its December income was still an expectation too.

<!-- verified-output:D12-Q05:overkill-step-1 -->
| quarter_start | period_status | agreements | sponsorship_income |
| --- | --- | ---: | ---: |
| 2026-10-01 | closed | 125 | 202412083.34 |
| 2027-01-01 | future | 62 | 117022499.99 |

2 rows.
<!-- /verified-output -->

Step 2 finds a payment that falls due after its agreement has ended. Haldercroft Tyres' agreement with the league, `VL-C-0009`, ends in December 2026, and its last instalment of £1,000,000.00 is due on 15 January 2027. It is part of the organiser's £3,000,000.00 in `amount_due`, but it brings no income in 2027.

<!-- verified-output:D12-Q05:overkill-step-2 -->
| contract_ref | end_date | invoice_ref | due_date | amount |
| --- | --- | --- | --- | ---: |
| VL-C-0009 | 2026-12-31 | INV-VL-C-0009-04 | 2027-01-15 | 1000000.00 |

1 row.
<!-- /verified-output -->

Step 3 looks at how sponsors have paid so far, using only what was known on 30 November 2026. Of 429 instalments due in 2026, 19 were fully paid by the due date. Another 396 were fully paid but late, and those were 14.4 days late on average. The last 14 were not fully paid, and £14,499,666.67 was overdue.

<!-- verified-output:D12-Q05:overkill-step-3 -->
| instalments_due | paid_by_due_date | paid_late | not_fully_paid | amount_overdue | average_days_late |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 429 | 19 | 396 | 14 | 14499666.67 | 14.4 |

1 row.
<!-- /verified-output -->

The answer does not use the recognition view. It works out each month from the signed terms, with the rounding rule in the [financial model](../FINANCIAL_MODEL.md#rounding-and-signs). Then it stacks income and payments with `union all`, and splits them again with `filter`. A payment therefore keeps its row even when no income stands beside it, which the Standard answer cannot promise.

**What it costs:** three more queries, and a rounding rule copied by hand. If the rule changed, this copy would be wrong. I would keep the view for the figure, and Steps 1 and 3 for the conversation about it.

### Verified results

For the 30 November cut-off, both answers return the same six rows and eight columns in the same sequence, sorted by `income_month`, then by `recipient_type`.

Standard:

<!-- verified-output:D12-Q05:standard -->
| income_month | period_status | recipient_type | agreements | expected_income | amount_due | signed_by | assumption |
| --- | --- | --- | ---: | ---: | ---: | --- | --- |
| 2027-01-01 | future | club | 61 | 38340833.30 | 115172500.00 | 2026-11-30 | No renewals or early endings |
| 2027-01-01 | future | organiser | 1 | 666666.67 | 3000000.00 | 2026-11-30 | No renewals or early endings |
| 2027-02-01 | future | club | 61 | 38340833.35 | 0.00 | 2026-11-30 | No renewals or early endings |
| 2027-02-01 | future | organiser | 1 | 666666.66 | 0.00 | 2026-11-30 | No renewals or early endings |
| 2027-03-01 | future | club | 61 | 38340833.34 | 0.00 | 2026-11-30 | No renewals or early endings |
| 2027-03-01 | future | organiser | 1 | 666666.67 | 0.00 | 2026-11-30 | No renewals or early endings |

6 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D12-Q05:overkill -->
| income_month | period_status | recipient_type | agreements | expected_income | amount_due | signed_by | assumption |
| --- | --- | --- | ---: | ---: | ---: | --- | --- |
| 2027-01-01 | future | club | 61 | 38340833.30 | 115172500.00 | 2026-11-30 | No renewals or early endings |
| 2027-01-01 | future | organiser | 1 | 666666.67 | 3000000.00 | 2026-11-30 | No renewals or early endings |
| 2027-02-01 | future | club | 61 | 38340833.35 | 0.00 | 2026-11-30 | No renewals or early endings |
| 2027-02-01 | future | organiser | 1 | 666666.66 | 0.00 | 2026-11-30 | No renewals or early endings |
| 2027-03-01 | future | club | 61 | 38340833.34 | 0.00 | 2026-11-30 | No renewals or early endings |
| 2027-03-01 | future | organiser | 1 | 666666.67 | 0.00 | 2026-11-30 | No renewals or early endings |

6 rows.
<!-- /verified-output -->

### What it means

Start with the two January rows. The clubs have £38,340,833.30 of expected income, and £115,172,500.00 falls due to them. The organiser has £666,666.67 of expected income, and £3,000,000.00 falls due. In February and March the income continues, and no payment is due.

So the Head of Treasury should not spread the payments evenly over the quarter: every one falls due in January. That is a date on a schedule, not a date in the bank. Of the 415 instalments in Step 3 that were fully paid, 396 were late. The income is not a ceiling either, because an agreement signed after 30 November could add to it.

**What could make the cash received differ from the amount due:**

- **Late payment.** The late payers in Step 3 took 14.4 extra days on average. The last January payments fall due on 28 January, so a delay like that would put them in February.
- **Part payment or none.** Fourteen instalments due in 2026 were still short on 30 November. Any of that money received next quarter would be on top of the amount due shown here.
- **New or renewed agreements.** They could bring payments that no signed schedule shows.
- **An agreement that ends early or is renegotiated.** The schedule would change with it.

### Could we simplify or skip this?

**You can skip a rule for months that have a payment but no income if** each month and recipient type has an agreement earning income. For the 30 November cut-off it does: the result has all six rows, and `agreements` is above zero on each.

No constraint guarantees that. **If it were not true,** the Standard answer would lose the payment, as the note under its SQL says. The total due would be too low, with no error.

Overkill keeps such a payment, because it stacks the two lists. Use that shape if the cut-off can change, or if the payments must be complete.

### Try one more thing

See that gap for yourself. Change the code to `'GROUP_END'` in the Standard answer and in the last Overkill query. Now only agreements signed by 28 October 2026 count. `VL-C-0015` was signed later, so the organiser has no income next quarter.

To verify it, check that Standard returns three rows and Overkill returns four. The extra row is the organiser's January: £1,000,000.00 due from `VL-C-0009`, 0 agreements, and NULL in `expected_income`. Here Overkill is right about the payments, and Standard is incomplete.

**You can now** build a forecast from signed schedules, state its assumptions in the result, and say why cash received may differ from the amount due.

## Reflection

Today one register gave different answers on different dates. The habit I am keeping is to write down the date, and whether it is included, before I write the filter. Then I check that active, expired and future add up to the whole list.

Before you close DBeaver, explain to someone, or write down, why `CL201-C-04` is active with 0 days left. Then explain why January has about three times as much falling due as it earns.

**Optional next action:** run Step 1 of D12-Q02 with the code `'SETTLEMENT'`. One agreement moves from active to expired, so the groups become 124, 28 and 2. They still add up to 154.

## Next: Day 13

Next I turn to matchday contribution: what a match brings in and what it costs to stage. Ticket receipts come first, less refunds, and then the costs that belong to the same match. Both sides have several rows for each match. So I will add up each one before I join them, as I did with income and payments today. Nothing needs resetting before you start.
