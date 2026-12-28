# Day 10 · Financial and sporting performance

The league wants one page that puts money and football side by side. Which clubs earn the most, which cost the most, who has moved since last year, and does any of it match the group tables? Today I rank clubs on one measure at a time and compare two years. Then I bring the measures together, without letting one stand in for another.

[SQL for today](day-10.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

This is the last day of Phase 2.

## Objective

By the end of today you can rank clubs so that a tie stays a tie, and say which kind of rank you used. You can compare a figure with the year before, and label it when that year is unknown or zero. You can also join several summaries on one page without repeating a row.

## One-minute recap

On [Day 09](day-09.md) I built the group tables from the match scores. Four ideas from it come back today:

- A window function looks across related rows but keeps every row. `partition by` starts it again for each group.
- `rank()` gives level clubs the same number. `row_number()` never repeats inside a group, so it needs a rule that breaks ties.
- A window function cannot be used in `where`. I put it in a CTE and filter in the next step.
- Each change of grain gets its own named step, and I check its row count before I move on.

Two more come from earlier days. In D07-Q05, `nullif` avoided a division by zero, and unknown and undefined were kept apart. In D05-Q05, a club with a missing monthly return got no operating result.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-10.sql](day-10.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select
    financial_year,
    external_income,
    operating_costs,
    operating_result,
    missing_months
from vl.v_club_financial_year
where club_id = 101
order by financial_year;
```

You should see two rows for one club, 2025 and 2026. Both have an income: £177,075,044.63 in 2025 and £220,000,000.00 in 2026. In 2025 the costs and the result show `[NULL]`, because the database holds no cost rows for that year. That is why I compare the two years on income only.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. Today those checks look for ties, for years that are not known, and for rows that a join repeats.

| Exercise | Jump to an answer |
| --- | --- |
| [D10-Q01 · Rank clubs by revenue](#d10-q01--rank-clubs-by-revenue) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D10-Q02 · Rank clubs by operating costs](#d10-q02--rank-clubs-by-operating-costs) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D10-Q03 · Compare positions across years](#d10-q03--compare-positions-across-years) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D10-Q04 · Calculate comparable revenue growth](#d10-q04--calculate-comparable-revenue-growth) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D10-Q05 · Build the performance overview](#d10-q05--build-the-performance-overview) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D10-Q01 · Rank clubs by revenue

### Purpose

**Level:** Intermediate · **You need:** revenue by club from D05-Q01, and `rank()` from D09-Q04

> "Rank all 32 clubs by the revenue they recognised in 2026, highest first. If two clubs earned the same, give them the same place. I don't want to explain an order we made up." — League Finance Manager

The measure is recognised income from outside the league, in GBP, for January to December 2026. An analyst uses the rank to say where a club stands without quoting its accounts.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised` and `vl.club`.
- **One row represents** one piece of income in the view, and one club in the answer.
- **Columns to expect:** `revenue_rank`, `club_id`, `club_name`, `recognised_revenue`.

### Your turn

Return every club with its 2026 revenue and its rank, highest first. Clubs with the same revenue must share a rank. Sort by rank, then by `club_id`.

<details>
<summary>Hint 1</summary>

On Day 09 each group had its own ranking. How many rankings do you need here, and what does that mean for `partition by`?

</details>

<details>
<summary>Hint 2</summary>

Total the income by club in a CTE. Then use `rank() over (order by ... desc)` with the revenue and nothing else inside the brackets.

</details>

**Check yourself:** you should have 32 rows. One rank appears twice, and the number after it is missing.

### Standard solution

```sql
with club_revenue as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recognised_revenue
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class = 'external'
        and income.owner_id <> 1
    group by income.owner_id
)
select
    rank() over (order by club_revenue.recognised_revenue desc) as revenue_rank,
    club.club_id,
    club.club_name,
    club_revenue.recognised_revenue
from club_revenue
inner join vl.club as club
    on club.club_id = club_revenue.club_id
order by
    revenue_rank,
    club.club_id;
```

- `club_revenue` is the total from D05-Q01: 12 months of 2026, external income only, and no organiser.
- `rank() over (order by club_revenue.recognised_revenue desc)` has no `partition by`, so all 32 clubs are in one ranking.
- The `order by` inside the brackets holds only the revenue. Two clubs with the same amount are then level, and they get the same number.
- `inner join vl.club` adds the name. The step before it already has one row per club.
- The last `order by` also uses `club.club_id`. It only decides which of two level clubs is printed first.

**A common mistake:** putting the tie-breaker inside the window as well.

```sql
    rank() over (order by club_revenue.recognised_revenue desc, club.club_id) as revenue_rank
```

No two clubs are level any more, because every club ID is different. Two clubs with the same revenue get ranks 17 and 18, for no better reason than their ID numbers. The list still has 32 rows and looks tidier than before.

To catch it, count the different amounts and the different ranks, as Step 1 does below. The two counts should match. With this mistake they are 31 and 32.

### Overkill solution

```sql
-- Step 1: is it one row per club, and are there as many ranks as different amounts?
with club_revenue as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recognised_revenue
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class = 'external'
        and income.owner_id <> 1
    group by income.owner_id
),
ranked as (
    select
        club_revenue.club_id,
        club_revenue.recognised_revenue,
        rank() over (order by club_revenue.recognised_revenue desc) as revenue_rank
    from club_revenue
)
select
    count(*) as rows_in_step,
    count(distinct ranked.club_id) as different_clubs,
    count(distinct ranked.recognised_revenue) as different_amounts,
    count(distinct ranked.revenue_rank) as different_ranks
from ranked;

-- Step 2: which clubs share a rank, and who comes just before and after them?
with club_revenue as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recognised_revenue
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class = 'external'
        and income.owner_id <> 1
    group by income.owner_id
),
ranked as (
    select
        club_revenue.club_id,
        club_revenue.recognised_revenue,
        rank() over (order by club_revenue.recognised_revenue desc) as revenue_rank
    from club_revenue
)
select
    ranked.revenue_rank,
    ranked.club_id,
    club.club_name,
    ranked.recognised_revenue
from ranked
inner join vl.club as club
    on club.club_id = ranked.club_id
where ranked.revenue_rank between 16 and 19
order by
    ranked.revenue_rank,
    ranked.club_id;

-- Answer: the same ranking, with the total and the rank in one query
select
    rank() over (order by sum(income.amount) desc) as revenue_rank,
    club.club_id,
    club.club_name,
    sum(income.amount) as recognised_revenue
from vl.club as club
inner join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.movement_class = 'external'
    and income.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by
    revenue_rank,
    club.club_id;
```

Step 1 checks the grain and the ranks together. There are 32 rows for 32 clubs, but only 31 different amounts, so two clubs are level. There are also 31 different ranks, so the ranking kept that tie.

<!-- verified-output:D10-Q01:overkill-step-1 -->
| rows_in_step | different_clubs | different_amounts | different_ranks |
| ---: | ---: | ---: | ---: |
| 32 | 32 | 31 | 31 |

1 row.
<!-- /verified-output -->

Step 2 shows the place where it happens. Dragões FC and Gule Horde FC both recognised exactly £64,000,000.00, so both are 17th. Blauw-Zwart FC is next. It is 19th and not 18th, because 18 clubs earned more.

<!-- verified-output:D10-Q01:overkill-step-2 -->
| revenue_rank | club_id | club_name | recognised_revenue |
| ---: | ---: | --- | ---: |
| 16 | 204 | Villans FC | 66000000.00 |
| 17 | 205 | Dragões FC | 64000000.00 |
| 17 | 303 | Gule Horde FC | 64000000.00 |
| 19 | 207 | Blauw-Zwart FC | 58000000.00 |

4 rows.
<!-- /verified-output -->

The answer does everything in one query. PostgreSQL groups the rows first and works out window functions afterwards, so `rank()` can sort by `sum(income.amount)` directly. The Standard answer splits those two moments, which makes each one easier to inspect.

**What it costs:** two more queries. The one-query answer is shorter, but you cannot run its first half alone. I would keep the Standard answer at work, and Step 1 beside any ranking that other people will quote.

### Verified results

Both answers return 32 rows and four columns in the same sequence, sorted by `revenue_rank` and then `club_id`. The first ten rows have no tie. The shared rank is on rows 17 and 18 of your own grid, and in Step 2 above.

Standard:

<!-- verified-output:D10-Q01:standard -->
| revenue_rank | club_id | club_name | recognised_revenue |
| ---: | ---: | --- | ---: |
| 1 | 101 | Roten FC | 220000000.00 |
| 2 | 102 | Merengues FC | 205000000.00 |
| 3 | 103 | Rouge-et-Bleu FC | 190000000.00 |
| 4 | 106 | Citizens FC | 185000000.00 |
| 5 | 107 | Gunners FC | 165000000.00 |
| 6 | 105 | Nerazzurri FC | 150000000.00 |
| 7 | 108 | Blaugrana FC | 140000000.00 |
| 8 | 104 | Reds FC | 130000000.00 |
| 9 | 206 | Red Devils FC | 125000000.00 |
| 10 | 201 | Schwarzgelben FC | 110000000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D10-Q01:overkill -->
| revenue_rank | club_id | club_name | recognised_revenue |
| ---: | ---: | --- | ---: |
| 1 | 101 | Roten FC | 220000000.00 |
| 2 | 102 | Merengues FC | 205000000.00 |
| 3 | 103 | Rouge-et-Bleu FC | 190000000.00 |
| 4 | 106 | Citizens FC | 185000000.00 |
| 5 | 107 | Gunners FC | 165000000.00 |
| 6 | 105 | Nerazzurri FC | 150000000.00 |
| 7 | 108 | Blaugrana FC | 140000000.00 |
| 8 | 104 | Reds FC | 130000000.00 |
| 9 | 206 | Red Devils FC | 125000000.00 |
| 10 | 201 | Schwarzgelben FC | 110000000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Roten FC is first with £220,000,000.00, and Merengues FC is second with £205,000,000.00. In Step 2, Dragões FC and Gule Horde FC share 17th place. If the league pays or invites clubs by revenue rank, it needs a rule for a tie before it looks at the names.

A rank hides distance. The first two clubs are £15,000,000 apart, and the clubs in 14th and 15th place are £1,000,000 apart. Each pair is one rank apart.

The club in 14th place is Kanaryalar FC, and its August 2026 return is missing. Its true revenue could be higher than the £71,000,000.00 recorded here, so treat its rank as provisional.

### Could we simplify or skip this?

**You can skip `rank()` and number the sorted list from the top if** no two clubs have the same revenue. Step 1 is what shows it: the number of different amounts would have to match the number of clubs. No constraint promises that. Two clubs are free to earn the same amount.

**If that were not true,** one of two level clubs would be listed a place lower with no reason behind it. That is the case today, with 31 amounts for 32 clubs. Keep `rank()` for any list that is refreshed, because a tie can appear with new data.

### Try one more thing

Rank the clubs inside their own country too. Add this as a last column, with a comma after `recognised_revenue`:

```sql
    rank() over (
        partition by club.country_id
        order by club_revenue.recognised_revenue desc
    ) as country_rank
```

To verify it, look at the five clubs from England. From 1 to 5 they are Citizens FC, Gunners FC, Reds FC, Red Devils FC and Villans FC. Across the list, 16 clubs should have `country_rank` 1, because the 32 clubs come from 16 countries.

**You can now** rank a whole list, and explain why a tie-breaker belongs in the final sort and not in the window.

## D10-Q02 · Rank clubs by operating costs

### Purpose

**Level:** Intermediate · **You need:** operating costs from D05-Q02, and the ranking from D10-Q01

> "Rank the clubs by what they cost to run in 2026, most expensive first. I have seen two ways of numbering after a tie. Show me both, and tell me which one means eighth place." — Financial Controller

The measure is operating costs in GBP for 2026, wages included and distributions left out. An analyst uses the rank to choose which cost bases to review first.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_expense_recognised` and `vl.club`. Overkill also opens `vl.finance_category`.
- **One row represents** one cost in the view, and one club in the answer.
- **Columns to expect:** `cost_rank`, `cost_dense_rank`, `club_id`, `club_name`, `operating_costs`.

Rank 1 means the highest cost here. It is not a prize.

### Your turn

Return every club with its operating costs and two ranks, highest cost first. One rank should skip a number after a tie, and the other should not. Sort by `cost_rank`, then by `club_id`.

<details>
<summary>Hint 1</summary>

Two clubs share sixth place. How many clubs are ahead of the next one? How many different amounts are ahead of it?

</details>

<details>
<summary>Hint 2</summary>

Use the pattern from D10-Q01 with the cost view. Add `dense_rank()` with the same `over (...)` as `rank()`.

</details>

**Check yourself:** you should have 32 rows. The two ranks agree at the top of the list and differ in the last row.

### Standard solution

```sql
with club_cost as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    rank() over (order by club_cost.operating_costs desc) as cost_rank,
    dense_rank() over (order by club_cost.operating_costs desc) as cost_dense_rank,
    club.club_id,
    club.club_name,
    club_cost.operating_costs
from club_cost
inner join vl.club as club
    on club.club_id = club_cost.club_id
order by
    cost_rank,
    club.club_id;
```

- `club_cost` is the total from D05-Q02: 2026, no distributions and no organiser.
- `rank()` is one more than the number of clubs ahead. After two clubs in sixth place, seven clubs are ahead, so the next number is 8.
- **`dense_rank()`** is one more than the number of different amounts ahead. Two level clubs share one amount, so the next number is 7. It leaves no gaps.
- Both windows have the same `order by`, with the cost and nothing else. Only the way of counting is different.

Which one means eighth place? `rank()` does. Blaugrana FC has seven clubs above it, so it is the eighth most expensive club. Its dense rank of 7 says that it has the seventh highest amount.

**A common mistake:** filtering on the dense rank to get a fixed number of clubs. `cost_dense_rank <= 7` looks like "the seven most expensive", but it returns eight clubs. Nothing in the result says so.

To catch it, compare the last number of each rank with the number of clubs, as Step 1 does below. The dense rank stops at 31 for 32 clubs, so it is not counting clubs. `cost_rank <= 7` does return seven clubs here. A tie in seventh place would add another, so count the rows if the number has to be exact.

### Overkill solution

```sql
-- Step 1: how far does each kind of rank count?
with club_cost as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
),
ranked as (
    select
        club_cost.club_id,
        club_cost.operating_costs,
        rank() over (order by club_cost.operating_costs desc) as cost_rank,
        dense_rank() over (order by club_cost.operating_costs desc) as cost_dense_rank
    from club_cost
)
select
    count(*) as clubs,
    count(distinct ranked.operating_costs) as different_costs,
    max(ranked.cost_rank) as last_rank,
    max(ranked.cost_dense_rank) as last_dense_rank
