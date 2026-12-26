# Day 05 · Build the first financial snapshot

The finance team wants to see every Victors League club on one page: what it earned, what it cost to run, and whether it made money. The detail sits in more than 20,000 rows. Today I add those rows up by club, one figure at a time. Then I put the figures together and give each club a clear label.

[SQL for today](day-05.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can turn many rows into one total for each club, filter those totals and label them in plain words. You can also say what each total covers, what an average was divided by, and which figure is not known yet.

## One-minute recap

On [Day 04](day-04.md) I listed players and staff on a fixed date. Three ideas from it come back today:

- An as-of date is the day a list describes. The code `SETTLEMENT` in `vl.named_date` stands for 28 December 2026.
- A contract covers a date when that date is between `start_date` and `end_date`, with both ends included.
- Three loan players have no recorded salary. Their pay is not known, which is different from zero.

From Day 03, remember that `group by` makes one row for each group, and that `sum`, `avg` and `count` then work inside each group. From Day 02, remember that `between` keeps both ends and that `>` leaves out the limit itself.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-05.sql](day-05.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.v_income_recognised
limit 5;
```

You should see five pieces of income, one on each row. Find `owner_id`, `period_id`, `movement_class` and `amount`, because today's totals depend on them. I did not ask for an order, so your five rows can differ from mine.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. You can finish the day with Standard alone.

| Exercise | Jump to an answer |
| --- | --- |
| [D05-Q01 · Total recognised revenue by club](#d05-q01--total-recognised-revenue-by-club) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D05-Q02 · Total operating costs by club](#d05-q02--total-operating-costs-by-club) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D05-Q03 · Average player salary by club](#d05-q03--average-player-salary-by-club) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D05-Q04 · Find the clubs with high total costs](#d05-q04--find-the-clubs-with-high-total-costs) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D05-Q05 · Build the first financial snapshot](#d05-q05--build-the-first-financial-snapshot) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D05-Q01 · Total recognised revenue by club

### Purpose

**Level:** Beginner · **You need:** `group by` from Day 03, and `between` from Day 02

> "How much revenue did each club recognise from January to December 2026? One line for each club, highest first, and only money from outside the league." — League Finance Manager

The measure is recognised income in GBP. **Recognised** means counted in the month it was earned, even if the cash arrived earlier or later. An analyst uses this list to compare the size of the clubs before looking at their costs.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised`, and `vl.club` for the names.
- **One row represents** one piece of income in the view, and one club in the answer.
- **Columns to expect:** `club_id`, `club_name`, `recognised_income`.

The view stacks several sources: monthly shares of sponsor contracts, monthly merchandise and domestic income, ticket sales, and payments from the league. The request says "revenue" and the database says "income". They mean the same here.

**A decision before we start:** `movement_class` says where the money came from. `external` is money from outside the league. A payment from the league organiser has another class, and I leave it out because the request does.

### Your turn

Return each club's total external income for the 12 months of 2026. Sort by the total, highest first, then by club ID.

<details>
<summary>Hint 1</summary>

Look at `owner_id`. The organiser is number 1, and every other number is a club. Which rows belong together, and which should not be there at all?

</details>

<details>
<summary>Hint 2</summary>

Filter first: `period_id` between 202601 and 202612, class `'external'`, and not owner 1. Then use `group by owner_id` with `sum(amount)`. A subquery on `vl.club` can look up the name.

</details>

**Check yourself:** you should have 32 rows, and no club should appear twice.

### Standard solution

```sql
select
    income.owner_id as club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = income.owner_id
    ) as club_name,
    sum(income.amount) as recognised_income
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612
    and income.movement_class = 'external'
    and income.owner_id <> 1
group by income.owner_id
order by recognised_income desc, club_id;
```

- `where` runs first. It keeps 2026, keeps external income and removes the organiser. `period_id` is the month written as a number, so 202601 is January 2026. `<>` means "is not".
- `group by income.owner_id` puts each club's rows together and returns one row for each club.
- `sum(income.amount)` adds the amounts inside each group.
- The subquery looks up one name for each club. It runs with the `owner_id` of the row being built, so I call it a **look-up**.
- `order by` can use the headings from `select`. Dragões FC and Gule Horde FC have the same total, so `club_id` settles their sequence.

Everything in this `select` list is a grouping column, an aggregate, or something worked out from those. If you add `income.period_id` to the list, PostgreSQL refuses, because a club has many months and the row has room for one.

**A common mistake:** leaving out the period. The view also holds income for 2025, so the totals of 30 clubs would mix two years. The other two have no 2025 income in the view. It is easy to miss because you still get 32 clubs and believable amounts. To catch it, add `min(income.period_id)` and `max(income.period_id)` to the `select` list. With the right period, every row shows 202601 and 202612. Without it, 30 rows start at 202501.

### Overkill solution

```sql
-- Step 1: what kinds of income do the clubs have in 2026?
select
    income.movement_class,
    count(distinct income.owner_id) as clubs,
    count(*) as income_rows,
    sum(income.amount) as total_amount
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612
    and income.owner_id <> 1
group by income.movement_class
order by income.movement_class;

-- Step 2: what is inside one club's income?
select
    income.movement_class,
    income.category_code,
    count(*) as income_rows,
    sum(income.amount) as total_amount
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612
    and income.owner_id = 106
group by
    income.movement_class,
    income.category_code
order by
    income.movement_class,
    income.category_code;

-- Answer: the same totals, starting from the list of clubs
select
    club.club_id,
    club.club_name,
    (
        select sum(income.amount)
        from vl.v_income_recognised as income
        where income.owner_id = club.club_id
            and income.period_id between 202601 and 202612
            and income.movement_class = 'external'
    ) as recognised_income
from vl.club as club
order by recognised_income desc, club.club_id;
```

Step 1 shows every kind of income the clubs have, so the choice of `external` is visible. A **distribution** is a share of league money paid to the clubs. An **operating transfer** is a payment for a service. The `external` line covers all 32 clubs. Its total, £2,723,500,000, is the sum of the whole answer.

<!-- verified-output:D05-Q01:overkill-step-1 -->
| movement_class | clubs | income_rows | total_amount |
| --- | ---: | ---: | ---: |
| distribution | 32 | 32 | 40000000.00 |
| external | 32 | 2675 | 2723500000.00 |
| operating_transfer | 1 | 1 | 1500000.00 |

3 rows.
<!-- /verified-output -->

Step 2 opens up one club, Citizens FC, whose ID is 106. I chose it because the final was played at its ground and the organiser paid £1,500,000 to hire it. That payment appears as `venue_hire_received`, outside the `external` lines. The four `external` lines add up to £185,000,000, which is this club's figure in the answer.

<!-- verified-output:D05-Q01:overkill-step-2 -->
| movement_class | category_code | income_rows | total_amount |
| --- | --- | ---: | ---: |
| distribution | broadcast_distribution_received | 1 | 1174242.42 |
| external | club_sponsorship | 48 | 54963333.34 |
| external | domestic_operations | 12 | 99642742.63 |
| external | merchandise | 12 | 18095665.53 |
| external | ticketing | 12 | 12298258.50 |
| operating_transfer | venue_hire_received | 1 | 1500000.00 |

6 rows.
<!-- /verified-output -->

The answer works from the other direction. It starts from the 32 clubs and looks up a total for each one. A club with no income at all would still have a row here, with NULL. In the Standard answer it would be missing, because `group by` can only make a group from rows that exist.

**What it costs:** two more queries, and a separate look-up of the income for every club. That is fine for 32 clubs, and a lot of repeated work for thousands.

### Verified results

Both answers return 32 rows in the same sequence, sorted by `recognised_income` with the highest first, then by `club_id`. The tables show the first ten.

Standard:

<!-- verified-output:D05-Q01:standard -->
| club_id | club_name | recognised_income |
| ---: | --- | ---: |
| 101 | Roten FC | 220000000.00 |
| 102 | Merengues FC | 205000000.00 |
| 103 | Rouge-et-Bleu FC | 190000000.00 |
| 106 | Citizens FC | 185000000.00 |
| 107 | Gunners FC | 165000000.00 |
| 105 | Nerazzurri FC | 150000000.00 |
| 108 | Blaugrana FC | 140000000.00 |
| 104 | Reds FC | 130000000.00 |
| 206 | Red Devils FC | 125000000.00 |
| 201 | Schwarzgelben FC | 110000000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D05-Q01:overkill -->
| club_id | club_name | recognised_income |
| ---: | --- | ---: |
| 101 | Roten FC | 220000000.00 |
| 102 | Merengues FC | 205000000.00 |
| 103 | Rouge-et-Bleu FC | 190000000.00 |
| 106 | Citizens FC | 185000000.00 |
| 107 | Gunners FC | 165000000.00 |
| 105 | Nerazzurri FC | 150000000.00 |
| 108 | Blaugrana FC | 140000000.00 |
| 104 | Reds FC | 130000000.00 |
| 206 | Red Devils FC | 125000000.00 |
| 201 | Schwarzgelben FC | 110000000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Each row says how much one club earned from sponsors, supporters and its other business in 2026. Roten FC is first with £220,000,000, exactly twice the £110,000,000 of Schwarzgelben FC in the tenth row. The finance manager can use the list to put clubs of a similar size side by side.

Three limits belong with the figures. Earned is not the same as received, so this is not cash in the bank. The league closed December early, on 28 December, and the model counts the full month. Finally, Kanaryalar FC, further down your own list, has not sent its return for August 2026. Its total covers only what has been recorded. D05-Q05 deals with that.

### Could we simplify or skip this?

**You can skip the filter on owner 1 if** the report should cover everyone, or if you start from `vl.club`, as Overkill does. The check constraint `entity_id_range` on `vl.entity` allows the organiser only the number 1, and clubs only numbers from 101 to 408.

**If that were not true,** `<> 1` could drop a club or let the organiser in. To see the second case, take the filter out of the Standard answer. The organiser arrives as a 33rd row, at the top of the list. Its name is `[NULL]`, because it is not in `vl.club`.

You can also trust the view instead of adding up each source yourself. When you run [integrity_checks.sql](../database/checks/integrity_checks.sql), look for `proof_1_view_totals_match_sources`. It compares the income and cost views with the tables behind them, one total for each source. Run it again after any change to the data.

### Try one more thing

Change the period to 202609 to 202612, the four months in which the league was played. To verify it, check that you still have 32 rows and that every total has gone down.

**You can now** add up income for each club, and explain which rows went into the total.

## D05-Q02 · Total operating costs by club

### Purpose

**Level:** Beginner · **You need:** `group by` and the name look-up from D05-Q01

> "What did it cost to run each club from January to December 2026, wages included? Please show the months covered on the report itself, so nobody has to ask." — Financial Controller

The measure is **operating costs** in GBP: everything a club spends on running itself, including wages and the employer's costs on top. It leaves out distributions, which are shares of league money. An analyst puts this beside income to see whether a club pays its way.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_expense_recognised`, and `vl.club` for the names.
- **One row represents** one cost in the view, and one club in the answer.
- **Columns to expect:** `club_id`, `club_name`, `first_month`, `last_month`, `operating_costs`.

The view combines supplier costs, player payroll, staff payroll, match officials' fees and payments made by the organiser. Amounts are positive, so a larger number means a higher cost.

### Your turn

Return each club's operating costs for 2026, with the first and last month that went into the total. Sort by cost, highest first, then by club ID.

<details>
<summary>Hint 1</summary>

The pattern is the same as D05-Q01. Which view holds costs, and which column tells you the month?

</details>

<details>
<summary>Hint 2</summary>

`min(period_id)` and `max(period_id)` give the first and last month in each group. To leave out distributions, use `movement_class <> 'distribution'`.

</details>

**Check yourself:** you should have 32 rows. Every club pays wages each month, so every row should run from 202601 to 202612.

### Standard solution

```sql
select
    cost.owner_id as club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = cost.owner_id
    ) as club_name,
    min(cost.period_id) as first_month,
    max(cost.period_id) as last_month,
    sum(cost.amount) as operating_costs
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by cost.owner_id
order by operating_costs desc, club_id;
```

- `where` sets the scope: 2026, no distributions and no organiser.
- `min` and `max` read the months from the rows that were added up. They are evidence, where a typed heading such as "2026" would only be a claim.
- `sum(cost.amount)` adds every kind of cost in that scope.
- `club_id` finishes the sort. It is needed here: Nerazzurri FC (105) and Gunners FC (107) have the same cost to the penny.

Clubs have no distribution costs in this data, so that line removes nothing today. I keep it because it states the definition, and it matches the one in the [financial model](../FINANCIAL_MODEL.md).

**A common mistake:** adding up the table `vl.expense` and calling it total cost. That table holds supplier costs only, because wages have their own tables. Once the organiser is left out, you still get 32 clubs and large amounts, so nothing looks wrong. To catch it, list the categories, as Step 1 below does. If `player_wages` is not there, the total is not finished.

### Overkill solution

```sql
-- Step 1: which costs are in scope, and where does each one come from?
select
    cost.source_table,
    cost.category_code,
    count(distinct cost.owner_id) as clubs,
    sum(cost.amount) as total_amount
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by
    cost.source_table,
    cost.category_code
order by total_amount desc, cost.category_code;

-- Step 2: does any cost appear more than once?
select
    cost.source_table,
    count(*) as cost_rows,
    count(distinct cost.source_key) as different_keys
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by cost.source_table
order by cost.source_table;

-- Answer: the same totals, added up by category first and then by club
select
    category_total.club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = category_total.club_id
    ) as club_name,
    min(category_total.first_month) as first_month,
    max(category_total.last_month) as last_month,
    sum(category_total.category_cost) as operating_costs
from (
    select
        cost.owner_id as club_id,
        cost.category_code,
        min(cost.period_id) as first_month,
        max(cost.period_id) as last_month,
        sum(cost.amount) as category_cost
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by
        cost.owner_id,
        cost.category_code
) as category_total
group by category_total.club_id
order by operating_costs desc, club_id;
```

Step 1 lists the 14 kinds of cost that the clubs had in 2026, and the table each one comes from. Player wages are by far the largest, at £1,646,531,091.67. The four lines below the first ten are catering, travel, accommodation and medical. This is the scope in full. I read it with the person who asked, before I send a total.

<!-- verified-output:D05-Q02:overkill-step-1 -->
| source_table | category_code | clubs | total_amount |
| --- | --- | ---: | ---: |
| player_payroll | player_wages | 32 | 1646531091.67 |
| expense | administration | 32 | 159018801.96 |
| staff_payroll | staff_wages | 32 | 123821075.00 |
| expense | stadium_maintenance | 32 | 116871122.27 |
| expense | marketing | 32 | 94579695.63 |
| expense | technology | 32 | 65974928.73 |
| expense | equipment | 32 | 56550577.39 |
| expense | insurance | 32 | 54456156.26 |
| expense | security | 32 | 20040070.10 |
| expense | match_operations | 32 | 18293326.29 |

First 10 of 14 rows.
<!-- /verified-output -->

Step 2 looks for repeats. `source_key` identifies one cost inside its source table. `cost_rows` matches `different_keys` on all three lines, so no stored cost has been counted twice.

<!-- verified-output:D05-Q02:overkill-step-2 -->
| source_table | cost_rows | different_keys |
| --- | ---: | ---: |
| expense | 3052 | 3052 |
| player_payroll | 9564 | 9564 |
| staff_payroll | 5377 | 5377 |

3 rows.
<!-- /verified-output -->

The answer adds up in two stages. The query in brackets after `from` makes one row for each club and category. A subquery can stand where a table would, and I give it an alias so that I can qualify its columns. The outer query then adds the categories into one row for each club. If you run the inner query alone, you get 448 rows, 14 for each club. They show exactly what a club's total is made of.

**What it costs:** two more queries and a longer answer with two levels of grouping. The inner query is useful when somebody asks why a club's cost is high.

### Verified results

Both answers return 32 rows in the same sequence, sorted by `operating_costs` with the highest first, then by `club_id`. The tables show the first ten.

Standard:

<!-- verified-output:D05-Q02:standard -->
| club_id | club_name | first_month | last_month | operating_costs |
| ---: | --- | ---: | ---: | ---: |
| 101 | Roten FC | 202601 | 202612 | 183811214.90 |
| 102 | Merengues FC | 202601 | 202612 | 175792522.80 |
| 103 | Rouge-et-Bleu FC | 202601 | 202612 | 166008197.39 |
| 106 | Citizens FC | 202601 | 202612 | 155875925.78 |
| 104 | Reds FC | 202601 | 202612 | 133635097.31 |
| 105 | Nerazzurri FC | 202601 | 202612 | 132855065.18 |
| 107 | Gunners FC | 202601 | 202612 | 132855065.18 |
| 108 | Blaugrana FC | 202601 | 202612 | 122125965.63 |
| 206 | Red Devils FC | 202601 | 202612 | 111071553.71 |
| 202 | Giallorossi FC | 202601 | 202612 | 99650412.44 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D05-Q02:overkill -->
| club_id | club_name | first_month | last_month | operating_costs |
| ---: | --- | ---: | ---: | ---: |
| 101 | Roten FC | 202601 | 202612 | 183811214.90 |
| 102 | Merengues FC | 202601 | 202612 | 175792522.80 |
| 103 | Rouge-et-Bleu FC | 202601 | 202612 | 166008197.39 |
| 106 | Citizens FC | 202601 | 202612 | 155875925.78 |
| 104 | Reds FC | 202601 | 202612 | 133635097.31 |
| 105 | Nerazzurri FC | 202601 | 202612 | 132855065.18 |
| 107 | Gunners FC | 202601 | 202612 | 132855065.18 |
| 108 | Blaugrana FC | 202601 | 202612 | 122125965.63 |
| 206 | Red Devils FC | 202601 | 202612 | 111071553.71 |
| 202 | Giallorossi FC | 202601 | 202612 | 99650412.44 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Each row is what one club spent on running itself during the year. Roten FC cost the most, at £183,811,214.90, and its row covers January to December. The controller can use the list to decide whose budget to review first.

A high cost is not a bad sign on its own, because a club with a large income can afford more. Roten FC recognised £220,000,000 in D05-Q01. Reds FC cost less, at £133,635,097.31, but it recognised only £130,000,000. A cost also counts here on the date it was incurred, so some of these bills may still be unpaid. As with income, December is a full month although the books closed on the 28th.

### Could we simplify or skip this?

**You can skip the check for repeated costs if** no cost can enter the view twice. Inside each table, a constraint protects it: `expense_expense_ref_uq` for supplier costs, `player_payroll_grain_uq` for player pay and `staff_payroll_grain_uq` for staff pay. Across tables, `expense_category_ok` refuses wages in `vl.expense`. The check `proof_2_source_keys_unique` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) tests the whole view.

