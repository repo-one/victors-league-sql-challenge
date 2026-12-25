# Day 02 video · One penny over the line

| | |
| --- | --- |
| **Main exercise** | D02-Q01, Standard solution |
| **Hook** | One penny got this club onto the list. Which club? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 02 lesson](../../daily-challenges/day-02.md), exercise D02-Q01 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | One penny got this club onto the list. Which club? |
| 4–12 s | Finance wants every club with disclosed revenue above fifty million pounds for twenty twenty-five. Above, so exactly fifty million is out. |
| 12–23 s | I filter the year first, because most clubs have two. Then "greater than" keeps only clubs over the line. I learned to check the rows beside it. |
| 23–27 s | Villans, in the last row. One penny over. |
| 27–30 s | Try "at least" fifty million. Next, stadiums. |

## SQL to select

In [day-02.sql](../../daily-challenges/day-02.sql), go to `D02-Q01`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
select
    club_name,
    country_name,
    disclosed_revenue
from vl.v_club_disclosure
where financial_year = 2025
    and disclosed_revenue > 50000000
order by disclosed_revenue desc, club_name;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_name`, `country_name`, `disclosed_revenue`
- **Rows:** 16. Scroll to the end and highlight row 16, Villans FC on £50,000,000.01
- **Order:** `disclosed_revenue`, largest first, then `club_name`

The recording must show the same rows.

<!-- verified-output:D02-Q01:standard -->
| club_name | country_name | disclosed_revenue |
| --- | --- | ---: |
| Roten FC | Germany | 177075044.63 |
| Merengues FC | Spain | 165245496.35 |
| Rouge-et-Bleu FC | France | 157355270.06 |
| Citizens FC | England | 152932949.75 |
| Nerazzurri FC | Italy | 123675880.04 |
| Gunners FC | England | 121477400.82 |
| Blaugrana FC | Spain | 103811466.90 |
| Red Devils FC | England | 102573558.90 |
| Reds FC | England | 102336052.36 |
| Schwarzgelben FC | Germany | 85811332.17 |

First 10 of 16 rows.
<!-- /verified-output -->

The last row, which the 23–27 second shot highlights. The recording must show the same rows.

<!-- verified-output:D02-Q01:standard rows=last -->
| club_name | country_name | disclosed_revenue |
| --- | --- | ---: |
| Villans FC | England | 50000000.01 |

Row 16 of 16.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 02" and the hook. |
| 4–12 s | The unfiltered `vl.v_club_disclosure` grid from the lesson's set-up query, run before recording. Highlight the two Athletiker FC rows at the top, then the `disclosed_revenue` heading. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on `financial_year = 2025`, then `> 50000000`. Execute at about 21 s. |
| 23–27 s | The end of the result grid. Highlight row 16, the last row, and hold on its pennies. |
| 27–30 s | Change `>` to `>=` in the editor, then show the end card: "Day 03: Stadiums and attendance". |

Before recording, enlarge the editor and grid text, and make sure the grid shows two decimal places. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | One penny. Which club? |
| 4–12 s | Revenue above £50 million, 2025 |
| 12–18 s | First, keep one year |
| 18–23 s | `>` leaves out exactly £50 million |
| 23–27 s | Villans FC: £50,000,000.01 |
| 27–30 s | Your turn: change `>` to `>=` |

## Public caption (optional)

Day 02 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

"Above £50 million" sounds clear until a club lands on exactly £50 million. Today's lesson has five follow-along exercises on filtering: a limit, two reasons joined by "or", a band, a list of countries and missing figures. Each one has a short answer and a longer one that checks the edges.

The lesson and database are free to use. Clubs, people and amounts are fictional.
