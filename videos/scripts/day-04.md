# Day 04 video · The squad on opening night

| | |
| --- | --- |
| **Main exercise** | D04-Q01, Standard solution |
| **Hook** | Who was in the Gunners squad on opening night? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 04 lesson](../../daily-challenges/day-04.md), exercise D04-Q01 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Who was in the Gunners squad on opening night? |
| 4–12 s | A squad can change during a season, so I need a date. One row is one contract, with a first and a last day. |
| 12–23 s | I look up the date by its code. Between keeps contracts that cover it, both ends included. I learned not to use today's date, because tomorrow's answer could change. |
| 23–27 s | Twenty-five players. That was the squad on the night. |
| 27–30 s | Try the day before. Next, our first snapshot. |

## SQL to select

In [day-04.sql](../../daily-challenges/day-04.sql), go to `D04-Q01`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
select
    player_id,
    player_name,
    position_name,
    start_date,
    end_date
from vl.v_player_contract
where club_name = 'Gunners FC'
  and (
      select as_of_date
      from vl.named_date
      where date_code = 'OPENING_NIGHT'
  ) between start_date and end_date
order by player_name, player_id;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `player_id`, `player_name`, `position_name`, `start_date`, `end_date`
- **Rows:** the first ten of 25, with the row count in view. Henrik Dahl, whose contract starts that day, is the tenth.
- **Order:** `player_name`, A to Z, then `player_id`

The recording must show the same rows.

<!-- verified-output:D04-Q01:standard -->
| player_id | player_name | position_name | start_date | end_date |
| ---: | --- | --- | --- | --- |
| 152 | Bilal Alaoui | Goalkeeper | 2026-01-01 | 2028-06-30 |
| 151 | Callum Ashworth | Goalkeeper | 2024-07-01 | 2027-06-30 |
| 173 | Cheikh Badji | Right winger | 2024-07-01 | 2030-06-30 |
| 164 | Emily Langstaff | Central midfielder | 2026-01-01 | 2030-06-30 |
| 170 | Freddie Birtles | Left winger | 2023-07-01 | 2027-06-30 |
| 165 | Freddie Garside | Central midfielder | 2025-07-01 | 2029-06-30 |
| 174 | Freddie Kershaw | Striker | 2026-01-01 | 2030-06-30 |
| 162 | Grace Ellershaw | Defensive midfielder | 2025-07-01 | 2030-06-30 |
| 158 | Hamed Sangaré | Left-back | 2023-07-01 | 2028-06-30 |
| 517 | Henrik Dahl | Attacking midfielder | 2026-09-01 | 2030-06-30 |

First 10 of 25 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 04" and the hook. |
| 4–12 s | Rows from `vl.v_player_contract`, run before recording. Show `player_name`, then highlight `start_date` and `end_date`. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on `'OPENING_NIGHT'`, then `between start_date and end_date`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to the name and date columns. Highlight the row count. |
| 27–30 s | Change `OPENING_NIGHT` to `PRE_TRANSFER` in the editor, then show the end card: "Day 05: Build the first financial snapshot". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Who was in the squad on opening night? |
| 4–12 s | One row = one contract, with two dates |
| 12–16 s | Look the date up by its code |
| 16–20 s | `between` includes both ends |
| 20–23 s | A fixed date gives a repeatable answer |
| 23–27 s | 25 players under contract that night |
| 27–30 s | Your turn: try `PRE_TRANSFER` |

## Public caption (optional)

Day 04 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

"Who is in the squad?" has no answer until you add a date. Today's lesson has five follow-along exercises: show a squad on a fixed date, list the goalkeepers, apply a salary limit, list the positions in use and search staff job titles. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