from ranked;

-- Step 2: did the two level clubs spend their money in the same way?
select
    club.club_id,
    club.club_name,
    sum(cost.amount) filter (where category.category_group = 'employment') as employment_costs,
    sum(cost.amount) filter (where category.category_group = 'match_cost') as match_costs,
    sum(cost.amount) filter (where category.category_group = 'overhead') as overheads,
    sum(cost.amount) as operating_costs
from vl.v_expense_recognised as cost
inner join vl.finance_category as category
    on category.category_code = cost.category_code
inner join vl.club as club
    on club.club_id = cost.owner_id
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id in (105, 107)
group by
    club.club_id,
    club.club_name
order by club.club_id;

-- Answer: the same two ranks, one from counting clubs and one from counting costs
with club_cost as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    (
        select count(*)
        from club_cost as dearer
        where dearer.operating_costs > club_cost.operating_costs
    ) + 1 as cost_rank,
    (
        select count(distinct dearer.operating_costs)
        from club_cost as dearer
        where dearer.operating_costs > club_cost.operating_costs
    ) + 1 as cost_dense_rank,
    club.club_id,
    club.club_name,
    club_cost.operating_costs
from club_cost
inner join vl.club as club
    on club.club_id = club_cost.club_id
order by
    cost_rank,
    club.club_id;
