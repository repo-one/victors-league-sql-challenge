# Day 07 · Commercial revenue

The Commercial Director of the Victors League wants to know who earns what from broadcasters, sponsors and shirt sales. The questions sound simple, but the same money can appear as a contract, as income, as cash and as a payment to clubs. Today I choose one measure for each question, keep every club in the list, and check that the parts add up to the total.

[SQL for today](day-07.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can total income by club without losing the clubs that have none. You can put two income streams side by side, and turn them into shares of the right total. You can also check that the parts add up to the total, so that an amount counted twice would show.

## One-minute recap

On [Day 06](day-06.md) I joined tables for the first time. Four ideas from it come back today:

- An inner join keeps only the rows that find a match. A left join keeps every row on its left, and fills the gaps with NULL.
- With a left join, a rule about the right-hand table belongs in `on`. In `where`, it removes the rows I wanted to keep.
- I count the rows before and after each join, because a join can lose or repeat them.
- A CTE gives a query a name, so the next part can read it like a table.

One more, from Day 05: recognised income counts in the month it was earned, even if the cash arrives at another time.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-07.sql](day-07.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.v_income_recognised
where owner_id = 101
order by period_id, category_code, source_key
limit 5;
```

You should see five pieces of income for one club. Find `owner_id`, `category_code`, `period_id` and `amount`. Every exercise today uses those four columns.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. In D07-Q01, D07-Q02 and D07-Q03, Overkill also looks behind the income view and adds up what feeds it.

| Exercise | Jump to an answer |
| --- | --- |
| [D07-Q01 · Calculate the organiser's broadcast income](#d07-q01--calculate-the-organisers-broadcast-income) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D07-Q02 · Total club sponsorship, keeping every club](#d07-q02--total-club-sponsorship-keeping-every-club) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D07-Q03 · Compare commercial streams by club](#d07-q03--compare-commercial-streams-by-club) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D07-Q04 · Find the leading commercial earners](#d07-q04--find-the-leading-commercial-earners) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D07-Q05 · Show each stream as a share of the total](#d07-q05--show-each-stream-as-a-share-of-the-total) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D07-Q01 · Calculate the organiser's broadcast income

### Purpose

**Level:** Intermediate · **You need:** `sum` and `where`, from Phase 1

> "What did the league itself earn from broadcast rights in 2026? I want what we earned, not what has been paid, and not the share we passed on to the clubs." — Head of Media Rights

The measure is recognised broadcast income in GBP, owned by the organiser, from January to December 2026. An analyst settles the owner and the measure before adding anything up, because other figures could be mistaken for this one: what the agreements are worth, what has been paid, and what went to the clubs.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised`. The organiser is owner 1.
- **One row represents** one piece of income in the view: here, one agreement in one month. The answer is a single row.
- **Columns to expect:** `first_month`, `last_month`, `broadcast_income`.

### Your turn

Return the first month, the last month and the total of the organiser's broadcast rights income in 2026.

<details>
<summary>Hint 1</summary>

Look at the different values of `category_code` that begin with "broadcast". Who owns each one?

</details>

<details>
<summary>Hint 2</summary>

Filter on three things: `owner_id`, `category_code` and `period_id`. Then use `min` and `max` on the month, and `sum` on the amount.

</details>

**Check yourself:** you should have one row. The approved central budget has £180,000,000 for broadcast rights, and the agreements were signed to match it.

### Standard solution

```sql
select
    min(period_id) as first_month,
    max(period_id) as last_month,
    sum(amount) as broadcast_income
from vl.v_income_recognised
where owner_id = 1
    and category_code = 'broadcast_rights'
    and period_id between 202601 and 202612;
```

- `owner_id = 1` keeps the organiser's own income.
- `category_code = 'broadcast_rights'` picks the money that broadcasters pay for the right to show matches.
- `period_id between 202601 and 202612` keeps 2026. One agreement runs into 2028, so the year matters.
- `min` and `max` show which months are inside the total. The agreements begin in July, so the total covers six months and not twelve.

No join is needed. The view already holds one amount for each agreement and month.

**A common mistake:** filtering with `category_code like 'broadcast%'` and leaving out the owner. That also picks up `broadcast_distribution_received`, the £40,000,000 that the organiser shares among the clubs. The total becomes £220,000,000, and part of the same money is counted twice: once when the league earns it, and again when the clubs receive their share. To catch it, list who owns each broadcast category:

```sql
select
    income_owner.entity_type,
    income.category_code,
    income.movement_class,
    count(*) as income_rows,
    sum(income.amount) as total_amount
from vl.v_income_recognised as income
inner join vl.entity as income_owner
    on income_owner.entity_id = income.owner_id
where income.category_code like 'broadcast%'
    and income.period_id between 202601 and 202612
group by
    income_owner.entity_type,
    income.category_code,
    income.movement_class
order by total_amount desc;
```

Only the line for the organiser answers this question.

### Overkill solution

```sql
-- Step 1: who records broadcast money, and as what?
select
    income_owner.entity_type,
    income.category_code,
    income.movement_class,
    count(*) as income_rows,
    sum(income.amount) as total_amount
from vl.v_income_recognised as income
inner join vl.entity as income_owner
    on income_owner.entity_id = income.owner_id
where income.category_code like 'broadcast%'
    and income.period_id between 202601 and 202612
group by
    income_owner.entity_type,
    income.category_code,
    income.movement_class
order by total_amount desc;

-- Step 2: how much of each agreement belongs to 2026?
select
    contract.contract_ref,
    contract.start_date,
    contract.end_date,
    contract.total_value as contracted_value,
    count(*) as months_in_2026,
    sum(recognition.amount) as recognised_in_2026
from vl.commercial_contract as contract
inner join vl.v_contract_recognition as recognition
    on recognition.contract_id = contract.contract_id
    and recognition.period_id between 202601 and 202612
where contract.category_code = 'broadcast_rights'
group by
    contract.contract_id,
    contract.contract_ref,
    contract.start_date,
    contract.end_date,
    contract.total_value
order by contract.contract_ref;

-- Step 3: how far apart are the contracted, recognised and received amounts?
select
    (
        select sum(contract.total_value)
        from vl.commercial_contract as contract
        where contract.category_code = 'broadcast_rights'
    ) as contracted_value,
    (
        select sum(recognition.amount)
        from vl.v_contract_recognition as recognition
        where recognition.category_code = 'broadcast_rights'
            and recognition.period_id between 202601 and 202612
    ) as recognised_in_2026,
    (
        select sum(receipt.amount)
        from vl.receipt as receipt
        inner join vl.contract_instalment as instalment
            on instalment.instalment_id = receipt.instalment_id
        inner join vl.commercial_contract as contract
            on contract.contract_id = instalment.contract_id
        where contract.category_code = 'broadcast_rights'
            and receipt.received_on <= (
                select named_date.as_of_date
                from vl.named_date as named_date
                where named_date.date_code = 'SETTLEMENT'
            )
    ) as cash_received;

-- Answer: the same total, added up from one row per agreement
with contract_total as (
    select
        recognition.contract_id,
        min(recognition.period_id) as first_month,
        max(recognition.period_id) as last_month,
        sum(recognition.amount) as recognised_income
    from vl.v_contract_recognition as recognition
    where recognition.owner_id = 1
        and recognition.category_code = 'broadcast_rights'
        and recognition.period_id between 202601 and 202612
    group by recognition.contract_id
)
select
    min(contract_total.first_month) as first_month,
    max(contract_total.last_month) as last_month,
    sum(contract_total.recognised_income) as broadcast_income
from contract_total;
```

Step 1 is the check from the last section. `vl.entity` lists everyone who can own money: the organiser and the 32 clubs. There are two lines: £180,000,000 is `external`, and £40,000,000 is a `distribution`.

<!-- verified-output:D07-Q01:overkill-step-1 -->
| entity_type | category_code | movement_class | income_rows | total_amount |
| --- | --- | --- | ---: | ---: |
| organiser | broadcast_rights | external | 24 | 180000000.00 |
| club | broadcast_distribution_received | distribution | 32 | 40000000.00 |

2 rows.
<!-- /verified-output -->

Step 2 opens up the agreements. `vl.v_contract_recognition` spreads each agreement evenly over its months. Three agreements end in December 2026, so their `contracted_value` and `recognised_in_2026` match. `VL-C-0002` covers 24 months, and six of them are in 2026. So only a quarter of its £240,000,000 belongs to the year.

<!-- verified-output:D07-Q01:overkill-step-2 -->
| contract_ref | start_date | end_date | contracted_value | months_in_2026 | recognised_in_2026 |
| --- | --- | --- | ---: | ---: | ---: |
| VL-C-0001 | 2026-07-01 | 2026-12-31 | 96000000.00 | 6 | 96000000.00 |
| VL-C-0002 | 2026-07-01 | 2028-06-30 | 240000000.00 | 6 | 60000000.00 |
| VL-C-0003 | 2026-07-01 | 2026-12-31 | 18000000.00 | 6 | 18000000.00 |
| VL-C-0004 | 2026-07-01 | 2026-12-31 | 6000000.00 | 6 | 6000000.00 |

4 rows.
<!-- /verified-output -->

Step 3 puts three measures side by side:

- **Contracted value** is what the agreements are worth over their whole term.
- Recognised income is the part earned in 2026.
- Cash received is what had reached the bank by the `SETTLEMENT` date.

<!-- verified-output:D07-Q01:overkill-step-3 -->
| contracted_value | recognised_in_2026 | cash_received |
| ---: | ---: | ---: |
| 360000000.00 | 180000000.00 | 172000000.00 |

1 row.
<!-- /verified-output -->

The three amounts are all different, and all are right. They answer different questions, and the Head of Media Rights asked the middle one.

The answer adds up in two stages. The CTE has one row for each agreement, and the outer query adds those rows together.

**What it costs:** three more queries, and a view that a colleague may not know. I would keep Step 3 for any meeting where someone brings another figure.

### Verified results

Both answers return one row and three columns. No order was requested.

Standard:

<!-- verified-output:D07-Q01:standard -->
| first_month | last_month | broadcast_income |
| ---: | ---: | ---: |
| 202607 | 202612 | 180000000.00 |

1 row.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D07-Q01:overkill -->
| first_month | last_month | broadcast_income |
| ---: | ---: | ---: |
| 202607 | 202612 | 180000000.00 |

1 row.
<!-- /verified-output -->

### What it means

The league earned £180,000,000 from broadcasters in 2026, all of it between July and December. That matches the budget exactly. The Head of Media Rights can use it as the starting point for the next round of talks.

It is not cash in the bank: Step 3 shows £172,000,000 received by 28 December. It is not what the league kept either, because Step 1 shows £40,000,000 shared among the clubs. December's books closed early, on 28 December, and the model counts the full month.

### Could we simplify or skip this?

**You can skip the filter on the owner if** only the organiser can hold broadcast rights. The check constraint `commercial_contract_owner_ok` guarantees it: every agreement is `club_sponsorship` for a club, or another category for the organiser. So the exact category is enough on its own.

**If that were not true,** a club's own media deal would slip into the league's total. The figure would be too high, with no error to warn you. I keep the filter anyway, because it tells the reader whose money this is.

### Try one more thing

Change the category to `'title_sponsorship'`. To verify it, compare your total with the title sponsorship line of the central budget in the [financial model](../FINANCIAL_MODEL.md#central-budget).

**You can now** total one kind of income for one owner, and explain why contracted, recognised and received amounts differ.

## D07-Q02 · Total club sponsorship, keeping every club

### Purpose

**Level:** Intermediate · **You need:** `left join` from Day 06, and `group by` from D03-Q05

> "Please list every club with its sponsorship income for 2026, lowest first. If a club has no sponsor, I still want to see it, because that's the club I should ring." — Club Partnerships Manager

The measure is recognised sponsorship income per club in GBP. An analyst keeps the clubs with none, because here the gap is the most useful part of the report.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.club` and `vl.v_income_recognised`. The category is `club_sponsorship`.
- **One row represents** one club in the answer. In the view, one row is one agreement in one month.
- **Columns to expect:** `club_id`, `club_name`, `sponsorship_income`.

**A decision before we start:** a club with no sponsorship rows shows 0.00. I call this the **zero policy**. It is fair here because every agreement is held in one register, `vl.commercial_contract`. No agreement for the year means no sponsorship income. If the register could be incomplete, a blank would mean "not known", and zero would be wrong.

### Your turn

Return all 32 clubs with their sponsorship income for 2026. Show 0.00 for a club with none. Sort by income, lowest first, then by club ID.

<details>
<summary>Hint 1</summary>

If a club has no sponsorship rows, which table can still tell you that the club exists?

</details>

<details>
<summary>Hint 2</summary>

Start from `vl.club` and left join the income, with every income rule in `on`. The total of nothing is NULL, so wrap `sum` in `coalesce`.

</details>

**Check yourself:** you should have 32 rows. Owls FC should be first, with 0.00.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    coalesce(sum(income.amount), 0.00) as sponsorship_income
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code = 'club_sponsorship'
    and income.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by sponsorship_income, club.club_id;
```

- `from vl.club as club` starts with every club, whether it has a sponsor or not.
- `left join` adds the income rows. The three rules in `on` say whose income, which kind and which months.
- `sum(income.amount)` adds up the rows that were found. For a club with none, it returns NULL.
- `coalesce(..., 0.00)` returns the first value that is not NULL. This is where the zero policy is applied. I write `0.00` so that the zero shows pence like the other amounts.
- `group by` gives one row for each club.

`coalesce` does not know whether zero is right. It replaces every NULL, whatever the reason. So I agree the policy first and write the function second.

**A common mistake:** moving the category or the month into `where`. For the club without a sponsor, both columns are NULL, so `where` removes it. You get 31 clubs and a tidy list, and the club that needs the phone call has gone. To catch it, count the clubs after the join:

```sql
select
    count(*) as rows_after_join,
    count(distinct club.club_id) as different_clubs,
    count(distinct income.owner_id) as clubs_with_sponsorship
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code = 'club_sponsorship'
    and income.period_id between 202601 and 202612;
```

`different_clubs` should be 32, and `clubs_with_sponsorship` should be 31. With the rules in `where`, both would show 31.

### Overkill solution

```sql
-- Step 1: how many clubs are there before any join?
select count(*) as clubs_before_join
from vl.club as club;

-- Step 2: what does the left join do to the rows and to the clubs?
select
    count(*) as rows_after_join,
    count(distinct club.club_id) as different_clubs,
    count(distinct income.owner_id) as clubs_with_sponsorship
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code = 'club_sponsorship'
    and income.period_id between 202601 and 202612;

-- Step 3: who found nothing, and is there any agreement on file for them?
select
    club.club_id,
    club.club_name,
    (
        select count(*)
        from vl.commercial_contract as contract
        where contract.owner_id = club.club_id
    ) as agreements_on_file
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code = 'club_sponsorship'
    and income.period_id between 202601 and 202612
where income.owner_id is null
order by club.club_id;

-- Answer: the same list, with sponsorship at one row per club before the join
with sponsorship as (
    select
        recognition.owner_id as club_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
)
select
    club.club_id,
    club.club_name,
    coalesce(sponsorship.sponsorship_income, 0.00) as sponsorship_income
from vl.club as club
left join sponsorship
    on sponsorship.club_id = club.club_id
order by
    coalesce(sponsorship.sponsorship_income, 0.00),
    club.club_id;
```

Step 1 counts the clubs before any join. There are 32.

<!-- verified-output:D07-Q02:overkill-step-1 -->
| clubs_before_join |
| ---: |
| 32 |

1 row.
<!-- /verified-output -->

Step 2 is the check from the last section. This time the row count rises from 32 to 1,416, because a club has one row for each agreement and month. That is expected. What must not change is the number of different clubs, and it is still 32.

<!-- verified-output:D07-Q02:overkill-step-2 -->
| rows_after_join | different_clubs | clubs_with_sponsorship |
| ---: | ---: | ---: |
| 1416 | 32 | 31 |

1 row.
<!-- /verified-output -->

Step 3 is an anti-join. It finds the club that matched nothing, then counts its agreements in the whole register, for any year. A zero there supports the policy: the club has no sponsor, and I have not simply lost its rows.

<!-- verified-output:D07-Q02:overkill-step-3 -->
| club_id | club_name | agreements_on_file |
| ---: | --- | ---: |
| 408 | Owls FC | 0 |

1 row.
<!-- /verified-output -->

The answer adds up the sponsorship before the join. The CTE has one row for each club with a sponsor, so the join can match each club once at most. Here the row count stays at 32 all the way through, which is easier to check.

**What it costs:** three more queries and a CTE. Adding up first is a habit worth keeping, because the next exercise brings in a second source.

### Verified results

Both answers return 32 rows and three columns in the same sequence, sorted by `sponsorship_income` with the lowest first, then by `club_id`. The previews show the ten lowest.

Standard:

<!-- verified-output:D07-Q02:standard -->
| club_id | club_name | sponsorship_income |
| ---: | --- | ---: |
| 408 | Owls FC | 0.00 |
| 305 | Roten Bullen FC | 600000.00 |
| 406 | Sang et Or FC | 5605000.00 |
| 407 | Mørkeblå FC | 6306666.66 |
| 405 | Athletiker FC | 7098333.34 |
| 402 | Belasí FC | 7176666.66 |
| 404 | Kitrinomavri FC | 8355000.00 |
| 304 | Partenopei FC | 8578333.34 |
| 302 | Dogues FC | 9578333.34 |
| 401 | Sešívaní FC | 9670000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D07-Q02:overkill -->
| club_id | club_name | sponsorship_income |
| ---: | --- | ---: |
| 408 | Owls FC | 0.00 |
| 305 | Roten Bullen FC | 600000.00 |
| 406 | Sang et Or FC | 5605000.00 |
| 407 | Mørkeblå FC | 6306666.66 |
| 405 | Athletiker FC | 7098333.34 |
| 402 | Belasí FC | 7176666.66 |
| 404 | Kitrinomavri FC | 8355000.00 |
| 304 | Partenopei FC | 8578333.34 |
| 302 | Dogues FC | 9578333.34 |
| 401 | Sešívaní FC | 9670000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Owls FC (408) earned nothing from sponsors in 2026. Roten Bullen FC (305) comes next, with £600,000 from a single agreement. The third club, Sang et Or FC (406), has more than nine times as much.

The partnerships manager now knows whom to ring first, and that the first two calls are different. One club needs a first sponsor, and the other needs a second.

A low figure does not show that a club is badly run. It says nothing about shirt sales, tickets or the size of the town.

### Could we simplify or skip this?

**You can skip the left join and `coalesce` if** every club must have a sponsor. No rule in this database says so, and Owls FC shows that it is not true. An inner join would be shorter and wrong.

**What you can skip** is a filter to leave out the organiser. The check constraint `commercial_contract_owner_ok` means that `club_sponsorship` never belongs to owner 1, and starting from `vl.club` leaves the organiser out as well.

**If that rule were not there,** a league agreement could be stored as club sponsorship. It would match no club, so it would drop out of this report without a sound. A comparison with the total for the category would show it.

### Try one more thing

Add `count(income.source_key) as agreement_months` after the income. It counts one for each agreement in each month. To verify it, check that Owls FC shows 0 and Roten Bullen FC shows 12.

**You can now** keep a club with no income in the report, and explain when a blank may become a zero.

## D07-Q03 · Compare commercial streams by club

### Purpose

**Level:** Intermediate · **You need:** `left join` and `coalesce` from D07-Q02

> "For each club in 2026, I'd like sponsorship and merchandise side by side, with the two added together. Please tell me if any club's figures aren't complete." — Commercial Director

The measure is recognised commercial income per club in GBP, split into two streams. An analyst puts streams side by side to see which clubs depend on sponsors and which depend on their supporters.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised`, `vl.club`, `vl.club_return` and `vl.finance_category`.
- **One row represents** one club in the answer.
- **Columns to expect:** `club_id`, `club_name`, `sponsorship_income`, `merchandise_income`, `commercial_income`, `missing_months`.

**Two decisions before we start:**

- **What counts as commercial.** The column `is_commercial` in `vl.finance_category` marks the categories. For a club, they are `club_sponsorship` and `merchandise`. Tickets, domestic operations and payments from the league are not commercial income.
- **What counts as complete.** Sponsorship comes from the register of agreements. Merchandise comes from a monthly return that each club sends. If a return is `missing`, that month is unknown, so I count the missing months beside the total.

### Your turn

Return one row for each club with both streams, their total and the number of missing monthly returns in 2026. Sort by club name.

<details>
<summary>Hint 1</summary>

Both streams are in the same view, on different rows. What tells them apart?

</details>

<details>
<summary>Hint 2</summary>

Join the view once, for both categories. Then use `sum(...) filter (where ...)` twice, once for each stream. Look up the missing months with a subquery.

</details>

**Check yourself:** you should have 32 rows. On every row, the first two amounts should add up to the third.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    coalesce(
        sum(income.amount) filter (where income.category_code = 'club_sponsorship'), 0.00
    ) as sponsorship_income,
    coalesce(
        sum(income.amount) filter (where income.category_code = 'merchandise'), 0.00
    ) as merchandise_income,
    coalesce(sum(income.amount), 0.00) as commercial_income,
    (
        select count(*)
        from vl.club_return as monthly
        where monthly.club_id = club.club_id
            and monthly.period_id between 202601 and 202612
            and monthly.return_status = 'missing'
    ) as missing_months
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code in ('club_sponsorship', 'merchandise')
    and income.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by club.club_name;
```

- `category_code in (...)` in the `on` clause limits the join to the two agreed categories.
- `sum(income.amount) filter (where ...)` adds up only the rows of one stream. This is **conditional aggregation**: several totals from one set of rows, each with its own test. You have already used `filter` with `count`.
- `coalesce(..., 0.00)` applies the zero policy to each stream.
- `coalesce(sum(income.amount), 0.00)` has no filter, so it adds up both streams.
- The subquery counts the club's returns marked `missing`. It gives one number for each club, so it cannot repeat any income.

The two streams are now at a **common grain**: one figure per club for the same 12 months. Only then does it make sense to compare them or add them together.

**A common mistake:** treating the streams as two lists and joining them on the club before adding up. Each sponsorship row then meets each merchandise row. This is called a **fan-out**: a join that repeats rows because the other side has many matches. With 12 months of merchandise, every pound of sponsorship is counted 12 times. The query runs without an error, and the totals simply look like big football numbers. To catch it, count the rows in each list and after the join, as Step 2 does below. The join should not produce more rows than the longer list.

### Overkill solution

```sql
-- Step 1: which income categories count as commercial, and where do they live?
select
    category.category_code,
    category.is_commercial,
    category.source_table
from vl.finance_category as category
where category.direction = 'income'
order by
    category.is_commercial desc,
    category.category_code;

-- Step 2: for one club, what would happen if I joined the two raw lists?
with sponsorship_row as (
    select
        recognition.owner_id as club_id,
        recognition.amount
    from vl.v_contract_recognition as recognition
    where recognition.owner_id = 101
        and recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
),
merchandise_row as (
    select
        monthly.club_id,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.club_id = 101
        and monthly.category_code = 'merchandise'
        and monthly.period_id between 202601 and 202612
)
select
    (
        select count(*)
        from sponsorship_row
    ) as sponsorship_rows,
    (
        select count(*)
        from merchandise_row
    ) as merchandise_rows,
    (
        select count(*)
        from sponsorship_row
        inner join merchandise_row
            on merchandise_row.club_id = sponsorship_row.club_id
    ) as rows_if_joined;

-- Step 3: once each stream is added up, is there one row per club?
with sponsorship as (
    select
        recognition.owner_id as club_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
),
merchandise as (
    select
        monthly.club_id,
        sum(monthly.amount) as merchandise_income
    from vl.club_monthly_income as monthly
    where monthly.category_code = 'merchandise'
        and monthly.period_id between 202601 and 202612
    group by monthly.club_id
)
select
    count(*) as rows_after_joins,
    count(distinct club.club_id) as different_clubs,
    count(sponsorship.club_id) as clubs_with_sponsorship,
    count(merchandise.club_id) as clubs_with_merchandise
from vl.club as club
left join sponsorship
    on sponsorship.club_id = club.club_id
left join merchandise
    on merchandise.club_id = club.club_id;

-- Step 4: do the two streams add up to the commercial total?
with figure as (
    select
        (
            select sum(recognition.amount)
            from vl.v_contract_recognition as recognition
            where recognition.category_code = 'club_sponsorship'
                and recognition.period_id between 202601 and 202612
        ) as sponsorship_income,
        (
            select sum(monthly.amount)
            from vl.club_monthly_income as monthly
            where monthly.category_code = 'merchandise'
                and monthly.period_id between 202601 and 202612
        ) as merchandise_income,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            inner join vl.finance_category as category
                on category.category_code = income.category_code
            where category.is_commercial
                and income.owner_id <> 1
                and income.period_id between 202601 and 202612
        ) as control_total
)
select
    figure.sponsorship_income,
    figure.merchandise_income,
    figure.control_total,
    figure.sponsorship_income + figure.merchandise_income - figure.control_total as difference
from figure;

-- Answer: the same comparison, joining three lists that each have one row per club
with sponsorship as (
    select
        recognition.owner_id as club_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
),
merchandise as (
    select
        monthly.club_id,
        sum(monthly.amount) as merchandise_income
    from vl.club_monthly_income as monthly
    where monthly.category_code = 'merchandise'
        and monthly.period_id between 202601 and 202612
    group by monthly.club_id
),
missing_return as (
    select
        monthly.club_id,
        count(*) as missing_months
    from vl.club_return as monthly
    where monthly.return_status = 'missing'
        and monthly.period_id between 202601 and 202612
    group by monthly.club_id
)
select
    club.club_id,
    club.club_name,
    coalesce(sponsorship.sponsorship_income, 0.00) as sponsorship_income,
    coalesce(merchandise.merchandise_income, 0.00) as merchandise_income,
    coalesce(sponsorship.sponsorship_income, 0.00)
        + coalesce(merchandise.merchandise_income, 0.00) as commercial_income,
    coalesce(missing_return.missing_months, 0) as missing_months
from vl.club as club
left join sponsorship
    on sponsorship.club_id = club.club_id
left join merchandise
    on merchandise.club_id = club.club_id
left join missing_return
    on missing_return.club_id = club.club_id
order by club.club_name;
```

Step 1 shows the 11 income categories, whether each one is commercial, and the one table that should supply it. Four are commercial. Two of those, `title_sponsorship` and `commercial_partnership`, belong to the organiser, and `commercial_contract_owner_ok` keeps them away from clubs. The preview leaves out the last row, `venue_hire_received`, which is not commercial.

<!-- verified-output:D07-Q03:overkill-step-1 -->
| category_code | is_commercial | source_table |
| --- | --- | --- |
| club_sponsorship | t | commercial_contract |
| commercial_partnership | t | commercial_contract |
| merchandise | t | club_monthly_income |
| title_sponsorship | t | commercial_contract |
| broadcast_distribution_received | f | internal_transfer |
| broadcast_rights | f | commercial_contract |
| domestic_operations | f | club_monthly_income |
| licensing | f | commercial_contract |
| prize_award_received | f | settlement_obligation |
| ticketing | f | ticket_sale |

First 10 of 11 rows.
<!-- /verified-output -->

Step 2 tests the mistake on one club, Roten FC (101). Each source is shown at its own grain: one row per agreement and month for sponsorship, and one row per month for merchandise. The third number is the first two multiplied together: 48 × 12 = 576.

<!-- verified-output:D07-Q03:overkill-step-2 -->
| sponsorship_rows | merchandise_rows | rows_if_joined |
| ---: | ---: | ---: |
| 48 | 12 | 576 |

1 row.
<!-- /verified-output -->

Step 3 adds up each stream first, then joins. There are 32 rows and 32 clubs, so nothing was multiplied. One club has no sponsorship, and every club has some merchandise.

<!-- verified-output:D07-Q03:overkill-step-3 -->
| rows_after_joins | different_clubs | clubs_with_sponsorship | clubs_with_merchandise |
| ---: | ---: | ---: | ---: |
| 32 | 32 | 31 | 32 |

1 row.
<!-- /verified-output -->

Step 4 is a **reconciliation**: a check that two routes to the same figure agree. The parts come from `vl.v_contract_recognition` and `vl.club_monthly_income`, which both feed the reporting view. The **control total**, which is a trusted figure to compare with, comes from the reporting view itself and the `is_commercial` flag. The difference is 0.00, so the two routes agree.

<!-- verified-output:D07-Q03:overkill-step-4 -->
| sponsorship_income | merchandise_income | control_total | difference |
| ---: | ---: | ---: | ---: |
| 670478333.34 | 327932906.13 | 998411239.47 | 0.00 |

1 row.
<!-- /verified-output -->

The answer joins three lists to the clubs: sponsorship, merchandise and missing returns. Each has one row per club at most, so no join can repeat an amount.

**What it costs:** four more queries, and three CTEs to maintain. You need this shape when the sources are in different tables. While one view holds both streams, Standard is shorter and just as safe.

### Verified results

Both answers return 32 rows and six columns in the same sequence, sorted by `club_name` from A to Z. The previews stop at the tenth club, Gunners FC.

Standard:

<!-- verified-output:D07-Q03:standard -->
| club_id | club_name | sponsorship_income | merchandise_income | commercial_income | missing_months |
| ---: | --- | ---: | ---: | ---: | ---: |
| 405 | Athletiker FC | 7098333.34 | 3894938.88 | 10993272.22 | 0 |
| 402 | Belasí FC | 7176666.66 | 3137352.74 | 10314019.40 | 0 |
| 108 | Blaugrana FC | 32963333.34 | 12754048.50 | 45717381.84 | 0 |
| 207 | Blauw-Zwart FC | 14471666.66 | 7773987.40 | 22245654.06 | 0 |
| 106 | Citizens FC | 54963333.34 | 18095665.53 | 73058998.87 | 0 |
| 302 | Dogues FC | 9578333.34 | 5382216.49 | 14960549.83 | 0 |
| 205 | Dragões FC | 13075000.00 | 8147242.24 | 21222242.24 | 0 |
| 202 | Giallorossi FC | 15193333.34 | 14096179.68 | 29289513.02 | 0 |
| 303 | Gule Horde FC | 21760000.00 | 7150118.76 | 28910118.76 | 0 |
| 107 | Gunners FC | 36231666.66 | 15603790.37 | 51835457.03 | 0 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D07-Q03:overkill -->
| club_id | club_name | sponsorship_income | merchandise_income | commercial_income | missing_months |
| ---: | --- | ---: | ---: | ---: | ---: |
| 405 | Athletiker FC | 7098333.34 | 3894938.88 | 10993272.22 | 0 |
| 402 | Belasí FC | 7176666.66 | 3137352.74 | 10314019.40 | 0 |
| 108 | Blaugrana FC | 32963333.34 | 12754048.50 | 45717381.84 | 0 |
| 207 | Blauw-Zwart FC | 14471666.66 | 7773987.40 | 22245654.06 | 0 |
| 106 | Citizens FC | 54963333.34 | 18095665.53 | 73058998.87 | 0 |
| 302 | Dogues FC | 9578333.34 | 5382216.49 | 14960549.83 | 0 |
| 205 | Dragões FC | 13075000.00 | 8147242.24 | 21222242.24 | 0 |
| 202 | Giallorossi FC | 15193333.34 | 14096179.68 | 29289513.02 | 0 |
| 303 | Gule Horde FC | 21760000.00 | 7150118.76 | 28910118.76 | 0 |
| 107 | Gunners FC | 36231666.66 | 15603790.37 | 51835457.03 | 0 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Read Citizens FC (106) across: £54,963,333.34 from sponsors, £18,095,665.53 from merchandise, and £73,058,998.87 together. Its sponsors bring in about three times as much as its merchandise. For Giallorossi FC (202) the two streams are nearly level.

Losing a sponsor could hurt a club like Citizens FC more. The Commercial Director can start with such clubs when agreements come up for renewal.

Kanaryalar FC (307), twelfth in your own list, needs a note. It is the only club with a missing month. Its return for August 2026 has not arrived, so its merchandise covers 11 months and its total is only what has been recorded so far. Owls FC (408) is different. It sent a `nil` return for June, which confirms that it had nothing to report. That is a real zero, so its `missing_months` is 0.

### Could we simplify or skip this?

**You can skip Steps 2 and 3 if** both streams come from one view with one row for each piece of income. That is what Standard does. Two checks in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) support it: `proof_2_source_keys_unique` finds no repeated row, and `proof_3_category_has_one_source` finds no category supplied by two tables.

**If that were not true,** an amount could arrive twice from two tables, and both streams would still look believable. Keep the reconciliation in Step 4 for any report that goes outside the team. It takes one row to read.

### Try one more thing

Show only the clubs that earn more from merchandise than from sponsorship. Add these two lines between `group by` and `order by`:

```sql
having coalesce(sum(income.amount) filter (where income.category_code = 'merchandise'), 0.00)
    > coalesce(sum(income.amount) filter (where income.category_code = 'club_sponsorship'), 0.00)
```

To verify it, check that you have two rows, Owls FC and Roten Bullen FC, and that merchandise is the larger amount on both. If you leave out `coalesce`, Owls FC disappears, because a comparison with NULL is never true.

**You can now** put two streams on one row per club, and explain why each one must be added up before two lists are joined.

## D07-Q04 · Find the leading commercial earners

### Purpose

**Level:** Intermediate · **You need:** the commercial total from D07-Q03, and CTEs from Day 06

> "Who were our ten biggest commercial earners among the clubs in 2026, and how far was each one behind the leader? I call a lead clear when second place is at least 15% lower." — Commercial Director

The measure is recognised commercial income per club in GBP, and the distance from the highest. An analyst shows the distance beside the order, because a list of names makes every step look the same size.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised` and `vl.club`.
- **One row represents** one club, for the ten clubs with the highest totals.
- **Columns to expect:** `club_id`, `club_name`, `commercial_income`, `behind_leader`.

### Your turn

Return the ten clubs with the highest commercial income, and the amount by which each is behind the first. Sort by income, highest first, then by club ID. Then decide whether the lead is clear.

<details>
<summary>Hint 1</summary>

You need each club's total before you can find the highest total. What should one row represent after the first step?

</details>

<details>
<summary>Hint 2</summary>

Put the totals in a CTE. Then read the CTE twice: once for the list, and once in a subquery for the maximum.

</details>

**Check yourself:** you should have ten rows, and the first should be 0.00 behind. Multiply the first total by 0.85. If second place is at or below that line, the lead is clear.

### Standard solution

```sql
with club_total as (
    select
        owner_id as club_id,
        sum(amount) as commercial_income
    from vl.v_income_recognised
    where category_code in ('club_sponsorship', 'merchandise')
        and period_id between 202601 and 202612
    group by owner_id
)
select
    club_total.club_id,
    club.club_name,
    club_total.commercial_income,
    (
        select max(every_club.commercial_income)
        from club_total as every_club
    ) - club_total.commercial_income as behind_leader
from club_total
inner join vl.club as club
    on club.club_id = club_total.club_id
order by club_total.commercial_income desc, club_total.club_id
limit 10;
```

- `with club_total as (...)` is a CTE, as in the Overkill answer to D06-Q02. It builds one row for each club, with its commercial total for the year.
- The subquery in brackets finds the highest total. It reads the same CTE under another alias, `every_club`.
- Subtracting the club's own total gives the distance in pounds.
- `inner join vl.club` adds the name. Every owner in the CTE is a club, so no row is lost.
- `order by club_total.commercial_income desc, club_total.club_id` is a **stable sort**: the last column is unique, so the order is the same on every run.
- `limit 10` keeps ten rows after the sort.

A club with no commercial income would be missing from the CTE. That does not matter here: Step 1 below finds all 32 clubs in it.

**A common mistake:** letting `limit` cut through a tie. Suppose 10th and 11th place had the same total. One club would be left out only because of its ID, and the list would not say so. To catch it, look at both sides of the cut, as in D01-Q05:

```sql
select
    income.owner_id as club_id,
    sum(income.amount) as commercial_income
from vl.v_income_recognised as income
where income.category_code in ('club_sponsorship', 'merchandise')
    and income.period_id between 202601 and 202612
group by income.owner_id
order by commercial_income desc, club_id
limit 2 offset 9;
```

If the two amounts match, show both clubs and say that they tie. The club ID keeps the order steady. It does not make one club better than the other.

### Overkill solution

```sql
-- Step 1: do any two clubs have the same total?
with club_total as (
    select
        income.owner_id as club_id,
        sum(income.amount) as commercial_income
    from vl.v_income_recognised as income
    where income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202601 and 202612
    group by income.owner_id
)
select
    count(*) as clubs,
    count(distinct club_total.commercial_income) as different_totals
from club_total;

-- Step 2: what is on either side of the cut, in 10th and 11th place?
select
    income.owner_id as club_id,
    sum(income.amount) as commercial_income
from vl.v_income_recognised as income
where income.category_code in ('club_sponsorship', 'merchandise')
    and income.period_id between 202601 and 202612
group by income.owner_id
order by commercial_income desc, club_id
limit 2 offset 9;

-- Step 3: is first place clear of second by the 15% rule?
with club_total as (
    select
        income.owner_id as club_id,
        sum(income.amount) as commercial_income
    from vl.v_income_recognised as income
    where income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202601 and 202612
    group by income.owner_id
),
top_two as (
    select club_total.commercial_income
    from club_total
    order by club_total.commercial_income desc, club_total.club_id
    limit 2
)
select
    max(top_two.commercial_income) as first_place,
    min(top_two.commercial_income) as second_place,
    round(max(top_two.commercial_income) * 0.85, 2) as clear_line,
    case
        when min(top_two.commercial_income) <= max(top_two.commercial_income) * 0.85
            then 'clear lead'
        else 'close'
    end as verdict
from top_two;

-- Step 4: could a missing return change the list?
select
    club.club_id,
    club.club_name,
    count(*) as missing_months,
    (
        select sum(income.amount)
        from vl.v_income_recognised as income
        where income.owner_id = club.club_id
            and income.category_code in ('club_sponsorship', 'merchandise')
            and income.period_id between 202601 and 202612
    ) as recorded_so_far
from vl.club_return as monthly
inner join vl.club as club
    on club.club_id = monthly.club_id
where monthly.return_status = 'missing'
    and monthly.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by club.club_id;

-- Answer: the same ten, choosing the streams by their commercial flag
with club_stream as (
    select
        income.owner_id as club_id,
        income.category_code,
        sum(income.amount) as stream_income
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where category.is_commercial
        and income.owner_id <> 1
        and income.period_id between 202601 and 202612
    group by
        income.owner_id,
        income.category_code
),
club_total as (
    select
        club_stream.club_id,
        sum(club_stream.stream_income) as commercial_income
    from club_stream
    group by club_stream.club_id
),
leader as (
    select max(club_total.commercial_income) as leader_income
    from club_total
)
select
    club_total.club_id,
    club.club_name,
    club_total.commercial_income,
    leader.leader_income - club_total.commercial_income as behind_leader
from club_total
cross join leader
inner join vl.club as club
    on club.club_id = club_total.club_id
order by
    club_total.commercial_income desc,
    club_total.club_id
limit 10;
```

Step 1 looks for ties anywhere in the list. Both numbers are 32, so every club has a different total.

<!-- verified-output:D07-Q04:overkill-step-1 -->
| clubs | different_totals |
| ---: | ---: |
| 32 | 32 |

1 row.
<!-- /verified-output -->

Step 2 is the check from the last section. The first row is Reds FC (104), the last club in the answer. The next club is £3,632,686.14 lower, so the cut does not fall on a tie.

<!-- verified-output:D07-Q04:overkill-step-2 -->
| club_id | commercial_income |
| ---: | ---: |
| 104 | 37853228.01 |
| 203 | 34220541.87 |

2 rows.
<!-- /verified-output -->

Step 3 applies the director's rule. `clear_line` is 85% of first place, and second place must be on it or below it. Second place is well below it. The rule came with the request, so I cannot bend it to suit the figures.

<!-- verified-output:D07-Q04:overkill-step-3 -->
| first_place | second_place | clear_line | verdict |
| ---: | ---: | ---: | --- |
| 121000000.00 | 77803274.84 | 102850000.00 | clear lead |

1 row.
<!-- /verified-output -->

Step 4 asks whether missing information could change the list. It shows each club with a missing return in 2026, and what is recorded so far. Kanaryalar FC is £13,420,887.58 behind 10th place in Step 2. One month of merchandise would have to fill that gap, which is more than half of all it has recorded for the year. I do not expect the list to change.

<!-- verified-output:D07-Q04:overkill-step-4 -->
| club_id | club_name | missing_months | recorded_so_far |
| ---: | --- | ---: | ---: |
| 307 | Kanaryalar FC | 1 | 24432340.43 |

1 row.
<!-- /verified-output -->

The answer chooses the streams by the `is_commercial` flag and not by a typed list. The flag also covers the organiser's own agreements, so `owner_id <> 1` leaves those out. Today the ten rows would be the same without it. In a year when the organiser earned more than any club, `behind_leader` would be measured from the wrong place. `cross join leader` puts the leader's total beside every club. A **cross join** pairs every row with every row. That is safe only because `leader` has a single row.

**What it costs:** four more queries and three CTEs. The flag is worth having if the list of commercial categories might grow. Step 4 is the one I would keep for a ranking that others will quote.

### Verified results

Both answers return ten rows and four columns in the same sequence, sorted by `commercial_income` with the highest first, then by `club_id`.

Standard:

<!-- verified-output:D07-Q04:standard -->
| club_id | club_name | commercial_income | behind_leader |
| ---: | --- | ---: | ---: |
| 101 | Roten FC | 121000000.00 | 0.00 |
| 102 | Merengues FC | 77803274.84 | 43196725.16 |
| 106 | Citizens FC | 73058998.87 | 47941001.13 |
| 103 | Rouge-et-Bleu FC | 70972593.26 | 50027406.74 |
| 107 | Gunners FC | 51835457.03 | 69164542.97 |
| 105 | Nerazzurri FC | 51611311.84 | 69388688.16 |
| 108 | Blaugrana FC | 45717381.84 | 75282618.16 |
| 206 | Red Devils FC | 45315770.04 | 75684229.96 |
| 201 | Schwarzgelben FC | 39110611.98 | 81889388.02 |
| 104 | Reds FC | 37853228.01 | 83146771.99 |

10 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D07-Q04:overkill -->
| club_id | club_name | commercial_income | behind_leader |
| ---: | --- | ---: | ---: |
| 101 | Roten FC | 121000000.00 | 0.00 |
| 102 | Merengues FC | 77803274.84 | 43196725.16 |
| 106 | Citizens FC | 73058998.87 | 47941001.13 |
| 103 | Rouge-et-Bleu FC | 70972593.26 | 50027406.74 |
| 107 | Gunners FC | 51835457.03 | 69164542.97 |
| 105 | Nerazzurri FC | 51611311.84 | 69388688.16 |
| 108 | Blaugrana FC | 45717381.84 | 75282618.16 |
| 206 | Red Devils FC | 45315770.04 | 75684229.96 |
| 201 | Schwarzgelben FC | 39110611.98 | 81889388.02 |
| 104 | Reds FC | 37853228.01 | 83146771.99 |

10 rows.
<!-- /verified-output -->

### What it means

Roten FC (101) leads with £121,000,000. Merengues FC (102) is second with £77,803,274.84, which is 35.7% lower. By the director's rule, the lead is clear. The director can describe Roten FC as the leading commercial club of 2026 without adding a footnote.

Now look further down the list, where some neighbours are close together. Gunners FC and Nerazzurri FC, in fifth and sixth place, are only £224,145.19 apart. Do not build a decision on one place there, because a single agreement could swap them.

The list ranks income, not profit. It leaves out tickets, domestic operations, payments from the league and every cost.

### Could we simplify or skip this?

**You can skip the join to `vl.finance_category`, and type the two categories, if** a club can have no other commercial stream. The flags in that table mark only these two club streams as commercial. Three check constraints limit what else a club can have:

- `commercial_contract_owner_ok` allows a club only `club_sponsorship` agreements.
- `club_monthly_income_category_ok` allows only `merchandise` and `domestic_operations`.
- `commercial_contract_category_ok` stops new kinds of agreement from being added without a change to the rule.

**If someone added a new stream and changed those rules,** the typed list would leave it out with no error. The ranking could then be wrong. The version with the flag would pick it up, as long as the new category was marked commercial.

You cannot skip the second sort column. No rule stops two clubs from earning the same amount.

### Try one more thing

Rank the clubs on sponsorship alone, by removing `'merchandise'` from the list in the CTE. To verify it, compare the first club's total with its `sponsorship_income` in D07-Q03. The first club is still Roten FC.

**You can now** rank clubs in an order that is the same on every run, and explain when a gap between two of them means something.

## D07-Q05 · Show each stream as a share of the total

### Purpose

**Level:** Intermediate · **You need:** conditional aggregation from D07-Q03, and `case` from Day 05

> "I need a baseline for 2025, the year before the league began. What share of each club's commercial income came from sponsorship, and what share from merchandise? Put the clubs with no share at the top, with the reason, then the lowest sponsorship share first." — Commercial Planning Analyst

The measure is each stream as a percentage of the club's commercial income for January to December 2025. An analyst uses shares to compare a large club with a small one, because pounds alone would only show which is larger.

### Before you start

- **Data:** the clean installed database. Note the year: this exercise uses 2025.
- **Open:** `vl.v_income_recognised`, `vl.club` and `vl.club_return`.
- **One row represents** one club in 2025.
- **Columns to expect:** `club_id`, `club_name`, `commercial_income`, `sponsorship_pct`, `merchandise_pct`, `share_status`.

**Three decisions before we start:**

- **The denominator** is sponsorship plus merchandise, and nothing else.
- **A club that earned nothing** has a total of 0.00 and no share. Dividing by zero has no answer, so I show NULL.
- **A club with a missing return** has an unknown total. I show NULL for the total and for both shares.

### Your turn

Return one row for each club with its commercial income, its two shares to one decimal place, and a status. Use `Return missing`, `No commercial income` or `Complete`. Sort by sponsorship share, with NULL first, then by club ID.

<details>
<summary>Hint 1</summary>

Two clubs have no share to show, for two different reasons. Which table tells you which is which?

</details>

<details>
<summary>Hint 2</summary>

Work out both streams and the total in a CTE. Then divide by `nullif(commercial_income, 0)`, and round at the end.

</details>

**Check yourself:** you should have 32 rows. The first two should have no shares, with different reasons. Owls FC should show 0.0 and 100.0.

### Standard solution

```sql
with club_year as (
    select
        club.club_id,
        club.club_name,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'club_sponsorship'), 0.00
        ) as sponsorship_income,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'merchandise'), 0.00
        ) as merchandise_income,
        case
            when (
                select count(*)
                from vl.club_return as monthly
                where monthly.club_id = club.club_id
                    and monthly.period_id between 202501 and 202512
                    and monthly.return_status = 'missing'
            ) = 0 then coalesce(sum(income.amount), 0.00)
        end as commercial_income
    from vl.club as club
    left join vl.v_income_recognised as income
        on income.owner_id = club.club_id
        and income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202501 and 202512
    group by
        club.club_id,
        club.club_name
)
select
    club_id,
    club_name,
    commercial_income,
    round(100 * sponsorship_income / nullif(commercial_income, 0), 1) as sponsorship_pct,
    round(100 * merchandise_income / nullif(commercial_income, 0), 1) as merchandise_pct,
    case
        when commercial_income is null then 'Return missing'
        when commercial_income = 0 then 'No commercial income'
        else 'Complete'
    end as share_status
