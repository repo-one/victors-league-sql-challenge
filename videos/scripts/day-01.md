# Day 01 video · The first ten clubs

| | |
| --- | --- |
| **Main exercise** | D01-Q05, Standard solution |
| **Hook** | Which ten of our 32 clubs come first? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 01 lesson](../../daily-challenges/day-01.md), exercise D01-Q05 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Which ten of our thirty-two clubs come first? |
| 4–12 s | The welcome pack prints ten clubs to a page. I need page one, in A to Z order, one row for each club. |
| 12–23 s | I pick the club name and country. Order by sorts all thirty-two clubs, then limit keeps ten. I learned that without the sort, any ten could come back. |
| 23–27 s | Ten rows, A to Z. That's page one. |
| 27–30 s | Try it with five. Next, club finances. |

## SQL to select

In [day-01.sql](../../daily-challenges/day-01.sql), go to `D01-Q05`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
select
    club_name,
    country_name
from vl.v_club_directory
order by club_name
limit 10;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_name`, `country_name`
- **Rows:** all ten, from Athletiker FC to Gunners FC, with the first row highlighted
- **Order:** `club_name`, A to Z

The recording must show the same rows.

<!-- verified-output:D01-Q05:standard -->
| club_name | country_name |
| --- | --- |
| Athletiker FC | Austria |
| Belasí FC | Slovakia |
| Blaugrana FC | Spain |
| Blauw-Zwart FC | Belgium |
| Citizens FC | England |
| Dogues FC | France |
| Dragões FC | Portugal |
| Giallorossi FC | Italy |
| Gule Horde FC | Norway |
| Gunners FC | England |

10 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 01" and the hook. |
| 4–12 s | The full D01-Q03 grid, run before recording. Scroll slowly down the club names. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on `order by club_name`, then `limit 10`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to two columns. Highlight the first row, Athletiker FC, then the row count of 10. |
| 27–30 s | Change `10` to `5` in the editor, then show the end card: "Day 02: Filter club finances". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Which ten clubs come first? |
| 4–12 s | Page one: ten clubs, A to Z |
| 12–18 s | `order by` sorts all 32 clubs |
| 18–23 s | `limit` keeps the first ten |
| 23–27 s | Ten rows, one per club |
| 27–30 s | Your turn: change 10 to 5 |

## Public caption (optional)

Day 01 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

"The first ten" only means something once you say what order you want. Today's lesson has five follow-along exercises: read a list, choose its columns, sort it, filter it and cut it. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