```

Step 1 shows how far each rank counts. There are 32 clubs and 31 different costs. `rank()` ends at 32, the number of clubs. `dense_rank()` ends at 31, the number of amounts.

<!-- verified-output:D10-Q02:overkill-step-1 -->
| clubs | different_costs | last_rank | last_dense_rank |
| ---: | ---: | ---: | ---: |
| 32 | 31 | 32 | 31 |

1 row.
<!-- /verified-output -->

Step 2 asks whether level clubs are alike. It splits both totals by `category_group`, with one join to `vl.finance_category`. That table has one row per category, so no cost is repeated. Nerazzurri FC (105) and Gunners FC (107) both cost £132,855,065.18. Yet Nerazzurri FC spent £1,006,825.00 more on employment, and Gunners FC spent £1,340,542.76 more on matches.

<!-- verified-output:D10-Q02:overkill-step-2 -->
| club_id | club_name | employment_costs | match_costs | overheads | operating_costs |
| ---: | --- | ---: | ---: | ---: | ---: |
| 105 | Nerazzurri FC | 98984525.00 | 3120540.18 | 30750000.00 | 132855065.18 |
| 107 | Gunners FC | 97977700.00 | 4461082.94 | 30416282.24 | 132855065.18 |

2 rows.
<!-- /verified-output -->

The answer spells out the two definitions with look-ups and no window function. The first counts the dearer clubs and adds one. The second counts the different dearer amounts and adds one. The word `distinct` is the whole difference between the two ranks.

**What it costs:** two more queries, and an answer that reads the club totals again for every club. That does not matter for 32 clubs. The window version is shorter and says what it means, so I would keep that one.

### Verified results

Both answers return 32 rows and five columns in the same sequence, sorted by `cost_rank` and then `club_id`. The tie is on rows 6 and 7, and the two ranks differ from row 8 to the end.

Standard:

<!-- verified-output:D10-Q02:standard -->
| cost_rank | cost_dense_rank | club_id | club_name | operating_costs |
| ---: | ---: | ---: | --- | ---: |
| 1 | 1 | 101 | Roten FC | 183811214.90 |
| 2 | 2 | 102 | Merengues FC | 175792522.80 |
| 3 | 3 | 103 | Rouge-et-Bleu FC | 166008197.39 |
| 4 | 4 | 106 | Citizens FC | 155875925.78 |
| 5 | 5 | 104 | Reds FC | 133635097.31 |
| 6 | 6 | 105 | Nerazzurri FC | 132855065.18 |
| 6 | 6 | 107 | Gunners FC | 132855065.18 |
| 8 | 7 | 108 | Blaugrana FC | 122125965.63 |
| 9 | 8 | 206 | Red Devils FC | 111071553.71 |
| 10 | 9 | 202 | Giallorossi FC | 99650412.44 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D10-Q02:overkill -->
| cost_rank | cost_dense_rank | club_id | club_name | operating_costs |
| ---: | ---: | ---: | --- | ---: |
| 1 | 1 | 101 | Roten FC | 183811214.90 |
| 2 | 2 | 102 | Merengues FC | 175792522.80 |
| 3 | 3 | 103 | Rouge-et-Bleu FC | 166008197.39 |
| 4 | 4 | 106 | Citizens FC | 155875925.78 |
| 5 | 5 | 104 | Reds FC | 133635097.31 |
| 6 | 6 | 105 | Nerazzurri FC | 132855065.18 |
| 6 | 6 | 107 | Gunners FC | 132855065.18 |
| 8 | 7 | 108 | Blaugrana FC | 122125965.63 |
| 9 | 8 | 206 | Red Devils FC | 111071553.71 |
| 10 | 9 | 202 | Giallorossi FC | 99650412.44 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Nerazzurri FC and Gunners FC are joint sixth. Blaugrana FC, on the next row, is eighth by `cost_rank` and seventh by `cost_dense_rank`. Both numbers are right, because they answer different questions. In a report I would show `cost_rank` and call it "place".

The Financial Controller can start a cost review with the first five clubs. A high cost is not a fault, though. Compare this list with D10-Q01: the four clubs that cost the most are also the four that earned the most. The rank says nothing yet about whether a club can afford it.

### Could we simplify or skip this?

**You can skip one of the two ranks if** no two clubs have the same cost, because the two columns would then be identical. Step 1 shows whether that holds: `different_costs` would match `clubs`. No constraint guarantees it.

**If that were not true,** and nobody named the kind of rank, two reports could give Blaugrana FC two different places. Neither would show an error. Today it is not true, so keep the kind of rank in the column name even when you show only one.

### Try one more thing

Rank the cheapest club first. Remove `desc` from both windows and keep everything else. To verify it, check that Owls FC is first. The level pair should now show 26 in both columns. Reds FC comes next with 28 and 27, and the last row ends at 32 and 31.

**You can now** read both kinds of rank, and say which one counts clubs and which one counts amounts.

## D10-Q03 · Compare positions across years

### Purpose

**Level:** Intermediate · **You need:** the revenue ranking from D10-Q01, and CTEs from Day 09

> "Who moved up the revenue table between 2025 and 2026, and who moved down? If we have no position for a club in 2025, say that. Don't call it new." — Chief Financial Officer

The measure is a club's place by recognised revenue in each year, and the number of places gained. An analyst uses it to see whether a club kept pace with the others, which its own growth does not show.

### Before you start

- **Data:** the clean installed database, which holds income for 2025 and 2026.
- **Open:** `vl.club_return`, `vl.v_income_recognised`, `vl.reporting_period` and `vl.club`.
- **One row represents** one club in one year inside the CTEs, and one club in the answer.
- **Columns to expect:** `current_rank`, `club_id`, `club_name`, `previous_rank`, `places_gained`, `movement`.

`vl.reporting_period` has one row for each month, with its `financial_year`. `vl.club_return` has one row for each club and month, and says whether the income return arrived.

**Three decisions before we start:**

- If no return arrived for a whole year, the revenue is unknown. The club gets no rank for that year.
- If returns arrived and the club reported nothing, the revenue is 0.00. That is a real figure, and it gets a rank.
- If only part of a year is missing, I rank what was recorded and say so. This affects Kanaryalar FC in 2026.

### Your turn

Return each club's 2026 rank, its 2025 rank and the places it gained. A fall is a negative number. Label the movement `Up`, `Down`, `Same` or `No 2025 rank`. Sort by the 2026 rank, then by `club_id`.

<details>
<summary>Hint 1</summary>

A club had no income rows in 2025. Is its revenue zero or unknown? Which table can tell you?

</details>

<details>
<summary>Hint 2</summary>

Build one row per club and year, and rank inside each year. Then `lag(...) over (partition by club_id order by financial_year)` brings the earlier rank onto the later row. Filter to 2026 only after that.

</details>

**Check yourself:** you should have 32 rows. Three clubs moved up, and one has no 2025 rank.

### Standard solution

```sql
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status <> 'missing') as returns_received
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where income.movement_class = 'external'
    group by
        income.owner_id,
        period.financial_year
),
club_year as (
    select
        year_return.club_id,
        year_return.financial_year,
        case
            when year_return.returns_received > 0 then coalesce(year_income.income_total, 0.00)
        end as revenue
    from year_return
    left join year_income
        on year_income.club_id = year_return.club_id
        and year_income.financial_year = year_return.financial_year
),
ranked as (
    select
        club_id,
        financial_year,
        case
            when revenue is not null then rank() over (
                partition by financial_year
                order by revenue desc nulls last
            )
        end as revenue_rank
    from club_year
),
compared as (
    select
        club_id,
        financial_year,
        revenue_rank as current_rank,
        lag(revenue_rank) over (
            partition by club_id
            order by financial_year
        ) as previous_rank
    from ranked
)
select
    compared.current_rank,
    club.club_id,
    club.club_name,
    compared.previous_rank,
    compared.previous_rank - compared.current_rank as places_gained,
    case
        when compared.previous_rank is null then 'No 2025 rank'
        when compared.current_rank < compared.previous_rank then 'Up'
        when compared.current_rank > compared.previous_rank then 'Down'
        else 'Same'
    end as movement
from compared
inner join vl.club as club
    on club.club_id = compared.club_id
where compared.financial_year = 2026
order by
    compared.current_rank,
    club.club_id;
```

- `year_return` starts from the returns, so every club has a row for both years: 64 rows. It counts the returns that arrived.
- `year_income` adds up external income by club and year. It also holds the organiser, which finds no match in the next step.
- `club_year` joins the two at the same grain. With at least one return, a missing total becomes 0.00. With none, `case` leaves NULL.
- `ranked` ranks inside each year, because of `partition by financial_year`. `nulls last` matters, because in a descending sort PostgreSQL puts NULL first. Without it, Kanaryalar FC takes first place for 2025 and Roten FC drops to second. With it, Kanaryalar FC is 32nd, and the `case` around it removes that rank.
- **`lag()`** reads a value from an earlier row of the same partition, here the row before. For each club the rows are in year order, so the 2026 row receives the 2025 rank.
- `places_gained` is the old rank minus the new one. Going from 9 to 8 is a gain, so it is +1.
- The movement tests NULL first. Otherwise a club with no 2025 rank would reach `else` and be labelled `Same`.

`lag()` looks at rows, not at years. If a club had no row for 2025, `lag()` would return whatever row came before, or NULL if there was none. That is why I made sure that every club has a row for each year, even when the figure is unknown.

**A common mistake:** putting `where financial_year = 2026` in the same step as `lag()`. The filter runs before the window function, so the 2025 rows are already gone. All 32 previous ranks are NULL, and every club says `No 2025 rank`.

To catch it, count the clubs with that label. There should be one. Do the window in one step and the filter in the next.

### Overkill solution

```sql
-- Step 1: does every club have a row for both years, and which revenue is not known?
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status <> 'missing') as returns_received
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where income.movement_class = 'external'
    group by
        income.owner_id,
        period.financial_year
)
select
    year_return.financial_year,
    count(*) as clubs,
    count(year_income.club_id) as clubs_with_income,
    count(*) filter (where year_return.returns_received = 0) as clubs_with_no_return,
    count(*) filter (where year_return.returns_received between 1 and 11) as clubs_with_part_year
from year_return
left join year_income
    on year_income.club_id = year_return.club_id
    and year_income.financial_year = year_return.financial_year
group by year_return.financial_year
order by year_return.financial_year;

-- Step 2: what do lag and lead see from each row of three clubs?
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status <> 'missing') as returns_received
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where income.movement_class = 'external'
    group by
        income.owner_id,
        period.financial_year
),
club_year as (
    select
        year_return.club_id,
        year_return.financial_year,
        year_return.returns_received,
        case
            when year_return.returns_received > 0 then coalesce(year_income.income_total, 0.00)
        end as revenue
    from year_return
    left join year_income
        on year_income.club_id = year_return.club_id
        and year_income.financial_year = year_return.financial_year
),
ranked as (
    select
        club_year.club_id,
        club_year.financial_year,
        club_year.returns_received,
        club_year.revenue,
        case
            when club_year.revenue is not null then rank() over (
                partition by club_year.financial_year
                order by club_year.revenue desc nulls last
            )
        end as revenue_rank
    from club_year
),
compared as (
    select
        ranked.club_id,
        ranked.financial_year,
        ranked.returns_received,
        ranked.revenue,
        ranked.revenue_rank,
        lag(ranked.revenue_rank) over (
            partition by ranked.club_id
            order by ranked.financial_year
        ) as lag_rank,
        lead(ranked.revenue_rank) over (
            partition by ranked.club_id
            order by ranked.financial_year
        ) as lead_rank
    from ranked
)
select
    compared.club_id,
    compared.financial_year,
    compared.returns_received,
    compared.revenue,
    compared.revenue_rank,
    compared.lag_rank,
    compared.lead_rank
