# Day 07 video · The club with no sponsor

| | |
| --- | --- |
| **Main exercise** | D07-Q02, Standard solution |
| **Hook** | How much sponsorship does a club with no sponsor show? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 07 lesson](../../daily-challenges/day-07.md), exercise D07-Q02 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | How much sponsorship does a club with no sponsor show? |
| 4–12 s | I need sponsorship income for all thirty-two clubs. One club has no agreement, so an inner join would drop it. |
| 12–23 s | I start from the clubs and use a left join. Then coalesce turns the empty total into zero. I learned to agree that rule first: no agreement means zero. |
| 23–27 s | Thirty-two clubs, and Owls FC shows zero, on purpose. |
| 27–30 s | Try counting the agreement months. Next, payroll. |

## SQL to select

In [day-07.sql](../../daily-challenges/day-07.sql), go to `D07-Q02`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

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

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_id`, `club_name`, `sponsorship_income`
- **Rows:** the first five of 32, with Owls FC and its 0.00 highlighted. The table below shows ten.
- **Order:** `sponsorship_income` with the lowest first, then `club_id`

The recording must show the same rows.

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

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 07" and the hook. |
| 4–12 s | The `vl.club` grid, opened before recording. Highlight the row count, then the row for Owls FC. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on `from vl.club`, then `left join`, then `coalesce`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to the name and the amount. Highlight the first row, then the row count. |
| 27–30 s | Add `count(income.source_key) as agreement_months` in the editor, then show the end card: "Day 08: Payroll and operating costs". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | No sponsor. What should the report say? |
| 4–12 s | 32 clubs, one without an agreement |
| 12–16 s | `left join` keeps every club |
| 16–19 s | `coalesce` turns NULL into 0.00 |
| 19–23 s | Agree the zero policy first |
| 23–27 s | 32 clubs, and a zero you can explain |
| 27–30 s | Your turn: count the agreement months |

## Public caption (optional)

Day 07 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about commercial revenue. The lesson has five follow-along exercises: the league's broadcast income, sponsorship for every club, two income streams side by side, the ten biggest earners, and each stream as a share of the total. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
