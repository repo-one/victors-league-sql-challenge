# Day 11 · Broadcasting distributions

Four broadcasters pay the Victors League for the right to show its matches, and the league passes part of that money on to the clubs. The Head of Media Rights has one question that sounds like four: how much is it all worth, how much have we earned, how much should have been paid, and what is in the bank? Today I keep those amounts apart, find the one instalment that is overdue, and share £40,000,000 among 32 clubs without losing a penny.

[SQL for today](day-11.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

This is the first day of Phase 3, where the exercises move from single questions to the whole competition. The SQL is mostly familiar. What grows is the checking. Each Overkill answer today is compared with a control total, or reached by a second route.

## Objective

By the end of today you can state an amount with its measure and its date, and explain why two correct amounts differ. You can separate a late payment from one that is not yet due. You can also share out a fixed sum so that the parts add up to the exact total.

## One-minute recap

On [Day 10](day-10.md) I put financial and sporting performance side by side. Two ideas from it come back today:

- Bring each source to its own summary first, at the same grain. Only then join the summaries. That is how the performance overview was built.
- `rank` and `dense_rank` give tied rows the same number. For the spare pennies in D11-Q04 I need a different number on every row, so I use `row_number`, from [Day 09](day-09.md).

Two more come from [Day 07](day-07.md):

- Contracted value, recognised income and cash received are three different measures. In D07-Q01 they gave three different totals for the same four agreements.
- A fan-out is a join that repeats rows because the other side has many matches. The totals grow, and there is no error.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-11.sql](day-11.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.contract_instalment
where contract_id = 1
order by instalment_no;
```

You should see three instalments of £32,000,000 for one agreement. Each has an `issued_on` date, when the invoice went out, and a `due_date`, when the money should arrive. Nothing here says whether it did. That is in `vl.receipt`.

Every amount today needs a measure and a date. The [financial model](../FINANCIAL_MODEL.md#recognised-due-and-cash) defines four measures:

| Measure | Question it answers | Date that matters |
| --- | --- | --- |
| Contracted | What is the agreement worth? | Whole term |
| Recognised | What has been earned by now? | The month covered |
| Due | What should have been paid by now? | `contract_instalment.due_date` |
| Received | What has arrived? | `receipt.received_on` |

"Now" is the **cut-off**: the last day that counts in a report. Unless I say otherwise, it is 28 December 2026, stored in `vl.named_date` as `SETTLEMENT`.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

| Exercise | Jump to an answer |
| --- | --- |
| [D11-Q01 · Inspect the broadcast agreements](#d11-q01--inspect-the-broadcast-agreements) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D11-Q02 · Total broadcast income by agreement](#d11-q02--total-broadcast-income-by-agreement) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D11-Q03 · Separate late payments from those not yet due](#d11-q03--separate-late-payments-from-those-not-yet-due) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D11-Q04 · Share out the broadcast distribution](#d11-q04--share-out-the-broadcast-distribution) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D11-Q05 · Reconcile contracted, due, recognised and received](#d11-q05--reconcile-contracted-due-recognised-and-received) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D11-Q01 · Inspect the broadcast agreements

### Purpose

**Level:** Advanced · **You need:** the inner join from D06-Q02, and a look-up on `vl.named_date` from Day 04

> "Before the review, list every broadcast agreement we had signed by 28 December 2026. I need who pays, who owns the rights, the dates, the number of months and the value." — Head of Media Rights

The measure is contracted value in GBP, over the whole term of each agreement. An analyst reads the agreements first, because the dates and the number of months explain most of the gaps that come later.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.commercial_contract`, `vl.business_partner` and `vl.entity`.
- **One row represents** one broadcast agreement.
- **Columns to expect:** `contract_ref`, `broadcaster`, `rights_owner`, `signed_on`, `start_date`, `end_date`, `term_months`, `contracted_value`.

### Your turn

Return the agreements in the category `broadcast_rights` that were signed by the `SETTLEMENT` date. Show the names of both parties and the number of months covered. Sort by `contract_ref`.

<details>
<summary>Hint 1</summary>

An agreement holds two ID numbers, one for each party. Which table turns each number into a name?

</details>

<details>
<summary>Hint 2</summary>

Join `vl.business_partner` on `partner_id`, and `vl.entity` on `owner_id`. For the months, turn each date into a count: year × 12 + month. Then subtract, and think about whether the last month is included.

</details>

**Check yourself:** you should have four rows, all with the same rights owner. Three agreements run for 6 months and one for 24.

### Standard solution

```sql
select
    contract.contract_ref,
    partner.partner_name as broadcaster,
    rights_owner.entity_name as rights_owner,
    contract.signed_on,
    contract.start_date,
    contract.end_date,
    (
        extract(year from contract.end_date) * 12 + extract(month from contract.end_date)
        - extract(year from contract.start_date) * 12 - extract(month from contract.start_date)
        + 1
    )::integer as term_months,
    contract.total_value as contracted_value
from vl.commercial_contract as contract
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
inner join vl.entity as rights_owner
    on rights_owner.entity_id = contract.owner_id
where contract.category_code = 'broadcast_rights'
    and contract.signed_on <= (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    )
order by contract.contract_ref;
```

- `inner join vl.business_partner` gives the name of the company that pays.
- `inner join vl.entity` gives the owner of the rights. `vl.entity` lists everyone who can own money: the organiser and the 32 clubs.
- `extract(year from ...)` takes one part out of a date. Year × 12 + month turns a date into a running count of months, so two dates in different years can be subtracted.
- `+ 1` includes the last month. July to December is a gap of five, and a term of six.
- `::integer` shows the result as a whole number.
- `signed_on <= (...)` puts a date on the measure: this is what had been signed by the cut-off.

**A common mistake:** leaving out the `+ 1`. The result still looks like a number of months, and no error tells you that it is one short. To catch it, run the calculation beside its dates and count one agreement by hand:

```sql
select
    contract_ref,
    start_date,
    end_date,
    extract(year from end_date) * 12 + extract(month from end_date)
        - extract(year from start_date) * 12 - extract(month from start_date) as months_between
from vl.commercial_contract
where category_code = 'broadcast_rights'
order by contract_ref;
```

This version shows 5, 23, 5 and 5. July, August, September, October, November and December make six.

### Overkill solution

```sql
-- Step 1: how many agreements are there, and what are they worth, before any join?
select
    count(*) as agreements,
    sum(contract.total_value) as contracted_value
from vl.commercial_contract as contract
where contract.category_code = 'broadcast_rights';

-- Step 2: do the two joins lose or repeat an agreement?
select
    count(*) as rows_after_joins,
    count(distinct contract.contract_id) as different_agreements,
    count(distinct contract.owner_id) as different_owners,
    sum(contract.total_value) as contracted_value
from vl.commercial_contract as contract
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
inner join vl.entity as rights_owner
    on rights_owner.entity_id = contract.owner_id
where contract.category_code = 'broadcast_rights';

-- Step 3: does every broadcaster have an agreement, and of which kind?
select
    partner.partner_name,
    count(contract.contract_id) as agreements,
    count(*) filter (where contract.category_code = 'broadcast_rights') as broadcast_agreements
from vl.business_partner as partner
left join vl.commercial_contract as contract
    on contract.partner_id = partner.partner_id
where partner.partner_type = 'broadcaster'
group by
    partner.partner_id,
    partner.partner_name
order by partner.partner_id;

-- Answer: the same register, with the months listed and then counted
with agreement_month as (
    select
        contract.contract_id,
        calendar.month_start
    from vl.commercial_contract as contract
    cross join generate_series(contract.start_date, contract.end_date, interval '1 month')
        as calendar (month_start)
    where contract.category_code = 'broadcast_rights'
),
term as (
    select
        agreement_month.contract_id,
        count(*) as term_months
    from agreement_month
    group by agreement_month.contract_id
)
select
    contract.contract_ref,
    partner.partner_name as broadcaster,
    rights_owner.entity_name as rights_owner,
    contract.signed_on,
    contract.start_date,
    contract.end_date,
    term.term_months,
    contract.total_value as contracted_value
from vl.commercial_contract as contract
inner join term
    on term.contract_id = contract.contract_id
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
inner join vl.entity as rights_owner
    on rights_owner.entity_id = contract.owner_id
where contract.signed_on <= (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'SETTLEMENT'
)
order by contract.contract_ref;
```

Step 1 sets the control total before any join: four agreements, worth £360,000,000 together.

<!-- verified-output:D11-Q01:overkill-step-1 -->
| agreements | contracted_value |
| ---: | ---: |
| 4 | 360000000.00 |

1 row.
<!-- /verified-output -->

Step 2 counts again after both joins. There are still four rows, four different agreements and £360,000,000. `different_owners` is 1, so one party owns all the rights.

<!-- verified-output:D11-Q01:overkill-step-2 -->
| rows_after_joins | different_agreements | different_owners | contracted_value |
| ---: | ---: | ---: | ---: |
| 4 | 4 | 1 | 360000000.00 |

1 row.
<!-- /verified-output -->

Step 3 looks from the other side. It starts from the companies marked `broadcaster` and keeps any that has no agreement. All four have exactly one, and it is for broadcast rights.

<!-- verified-output:D11-Q01:overkill-step-3 -->
| partner_name | agreements | broadcast_agreements |
| --- | ---: | ---: |
| Tessaly Broadcast Group | 1 | 1 |
| Ostravale World Media | 1 | 1 |
| Quickreel Highlights | 1 | 1 |
| Murmurwave Audio | 1 | 1 |

4 rows.
<!-- /verified-output -->

The answer counts the months instead of calculating them. `generate_series` returns a list of values from a start to an end, here the first day of each month. The `agreement_month` step has one row for each agreement and month, and `term` counts them. No `+ 1` is needed, because July is simply the first row in the list.

**What it costs:** three more queries, and a function that a colleague may need to look up. Listing the months is worth it when a term looks wrong and you want to see which months were counted.

### Verified results

Both answers return four rows and eight columns, sorted by `contract_ref`.

Standard:

<!-- verified-output:D11-Q01:standard -->
| contract_ref | broadcaster | rights_owner | signed_on | start_date | end_date | term_months | contracted_value |
| --- | --- | --- | --- | --- | --- | ---: | ---: |
| VL-C-0001 | Tessaly Broadcast Group | Victors League Organisation | 2026-03-16 | 2026-07-01 | 2026-12-31 | 6 | 96000000.00 |
| VL-C-0002 | Ostravale World Media | Victors League Organisation | 2026-02-20 | 2026-07-01 | 2028-06-30 | 24 | 240000000.00 |
| VL-C-0003 | Quickreel Highlights | Victors League Organisation | 2026-04-08 | 2026-07-01 | 2026-12-31 | 6 | 18000000.00 |
| VL-C-0004 | Murmurwave Audio | Victors League Organisation | 2026-05-11 | 2026-07-01 | 2026-12-31 | 6 | 6000000.00 |

4 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D11-Q01:overkill -->
| contract_ref | broadcaster | rights_owner | signed_on | start_date | end_date | term_months | contracted_value |
| --- | --- | --- | --- | --- | --- | ---: | ---: |
| VL-C-0001 | Tessaly Broadcast Group | Victors League Organisation | 2026-03-16 | 2026-07-01 | 2026-12-31 | 6 | 96000000.00 |
| VL-C-0002 | Ostravale World Media | Victors League Organisation | 2026-02-20 | 2026-07-01 | 2028-06-30 | 24 | 240000000.00 |
| VL-C-0003 | Quickreel Highlights | Victors League Organisation | 2026-04-08 | 2026-07-01 | 2026-12-31 | 6 | 18000000.00 |
| VL-C-0004 | Murmurwave Audio | Victors League Organisation | 2026-05-11 | 2026-07-01 | 2026-12-31 | 6 | 6000000.00 |

4 rows.
<!-- /verified-output -->

### What it means

The Victors League Organisation owns all four sets of rights. `VL-C-0002` with Ostravale World Media is the odd one out: £240,000,000 over 24 months, to 30 June 2028. The other three end on 31 December 2026.

So two-thirds of the £360,000,000 sits in one agreement, and most of its term is still to come. The Head of Media Rights can also see which three need a renewal or a replacement, if the league wants that income next year.

Contracted value covers a whole term. It is not a measure of income or of cash, even where the amounts match. Of the £240,000,000 for `VL-C-0002`, only six months out of 24 fall in 2026.

### Could we simplify or skip this?

**You can skip the days, and count only years and months, if** every agreement covers whole months. The check constraint `commercial_contract_months_ok` guarantees it: each agreement starts on the first day of a month and ends on the last day of one.

**If that were not true,** the count could be a month too high. An agreement from 15 July to 14 January lasts six months, and this calculation would say seven. Nothing would warn you. Read the constraint before you reuse the calculation on another table.

### Try one more thing

Change the category to `'title_sponsorship'`. To verify it, check that you have one row: `VL-C-0005`, with Calderhythe Bank, for six months and £45,000,000.

**You can now** list an agreement with its parties and its term, and explain why a gap of five months is a term of six.

## D11-Q02 · Total broadcast income by agreement

### Purpose

**Level:** Advanced · **You need:** CTEs, and the fan-out from D07-Q03

> "For each broadcast agreement, show what we had earned by 28 December 2026. Put the cash we had received by the same date beside it." — Financial Controller

There are two measures, both in GBP and both at the cut-off of 28 December 2026: recognised income and cash received. An analyst shows them side by side to see where the cash received is less than the income earned.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_contract_recognition`, `vl.receipt`, `vl.contract_instalment` and `vl.commercial_contract`.
- **One row represents** one broadcast agreement in the answer. In the recognition view, a row is one agreement in one month. In `vl.receipt`, it is one amount that reached the bank.
- **Columns to expect:** `contract_ref`, `months_recognised`, `recognised_income`, `receipt_count`, `cash_received`.

**A decision before we start:** a month counts as recognised when its `close_date` is on or before the cut-off. December 2026 closed early, on 28 December, and the model counts the full month.

### Your turn

Return one row for each broadcast agreement, with the number of months recognised, the income, the number of receipts and the cash. Use the `SETTLEMENT` date for both. Sort by `contract_ref`.

<details>
<summary>Hint 1</summary>

For one agreement, how many rows are there in the recognition view, and how many receipts? What happens if every row on one side meets every row on the other?

</details>

<details>
<summary>Hint 2</summary>

Write two CTEs, each with one row per `contract_id`. A receipt does not hold the agreement's ID, so reach it through `vl.contract_instalment`. Then left join both to the agreements.

</details>

**Check yourself:** you should have four rows, each with six months. `VL-C-0001` has four receipts, and the others have two each.

### Standard solution

```sql
with recognised as (
    select
        contract_id,
        count(*) as months_recognised,
        sum(amount) as recognised_income
    from vl.v_contract_recognition
    where close_date <= (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    )
    group by contract_id
),
received as (
    select
        instalment.contract_id,
        count(*) as receipt_count,
        sum(receipt.amount) as cash_received
    from vl.receipt as receipt
    inner join vl.contract_instalment as instalment
        on instalment.instalment_id = receipt.instalment_id
    where receipt.received_on <= (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    )
    group by instalment.contract_id
)
select
    contract.contract_ref,
    coalesce(recognised.months_recognised, 0) as months_recognised,
    coalesce(recognised.recognised_income, 0.00) as recognised_income,
    coalesce(received.receipt_count, 0) as receipt_count,
    coalesce(received.cash_received, 0.00) as cash_received
from vl.commercial_contract as contract
left join recognised
    on recognised.contract_id = contract.contract_id
left join received
    on received.contract_id = contract.contract_id
where contract.category_code = 'broadcast_rights'
order by contract.contract_ref;
```

- `recognised` adds up the months of each agreement, up to the cut-off. It has at most one row for each agreement.
- `received` does the same for cash. Each receipt has one instalment at most, and each instalment has one agreement, so this join cannot repeat a receipt.
- Neither CTE looks at the category, so both also hold agreements that have nothing to do with broadcasting. The last `where` picks out the four.
- `left join` keeps an agreement that has earned nothing, or has no cash yet. `coalesce` shows those as zero.
- The two cut-offs use the same named date. Comparing income at one date with cash at another could add a gap that comes only from the two dates.

**A common mistake:** joining the two lists first and adding up afterwards. This is the inflated version. Run it once, and then leave it alone:

```sql
select
    contract.contract_ref,
    sum(recognition.amount) as inflated_income,
    sum(receipt.amount) as inflated_cash
from vl.commercial_contract as contract
inner join vl.v_contract_recognition as recognition
    on recognition.contract_id = contract.contract_id
    and recognition.period_status = 'closed'
inner join vl.contract_instalment as instalment
    on instalment.contract_id = contract.contract_id
inner join vl.receipt as receipt
    on receipt.instalment_id = instalment.instalment_id
where contract.category_code = 'broadcast_rights'
group by contract.contract_ref
order by contract.contract_ref;
```

There is no error, and there are still four rows. But `VL-C-0001` now shows £384,000,000 of income instead of £96,000,000. Each month was counted once for each of the agreement's four receipts. Its cash shows £540,000,000 instead of £90,000,000, because each receipt was counted once for each of six months.

To catch it, compare each figure with the contracted value from D11-Q01: this agreement is worth £96,000,000 in all. That test misses one figure. The inflated income for `VL-C-0002` is £120,000,000, twice the true amount but still below its contracted £240,000,000. Step 1 below counts rows instead, and shows the problem in all four agreements.

### Overkill solution

```sql
-- Step 1: how many rows does each source hold, and how many would a direct join make?
select
    contract.contract_ref,
    count(distinct recognition.period_id) as recognition_rows,
    count(distinct receipt.receipt_id) as receipt_rows,
    count(*) as rows_if_joined
from vl.commercial_contract as contract
inner join vl.v_contract_recognition as recognition
    on recognition.contract_id = contract.contract_id
    and recognition.close_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
inner join vl.contract_instalment as instalment
    on instalment.contract_id = contract.contract_id
inner join vl.receipt as receipt
    on receipt.instalment_id = instalment.instalment_id
    and receipt.received_on <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
where contract.category_code = 'broadcast_rights'
group by
    contract.contract_id,
    contract.contract_ref
order by contract.contract_ref;

-- Step 2: what totals should the two columns reach, by routes that skip my joins?
select
    (
        select sum(income.amount)
        from vl.v_income_recognised as income
        where income.owner_id = 1
            and income.category_code = 'broadcast_rights'
            and income.recognised_on <= (
                select named_date.as_of_date
                from vl.named_date as named_date
                where named_date.date_code = 'SETTLEMENT'
            )
    ) as recognised_control,
    (
        select sum(receipt.amount)
        from vl.receipt as receipt
        inner join vl.business_partner as partner
            on partner.partner_id = receipt.partner_id
        where partner.partner_type = 'broadcaster'
            and receipt.received_on <= (
                select named_date.as_of_date
                from vl.named_date as named_date
                where named_date.date_code = 'SETTLEMENT'
            )
    ) as received_control;

-- Answer: the same figures, looked up one agreement at a time
select
    contract.contract_ref,
    (
        select count(*)
        from vl.v_contract_recognition as recognition
        where recognition.contract_id = contract.contract_id
            and recognition.close_date <= cut_off.as_of_date
    ) as months_recognised,
    (
        select coalesce(sum(recognition.amount), 0.00)
        from vl.v_contract_recognition as recognition
        where recognition.contract_id = contract.contract_id
            and recognition.close_date <= cut_off.as_of_date
    ) as recognised_income,
    (
        select count(*)
        from vl.receipt as receipt
        inner join vl.contract_instalment as instalment
            on instalment.instalment_id = receipt.instalment_id
        where instalment.contract_id = contract.contract_id
            and receipt.received_on <= cut_off.as_of_date
    ) as receipt_count,
    (
        select coalesce(sum(receipt.amount), 0.00)
        from vl.receipt as receipt
        inner join vl.contract_instalment as instalment
            on instalment.instalment_id = receipt.instalment_id
        where instalment.contract_id = contract.contract_id
            and receipt.received_on <= cut_off.as_of_date
    ) as cash_received
from vl.commercial_contract as contract
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
where contract.category_code = 'broadcast_rights'
order by contract.contract_ref;
```

Step 1 shows the cause without adding up any money. It counts the rows on each side and the rows after a direct join. For `VL-C-0001`, that is 6 × 4 = 24. For the others, it is 6 × 2 = 12.

<!-- verified-output:D11-Q02:overkill-step-1 -->
| contract_ref | recognition_rows | receipt_rows | rows_if_joined |
| --- | ---: | ---: | ---: |
| VL-C-0001 | 6 | 4 | 24 |
| VL-C-0002 | 6 | 2 | 12 |
| VL-C-0003 | 6 | 2 | 12 |
| VL-C-0004 | 6 | 2 | 12 |

4 rows.
<!-- /verified-output -->

Step 2 finds the two totals another way. Cash comes from every receipt whose payer is a broadcaster, so the instalments are not used at all. Income comes from the reporting view, `vl.v_income_recognised`. That view takes its agreement income from `vl.v_contract_recognition`, so it tests my filters and my grouping, not the monthly amounts.

Add up your own two columns and compare: £180,000,000 and £172,000,000.

<!-- verified-output:D11-Q02:overkill-step-2 -->
| recognised_control | received_control |
| ---: | ---: |
| 180000000.00 | 172000000.00 |

1 row.
<!-- /verified-output -->

The second route for cash matters because `instalment_id` can be NULL in `vl.receipt`. Such a receipt is a payment on account, which is cash not yet matched to an instalment. My `received` CTE would leave it out, and the control would show the gap. For the broadcasters there is no gap: both routes give £172,000,000.

The answer looks up each figure for one agreement at a time. Nothing is joined to the agreement except a single date, so there is nothing to repeat.

**What it costs:** two more queries, and an answer that repeats itself. Each source is read twice for every agreement, once to count and once to add up. With four agreements that is fine. For a long list, I would keep the CTEs.

### Verified results

Both answers return four rows and five columns, sorted by `contract_ref`.

Standard:

<!-- verified-output:D11-Q02:standard -->
| contract_ref | months_recognised | recognised_income | receipt_count | cash_received |
| --- | ---: | ---: | ---: | ---: |
| VL-C-0001 | 6 | 96000000.00 | 4 | 90000000.00 |
| VL-C-0002 | 6 | 60000000.00 | 2 | 60000000.00 |
| VL-C-0003 | 6 | 18000000.00 | 2 | 18000000.00 |
| VL-C-0004 | 6 | 6000000.00 | 2 | 4000000.00 |

4 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D11-Q02:overkill -->
| contract_ref | months_recognised | recognised_income | receipt_count | cash_received |
| --- | ---: | ---: | ---: | ---: |
| VL-C-0001 | 6 | 96000000.00 | 4 | 90000000.00 |
| VL-C-0002 | 6 | 60000000.00 | 2 | 60000000.00 |
| VL-C-0003 | 6 | 18000000.00 | 2 | 18000000.00 |
| VL-C-0004 | 6 | 6000000.00 | 2 | 4000000.00 |

4 rows.
<!-- /verified-output -->

### What it means

By 28 December 2026 the league had earned £96,000,000 from `VL-C-0001` and received £90,000,000. For `VL-C-0004` it had earned £6,000,000 and received £4,000,000. For the other two, income and cash match.

The controller has two agreements to ask about, and a total gap of £8,000,000. This table does not say whether anyone is late. A gap can also mean that the invoice is not due yet, which is the next exercise.

### Could we simplify or skip this?

**You can skip the join to `vl.contract_instalment`, and total the receipts by `partner_id`, if** each broadcaster has one agreement and pays only for that. That is true today, and it gives the same four cash figures. Step 3 of D11-Q01 shows the one agreement each.

**If that were not true,** a broadcaster with two agreements would have its cash counted in full against both. No constraint limits a partner to one agreement, so one new signing could break the shortcut. I keep the join.

### Try one more thing

Move the report to the end of November, by changing `'SETTLEMENT'` to `'NOV_CLOSE'` in both places. To verify it, check that every agreement shows five months. `VL-C-0001` should show £80,000,000 of income, three receipts and £64,000,000 of cash.

**You can now** put income and cash side by side, and show with a row count why each must be added up before the join.

## D11-Q03 · Separate late payments from those not yet due

### Purpose

**Level:** Advanced · **You need:** the left join from D06-Q03, and `case` from Day 05

> "Which broadcast instalments still had money outstanding on 28 December 2026? Mark the ones that are late, because I don't want to chase anyone who isn't." — Credit Control Manager

The measure is the outstanding amount of each instalment in GBP: the scheduled amount less the cash received by the cut-off. An analyst splits it in two, because each part needs a different action:

- **Overdue** means that some or all of it is unpaid, and the due date has arrived.
- **Open** means that some or all of it is unpaid, and the due date has not arrived.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.contract_instalment`, `vl.receipt` and `vl.commercial_contract`.
- **One row represents** one instalment with something still to pay.
- **Columns to expect:** `invoice_ref`, `issued_on`, `due_date`, `instalment_amount`, `received_to_date`, `outstanding`, `payment_status`.

### Your turn

Return every broadcast instalment that was not fully paid on the `SETTLEMENT` date. Show what was received and what is outstanding, and mark each one `overdue` or `open`. Sort by due date, then by invoice reference.

<details>
<summary>Hint 1</summary>

Can an instalment have a receipt and still not be fully paid? Can it have more than one receipt?

</details>

<details>
<summary>Hint 2</summary>

Add up the receipts in a CTE, with one row for each `instalment_id`. Left join it to the instalments, and keep the rows where the amount is greater than the cash. A `case` on `due_date` gives the status.

</details>

**Check yourself:** you should have eight rows. Only one is overdue, and part of it has been paid.

### Standard solution

```sql
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'SETTLEMENT'
),
received as (
    select
        receipt.instalment_id,
        sum(receipt.amount) as received_to_date
    from vl.receipt as receipt
    cross join cut_off
    where receipt.received_on <= cut_off.as_of_date
    group by receipt.instalment_id
)
select
    instalment.invoice_ref,
    instalment.issued_on,
    instalment.due_date,
    instalment.amount as instalment_amount,
    coalesce(received.received_to_date, 0.00) as received_to_date,
    instalment.amount - coalesce(received.received_to_date, 0.00) as outstanding,
    case
        when instalment.due_date <= cut_off.as_of_date then 'overdue'
        else 'open'
    end as payment_status
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
cross join cut_off
left join received
    on received.instalment_id = instalment.instalment_id
where contract.category_code = 'broadcast_rights'
    and instalment.amount > coalesce(received.received_to_date, 0.00)
order by instalment.due_date, instalment.invoice_ref;
```

- `cut_off` holds one date in one row. `cross join` puts it beside every row, so the date is written once and used twice.
- `received` has one row for each instalment with cash. An instalment paid in two parts becomes one total. Receipts with no `instalment_id` form one more row, which matches nothing in the join.
- `left join received` keeps the instalments with no cash at all.
- `instalment.amount > coalesce(...)` keeps what is not fully paid. It compares amounts, and does not ask whether a receipt exists.
- `case` compares the due date with the cut-off. An instalment due on the cut-off itself counts as overdue, which is the rule in the financial model.

**A common mistake:** looking for instalments that have no receipt. It sounds like the same question:

```sql
select
    instalment.invoice_ref,
    instalment.due_date,
    instalment.amount
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
left join vl.receipt as receipt
    on receipt.instalment_id = instalment.instalment_id
where contract.category_code = 'broadcast_rights'
    and receipt.receipt_id is null
order by instalment.due_date;
```

It returns seven rows, and none of them is due before January 2027. The one late instalment has a receipt for part of the money, so it is missing. To catch it, compare totals. These seven rows add up to £182,000,000, but scheduled less received is £188,000,000, as Step 2 below shows.

### Overkill solution

```sql
-- Step 1: how many receipts does each instalment have?
with receipt_count as (
    select
        instalment.instalment_id,
        (
            select count(*)
            from vl.receipt as receipt
            where receipt.instalment_id = instalment.instalment_id
                and receipt.received_on <= cut_off.as_of_date
        ) as receipts
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    inner join vl.named_date as cut_off
        on cut_off.date_code = 'SETTLEMENT'
    where contract.category_code = 'broadcast_rights'
)
select
    receipt_count.receipts,
    count(*) as instalments
from receipt_count
group by receipt_count.receipts
order by receipt_count.receipts;

-- Step 2: does the whole schedule split into received, overdue and open?
with balance as (
    select
        instalment.due_date,
        instalment.amount as instalment_amount,
        cut_off.as_of_date,
        (
            select coalesce(sum(receipt.amount), 0.00)
            from vl.receipt as receipt
            where receipt.instalment_id = instalment.instalment_id
                and receipt.received_on <= cut_off.as_of_date
        ) as received_to_date
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    inner join vl.named_date as cut_off
        on cut_off.date_code = 'SETTLEMENT'
    where contract.category_code = 'broadcast_rights'
)
select
    sum(balance.instalment_amount) as scheduled,
    sum(balance.received_to_date) as received,
    sum(balance.instalment_amount - balance.received_to_date) filter (
        where balance.due_date <= balance.as_of_date
    ) as overdue,
    sum(balance.instalment_amount - balance.received_to_date) filter (
        where balance.due_date > balance.as_of_date
    ) as open_balance
from balance;

-- Step 3: of the instalments not yet due, how many has the league invoiced?
select
    case
        when instalment.issued_on is null then 'not yet invoiced'
        else 'invoiced'
    end as invoice_status,
    count(*) as instalments,
    min(instalment.due_date) as first_due,
    max(instalment.due_date) as last_due,
    sum(instalment.amount) as scheduled_amount
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
where contract.category_code = 'broadcast_rights'
    and instalment.due_date > (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
group by invoice_status
order by first_due;

-- Answer: the same list, from one balance for every instalment
with balance as (
    select
        instalment.invoice_ref,
        instalment.issued_on,
        instalment.due_date,
        instalment.amount as instalment_amount,
        cut_off.as_of_date,
        (
            select coalesce(sum(receipt.amount), 0.00)
            from vl.receipt as receipt
            where receipt.instalment_id = instalment.instalment_id
                and receipt.received_on <= cut_off.as_of_date
        ) as received_to_date
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    inner join vl.named_date as cut_off
        on cut_off.date_code = 'SETTLEMENT'
    where contract.category_code = 'broadcast_rights'
)
select
    balance.invoice_ref,
    balance.issued_on,
    balance.due_date,
    balance.instalment_amount,
    balance.received_to_date,
    balance.instalment_amount - balance.received_to_date as outstanding,
    case
        when balance.due_date <= balance.as_of_date then 'overdue'
        else 'open'
    end as payment_status
from balance
where balance.instalment_amount - balance.received_to_date > 0
order by
    balance.due_date,
    balance.invoice_ref;
```

Step 1 shows why a yes-or-no test is not enough. Of the 16 instalments, seven have no receipt, eight have one, and one was paid in two parts. The answer has eight rows, not seven, so one instalment with a receipt still has money outstanding.

<!-- verified-output:D11-Q03:overkill-step-1 -->
| receipts | instalments |
| ---: | ---: |
| 0 | 7 |
| 1 | 8 |
| 2 | 1 |

3 rows.
<!-- /verified-output -->

Step 2 splits the whole schedule. Everything scheduled is either received, overdue or open: 172 + 6 + 182 = 360, in millions of pounds. The first figure should match the contracted total in D11-Q01, and the last two should match the `outstanding` column of your own list.

<!-- verified-output:D11-Q03:overkill-step-2 -->
| scheduled | received | overdue | open_balance |
| ---: | ---: | ---: | ---: |
| 360000000.00 | 172000000.00 | 6000000.00 | 182000000.00 |

1 row.
<!-- /verified-output -->

Step 3 looks inside the part that is not yet due. `issued_on` is NULL when no invoice has been sent. Two instalments are invoiced, for £32,000,000, and both fall due in January 2027. The other five, for £150,000,000, are only on the schedule.

<!-- verified-output:D11-Q03:overkill-step-3 -->
| invoice_status | instalments | first_due | last_due | scheduled_amount |
| --- | ---: | --- | --- | ---: |
| invoiced | 2 | 2027-01-10 | 2027-01-15 | 32000000.00 |
| not yet invoiced | 5 | 2027-04-15 | 2028-04-15 | 150000000.00 |

2 rows.
<!-- /verified-output -->

The answer works out one balance for every instalment, paid or not, and then keeps those above zero. Take away the last `where` and you have the full schedule of 16 rows. Ignore `payment_status` there: it looks only at the date, so it calls the eight fully paid instalments overdue as well.

**What it costs:** three more queries, and a look-up for every instalment. I would keep Step 2 for any list of debts, because a list that has lost a row no longer matches its totals.

### Verified results

Both answers return eight rows and seven columns, sorted by `due_date`, then `invoice_ref`.

Standard:

<!-- verified-output:D11-Q03:standard -->
| invoice_ref | issued_on | due_date | instalment_amount | received_to_date | outstanding | payment_status |
| --- | --- | --- | ---: | ---: | ---: | --- |
| INV-VL-C-0001-03 | 2026-11-15 | 2026-12-15 | 32000000.00 | 26000000.00 | 6000000.00 | overdue |
| INV-VL-C-0004-03 | 2026-12-11 | 2027-01-10 | 2000000.00 | 0.00 | 2000000.00 | open |
| INV-VL-C-0002-03 | 2026-12-16 | 2027-01-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-04 | [NULL] | 2027-04-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-05 | [NULL] | 2027-07-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-06 | [NULL] | 2027-10-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-07 | [NULL] | 2028-01-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-08 | [NULL] | 2028-04-15 | 30000000.00 | 0.00 | 30000000.00 | open |

8 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D11-Q03:overkill -->
| invoice_ref | issued_on | due_date | instalment_amount | received_to_date | outstanding | payment_status |
| --- | --- | --- | ---: | ---: | ---: | --- |
| INV-VL-C-0001-03 | 2026-11-15 | 2026-12-15 | 32000000.00 | 26000000.00 | 6000000.00 | overdue |
| INV-VL-C-0004-03 | 2026-12-11 | 2027-01-10 | 2000000.00 | 0.00 | 2000000.00 | open |
| INV-VL-C-0002-03 | 2026-12-16 | 2027-01-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-04 | [NULL] | 2027-04-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-05 | [NULL] | 2027-07-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-06 | [NULL] | 2027-10-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-07 | [NULL] | 2028-01-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-08 | [NULL] | 2028-04-15 | 30000000.00 | 0.00 | 30000000.00 | open |

8 rows.
<!-- /verified-output -->

### What it means

One invoice is late. `INV-VL-C-0001-03` was due on 15 December 2026 for £32,000,000, and £26,000,000 had arrived by the cut-off. The missing £6,000,000 is what credit control should ask Tessaly Broadcast Group about.

The other seven rows add up to £182,000,000, and nobody is late with any of it. The credit control manager can put `INV-VL-C-0004-03` and `INV-VL-C-0002-03` in the January diary, and leave the rest.

"Overdue" says that the date has passed. It does not say why. The receipt for the part payment carries the note "Part payment; balance promised", which is a good place to start the conversation.

### Could we simplify or skip this?

**You can skip the date rule on the receipts if** no cash is recorded after the cut-off. For 28 December that is true. The check `cash_not_after_settlement_date` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) finds no cash after that date.

