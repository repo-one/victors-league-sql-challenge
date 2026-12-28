# Day 08 video · Add up first, then join

| | |
| --- | --- |
| **Main exercise** | D08-Q03, Standard solution |
| **Hook** | Why would a join multiply a wage bill? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 08 lesson](../../daily-challenges/day-08.md), exercise D08-Q03 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Why would a join multiply a wage bill? |
| 4–12 s | I want player and staff costs side by side. Join both payroll tables to the club, and every player row meets every staff row. |
| 12–23 s | So I add up each table first, inside its own brackets. That gives each club one row on each side. I learned to count rows before I trust a total. |
| 23–27 s | Thirty-two clubs, one row each, and nothing counted twice. |
| 27–30 s | Leave out staff one-off pay. Next, group standings. |

## SQL to select

In [day-08.sql](../../daily-challenges/day-08.sql), go to `D08-Q03`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
select
    club.club_id,
    club.club_name,
    player_total.player_payroll_cost,
    staff_total.staff_payroll_cost,
    round(
        100 * staff_total.staff_payroll_cost
        / (player_total.player_payroll_cost + staff_total.staff_payroll_cost),
        1
    ) as staff_share_pct
from vl.club as club
inner join (
    select
        contract.club_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
) as player_total
    on player_total.club_id = club.club_id
inner join (
    select
        contract.employer_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as staff_payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
) as staff_total
    on staff_total.employer_id = club.club_id
order by staff_share_pct desc, club.club_id;
```

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_id`, `club_name`, `player_payroll_cost`, `staff_payroll_cost`, `staff_share_pct`
- **Rows:** the first five of 32, from Partenopei FC to Mørkeblå FC, with the two costs in the first row highlighted. The table below shows the first ten.
- **Order:** `staff_share_pct` from highest to lowest, then `club_id`

The recording must show the same rows.

<!-- verified-output:D08-Q03:standard -->
| club_id | club_name | player_payroll_cost | staff_payroll_cost | staff_share_pct |
| ---: | --- | ---: | ---: | ---: |
| 304 | Partenopei FC | 19885800.00 | 8976900.00 | 31.1 |
| 408 | Owls FC | 7985600.00 | 1314450.00 | 14.1 |
| 402 | Belasí FC | 12999025.00 | 1644500.00 | 11.2 |
| 405 | Athletiker FC | 13975950.00 | 1697975.00 | 10.8 |
| 407 | Mørkeblå FC | 13547000.00 | 1535250.00 | 10.2 |
| 406 | Sang et Or FC | 16074700.00 | 1752600.00 | 9.8 |
| 404 | Kitrinomavri FC | 19405100.00 | 2011925.00 | 9.4 |
| 308 | Hirnyky FC | 21078350.00 | 2125775.00 | 9.2 |
| 401 | Sešívaní FC | 19619575.00 | 1976850.00 | 9.2 |
| 301 | Trots van Zuid FC | 26914408.33 | 2586350.00 | 8.8 |

First 10 of 32 rows.
<!-- /verified-output -->

For the 4–12 second shot, run Steps 1 and 2 of the Overkill solution before recording. Both look at Partenopei FC (304) only.

Step 1. The recording must show the same rows.

<!-- verified-output:D08-Q03:overkill-step-1 -->
| payroll_source | payroll_rows | payroll_cost |
| --- | ---: | ---: |
| player | 300 | 19885800.00 |
| staff | 169 | 8976900.00 |

2 rows.
<!-- /verified-output -->

Step 2. The recording must show the same rows.

<!-- verified-output:D08-Q03:overkill-step-2 -->
| rows_after_raw_join | different_player_rows | different_staff_rows | inflated_player_cost | inflated_staff_cost |
| ---: | ---: | ---: | ---: | ---: |
| 50700 | 300 | 169 | 3360700200.00 | 2693070000.00 |

1 row.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 08" and the hook. |
| 4–12 s | The Step 1 grid with its two row counts, then the Step 2 grid. Highlight 300 and 169, then `rows_after_raw_join` at 50,700. |
| 12–23 s | The SQL editor, cropped to one bracket at a time. Zoom in on the first `group by contract.club_id`, then `as player_total`, then `as staff_total`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to the club name and the two costs. Highlight the first row, Partenopei FC, then the row count of 32. |
| 27–30 s | Highlight `+ payroll.one_off_pay` in the staff bracket, then show the end card: "Day 09: Group-stage standings". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson. The query is long, so scroll once and do not shrink the text to fit.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | One join. A much bigger wage bill. |
| 4–12 s | Player rows × staff rows |
| 12–16 s | Add up players: one row per club |
| 16–20 s | Add up staff: one row per employer |
| 20–23 s | Then join the totals |
| 23–27 s | 32 clubs, 32 rows |
| 27–30 s | Your turn: take one-off pay out of the staff total |

## Public caption (optional)

Day 08 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about pay. The lesson has five follow-along exercises: total the player payroll, total the staff payroll, compare the two, find the five highest employment costs, and measure pay against revenue. The last one also decides what to say when the revenue is zero or not fully known.

The lesson and database are free to use. Clubs, people and amounts are fictional.