from club_year
order by sponsorship_pct nulls first, club_id;
```

- The CTE has one row for each club. It uses the same conditional aggregation as D07-Q03, with the months of 2025.
- `case when (...) = 0 then ... end` gives a total only if no monthly return is missing. With no `else`, the result is otherwise NULL.
- `nullif(commercial_income, 0)` returns NULL when the total is zero, and the total itself when it is not. Dividing by NULL gives NULL. Dividing by zero gives an error, and one such club would stop the whole report.
- `100 * sponsorship_income / ...` multiplies first and divides second. The amounts are decimals, so the pennies and the fraction are kept.
- `round(..., 1)` comes last, so only the displayed figure is rounded.
- `nulls first` puts the clubs with no share at the top. In an ascending sort, PostgreSQL would otherwise put them last.

**A common mistake:** dividing by the wrong total. If you leave the category rule out of the join, `sum(income.amount)` also includes domestic operations, which is all the business a club does outside the league. The shares come out too small, and they can still look reasonable. To catch it, add the two shares together. They should come to 100 for every club that has them. Step 3 below does this for the whole list.

### Overkill solution

```sql
-- Step 1: does the type of number change a division?
select
    1 / 3 as whole_number_division,
    round(1.0 / 3, 4) as decimal_division;

-- Step 2: which clubs did not send a normal return, and for how many months?
select
    club.club_id,
    club.club_name,
    monthly.return_status,
    count(*) as months