from compared
where compared.club_id in (107, 307, 406)
order by
    compared.club_id,
    compared.financial_year;

-- Answer: the same comparison, standing on 2025 and looking forward with lead
with club_year as (
    select
        monthly.club_id,
        period.financial_year,
        case
            when count(*) filter (where monthly.return_status <> 'missing') > 0 then coalesce(
                (
                    select sum(income.amount)
                    from vl.v_income_recognised as income
                    inner join vl.reporting_period as income_period
                        on income_period.period_id = income.period_id
                    where income.owner_id = monthly.club_id
                        and income_period.financial_year = period.financial_year
                        and income.movement_class = 'external'
                ),
                0.00
            )
        end as revenue
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
ranked as (
    select
        club_year.club_id,
        club_year.financial_year,
        case
            when club_year.revenue is not null then rank() over (
                partition by club_year.financial_year
                order by club_year.revenue desc nulls last
            )
        end as revenue_rank
    from club_year
),
compared as (
    select
        ranked.club_id,
        ranked.financial_year,
        ranked.revenue_rank as previous_rank,
        lead(ranked.revenue_rank) over (
            partition by ranked.club_id
            order by ranked.financial_year
        ) as current_rank
    from ranked
)
select
    compared.current_rank,
    club.club_id,
    club.club_name,
    compared.previous_rank,
    compared.previous_rank - compared.current_rank as places_gained,
    case
        when compared.previous_rank is null then 'No 2025 rank'
        when compared.current_rank < compared.previous_rank then 'Up'
        when compared.current_rank > compared.previous_rank then 'Down'
        else 'Same'
    end as movement
from compared
inner join vl.club as club
    on club.club_id = compared.club_id
where compared.financial_year = 2025
order by
    compared.current_rank,
    club.club_id;
```

Step 1 checks the frame before anything is ranked. Both years have 32 clubs. In 2025 only 30 have income rows, and one of the other two sent no return at all. In 2026 all 32 have income, but one has only part of a year.

<!-- verified-output:D10-Q03:overkill-step-1 -->
| financial_year | clubs | clubs_with_income | clubs_with_no_return | clubs_with_part_year |
| ---: | ---: | ---: | ---: | ---: |
| 2025 | 32 | 30 | 1 | 0 |
| 2026 | 32 | 32 | 0 | 1 |

2 rows.
<!-- /verified-output -->

Step 2 shows both directions for three clubs. **`lead()`** is the opposite of `lag()`: it reads a value from a later row.

- Gunners FC (107) is the normal case. Its 2025 row looks forward to 5, and its 2026 row looks back to 6.
- Kanaryalar FC (307) sent no return in 2025, so its revenue and rank are NULL. Its 2026 row looks back at that NULL.
- Sang et Or FC (406) sent 12 returns in 2025, all with nothing to report. Its revenue is 0.00, and it was 31st of the 31 clubs that could be ranked.

Each club's 2025 row has nothing behind it, and its 2026 row has nothing in front of it. Those gaps are the edges of the data. The gap for Kanaryalar FC is a different kind: the row is there and the figure is not.

<!-- verified-output:D10-Q03:overkill-step-2 -->
| club_id | financial_year | returns_received | revenue | revenue_rank | lag_rank | lead_rank |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 107 | 2025 | 12 | 121477400.82 | 6 | [NULL] | 5 |
| 107 | 2026 | 12 | 165000000.00 | 5 | 6 | [NULL] |
| 307 | 2025 | 0 | [NULL] | [NULL] | [NULL] | 14 |
| 307 | 2026 | 11 | 71000000.00 | 14 | [NULL] | [NULL] |
| 406 | 2025 | 12 | 0.00 | 31 | [NULL] | 29 |
| 406 | 2026 | 12 | 27000000.00 | 29 | 31 | [NULL] |

6 rows.
<!-- /verified-output -->

The answer stands on the 2025 row and looks forward with `lead()`. It also collects the income with a look-up instead of a join. It matches the Standard answer in all 32 rows, so a second route for the direction and for the join gives the same result.

**What it costs:** a look-up for each club and year, and a second version of the rules about missing returns. Use `lag()` for a report on this year. `lead()` suits a question that starts in the past, such as "what happened next to last year's top ten?"

### Verified results

Both answers return 32 rows and six columns in the same sequence, sorted by `current_rank` and then `club_id`. The first ten rows show two clubs going up and two going down.

Standard:

<!-- verified-output:D10-Q03:standard -->
| current_rank | club_id | club_name | previous_rank | places_gained | movement |
| ---: | ---: | --- | ---: | ---: | --- |
| 1 | 101 | Roten FC | 1 | 0 | Same |
| 2 | 102 | Merengues FC | 2 | 0 | Same |
| 3 | 103 | Rouge-et-Bleu FC | 3 | 0 | Same |
| 4 | 106 | Citizens FC | 4 | 0 | Same |
| 5 | 107 | Gunners FC | 6 | 1 | Up |
| 6 | 105 | Nerazzurri FC | 5 | -1 | Down |
| 7 | 108 | Blaugrana FC | 7 | 0 | Same |
| 8 | 104 | Reds FC | 9 | 1 | Up |
| 9 | 206 | Red Devils FC | 8 | -1 | Down |
| 10 | 201 | Schwarzgelben FC | 10 | 0 | Same |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D10-Q03:overkill -->
| current_rank | club_id | club_name | previous_rank | places_gained | movement |
| ---: | ---: | --- | ---: | ---: | --- |
| 1 | 101 | Roten FC | 1 | 0 | Same |
| 2 | 102 | Merengues FC | 2 | 0 | Same |
| 3 | 103 | Rouge-et-Bleu FC | 3 | 0 | Same |
| 4 | 106 | Citizens FC | 4 | 0 | Same |
| 5 | 107 | Gunners FC | 6 | 1 | Up |
| 6 | 105 | Nerazzurri FC | 5 | -1 | Down |
| 7 | 108 | Blaugrana FC | 7 | 0 | Same |
| 8 | 104 | Reds FC | 9 | 1 | Up |
| 9 | 206 | Red Devils FC | 8 | -1 | Down |
| 10 | 201 | Schwarzgelben FC | 10 | 0 | Same |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Gunners FC went from sixth to fifth and changed places with Nerazzurri FC. Reds FC and Red Devils FC did the same in eighth and ninth. The other six clubs in the table above did not move.

In your own grid of 32 rows, more clubs fell than rose: 15 went down and three went up. Part of the reason is in 14th place. Kanaryalar FC had no 2025 rank, and in 2026 it came in above 18 clubs. Each of those 18 is one place lower than it would be without Kanaryalar FC. Without that club, eight of the 15 falls disappear.

So the Chief Financial Officer should not read "down one" as a bad year. Blauw-Zwart FC went from 18th to 19th, while its revenue rose from £49,052,772.30 to £58,000,000.00. The rank compares a club with the others that could be ranked, 31 in one year and 32 in the next.

### Could we simplify or skip this?

**You can skip the list of returns, and start from the income rows, if** every club has income rows in both years. Step 1 tests it: `clubs_with_income` would be 32 twice. The check `returns_complete` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) is what lets me rely on the returns instead. It confirms 768 club months, which is 32 clubs for 24 months.

**If that were not true,** as today, Sang et Or FC would have no 2025 row. `lag()` would return NULL, and a club that reported zero would look the same as one that sent no return. No error would warn you.

### Try one more thing

See how much of the movement comes from one club. Add this line to `year_return`, above its `group by`:

```sql
    where monthly.club_id <> 307
```

To verify it, check that you have 31 rows, none of them labelled `No 2025 rank`. Seven clubs should now be going down instead of 15. Sang et Or FC should gain three places instead of two.

**You can now** look back and forward along ordered rows, and explain the difference between a missing row and an unknown figure.

## D10-Q04 · Calculate comparable revenue growth

### Purpose

**Level:** Intermediate · **You need:** `nullif` and the status labels from D07-Q05, and `lag()` from D10-Q03 for Overkill

> "How fast did each club's revenue grow from 2025 to 2026, on a like-for-like basis? If you can't give me a figure, put that club at the top and tell me why." — Head of Financial Analysis

The measure is growth in **comparable revenue**: income from the streams that clubs had in both years. An analyst uses it to see how those streams changed, without the tickets, venue hire and distributions that the new competition added.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_income_recognised`, `vl.finance_category`, `vl.club_return` and `vl.club`. Overkill also opens `vl.reporting_period`.
- **One row represents** one club.
- **Columns to expect:** `club_id`, `club_name`, `revenue_2025`, `revenue_2026`, `growth_pct`, `growth_status`.

`vl.finance_category` marks the comparable streams with `is_comparable`. They are club sponsorship, merchandise and domestic operations. The league began in September 2026, so its ticket sales have no 2025 figure to compare with.

**The rule, agreed before we start:**

| Situation | Growth | `growth_status` |
| --- | --- | --- |
| A return is `missing` in either year | NULL | `Unknown: return missing` |
| Every return arrived, and 2025 is zero | NULL | `Undefined: no 2025 revenue` |
| Every return arrived, and 2025 is above zero | A percentage | `Measured` |

This is stricter than D10-Q03. A rank can be provisional, but a percentage built on 11 months would look exact and could be wrong.

### Your turn

Return the comparable revenue of each club in both years, the growth to one decimal place, and the status. Put the clubs with no growth figure first, then the highest growth. Finish the sort with `club_id`.

<details>
<summary>Hint 1</summary>

A club earned nothing in 2025 and £22.9 million in 2026. What percentage is that? Now suppose you did not know the first figure. Is it the same answer?

</details>

<details>
<summary>Hint 2</summary>

Make two totals per club with `sum(...) filter (where ...)`, one for each year. Count the missing returns in another CTE. Then divide the change by `nullif(revenue_2025, 0)`.

</details>

**Check yourself:** you should have 32 rows: 30 with a percentage and two with a label that says why not.

### Standard solution

```sql
with club_income as (
    select
        income.owner_id as club_id,
        sum(income.amount) filter (where income.period_id between 202501 and 202512) as income_2025,
        sum(income.amount) filter (where income.period_id between 202601 and 202612) as income_2026
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where category.is_comparable = true
    group by income.owner_id
),
return_gap as (
    select
        club_id,
        count(*) filter (where period_id between 202501 and 202512) as missing_2025,
        count(*) filter (where period_id between 202601 and 202612) as missing_2026
    from vl.club_return
    where return_status = 'missing'
    group by club_id
),
comparable as (
    select
        club.club_id,
        club.club_name,
        case
            when coalesce(return_gap.missing_2025, 0) = 0 then coalesce(club_income.income_2025, 0.00)
        end as revenue_2025,
        case
            when coalesce(return_gap.missing_2026, 0) = 0 then coalesce(club_income.income_2026, 0.00)
        end as revenue_2026
    from vl.club as club
    left join club_income
        on club_income.club_id = club.club_id
    left join return_gap
        on return_gap.club_id = club.club_id
)
select
    club_id,
    club_name,
    revenue_2025,
    revenue_2026,
    round(100 * (revenue_2026 - revenue_2025) / nullif(revenue_2025, 0), 1) as growth_pct,
    case
        when revenue_2025 is null
            or revenue_2026 is null then 'Unknown: return missing'
        when revenue_2025 = 0 then 'Undefined: no 2025 revenue'
        else 'Measured'
    end as growth_status
from comparable
order by
    growth_pct desc nulls first,
    club_id;
```

- `club_income` joins each amount to its category and keeps the comparable ones. Conditional aggregation then gives one total for each year.
- `return_gap` counts missing returns by year. Clubs with none are not in it at all.
- `comparable` starts from the 32 clubs. `coalesce(return_gap.missing_2025, 0) = 0` reads "no return is missing". Only then may a missing total become 0.00.
- `100 * (revenue_2026 - revenue_2025) / nullif(revenue_2025, 0)` is the change divided by the starting figure. `nullif` turns a zero start into NULL. Without it, PostgreSQL stops with "division by zero" and returns no rows at all. One club, Sang et Or FC, is enough to cause that.
- The `case` tests unknown before zero. That order would matter for a club with a zero 2025 and a missing return in 2026. No club is in that position today.
- `nulls first` states what the request asks for. It is also what PostgreSQL does by default in a descending sort.

**A common mistake:** comparing all income in both years, by leaving out the `is_comparable` line. Tickets, the hire of the final's venue and the league's distributions then count in 2026 and have nothing opposite them in 2025. Growth for Schwarzgelben FC goes from 16.1% to 29.5%, and the clubs change order. Owls FC becomes the fastest-growing club, at 41.6% instead of 11.7%. There is no error.

To catch it, list each kind of income by year, as Step 1 does below. A stream with an amount in one year and nothing in the other does not belong in a like-for-like figure.

### Overkill solution

```sql
-- Step 1: which kinds of income did clubs have in both years?
select
    income.category_code,
    category.is_comparable,
    sum(income.amount) filter (where income.period_id between 202501 and 202512) as income_2025,
    sum(income.amount) filter (where income.period_id between 202601 and 202612) as income_2026
from vl.v_income_recognised as income
inner join vl.finance_category as category
    on category.category_code = income.category_code
where income.owner_id <> 1
group by
    income.category_code,
    category.is_comparable
order by
    category.is_comparable desc,
    income.category_code;

-- Step 2: which returns were missing or nil, and in which year?
select
    monthly.club_id,
    period.financial_year,
    monthly.return_status,
    count(*) as months
from vl.club_return as monthly
inner join vl.reporting_period as period
    on period.period_id = monthly.period_id
where monthly.return_status <> 'submitted'
group by
    monthly.club_id,
    period.financial_year,
    monthly.return_status
order by
    monthly.club_id,
    period.financial_year;

-- Step 3: for one club, how much would ticket income change the growth?
with one_club as (
    select
        income.owner_id as club_id,
        sum(income.amount) filter (
            where category.is_comparable = true
                and income.period_id between 202501 and 202512
        ) as comparable_2025,
        sum(income.amount) filter (
            where category.is_comparable = true
                and income.period_id between 202601 and 202612
        ) as comparable_2026,
        sum(income.amount) filter (
            where income.category_code = 'ticketing'
                and income.period_id between 202601 and 202612
        ) as tickets_2026
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where income.owner_id = 407
    group by income.owner_id
)
select
    one_club.club_id,
    one_club.comparable_2025,
    one_club.comparable_2026,
    one_club.tickets_2026,
    round(
        100 * (one_club.comparable_2026 - one_club.comparable_2025) / one_club.comparable_2025, 1
    ) as growth_without_tickets,
    round(
        100 * (one_club.comparable_2026 + one_club.tickets_2026 - one_club.comparable_2025)
            / one_club.comparable_2025, 1
    ) as growth_with_tickets
from one_club;

-- Answer: the same growth, with one row per club and year, and lag for the year before
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status = 'missing') as missing_months
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where category.is_comparable = true
    group by
        income.owner_id,
        period.financial_year
),
club_year as (
    select
        year_return.club_id,
        year_return.financial_year,
        case
            when year_return.missing_months = 0 then coalesce(year_income.income_total, 0.00)
        end as revenue
    from year_return
    left join year_income
        on year_income.club_id = year_return.club_id
        and year_income.financial_year = year_return.financial_year
),
compared as (
    select
        club_year.club_id,
        club_year.financial_year,
        lag(club_year.revenue) over (
            partition by club_year.club_id
            order by club_year.financial_year
        ) as revenue_2025,
        club_year.revenue as revenue_2026
    from club_year
)
select
    club.club_id,
    club.club_name,
    compared.revenue_2025,
    compared.revenue_2026,
    case
        when compared.revenue_2025 > 0
            then round(100 * compared.revenue_2026 / compared.revenue_2025 - 100, 1)
    end as growth_pct,
    case
        when compared.revenue_2025 is null
            or compared.revenue_2026 is null then 'Unknown: return missing'
        when compared.revenue_2025 = 0 then 'Undefined: no 2025 revenue'
        else 'Measured'
    end as growth_status
from compared
inner join vl.club as club
    on club.club_id = compared.club_id
where compared.financial_year = 2026
order by
    growth_pct desc nulls first,
    club.club_id;
```

Step 1 lists every kind of income that clubs have. The three comparable streams have an amount in both years. The other three have nothing in 2025, and tickets alone come to £313,943,569.00 in 2026.

<!-- verified-output:D10-Q04:overkill-step-1 -->
| category_code | is_comparable | income_2025 | income_2026 |
| --- | --- | ---: | ---: |
| club_sponsorship | t | 555190000.00 | 670478333.34 |
| domestic_operations | t | 1247535530.35 | 1411145191.53 |
| merchandise | t | 291220553.60 | 327932906.13 |
| broadcast_distribution_received | f | [NULL] | 40000000.00 |
| ticketing | f | [NULL] | 313943569.00 |
| venue_hire_received | f | [NULL] | 1500000.00 |

6 rows.
<!-- /verified-output -->

Step 2 lists the returns that were not a normal submission. Kanaryalar FC (307) has 12 missing months in 2025 and one in 2026, so neither year is known. Sang et Or FC (406) has 12 `nil` returns in 2025, which is a confirmed zero. Owls FC (408) has one `nil` month in 2026. Its year is complete, so it keeps its growth figure of 11.7%.

<!-- verified-output:D10-Q04:overkill-step-2 -->
| club_id | financial_year | return_status | months |
| ---: | ---: | --- | ---: |
| 307 | 2025 | missing | 12 |
| 307 | 2026 | missing | 1 |
| 406 | 2025 | nil | 12 |
| 408 | 2026 | nil | 1 |

4 rows.
<!-- /verified-output -->

Step 3 puts a size on the mistake for one club, Mørkeblå FC (407). Its comparable revenue grew by 7.6%. Adding only its tickets would turn that into 27.1%. Both figures come from correct amounts. In the second one, though, £3,989,354.50 of the increase is tickets, and only £1,554,816.47 is comparable growth.

<!-- verified-output:D10-Q04:overkill-step-3 -->
| club_id | comparable_2025 | comparable_2026 | tickets_2026 | growth_without_tickets | growth_with_tickets |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 407 | 20455829.03 | 22010645.50 | 3989354.50 | 7.6 | 27.1 |

1 row.
<!-- /verified-output -->

The answer builds one row per club and year and uses `lag()` on the revenue itself, not on a rank. It also writes growth another way: the new figure as a percentage of the old one, less 100. It divides only when the 2025 figure is above zero, so it does not need `nullif`.

**What it costs:** three more queries, and one more CTE in the answer. The yearly rows pay off when a third year arrives, because `lag()` then gives every year its own comparison. For two fixed years I would keep the Standard answer.

### Verified results

Both answers return 32 rows and six columns in the same sequence. The two clubs with no figure come first, then `growth_pct` from high to low, then `club_id`.

Standard:

<!-- verified-output:D10-Q04:standard -->
| club_id | club_name | revenue_2025 | revenue_2026 | growth_pct | growth_status |
| ---: | --- | ---: | ---: | ---: | --- |
| 307 | Kanaryalar FC | [NULL] | [NULL] | [NULL] | Unknown: return missing |
| 406 | Sang et Or FC | 0.00 | 22883219.50 | [NULL] | Undefined: no 2025 revenue |
| 201 | Schwarzgelben FC | 85811332.17 | 99619370.50 | 16.1 | Measured |
| 204 | Villans FC | 50000000.01 | 57992736.50 | 16.0 | Measured |
| 108 | Blaugrana FC | 103811466.90 | 118029089.50 | 13.7 | Measured |
| 308 | Hirnyky FC | 32405714.76 | 36852253.00 | 13.7 | Measured |
| 208 | Verdiblancos FC | 57595419.98 | 65364641.50 | 13.5 | Measured |
| 106 | Citizens FC | 152932949.75 | 172701741.50 | 12.9 | Measured |
| 101 | Roten FC | 177075044.63 | 199825927.00 | 12.8 | Measured |
| 404 | Kitrinomavri FC | 27158362.30 | 30639782.00 | 12.8 | Measured |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D10-Q04:overkill -->
| club_id | club_name | revenue_2025 | revenue_2026 | growth_pct | growth_status |
| ---: | --- | ---: | ---: | ---: | --- |
| 307 | Kanaryalar FC | [NULL] | [NULL] | [NULL] | Unknown: return missing |
| 406 | Sang et Or FC | 0.00 | 22883219.50 | [NULL] | Undefined: no 2025 revenue |
| 201 | Schwarzgelben FC | 85811332.17 | 99619370.50 | 16.1 | Measured |
| 204 | Villans FC | 50000000.01 | 57992736.50 | 16.0 | Measured |
| 108 | Blaugrana FC | 103811466.90 | 118029089.50 | 13.7 | Measured |
| 308 | Hirnyky FC | 32405714.76 | 36852253.00 | 13.7 | Measured |
| 208 | Verdiblancos FC | 57595419.98 | 65364641.50 | 13.5 | Measured |
| 106 | Citizens FC | 152932949.75 | 172701741.50 | 12.9 | Measured |
| 101 | Roten FC | 177075044.63 | 199825927.00 | 12.8 | Measured |
| 404 | Kitrinomavri FC | 27158362.30 | 30639782.00 | 12.8 | Measured |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Schwarzgelben FC grew the fastest of the 30 clubs that can be measured, at 16.1%. The first two rows need a different conversation. Kanaryalar FC has to send its missing returns before anyone can answer. Sang et Or FC has sent everything, and no percentage exists: it went from nothing to £22,883,219.50. For that club I would report the amount.

The Head of Financial Analysis can use the list to choose which clubs to ask about their plans. A percentage is not a size, however. Roten FC grew by 12.8%, less than Schwarzgelben FC, and added £22,750,882.37, which is more money.

The figure also leaves out tickets, the venue hire and the league's distributions. It describes three streams, not everything the clubs earned.

### Could we simplify or skip this?

**You can skip the `is_comparable` line if** clubs had every kind of income in both years. Step 1 tests it: no category would be empty in either year. The constraint `finance_category_flags_ok` does not test it. It only stops a cost category from being marked commercial or comparable.

**If that were not true,** as today, growth would be overstated for all 30 measured clubs, with no error. If the league plays on in 2027, tickets will have a year before them, although the 2026 figure starts only in September. Someone has to decide when a stream becomes comparable, so keep the flag and keep Step 1.

### Try one more thing

Show the change in pounds beside the percentage. Add `revenue_2026 - revenue_2025 as growth_amount` above the `round` line, with a comma after it. To verify it, check that Roten FC shows 22750882.37 and Schwarzgelben FC shows 13808038.33. Sang et Or FC should have an amount and still no percentage.

**You can now** calculate growth on a fair base, and give an unknown start and a zero start two different labels.

## D10-Q05 · Build the performance overview

### Purpose

**Level:** Intermediate · **You need:** all four exercises above, and the snapshot from D05-Q05; this is the Phase 2 checkpoint

> "One line for each club for 2026: how it did in its group, what it earned and spent, its operating result and its average home crowd. Show me who comes first for each, but don't add them up into a score." — Chief Executive of the Victors League

There are four measures, each with its own unit:

- **Sport:** points from six group matches.
- **Costs:** operating costs in GBP. First place means the highest cost.
- **Money left over:** the operating result in GBP, before distributions and prizes.
- **Venue:** average turnstile attendance at home matches.

An analyst uses the page to see where a club is strong on one measure and weak on another.

### Before you start

- **Data:** the clean installed database, with the 2026 season completed.
- **Open:** `vl.v_group_standing`, `vl.v_income_recognised`, `vl.v_expense_recognised`, `vl.club_return`, `vl.v_match_attendance` and `vl.club`. Overkill also opens `vl.v_club_financial_year`.
- **One row represents** one club. Each view starts at its own grain: a club, a piece of income, a cost, a club month or a match.
- **Columns to expect:** `club_name`, `group_place`, `points`, `points_rank`, `recorded_income`, `operating_costs`, `cost_rank`, `operating_result`, `result_rank`, `missing_months`, `average_home_crowd`, `crowd_rank`, `first_for`.

**Three decisions before we start:**

- `recorded_income` is external income plus operating transfers, as on Day 05. In 2026 that adds the £1,500,000 that Citizens FC received for hosting the final, so its figure is higher than in D10-Q01.
- If a monthly return is missing, the operating result is not known. It stays NULL and gets no rank, and `missing_months` says why.
- The final is played at a neutral ground, so it is in nobody's average crowd.

### Your turn

Build the overview for 2026 with a rank for each of the four measures. In `first_for`, name what the club is first for, if anything. Sort by operating result, highest first, with an unknown result at the end. Then sort by club name.

<details>
<summary>Hint 1</summary>

A club has three to six home matches and hundreds of costs. What happens to the costs if you join both lists to the club and then add up?

</details>

<details>
<summary>Hint 2</summary>

Write one CTE for each subject, and end each one with a single row per club. Join them to `vl.club`, then rank in a later step. `concat_ws(', ', ...)` joins the labels that are not NULL.

</details>

**Check yourself:** you should have 32 rows. One club has no operating result. Two clubs share first place on points, and one club is first for two measures.

### Standard solution

```sql
with sporting as (
    select
        club_id,
        concat(group_position, group_code) as group_place,
        points
    from vl.v_group_standing
),
income_total as (
    select
        owner_id as club_id,
        sum(amount) as recorded_income
    from vl.v_income_recognised
    where period_id between 202601 and 202612
        and movement_class <> 'distribution'
        and owner_id <> 1
    group by owner_id
),
cost_total as (
    select
        owner_id as club_id,
        sum(amount) as operating_costs
    from vl.v_expense_recognised
    where period_id between 202601 and 202612
        and movement_class <> 'distribution'
        and owner_id <> 1
    group by owner_id
),
return_check as (
    select
        club_id,
        count(*) filter (where return_status = 'missing') as missing_months
    from vl.club_return
    where period_id between 202601 and 202612
    group by club_id
),
venue as (
    select
        host_club_id as club_id,
        avg(turnstile_attendance) as average_crowd
    from vl.v_match_attendance
    where is_neutral = false
    group by host_club_id
),
overview as (
    select
        club.club_name,
        sporting.group_place,
        sporting.points,
        income_total.recorded_income,
        cost_total.operating_costs,
        case
            when return_check.missing_months = 0
                then income_total.recorded_income - cost_total.operating_costs
        end as operating_result,
        return_check.missing_months,
        venue.average_crowd
    from vl.club as club
    inner join sporting
        on sporting.club_id = club.club_id
    inner join income_total
        on income_total.club_id = club.club_id
    inner join cost_total
        on cost_total.club_id = club.club_id
    inner join return_check
        on return_check.club_id = club.club_id
    inner join venue
        on venue.club_id = club.club_id
),
ranked as (
    select
        overview.*,
        rank() over (order by points desc) as points_rank,
        rank() over (order by operating_costs desc) as cost_rank,
        case
            when operating_result is not null
                then rank() over (order by operating_result desc nulls last)
        end as result_rank,
        rank() over (order by average_crowd desc) as crowd_rank
    from overview
)
select
    club_name,
    group_place,
    points,
    points_rank,
    recorded_income,
    operating_costs,
    cost_rank,
    operating_result,
    result_rank,
    missing_months,
    round(average_crowd, 0) as average_home_crowd,
    crowd_rank,
    concat_ws(
        ', ',
        case when points_rank = 1 then 'most points' end,
        case when cost_rank = 1 then 'highest costs' end,
        case when result_rank = 1 then 'best result' end,
        case when crowd_rank = 1 then 'biggest crowd' end
    ) as first_for
from ranked
order by
    operating_result desc nulls last,
    club_name;
```

- `sporting`, `income_total`, `cost_total`, `return_check` and `venue` each deal with one subject. Every one ends with one row per club.
- `overview` joins them. One row meets one row each time, so nothing is repeated.
- The `case` in `overview` gives a result only when `missing_months` is 0. This is the rule from D05-Q05.
- `overview.*` means every column of the step before. I use it here to keep the ranking step short, and I still name each column in the final `select`.
- `ranked` holds four separate rankings. None of them has a tie-breaker, so level clubs stay level. `nulls last` and `case` treat the unknown result as in D10-Q03.
- The crowd is ranked before it is rounded, so two averages that only round to the same number would not become a tie.
- `concat_ws(', ', ...)` joins text with a separator and leaves out NULL values. A club that is first for nothing gets an empty text.

There is no total score. Points, pounds and people have no common unit, and first place for costs is not good news. The four ranks sit side by side so that a reader can see where they disagree.

**A common mistake:** joining the detail first and adding up afterwards. Join the home matches to the club costs, and each cost appears once for every match. Citizens FC played three matches at home, so its costs come out at three times the true figure. The average crowd is still right, which makes the error easy to miss.

To catch it, compare the total after the join with the total before it, as Step 2 does below. Or count the rows of each summary, as in Step 1.

### Overkill solution

```sql
-- Step 1: does each summary have one row per club?
with sporting as (
    select standing.club_id
    from vl.v_group_standing as standing
),
income_total as (
    select income.owner_id as club_id
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class <> 'distribution'
        and income.owner_id <> 1
    group by income.owner_id
),
cost_total as (
    select cost.owner_id as club_id
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
),
return_check as (
    select monthly.club_id
    from vl.club_return as monthly
    where monthly.period_id between 202601 and 202612
    group by monthly.club_id
),
venue as (
    select crowd.host_club_id as club_id
    from vl.v_match_attendance as crowd
    where crowd.is_neutral = false
    group by crowd.host_club_id
),
stacked as (
    select
        'sporting' as summary,
        sporting.club_id
    from sporting
    union all
    select
        'income_total' as summary,
        income_total.club_id
    from income_total
    union all
    select
        'cost_total' as summary,
        cost_total.club_id
    from cost_total
    union all
    select
        'return_check' as summary,
        return_check.club_id
    from return_check
    union all
    select
        'venue' as summary,
        venue.club_id
    from venue
)
select
    stacked.summary,
    count(*) as rows_in_summary,
    count(distinct stacked.club_id) as different_clubs
from stacked
group by stacked.summary
order by stacked.summary;

-- Step 2: what happens to one club's costs if its home matches are joined as separate rows?
with cost_total as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    cost_total.club_id,
    count(*) as rows_after_join,
    max(cost_total.operating_costs) as true_costs,
    sum(cost_total.operating_costs) as repeated_costs
from cost_total
inner join vl.v_match_attendance as crowd
    on crowd.host_club_id = cost_total.club_id
where cost_total.club_id = 106
group by cost_total.club_id;

-- Step 3: who is first for each measure, and is anyone level with them?
with measure as (
    select
        'most points' as first_for,
        standing.club_id,
        standing.points as figure
    from vl.v_group_standing as standing
    union all
    select
        'highest costs' as first_for,
        summary.club_id,
        summary.operating_costs as figure
    from vl.v_club_financial_year as summary
    where summary.financial_year = 2026
    union all
    select
        'best result' as first_for,
        summary.club_id,
        summary.operating_result as figure
    from vl.v_club_financial_year as summary
    where summary.financial_year = 2026
        and summary.missing_months = 0
    union all
    select
        'biggest crowd' as first_for,
        crowd.host_club_id as club_id,
        round(avg(crowd.turnstile_attendance), 0) as figure
    from vl.v_match_attendance as crowd
    where crowd.is_neutral = false
    group by crowd.host_club_id
),
ranked as (
    select
        measure.first_for,
        measure.club_id,
        measure.figure,
        rank() over (
            partition by measure.first_for
            order by measure.figure desc
        ) as measure_rank
    from measure
)
select
    ranked.first_for,
    club.club_name,
    ranked.figure
from ranked
inner join vl.club as club
    on club.club_id = ranked.club_id
where ranked.measure_rank = 1
order by
    ranked.first_for,
    club.club_name;

-- Step 4: do my totals agree with the view behind the finished report?
with income_total as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recorded_income
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class <> 'distribution'
        and income.owner_id <> 1
    group by income.owner_id
),
cost_total as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    count(*) as clubs_in_view,
    count(*) filter (
        where income_total.recorded_income = summary.external_income + summary.transfer_income
    ) as same_income,
    count(*) filter (
        where cost_total.operating_costs = summary.operating_costs
    ) as same_costs,
    count(*) filter (
        where income_total.recorded_income - cost_total.operating_costs = summary.operating_result
    ) as same_result,
    count(*) filter (where summary.missing_months > 0) as incomplete_clubs
from vl.v_club_financial_year as summary
left join income_total
    on income_total.club_id = summary.club_id
left join cost_total
    on cost_total.club_id = summary.club_id
where summary.financial_year = 2026;

-- Answer: the same overview, with the money taken from the view behind the report
with venue as (
    select
        crowd.host_club_id as club_id,
        avg(crowd.turnstile_attendance) as average_crowd
    from vl.v_match_attendance as crowd
    where crowd.is_neutral = false
    group by crowd.host_club_id
),
overview as (
    select
        summary.club_name,
        concat(standing.group_position, standing.group_code) as group_place,
        standing.points,
        summary.external_income + summary.transfer_income as recorded_income,
        summary.operating_costs,
        case
            when summary.missing_months = 0 then summary.operating_result
        end as operating_result,
        summary.missing_months,
        venue.average_crowd
    from vl.v_club_financial_year as summary
    inner join vl.v_group_standing as standing
        on standing.club_id = summary.club_id
    inner join venue
        on venue.club_id = summary.club_id
    where summary.financial_year = 2026
),
ranked as (
    select
        overview.club_name,
        overview.group_place,
        overview.points,
        overview.recorded_income,
        overview.operating_costs,
        overview.operating_result,
        overview.missing_months,
        overview.average_crowd,
        rank() over (order by overview.points desc) as points_rank,
        rank() over (order by overview.operating_costs desc) as cost_rank,
        case
            when overview.operating_result is not null
                then rank() over (order by overview.operating_result desc nulls last)
        end as result_rank,
        rank() over (order by overview.average_crowd desc) as crowd_rank
    from overview
)
select
    ranked.club_name,
    ranked.group_place,
    ranked.points,
    ranked.points_rank,
    ranked.recorded_income,
    ranked.operating_costs,
    ranked.cost_rank,
    ranked.operating_result,
    ranked.result_rank,
    ranked.missing_months,
    round(ranked.average_crowd, 0) as average_home_crowd,
    ranked.crowd_rank,
    concat_ws(
        ', ',
        case when ranked.points_rank = 1 then 'most points' end,
        case when ranked.cost_rank = 1 then 'highest costs' end,
        case when ranked.result_rank = 1 then 'best result' end,
        case when ranked.crowd_rank = 1 then 'biggest crowd' end
    ) as first_for
from ranked
order by
    ranked.operating_result desc nulls last,
    ranked.club_name;
```

Step 1 counts each summary before any join. All five have 32 rows and 32 different clubs. An inner join between them can neither repeat a club nor lose one.

<!-- verified-output:D10-Q05:overkill-step-1 -->
| summary | rows_in_summary | different_clubs |
| --- | ---: | ---: |
| cost_total | 32 | 32 |
| income_total | 32 | 32 |
| return_check | 32 | 32 |
| sporting | 32 | 32 |
| venue | 32 | 32 |

5 rows.
<!-- /verified-output -->

Step 2 makes the fan-out visible for Citizens FC (106). Its costs are £155,875,925.78. After a join to its three home matches, they add up to £467,627,777.34.

<!-- verified-output:D10-Q05:overkill-step-2 -->
| club_id | rows_after_join | true_costs | repeated_costs |
| ---: | ---: | ---: | ---: |
| 106 | 3 | 155875925.78 | 467627777.34 |

1 row.
<!-- /verified-output -->

Step 3 answers "who comes first?" in five rows. Points have two leaders, Blauw-Zwart FC and Nerazzurri FC, with 15 each. Roten FC has both the highest costs and the best result. Rouge-et-Bleu FC has the biggest average crowd. The figures share a column only to keep the list short: 15 is points, 73590 is people, and the other two are pounds.

<!-- verified-output:D10-Q05:overkill-step-3 -->
| first_for | club_name | figure |
| --- | --- | ---: |
| best result | Roten FC | 36188785.10 |
| biggest crowd | Rouge-et-Bleu FC | 73590 |
| highest costs | Roten FC | 183811214.90 |
| most points | Blauw-Zwart FC | 15 |
| most points | Nerazzurri FC | 15 |

5 rows.
<!-- /verified-output -->

Step 4 compares my totals with `vl.v_club_financial_year`, the view behind the finished report. Income, costs and the recorded result agree for all 32 clubs. One club is incomplete, so its result agrees and still should not be quoted.

<!-- verified-output:D10-Q05:overkill-step-4 -->
| clubs_in_view | same_income | same_costs | same_result | incomplete_clubs |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 32 | 32 | 32 | 1 |

1 row.
<!-- /verified-output -->

The answer takes the money from that view, so three summaries become one. The sporting and venue parts stay as they were, because the view does not hold them.

**What it costs:** four more queries. Step 1 repeats the scope of all five summaries, so a change to one has to be made twice. The shorter answer is easier to maintain, and I would use it once Step 4 has passed.

### Verified results

Both answers return 32 rows and 13 columns in the same sequence, sorted by `operating_result` from high to low and then `club_name`. Kanaryalar FC is last, because its result is unknown. An empty `first_for` means that the club is not first for any of the four.

Standard:

<!-- verified-output:D10-Q05:standard -->
| club_name | group_place | points | points_rank | recorded_income | operating_costs | cost_rank | operating_result | result_rank | missing_months | average_home_crowd | crowd_rank | first_for |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Roten FC | 1G | 14 | 3 | 220000000.00 | 183811214.90 | 1 | 36188785.10 | 1 | 0 | 63295 | 4 | highest costs, best result |
| Gunners FC | 2H | 10 | 9 | 165000000.00 | 132855065.18 | 6 | 32144934.82 | 2 | 0 | 53213 | 9 |  |
| Citizens FC | 4F | 7 | 21 | 186500000.00 | 155875925.78 | 4 | 30624074.22 | 3 | 0 | 56731 | 6 |  |
| Merengues FC | 2D | 8 | 13 | 205000000.00 | 175792522.80 | 2 | 29207477.20 | 4 | 0 | 65562 | 2 |  |
| Rouge-et-Bleu FC | 3C | 8 | 13 | 190000000.00 | 166008197.39 | 3 | 23991802.61 | 5 | 0 | 73590 | 1 | biggest crowd |
| Blaugrana FC | 1B | 13 | 4 | 140000000.00 | 122125965.63 | 8 | 17874034.37 | 6 | 0 | 49505 | 10 |  |
| Nerazzurri FC | 1A | 15 | 1 | 150000000.00 | 132855065.18 | 6 | 17144934.82 | 7 | 0 | 56348 | 7 | most points |
| Red Devils FC | 3D | 8 | 13 | 125000000.00 | 111071553.71 | 9 | 13928446.29 | 8 | 0 | 59640 | 5 |  |
| Schwarzgelben FC | 3A | 6 | 23 | 110000000.00 | 96970037.05 | 11 | 13029962.95 | 9 | 0 | 63804 | 3 |  |
| Leões FC | 2F | 8 | 13 | 82000000.00 | 69498575.45 | 12 | 12501424.55 | 10 | 0 | 35984 | 17 |  |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D10-Q05:overkill -->
| club_name | group_place | points | points_rank | recorded_income | operating_costs | cost_rank | operating_result | result_rank | missing_months | average_home_crowd | crowd_rank | first_for |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| Roten FC | 1G | 14 | 3 | 220000000.00 | 183811214.90 | 1 | 36188785.10 | 1 | 0 | 63295 | 4 | highest costs, best result |
| Gunners FC | 2H | 10 | 9 | 165000000.00 | 132855065.18 | 6 | 32144934.82 | 2 | 0 | 53213 | 9 |  |
| Citizens FC | 4F | 7 | 21 | 186500000.00 | 155875925.78 | 4 | 30624074.22 | 3 | 0 | 56731 | 6 |  |
| Merengues FC | 2D | 8 | 13 | 205000000.00 | 175792522.80 | 2 | 29207477.20 | 4 | 0 | 65562 | 2 |  |
| Rouge-et-Bleu FC | 3C | 8 | 13 | 190000000.00 | 166008197.39 | 3 | 23991802.61 | 5 | 0 | 73590 | 1 | biggest crowd |
| Blaugrana FC | 1B | 13 | 4 | 140000000.00 | 122125965.63 | 8 | 17874034.37 | 6 | 0 | 49505 | 10 |  |
| Nerazzurri FC | 1A | 15 | 1 | 150000000.00 | 132855065.18 | 6 | 17144934.82 | 7 | 0 | 56348 | 7 | most points |
| Red Devils FC | 3D | 8 | 13 | 125000000.00 | 111071553.71 | 9 | 13928446.29 | 8 | 0 | 59640 | 5 |  |
| Schwarzgelben FC | 3A | 6 | 23 | 110000000.00 | 96970037.05 | 11 | 13029962.95 | 9 | 0 | 63804 | 3 |  |
| Leões FC | 2F | 8 | 13 | 82000000.00 | 69498575.45 | 12 | 12501424.55 | 10 | 0 | 35984 | 17 |  |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

No club is first for everything. Read four rows of the table above:

- **Roten FC** has the highest costs and also the best operating result. It spent £183,811,214.90 and still kept £36,188,785.10, because its income was £220,000,000.00.
- **Citizens FC** has the third best result, £30,624,074.22, and finished last in Group F with seven points.
- **Rouge-et-Bleu FC** has the biggest average crowd, 73,590, and finished third in its group.
- **Nerazzurri FC** shares first place on points, with 15, and is seventh on result.

The Chief Executive can use the page to choose the right question for each club. It is not evidence that spending buys points, or that crowds bring profit. It shows one season, side by side.

The measures have limits too. All 32 clubs played six group matches, but against different opponents, so points from two groups are not a fair contest. The knockout rounds are not in the points. The operating result leaves out distributions and prizes, so it is not the final position.

### Could we simplify or skip this?

**You can skip the income, cost and return summaries, and read `vl.v_club_financial_year`, if** the view agrees with the detail. Step 4 shows that it does, for all 32 clubs. The check `proof_1_view_totals_match_sources` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) goes one level deeper. It compares the totals in the detailed views with the 11 sources that feed them, and none of them differs.

