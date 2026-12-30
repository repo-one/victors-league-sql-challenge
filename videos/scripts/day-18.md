# Day 18 video · Four rows, to the penny

| | |
| --- | --- |
| **Main exercise** | D18-Q04, Standard solution |
| **Hook** | This file is over sixteen thousand pounds too high. Why? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 18 lesson](../../daily-challenges/day-18.md), exercise D18-Q04 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | This file is over sixteen thousand pounds too high. Why? |
| 4–12 s | The sender promised fifty-seven rows and a total. Sixty rows arrived. I want the exact lines behind the difference, not a rough explanation. |
| 12–23 s | I number the copies of each cost, so repeats stand out. Then I add one mistyped invoice, confirmed by the sender. A running total shows what is left. |
| 23–27 s | Four rows, and the amount left is zero. |
| 27–30 s | Find the repeats yourself. Next, prize money. |

## SQL to select

In [day-18.sql](../../daily-challenges/day-18.sql), go to `D18-Q04`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
with file_difference as (
    select
        control.import_file,
        count(*) - control.expected_rows as rows_over,
        sum(staged.amount) - control.expected_amount as amount_over
    from vl_staging.import_control as control
    inner join vl_staging.expense_import as staged
        on staged.import_file = control.import_file
    group by
        control.import_file,
        control.expected_rows,
        control.expected_amount
),
numbered as (
    select
        import_file,
        import_row_id,
        supplier_ref,
        amount,
        row_number() over (
            partition by supplier_ref, club_code, expense_date, amount
            order by import_row_id
        ) as copy_no
    from vl_staging.expense_import
),
finding as (
    select
        import_file,
        import_row_id,
        supplier_ref,
        'repeated line' as reason,
        1 as rows_over,
        amount as amount_over
    from numbered
    where copy_no > 1
    union all
    select
        import_file,
        import_row_id,
        supplier_ref,
        'mistyped amount' as reason,
        0 as rows_over,
        amount - 1450.00 as amount_over
    from vl_staging.expense_import
    where supplier_ref = 'SUP-7004'
)
select
    finding.import_row_id,
    finding.supplier_ref,
    finding.reason,
    finding.rows_over,
    finding.amount_over,
    file_difference.rows_over - sum(finding.rows_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as rows_left,
    file_difference.amount_over - sum(finding.amount_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as amount_left
from finding
inner join file_difference
    on file_difference.import_file = finding.import_file
order by finding.amount_over desc, finding.import_row_id;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `import_row_id`, `supplier_ref`, `reason`, `rows_over`, `amount_over`, `rows_left`, `amount_left`
- **Rows:** all four, with `amount_left` highlighted from the first row to the last
- **Order:** `amount_over` from the largest, then `import_row_id`

The recording must show the same rows.

<!-- verified-output:D18-Q04:standard -->
| import_row_id | supplier_ref | reason | rows_over | amount_over | rows_left | amount_left |
| ---: | --- | --- | ---: | ---: | ---: | ---: |
| 58 | SUP-7001 | repeated line | 1 | 12500.00 | 2 | 4225.65 |
| 59 | SUP-7002 | repeated line | 1 | 3275.40 | 1 | 950.25 |
| 60 | SUP-7003 | repeated line | 1 | 860.25 | 0 | 90.00 |
| 12 | SUP-7004 | mistyped amount | 0 | 90.00 | 0 | 0.00 |

4 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 18" and the hook. |
| 4–12 s | The cost file's row from Step 1 of the Overkill solution, run before recording. Crop to expected and received rows and amounts. |
| 12–23 s | The SQL editor. Zoom in on `row_number()`, then on the `SUP-7004` lines, then on `sum(...) over`. Execute at about 21 s. |
| 23–27 s | The result grid. Move the highlight down `amount_left` until it reaches zero. |
| 27–30 s | Point at `having count(*) > 1` in D18-Q01, then show the end card: "Day 19: Calculate entitlements". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | £16,725.65 too much. Why? |
| 4–12 s | 57 rows expected, 60 received |
| 12–16 s | Number the copies |
| 16–19 s | Add the confirmed typing slip |
| 19–23 s | Subtract a running total |
| 23–27 s | Four rows, £0.00 left |
| 27–30 s | Your turn: find the repeats |

## Public caption (optional)

Day 18 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today two files are checked before anything is loaded. The lesson has five follow-along exercises. Three look for repeated costs, unknown clubs and unmatched receipts. The fourth explains a control total difference to the penny, with one amount confirmed by the sender. The fifth shows a rollback returning the cost table to its first count and total. Two of them include statements that fail on purpose, with the steps to recover in DBeaver.

The lesson and database are free to use. Clubs, people and amounts are fictional.
