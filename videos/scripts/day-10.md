# Day 10 video · Seventh or eighth?

| | |
| --- | --- |
| **Main exercise** | D10-Q02, Standard solution |
| **Hook** | Two tie for sixth. Is the next seventh or eighth? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 10 lesson](../../daily-challenges/day-10.md), exercise D10-Q02 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Two tie for sixth. Is the next seventh or eighth? |
| 4–12 s | I rank all thirty-two clubs by what they cost to run. Two cost the same to the penny, so they share a number. |
| 12–23 s | Rank counts the clubs ahead, so it skips seven. Dense rank counts the different costs ahead, so it does not. I learned to keep club ID out of the window. |
| 23–27 s | Blaugrana FC is eighth. Dense rank calls the same club seventh. |
| 27–30 s | Rank the cheapest first. Next, broadcasting money. |

## SQL to select

In [day-10.sql](../../daily-challenges/day-10.sql), go to `D10-Q02`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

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

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `cost_rank`, `cost_dense_rank`, `club_id`, `club_name`, `operating_costs`
- **Rows:** rows 5 to 8 of 32, with the two clubs on rank 6, Nerazzurri FC and Gunners FC, highlighted, then the 8 and the 7 of Blaugrana FC
- **Order:** `cost_rank`, then `club_id`

The recording must show the same rows.

<!-- verified-output:D10-Q02:standard rows=5-8 -->
| cost_rank | cost_dense_rank | club_id | club_name | operating_costs |
| ---: | ---: | ---: | --- | ---: |
| 5 | 5 | 104 | Reds FC | 133635097.31 |
| 6 | 6 | 105 | Nerazzurri FC | 132855065.18 |
| 6 | 6 | 107 | Gunners FC | 132855065.18 |
| 8 | 7 | 108 | Blaugrana FC | 122125965.63 |

Rows 5 to 8 of 32.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 10" and the hook. |
| 4–12 s | The two level rows from a grid run before recording. Crop to the club name and the cost, with both ranks out of frame. |
| 12–23 s | The SQL editor, cropped to the last `select`. Zoom in on `rank()`, then `dense_rank()`, then the `order by` inside the brackets. Execute at about 21 s. |
| 23–27 s | The result grid, rows 5 to 8. Highlight 6 and 6 in both columns, then 8 beside 7. |
| 27–30 s | Point at `desc` in both windows, then show the end card: "Day 11: Broadcasting distributions". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Two tie for sixth. Who is next? |
| 4–12 s | Same cost, to the penny |
| 12–16 s | `rank()`: counts clubs ahead |
| 16–20 s | `dense_rank()`: counts amounts ahead |
| 20–23 s | Keep the tie-breaker out of the window |
| 23–27 s | Eighth place, seventh amount |
| 27–30 s | Your turn: cheapest club first |

## Public caption (optional)

Day 10 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today puts money and football side by side. The lesson has five follow-along exercises: rank clubs by revenue, rank them by cost, compare places across two years, calculate like-for-like growth, and build one overview page. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