**If that were not true,** this page and the finished report could show the same wrong figure and seem to confirm each other. Keep Step 4 for whenever the views change. Whichever way you build it, do not drop `missing_months`: the view gives Kanaryalar FC a figure in `operating_result`, and only `missing_months` says that it is incomplete.

### Try one more thing

Add the **operating margin**, which is the operating result as a percentage of income. Put this below `result_rank` in the final `select`:

```sql
    round(100 * operating_result / recorded_income, 1) as operating_margin_pct,
```

To verify it, look for Submarino FC at 19.6 and Gunners FC at 19.5, the two highest. Submarino FC finished last in its group. Then open the finished report, [club_financial_performance.sql](../reports/club_financial_performance.sql), and compare its margin column with yours. The two agree for 31 clubs. For Kanaryalar FC yours is NULL, and the report shows 13.9.

**You can now** bring several subjects onto one page at the same grain, and explain why their leaders should not be added together.

## The finished report

[club_financial_performance.sql](../reports/club_financial_performance.sql) is the money half of this overview in its finished form. It reads `vl.v_club_financial_year` and has one row per club for 2026. Open it in DBeaver and run it like any other query.

It uses the same definitions of income, costs and operating result as today. The money is laid out differently:

| In the report | In D10-Q05 |
| --- | --- |
| `external_income` and `transfer_income` are two columns | `recorded_income` is the two added together |
| Kanaryalar FC is on row 13 with £9,860,648.25 and the label `Incomplete: 1 monthly return missing` | It is on the last row with a NULL result, and `missing_months` is 1 |
| Distributions and the result after them are included | Both are left out |
| `operating_margin_pct` and `result_label` are columns | The margin is only in "Try one more thing", and there is no label |

