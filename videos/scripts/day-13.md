# Day 13 video · The fullest ground is not the top earner

| | |
| --- | --- |
| **Main exercise** | D13-Q05, Standard solution |
| **Hook** | Is the fullest ground the best earner? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 13 lesson](../../daily-challenges/day-13.md), exercise D13-Q05 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Is the fullest ground the best earner? |
| 4–12 s | Matchday contribution is ticket receipts, less refunds, less the host's costs. I compare it with occupancy, the share of usable seats filled. |
| 12–23 s | Tickets become one row per match. So do costs. Only then do I join them, and add up by stadium. The neutral final stays out. |
| 23–27 s | The fullest ground is twenty-seventh for contribution per match. |
| 27–30 s | Sort by contribution per spectator. Next, payroll windows. |

## SQL to select

In [day-13.sql](../../daily-challenges/day-13.sql), go to `D13-Q05`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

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

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `stadium_name`, `home_club`, `hosted_matches`, `occupancy_pct`, `occupancy_rank`, `contribution_per_match`, `per_match_rank`, `contribution_per_spectator`
- **Rows:** the first two of 32, Fjordgata Stadion and Stade des Grands Quais, with their two ranks highlighted. The table below shows the first ten.
- **Order:** `occupancy_rank` from 1 upwards, then `stadium_name`

The recording must show the same rows.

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

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 13" and the hook. |
| 4–12 s | The column headings of the finished grid, run before recording. Highlight `occupancy_pct`, then `contribution_per_match`. Keep the ranks out of the picture. |
| 12–23 s | The SQL editor, cropped to one CTE at a time. Zoom in on `ticket_by_match`, then `cost_by_match`, then `stadium_total` with `is_neutral = false`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to the stadium name and the two ranks. Highlight 1 and 27 in the first row, then 2 and 1 in the second. |
| 27–30 s | Highlight the `contribution_per_spectator` column, then show the end card: "Day 14: Payroll detail and windows". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson. The query is long, so scroll once and do not shrink the text to fit.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Fullest ground = best earner? |
| 4–12 s | Net tickets − host costs = contribution |
| 12–16 s | Tickets: one row per match |
| 16–20 s | Costs: one row per match |
| 20–23 s | Then join, without the final |
| 23–27 s | 1st for occupancy, 27th for contribution per match |
| 27–30 s | Your turn: sort by contribution per spectator |

## Public caption (optional)

Day 13 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about matchdays. The lesson has five follow-along exercises: calculate the ticket receipts of each match, add up its costs, find what was left, rank the stadiums, and compare how full each ground was with what its matches contributed. The fullest ground is 27th of 32 for contribution per match. The lesson compares crowd, prices and costs to explain the gap. Contribution is not profit: it leaves out payroll and overheads.

The lesson and database are free to use. Clubs, people and amounts are fictional.