**If that were not true,** a payment that arrived later would make an old debt look smaller, or settled. Move the report back to 30 November without the rule, and `INV-VL-C-0001-03` shows £6,000,000 outstanding. The right figure for that date is £32,000,000, because the part payment came on 17 December. I keep the rule, so that one change of date moves the whole report.

### Try one more thing

Add `cut_off.as_of_date - instalment.due_date as days_past_due` after the status. Subtracting one date from another gives a number of days. To verify it, check that the overdue instalment shows 13. The open ones are negative, starting with -13 and -18: those are days still to go.

**You can now** list what is outstanding at a fixed date, and explain why a part payment must be compared by amount.

## D11-Q04 · Share out the broadcast distribution

### Purpose

**Level:** Advanced · **You need:** `row_number` from D09-Q04, and cross joins from D07-Q04

> "Work out each club's share of the £40 million broadcast distribution for 2026 from the approved policy. Then show me that it matches what we posted, to the penny." — Head of Finance Operations

The measure is each club's allocation in GBP from the 2026 pool. It was recognised on 30 November 2026 and paid on 11 December. An analyst recalculates it from the policy and not from the payments, because a payment list cannot show that the right amounts were paid.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.broadcast_policy`, `vl.v_group_standing`, `vl.internal_transfer` and `vl.club`.
- **One row represents** one club.
- **Columns to expect:** `club_id`, `club_name`, `points`, `allocated_amount`, `posted_amount`, `difference`.

