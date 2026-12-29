# Day 14 video · A total on every row

| | |
| --- | --- |
| **Main exercise** | D14-Q01, Standard solution |
| **Hook** | Can one row show the month and the year? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 14 lesson](../../daily-challenges/day-14.md), exercise D14-Q01 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Can one row show the month and the year? |
| 4–12 s | Finance wants each month's player payroll at two clubs, with the club's yearly total beside it. Group by gives me one or the other. |
| 12–23 s | So I add up each month first. Then sum, over, partition by club puts the yearly total on every row. I learned never to add up that repeated column. |
| 23–27 s | Twenty-four rows, two totals. Reds FC's player payroll rises in September. |
| 27–30 s | Partition by month instead. Next, consolidated reporting. |

## SQL to select

In [day-14.sql](../../daily-challenges/day-14.sql), go to `D14-Q01`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
with payroll_by_month as (
    select
        contract.club_id,
        payroll.period_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
        and contract.club_id in (104, 304)
    group by
        contract.club_id,
        payroll.period_id
)
select
    club.club_id,
    club.club_name,
    payroll_by_month.period_id,
    payroll_by_month.player_payroll_cost,
    sum(payroll_by_month.player_payroll_cost) over (
        partition by payroll_by_month.club_id
    ) as club_year_total,
    round(
        100 * payroll_by_month.player_payroll_cost
        / sum(payroll_by_month.player_payroll_cost) over (
            partition by payroll_by_month.club_id
        ),
        1
    ) as pct_of_year
from payroll_by_month
inner join vl.club as club
    on club.club_id = payroll_by_month.club_id
order by
    club.club_id,
    payroll_by_month.period_id;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_id`, `club_name`, `period_id`, `player_payroll_cost`, `club_year_total`, `pct_of_year`
- **Rows:** the first ten of 24, Reds FC from January to October, with August and September highlighted.
- **Order:** `club_id`, then `period_id`

The recording must show the same rows.

<!-- verified-output:D14-Q01:standard -->
| club_id | club_name | period_id | player_payroll_cost | club_year_total | pct_of_year |
| ---: | --- | ---: | ---: | ---: | ---: |
| 104 | Reds FC | 202601 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202602 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202603 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202604 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202605 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202606 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202607 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202608 | 8581875.00 | 105604500.00 | 8.1 |
| 104 | Reds FC | 202609 | 9455875.00 | 105604500.00 | 9.0 |
| 104 | Reds FC | 202610 | 9455875.00 | 105604500.00 | 9.0 |

First 10 of 24 rows.
<!-- /verified-output -->

For the end of the 12–23 second shot, run Step 3 of the Overkill solution before recording. It shows the correct sum beside the wrong one.

The recording must show the same rows.

<!-- verified-output:D14-Q01:overkill-step-3 -->
| club_id | month_rows | months_added_up | wrong_total |
| ---: | ---: | ---: | ---: |
| 104 | 12 | 105604500.00 | 1267254000.00 |
| 304 | 12 | 19885800.00 | 238629600.00 |

2 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 14" and the hook. |
| 4–12 s | The SQL editor, cropped to the CTE. Zoom in on `group by`, then on its two columns, `club_id` and `period_id`. |
| 12–23 s | Move to the second `select`. Highlight `over (`, then `partition by payroll_by_month.club_id`. Execute at about 18 s. From 20 s, show the Step 3 grid and highlight `wrong_total`. |
| 23–27 s | The result grid, cropped to the period, the month's cost and the yearly total. Highlight August and September, then the row count of 24. |
| 27–30 s | Change `club_id` to `period_id` in the first `partition by`, then show the end card: "Day 15: Consolidated reporting". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | The month and the year, on one row |
| 4–12 s | `group by` merges rows. A window keeps them. |
| 12–16 s | First: one row per club and month |
| 16–20 s | `sum(...) over (partition by club_id)` |
| 20–23 s | Never add up a repeated total: 12 times the real figure |
| 23–27 s | Reds FC: £8.6m in August, £9.5m in September |
| 27–30 s | Your turn: partition by `period_id` in both places |

## Public caption (optional)

Day 14 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about keeping the detail and the total on the same row. The lesson has five follow-along exercises: show payroll beside the club total, break down staff costs by month, rank the best-paid players in each club, compare salaries with the position average, and track employment costs against income. One club confirmed a month with no income, so that month gets a label and not a ratio.

The lesson and database are free to use. Clubs, people and amounts are fictional.
