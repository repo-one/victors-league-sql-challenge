# Day 13 · Matchday contribution

The Head of Matchday Finance at the Victors League has a simple question. What does a match leave behind, once the tickets are counted and the costs are paid? Tickets sit in one table and costs in another, and each has several rows for every match. Today I add up both sides, bring them together, and find out whether the fullest ground is also the one whose matches leave the most.

[SQL for today](day-13.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can work out what each match contributed, with receipts and costs that belong to the same owner. You can rank the grounds by a measure you have named, and say how the neutral final was treated. You can also explain, from the data, why the fullest ground is not the one that earns the most.

## One-minute recap

On [Day 12](day-12.md) I worked with the timing of sponsorship agreements. Four ideas from it matter today:

- An agreement is active, expired or future only at a named date. A figure needs its scope stated in the same way, and today's scope is the matches of the 2026 season.
- A date expression put income into months, and the months added up to the year. Today the parts are matches, and they have to add up to the season.
- "Value" had three meanings, and the ranking depended on the one I chose. "Top ground" has the same problem.
- The first forecast added up income and payments separately, before they met. I do the same with tickets and costs.

From [Day 03](day-03.md), remember that the final is played at a neutral ground and is nobody's home match.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-13.sql](day-13.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.ticket_sale
where fixture_id = 1022
order by unit_price;
```

You should see four rows for one match, one for each kind of ticket. Find `tickets_sold`, `tickets_refunded` and `unit_price`, because the receipts come from those three.

**Who owns the money today**, from the [financial model](../FINANCIAL_MODEL.md):

| Item | Any match except the final | The final |
| --- | --- | --- |
| Ticket receipts | Home club | Organiser |
| Security, catering, match operations and medical cover | Home club | Organiser |
| Travel and accommodation | Visiting club | Each finalist pays its own |

**Matchday contribution** is net ticket receipts less the costs with the same owner and the same match. It leaves out payroll, general maintenance, insurance, match officials and the visiting club's travel. At the final it also leaves out the hire of the stadium. It is not the club's profit.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

| Exercise | Jump to an answer |
| --- | --- |
| [D13-Q01 · Calculate match ticket receipts](#d13-q01--calculate-match-ticket-receipts) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D13-Q02 · Summarise the costs of each match](#d13-q02--summarise-the-costs-of-each-match) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D13-Q03 · Calculate matchday contribution](#d13-q03--calculate-matchday-contribution) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D13-Q04 · Rank the stadiums](#d13-q04--rank-the-stadiums) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D13-Q05 · Compare full grounds with profitable ones](#d13-q05--compare-full-grounds-with-profitable-ones) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D13-Q01 · Calculate match ticket receipts

### Purpose

**Level:** Advanced · **You need:** `inner join` from Day 06, and a calculation inside `sum` from D08-Q01

> "For every match of the 2026 season, what did we take on tickets, what did we refund, and what was left? Tell me who keeps the money, and start with the largest." — Head of Ticketing

The measure is **net ticket receipts** in GBP: tickets sold less tickets refunded, multiplied by the price. **Gross receipts** are the figure before refunds. An analyst shows both, so that a large refund cannot hide inside a net figure.

### Before you start

- **Data:** the clean installed database, with all 125 matches played.
- **Open:** `vl.ticket_sale` and `vl.fixture`. Overkill also opens `vl.ticket_category` and `vl.control_total`.
- **One row represents** one ticket category at one match in `vl.ticket_sale`, and one match in the answer.
- **Columns to expect:** `fixture_id`, `match_date`, `stage_code`, `ticket_owner_id`, `tickets_sold`, `gross_receipts`, `refunds`, `net_receipts`.

Refunds are made at the full price. Complimentary tickets are free, so they bring in nothing. They have their own column, and `tickets_sold` does not include them.

### Your turn

Return one row for each match with its tickets sold, gross receipts, refunds and net receipts. Sort by net receipts, highest first, then by `fixture_id`.

<details>
<summary>Hint 1</summary>

Each match has four prices. Can you multiply by the price after the four rows have become one?

</details>

<details>
<summary>Hint 2</summary>

Multiply on each ticket row, inside the brackets of `sum`. Then group by the match columns from `vl.fixture`.

</details>

**Check yourself:** you should have 125 rows. On every row, gross less refunds should come to net. Match 5001, the final, should be first with £6,236,866.00.

### Standard solution

```sql
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id,
    sum(sale.tickets_sold) as tickets_sold,
    sum(sale.tickets_sold * sale.unit_price) as gross_receipts,
    sum(sale.tickets_refunded * sale.unit_price) as refunds,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as net_receipts
from vl.ticket_sale as sale
inner join vl.fixture as fixture
    on fixture.fixture_id = sale.fixture_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id
order by net_receipts desc, fixture.fixture_id;
```

- `from vl.ticket_sale` starts with the money, four rows for each match.
- The join adds the date, the stage and the ticket owner. Each ticket row finds one match, so no row is repeated.
- `sum(sale.tickets_sold * sale.unit_price)` prices each category first and adds the four amounts afterwards.
- `tickets_sold - tickets_refunded` is in brackets, so the subtraction happens before the multiplication.
- `ticket_owner_id` is the home club, or 1 for the organiser at the final.

**A common mistake:** adding up the tickets and multiplying by the average price. The four prices count the same in `avg`, although most people buy the cheapest ticket. The result is far too high. To catch it, put both figures side by side for one match, as Step 3 below does. For match 1022 the shortcut gives £16,750,068.50, and the real figure is £5,794,513.00.

### Overkill solution

```sql
-- Step 1: does every match have the same number of ticket rows?
with rows_by_match as (
    select
        sale.fixture_id,
        count(*) as category_rows
    from vl.ticket_sale as sale
    group by sale.fixture_id
)
select
    count(*) as matches,
    sum(rows_by_match.category_rows) as ticket_rows,
    min(rows_by_match.category_rows) as fewest_rows,
    max(rows_by_match.category_rows) as most_rows
from rows_by_match;

-- Step 2: what do the four rows of one match look like?
select
    category.ticket_category_name,
    sale.tickets_sold,
    sale.tickets_refunded,
    sale.tickets_complimentary,
    sale.unit_price,
    sale.tickets_sold * sale.unit_price as gross_receipts,
    sale.tickets_refunded * sale.unit_price as refunds,
    (sale.tickets_sold - sale.tickets_refunded) * sale.unit_price as net_receipts
from vl.ticket_sale as sale
inner join vl.ticket_category as category
    on category.ticket_category_code = sale.ticket_category_code
where sale.fixture_id = 1022
order by category.display_order;

-- Step 3: what if I multiply all the tickets by the average price?
select
    sum(sale.tickets_sold * sale.unit_price) as gross_receipts,
    round(sum(sale.tickets_sold) * avg(sale.unit_price), 2) as tickets_times_average_price
from vl.ticket_sale as sale
where sale.fixture_id = 1022;

-- Step 4: does the season add up to the recorded control total?
with season_total as (
    select
        sum(sale.tickets_sold * sale.unit_price) as gross_receipts,
        sum(sale.tickets_refunded * sale.unit_price) as refunds
    from vl.ticket_sale as sale
)
select
    season_total.gross_receipts,
    season_total.refunds,
    season_total.gross_receipts - season_total.refunds as net_receipts,
    control.expected_value as control_total,
    season_total.gross_receipts - season_total.refunds
        - control.expected_value as difference
from season_total
inner join vl.control_total as control
    on control.control_name = 'ticket_net_receipts_total';

-- Answer: the same receipts, with each ticket row priced first and net taken last
with ticket_line as (
    select
        sale.fixture_id,
        sale.tickets_sold,
        sale.tickets_sold * sale.unit_price as gross_line,
        sale.tickets_refunded * sale.unit_price as refund_line
    from vl.ticket_sale as sale
),
ticket_by_match as (
    select
        ticket_line.fixture_id,
        sum(ticket_line.tickets_sold) as tickets_sold,
        sum(ticket_line.gross_line) as gross_receipts,
        sum(ticket_line.refund_line) as refunds
    from ticket_line
    group by ticket_line.fixture_id
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id,
    ticket_by_match.tickets_sold,
    ticket_by_match.gross_receipts,
    ticket_by_match.refunds,
    ticket_by_match.gross_receipts - ticket_by_match.refunds as net_receipts
from ticket_by_match
inner join vl.fixture as fixture
    on fixture.fixture_id = ticket_by_match.fixture_id
order by
    net_receipts desc,
    fixture.fixture_id;
```

Step 1 checks the grain. There are 500 ticket rows for 125 matches, with exactly four for each.

<!-- verified-output:D13-Q01:overkill-step-1 -->
| matches | ticket_rows | fewest_rows | most_rows |
| ---: | ---: | ---: | ---: |
| 125 | 500 | 4 | 4 |

1 row.
<!-- /verified-output -->

Step 2 opens one match: 1022, a group match at the home of Rouge-et-Bleu FC (103). General admission sold 62,233 tickets at £51.00. The corporate package sold 1,516 at £436.00. The 296 complimentary tickets have no part in the receipts.

<!-- verified-output:D13-Q01:overkill-step-2 -->
| ticket_category_name | tickets_sold | tickets_refunded | tickets_complimentary | unit_price | gross_receipts | refunds | net_receipts |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| General admission | 62233 | 356 | 202 | 51.00 | 3173883.00 | 18156.00 | 3155727.00 |
| Premium seating | 8366 | 59 | 39 | 102.00 | 853332.00 | 6018.00 | 847314.00 |
| Hospitality package | 3763 | 7 | 42 | 294.00 | 1106322.00 | 2058.00 | 1104264.00 |
| Corporate package | 1516 | 13 | 13 | 436.00 | 660976.00 | 5668.00 | 655308.00 |

4 rows.
<!-- /verified-output -->

Step 3 is the check from the last section. The shortcut is almost three times the real gross.

<!-- verified-output:D13-Q01:overkill-step-3 -->
| gross_receipts | tickets_times_average_price |
| ---: | ---: |
| 5794513.00 | 16750068.50 |

1 row.
<!-- /verified-output -->

Step 4 compares the season with `vl.control_total`. This table holds totals that were calculated outside PostgreSQL when the data was made. So it tests my query and the load, but not the data itself. Net receipts are £320,180,435.00 on both sides, after £2,771,666.50 of refunds.

<!-- verified-output:D13-Q01:overkill-step-4 -->
| gross_receipts | refunds | net_receipts | control_total | difference |
| ---: | ---: | ---: | ---: | ---: |
| 322952101.50 | 2771666.50 | 320180435.00 | 320180435.00 | 0.00 |

1 row.
<!-- /verified-output -->

The answer prices every ticket row in its own CTE, adds the rows up by match, and subtracts the refunds last. Standard subtracts the refunded tickets first. Both orders give the same net.

**What it costs:** four more queries and two CTEs. I would keep Step 4 at work, because a season total is quick to check. Step 1 earns its place when somebody reloads the tickets.

### Verified results

Both answers return 125 rows and eight columns in the same sequence, sorted by `net_receipts` with the highest first, then by `fixture_id`. The tables show the first ten.

Standard:

<!-- verified-output:D13-Q01:standard -->
| fixture_id | match_date | stage_code | ticket_owner_id | tickets_sold | gross_receipts | refunds | net_receipts |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: |
| 5001 | 2026-12-19 | FINAL | 1 | 62990 | 6316650.00 | 79784.00 | 6236866.00 |
| 4001 | 2026-12-01 | SF | 107 | 54827 | 5993900.00 | 40142.00 | 5953758.00 |
| 1022 | 2026-09-15 | GROUP | 103 | 75878 | 5794513.00 | 31900.00 | 5762613.00 |
| 2012 | 2026-11-10 | R16 | 101 | 66527 | 5619963.00 | 22116.00 | 5597847.00 |
| 1070 | 2026-10-20 | GROUP | 103 | 74236 | 5575728.00 | 42556.00 | 5533172.00 |
| 2002 | 2026-11-03 | R16 | 102 | 71844 | 5573278.00 | 44336.00 | 5528942.00 |
| 1054 | 2026-10-13 | GROUP | 103 | 74143 | 5500252.50 | 16216.50 | 5484036.00 |
| 3002 | 2026-11-17 | QF | 107 | 56425 | 5471170.50 | 72738.00 | 5398432.50 |
| 1023 | 2026-09-15 | GROUP | 102 | 67267 | 4904664.00 | 27401.00 | 4877263.00 |
| 1094 | 2026-10-28 | GROUP | 101 | 64756 | 4912754.00 | 48324.50 | 4864429.50 |

First 10 of 125 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D13-Q01:overkill -->
| fixture_id | match_date | stage_code | ticket_owner_id | tickets_sold | gross_receipts | refunds | net_receipts |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: |
| 5001 | 2026-12-19 | FINAL | 1 | 62990 | 6316650.00 | 79784.00 | 6236866.00 |
| 4001 | 2026-12-01 | SF | 107 | 54827 | 5993900.00 | 40142.00 | 5953758.00 |
| 1022 | 2026-09-15 | GROUP | 103 | 75878 | 5794513.00 | 31900.00 | 5762613.00 |
| 2012 | 2026-11-10 | R16 | 101 | 66527 | 5619963.00 | 22116.00 | 5597847.00 |
| 1070 | 2026-10-20 | GROUP | 103 | 74236 | 5575728.00 | 42556.00 | 5533172.00 |
| 2002 | 2026-11-03 | R16 | 102 | 71844 | 5573278.00 | 44336.00 | 5528942.00 |
| 1054 | 2026-10-13 | GROUP | 103 | 74143 | 5500252.50 | 16216.50 | 5484036.00 |
| 3002 | 2026-11-17 | QF | 107 | 56425 | 5471170.50 | 72738.00 | 5398432.50 |
| 1023 | 2026-09-15 | GROUP | 102 | 67267 | 4904664.00 | 27401.00 | 4877263.00 |
| 1094 | 2026-10-28 | GROUP | 101 | 64756 | 4912754.00 | 48324.50 | 4864429.50 |

First 10 of 125 rows.
<!-- /verified-output -->

### What it means

Look at the third row, match 1022. Rouge-et-Bleu FC (103) took £5,794,513.00 and refunded £31,900.00, so it kept £5,762,613.00.

The first row is the final, and its owner is 1. The organiser keeps that money, and not the club whose stadium was used. The Head of Ticketing should leave it out when comparing clubs.

Receipts are not profit. These figures say nothing yet about what it cost to open the ground.

### Could we simplify or skip this?

**You can skip Step 1 if** something else confirms four rows for each match. Two things help here, and neither does the whole job:

- The primary key of `vl.ticket_sale` is the match and the category together. It refuses the same category twice for one match.
- The check `four_ticket_categories_per_match` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) confirms that the table has 500 rows. With the primary key and four categories in `vl.ticket_category`, 500 rows for 125 matches means none is missing.

**If that were not true,** a match without its hospitality row would show lower receipts, with no error. Run the check after every reload.

### Try one more thing

Add `sum(sale.tickets_complimentary) as tickets_complimentary` after `tickets_sold` in the Standard answer. To verify it, find match 1022: it should show 296, and all the money columns should be unchanged.

**You can now** turn several priced rows into one receipt figure, and explain why the multiplication comes before the sum.

## D13-Q02 · Summarise the costs of each match

### Purpose

**Level:** Advanced · **You need:** a join on two conditions from D06-Q04, and `sum(...) filter` from D07-Q03

> "What did it cost to stage each match in 2026? I want security, catering, match operations and medical cover, for whoever kept the ticket money. Don't mix in the visitors' travel." — Matchday Operations Manager

The measure is match costs in GBP, for the owner of the ticket receipts. An analyst matches the owner first, because receipts and costs of two different parties do not make one result.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.expense` and `vl.fixture`. Overkill also opens `vl.v_expense_recognised`.
- **One row represents** one cost in `vl.expense`, and one match in the answer.
- **Columns to expect:** `fixture_id`, `match_date`, `stage_code`, `cost_owner_id`, `security`, `catering`, `match_operations`, `medical`, `match_costs`.

In `vl.expense`, `fixture_id` is NULL for a cost that does not belong to one match, such as a month of insurance.

### Your turn

Return one row for each match with the four kinds of cost and their total. Count only costs that belong to the owner of the tickets. Sort by the total, highest first, then by `fixture_id`.

<details>
<summary>Hint 1</summary>

Match 1022 has six cost rows. Whose name is on each one? Look at `owner_id`.

</details>

<details>
<summary>Hint 2</summary>

Join `vl.expense` to `vl.fixture` on two conditions: the same match, and `ticket_owner_id` with the same value as the cost's `owner_id`. Then use one `filter` for each kind of cost.

</details>

**Check yourself:** you should have 125 rows, and the four kinds of cost should add up to the total on each one. Match 1022 should be first, with £736,020.05.

### Standard solution

```sql
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    cost.owner_id as cost_owner_id,
    sum(cost.amount) filter (where cost.category_code = 'security') as security,
    sum(cost.amount) filter (where cost.category_code = 'catering') as catering,
    sum(cost.amount) filter (where cost.category_code = 'match_operations') as match_operations,
    sum(cost.amount) filter (where cost.category_code = 'medical') as medical,
    sum(cost.amount) as match_costs
from vl.expense as cost
inner join vl.fixture as fixture
    on fixture.fixture_id = cost.fixture_id
    and fixture.ticket_owner_id = cost.owner_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    cost.owner_id
order by match_costs desc, fixture.fixture_id;
```

- The first join condition finds the match. It also drops the costs with no match, because NULL never matches.
- The second condition keeps a cost only if its owner also keeps the ticket money.
- Each `filter` puts one kind of cost in its own column. The last `sum` has no filter, so it would also include a kind of cost that I had not listed.
- `cost_owner_id` shows whose costs these are. It is 1 only for the final.

**A common mistake:** joining on `fixture_id` alone. The visitors' travel and accommodation carry the same match number, so they come in too. If you also group by `fixture.ticket_owner_id`, the list still has 125 rows and looks right. But match 1022 shows £824,289.45, and the final moves from 20th to first. To catch it, look at every cost row of one match:

```sql
select
    owner_id,
    category_code,
    amount
from vl.expense
where fixture_id = 1022
order by owner_id, category_code;
```

You should see six rows and two owners. The two rows of owner 208, the visiting club, come to £88,269.40. Those are that club's own costs, and they should not reduce what Rouge-et-Bleu FC (103) made.

### Overkill solution

```sql
-- Step 1: who owns the costs that are recorded against a match?
select
    case
        when cost.owner_id = fixture.ticket_owner_id then 'ticket owner'
        else 'travelling club'
    end as cost_owner,
    cost.category_code,
    count(*) as cost_rows,
    count(distinct cost.fixture_id) as matches,
    sum(cost.amount) as total_cost
from vl.expense as cost
inner join vl.fixture as fixture
    on fixture.fixture_id = cost.fixture_id
group by
    case
        when cost.owner_id = fixture.ticket_owner_id then 'ticket owner'
        else 'travelling club'
    end,
    cost.category_code
order by
    cost_owner,
    cost.category_code;

-- Step 2: does every match have its four host costs, dated on match day?
with host_cost_by_match as (
    select
        cost.fixture_id,
        count(*) as cost_rows,
        count(distinct cost.category_code) as categories,
        count(*) filter (where cost.expense_date <> fixture.match_date) as rows_on_another_day
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
)
select
    count(*) as matches,
    min(host_cost_by_match.cost_rows) as fewest_rows,
    max(host_cost_by_match.cost_rows) as most_rows,
    min(host_cost_by_match.categories) as fewest_categories,
    sum(host_cost_by_match.rows_on_another_day) as rows_on_another_day
from host_cost_by_match;

-- Step 3: what else did the final cost the organiser?
select
    cost.source_table,
    count(*) as cost_rows,
    sum(cost.amount) as total_cost
from vl.v_expense_recognised as cost
where cost.fixture_id = 5001
    and cost.owner_id = 1
group by cost.source_table
order by cost.source_table;

-- Answer: the same costs, starting from the list of matches
with cost_by_category as (
    select
        cost.fixture_id,
        cost.owner_id,
        cost.category_code,
        sum(cost.amount) as category_cost
    from vl.expense as cost
    where cost.fixture_id is not null
    group by
        cost.fixture_id,
        cost.owner_id,
        cost.category_code
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id as cost_owner_id,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'security') as security,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'catering') as catering,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'match_operations') as match_operations,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'medical') as medical,
    sum(cost_by_category.category_cost) as match_costs
from vl.fixture as fixture
left join cost_by_category
    on cost_by_category.fixture_id = fixture.fixture_id
    and cost_by_category.owner_id = fixture.ticket_owner_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id
order by
    match_costs desc nulls last,
    fixture.fixture_id;
```

Step 1 sorts every match cost by its owner. The four kinds I want appear 125 times each, always with the ticket owner. Travel and accommodation belong to the travelling clubs. They have 126 rows each, because two clubs travelled to the final.

<!-- verified-output:D13-Q02:overkill-step-1 -->
| cost_owner | category_code | cost_rows | matches | total_cost |
| --- | --- | ---: | ---: | ---: |
| ticket owner | catering | 125 | 125 | 15424009.56 |
| ticket owner | match_operations | 125 | 125 | 18474217.43 |
| ticket owner | medical | 125 | 125 | 3377423.28 |
| ticket owner | security | 125 | 125 | 20272519.00 |
| travelling club | accommodation | 126 | 125 | 4431843.52 |
| travelling club | travel | 126 | 125 | 11601215.34 |

6 rows.
<!-- /verified-output -->

Step 2 looks for a match with a cost missing or dated on another day. Every match has four rows in four categories, and no row falls on another day. So the costs count on match day, the same day as the ticket income.

<!-- verified-output:D13-Q02:overkill-step-2 -->
| matches | fewest_rows | most_rows | fewest_categories | rows_on_another_day |
| ---: | ---: | ---: | ---: | ---: |
| 125 | 4 | 4 | 4 | 0 |

1 row.
<!-- /verified-output -->

Step 3 shows what the definition leaves out at the final. Besides the £628,271.90 in my answer, the organiser paid £16,500.00 to the match officials. It also paid £1,500,000.00 to hire the stadium, as an internal transfer to the club whose home it is. Matchday contribution counts neither of them.

<!-- verified-output:D13-Q02:overkill-step-3 -->
| source_table | cost_rows | total_cost |
| --- | ---: | ---: |
| expense | 4 | 628271.90 |
| fixture_official | 5 | 16500.00 |
| internal_transfer | 1 | 1500000.00 |

3 rows.
<!-- /verified-output -->

The answer starts from the list of matches and uses a left join. A match with no costs would stay in the list and show `[NULL]`. Standard would drop it.

**What it costs:** three more queries, a CTE and a second level of adding up. Step 1 is the one I would repeat, because it can show a new kind of cost before it reaches a report.

### Verified results

Both answers return 125 rows and nine columns in the same sequence, sorted by `match_costs` with the highest first, then by `fixture_id`. The tables show the first ten.

Standard:

<!-- verified-output:D13-Q02:standard -->
| fixture_id | match_date | stage_code | cost_owner_id | security | catering | match_operations | medical | match_costs |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1022 | 2026-09-15 | GROUP | 103 | 260143.84 | 209680.29 | 229720.91 | 36475.01 | 736020.05 |
| 1070 | 2026-10-20 | GROUP | 103 | 263503.49 | 207548.90 | 219269.91 | 43548.11 | 733870.41 |
| 1054 | 2026-10-13 | GROUP | 103 | 269102.55 | 189772.65 | 221622.65 | 40937.22 | 721435.07 |
| 1023 | 2026-09-15 | GROUP | 102 | 266676.76 | 194420.30 | 214875.65 | 37791.83 | 713764.54 |
| 1013 | 2026-09-02 | GROUP | 101 | 256798.80 | 205575.13 | 207049.10 | 39292.83 | 708715.86 |
| 2002 | 2026-11-03 | R16 | 102 | 248062.42 | 214038.89 | 205547.57 | 39981.39 | 707630.27 |
| 1045 | 2026-09-30 | GROUP | 101 | 249568.67 | 178237.59 | 218712.83 | 33040.96 | 679560.05 |
| 1050 | 2026-10-13 | GROUP | 201 | 260116.83 | 172740.25 | 204891.65 | 40949.57 | 678698.30 |
| 1040 | 2026-09-29 | GROUP | 102 | 244438.73 | 174476.34 | 216336.39 | 41966.00 | 677217.46 |
| 2012 | 2026-11-10 | R16 | 101 | 238614.10 | 198550.74 | 188438.80 | 39649.08 | 665252.72 |

First 10 of 125 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D13-Q02:overkill -->
| fixture_id | match_date | stage_code | cost_owner_id | security | catering | match_operations | medical | match_costs |
| ---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1022 | 2026-09-15 | GROUP | 103 | 260143.84 | 209680.29 | 229720.91 | 36475.01 | 736020.05 |
| 1070 | 2026-10-20 | GROUP | 103 | 263503.49 | 207548.90 | 219269.91 | 43548.11 | 733870.41 |
| 1054 | 2026-10-13 | GROUP | 103 | 269102.55 | 189772.65 | 221622.65 | 40937.22 | 721435.07 |
| 1023 | 2026-09-15 | GROUP | 102 | 266676.76 | 194420.30 | 214875.65 | 37791.83 | 713764.54 |
| 1013 | 2026-09-02 | GROUP | 101 | 256798.80 | 205575.13 | 207049.10 | 39292.83 | 708715.86 |
| 2002 | 2026-11-03 | R16 | 102 | 248062.42 | 214038.89 | 205547.57 | 39981.39 | 707630.27 |
| 1045 | 2026-09-30 | GROUP | 101 | 249568.67 | 178237.59 | 218712.83 | 33040.96 | 679560.05 |
| 1050 | 2026-10-13 | GROUP | 201 | 260116.83 | 172740.25 | 204891.65 | 40949.57 | 678698.30 |
| 1040 | 2026-09-29 | GROUP | 102 | 244438.73 | 174476.34 | 216336.39 | 41966.00 | 677217.46 |
| 2012 | 2026-11-10 | R16 | 101 | 238614.10 | 198550.74 | 188438.80 | 39649.08 | 665252.72 |

First 10 of 125 rows.
<!-- /verified-output -->

### What it means

Match 1022 is the most expensive at £736,020.05. Security is the largest part, at £260,143.84. The same club (103) hosted the first three matches in the list. Its ground has 78,000 seats, and no ground in the league has more.

The Matchday Operations Manager can see where most of the money goes. On each of the ten rows, security is the highest of the four costs. Further down that can change: in 32 of the 125 matches, match operations cost more than security.

These are the costs of opening the ground for one match. Stadium maintenance and wages are recorded by the month and not by the match, so they are not here.

### Could we simplify or skip this?

**You can skip the owner condition, and filter on the four category codes instead, if** those four are always paid by the ticket owner. Step 1 shows that this is true today, so both queries give the same 125 totals.

No constraint guarantees it. `expense_category_ok` lists the category codes that are allowed, but it does not say who may use them. **If it were not true,** say because a visiting club paid for its own extra security, that cost would be charged to the home club. The figure would look normal. The owner condition costs one line, so I keep it.

### Try one more thing

Turn the question round. Change the last join condition to `and fixture.ticket_owner_id <> cost.owner_id`, and you have the travelling clubs. To verify it, check that you have 126 rows, because the final appears once for each finalist. The four category columns should all show `[NULL]`, since these costs are travel and accommodation.

**You can now** match a cost to the owner of the income it helped to earn, and say which costs you left out.

## D13-Q03 · Calculate matchday contribution

### Purpose

**Level:** Advanced · **You need:** both totals above, and the fan-out from D08-Q03

> "Put the two together. After its own costs, what did each match of 2026 leave for whoever staged it?" — Head of Matchday Finance

The measure is matchday contribution in GBP: net ticket receipts less match costs, for one owner and one match. An analyst uses it to see which matches pay for themselves, and by how much.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.ticket_sale`, `vl.expense`, `vl.fixture`, and `vl.entity` for the owner's name. Overkill also opens `vl.v_matchday_contribution`.
- **One row represents** one match in the answer. Each match has four ticket rows and four cost rows behind it.
- **Columns to expect:** `fixture_id`, `match_date`, `stage_code`, `ticket_owner`, `net_receipts`, `match_costs`, `matchday_contribution`.

### Your turn

Return one row for each match with net receipts, match costs and the contribution. Show the ticket owner's name. Sort by contribution, highest first, then by `fixture_id`.

<details>
<summary>Hint 1</summary>

A match has four ticket rows and four cost rows. Does anything pair one ticket row with one cost row?

</details>

<details>
<summary>Hint 2</summary>

Write two CTEs, each with one row per match: net receipts in the first, match costs in the second. Join both to `vl.fixture`, and subtract.

</details>

**Check yourself:** you should have 125 rows. Match 1022 should show the receipts from D13-Q01 and the costs from D13-Q02, and a contribution of £5,026,592.95.

### Standard solution

```sql
with ticket_by_match as (
    select
        fixture_id,
        sum((tickets_sold - tickets_refunded) * unit_price) as net_receipts
    from vl.ticket_sale
    group by fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    ticket_owner.entity_name as ticket_owner,
    ticket_by_match.net_receipts,
    cost_by_match.match_costs,
    ticket_by_match.net_receipts - cost_by_match.match_costs as matchday_contribution
from vl.fixture as fixture
inner join ticket_by_match
    on ticket_by_match.fixture_id = fixture.fixture_id
inner join cost_by_match
    on cost_by_match.fixture_id = fixture.fixture_id
inner join vl.entity as ticket_owner
    on ticket_owner.entity_id = fixture.ticket_owner_id
order by matchday_contribution desc, fixture.fixture_id;
```

- `ticket_by_match` is D13-Q01 without the details: 125 rows, one per match.
- `cost_by_match` is D13-Q02 in the same way, with the owner condition still inside.
- The main query joins one row with one row, so nothing can repeat.
- `vl.entity` supplies the name, because it holds the organiser as well as the clubs. A join to `vl.club` would lose the final.

**A common mistake:** joining the ticket rows to the cost rows and adding up afterwards. Four ticket rows meet four cost rows, and the match has 16. Every receipt is counted four times, and so is every cost. To catch it, compare the row counts before and after the join, as Steps 1 and 2 below do.

This one is easy to miss. Both sides grow by the same factor, so costs as a share of receipts are still right: 12.8% for match 1022. A percentage would pass, while the pounds are four times too high.

### Overkill solution

```sql
-- Step 1: for one match, how many rows does each source hold?
select
    'tickets' as money_source,
    count(*) as source_rows,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as amount
from vl.ticket_sale as sale
where sale.fixture_id = 1022
union all
select
    'costs' as money_source,
    count(*) as source_rows,
    sum(cost.amount) as amount
from vl.expense as cost
inner join vl.fixture as fixture
    on fixture.fixture_id = cost.fixture_id
    and fixture.ticket_owner_id = cost.owner_id
where cost.fixture_id = 1022
order by money_source desc;

-- Step 2: what happens if I join those rows before adding them up?
select
    count(*) as rows_after_raw_join,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as inflated_receipts,
    sum(cost.amount) as inflated_costs,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price)
        - sum(cost.amount) as inflated_contribution
from vl.fixture as fixture
inner join vl.ticket_sale as sale
    on sale.fixture_id = fixture.fixture_id
inner join vl.expense as cost
    on cost.fixture_id = fixture.fixture_id
    and cost.owner_id = fixture.ticket_owner_id
where fixture.fixture_id = 1022;

-- Step 3: with one row per match on each side, does every match agree with the view?
with ticket_by_match as (
    select
        sale.fixture_id,
        sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as net_receipts
    from vl.ticket_sale as sale
    group by sale.fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
)
select
    (select count(*) from ticket_by_match) as ticket_side_rows,
    (select count(*) from cost_by_match) as cost_side_rows,
    count(*) as rows_after_join,
    count(*) filter (
        where ticket_by_match.net_receipts - cost_by_match.match_costs
            <> prepared.contribution
    ) as matches_that_differ,
    sum(ticket_by_match.net_receipts - cost_by_match.match_costs) as total_contribution
from ticket_by_match
inner join cost_by_match
    on cost_by_match.fixture_id = ticket_by_match.fixture_id
inner join vl.v_matchday_contribution as prepared
    on prepared.fixture_id = ticket_by_match.fixture_id;

-- Answer: the same contribution, with money in and money out in one signed list
with match_line as (
    select
        sale.fixture_id,
        'ticket' as line_type,
        (sale.tickets_sold - sale.tickets_refunded) * sale.unit_price as signed_amount
    from vl.ticket_sale as sale
    union all
    select
        cost.fixture_id,
        'cost' as line_type,
        -cost.amount as signed_amount
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    ticket_owner.entity_name as ticket_owner,
    sum(match_line.signed_amount)
        filter (where match_line.line_type = 'ticket') as net_receipts,
    -sum(match_line.signed_amount)
        filter (where match_line.line_type = 'cost') as match_costs,
    sum(match_line.signed_amount) as matchday_contribution
from match_line
inner join vl.fixture as fixture
    on fixture.fixture_id = match_line.fixture_id
inner join vl.entity as ticket_owner
    on ticket_owner.entity_id = fixture.ticket_owner_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    ticket_owner.entity_name
order by
    matchday_contribution desc,
    fixture.fixture_id;
```

Step 1 takes match 1022 and counts each source: four ticket rows and four cost rows. The amounts are the correct ones.

<!-- verified-output:D13-Q03:overkill-step-1 -->
| money_source | source_rows | amount |
| --- | ---: | ---: |
| tickets | 4 | 5762613.00 |
| costs | 4 | 736020.05 |

2 rows.
<!-- /verified-output -->

Step 2 is the wrong join, run on purpose. It has 16 rows. Receipts of £5,762,613.00 have become £23,050,452.00, and costs of £736,020.05 have become £2,944,080.20. The contribution is £20,106,371.80 instead of £5,026,592.95. All three are exactly four times the real figure.

<!-- verified-output:D13-Q03:overkill-step-2 -->
| rows_after_raw_join | inflated_receipts | inflated_costs | inflated_contribution |
| ---: | ---: | ---: | ---: |
| 16 | 23050452.00 | 2944080.20 | 20106371.80 |

1 row.
<!-- /verified-output -->

Step 3 returns to the safe version and tests it on every match. Each side has 125 rows, and so does the join. No match differs from the prepared view `vl.v_matchday_contribution`. The season's contribution is £262,632,265.73, with the final included.

The view takes its money from the same two tables, so this tests my arithmetic and my owner rule. It does not test the tables.

<!-- verified-output:D13-Q03:overkill-step-3 -->
| ticket_side_rows | cost_side_rows | rows_after_join | matches_that_differ | total_contribution |
| ---: | ---: | ---: | ---: | ---: |
| 125 | 125 | 125 | 0 | 262632265.73 |

1 row.
<!-- /verified-output -->

The answer stacks the two sources with `union all` and gives costs a minus sign. The contribution is then one plain sum of the list. This is the stacked list from D08-Q03, with one addition: the sign now says which way the money went.

**What it costs:** three more queries, one of them wrong by design. The signed list is easy to extend with another cost. For a report, I find the Standard version easier to check, because each CTE can be run alone.

### Verified results

Both answers return 125 rows and seven columns in the same sequence, sorted by `matchday_contribution` with the highest first, then by `fixture_id`. The tables show the first ten.

Standard:

<!-- verified-output:D13-Q03:standard -->
| fixture_id | match_date | stage_code | ticket_owner | net_receipts | match_costs | matchday_contribution |
| ---: | --- | --- | --- | ---: | ---: | ---: |
| 5001 | 2026-12-19 | FINAL | Victors League Organisation | 6236866.00 | 628271.90 | 5608594.10 |
| 4001 | 2026-12-01 | SF | Gunners FC | 5953758.00 | 568406.95 | 5385351.05 |
| 1022 | 2026-09-15 | GROUP | Rouge-et-Bleu FC | 5762613.00 | 736020.05 | 5026592.95 |
| 2012 | 2026-11-10 | R16 | Roten FC | 5597847.00 | 665252.72 | 4932594.28 |
| 3002 | 2026-11-17 | QF | Gunners FC | 5398432.50 | 548060.73 | 4850371.77 |
| 2002 | 2026-11-03 | R16 | Merengues FC | 5528942.00 | 707630.27 | 4821311.73 |
| 1070 | 2026-10-20 | GROUP | Rouge-et-Bleu FC | 5533172.00 | 733870.41 | 4799301.59 |
| 1054 | 2026-10-13 | GROUP | Rouge-et-Bleu FC | 5484036.00 | 721435.07 | 4762600.93 |
| 1094 | 2026-10-28 | GROUP | Roten FC | 4864429.50 | 636435.43 | 4227994.07 |
| 1045 | 2026-09-30 | GROUP | Roten FC | 4860940.50 | 679560.05 | 4181380.45 |

First 10 of 125 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D13-Q03:overkill -->
| fixture_id | match_date | stage_code | ticket_owner | net_receipts | match_costs | matchday_contribution |
| ---: | --- | --- | --- | ---: | ---: | ---: |
| 5001 | 2026-12-19 | FINAL | Victors League Organisation | 6236866.00 | 628271.90 | 5608594.10 |
| 4001 | 2026-12-01 | SF | Gunners FC | 5953758.00 | 568406.95 | 5385351.05 |
| 1022 | 2026-09-15 | GROUP | Rouge-et-Bleu FC | 5762613.00 | 736020.05 | 5026592.95 |
| 2012 | 2026-11-10 | R16 | Roten FC | 5597847.00 | 665252.72 | 4932594.28 |
| 3002 | 2026-11-17 | QF | Gunners FC | 5398432.50 | 548060.73 | 4850371.77 |
| 2002 | 2026-11-03 | R16 | Merengues FC | 5528942.00 | 707630.27 | 4821311.73 |
| 1070 | 2026-10-20 | GROUP | Rouge-et-Bleu FC | 5533172.00 | 733870.41 | 4799301.59 |
| 1054 | 2026-10-13 | GROUP | Rouge-et-Bleu FC | 5484036.00 | 721435.07 | 4762600.93 |
| 1094 | 2026-10-28 | GROUP | Roten FC | 4864429.50 | 636435.43 | 4227994.07 |
| 1045 | 2026-09-30 | GROUP | Roten FC | 4860940.50 | 679560.05 | 4181380.45 |

First 10 of 125 rows.
<!-- /verified-output -->

### What it means

Match 4001, a semi-final hosted by Gunners FC, is in the second row. It brought in £5,953,758.00 net and cost £568,406.95 to stage, so it left £5,385,351.05. No other club's match in the list left more.

The Head of Matchday Finance can use this to see what each home match was worth to a club. In the full list, the six at Gunners FC run from £3,645,571.31 to that £5,385,351.05.

Every match covered its own costs. The last of the 125 rows, match 1063, still contributed £422,286.88. That is not profit, because payroll and overheads have not been taken off.

The final is first, with £5,608,594.10 for the Victors League Organisation. That is before the officials and the £1,500,000.00 stadium hire from Step 3 of D13-Q02. Say so if you quote it.

### Could we simplify or skip this?

**You can skip both CTEs, and read `vl.v_matchday_contribution`, if** the view follows the definition you were asked for. Step 3 is the evidence: 125 matches compared, and none differ. Repeat it if the view or the definition changes.

**If that were not true,** every report built on the view would share the error, and they would still agree with each other. There is also one difference that today's data cannot show. For a match with no cost rows, the view puts 0 as the cost, and all the receipts look like contribution. My Standard query would drop that match, and the row count would fall to 124. The Overkill answer would keep it, with `[NULL]` in `match_costs`.

### Try one more thing

Add costs as a share of receipts, as the last column: `round(100 * cost_by_match.match_costs / nullif(ticket_by_match.net_receipts, 0), 1) as costs_pct_of_receipts`. To verify it, find match 1022, which should show 12.8. The final should show 10.1.

**You can now** combine two detailed sources at match level, and show with row counts that nothing was counted twice.

## D13-Q04 · Rank the stadiums

### Purpose

**Level:** Advanced · **You need:** D13-Q03, and `rank()` from D09-Q04

> "Which stadium is top for matchday contribution this season? I need one list for the clubs' meeting, and I don't want an argument about it." — Venue Operations Manager

"Top" can mean two things here. The first measure is **total contribution**, which adds up all the matches a ground hosted. The second is **contribution per hosted match**, which divides that total by the number of matches. An analyst shows both, because the grounds did not host the same number.

### Before you start

- **Data:** the clean installed database, for the 2026 season.
- **Open:** the tables from D13-Q03, with `vl.stadium` and `vl.club` for the names.
- **One row represents** one stadium.
- **Columns to expect:** `stadium_name`, `home_club`, `hosted_matches`, `total_contribution`, `total_rank`, `contribution_per_match`, `per_match_rank`.

**A decision before we start:** I leave out the final. It was played at Loomgate Stadium, the home of Citizens FC, but the organiser kept the receipts and carried the host costs. It counts for no club's ground. I report its contribution separately, in Step 2 below.

### Your turn

Return one row for each stadium with its hosted matches, total contribution, contribution per hosted match, and a rank for each measure. Leave out the neutral final. Sort by total contribution, highest first, then by stadium name.

<details>
<summary>Hint 1</summary>

A club that went far in the competition had more home matches. Which of the two measures does that help?

</details>

<details>
<summary>Hint 2</summary>

Keep the two CTEs from D13-Q03. Add a third that joins them to `vl.fixture`, filters on `is_neutral = false`, and groups by `stadium_id`. Then use `rank()` twice in the main query.

</details>

**Check yourself:** you should have 32 rows, and `hosted_matches` should add up to 124. The first stadium by total should not be the first per match.

### Standard solution

```sql
with ticket_by_match as (
    select
        fixture_id,
        sum((tickets_sold - tickets_refunded) * unit_price) as net_receipts
    from vl.ticket_sale
    group by fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
),
stadium_total as (
    select
        fixture.stadium_id,
        count(*) as hosted_matches,
        sum(ticket_by_match.net_receipts - cost_by_match.match_costs) as total_contribution
    from vl.fixture as fixture
    inner join ticket_by_match
        on ticket_by_match.fixture_id = fixture.fixture_id
    inner join cost_by_match
        on cost_by_match.fixture_id = fixture.fixture_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_total.hosted_matches,
    stadium_total.total_contribution,
    rank() over (order by stadium_total.total_contribution desc) as total_rank,
    round(stadium_total.total_contribution / stadium_total.hosted_matches, 2) as contribution_per_match,
    rank() over (
        order by stadium_total.total_contribution / stadium_total.hosted_matches desc
    ) as per_match_rank
from stadium_total
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_total.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by stadium_total.total_contribution desc, stadium.stadium_name;
```

- `stadium_total` moves from one row per match to one row per stadium. `count(*)` is safe there, because each match is still one row.
- `where fixture.is_neutral = false` removes the final before anything is counted.
- Each `rank()` has its own `order by`: the total in the first, and the total divided by the matches in the second.
- The second rank uses the exact average, and `round` is only for display. Two grounds that differ by less than a penny would still get different ranks.

**A common mistake:** forgetting the filter on the neutral final. The list still has 32 rows, because the final was played at a club's ground. Loomgate Stadium would show four matches and £16,037,829.41, and rise from tenth to sixth by total. To catch it, add up `hosted_matches`. A sum of 125 means that the final is still inside.

### Overkill solution

```sql
-- Step 1: how uneven is the number of hosted matches?
with hosted as (
    select
        fixture.stadium_id,
        count(*) as hosted_matches
    from vl.fixture as fixture
    where fixture.is_neutral = false
    group by fixture.stadium_id
)
select
    hosted.hosted_matches,
    count(*) as stadiums,
    sum(hosted.hosted_matches) as matches
from hosted
group by hosted.hosted_matches
order by hosted.hosted_matches;

-- Step 2: at the stadium that staged the final, who owns each contribution?
select
    stadium.stadium_name,
    ticket_owner.entity_name as ticket_owner,
    count(*) as matches,
    sum(prepared.contribution) as contribution
from vl.v_matchday_contribution as prepared
inner join vl.stadium as stadium
    on stadium.stadium_id = prepared.stadium_id
inner join vl.entity as ticket_owner
    on ticket_owner.entity_id = prepared.ticket_owner_id
where prepared.stadium_id = (
    select final_match.stadium_id
    from vl.fixture as final_match
    where final_match.is_neutral = true
)
group by
    stadium.stadium_name,
    ticket_owner.entity_name
order by ticket_owner.entity_name;

-- Step 3: do the home grounds and the final add up to all the matches?
select
    count(*) as all_matches,
    count(*) filter (where prepared.is_neutral = false) as home_matches,
    sum(prepared.contribution) filter (where prepared.is_neutral = false) as home_grounds,
    sum(prepared.contribution) filter (where prepared.is_neutral = true) as final_match,
    sum(prepared.contribution) as all_contribution
from vl.v_matchday_contribution as prepared;

-- Answer: the same ranking, with receipts and costs each added up by stadium
with receipt_by_stadium as (
    select
        fixture.stadium_id,
        count(distinct fixture.fixture_id) as hosted_matches,
        sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as net_receipts
    from vl.ticket_sale as sale
    inner join vl.fixture as fixture
        on fixture.fixture_id = sale.fixture_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
),
cost_by_stadium as (
    select
        fixture.stadium_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
),
stadium_total as (
    select
        receipt_by_stadium.stadium_id,
        receipt_by_stadium.hosted_matches,
        receipt_by_stadium.net_receipts - cost_by_stadium.match_costs as total_contribution
    from receipt_by_stadium
    inner join cost_by_stadium
        on cost_by_stadium.stadium_id = receipt_by_stadium.stadium_id
),
stadium_average as (
    select
        stadium_total.stadium_id,
        stadium_total.hosted_matches,
        stadium_total.total_contribution,
        stadium_total.total_contribution / stadium_total.hosted_matches as contribution_per_match
    from stadium_total
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_average.hosted_matches,
    stadium_average.total_contribution,
    rank() over (order by stadium_average.total_contribution desc) as total_rank,
    round(stadium_average.contribution_per_match, 2) as contribution_per_match,
    rank() over (order by stadium_average.contribution_per_match desc) as per_match_rank
from stadium_average
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_average.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by
    stadium_average.total_contribution desc,
    stadium.stadium_name;
```

Step 1 shows why one ranking is not enough. Sixteen grounds hosted three matches, and four grounds hosted six. A total rewards the clubs that stayed in the competition longer.

<!-- verified-output:D13-Q04:overkill-step-1 -->
| hosted_matches | stadiums | matches |
| ---: | ---: | ---: |
| 3 | 16 | 48 |
| 4 | 8 | 32 |
| 5 | 4 | 20 |
| 6 | 4 | 24 |

4 rows.
<!-- /verified-output -->

Step 2 looks at the stadium of the final. Citizens FC owns the contribution of three matches there, £10,429,235.31. The organiser owns that of one, £5,608,594.10. A ranking of clubs' grounds should use only the first.

<!-- verified-output:D13-Q04:overkill-step-2 -->
| stadium_name | ticket_owner | matches | contribution |
| --- | --- | ---: | ---: |
| Loomgate Stadium | Citizens FC | 3 | 10429235.31 |
| Loomgate Stadium | Victors League Organisation | 1 | 5608594.10 |

2 rows.
<!-- /verified-output -->

Step 3 checks that nothing was lost. The 124 home matches contributed £257,023,671.63. With the final, the total is £262,632,265.73, the same as in Step 3 of D13-Q03.

<!-- verified-output:D13-Q04:overkill-step-3 -->
| all_matches | home_matches | home_grounds | final_match | all_contribution |
| ---: | ---: | ---: | ---: | ---: |
| 125 | 124 | 257023671.63 | 5608594.10 | 262632265.73 |

1 row.
<!-- /verified-output -->

The answer changes the common grain. It adds up receipts by stadium and costs by stadium, and joins those two lists. `count(distinct fixture.fixture_id)` is needed there, because each match still has four ticket rows. The CTE `stadium_average` holds the exact average, so the rank and the rounded column read the same figure.

**What it costs:** three more queries and four CTEs. If you need the figures by match as well, the Standard version is better, because it passes through that level.

### Verified results

Both answers return 32 rows and seven columns in the same sequence, sorted by `total_contribution` with the highest first, then by `stadium_name`. The tables show the first ten.

Standard:

<!-- verified-output:D13-Q04:standard -->
| stadium_name | home_club | hosted_matches | total_contribution | total_rank | contribution_per_match | per_match_rank |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Foundry Lane | Gunners FC | 6 | 25698573.35 | 1 | 4283095.56 | 3 |
| Estadi Turó Blau | Blaugrana FC | 6 | 18490892.55 | 2 | 3081815.43 | 9 |
| Föhrenwald Arena | Roten FC | 4 | 17484108.94 | 3 | 4371027.24 | 2 |
| Harbour Reach | Reds FC | 5 | 17202727.90 | 4 | 3440545.58 | 7 |
| Estadio Valdeluna | Merengues FC | 4 | 16928364.96 | 5 | 4232091.24 | 4 |
| Stade des Grands Quais | Rouge-et-Bleu FC | 3 | 14588495.47 | 6 | 4862831.82 | 1 |
| Stadio Sette Archi | Giallorossi FC | 6 | 14159748.18 | 7 | 2359958.03 | 11 |
| Stadio Porta Lunare | Nerazzurri FC | 4 | 13214827.88 | 8 | 3303706.97 | 8 |
| Brindle Moor | Red Devils FC | 3 | 11722256.63 | 9 | 3907418.88 | 5 |
| Loomgate Stadium | Citizens FC | 3 | 10429235.31 | 10 | 3476411.77 | 6 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D13-Q04:overkill -->
| stadium_name | home_club | hosted_matches | total_contribution | total_rank | contribution_per_match | per_match_rank |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Foundry Lane | Gunners FC | 6 | 25698573.35 | 1 | 4283095.56 | 3 |
| Estadi Turó Blau | Blaugrana FC | 6 | 18490892.55 | 2 | 3081815.43 | 9 |
| Föhrenwald Arena | Roten FC | 4 | 17484108.94 | 3 | 4371027.24 | 2 |
| Harbour Reach | Reds FC | 5 | 17202727.90 | 4 | 3440545.58 | 7 |
| Estadio Valdeluna | Merengues FC | 4 | 16928364.96 | 5 | 4232091.24 | 4 |
| Stade des Grands Quais | Rouge-et-Bleu FC | 3 | 14588495.47 | 6 | 4862831.82 | 1 |
| Stadio Sette Archi | Giallorossi FC | 6 | 14159748.18 | 7 | 2359958.03 | 11 |
| Stadio Porta Lunare | Nerazzurri FC | 4 | 13214827.88 | 8 | 3303706.97 | 8 |
| Brindle Moor | Red Devils FC | 3 | 11722256.63 | 9 | 3907418.88 | 5 |
| Loomgate Stadium | Citizens FC | 3 | 10429235.31 | 10 | 3476411.77 | 6 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

By total contribution, Foundry Lane is top. Gunners FC hosted six matches there, and they left £25,698,573.35. By contribution per hosted match, Stade des Grands Quais is top. Rouge-et-Bleu FC hosted only three, at £4,862,831.82 each.

Both statements are true, so the Venue Operations Manager should print the measure in the title of the list. The total says how much the season brought in. The figure per match is fairer for comparing grounds.

It is not perfectly fair. Knockout matches are in some averages and not in others. Foundry Lane averages £4,283,095.56, but its semi-final, match 4001 in D13-Q03, left £5,385,351.05.

Neither measure is profit. Payroll and overheads are still to be paid from both.

### Could we simplify or skip this?

**You can skip the second rank if** every ground hosted the same number of matches. Dividing every total by the same number cannot change the order.

That is true of the group stage. The check `group_home_and_away` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) confirms three home matches for each club. It is not true of the whole season, as Step 1 shows.

**If you skipped it today,** Estadi Turó Blau would look like the second-best ground in the league. Per match it is ninth. Nothing in the list would warn the reader, except the number of matches.

### Try one more thing

Compare like with like: change the filter to `where fixture.stage_code = 'GROUP'`. The final drops out as well, because it has its own stage code. To verify it, check that all 32 grounds show three matches, and that the two ranks match on every row. Stade des Grands Quais should now be first on both.

**You can now** rank by a total and by an average, and explain why the leader changes.

## D13-Q05 · Compare full grounds with profitable ones

### Purpose

**Level:** Advanced · **You need:** D13-Q04, and percentages from D07-Q05

> "One of our clubs says its ground is the fullest in the league, so it must be doing well on matchdays. Is it? Compare how full each ground was in 2026 with what its matches contributed." — Head of Matchday Finance

There are two measures. **Occupancy** is turnstile attendance divided by the usable capacity for the same matches. The other is contribution per hosted match, from D13-Q04. An analyst reads them side by side, because a full ground and a profitable one are different claims. "Profitable" here means a high matchday contribution, before payroll and overheads.

### Before you start

- **Data:** the clean installed database.
- **Open:** the tables from D13-Q04 and `vl.attendance`. Overkill also opens `vl.ticket_category` and `vl.v_matchday_contribution`.
- **One row represents** one stadium, without the neutral final.
- **Columns to expect:** `stadium_name`, `home_club`, `hosted_matches`, `occupancy_pct`, `occupancy_rank`, `contribution_per_match`, `per_match_rank`, `contribution_per_spectator`.

`usable_capacity` belongs to the match, not to the stadium. Some seats are held back, and the number can change from one match to the next. At Stade des Grands Quais it was 77,800, 77,000 and 76,500.

### Your turn

Return one row for each stadium with its occupancy as a percentage and its contribution per hosted match. Add a rank for each, and the contribution per spectator. Sort by occupancy rank, then by stadium name.

<details>
<summary>Hint 1</summary>

For several matches at one ground, which two totals do you divide to get the share of seats that were filled?

</details>

<details>
<summary>Hint 2</summary>

Extend `stadium_total` from D13-Q04. Join `vl.attendance`, which has one row per match, and add up `turnstile_attendance` and `usable_capacity`. Write `100.0 *` first, so that the division keeps its decimals.

</details>

**Check yourself:** you should have 32 rows. The fullest ground should show 98.7, and its rank for contribution should be 27.

### Standard solution

```sql
with ticket_by_match as (
    select
        fixture_id,
        sum((tickets_sold - tickets_refunded) * unit_price) as net_receipts
    from vl.ticket_sale
    group by fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
),
stadium_total as (
    select
        fixture.stadium_id,
        count(*) as hosted_matches,
        sum(crowd.turnstile_attendance) as spectators,
        sum(fixture.usable_capacity) as usable_seats,
        sum(ticket_by_match.net_receipts - cost_by_match.match_costs) as total_contribution
    from vl.fixture as fixture
    inner join vl.attendance as crowd
        on crowd.fixture_id = fixture.fixture_id
    inner join ticket_by_match
        on ticket_by_match.fixture_id = fixture.fixture_id
    inner join cost_by_match
        on cost_by_match.fixture_id = fixture.fixture_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_total.hosted_matches,
    round(100.0 * stadium_total.spectators / stadium_total.usable_seats, 1) as occupancy_pct,
    rank() over (
        order by 100.0 * stadium_total.spectators / stadium_total.usable_seats desc
    ) as occupancy_rank,
    round(stadium_total.total_contribution / stadium_total.hosted_matches, 2) as contribution_per_match,
    rank() over (
        order by stadium_total.total_contribution / stadium_total.hosted_matches desc
    ) as per_match_rank,
    round(stadium_total.total_contribution / stadium_total.spectators, 2) as contribution_per_spectator
from stadium_total
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_total.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by occupancy_rank, stadium.stadium_name;
```

- `vl.attendance` joins one row to one match, so the counts and the money stay as they were.
- `spectators` and `usable_seats` are totals over the same matches. Dividing one by the other gives a larger match more weight than a smaller one.
- `100.0 *` makes the division a decimal one. The two totals are whole numbers, and without it PostgreSQL would drop everything after the decimal point. Every ground would show 0.
- `contribution_per_spectator` divides by the people who came. It takes out the size of the crowd, so a small ground can be compared with a large one.

**A common mistake:** dividing by `nominal_capacity`, the number of seats in the building. Our definition uses the seats that could be sold for that match. With the wrong capacity every percentage is too low, and the order changes: Kohlenring Stadion falls from third to sixth. To catch it, put both percentages side by side, as Step 1 below does for two grounds.

### Overkill solution

```sql
-- Step 1: how far does the choice of capacity move the two grounds?
select
    stadium.stadium_name,
    count(*) as hosted_matches,
    sum(crowd.turnstile_attendance) as spectators,
    sum(fixture.usable_capacity) as usable_seats,
    sum(stadium.nominal_capacity) as nominal_seats,
    round(100.0 * sum(crowd.turnstile_attendance) / sum(fixture.usable_capacity), 1) as pct_of_usable,
    round(100.0 * sum(crowd.turnstile_attendance) / sum(stadium.nominal_capacity), 1) as pct_of_nominal
from vl.fixture as fixture
inner join vl.attendance as crowd
    on crowd.fixture_id = fixture.fixture_id
inner join vl.stadium as stadium
    on stadium.stadium_id = fixture.stadium_id
where fixture.is_neutral = false
    and fixture.stadium_id in (103, 407)
group by
    stadium.stadium_id,
    stadium.stadium_name
order by stadium.stadium_name;

-- Step 2: do the two grounds sell a different mix, or at different prices?
with kept_ticket as (
    select
        fixture.stadium_id,
        sale.ticket_category_code,
        min(sale.unit_price) as lowest_price,
        max(sale.unit_price) as highest_price,
        sum(sale.tickets_sold - sale.tickets_refunded) as tickets_kept
    from vl.ticket_sale as sale
    inner join vl.fixture as fixture
        on fixture.fixture_id = sale.fixture_id
    where fixture.is_neutral = false
        and fixture.stadium_id in (103, 407)
    group by
        fixture.stadium_id,
        sale.ticket_category_code
),
kept_by_stadium as (
    select
        kept_ticket.stadium_id,
        sum(kept_ticket.tickets_kept) as all_tickets_kept
    from kept_ticket
    group by kept_ticket.stadium_id
)
select
    category.ticket_category_name,
    stadium.stadium_name,
    round(100.0 * kept_ticket.tickets_kept / kept_by_stadium.all_tickets_kept, 1) as share_of_tickets_pct,
    kept_ticket.lowest_price,
    kept_ticket.highest_price
from kept_ticket
inner join kept_by_stadium
    on kept_by_stadium.stadium_id = kept_ticket.stadium_id
inner join vl.ticket_category as category
    on category.ticket_category_code = kept_ticket.ticket_category_code
inner join vl.stadium as stadium
    on stadium.stadium_id = kept_ticket.stadium_id
order by
    category.display_order,
    stadium.stadium_name;

-- Step 3: how do crowd, refunds and costs compare at the two grounds?
select
    stadium.stadium_name,
    round(avg(prepared.turnstile_attendance), 0) as average_crowd,
    round(100 * sum(prepared.refunds) / sum(prepared.gross_receipts), 1) as refunds_pct_of_gross,
    round(sum(prepared.net_receipts) / sum(prepared.turnstile_attendance), 2) as receipts_per_spectator,
    round(sum(prepared.match_costs) / sum(prepared.turnstile_attendance), 2) as costs_per_spectator,
    round(sum(prepared.contribution) / sum(prepared.turnstile_attendance), 2) as contribution_per_spectator
from vl.v_matchday_contribution as prepared
inner join vl.stadium as stadium
    on stadium.stadium_id = prepared.stadium_id
where prepared.is_neutral = false
    and prepared.stadium_id in (103, 407)
group by
    stadium.stadium_id,
    stadium.stadium_name
order by stadium.stadium_name;

-- Answer: the same comparison, read from the prepared view
with stadium_total as (
    select
        prepared.stadium_id,
        count(*) as hosted_matches,
        sum(prepared.turnstile_attendance) as spectators,
        sum(prepared.usable_capacity) as usable_seats,
        sum(prepared.contribution) as total_contribution
    from vl.v_matchday_contribution as prepared
    where prepared.is_neutral = false
    group by prepared.stadium_id
),
stadium_measure as (
    select
        stadium_total.stadium_id,
        stadium_total.hosted_matches,
        100.0 * stadium_total.spectators / stadium_total.usable_seats as occupancy_pct,
        stadium_total.total_contribution / stadium_total.hosted_matches as contribution_per_match,
        stadium_total.total_contribution / stadium_total.spectators as contribution_per_spectator
    from stadium_total
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_measure.hosted_matches,
    round(stadium_measure.occupancy_pct, 1) as occupancy_pct,
    rank() over (order by stadium_measure.occupancy_pct desc) as occupancy_rank,
    round(stadium_measure.contribution_per_match, 2) as contribution_per_match,
    rank() over (order by stadium_measure.contribution_per_match desc) as per_match_rank,
    round(stadium_measure.contribution_per_spectator, 2) as contribution_per_spectator
from stadium_measure
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_measure.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by
    occupancy_rank,
    stadium.stadium_name;
```

The first three steps look at the two fullest grounds. Fjordgata Stadion is the home of Mørkeblå FC (407). Stade des Grands Quais is the home of Rouge-et-Bleu FC (103).

Step 1 tests the capacity. Fjordgata Stadion is the fuller of the two under both definitions, 98.7% against 95.4% of the usable seats. Its four matches left only 958 usable seats empty between them.

<!-- verified-output:D13-Q05:overkill-step-1 -->
| stadium_name | hosted_matches | spectators | usable_seats | nominal_seats | pct_of_usable | pct_of_nominal |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fjordgata Stadion | 4 | 72292 | 73250 | 74000 | 98.7 | 97.7 |
| Stade des Grands Quais | 3 | 220770 | 231300 | 234000 | 95.4 | 94.3 |

2 rows.
<!-- /verified-output -->

Step 2 tests a tempting explanation: that the larger ground sells more expensive packages. It does not. Both sell 82.0% general admission, 11.0% premium, 5.0% hospitality and 2.0% corporate. The prices are what differ, in all four categories. General admission cost £34.50 to £39.50 at Fjordgata Stadion, and £49.50 to £51.00 at Stade des Grands Quais.

<!-- verified-output:D13-Q05:overkill-step-2 -->
| ticket_category_name | stadium_name | share_of_tickets_pct | lowest_price | highest_price |
| --- | --- | ---: | ---: | ---: |
| General admission | Fjordgata Stadion | 82.0 | 34.50 | 39.50 |
| General admission | Stade des Grands Quais | 82.0 | 49.50 | 51.00 |
| Premium seating | Fjordgata Stadion | 11.0 | 70.00 | 80.00 |
| Premium seating | Stade des Grands Quais | 11.0 | 99.00 | 102.00 |
| Hospitality package | Fjordgata Stadion | 5.0 | 199.00 | 228.00 |
| Hospitality package | Stade des Grands Quais | 5.0 | 285.00 | 294.00 |
| Corporate package | Fjordgata Stadion | 2.0 | 338.00 | 387.00 |
| Corporate package | Stade des Grands Quais | 2.0 | 423.00 | 436.00 |

8 rows.
<!-- /verified-output -->

Step 3 puts the other parts beside each other, per spectator:

- Receipts are £55.18 at Fjordgata Stadion and £76.01 at Stade des Grands Quais. This is the largest gap.
- Costs are £12.08 and £9.93, so the smaller ground is also dearer to open for each person.
- Refunds are 0.7% and 0.5% of gross receipts. That is less than £1 for each spectator at either ground, so they do not explain the gap.

<!-- verified-output:D13-Q05:overkill-step-3 -->
| stadium_name | average_crowd | refunds_pct_of_gross | receipts_per_spectator | costs_per_spectator | contribution_per_spectator |
| --- | ---: | ---: | ---: | ---: | ---: |
| Fjordgata Stadion | 18073 | 0.7 | 55.18 | 12.08 | 43.10 |
| Stade des Grands Quais | 73590 | 0.5 | 76.01 | 9.93 | 66.08 |

2 rows.
<!-- /verified-output -->

The answer reads the prepared view, which already has one row per match with attendance, capacity and contribution. Two routes, by hand and through the view, give the same 32 rows.

**What it costs:** three more queries. The answer itself is shorter than Standard, because the view has done the work. Steps 2 and 3 are where the explanation comes from, so I would keep them with the report.

### Verified results

Both answers return 32 rows and eight columns in the same sequence, sorted by `occupancy_rank`, then by `stadium_name`. The tables show the first ten.

Standard:

<!-- verified-output:D13-Q05:standard -->
| stadium_name | home_club | hosted_matches | occupancy_pct | occupancy_rank | contribution_per_match | per_match_rank | contribution_per_spectator |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fjordgata Stadion | Mørkeblå FC | 4 | 98.7 | 1 | 778959.88 | 27 | 43.10 |
| Stade des Grands Quais | Rouge-et-Bleu FC | 3 | 95.4 | 2 | 4862831.82 | 1 | 66.08 |
| Kohlenring Stadion | Schwarzgelben FC | 3 | 91.7 | 3 | 2801788.36 | 10 | 43.91 |
| Foundry Lane | Gunners FC | 6 | 91.1 | 4 | 4283095.56 | 3 | 80.49 |
| Harbour Reach | Reds FC | 5 | 90.6 | 5 | 3440545.58 | 7 | 63.28 |
| Föhrenwald Arena | Roten FC | 4 | 90.1 | 6 | 4371027.24 | 2 | 69.06 |
| Martı Körfezi Stadyumu | Kanaryalar FC | 5 | 90.0 | 7 | 1901766.77 | 14 | 44.32 |
| Tanner's Hill | Villans FC | 6 | 89.7 | 8 | 1032348.66 | 20 | 40.77 |
| Kadehaven Stadion | Trots van Zuid FC | 3 | 89.0 | 9 | 1526794.91 | 15 | 38.29 |
| Loomgate Stadium | Citizens FC | 3 | 87.9 | 10 | 3476411.77 | 6 | 61.28 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D13-Q05:overkill -->
| stadium_name | home_club | hosted_matches | occupancy_pct | occupancy_rank | contribution_per_match | per_match_rank | contribution_per_spectator |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fjordgata Stadion | Mørkeblå FC | 4 | 98.7 | 1 | 778959.88 | 27 | 43.10 |
| Stade des Grands Quais | Rouge-et-Bleu FC | 3 | 95.4 | 2 | 4862831.82 | 1 | 66.08 |
| Kohlenring Stadion | Schwarzgelben FC | 3 | 91.7 | 3 | 2801788.36 | 10 | 43.91 |
| Foundry Lane | Gunners FC | 6 | 91.1 | 4 | 4283095.56 | 3 | 80.49 |
| Harbour Reach | Reds FC | 5 | 90.6 | 5 | 3440545.58 | 7 | 63.28 |
| Föhrenwald Arena | Roten FC | 4 | 90.1 | 6 | 4371027.24 | 2 | 69.06 |
| Martı Körfezi Stadyumu | Kanaryalar FC | 5 | 90.0 | 7 | 1901766.77 | 14 | 44.32 |
| Tanner's Hill | Villans FC | 6 | 89.7 | 8 | 1032348.66 | 20 | 40.77 |
| Kadehaven Stadion | Trots van Zuid FC | 3 | 89.0 | 9 | 1526794.91 | 15 | 38.29 |
| Loomgate Stadium | Citizens FC | 3 | 87.9 | 10 | 3476411.77 | 6 | 61.28 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Read the first two rows together. Fjordgata Stadion is the fullest ground in the league at 98.7%, and it is 27th of 32 for contribution per match, with £778,959.88. Stade des Grands Quais is second for occupancy at 95.4% and first for contribution, with £4,862,831.82.

That is a gap of about six times, and it has two parts:

- **Size.** The average crowd was 18,073 against 73,590, about four times as many people.
- **Money per person.** Each spectator left £43.10 at the smaller ground and £66.08 at the larger, about one and a half times as much. Of that £22.98 gap, £20.83 is in receipts and £2.15 is in costs. The mix of tickets is the same, so the receipts gap comes mostly from lower prices.

So the club is right that its ground is full, but "full" does not mean "earning well". It had 958 empty seats over four matches. At £55.18 each, filling them all would add about £53,000 in receipts, against the £3.1 million those matches contributed. The Head of Matchday Finance could look at prices and costs instead.

Three limits apply:

- Contribution is not profit. Payroll and overheads are left out for both clubs.
- The data does not say whether the ground would stay full at higher prices.
- Mørkeblå FC played a Round of 16 match in its four, while all three at Stade des Grands Quais were group matches. That match (2005) was its best, at £880,220.51. The three group matches alone average £745,206.33, so the gap would be a little wider.

### Could we simplify or skip this?

**You can skip `usable_capacity`, and divide by the stadium's `nominal_capacity`, if** no seats are ever held back. Compare the two columns to find out. In this season, seats were held back at all 125 matches.

The check `attendance_within_capacity` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) confirms that attendance is never above usable capacity, and usable never above nominal. It does not say that they are the same.

**If you used nominal capacity anyway,** every ground would look emptier than it was. The leader would not change today, which makes the error harder to notice.

### Try one more thing

Sort by `contribution_per_spectator desc, stadium.stadium_name` instead. To verify it, check that Foundry Lane is first with 80.49. Fjordgata Stadion should be 16th of 32 with 43.10, so per person it is in the middle of the league.

**You can now** put two measures side by side, and explain a surprising pair of rows with evidence from the tables.

## Reflection

Today every figure needed two questions answered first: whose money is it, and how many rows does it have for each match? The habit I am keeping is to match the owner before I subtract a cost from an income.

Before you close DBeaver, explain to someone, or write down, why Foundry Lane and Stade des Grands Quais can both be called the top ground. Then say why Loomgate Stadium does not get credit for the final.

**Optional next action:** change `407` to `201` in Steps 1 to 3 of D13-Q05, in every place it appears. You will compare Kohlenring Stadion, the third-fullest ground, with Stade des Grands Quais. Step 3 should give it a contribution of £43.91 per spectator.

## Next: Day 14

Next I open the [payroll detail](day-14.md) and use window functions to keep every row while showing a total beside it. You will see a club subtotal repeated on each line, ranks within a club, and a salary compared with the average for its position. Nothing needs resetting before you start.
