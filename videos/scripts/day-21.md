# Day 21 video · Pay once

| | |
| --- | --- |
| **Main exercise** | D21-Q04, Standard solution |
| **Hook** | Thirty-two clubs to pay. Can I pay them twice? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The Day 21 starting point: one approved, unpaid batch, `VL2026-FINAL`. Run the whole of [setup_day21.sql](../../database/scenarios/setup_day21.sql) before every take. |
| **This clip writes** | The payments are kept. Run the setup script to reset. Use only your own training database, never a shared one. |
| **Lesson link** | [Day 21 lesson](../../daily-challenges/day-21.md), exercise D21-Q04 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Thirty-two clubs to pay. Can I pay them twice? |
| 4–12 s | Villans FC won the final on penalties. The approved batch is about ninety-two point six million pounds. First, I test the limit. |
| 12–23 s | Limit a penny too small: the function refuses. I roll back. Then I pay inside a transaction, and commit. I learned: the function pays, I decide whether it stays. |
| 23–27 s | Same call again: nothing paid. Thirty-two clubs, nothing outstanding. |
| 27–30 s | Now audit the batch yourself. That's the season. |

## SQL to select

In [day-21.sql](../../daily-challenges/day-21.sql), go to `D21-Q04`. The clip uses everything between `-- @standard` and `-- @end`, without those two marker lines and without the `-- @expect-error` line:

```sql
-- Step 1: the batch before anyone is paid
select
    batch_ref,
    payment_status,
    count(*) as clubs,
    sum(approved_amount) as approved,
    sum(amount_paid) as paid,
    sum(outstanding) as outstanding
from vl.v_club_settlement
group by
    batch_ref,
    payment_status;

begin;

-- A test: make the pool one penny smaller than the batch
update vl.prize_pool
set approved_amount = (select sum(net_amount) from vl.settlement_obligation) - 0.01
where pool_id = 1;

-- Expect error VL102: the batch is over the approved pool
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

rollback;

begin;

-- Step 2: pay every outstanding balance in the batch
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

commit;

-- Step 3: the same call again, as if someone had pressed the button twice
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

-- Answer: the batch after payment
select
    batch_ref,
    payment_status,
    count(*) as clubs,
    sum(approved_amount) as approved,
    sum(amount_paid) as paid,
    sum(outstanding) as outstanding
from vl.v_club_settlement
group by
    batch_ref,
    payment_status;
```

Run it one statement at a time with **SQL Editor > Execute SQL query**. The first call to `vl.settle_batch` is refused with `VL102` on purpose. Run the `rollback;` below it before you go on.

## Visible result

The recording must show the state before the payment, the payment, the repeat and the state after it.

- **Columns:** `outcome`, `payee_count` and `total_amount` for the two calls; `batch_ref`, `payment_status`, `clubs`, `approved`, `paid` and `outstanding` for the state
- **Rows:** one in each grid
- **Order:** none is needed

Before the payment, from Step 1. The recording must show the same rows.

<!-- verified-output:D21-Q04:standard-step-1 -->
| batch_ref | payment_status | clubs | approved | paid | outstanding |
| --- | --- | ---: | ---: | ---: | ---: |
| VL2026-FINAL | approved | 32 | 92587654.33 | 0 | 92587654.33 |

1 row.
<!-- /verified-output -->

The payment, from Step 2. The recording must show the same rows.

<!-- verified-output:D21-Q04:standard-step-2 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| settled | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

The repeat, from Step 3. The recording must show the same rows.

<!-- verified-output:D21-Q04:standard-step-3 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| already_settled | 0 | 0.00 |

1 row.
<!-- /verified-output -->

The state after the payment, from the answer. The recording must show the same rows.

<!-- verified-output:D21-Q04:standard -->
| batch_ref | payment_status | clubs | approved | paid | outstanding |
| --- | --- | ---: | ---: | ---: | ---: |
| VL2026-FINAL | paid | 32 | 92587654.33 | 92587654.33 | 0.00 |

1 row.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 21" and the hook. |
| 4–8 s | The row for the final from D21-Q02, run before recording. Crop to the score, the shootout and `champion`. |
| 8–12 s | The grid of Step 1. Highlight `approved` and the outstanding amount. |
| 12–16 s | The SQL editor. Zoom in on `- 0.01`, then show the refusal: "Batch total 92587654.33 is over the approved pool 92587654.32". Keep the code `VL102` in view if DBeaver shows it, and crop out the rest. |
| 16–23 s | The second transaction. Zoom in on `begin;`, the call and `commit;`. Execute the call at about 20 s and show `settled`. |
| 23–27 s | The repeat, with `already_settled` and 0.00 highlighted. Then the last grid, with 0.00 under `outstanding`. |
| 27–30 s | Point at Step 3 of the D21-Q05 Overkill solution, then show the end card: "The final reports are in the repository". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson. Do not show the 32 club rows: they are too small on a phone, and the full settlement report has them.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | 32 clubs. One payment run |
| 4–8 s | 1–1, then 3–1 on penalties |
| 8–12 s | Approved: £92,587,654.33 |
| 12–16 s | Batch one penny over the limit: refused |
| 16–23 s | `begin`, pay, `commit` |
| 23–25 s | Same call again: £0.00 |
| 25–27 s | 32 paid, £0.00 outstanding |
| 27–30 s | Your turn: audit the batch |

## Public caption (optional)

Day 21 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

This is the last lesson. The champion is read from a drawn final, and every club's amount is compared with the approved batch. Then one function pays all 32 clubs inside a transaction. With the limit a penny too small, the call is refused, and a repeat pays nothing. The lesson ends with the full settlement report, a dashboard, six comparisons that end on zero, and a short audit you can run yourself.

The lesson and database are free to use. Clubs, people and amounts are fictional, and the payments are simulated.