**If that were not true,** wages entered both as payroll and as an expense would count twice, and the club would look too expensive. Nobody would see an error. Keep Step 1 even so, because it answers a question that no constraint can: is this the scope the reader had in mind?

### Try one more thing

Show wages only, by adding `and cost.category_code in ('player_wages', 'staff_wages')` to the Standard answer. To verify it, check that every club's figure is lower than its operating costs.

**You can now** total costs for each club, and show on the report which months are included.

## D05-Q03 · Average player salary by club

### Purpose

**Level:** Beginner · **You need:** the as-of date from Day 04, and `avg` from Day 03

> "What is the average player salary at each club, as of 28 December 2026? Tell me how many players it covers, because I know some salaries haven't been disclosed." — Head of Player Contracts

The measure is the average annual base salary in GBP for each club, across the players whose salary is known. An analyst uses it to compare pay between squads of the same size.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_player_contract`, and `vl.named_date` for the date.
- **One row represents** one contract in the view, and one club in the answer.
- **Columns to expect:** `club_name`, `players`, `salaries_known`, `average_salary`.

**A decision before we start:** I divide by the players whose salary is known. The missing salaries stay visible in the counts, and I do not guess them.

### Your turn

For each club, return the number of players under contract at `SETTLEMENT`, the number of known salaries and the average salary to the nearest pound. Sort by average, highest first, then by club name.

<details>
<summary>Hint 1</summary>

A squad has 25 players. If two salaries are missing, should you divide the total by 25 or by 23?

</details>

<details>
<summary>Hint 2</summary>

Use the date test from D04-Q01 in `where`, then `group by` the club name. `count(*)` and `count(annual_base_salary)` give you the two counts, and `avg` skips NULL by itself.

</details>

**Check yourself:** you should have 32 rows, each with 25 players. At two clubs, `salaries_known` should be lower than `players`.

### Standard solution

```sql
select
    contract.club_name,
    count(*) as players,
    count(contract.annual_base_salary) as salaries_known,
    round(avg(contract.annual_base_salary), 0) as average_salary
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by contract.club_name
order by avg(contract.annual_base_salary) desc, contract.club_name;
```

- The subquery looks up the date, and `between` keeps the contracts that cover it.
- `count(*)` counts the players in the squad, whether or not their salary is known.
- `count(contract.annual_base_salary)` counts the known salaries. This is the denominator of the average.
- `avg` adds the known salaries and divides by that second count.
- The list is sorted by the average before rounding, so rounding cannot change the sequence.

Without the date test, players who left during the year would still be counted at their old club. You would see 26 or 27 players at 18 of the 32 clubs.

**A common mistake:** dividing the total by every player. A missing salary adds nothing to the total, but its player still counts in the denominator. The average comes out too low, and the player is treated as working for nothing. To catch it, compare the two divisions side by side, as Step 3 below does.

### Overkill solution

```sql
-- Step 1: is one contract one player on this date, and how many salaries are missing?
select
    count(*) as contracts,
    count(distinct contract.player_id) as different_players,
    count(contract.annual_base_salary) as salaries_known,
    count(*) - count(contract.annual_base_salary) as salaries_missing
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date;

