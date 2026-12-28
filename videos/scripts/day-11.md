# Day 11 video · Unpaid is not the same as late

| | |
| --- | --- |
| **Main exercise** | D11-Q03, Standard solution |
| **Hook** | £188 million unpaid. How much is late? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 11 lesson](../../daily-challenges/day-11.md), exercise D11-Q03 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | A hundred and eighty-eight million unpaid. How much is late? |
| 4–12 s | Broadcasters pay our league in instalments. I need what is still unpaid on settlement day, and whether its due date has arrived. |
| 12–23 s | First I total the receipts, one row per instalment. Then a left join keeps instalments with no cash. I learned to compare amounts, because part payment can hide lateness. |
| 23–27 s | Eight rows, but only six million pounds is late. |
| 27–30 s | Try adding days late. Next, sponsorship timing. |

## SQL to select

In [day-11.sql](../../daily-challenges/day-11.sql), go to `D11-Q03`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'SETTLEMENT'
),
received as (
    select
        receipt.instalment_id,
        sum(receipt.amount) as received_to_date
    from vl.receipt as receipt
    cross join cut_off
    where receipt.received_on <= cut_off.as_of_date
    group by receipt.instalment_id
)
select
    instalment.invoice_ref,
    instalment.issued_on,
    instalment.due_date,
    instalment.amount as instalment_amount,
    coalesce(received.received_to_date, 0.00) as received_to_date,
    instalment.amount - coalesce(received.received_to_date, 0.00) as outstanding,
    case
        when instalment.due_date <= cut_off.as_of_date then 'overdue'
        else 'open'
    end as payment_status
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
cross join cut_off
left join received
    on received.instalment_id = instalment.instalment_id
where contract.category_code = 'broadcast_rights'
    and instalment.amount > coalesce(received.received_to_date, 0.00)
order by instalment.due_date, instalment.invoice_ref;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `invoice_ref`, `due_date`, `outstanding` and `payment_status`. The grid also has `issued_on`, `instalment_amount` and `received_to_date`.
- **Rows:** all eight, with the overdue one highlighted
- **Order:** `due_date`, then `invoice_ref`

The recording must show the same rows.

<!-- verified-output:D11-Q03:standard -->
| invoice_ref | issued_on | due_date | instalment_amount | received_to_date | outstanding | payment_status |
| --- | --- | --- | ---: | ---: | ---: | --- |
| INV-VL-C-0001-03 | 2026-11-15 | 2026-12-15 | 32000000.00 | 26000000.00 | 6000000.00 | overdue |
| INV-VL-C-0004-03 | 2026-12-11 | 2027-01-10 | 2000000.00 | 0.00 | 2000000.00 | open |
| INV-VL-C-0002-03 | 2026-12-16 | 2027-01-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-04 | [NULL] | 2027-04-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-05 | [NULL] | 2027-07-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-06 | [NULL] | 2027-10-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-07 | [NULL] | 2028-01-15 | 30000000.00 | 0.00 | 30000000.00 | open |
| INV-VL-C-0002-08 | [NULL] | 2028-04-15 | 30000000.00 | 0.00 | 30000000.00 | open |

8 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 11" and the hook. |
| 4–12 s | The `vl.contract_instalment` grid for agreement 1, opened before recording. Highlight `due_date`, then `amount`. |
| 12–23 s | The SQL editor, cropped to the query. Zoom in on the `received` CTE, then `left join received`, then the line that compares the two amounts. Execute at about 21 s. |
| 23–27 s | The result grid. Zoom in on `invoice_ref` and `due_date`, then on `outstanding` and `payment_status`. Highlight the first row, then the seven open ones. |
| 27–30 s | Add `cut_off.as_of_date - instalment.due_date as days_past_due` in the editor, then show the end card: "Day 12: Sponsorship timing". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson. The hook's total is the overdue and open amounts in Step 2 of the Overkill solution, added together: £6 million and £182 million. Run that step before recording and check it.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | £188m unpaid. How much is late? |
| 4–12 s | Money owing + due date reached = overdue |
| 12–16 s | One total per instalment |
| 16–19 s | `left join` keeps those with no cash |
| 19–23 s | Compare amounts, not receipts |
| 23–27 s | £6m overdue, the rest not yet due |
| 27–30 s | Your turn: add the days late |

## Public caption (optional)

Day 11 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about broadcast money. The lesson has five follow-along exercises. I list the agreements, set income beside cash, and separate late payments from those not yet due. Then I share £40 million among 32 clubs to the penny, and reconcile four measures on one page. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, companies and amounts are fictional.
