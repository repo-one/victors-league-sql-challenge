# Day 12 video · Does the last day count?

| | |
| --- | --- |
| **Main exercise** | D12-Q01, Standard solution |
| **Hook** | An agreement ends today. Is it still active? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 12 lesson](../../daily-challenges/day-12.md), exercise D12-Q01 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | A sponsorship agreement ends today. Is it still active? |
| 4–12 s | I need every sponsorship agreement that is active on one report date. In this register, the end date is the last day covered. |
| 12–23 s | I put the report date beside every agreement. Between keeps both ends, so the last day counts. Taking one date from another gives me the days left. |
| 23–27 s | A hundred and twenty-five agreements. The first has zero days left. |
| 27–30 s | Try the settlement date. Next, matchday contribution. |

## SQL to select

In [day-12.sql](../../daily-challenges/day-12.sql), go to `D12-Q01`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
with report_date as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    contract.start_date,
    contract.end_date,
    contract.end_date - report_date.as_of_date as days_left
from vl.commercial_contract as contract
cross join report_date
inner join vl.business_partner as sponsor
    on sponsor.partner_id = contract.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = contract.owner_id
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and report_date.as_of_date between contract.start_date and contract.end_date
order by
    contract.end_date,
    contract.contract_ref;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `contract_ref`, `sponsor_name`, `paid_to`, `start_date`, `end_date`, `days_left`. Crop to `contract_ref`, `sponsor_name`, `end_date` and `days_left` if the grid is too wide.
- **Rows:** the first five of 125, with `CL201-C-04` and its 0 highlighted. The table below shows ten.
- **Order:** `end_date` with the earliest first, then `contract_ref`

The recording must show the same rows.

<!-- verified-output:D12-Q01:standard -->
| contract_ref | sponsor_name | paid_to | start_date | end_date | days_left |
| --- | --- | --- | --- | --- | ---: |
| CL201-C-04 | Zellimar Insurance | Schwarzgelben FC | 2025-12-01 | 2026-11-30 | 0 |
| CL101-C-03 | Dunmarrow Telecom | Roten FC | 2025-01-01 | 2026-12-31 | 31 |
| CL101-C-05 | Corvessa Foods | Roten FC | 2026-01-01 | 2026-12-31 | 31 |
| CL102-C-03 | Drovenna Motors | Merengues FC | 2025-01-01 | 2026-12-31 | 31 |
| CL102-C-05 | Quarrendale Motors | Merengues FC | 2026-01-01 | 2026-12-31 | 31 |
| CL103-C-03 | Kestrowen Eyewear | Rouge-et-Bleu FC | 2025-01-01 | 2026-12-31 | 31 |
| CL103-C-05 | Ulverstrand Payments | Rouge-et-Bleu FC | 2026-01-01 | 2026-12-31 | 31 |
| CL104-C-03 | Pendrossa Telecom | Reds FC | 2025-01-01 | 2026-12-31 | 31 |
| CL104-C-05 | Ashvarren Foods | Reds FC | 2026-01-01 | 2026-12-31 | 31 |
| CL105-C-03 | Dewhallow Paints | Nerazzurri FC | 2025-01-01 | 2026-12-31 | 31 |

First 10 of 125 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 12" and the hook. |
| 4–12 s | The `vl.commercial_contract` grid, opened before recording and cropped to the reference and the two dates. Highlight `end_date`. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on `cross join report_date`, then `between`, then the `days_left` line. Execute at about 21 s. |
| 23–27 s | The result grid. Highlight the row count, then the 0 in the first row. |
| 27–30 s | Change `NOV_CLOSE` to `SETTLEMENT` in the editor, then show the end card: "Day 13: Matchday contribution". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | It ends today. Is it active? |
| 4–12 s | `end_date` = the last day covered |
| 12–16 s | One report date, beside every row |
| 16–19 s | `between` keeps both ends |
| 19–23 s | Date minus date = days left |
| 23–27 s | 125 active, one on its last day |
| 27–30 s | Your turn: try the settlement date |

## Public caption (optional)

Day 12 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about sponsorship timing. The lesson has five follow-along exercises: active agreements on a date, expired and future ones, income by month, the highest-value sponsors, and a first forecast of next quarter's income and payments due, from signed agreements. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