-- Step 2: whose salary is missing, and why?
select
    contract.club_id,
    contract.club_name,
    contract.player_name,
    contract.contract_type,
    contract.annual_base_salary
from vl.v_player_contract as contract
where contract.annual_base_salary is null
    and (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
order by contract.club_id, contract.player_id;

-- Step 3: for those two clubs, what if I divided by every player?
select
    contract.club_name,
    round(avg(contract.annual_base_salary), 0) as average_of_known,
    round(sum(contract.annual_base_salary) / count(*), 0) as average_over_everyone
from vl.v_player_contract as contract
where contract.club_id in (207, 402)
    and (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
group by contract.club_name
order by contract.club_name;

-- Answer: the same list, with the denominator written out
select
    contract.club_name,
    count(*) as players,
    count(contract.annual_base_salary) as salaries_known,
    round(
        sum(contract.annual_base_salary) / count(contract.annual_base_salary), 0
    ) as average_salary
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.club_id,
    contract.club_name
order by
    sum(contract.annual_base_salary) / count(contract.annual_base_salary) desc,
    contract.club_name;
```

Step 1 checks the grain. `contracts` matches `different_players`, so one row really is one player on this date. Both are 800, which is 32 squads of 25. The last column says that the averages cannot include three salaries.

<!-- verified-output:D05-Q03:overkill-step-1 -->
| contracts | different_players | salaries_known | salaries_missing |
| ---: | ---: | ---: | ---: |
| 800 | 800 | 797 | 3 |

1 row.
<!-- /verified-output -->

Step 2 names those three players. All have the contract type `loan_in`: two at Blauw-Zwart FC (207) and one at Belasí FC (402). Their parent clubs pay them and have not disclosed the amounts.

<!-- verified-output:D05-Q03:overkill-step-2 -->
| club_id | club_name | player_name | contract_type | annual_base_salary |
| ---: | --- | --- | --- | --- |
| 207 | Blauw-Zwart FC | Igor Guimarães | loan_in | [NULL] |
| 207 | Blauw-Zwart FC | Gergő Papp | loan_in | [NULL] |
| 402 | Belasí FC | Franco Cabrera | loan_in | [NULL] |

3 rows.
<!-- /verified-output -->

Step 3 shows both divisions for those two clubs. `average_over_everyone` is lower each time: by £18,765 at Belasí FC and by £91,610 at Blauw-Zwart FC. For the other 30 clubs the two figures match, because no salary is missing.

<!-- verified-output:D05-Q03:overkill-step-3 -->
| club_name | average_of_known | average_over_everyone |
| --- | ---: | ---: |
| Belasí FC | 469125 | 450360 |
| Blauw-Zwart FC | 1145130 | 1053520 |

2 rows.
<!-- /verified-output -->

The answer writes out the division that `avg` does for you. Both parts skip NULL, so the total and the denominator cover the same players.

**What it costs:** three more queries, and a division that appears twice. I would keep `avg` at work and run Step 1 whenever the squads change.

### Verified results

Both answers return 32 rows in the same sequence. They are sorted by the average before rounding, highest first, then by `club_name`. The tables show the first ten.

Standard:

<!-- verified-output:D05-Q03:standard -->
| club_name | players | salaries_known | average_salary |
| --- | ---: | ---: | ---: |
| Roten FC | 25 | 25 | 4382200 |
| Merengues FC | 25 | 25 | 4325200 |
| Rouge-et-Bleu FC | 25 | 25 | 4086400 |
| Citizens FC | 25 | 25 | 3875600 |
| Reds FC | 25 | 25 | 3582000 |
| Nerazzurri FC | 25 | 25 | 3151400 |
| Gunners FC | 25 | 25 | 3027200 |
| Blaugrana FC | 25 | 25 | 2750600 |
| Red Devils FC | 25 | 25 | 2711800 |
| Schwarzgelben FC | 25 | 25 | 2579400 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D05-Q03:overkill -->
| club_name | players | salaries_known | average_salary |
| --- | ---: | ---: | ---: |
| Roten FC | 25 | 25 | 4382200 |
| Merengues FC | 25 | 25 | 4325200 |
| Rouge-et-Bleu FC | 25 | 25 | 4086400 |
| Citizens FC | 25 | 25 | 3875600 |
| Reds FC | 25 | 25 | 3582000 |
| Nerazzurri FC | 25 | 25 | 3151400 |
| Gunners FC | 25 | 25 | 3027200 |
| Blaugrana FC | 25 | 25 | 2750600 |
| Red Devils FC | 25 | 25 | 2711800 |
| Schwarzgelben FC | 25 | 25 | 2579400 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Read each row as "the average salary among the players we know about". At Roten FC that is £4,382,200 across all 25 players. For 30 clubs it is the whole squad. The other two are in Step 3 above: £1,145,130 at Blauw-Zwart FC covers 23 players out of 25, and £469,125 at Belasí FC covers 24. The contracts team can decide whether to ask for the missing salaries before it compares those two clubs with the rest.

An average can hide a wide spread, because one very large salary lifts it for everyone. Base salary also leaves out bonuses and employer costs, so you cannot multiply this figure up to a club's wage bill.

### Could we simplify or skip this?

**You can skip the count of known salaries if** every contract must have a salary. Here that is true only for permanent contracts. The check constraint `player_contract_salary_ok` requires a salary for `permanent` and requires NULL for `loan_in`.

**If you assumed it for everyone,** the figures would not change, because `avg` skips NULL either way. The reader would lose the warning that two averages cover fewer players. The extra column costs one line, so keep it.

You can skip the check on different players. `player_contracts_do_not_overlap` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) proves that nobody has two contracts on the same day.

### Try one more thing

Change the date code to `'PRE_TRANSFER'`, the day before eight players moved club. To verify it, check that every club still has 25 players. Then compare the averages with your first list: eight clubs should differ, and 24 should not.

**You can now** calculate an average for each club, and explain who is in the denominator and who is not.

## D05-Q04 · Find the clubs with high total costs

### Purpose

**Level:** Beginner · **You need:** operating costs from D05-Q02

> "Which clubs had operating costs of more than £100 million in 2026? Those clubs get a full cost review." — Head of Financial Regulation

The measure is the same operating costs as in D05-Q02, for January to December 2026. The £100 million limit applies to a club's total for the year. An analyst uses a limit like this to turn a full report into a short work list.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_expense_recognised`, and `vl.club` for the names.
- **One row represents** one club whose total is above the limit.
- **Columns to expect:** `club_id`, `club_name`, `operating_costs`.

### Your turn

Return the clubs with operating costs above £100 million for 2026. Sort by cost, highest first, then by club ID.

<details>
<summary>Hint 1</summary>

Does the limit apply to one cost or to a club's total? When does that total exist: before or after the rows are grouped?

</details>

<details>
<summary>Hint 2</summary>

Start from D05-Q02. After `group by`, add a `having` clause that compares `sum(amount)` with the limit.

</details>

**Check yourself:** the rows should be the top of your D05-Q02 list. The next club down in that list should be at £100 million or less.

### Standard solution

```sql
select
    cost.owner_id as club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = cost.owner_id
    ) as club_name,
    sum(cost.amount) as operating_costs
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by cost.owner_id
having sum(cost.amount) > 100000000
order by operating_costs desc, club_id;
```

- `where` runs before grouping and looks at one cost at a time. It decides which rows go into the total.
- `group by` and `sum` make one total for each club.
- **`having`** runs after grouping. It looks at one group at a time and decides which totals stay.
- `> 100000000` is a strict comparison, so a club on exactly £100 million would be left out.

`having` cannot use the heading `operating_costs`, because PostgreSQL works out the headings later. So I write `sum(cost.amount)` again.

**A common mistake:** moving the limit into `where`, as `cost.amount > 100000000`. That asks whether any single cost is above £100 million. None is, so the list is empty and there is no error message. An empty list could be read as good news. To catch it, look at the largest single cost, as Step 1 below does.

### Overkill solution

```sql
-- Step 1: is any single cost above the limit?
select
    count(*) as cost_rows,
    max(cost.amount) as largest_single_cost,
    count(*) filter (where cost.amount > 100000000) as rows_above_limit
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1;

-- Step 2: what happens if I drop the smaller costs before adding up?
select
    cost.owner_id as club_id,
    sum(cost.amount) as costs_from_large_rows
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
    and cost.amount > 250000
group by cost.owner_id
having sum(cost.amount) > 100000000
order by costs_from_large_rows desc, club_id;

-- Answer: the same clubs, with the totals finished before the filter
select
    club_total.club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = club_total.club_id
    ) as club_name,
    club_total.operating_costs
from (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
) as club_total
where club_total.operating_costs > 100000000
order by club_total.operating_costs desc, club_total.club_id;
```

Step 1 shows that the limit cannot be meant for single costs. The largest is £6,932,200, so `rows_above_limit` is zero. `filter` works as it did in D02-Q01: it counts only the rows that pass its condition.

<!-- verified-output:D05-Q04:overkill-step-1 -->
| cost_rows | largest_single_cost | rows_above_limit |
| ---: | ---: | ---: |
| 17993 | 6932200.00 | 0 |

1 row.
<!-- /verified-output -->

Step 2 is a quieter version of the same mistake. Someone drops costs of £250,000 or less to "remove the noise", and only then adds up. Every total shrinks, and three of the nine clubs fall below the limit: Nerazzurri FC (105), Blaugrana FC (108) and Red Devils FC (206). The order changes too, because 103 is now above 102.

<!-- verified-output:D05-Q04:overkill-step-2 -->
| club_id | costs_from_large_rows |
| ---: | ---: |
| 101 | 157699315.46 |
| 103 | 141314099.88 |
| 102 | 139184260.10 |
| 106 | 122128686.76 |
| 107 | 109101716.38 |
| 104 | 100162433.15 |

6 rows.
<!-- /verified-output -->

The answer finishes the totals in a subquery first. By then the total is an ordinary column, so an ordinary `where` can filter it. This is what `having` does in one step.

**What it costs:** two more queries and a second level of brackets. The subquery helps when you want to filter one total in several ways. For a single limit, `having` is shorter and clearer.

### Verified results

Both answers return the same nine rows in the same sequence, sorted by `operating_costs` with the highest first, then by `club_id`.

Standard:

<!-- verified-output:D05-Q04:standard -->
| club_id | club_name | operating_costs |
| ---: | --- | ---: |
| 101 | Roten FC | 183811214.90 |
| 102 | Merengues FC | 175792522.80 |
| 103 | Rouge-et-Bleu FC | 166008197.39 |
| 106 | Citizens FC | 155875925.78 |
| 104 | Reds FC | 133635097.31 |
| 105 | Nerazzurri FC | 132855065.18 |
| 107 | Gunners FC | 132855065.18 |
| 108 | Blaugrana FC | 122125965.63 |
| 206 | Red Devils FC | 111071553.71 |

9 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D05-Q04:overkill -->
| club_id | club_name | operating_costs |
| ---: | --- | ---: |
| 101 | Roten FC | 183811214.90 |
| 102 | Merengues FC | 175792522.80 |
| 103 | Rouge-et-Bleu FC | 166008197.39 |
| 106 | Citizens FC | 155875925.78 |
| 104 | Reds FC | 133635097.31 |
| 105 | Nerazzurri FC | 132855065.18 |
| 107 | Gunners FC | 132855065.18 |
| 108 | Blaugrana FC | 122125965.63 |
| 206 | Red Devils FC | 111071553.71 |

9 rows.
<!-- /verified-output -->

### What it means

Each row is a club that goes on the review list. There are nine, from Roten FC at £183,811,214.90 to Red Devils FC at £111,071,553.71. The Head of Financial Regulation can plan for nine reviews.

The limit is a rule about size, so it picks out large clubs. It cannot say whether they spend badly. Giallorossi FC is tenth in D05-Q02 with £99,650,412.44, so it just misses this list. Yet it recognised only £95,000,000 in D05-Q01. The next exercise looks for clubs that spend more than they earn.

### Could we simplify or skip this?

**You can skip `having` and filter with `where` if** the object you read already has one row for each club. The view `vl.v_club_financial_year` has one row for each club and year, with `operating_costs` already added up. Its definition groups by owner and year, and its comment in the database states the grain.

**If you assumed that about a detailed view,** the filter would test single costs. You would get an empty or shortened list, without a warning. When I am not sure, I count the rows for one club in one year before I write the filter. Here that gives one.

### Try one more thing

Lower the limit to £50 million. To verify it, check that every club from your first list is still there and that the list has grown from nine rows to 18. The nine new clubs should all be between the two limits.

**You can now** filter rows with `where` and totals with `having`, and explain why the order matters.

## D05-Q05 · Build the first financial snapshot

### Purpose

**Level:** Beginner · **You need:** all four exercises above; this is the Phase 1 checkpoint

> "Give me one line for each club for 2026: its ground, its average home crowd, its income, its costs, and whether it made a profit or a loss. If we don't have the full picture for a club, say so." — Chief Financial Officer

The measure is the **operating result** in GBP: income minus operating costs, before any distributions. Above zero is a profit, and below zero is a loss. An analyst uses a page like this to decide which clubs to look at more closely.

### Before you start

- **Data:** the clean installed database, with the 2026 season completed.
- **Open:** `vl.v_club_financial_year`, `vl.v_club_directory` and `vl.v_match_attendance`. Overkill also opens `vl.club`, `vl.stadium`, `vl.club_return` and the two detailed views from D05-Q01 and D05-Q02.
- **One row represents** one club in 2026.
- **Columns to expect:** `club_name`, `home_stadium`, `average_home_attendance`, `recorded_income`, `operating_costs`, `operating_result`, `financial_label`.

`vl.v_club_financial_year` adds up the same income and cost rows that you added up today. It also counts the months in which a club's income return is missing. It gives one row for each club and year.

**Two decisions before we start:**

- `recorded_income` is external income plus operating transfers received. In 2026 the only transfer is the £1,500,000 that Citizens FC received for hosting the final. For the other clubs it matches D05-Q01.
- If a monthly income return is missing, the result is not known. I show NULL for the result and label the club `Incomplete`.

### Your turn

Build the snapshot for 2026 with one row for each club, sorted by club name. Label each club `Incomplete`, `Profit`, `Loss` or `Break-even`.

<details>
<summary>Hint 1</summary>

Which question must come first for each club: "is the result above zero?" or "do we have every month?"

</details>

<details>
<summary>Hint 2</summary>

`case when … then … else … end` returns the first answer whose condition is true. Look up the ground and the average crowd with subqueries, as you did for names.

</details>

**Check yourself:** you should have 32 rows. One club should be `Incomplete`, and its `operating_result` should show `[NULL]`.

### Standard solution

```sql
select
    summary.club_name,
    (
        select directory.home_stadium
        from vl.v_club_directory as directory
        where directory.club_id = summary.club_id
    ) as home_stadium,
    (
        select round(avg(crowd.turnstile_attendance), 0)
        from vl.v_match_attendance as crowd
        where crowd.host_club_id = summary.club_id
    ) as average_home_attendance,
    summary.external_income + summary.transfer_income as recorded_income,
    summary.operating_costs,
    case
        when summary.missing_months = 0 then summary.operating_result
    end as operating_result,
    case
        when summary.missing_months > 0
            or summary.operating_result is null then 'Incomplete'
        when summary.operating_result > 0 then 'Profit'
        when summary.operating_result < 0 then 'Loss'
        else 'Break-even'
    end as financial_label
from vl.v_club_financial_year as summary
where summary.financial_year = 2026
order by summary.club_name;
```

- `from vl.v_club_financial_year` gives one row for each club and year, and `where` keeps 2026.
- The two look-ups add the ground and the average crowd. The neutral final has no host club, so it is not in anyone's average. The attendance view holds completed matches only, so the average never includes a match still to be played.
- **`case`** checks its conditions from top to bottom and returns the first match. `else` covers whatever is left.
- The first `case` shows the result only when no month is missing. With no `else`, it returns NULL.
- The second `case` tests for missing information first. Only a complete club can reach `Profit`, `Loss` or `Break-even`.

**A common mistake:** starting with `when operating_result > 0 then 'Profit'`. Kanaryalar FC has costs for all 12 months but no income return for August. The view still works out a figure from what it has, so the club would be labelled `Profit` from unfinished data. To catch it, run Step 1 below and check that every club with a `missing` month is labelled `Incomplete`.

### Overkill solution

```sql
-- Step 1: which monthly returns were not a normal submission?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status
from vl.club_return as monthly
where monthly.period_id between 202601 and 202612
    and monthly.return_status <> 'submitted'
order by monthly.club_id, monthly.period_id;

-- Step 2: how many clubs should get each label?
select
    count(*) as clubs,
    count(*) filter (where summary.missing_months > 0) as incomplete,
    count(*) filter (
        where summary.missing_months = 0
            and summary.operating_result > 0
    ) as in_profit,
    count(*) filter (
        where summary.missing_months = 0
            and summary.operating_result < 0
    ) as in_loss
from vl.v_club_financial_year as summary
where summary.financial_year = 2026;

-- Answer: the same snapshot, built from the detail for each club
select
    snapshot.club_name,
    snapshot.home_stadium,
    snapshot.average_home_attendance,
    snapshot.recorded_income,
    snapshot.operating_costs,
    case
        when snapshot.missing_months = 0
            then snapshot.recorded_income - snapshot.operating_costs
    end as operating_result,
    case
        when snapshot.missing_months > 0
            or snapshot.recorded_income is null
            or snapshot.operating_costs is null then 'Incomplete'
        when snapshot.recorded_income > snapshot.operating_costs then 'Profit'
        when snapshot.recorded_income < snapshot.operating_costs then 'Loss'
        else 'Break-even'
    end as financial_label
from (
    select
        club.club_name,
        (
            select venue.stadium_name
            from vl.stadium as venue
            where venue.stadium_id = club.home_stadium_id
        ) as home_stadium,
        (
            select round(avg(crowd.turnstile_attendance), 0)
            from vl.v_match_attendance as crowd
            where crowd.host_club_id = club.club_id
        ) as average_home_attendance,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            where income.owner_id = club.club_id
                and income.period_id between 202601 and 202612
                and income.movement_class <> 'distribution'
        ) as recorded_income,
        (
            select sum(cost.amount)
            from vl.v_expense_recognised as cost
            where cost.owner_id = club.club_id
                and cost.period_id between 202601 and 202612
                and cost.movement_class <> 'distribution'
        ) as operating_costs,
        (
            select count(*)
            from vl.club_return as monthly
            where monthly.club_id = club.club_id
                and monthly.period_id between 202601 and 202612
                and monthly.return_status = 'missing'
        ) as missing_months
    from vl.club as club
) as snapshot
order by snapshot.club_name;
```

Step 1 lists the monthly returns that were not normal. There are two, and they mean different things. Kanaryalar FC (307) is `missing` for August 2026. The return covers merchandise and domestic income, so both are unknown for that month. Owls FC (408) is `nil` for June 2026: the club confirmed that it had nothing to report. That is a real zero, and its year is complete.

<!-- verified-output:D05-Q05:overkill-step-1 -->
| club_id | period_id | return_status |
| ---: | ---: | --- |
| 307 | 202608 | missing |
| 408 | 202606 | nil |

2 rows.
<!-- /verified-output -->

Step 2 counts the labels before I write them. The three groups add up to 32: one incomplete, 29 in profit and two with a loss. If they came to less, some club would be at exactly break-even or have no result at all.

<!-- verified-output:D05-Q05:overkill-step-2 -->
| clubs | incomplete | in_profit | in_loss |
| ---: | ---: | ---: | ---: |
| 32 | 1 | 29 | 2 |

1 row.
<!-- /verified-output -->

The answer does not use the yearly view. The inner query starts from the 32 clubs and collects five things for each: ground, average crowd, income, costs and missing months. The outer query subtracts and adds the labels. Income and costs are added up separately, so neither can repeat the other. When this matches the Standard answer, I know the prepared view says what I think it says.

**What it costs:** an answer twice as long, with a separate look-up for every figure and club. It also repeats the definitions of income and cost, so a change to either has to be made here too. I would run it once to check the view, then use the view.

### Verified results

Both answers return 32 rows in the same sequence, sorted by `club_name` from A to Z. The tables show the first ten.

Standard:

<!-- verified-output:D05-Q05:standard -->
| club_name | home_stadium | average_home_attendance | recorded_income | operating_costs | operating_result | financial_label |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Athletiker FC | Stahlufer Arena | 14566 | 28000000.00 | 23096187.32 | 4903812.68 | Profit |
| Belasí FC | Štadión Modrý Breh | 14858 | 24000000.00 | 21124871.51 | 2875128.49 | Profit |
| Blaugrana FC | Estadi Turó Blau | 49505 | 140000000.00 | 122125965.63 | 17874034.37 | Profit |
| Blauw-Zwart FC | Minnewerf Stadion | 23203 | 58000000.00 | 47450351.12 | 10549648.88 | Profit |
| Citizens FC | Loomgate Stadium | 56731 | 186500000.00 | 155875925.78 | 30624074.22 | Profit |
| Dogues FC | Stade du Beffroi Blanc | 31364 | 38000000.00 | 34230855.59 | 3769144.41 | Profit |
| Dragões FC | Estádio Ponte Velha | 35883 | 64000000.00 | 57154305.48 | 6845694.52 | Profit |
| Giallorossi FC | Stadio Sette Archi | 47615 | 95000000.00 | 99650412.44 | -4650412.44 | Loss |
| Gule Horde FC | Midnattsol Stadion | 17768 | 64000000.00 | 56057195.94 | 7942804.06 | Profit |
| Gunners FC | Foundry Lane | 53213 | 165000000.00 | 132855065.18 | 32144934.82 | Profit |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D05-Q05:overkill -->
| club_name | home_stadium | average_home_attendance | recorded_income | operating_costs | operating_result | financial_label |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Athletiker FC | Stahlufer Arena | 14566 | 28000000.00 | 23096187.32 | 4903812.68 | Profit |
| Belasí FC | Štadión Modrý Breh | 14858 | 24000000.00 | 21124871.51 | 2875128.49 | Profit |
| Blaugrana FC | Estadi Turó Blau | 49505 | 140000000.00 | 122125965.63 | 17874034.37 | Profit |
| Blauw-Zwart FC | Minnewerf Stadion | 23203 | 58000000.00 | 47450351.12 | 10549648.88 | Profit |
| Citizens FC | Loomgate Stadium | 56731 | 186500000.00 | 155875925.78 | 30624074.22 | Profit |
| Dogues FC | Stade du Beffroi Blanc | 31364 | 38000000.00 | 34230855.59 | 3769144.41 | Profit |
| Dragões FC | Estádio Ponte Velha | 35883 | 64000000.00 | 57154305.48 | 6845694.52 | Profit |
| Giallorossi FC | Stadio Sette Archi | 47615 | 95000000.00 | 99650412.44 | -4650412.44 | Loss |
| Gule Horde FC | Midnattsol Stadion | 17768 | 64000000.00 | 56057195.94 | 7942804.06 | Profit |
| Gunners FC | Foundry Lane | 53213 | 165000000.00 | 132855065.18 | 32144934.82 | Profit |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Read one row across. Citizens FC plays at Loomgate Stadium in front of 56,731 people on average. It recorded income of £186,500,000 and costs of £155,875,925.78, so its result is a profit of £30,624,074.22.

The Chief Financial Officer can start with the two clubs marked `Loss`. One is in the table above: Giallorossi FC, with a loss of £4,650,412.44. The other is further down your own list. Kanaryalar FC needs to send its August return before anyone judges its year.

The label has limits. It covers one year and leaves out the league's distributions, so it is not the final position of a club. It says nothing about cash. A large crowd and a profit can also sit on the same row without one causing the other.

### Could we simplify or skip this?

**You can skip the `Incomplete` test if** every club has sent every monthly return. The table `vl.club_return` is the proof, because it holds one status for each club and month. Its primary key on `club_id` and `period_id` stops repeats, and the check `returns_complete` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) confirms that no club month is left out.

**If you skipped it today,** Kanaryalar FC would be labelled `Profit` with an income return missing. The empty result beside the label would be the only clue, and only because the first `case` tests for missing months too. The test costs two lines, so I keep it even in a year when every return arrives.

### Try one more thing

Add a label for a narrow profit. Put `when summary.operating_result between 0.01 and 2000000 then 'Narrow profit'` just above the `Profit` line. To verify it, check that four clubs have the new label, each with a result of £2 million or less. No `Profit` row should be that low. Then move the line below `Profit` and run it again. The new label disappears, because `case` stops at the first match.

**You can now** put several figures on one row for each club, and label them without turning "not known" into a profit or a loss.

## Phase 1 recap

That was the checkpoint, and the end of Phase 1. Here is what each day added:

| Day | What I can do now | The question I ask first |
| --- | --- | --- |
| 01 | Read, choose, sort and cut a list | What does one row represent? |
| 02 | Filter by amount, range, list and missing value | Who is exactly on the limit? |
| 03 | Count, add up and average | How many rows are behind this figure? |
| 04 | Fix a date and filter by code or text | Who did the filter leave out? |
| 05 | Total by club, filter totals and label them | What does the total cover, and what is not known? |

If you can write D05-Q05 with only the hints, you are ready for Phase 2. If one part felt shaky, repeat the exercise that introduced it: missing values in D02-Q05, `group by` in D03-Q05, or `having` in D05-Q04.

## Reflection

Today I turned more than 20,000 rows into one line for each club. The habit I am keeping is to put the scope beside the total: which months, which kinds of money, and what is missing.

Before you close DBeaver, explain to someone, or write down, why Kanaryalar FC has no profit or loss. Then explain why Owls FC has a normal label, although it had nothing to report in June.

**Optional next action:** sort the snapshot by `average_home_attendance`, highest first, and read down the labels. Decide whether a big crowd seems to go with a profit, and say what else you would want to know.

## Next: Day 06

Phase 2 begins with [fixtures and match results](day-06.md). Today I looked up one value at a time from another table. Next I learn to join tables, which brings whole rows together: each match with both club names and its score. Nothing needs resetting before you start.
