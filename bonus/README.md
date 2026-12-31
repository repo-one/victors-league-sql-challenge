# Extra Time · The empty-seat audit

**Six optional SQL challenges** · Victors League · PostgreSQL 16 or later

“Every empty seat is a ticket we could have sold.” The commercial director wants to use that claim to set next season’s target. You have the ticket records and the turnstile counts. How much of the claim holds up?

Your job is to explain the gaps in the crowd and recommend **five matches at five different hosts** for a sales trial. Start with a blank SQL editor connected to `victors_league`. The [usual course installation](../documentation/installation_guide.md) is enough. All six tasks are read-only and work before or after Day 21.

## Your evidence

| Source | One row represents | What to look for |
| --- | --- | --- |
| `vl.ticket_sale` | A ticket category at one match | Allocation, sales, refunds, complimentary tickets and the price in GBP |
| `vl.v_match_attendance` | A completed match | Stage, host, stadium capacity, usable capacity and turnstile count |
| `vl.attendance` | A verified gate count for a match | No-shows across all categories combined |
| `vl.fixture` | A fixture | Home and away club IDs for pairing return matches |

Join on `fixture_id`. A refunded ticket returns to stock. A complimentary ticket takes up a place. A no-show had a valid ticket but never came through the gate.

Try each question first. Reveal the hint if you get stuck, then check your result against the installed season. The [runnable answer key](../reports/extra_time_solutions.sql) has one independent query per letter.

## A · Count the tickets

Before joining sales to attendance, find out how many times you would repeat a gate count if you joined the raw tables. Work out the allocation and valid tickets per fixture. Return one line with the number of sales rows, number of fixtures, smallest and largest category counts per fixture, total allocation and total valid tickets.

<details>
<summary>Hint</summary>

Group sales by fixture first. Count the rows inside each group, then count the groups. Valid tickets are paid sales less refunds plus complimentary tickets.

</details>

<details>
<summary>Check your result</summary>

500 sales rows cover **125 fixtures**. The smallest and largest category counts are both 4. A direct join would count each crowd 4 times. There are 5,843,650 places in the allocation and **5,099,765 valid tickets**.

</details>

## B · Explain every empty seat

Include the neutral final. For each fixture, subtract the turnstile count from nominal capacity. Account for those empty seats in three buckets.

| Bucket | Definition |
| --- | --- |
| Held back | Nominal capacity above usable capacity |
| Unissued | Allocated places left after counting valid tickets |
| No-shows | Recorded ticket holders who stayed away |

Flag a match once if the allocation is missing, differs from usable capacity, or the three buckets fail to explain the empty seats. Report fixture count, empty seats, all three buckets and flagged matches by stage code in alphabetical order, then add a season total.

<details>
<summary>Hint</summary>

Start with the gate records. Left join your ticket totals from A so a missing allocation stays visible. Try `is distinct from` for a comparison that handles nulls, `count(*) filter (where ...)` to count exceptions, and `rollup` for the total. Test each match before summing so two errors cannot cancel out.

</details>

<details>
<summary>Check your result</summary>

| Stage | Matches | Empty | Held back | Unissued | No-shows | Flagged |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| FINAL | 1 | 6,793 | 4,000 | 1,671 | 1,122 | 0 |
| GROUP | 96 | 850,270 | 159,900 | 591,161 | 99,209 | 0 |
| QF | 8 | 65,430 | 12,500 | 43,036 | 9,894 | 0 |
| R16 | 16 | 136,805 | 32,350 | 85,571 | 18,884 | 0 |
| SF | 4 | 39,487 | 11,600 | 22,446 | 5,441 | 0 |
| ALL | 125 | 1,098,785 | 220,350 | 743,885 | 134,550 | 0 |

All 125 matches reconcile. Of the 1,098,785 empty places, 220,350 were held back and 134,550 already had ticket holders.

</details>

## C · Find the highest no-show rates

For group matches only (`stage_code = 'GROUP'`), find the five hosts with the highest percentage of valid ticket holders who stayed away. Show club ID, name, no-shows, valid tickets and rate. Rank by the unrounded rate, breaking ties by lower host ID. Display percentages to two decimal places.

<details>
<summary>Hint</summary>

A large crowd should carry more weight than a small one. Divide the total no-shows by total valid tickets for each host. After B reconciles, people through the gate plus no-shows gives the valid ticket count. Use `100.0` for decimal division and `nullif` to guard the denominator.

</details>

<details>
<summary>Check your result</summary>

