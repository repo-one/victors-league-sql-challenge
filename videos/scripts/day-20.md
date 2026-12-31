# Day 20 video · Paid, or part paid?

| | |
| --- | --- |
| **Main exercise** | D20-Q02, Standard solution |
| **Hook** | Is this club paid in full? Check the date. |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads the practice batch in `vl_practice`, so no reset is needed. |
| **Lesson link** | [Day 20 lesson](../../daily-challenges/day-20.md), exercise D20-Q02 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Is this club paid in full? Check the date. |
| 4–12 s | Six clubs, seven practice payments. I need what was still owed at the cut-off, and one payment is dated a day later. |
| 12–23 s | A left join keeps the clubs with no payment. I learned to put the date test in the join, because a where clause would drop them. |
| 23–27 s | Part paid. One million pounds was still open that day. |
| 27–30 s | Try an earlier cut-off. Next, the season settles. |

## SQL to select

In [day-20.sql](../../daily-challenges/day-20.sql), go to `D20-Q02`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
select
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    obligation.net_amount as practice_amount,
    count(payment.payment_ref) as payments_made,
    coalesce(sum(payment.amount), 0.00) as paid_amount,
    case
        when obligation.approved_on is null then 0.00
        else obligation.net_amount - coalesce(sum(payment.amount), 0.00)
    end as outstanding_amount,
    case
        when obligation.approved_on is null then 'not approved'
        when count(payment.payment_ref) = 0 then 'approved, unpaid'
        when sum(payment.amount) < obligation.net_amount then 'part paid'
        else 'paid'
    end as payment_state
from vl_practice.obligation as obligation
inner join vl.club as club
    on club.club_id = obligation.club_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
left join vl_practice.payment as payment
    on payment.obligation_id = obligation.obligation_id
    and payment.paid_on <= cut_off.as_of_date
group by
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    obligation.net_amount
order by outstanding_amount desc, obligation.club_id;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_id`, `club_name`, `approved_on`, `practice_amount`, `payments_made`, `paid_amount`, `outstanding_amount`, `payment_state`
- **Rows:** all six, with the row for Kitrinomavri FC highlighted
- **Order:** `outstanding_amount` from the largest, then `club_id`

The recording must show the same rows.

<!-- verified-output:D20-Q02:standard -->
| club_id | club_name | approved_on | practice_amount | payments_made | paid_amount | outstanding_amount | payment_state |
| ---: | --- | --- | ---: | ---: | ---: | ---: | --- |
| 303 | Gule Horde FC | 2026-12-21 | 1500000.00 | 0 | 0.00 | 1500000.00 | approved, unpaid |
| 202 | Giallorossi FC | 2026-12-21 | 3000000.00 | 2 | 1750000.50 | 1249999.50 | part paid |
| 404 | Kitrinomavri FC | 2026-12-21 | 1600000.00 | 1 | 600000.00 | 1000000.00 | part paid |
| 101 | Roten FC | 2026-12-21 | 2000000.00 | 1 | 2000000.00 | 0.00 | paid |
| 105 | Nerazzurri FC | 2026-12-21 | 1800000.00 | 2 | 1800000.00 | 0.00 | paid |
| 206 | Red Devils FC | [NULL] | 1700000.00 | 0 | 0.00 | 0.00 | not approved |

6 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 20" and the hook. |
| 4–12 s | The seven payments from Step 1 of the Overkill solution, run before recording. Highlight `PRACTICE-404-02` and "after the cut-off". |
| 12–23 s | The SQL editor. Zoom in on `left join`, then on the `paid_on` line below it. Execute at about 21 s. |
| 23–27 s | The result grid. Highlight `outstanding_amount` and `payment_state` for Kitrinomavri FC. |
| 27–30 s | Point at `cut_off.as_of_date`, then show the end card: "Day 21: Settle the season". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

The amounts are invented practice figures. Keep the words "Practice batch, simulated payments" on screen while a grid is visible.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Paid in full? Check the date |
| 4–12 s | 6 clubs, 7 payments, 1 too late |
| 12–16 s | `left join` keeps clubs with no payment |
| 16–23 s | Date test in the join, not in `where` |
| 23–27 s | £1,000,000 was still open |
| 27–30 s | Your turn: move the cut-off |

## Public caption (optional)

Day 20 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today the payments are prepared and rehearsed, and the rehearsal is rolled back. The lesson has five follow-along exercises. The first two build a payment schedule and find who is part paid. The third tries to break the payment controls on purpose. The last two rehearse the full run and reconcile it to the penny.

All payments are simulated inside a teaching database. The lesson and database are free to use. Clubs, people and amounts are fictional.