**The policy**, from the [financial model](../FINANCIAL_MODEL.md#rounding-and-signs):

- 60% of the pool is shared evenly among the clubs.
- 40% is shared in proportion to group points.
- Each share is cut down to whole pence.
- The leftover pennies go to the largest remainders, and to the lowest club ID if those tie.

### Your turn

Calculate the allocation for all 32 clubs. Put the posted transfer beside it, and the difference between the two. Sort by allocation, highest first, then by club ID.

<details>
<summary>Hint 1</summary>

If you cut every share down to whole pence, is the total too high or too low? By how many pennies?

</details>

<details>
<summary>Hint 2</summary>

Work in named steps: the pool, the exact share, the share cut down with `trunc`, and the number of spare pennies. Use `row_number` to put the clubs in a queue, largest remainder first. A club gets a penny if its place in the queue is within the number to give away.

</details>

**Check yourself:** you should have 32 rows, and every difference should be 0.00. The first two clubs have 15 points and £1,659,090.91 each.

### Standard solution

```sql
with pool as (
    select
        policy.pool_amount,
        policy.pool_amount * policy.equal_share_pct / 100 as equal_pot,
        policy.pool_amount * policy.merit_share_pct / 100 as merit_pot,
        count(*) as clubs,
        sum(standing.points) as all_points
    from vl.broadcast_policy as policy
    inner join vl.v_group_standing as standing
        on standing.season_id = policy.season_id
    group by
        policy.pool_amount,
        policy.equal_share_pct,
        policy.merit_share_pct
),
exact as (
    select
        standing.club_id,
        standing.points,
        pool.equal_pot / pool.clubs
            + pool.merit_pot * standing.points / pool.all_points as exact_share
    from vl.v_group_standing as standing
    cross join pool
),
cut_down as (
    select
        club_id,
        points,
        trunc(exact_share, 2) as whole_pence,
        row_number() over (
            order by
                exact_share - trunc(exact_share, 2) desc,
                club_id
        ) as penny_order
    from exact
),
spare as (
    select (pool.pool_amount - sum(cut_down.whole_pence)) * 100 as spare_pennies
    from cut_down
    cross join pool
    group by pool.pool_amount
),
allocated as (
    select
        cut_down.club_id,
        cut_down.points,
        cut_down.whole_pence
            + case when cut_down.penny_order <= spare.spare_pennies then 0.01 else 0.00 end
            as allocated_amount
    from cut_down
    cross join spare
),
posted as (
    select
        receiver_id as club_id,
        sum(amount) as posted_amount
    from vl.internal_transfer
    where transfer_type = 'broadcast_distribution'
    group by receiver_id
)
select
    club.club_id,
    club.club_name,
    allocated.points,
    allocated.allocated_amount,
    coalesce(posted.posted_amount, 0.00) as posted_amount,
    allocated.allocated_amount - coalesce(posted.posted_amount, 0.00) as difference
from allocated
inner join vl.club as club
    on club.club_id = allocated.club_id
left join posted
    on posted.club_id = allocated.club_id
order by allocated.allocated_amount desc, club.club_id;
```

- `pool` has one row: the two pots, the number of clubs and the total of all points.
- `exact` gives each club an equal part of the first pot, and a part of the second in proportion to its points. It multiplies first and divides second, and it rounds nothing to pence. PostgreSQL keeps many more decimal places than the pennies need.
- `cut_down` uses `trunc(exact_share, 2)`, which cuts a number off after two decimal places and never rounds up. The part that is cut off is the **remainder**.
- `row_number()` builds the queue. The sort puts the largest remainder first, and `club_id` separates clubs with the same remainder.
- `spare` compares the pool with the total of the cut-down shares, and turns the gap into pennies.
- `allocated` adds 0.01 for each club whose place in the queue is within the spare pennies.
- `posted` brings the transfers to one row per club. No constraint limits a club to one broadcast transfer, so I add them up first. The left join would keep a club that had no transfer, and its difference would be the whole allocation.

This is known as the **largest remainder** method. It gives each club its exact share to within a penny, and the total is exact.

**A common mistake:** rounding each share to the nearest penny and stopping there. Every line looks right, and the total can be a few pennies out. To catch it, add up the shares under each way of rounding:

```sql
select
    policy.pool_amount,
    sum(round(allocation.equal_share_unrounded + allocation.merit_share_unrounded, 2))
        as each_rounded,
    sum(trunc(allocation.equal_share_unrounded + allocation.merit_share_unrounded, 2))
        as each_cut_down,
    sum(allocation.allocated_amount) as with_spare_pennies
from vl.v_broadcast_allocation as allocation
inner join vl.broadcast_policy as policy
    on policy.season_id = allocation.season_id
group by policy.pool_amount;
```

Rounding gives £39,999,999.96, which is 4p short. Four pennies are not worth much. But a total that does not agree means that someone has to find out why.

### Overkill solution

```sql
-- Step 1: what is being shared, and what is one point worth?
select
    policy.pool_amount,
    round(policy.pool_amount * policy.equal_share_pct / 100, 2) as equal_pot,
    round(policy.pool_amount * policy.merit_share_pct / 100, 2) as merit_pot,
    count(*) as clubs,
    sum(standing.points) as all_points,
    round(policy.pool_amount * policy.merit_share_pct / 100 / sum(standing.points), 6)
        as value_of_a_point
from vl.broadcast_policy as policy
inner join vl.v_group_standing as standing
    on standing.season_id = policy.season_id
group by
    policy.pool_amount,
    policy.equal_share_pct,
    policy.merit_share_pct;

-- Step 2: what does the prepared view give for each points total, and who gets a spare penny?
select
    allocation.points,
    count(*) as clubs,
    allocation.equal_share_unrounded + allocation.merit_share_unrounded as exact_share,
    count(*) filter (where allocation.received_residual_penny) as clubs_with_spare_penny,
    min(allocation.allocated_amount) as lowest_allocation,
    max(allocation.allocated_amount) as highest_allocation
from vl.v_broadcast_allocation as allocation
group by
    allocation.points,
    allocation.equal_share_unrounded,
    allocation.merit_share_unrounded
order by allocation.points desc;

-- Step 3: which way of rounding adds up to the pool?
select
    policy.pool_amount,
    sum(round(allocation.equal_share_unrounded + allocation.merit_share_unrounded, 2))
        as each_rounded,
    sum(trunc(allocation.equal_share_unrounded + allocation.merit_share_unrounded, 2))
        as each_cut_down,
    sum(allocation.allocated_amount) as with_spare_pennies
from vl.v_broadcast_allocation as allocation
inner join vl.broadcast_policy as policy
    on policy.season_id = allocation.season_id
group by policy.pool_amount;

-- Step 4: what was posted, when, and to how many clubs?
select
    transfer.recognised_on,
    transfer.paid_on,
    count(*) as transfers,
    count(distinct transfer.receiver_id) as different_clubs,
    sum(transfer.amount) as posted_amount
from vl.internal_transfer as transfer
where transfer.transfer_type = 'broadcast_distribution'
group by
    transfer.recognised_on,
    transfer.paid_on
order by transfer.recognised_on;

-- Answer: the same shares, worked out in whole pennies
with pool as (
    select
        cast(policy.pool_amount * 100 as bigint) as pool_pence,
        cast(policy.pool_amount * policy.equal_share_pct as bigint) as equal_pence,
        cast(policy.pool_amount * policy.merit_share_pct as bigint) as merit_pence,
        count(*) as clubs,
        sum(standing.points) as all_points
    from vl.broadcast_policy as policy
    inner join vl.v_group_standing as standing
        on standing.season_id = policy.season_id
    group by
        policy.pool_amount,
        policy.equal_share_pct,
        policy.merit_share_pct
),
fraction as (
    select
        standing.club_id,
        standing.points,
        pool.equal_pence * pool.all_points
            + pool.merit_pence * standing.points * pool.clubs as top_number,
        pool.clubs * pool.all_points as bottom_number
    from vl.v_group_standing as standing
    cross join pool
),
divided as (
    select
        fraction.club_id,
        fraction.points,
        fraction.top_number / fraction.bottom_number as whole_pennies,
        fraction.top_number % fraction.bottom_number as left_over
    from fraction
),
queue as (
    select
        divided.club_id,
        divided.points,
        divided.whole_pennies,
        row_number() over (
            order by
                divided.left_over desc,
                divided.club_id
        ) as penny_order
    from divided
),
allocated as (
    select
        queue.club_id,
        queue.points,
        queue.whole_pennies
            + case
                when queue.penny_order <= pool.pool_pence - (
                    select sum(divided.whole_pennies)
                    from divided
                ) then 1
                else 0
            end as pennies
    from queue
    cross join pool
)
select
    club.club_id,
    club.club_name,
    allocated.points,
    round(allocated.pennies / 100.0, 2) as allocated_amount,
    coalesce(transfer.amount, 0.00) as posted_amount,
    round(allocated.pennies / 100.0, 2) - coalesce(transfer.amount, 0.00) as difference
from allocated
inner join vl.club as club
    on club.club_id = allocated.club_id
left join vl.internal_transfer as transfer
    on transfer.receiver_id = allocated.club_id
    and transfer.transfer_type = 'broadcast_distribution'
order by
    allocated_amount desc,
    club.club_id;
```

Step 1 states the inputs. £24,000,000 is shared evenly, which is £750,000 for each club. The other £16,000,000 is spread over 264 points, so each point is worth about £60,606.06.

<!-- verified-output:D11-Q04:overkill-step-1 -->
| pool_amount | equal_pot | merit_pot | clubs | all_points | value_of_a_point |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 40000000.00 | 24000000.00 | 16000000.00 | 32 | 264 | 60606.060606 |

1 row.
<!-- /verified-output -->

Step 2 reads the prepared view, `vl.v_broadcast_allocation`, grouped by points. Look at the row for 8 points. Eight clubs have the same share before rounding, £1,234,848.484848 to six decimal places, and only four of them receive a spare penny. Their remainders are the same, so the lowest club IDs come first.

<!-- verified-output:D11-Q04:overkill-step-2 -->
| points | clubs | exact_share | clubs_with_spare_penny | lowest_allocation | highest_allocation |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 15 | 2 | 1659090.909091 | 2 | 1659090.91 | 1659090.91 |
| 14 | 1 | 1598484.848485 | 1 | 1598484.85 | 1598484.85 |
| 13 | 3 | 1537878.787879 | 3 | 1537878.79 | 1537878.79 |
| 12 | 1 | 1477272.727273 | 1 | 1477272.73 | 1477272.73 |
| 11 | 1 | 1416666.666667 | 1 | 1416666.67 | 1416666.67 |
| 10 | 4 | 1356060.606061 | 4 | 1356060.61 | 1356060.61 |
| 8 | 8 | 1234848.484848 | 4 | 1234848.48 | 1234848.49 |
| 7 | 2 | 1174242.424242 | 0 | 1174242.42 | 1174242.42 |
| 6 | 2 | 1113636.363636 | 0 | 1113636.36 | 1113636.36 |
| 5 | 1 | 1053030.303030 | 0 | 1053030.30 | 1053030.30 |

First 10 of 13 rows.
<!-- /verified-output -->

Step 3 is the check from the last section. Cutting every share down leaves the total 16p short, so there are 16 pennies to give away. With them, the total is £40,000,000.00.

<!-- verified-output:D11-Q04:overkill-step-3 -->
| pool_amount | each_rounded | each_cut_down | with_spare_pennies |
| ---: | ---: | ---: | ---: |
| 40000000.00 | 39999999.96 | 39999999.84 | 40000000.00 |

1 row.
<!-- /verified-output -->

Step 4 describes what was posted: 32 transfers to 32 different clubs, all with the same two dates, for £40,000,000.00. One transfer for each club is what lets the answer below join them without adding them up first.

<!-- verified-output:D11-Q04:overkill-step-4 -->
| recognised_on | paid_on | transfers | different_clubs | posted_amount |
| --- | --- | ---: | ---: | ---: |
| 2026-11-30 | 2026-12-11 | 32 | 32 | 40000000.00 |

1 row.
<!-- /verified-output -->

The answer does the sum in pennies, using only whole numbers. Pounds × 100 gives pence, and pounds × a percentage also gives pence, because the 100 cancels out. Each share becomes one fraction with the same number at the bottom.

On Day 03, whole-number division was a trap, because it drops the fraction. Here I want exactly that: `/` gives the whole pennies, and `%` gives what is left over from the same division. The remainders are whole numbers too, so clubs with the same points tie exactly.

**What it costs:** four more queries, and arithmetic that needs a comment for the next reader. I would use it to test the Standard version, not to replace it.

### Verified results

Both answers return 32 rows and six columns, sorted by `allocated_amount` with the highest first, then by `club_id`. The previews show the first ten. Rows 11 and 12 have the same 10 points and the same amount as rows 9 and 10.

Standard:

<!-- verified-output:D11-Q04:standard -->
| club_id | club_name | points | allocated_amount | posted_amount | difference |
| ---: | --- | ---: | ---: | ---: | ---: |
| 105 | Nerazzurri FC | 15 | 1659090.91 | 1659090.91 | 0.00 |
| 207 | Blauw-Zwart FC | 15 | 1659090.91 | 1659090.91 | 0.00 |
| 101 | Roten FC | 14 | 1598484.85 | 1598484.85 | 0.00 |
| 104 | Reds FC | 13 | 1537878.79 | 1537878.79 | 0.00 |
| 108 | Blaugrana FC | 13 | 1537878.79 | 1537878.79 | 0.00 |
| 205 | Dragões FC | 13 | 1537878.79 | 1537878.79 | 0.00 |
| 208 | Verdiblancos FC | 12 | 1477272.73 | 1477272.73 | 0.00 |
| 307 | Kanaryalar FC | 11 | 1416666.67 | 1416666.67 | 0.00 |
| 107 | Gunners FC | 10 | 1356060.61 | 1356060.61 | 0.00 |
| 204 | Villans FC | 10 | 1356060.61 | 1356060.61 | 0.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D11-Q04:overkill -->
| club_id | club_name | points | allocated_amount | posted_amount | difference |
| ---: | --- | ---: | ---: | ---: | ---: |
| 105 | Nerazzurri FC | 15 | 1659090.91 | 1659090.91 | 0.00 |
| 207 | Blauw-Zwart FC | 15 | 1659090.91 | 1659090.91 | 0.00 |
| 101 | Roten FC | 14 | 1598484.85 | 1598484.85 | 0.00 |
| 104 | Reds FC | 13 | 1537878.79 | 1537878.79 | 0.00 |
| 108 | Blaugrana FC | 13 | 1537878.79 | 1537878.79 | 0.00 |
| 205 | Dragões FC | 13 | 1537878.79 | 1537878.79 | 0.00 |
| 208 | Verdiblancos FC | 12 | 1477272.73 | 1477272.73 | 0.00 |
| 307 | Kanaryalar FC | 11 | 1416666.67 | 1416666.67 | 0.00 |
| 107 | Gunners FC | 10 | 1356060.61 | 1356060.61 | 0.00 |
| 204 | Villans FC | 10 | 1356060.61 | 1356060.61 | 0.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Nerazzurri FC (105) and Blauw-Zwart FC (207) receive the most, £1,659,090.91 each for 15 points. £750,000 of that is the equal share, and the rest is for results. Roten FC (101), with one point fewer, receives £60,606.06 less.

Every difference is 0.00, so finance operations can sign off the posted transfers against the policy. A club that asks why it received its amount can be shown the calculation, down to the penny.

Now find the clubs with 8 points, in rows 13 to 20 of your own grid. Four show £1,234,848.49 and four show £1,234,848.48. Leões FC (203) is the last to receive a penny, and Red Devils FC (206) is the first to miss out. That is the policy at work, not an error.

This is money moving inside the competition. It is income for the clubs and a distribution for the league. It is not extra broadcast income, and it must not be added to the amounts in D11-Q02.

### Could we simplify or skip this?

**You can skip the calculation, and read `vl.v_broadcast_allocation`, if** the view follows the approved policy. This exercise is the evidence for 2026. The installation posted the transfers from that view, and my steps reach the same 32 amounts from the policy and the points. The points come from `vl.v_group_standing` in both cases, so they are not tested here.

**If that were not true,** the check `broadcast_shares` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) might not tell you. It checks that there are 32 shares, that they add up to £40,000,000, and that each transfer matches the view. But the transfers were posted from that same view, so a wrong rule there could make both sides wrong in the same way. Recalculate from the policy whenever the policy or the view changes.