| Host | Club ID | No-shows | Valid tickets | Rate |
| --- | ---: | ---: | ---: | ---: |
| Nerazzurri FC | 105 | 6,828 | 176,301 | 3.87% |
| Red Devils FC | 206 | 6,863 | 185,782 | 3.69% |
| Kanaryalar FC | 307 | 4,637 | 130,890 | 3.54% |
| Belasí FC | 402 | 1,621 | 46,196 | 3.51% |
| Citizens FC | 106 | 5,848 | 176,042 | 3.32% |

</details>

## D · Swap grounds

Which pair of clubs had the biggest change in occupancy when they swapped grounds in the group stage? Pair each fixture with its reverse exactly once. Put the lower fixture ID first. Occupancy is the percentage of usable places occupied.

Return both fixture IDs, both hosts, both occupancy percentages and the absolute gap in percentage points. Include the total number of pairs before limiting the result to five. Sort by the full gap descending, then the lower fixture ID ascending. Round only the displayed figures to two decimal places.

<details>
<summary>Hint</summary>

Join the group fixtures to themselves with home and away IDs reversed. One inequality removes the mirror image of each pair. Use `count(*) over ()` before the limit. Subtract the two unrounded percentages.

</details>

<details>
<summary>Check your result</summary>

There are **48 distinct pairs**. Mørkeblå FC and Hirnyky FC had the biggest gap.

| Fixture A / B | Occupancy A | Occupancy B | Gap in points |
| --- | ---: | ---: | ---: |
| 1001 / 1065 | 98.56% | 64.91% | 33.65 |
| 1006 / 1070 | 68.32% | 95.82% | 27.50 |
| 1034 / 1050 | 66.21% | 91.19% | 24.98 |
| 1015 / 1079 | 68.50% | 90.58% | 22.08 |
| 1017 / 1081 | 66.34% | 86.01% | 19.67 |

</details>

## E · Price a hypothetical trial

Suppose the clubs and organiser could have sold **10% of unissued places** at the listed unit price, without any further refunds. Use all stages. Round down to whole tickets separately for each fixture and category, then calculate the extra gross receipts in GBP. Show unissued places, extra tickets and receipts by category code in alphabetical order, followed by a grand total.

<details>
<summary>Hint</summary>

Keep the individual sales rows here. Multiply `floor(unissued * 0.10)` by that row’s price before adding anything up. A no-show already held a ticket and the attendance table cannot tell you its category.

</details>

<details>
<summary>Check your result</summary>

| Category | Unissued | Extra tickets | Extra gross |
| --- | ---: | ---: | ---: |
| corporate | 14,943 | 1,438 | £492,798.00 |
| general | 609,678 | 60,913 | £2,287,689.50 |
| hospitality | 37,355 | 3,677 | £799,795.00 |
| premium | 81,909 | 8,138 | £695,790.00 |
| ALL | 743,885 | 74,166 | £4,276,072.50 |

The 743,885 unissued places agree with B. Rounding down just once at the end would allow fractions of tickets at different grounds to form a whole ticket.

</details>

## F · Pick the five matches

The trial can cover only **five group matches**, with at most **one per host**. Use E’s assumptions. Choose the combination with the largest total extra gross receipts. If amounts tie, prefer the smaller fixture ID both within each host and across hosts.

Return the five fixture IDs, host names, extra receipts per fixture and the combined amount repeated on each line. Show the most valuable match first.

<details>
<summary>Hint</summary>

Sum across ticket categories per match. Use `row_number()` within each host to find its best match. Keep the five most valuable winners. Calculate `sum(...) over ()` in an outer query so only those five count.

</details>

<details>
<summary>Check your result</summary>

| Host | Fixture | Extra gross |
| --- | ---: | ---: |
| Blaugrana FC | 1068 | £88,028.00 |
| Nerazzurri FC | 1002 | £74,254.00 |
| Partenopei FC | 1006 | £71,458.00 |
| Citizens FC | 1043 | £65,801.50 |
| Merengues FC | 1040 | £63,392.00 |

The shortlist totals **£362,933.50**. If the total on each line is higher, check whether your window still includes the hosts outside the top five.

</details>

## Make your call

Write three sentences for the commercial director. How many empty seats were actually unissued? Which five fixtures would you use as a trial and what would they bring in under the assumption above? Name one thing the records cannot tell you.

<details>
<summary>Compare your recommendation</summary>

Of 1,098,785 empty places, **743,885** were unissued. I would use fixtures 1068, 1002, 1006, 1043 and 1040 as the trial group, worth **£362,933.50** in extra gross receipts if the assumed sales materialised. The records cannot tell us whether enough buyers would have paid the listed prices.

</details>

[Open the six SQL solutions](../reports/extra_time_solutions.sql) · [Return to the course](../README.md)
