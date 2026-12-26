# Day 06 video · One club table, two jobs

| | |
| --- | --- |
| **Main exercise** | D06-Q02, Standard solution |
| **Hook** | How do two club numbers become two names? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 06 lesson](../../daily-challenges/day-06.md), exercise D06-Q02 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | How do two club numbers become two names? |
| 4–12 s | Our fixture list stores club IDs, not names. I need both names, and still one row for each match. |
| 12–23 s | I join the club table twice: once as home club, once as away club. I learned to check that second line, because an exact copy makes clubs play themselves. |
| 23–27 s | Both names, and still one hundred and twenty-five matches. |
| 27–30 s | Try adding the city. Next, commercial revenue. |

## SQL to select

In [day-06.sql](../../daily-challenges/day-06.sql), go to `D06-Q02`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    home_club.club_name as home_club_name,
    away_club.club_name as away_club_name
from vl.fixture as fixture
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
order by fixture.match_date, fixture.fixture_id;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `fixture_id`, `match_date`, `stage_code`, `home_club_name`, `away_club_name`
- **Rows:** the first five of 125, with the two names in the first row, Mørkeblå FC and Hirnyky FC, highlighted. The table below shows ten.
- **Order:** `match_date`, then `fixture_id`

The recording must show the same rows.

<!-- verified-output:D06-Q02:standard -->
| fixture_id | match_date | stage_code | home_club_name | away_club_name |
| ---: | --- | --- | --- | --- |
| 1001 | 2026-09-01 | GROUP | Mørkeblå FC | Hirnyky FC |
| 1002 | 2026-09-01 | GROUP | Nerazzurri FC | Schwarzgelben FC |
| 1003 | 2026-09-01 | GROUP | Roten Bullen FC | Owls FC |
| 1004 | 2026-09-01 | GROUP | Giallorossi FC | Blaugrana FC |
| 1005 | 2026-09-01 | GROUP | Verdiblancos FC | Schwaben FC |
| 1006 | 2026-09-01 | GROUP | Partenopei FC | Rouge-et-Bleu FC |
| 1007 | 2026-09-01 | GROUP | Sešívaní FC | Merengues FC |
| 1008 | 2026-09-01 | GROUP | Red Devils FC | Kanaryalar FC |
| 1009 | 2026-09-02 | GROUP | Dragões FC | Sang et Or FC |
| 1010 | 2026-09-02 | GROUP | Reds FC | Submarino FC |

First 10 of 125 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 06" and the hook. |
| 4–12 s | Rows from the D06-Q01 grid, run before recording. Highlight `home_club_id` and `away_club_id`. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on `as home_club`, then `as away_club`, then `fixture.away_club_id`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to the date and the two names. Highlight the first row, then the row count. |
| 27–30 s | Add `home_club.city as home_club_city` in the editor, then show the end card: "Day 07: Commercial revenue". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Two club numbers. Which clubs? |
| 4–12 s | One row per match, club IDs only |
| 12–16 s | Join 1: `home_club` |
| 16–19 s | Join 2: `away_club` |
| 19–23 s | Check the second `on` line |
| 23–27 s | 125 matches before, 125 after |
| 27–30 s | Your turn: add the home club's city |

## Public caption (optional)

Day 06 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Phase 2 starts today, and so do joins. The lesson has five follow-along exercises: read the fixture register, add both club names, rebuild the schedule at an earlier date, report scores with aggregates and shootouts, and count each club's matches. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