from vl.club_return as monthly
inner join vl.club as club
    on club.club_id = monthly.club_id
where monthly.period_id between 202501 and 202512
    and monthly.return_status <> 'submitted'
group by
    club.club_id,
    club.club_name,
    monthly.return_status
order by club.club_id;

-- Step 3: do the two shares add up to 100, before and after rounding?
with club_stream as (
    select
        income.owner_id as club_id,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'club_sponsorship'), 0.00
        ) as sponsorship_income,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'merchandise'), 0.00
        ) as merchandise_income,
        sum(income.amount) as commercial_income
    from vl.v_income_recognised as income
    where income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202501 and 202512
    group by income.owner_id
),
club_share as (
    select
        club_stream.club_id,
        100 * club_stream.sponsorship_income
            / nullif(club_stream.commercial_income, 0) as sponsorship_share,
        100 * club_stream.merchandise_income
            / nullif(club_stream.commercial_income, 0) as merchandise_share
    from club_stream
)
select
    count(*) as clubs_with_shares,
    round(min(club_share.sponsorship_share + club_share.merchandise_share), 6) as lowest_sum,
    round(max(club_share.sponsorship_share + club_share.merchandise_share), 6) as highest_sum,
    count(*) filter (
        where round(club_share.sponsorship_share, 1)
            + round(club_share.merchandise_share, 1) <> 100
    ) as clubs_off_after_rounding
