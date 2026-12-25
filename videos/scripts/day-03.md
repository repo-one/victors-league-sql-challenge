# Day 03 video · The biggest average crowd

| | |
| --- | --- |
| **Main exercise** | D03-Q05, Standard solution |
| **Hook** | Which club draws the biggest average home crowd? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 03 lesson](../../daily-challenges/day-03.md), exercise D03-Q05 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Which club draws the biggest average home crowd? |
| 4–12 s | Some clubs hosted three matches and some hosted more, so totals aren't fair. I need the average crowd for each home match. |
| 12–23 s | I leave out the neutral final. Group by makes one row per club. Average adds the crowds and divides by matches. I learned to show that count too. |
| 23–27 s | Top row, highest average. Beside it, the matches counted. |
| 27–30 s | Try sorting by total. Next, players and staff. |

## SQL to select

In [day-03.sql](../../daily-challenges/day-03.sql), go to `D03-Q05`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
select
    host_club_name,
    count(*) as home_matches,
    round(avg(turnstile_attendance), 0) as average_attendance
from vl.v_match_attendance
where is_neutral = false
group by host_club_name
order by avg(turnstile_attendance) desc, host_club_name;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `host_club_name`, `home_matches`, `average_attendance`
- **Rows:** the first five of 32, with the first row, Rouge-et-Bleu FC, highlighted. The table below shows ten.
- **Order:** average attendance before rounding, highest first, then `host_club_name`

The recording must show the same rows.

<!-- verified-output:D03-Q05:standard -->
| host_club_name | home_matches | average_attendance |
| --- | ---: | ---: |
| Rouge-et-Bleu FC | 3 | 73590 |
| Merengues FC | 4 | 65562 |
| Schwarzgelben FC | 3 | 63804 |
| Roten FC | 4 | 63295 |
| Red Devils FC | 3 | 59640 |
| Citizens FC | 3 | 56731 |
| Nerazzurri FC | 4 | 56348 |
| Reds FC | 5 | 54368 |
| Gunners FC | 6 | 53213 |
| Blaugrana FC | 6 | 49505 |

First 10 of 32 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 03" and the hook. |
| 4–12 s | Rows from `vl.v_match_attendance`, run before recording. Show `host_club_name` and `turnstile_attendance`, and scroll slowly. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on `where is_neutral = false`, then `group by host_club_name`, then `avg`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to three columns. Highlight the first row, then its `home_matches` value. |
| 27–30 s | Change `avg` to `sum` in the `order by` line, then show the end card: "Day 04: Players and staff". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Which club has the biggest average home crowd? |
| 4–12 s | Different match counts, so use the average |
| 12–16 s | The final is neutral, so leave it out |
| 16–19 s | `group by` makes one row per club |
| 19–23 s | `avg` = crowds ÷ matches |
| 23–27 s | Show the match count beside the average |
| 27–30 s | Your turn: sort by total instead |

## Public caption (optional)

Day 03 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

An average is only as clear as the number you divide by. Today's lesson has five follow-along exercises: count the venues, find the largest, average their size, add up the crowds and compare clubs by average home attendance. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
