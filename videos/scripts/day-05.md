# Day 05 video · The £100 million clubs

| | |
| --- | --- |
| **Main exercise** | D05-Q04, Standard solution |
| **Hook** | Which clubs cost more than £100 million to run? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 05 lesson](../../daily-challenges/day-05.md), exercise D05-Q04 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Which clubs cost over a hundred million pounds to run? |
| 4–12 s | The limit is for a club's whole year. But the data holds thousands of smaller costs, and no single one is that big. |
| 12–23 s | Group by makes one row per club, and sum adds the costs. Having then filters those totals. I learned that where can't, because it checks single rows first. |
| 23–27 s | Nine clubs, and every total is above the line. |
| 27–30 s | Try fifty million. Next, fixtures and results. |

## SQL to select

In [day-05.sql](../../daily-challenges/day-05.sql), go to `D05-Q04`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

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

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_name`, `operating_costs`. Crop out `club_id`.
- **Rows:** all nine rows, with the last one, Red Devils FC, highlighted because it is closest to the limit
- **Order:** `operating_costs`, highest first, then `club_id`

The recording must show the same rows.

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

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 05" and the hook. |
| 4–12 s | Rows from `vl.v_expense_recognised`, run before recording. Show `owner_id`, `category_code` and `amount`, and scroll slowly. |
| 12–23 s | The SQL editor, cropped to the last lines of the query. Zoom in on `group by`, then `sum(cost.amount)`, then `having`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to two columns. Highlight the last row, Red Devils FC, then the row count of nine. |
| 27–30 s | Change `100000000` to `50000000` in the editor, then show the end card: "Day 06: Fixtures and match results". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Which clubs cost over £100 million to run? |
| 4–12 s | The limit is on the total, not on one cost |
| 12–16 s | `group by` + `sum`: one total per club |
| 16–19 s | `having` filters the totals |
| 19–23 s | `where` checks single rows first |
| 23–27 s | Nine clubs, all above £100 million |
| 27–30 s | Your turn: change the limit to £50 million |

## Public caption (optional)

Day 05 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

A limit on a total needs the total first. Today's lesson has five follow-along exercises: add up income by club, add up costs, average the salaries, filter the totals and build a one-line snapshot for every club. Each one has a short answer and a longer one that checks it.

It also closes Phase 1. The snapshot has a label for profit, one for loss, and one for "we don't have the full picture yet".

The lesson and database are free to use. Clubs, people and amounts are fictional.