### Try one more thing

Change the tie-break in `cut_down` from `club_id` to `club_id desc`, so that the highest ID comes first. To verify it, look at the clubs with 8 points. Four now differ by 0.01 and four by -0.01, and the total has not moved. That is why the policy has to name the tie-break.

**You can now** share out a fixed amount so that the parts add up exactly, and explain who receives the last pennies and why.

## D11-Q05 · Reconcile contracted, due, recognised and received

### Purpose

**Level:** Advanced · **You need:** all of today's exercises, and `union all` from D06-Q05

> "I've been given £360 million, £180 million, £178 million and £172 million for the same broadcast deals. Show me all four at 28 December 2026, and what explains the gaps." — Chief Financial Officer

The four measures are contracted, recognised, due and received, in GBP, for the broadcast agreements, at the cut-off of 28 December 2026. An analyst puts them on one page to show that all four are right, for different questions.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.commercial_contract`, `vl.v_contract_recognition`, `vl.contract_instalment` and `vl.receipt`.
- **One row represents** one agreement. The last row is the total of all four.
- **Columns to expect:** `agreement`, `contracted_value`, `recognised_to_date`, `due_to_date`, `received_to_date`, `contracted_less_recognised`, `recognised_less_due`, `due_less_received`.

### Your turn

Return the four measures and the three differences for each broadcast agreement, with a line called `All agreements` at the end. Write one CTE for each measure, and run each one on its own before you join them.

<details>
<summary>Hint 1</summary>

Each measure has its own table or view, and its own date column. Which date column belongs to which measure?

</details>

<details>
<summary>Hint 2</summary>

Bring all four sources to one row per `contract_id`, then left join three of them to the agreements. For the total line, stack a second query under the first with `union all`. Give each part a number to sort by.

</details>

**Check yourself:** you should have five rows. On the last one, start from the contracted value and take away the three differences. You should arrive at the cash received.

### Standard solution

```sql
with contracted as (
    select
        contract_id,
        contract_ref,
        total_value as contracted_value
    from vl.commercial_contract
    where category_code = 'broadcast_rights'
        and signed_on <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
),
recognised as (
    select
        contract_id,
        sum(amount) as recognised_to_date
    from vl.v_contract_recognition
    where category_code = 'broadcast_rights'
        and close_date <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
    group by contract_id
),
due as (
    select
        instalment.contract_id,
        sum(instalment.amount) as due_to_date
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    where contract.category_code = 'broadcast_rights'
        and instalment.due_date <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
    group by instalment.contract_id
),
received as (
    select
        instalment.contract_id,
        sum(receipt.amount) as received_to_date
    from vl.receipt as receipt
    inner join vl.contract_instalment as instalment
        on instalment.instalment_id = receipt.instalment_id
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    where contract.category_code = 'broadcast_rights'
        and receipt.received_on <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
    group by instalment.contract_id
),
combined as (
    select
        contracted.contract_ref,
        contracted.contracted_value,
        coalesce(recognised.recognised_to_date, 0.00) as recognised_to_date,
        coalesce(due.due_to_date, 0.00) as due_to_date,
        coalesce(received.received_to_date, 0.00) as received_to_date
    from contracted
    left join recognised
        on recognised.contract_id = contracted.contract_id
    left join due
        on due.contract_id = contracted.contract_id
    left join received
        on received.contract_id = contracted.contract_id
),
report_line as (
    select
        1 as line_order,
        contract_ref as agreement,
        contracted_value,
        recognised_to_date,
        due_to_date,
        received_to_date
    from combined
    union all
    select
        2 as line_order,
        'All agreements' as agreement,
        sum(contracted_value) as contracted_value,
        sum(recognised_to_date) as recognised_to_date,
        sum(due_to_date) as due_to_date,
        sum(received_to_date) as received_to_date
    from combined
)
select
    agreement,
    contracted_value,
    recognised_to_date,
    due_to_date,
    received_to_date,
    contracted_value - recognised_to_date as contracted_less_recognised,
    recognised_to_date - due_to_date as recognised_less_due,
    due_to_date - received_to_date as due_less_received