from club_share;

-- Answer: the same shares, from one row per club and stream
with club_stream as (
    select
        income.owner_id as club_id,
        income.category_code,
        sum(income.amount) as stream_income
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where category.is_commercial
        and income.owner_id <> 1
        and income.period_id between 202501 and 202512
    group by
        income.owner_id,
        income.category_code
),
missing_return as (
    select
        monthly.club_id,
        count(*) as missing_months
    from vl.club_return as monthly
    where monthly.return_status = 'missing'
        and monthly.period_id between 202501 and 202512
    group by monthly.club_id
),
club_year as (
    select
        club.club_id,
        club.club_name,
        coalesce(sponsorship.stream_income, 0.00) as sponsorship_income,
        coalesce(merchandise.stream_income, 0.00) as merchandise_income,
        case
            when missing_return.club_id is null
                then coalesce(sponsorship.stream_income, 0.00)
                    + coalesce(merchandise.stream_income, 0.00)
        end as commercial_income
    from vl.club as club
    left join club_stream as sponsorship
        on sponsorship.club_id = club.club_id
        and sponsorship.category_code = 'club_sponsorship'
    left join club_stream as merchandise
        on merchandise.club_id = club.club_id
        and merchandise.category_code = 'merchandise'
    left join missing_return
        on missing_return.club_id = club.club_id
)
select
    club_year.club_id,
    club_year.club_name,
    club_year.commercial_income,
    round(
        100 * club_year.sponsorship_income / nullif(club_year.commercial_income, 0), 1
    ) as sponsorship_pct,
    round(
        100 * club_year.merchandise_income / nullif(club_year.commercial_income, 0), 1
    ) as merchandise_pct,
    case
        when club_year.commercial_income is null then 'Return missing'
        when club_year.commercial_income = 0 then 'No commercial income'
        else 'Complete'
    end as share_status