The report has no ranks, and nothing about points or crowds. The other 31 operating results are the same in both. The 19 clubs below Kanaryalar FC in the report are one row higher in D10-Q05, because it has moved to the end. Submarino FC, for example, is on row 14 there and row 13 here.

For Kanaryalar FC, the report prints what the recorded rows add up to and puts a warning beside it. I leave the figure out, because a number is often copied without its label. Both choices are honest, as long as the reader can see that a month is missing.

## Phase 2 recap

That was the checkpoint, and the end of Phase 2. Here is what each day added:

| Day | What I can do now | The question I ask first |
| --- | --- | --- |
| 06 | Join tables and keep the rows I need | How many rows before the join, and how many after? |
| 07 | Total income by club and by stream | Is a gap a zero, or is it unknown? |
| 08 | Combine detailed sources safely | Has each source been added up first? |
| 09 | Build a table from results, step by step | What breaks a tie, and who decided it? |
| 10 | Rank, compare years and join summaries | Compared with whom, and on what base? |

If you can write D10-Q05 with only the hints, you are ready for Phase 3. If one part felt shaky, repeat the exercise that introduced it: joins in D06-Q02 and D06-Q03, the fan-out in D07-Q03, or window functions in D09-Q04.

## Reflection

Today I ranked the same 32 clubs in several ways, and the same club did not always come first. The habit I am keeping is to ask what a position is compared with. A rank needs its list of clubs, and a growth figure needs its starting year.

Before you close DBeaver, explain to someone, or write down, why Blaugrana FC is eighth and not seventh in the cost ranking. Then explain why Kanaryalar FC and Sang et Or FC have no growth figure, for two different reasons.

**Optional next action:** sort the overview by `crowd_rank` and read down `result_rank`. Pick one club where the two are far apart, and write one question you would ask that club.

## Next: Day 11

Next I start Phase 3 with [broadcasting distributions](day-11.md). One agreement can have four correct amounts: contracted, due, recognised and received. I keep them apart, follow instalments and receipts, and reconcile the differences. The habit from D10-Q05 comes along: add up each source on its own, then join. Nothing needs resetting before you start.
