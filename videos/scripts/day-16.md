# Day 16 video · The month that vanished

| | |
| --- | --- |
| **Main exercise** | D16-Q01, Standard solution |
| **Hook** | This club's income chart skips June. Where did it go? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 16 lesson](../../daily-challenges/day-16.md), exercise D16-Q01 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | This club's income chart skips June. Where did it go? |
| 4–12 s | The finance manager wants eleven months, January to November. The income view gives me ten, because June has no rows to add up. |
| 12–23 s | So I start from the calendar, not the income. A left join keeps every month. Coalesce shows zero. Then lag compares each month with the one before. |
| 23–27 s | June is a confirmed zero, and July is a rise. |
| 27–30 s | Now try club 307. Next, query performance. |

## SQL to select

In [day-16.sql](../../daily-challenges/day-16.sql), go to `D16-Q01`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    cross join cut_off
    where income.owner_id = 408
        and income.movement_class = 'external'
        and income.recognised_on <= cut_off.as_of_date
    group by income.period_id
),
month_trend as (
    select
        calendar.period_id,
        calendar.period_start as month_start,
        coalesce(month_income.recognised_income, 0.00) as recognised_income
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_income
        on month_income.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_trend.month_start,
    month_trend.recognised_income,
    month_trend.recognised_income
        - lag(month_trend.recognised_income) over (order by month_trend.month_start)
        as change_on_previous_month,
    case
        when monthly.return_status = 'submitted' then 'Return received'
        when monthly.return_status = 'nil' then 'Nil return'
        else 'Return missing'
    end as return_note
from month_trend
left join vl.club_return as monthly
    on monthly.period_id = month_trend.period_id
    and monthly.club_id = 408
order by month_trend.month_start;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `month_start`, `recognised_income`, `change_on_previous_month`, `return_note`
- **Rows:** May to August, which are rows 5 to 8 of 11, with June and July highlighted
- **Order:** `month_start`

The recording must show the same rows.

<!-- verified-output:D16-Q01:standard rows=5-8 -->
| month_start | recognised_income | change_on_previous_month | return_note |
| --- | ---: | ---: | --- |
| 2026-05-01 | 1272616.28 | 97763.37 | Return received |
| 2026-06-01 | 0.00 | -1272616.28 | Nil return |
| 2026-07-01 | 636764.69 | 636764.69 | Return received |
| 2026-08-01 | 1199291.28 | 562526.59 | Return received |

Rows 5 to 8 of 11.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 16" and the hook. |
| 4–12 s | The grid of Overkill Step 1, run before recording. Crop to `period_id` and `recognised_income`, and point at 202605 and 202607, one below the other. |
| 12–23 s | The SQL editor. Zoom in on `from vl.reporting_period`, then `left join month_income`, then `coalesce`, then `lag`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to May to August. Highlight 0.00 and `Nil return` for June, then the change for July. |
| 27–30 s | Point at the two places with `408`, then show the end card: "Day 17: Query performance". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Where did June go? |
| 4–12 s | 11 months asked for, 10 rows back |
| 12–15 s | Start from the calendar |
| 15–18 s | `left join`: keep every month |
| 18–20 s | `coalesce`: show the zero |
| 20–23 s | `lag`: compare with the month before |
| 23–27 s | June: a confirmed zero. July: a rise |
| 27–30 s | Your turn: club 307 |

## Public caption (optional)

Day 16 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about trends. If a month has no rows, a simple total by month leaves it out, and the next month is compared with the wrong one. Starting from a calendar fixes that. The lesson has five follow-along exercises: an income trend, a cost trend, a running total, a rolling average, and a forecast that is fixed before it meets the actual. December came in 19.4% below the forecast, and the lesson shows which lines missed.

The lesson and database are free to use. Clubs, people and amounts are fictional.