from report_line
order by line_order, agreement;
```

The first four CTEs are the four measures. Each one is a complete query. Select the lines inside the brackets of `due`, for example, without the brackets, and execute them. You get four rows: £96,000,000, £60,000,000, £18,000,000 and £4,000,000, in no set order. Do the same with the other three. If the report is ever wrong, this helps you find out which source to look at.

- `contracted` uses `signed_on`, `recognised` uses `close_date`, `due` uses `due_date`, and `received` uses `received_on`. Each measure has its own date, and all four stop at the same cut-off.
- `combined` joins four lists that each have one row for each agreement at most, so no amount can repeat.
- `report_line` stacks the agreements and their total. `line_order` keeps the total at the end, and is not shown.
- The last `select` works out the three differences, for the agreements and for the total alike.

**A common mistake:** adding up `vl.v_contract_recognition` without a cut-off. The view also holds months that have not happened yet. To catch it, look at what the view contains:

```sql
select
    period_status,
    min(period_id) as first_month,
    max(period_id) as last_month,
    sum(amount) as view_amount
from vl.v_contract_recognition
where category_code = 'broadcast_rights'
group by period_status
order by first_month;
```

Closed months hold £180,000,000. Future months hold another £30,000,000, for January to March 2027. Without a cut-off the total is £210,000,000, which is none of the four measures. It is not the contracted value either, because the view has rows only for the months in `vl.reporting_period`. That table stops at March 2027, and `VL-C-0002` runs to June 2028.

### Overkill solution

```sql
-- Step 1: contracted less recognised - which agreements have months still to come?
with recognised as (
    select
        recognition.contract_id,
        count(*) as months_recognised,
        sum(recognition.amount) as recognised_to_date
    from vl.v_contract_recognition as recognition
    where recognition.close_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by recognition.contract_id
),
term as (
    select
        contract.contract_id,
        contract.contract_ref,
        contract.total_value,
        (
            extract(year from contract.end_date) * 12 + extract(month from contract.end_date)
            - extract(year from contract.start_date) * 12 - extract(month from contract.start_date)
            + 1
        )::integer as term_months
    from vl.commercial_contract as contract
    where contract.category_code = 'broadcast_rights'
)
select
    term.contract_ref,
    term.term_months,
    recognised.months_recognised,
    term.term_months - recognised.months_recognised as months_to_come,
    term.total_value - recognised.recognised_to_date as contracted_less_recognised