from club_year
order by
    sponsorship_pct nulls first,
    club_year.club_id;
```

Step 1 repeats the warning from D03-Q03. When both sides are whole numbers, PostgreSQL drops the fraction, so one divided by three is zero. One decimal point is enough to change that. Our amounts are `numeric`, an exact decimal type, so they are safe.

<!-- verified-output:D07-Q05:overkill-step-1 -->
| whole_number_division | decimal_division |
| ---: | ---: |
| 0 | 0.3333 |

1 row.
<!-- /verified-output -->

Step 2 separates the two reasons for having no share. A `nil` return says "we had nothing", and a `missing` return says nothing at all. There is one club of each kind, for all 12 months.

<!-- verified-output:D07-Q05:overkill-step-2 -->
| club_id | club_name | return_status | months |
| ---: | --- | --- | ---: |
| 307 | Kanaryalar FC | missing | 12 |
| 406 | Sang et Or FC | nil | 12 |

2 rows.
<!-- /verified-output -->

Step 3 adds the two shares together for the 30 clubs that have them. Before rounding, the lowest and highest sums are both 100. The last column counts the clubs whose rounded shares do not add up to 100, and here there are none. With two streams a difference is rare. With three or more it is much more likely, so say "may not add up because of rounding" and do not adjust a figure to hide it.

<!-- verified-output:D07-Q05:overkill-step-3 -->
| clubs_with_shares | lowest_sum | highest_sum | clubs_off_after_rounding |
| ---: | ---: | ---: | ---: |
| 30 | 100.000000 | 100.000000 | 0 |

1 row.
<!-- /verified-output -->

The answer keeps one row for each club and stream in `club_stream`. It then joins that list twice, once as `sponsorship` and once as `merchandise`, as I did with home and away clubs on Day 06. Each join also names its category, so it finds one row at most.

**What it costs:** three more queries, and a longer answer with four joins. The list by club and stream is useful if you want a chart, because most charting tools prefer one row for each bar.

### Verified results

Both answers return 32 rows and six columns in the same sequence, sorted by `sponsorship_pct` with NULL first, then by `club_id`. The previews show the two clubs with no share and the eight lowest sponsorship shares.

Standard:

<!-- verified-output:D07-Q05:standard -->
| club_id | club_name | commercial_income | sponsorship_pct | merchandise_pct | share_status |
| ---: | --- | ---: | ---: | ---: | --- |
| 307 | Kanaryalar FC | [NULL] | [NULL] | [NULL] | Return missing |
| 406 | Sang et Or FC | 0.00 | [NULL] | [NULL] | No commercial income |
| 408 | Owls FC | 1553444.62 | 0.0 | 100.0 | Complete |
| 305 | Roten Bullen FC | 5847825.20 | 10.3 | 89.7 | Complete |
| 202 | Giallorossi FC | 25743317.27 | 50.6 | 49.4 | Complete |
| 204 | Villans FC | 18896854.48 | 53.9 | 46.1 | Complete |
| 403 | Schwaben FC | 18949521.72 | 57.9 | 42.1 | Complete |
| 103 | Rouge-et-Bleu FC | 62908950.33 | 58.5 | 41.5 | Complete |
| 205 | Dragões FC | 18732986.75 | 59.9 | 40.1 | Complete |
| 306 | Submarino FC | 16111154.60 | 60.0 | 40.0 | Complete |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D07-Q05:overkill -->
| club_id | club_name | commercial_income | sponsorship_pct | merchandise_pct | share_status |
| ---: | --- | ---: | ---: | ---: | --- |
| 307 | Kanaryalar FC | [NULL] | [NULL] | [NULL] | Return missing |
| 406 | Sang et Or FC | 0.00 | [NULL] | [NULL] | No commercial income |
| 408 | Owls FC | 1553444.62 | 0.0 | 100.0 | Complete |
| 305 | Roten Bullen FC | 5847825.20 | 10.3 | 89.7 | Complete |
| 202 | Giallorossi FC | 25743317.27 | 50.6 | 49.4 | Complete |
| 204 | Villans FC | 18896854.48 | 53.9 | 46.1 | Complete |
| 403 | Schwaben FC | 18949521.72 | 57.9 | 42.1 | Complete |
| 103 | Rouge-et-Bleu FC | 62908950.33 | 58.5 | 41.5 | Complete |
| 205 | Dragões FC | 18732986.75 | 59.9 | 40.1 | Complete |
| 306 | Submarino FC | 16111154.60 | 60.0 | 40.0 | Complete |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Take the first three rows. Kanaryalar FC (307) sent no returns for 2025, so nobody can state its share. Sang et Or FC (406) was founded in 2025 and confirmed that it earned nothing, so there is nothing to share out. Owls FC (408) had £1,553,444.62, and all of it came from merchandise.

The planning analyst can use the other rows as a baseline, and ask Kanaryalar FC for its returns. Nobody should fill either gap with 0%, because that would claim to know something we do not.

A share hides size. Schwaben FC (403) and Rouge-et-Bleu FC (103) are less than one point apart, at 57.9% and 58.5%. Yet Rouge-et-Bleu FC earned more than three times as much, so I keep `commercial_income` beside the shares.

### Could we simplify or skip this?

**You can skip `nullif` if** every club has at least one commercial row in the year. The check constraints `club_monthly_income_amount_ok` and `commercial_contract_value_ok` allow only amounts above zero, so one row is enough to make the total positive.

**That is not true in 2025.** Sang et Or FC has no rows, so its total is zero. Without `nullif`, PostgreSQL stops with "division by zero" and you get no report at all. A loud failure is better than a wrong figure, but the reader still has nothing. `nullif` costs one word, so I keep it.

You could also skip the second division and show `100 - sponsorship_pct`. That works for two streams, but it removes the check that the shares add up.

### Try one more thing

Move the report to 2026 by changing both pairs of months, in the subquery and in the join. To verify it, check that you still have 32 rows. Only Kanaryalar FC should be without a share, because one of its monthly returns is missing. Sang et Or FC should now have shares.

**You can now** turn amounts into shares of the right total, and explain the difference between zero, unknown and undefined.

## Reflection

Today I kept every club in the list, and gave zero, unknown and undefined three different treatments. The habit I am keeping is to bring each source to one row per club before I combine anything. Then I check that the parts add up to a total I found another way.

Before you close DBeaver, explain to someone, or write down, why Owls FC shows 0.00 for sponsorship. Then explain why Kanaryalar FC shows NULL for its 2025 shares.

**Optional next action:** run D07-Q03 for 2025, changing the months in both places. Then look at Kanaryalar FC. All three of its amounts show 0.00. The sponsorship zero is real, because the club had no agreement for 2025. The merchandise is unknown, and only `missing_months`, at 12, warns you.

## Next: Day 08

Next I turn from what clubs earn to what they spend: [payroll and operating costs](day-08.md). Players and staff are paid from two separate tables, so adding up each one before joining will matter again. Nothing needs resetting before you start.
