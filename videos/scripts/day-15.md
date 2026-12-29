# Day 15 video · Two identical rows, two real events

| | |
| --- | --- |
| **Main exercise** | D15-Q01, Standard solution |
| **Hook** | Two rows look identical. Should the report keep both? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 15 lesson](../../daily-challenges/day-15.md), exercise D15-Q01 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Two rows look identical. Should the report keep both? |
| 4–12 s | I need one ledger for agreements, monthly returns and ticket sales. At one club, two sponsors are worth exactly the same every month. |
| 12–23 s | Plain union treats those as copies and drops twelve rows. Union all keeps every event. I learned to ask what makes a row unique before I merge anything. |
| 23–27 s | Fourteen hundred and fifteen sponsorship events, and none dropped. |
| 27–30 s | Try plain union and compare. Next, trends. |

## SQL to select

In [day-15.sql](../../daily-challenges/day-15.sql), go to `D15-Q01`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
with revenue_ledger as (
    select
        'commercial_contract' as source_table,
        owner_id,
        category_code,
        period_id,
        amount
    from vl.v_contract_recognition
    where period_status = 'closed'
    union all
    select
        'club_monthly_income' as source_table,
        club_id as owner_id,
        category_code,
        period_id,
        amount
    from vl.club_monthly_income
    union all
    select
        'ticket_sale' as source_table,
        fixture.ticket_owner_id as owner_id,
        'ticketing' as category_code,
        period.period_id,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    inner join vl.reporting_period as period
        on fixture.match_date between period.period_start and period.period_end
    where fixture.fixture_status = 'completed'
)
select
    source_table,
    category_code,
    count(*) as income_events,
    sum(amount) as total_income
from revenue_ledger
where period_id between 202601 and 202612
group by
    source_table,
    category_code
order by total_income desc, category_code;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `source_table`, `category_code`, `income_events`, `total_income`
- **Rows:** all eight, with `club_sponsorship` and its 1,415 events in the second row highlighted.
- **Order:** `total_income` from highest to lowest, then `category_code`

The recording must show the same rows.

<!-- verified-output:D15-Q01:standard -->
| source_table | category_code | income_events | total_income |
| --- | --- | ---: | ---: |
| club_monthly_income | domestic_operations | 382 | 1411145191.53 |
| commercial_contract | club_sponsorship | 1415 | 670478333.34 |
| club_monthly_income | merchandise | 382 | 327932906.13 |
| ticket_sale | ticketing | 500 | 320180435.00 |
| commercial_contract | broadcast_rights | 24 | 180000000.00 |
| commercial_contract | title_sponsorship | 6 | 45000000.00 |
| commercial_contract | commercial_partnership | 36 | 25000000.00 |
| commercial_contract | licensing | 12 | 4000000.00 |

8 rows.
<!-- /verified-output -->

For the 4–12 second shot, run Steps 2 and 3 of the Overkill solution before recording. Both show the two agreements of Leões FC (203).

Step 2. The recording must show the same rows.

<!-- verified-output:D15-Q01:overkill-step-2 -->
| owner_id | category_code | period_id | amount | events | first_agreement | second_agreement |
| ---: | --- | ---: | ---: | ---: | --- | --- |
| 203 | club_sponsorship | 202601 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202602 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202603 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202604 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202605 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202606 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202607 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202608 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202609 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |
| 203 | club_sponsorship | 202610 | 398750.00 | 2 | CL203-C-03 | CL203-C-04 |

First 10 of 12 rows.
<!-- /verified-output -->

Step 3. The recording must show the same rows.

<!-- verified-output:D15-Q01:overkill-step-3 -->
| contract_ref | owner_id | partner_name | signed_on | start_date | end_date | total_value |
| --- | ---: | --- | --- | --- | --- | ---: |
| CL203-C-03 | 203 | Umbrelis Logistics | 2024-11-22 | 2025-01-01 | 2026-12-31 | 9570000.00 |
| CL203-C-04 | 203 | Sundermoss Travel | 2024-10-21 | 2025-01-01 | 2026-12-31 | 9570000.00 |

2 rows.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 15" and the hook. |
| 4–12 s | The Step 2 grid, cropped to `amount` and `events`, then the Step 3 grid with the two partner names highlighted. |
| 12–23 s | The SQL editor, cropped to one block at a time. Zoom in on the first `union all`, then the second. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to category, events and total. Highlight `club_sponsorship` and 1,415. |
| 27–30 s | Highlight both `union all` lines, then show the end card: "Day 16: Trends and a simple forecast". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson. The query is long, so scroll once and do not shrink the text to fit.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Same club. Same month. Same amount. |
| 4–12 s | Two sponsors, two agreements |
| 12–17 s | union: 12 rows lost |
| 17–23 s | union all: every event kept |
| 23–27 s | 1,415 sponsorship events |
| 27–30 s | Your turn: change union all to union |

## Public caption (optional)

Day 15 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about putting it all together. The lesson has five follow-along exercises: combine the income streams, combine the cost sources, compare the months in both, build a report for 32 clubs, and show the organiser beside the whole competition. In the last one, payments from the league to its clubs cancel out for the competition as a whole.

The lesson and database are free to use. Clubs, people and amounts are fictional.