from term
inner join recognised
    on recognised.contract_id = term.contract_id
where term.total_value > recognised.recognised_to_date
order by term.contract_ref;

-- Step 2: recognised less due - which agreements differ, and what is still to fall due?
with recognised as (
    select
        recognition.contract_id,
        sum(recognition.amount) as recognised_to_date
    from vl.v_contract_recognition as recognition
    where recognition.close_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by recognition.contract_id
),
due as (
    select
        instalment.contract_id,
        sum(instalment.amount) as due_to_date
    from vl.contract_instalment as instalment
    where instalment.due_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by instalment.contract_id
)
select
    contract.contract_ref,
    contract.end_date,
    recognised.recognised_to_date - due.due_to_date as recognised_less_due,
    instalment.invoice_ref,
    instalment.due_date,
    instalment.amount as instalment_amount
from vl.commercial_contract as contract
inner join recognised
    on recognised.contract_id = contract.contract_id
inner join due
    on due.contract_id = contract.contract_id
inner join vl.contract_instalment as instalment
    on instalment.contract_id = contract.contract_id
where contract.category_code = 'broadcast_rights'
    and recognised.recognised_to_date <> due.due_to_date
    and instalment.due_date > (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
order by
    instalment.due_date,
    instalment.invoice_ref;

-- Step 3: due less received - which instalments have fallen due and are short?
with received as (
    select
        receipt.instalment_id,
        sum(receipt.amount) as received_to_date
    from vl.receipt as receipt
    where receipt.received_on <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by receipt.instalment_id
)
select
    instalment.invoice_ref,
    instalment.due_date,
    instalment.amount as instalment_amount,
    coalesce(received.received_to_date, 0.00) as received_to_date,
    instalment.amount - coalesce(received.received_to_date, 0.00) as due_less_received
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
left join received
    on received.instalment_id = instalment.instalment_id
where contract.category_code = 'broadcast_rights'
    and instalment.due_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    and instalment.amount > coalesce(received.received_to_date, 0.00)
order by
    instalment.due_date,
    instalment.invoice_ref;

-- Answer: the same report, stacking the four sources instead of joining them
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'SETTLEMENT'
),
source_row as (
    select
        'contracted' as measure,
        contract.contract_id,
        contract.total_value as amount
    from vl.commercial_contract as contract
    cross join cut_off
    where contract.signed_on <= cut_off.as_of_date
    union all
    select
        'recognised' as measure,
        recognition.contract_id,
        recognition.amount
    from vl.v_contract_recognition as recognition
    cross join cut_off
    where recognition.close_date <= cut_off.as_of_date
    union all
    select
        'due' as measure,
        instalment.contract_id,
        instalment.amount
    from vl.contract_instalment as instalment
    cross join cut_off
    where instalment.due_date <= cut_off.as_of_date
    union all
    select
        'received' as measure,
        instalment.contract_id,
        receipt.amount
    from vl.receipt as receipt
    inner join vl.contract_instalment as instalment
        on instalment.instalment_id = receipt.instalment_id
    cross join cut_off
    where receipt.received_on <= cut_off.as_of_date
),
agreement_total as (
    select
        contract.contract_ref,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'contracted'), 0.00
        ) as contracted_value,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'recognised'), 0.00
        ) as recognised_to_date,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'due'), 0.00
        ) as due_to_date,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'received'), 0.00
        ) as received_to_date
    from source_row
    inner join vl.commercial_contract as contract
        on contract.contract_id = source_row.contract_id
    where contract.category_code = 'broadcast_rights'
    group by contract.contract_ref
),
report_line as (
    select
        1 as line_order,
        agreement_total.contract_ref as agreement,
        agreement_total.contracted_value,
        agreement_total.recognised_to_date,
        agreement_total.due_to_date,
        agreement_total.received_to_date
    from agreement_total
    union all
    select
        2 as line_order,
        'All agreements' as agreement,
        sum(agreement_total.contracted_value) as contracted_value,
        sum(agreement_total.recognised_to_date) as recognised_to_date,
        sum(agreement_total.due_to_date) as due_to_date,
        sum(agreement_total.received_to_date) as received_to_date
    from agreement_total
)
select
    report_line.agreement,
    report_line.contracted_value,
    report_line.recognised_to_date,
    report_line.due_to_date,
    report_line.received_to_date,
    report_line.contracted_value - report_line.recognised_to_date as contracted_less_recognised,
    report_line.recognised_to_date - report_line.due_to_date as recognised_less_due,
    report_line.due_to_date - report_line.received_to_date as due_less_received
from report_line
order by
    report_line.line_order,
    report_line.agreement;
```

Each step takes one difference and finds the rows behind it.

Step 1 explains £180,000,000 between contracted and recognised. It belongs to one agreement. `VL-C-0002` covers 24 months, six of them are recognised, and 18 are still to come.

<!-- verified-output:D11-Q05:overkill-step-1 -->
| contract_ref | term_months | months_recognised | months_to_come | contracted_less_recognised |
| --- | ---: | ---: | ---: | ---: |
| VL-C-0002 | 24 | 6 | 18 | 180000000.00 |

1 row.
<!-- /verified-output -->

Step 2 explains £2,000,000 between recognised and due. It lists the agreements where the two differ, with their instalments still to fall due. There is one row. `VL-C-0004` ends on 31 December 2026 and is already recognised in full, but its last instalment, `INV-VL-C-0004-03`, is due on 10 January 2027.

<!-- verified-output:D11-Q05:overkill-step-2 -->
| contract_ref | end_date | recognised_less_due | invoice_ref | due_date | instalment_amount |
| --- | --- | ---: | --- | --- | ---: |
| VL-C-0004 | 2026-12-31 | 2000000.00 | INV-VL-C-0004-03 | 2027-01-10 | 2000000.00 |

1 row.
<!-- /verified-output -->

Step 3 explains £6,000,000 between due and received. It is the overdue balance from D11-Q03, on `INV-VL-C-0001-03`.

<!-- verified-output:D11-Q05:overkill-step-3 -->
| invoice_ref | due_date | instalment_amount | received_to_date | due_less_received |
| --- | --- | ---: | ---: | ---: |
| INV-VL-C-0001-03 | 2026-12-15 | 32000000.00 | 26000000.00 | 6000000.00 |

1 row.
<!-- /verified-output -->

The answer uses a different shape. It stacks the rows of all four sources in one list, with a label for the measure, and then uses conditional aggregation. Stacking puts rows below each other and does not pair them. So the four sources cannot repeat each other's rows, even though nothing was added up first. If a source had no rows for an agreement, `coalesce` would show 0.00.

**What it costs:** three more queries, and a list whose rows mean four different things. A plain `sum(amount)` over that list would be nonsense, so the label has to be used every time. I would keep the three steps in any handover, because they answer the question that usually follows the table.

### Verified results

Both answers return five rows and eight columns, sorted by `agreement`, with `All agreements` last.

Standard:

<!-- verified-output:D11-Q05:standard -->
| agreement | contracted_value | recognised_to_date | due_to_date | received_to_date | contracted_less_recognised | recognised_less_due | due_less_received |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| VL-C-0001 | 96000000.00 | 96000000.00 | 96000000.00 | 90000000.00 | 0.00 | 0.00 | 6000000.00 |
| VL-C-0002 | 240000000.00 | 60000000.00 | 60000000.00 | 60000000.00 | 180000000.00 | 0.00 | 0.00 |
| VL-C-0003 | 18000000.00 | 18000000.00 | 18000000.00 | 18000000.00 | 0.00 | 0.00 | 0.00 |
| VL-C-0004 | 6000000.00 | 6000000.00 | 4000000.00 | 4000000.00 | 0.00 | 2000000.00 | 0.00 |
| All agreements | 360000000.00 | 180000000.00 | 178000000.00 | 172000000.00 | 180000000.00 | 2000000.00 | 6000000.00 |

5 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D11-Q05:overkill -->
| agreement | contracted_value | recognised_to_date | due_to_date | received_to_date | contracted_less_recognised | recognised_less_due | due_less_received |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| VL-C-0001 | 96000000.00 | 96000000.00 | 96000000.00 | 90000000.00 | 0.00 | 0.00 | 6000000.00 |
| VL-C-0002 | 240000000.00 | 60000000.00 | 60000000.00 | 60000000.00 | 180000000.00 | 0.00 | 0.00 |
| VL-C-0003 | 18000000.00 | 18000000.00 | 18000000.00 | 18000000.00 | 0.00 | 0.00 | 0.00 |
| VL-C-0004 | 6000000.00 | 6000000.00 | 4000000.00 | 4000000.00 | 0.00 | 2000000.00 | 0.00 |
| All agreements | 360000000.00 | 180000000.00 | 178000000.00 | 172000000.00 | 180000000.00 | 2000000.00 | 6000000.00 |

5 rows.
<!-- /verified-output -->

### What it means

Read the last row from left to right. The agreements are worth £360,000,000. The league had earned £180,000,000 of that by 28 December 2026. £178,000,000 should have been paid, and £172,000,000 had arrived. The three gaps have three different causes:

| Gap | Amount | Rows that cause it | What to do |
| --- | ---: | --- | --- |
| Contracted less recognised | £180,000,000 | `VL-C-0002`, 18 months to come | Nothing yet. It is spread over the months to June 2028 |
| Recognised less due | £2,000,000 | `INV-VL-C-0004-03`, due 10 January 2027 | Wait for the due date |
| Due less received | £6,000,000 | `INV-VL-C-0001-03`, part paid | Ask for the balance |

Only the last gap needs chasing. The CFO can use £172,000,000 when the question is what the broadcasters have paid, and £180,000,000 when it is what the league has earned.

`VL-C-0002` shows zero in two of the gaps. It is earned at £10,000,000 a month and paid in instalments of £30,000,000, one for each quarter. By the cut-off two quarters had been earned, and two instalments had fallen due and been paid. That is how this agreement was written. It is not a rule for the others.

### Could we simplify or skip this?

**You can skip the `contracted` source, and add up the whole schedule instead, if** the instalments of every agreement add up to its value. The check `instalments_match_contract_value` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) finds no agreement where they do not. One pass over `vl.contract_instalment` then gives both contracted, with no date rule, and due, with one.

**If that were not true,** a missing instalment would lower the contracted value, and the report would still look tidy. No constraint compares the two tables, so the check has to be run again after every load. For a report to the CFO, I keep the separate source.

### Try one more thing

Move the whole report to 30 November 2026, by changing `'SETTLEMENT'` to `'NOV_CLOSE'` in all four places. To verify it, read the total line: £360,000,000 contracted, £150,000,000 recognised, and £146,000,000 both due and received. On that date nothing was overdue. `recognised_less_due` is negative for `VL-C-0002` and `VL-C-0003`, which had been asked to pay ahead of the months covered.

**You can now** reconcile four measures of the same agreements, and point at the row behind each difference.

## Reflection

Today one set of agreements gave four correct totals, and a pool of £40,000,000 gave 32 shares that add up to it exactly. The habit I am keeping is to write the measure and the date beside every amount, before anyone asks.

Before you close DBeaver, explain to someone, or write down, why the league had earned £2,000,000 more than was due on 28 December. Then say why that is not a late payment.

**Optional next action:** run D11-Q03 for `'NOV_CLOSE'`. You should still have eight rows, but every one is open. Find the instalment that became overdue in December.

## Next: Day 12

Next I stay with agreements and turn to [sponsorship timing](day-12.md): which sponsors are active on a given date, which agreements have expired or not yet started, and what income to expect next quarter. The signing, start and end dates you saw in D11-Q01 come back there. Nothing needs resetting before you start.
