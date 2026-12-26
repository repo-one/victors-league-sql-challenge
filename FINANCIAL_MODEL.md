# Financial model

This page defines who owns the money, what each measure means and how prizes are calculated and paid. Every amount is fictional and in GBP. The accounting policy is a simplified one made for this course, not professional guidance.

Amounts described as budget, target, rule or limit are set by the design. The install checks compare the main ones with the data. Results that you work out during the course are not given here. This page says which lesson or report produces them.

## Who owns each stream

The organiser and each club report separately. Every income and cost row names its owner.

| Stream | Owner | Notes |
| --- | --- | --- |
| Broadcast rights, title sponsorship, commercial partnerships, licensing | Organiser | |
| Tickets, all matches except the final | Home club | |
| Tickets, the final | Organiser | The venue is neutral |
| Hospitality and corporate packages | Same as tickets | The ticket price covers the package; there is no separate stream |
| Club sponsorship, merchandise, domestic operations | Club | Domestic operations is all income outside the Victors League |
| Security, catering, match operations and match medical cover | Home club, or the organiser for the final | Recorded against the match |
| Away travel and accommodation | Travelling club, including both finalists | Recorded against the match, but not a cost of the host |
| Match officials | Organiser, all 125 matches | |
| Payroll | The employer | Clubs and the organiser |
| Hire of the final venue, £1.5m | Organiser pays the club that owns the ground | Operating transfer |
| Broadcast distribution, £40m | Organiser pays the 32 clubs | Distribution |
| Prize awards | Organiser pays the clubs | Distribution |

## Measures

| Measure | Exact definition | Where to find it |
| --- | --- | --- |
| External income | Income with `movement_class` `external` | `v_income_recognised` |
| Operating costs | All costs except distributions, including employer costs | `v_expense_recognised` |
| Operating result | External income + operating transfers received − operating costs | `v_club_financial_year` |
| Post-distribution result | Operating result + distributions received, or − distributions paid | `v_club_financial_year` for clubs, `v_competition_dashboard` for the organiser |
| External consolidated view | Only rows with `movement_class` `external`, so both sides of each transfer drop out | `v_finance_movement` |
| Gross ticket receipts | Tickets sold × unit price | `v_matchday_contribution` |
| Net ticket receipts | (Tickets sold − tickets refunded) × unit price | `v_matchday_contribution` |
| Matchday contribution | Net ticket receipts − costs with the same owner and match | `v_matchday_contribution` |
| Occupancy | Turnstile attendance ÷ usable capacity for that match | `v_matchday_contribution` |
| Funding headroom | Cash before prizes − unpaid costs − liquidity reserve | `v_funding_headroom` |

Matchday contribution leaves out payroll, general maintenance, insurance, match officials and the visiting club's travel. The final is reported apart from the home grounds. The organiser's £1.5 million hire of the final's venue is an internal transfer, not a matchday cost, so it is left out as well.

Growth compares only the streams marked `is_comparable`: club sponsorship, merchandise and domestic operations. Tickets and distributions began in 2026, so including them would exaggerate growth.

## Recognised, due and cash

One agreement can give four different figures on the same day.

| Question | Measure | Date that matters |
| --- | --- | --- |
| What is the agreement worth? | Contracted value | Whole term |
| What should have been paid by now? | Due | `contract_instalment.due_date` |
| What has been earned by now? | Recognised | The month covered |
| What has arrived? | Received | `receipt.received_on` |

An unpaid instalment is **overdue** if its due date has arrived, and **open** if it has not.

| Item | Recognised | Cash |
| --- | --- | --- |
| Agreements | Evenly over whole months | When received |
| Tickets | Match date, net of refunds | Same date |
| Merchandise and domestic operations | The month reported | Same month |
| Operating costs | Date incurred | Date paid |
| Payroll | The month worked | 25th of the month; 23rd in December |
| Broadcast distribution | 30 November 2026 | 11 December 2026 |
| Prizes | Date the batch is approved | Date each payment is made |

**December 2026 closed early.** The books closed on 28 December so that the season could be settled. The month still holds a full month of contract income, payroll and overheads. This is an assumption of the model.

**2025 is incomplete by design.** Monthly income for 2025 is held for agreements, merchandise and domestic operations. Costs for 2025 exist only as an annual disclosure, so the database does not calculate a 2025 operating result.

## Rounding and signs

- Money is stored in exact pence. Percentages and averages keep full precision until the final step.
- **Agreements** use cumulative rounding. Month *k* of *n* is `round(total × k ÷ n, 2) − round(total × (k − 1) ÷ n, 2)`. The months always add up to the exact total.
- **Payroll** uses the same rule on annual salary over 12 months. A part month is shared out by calendar days and then rounded. Employer cost is a flat 15% of base, bonus and one-off pay, rounded on each row.
- **Broadcast shares** are 60% even and 40% in proportion to group points. Each share is cut down to whole pence. Leftover pennies go to the largest remainders, and to the lowest club ID if those tie. The shares add up to exactly £40,000,000.00.
- Source amounts are positive, and the category says whether they are income or cost. `v_finance_movement` shows income as positive and costs as negative. `prize_adjustment.amount` is the only signed amount entered at source.

## Unknown, zero and undefined

| Situation | Treatment |
| --- | --- |
| A return marked `missing`, or a NULL disclosure | Unknown. Label it and do not treat it as zero |
| A return marked `nil`, or no rows in an optional stream | Zero |
| A ratio with a zero or unknown denominator | NULL, with a label that says why |

## Central budget

| Income | £m | Operating cost | £m |
| --- | ---: | --- | ---: |
| Broadcast rights | 180.0 | Broadcast production | 38.0 |
| Title sponsorship | 45.0 | Marketing | 16.0 |
| Commercial partnerships | 25.0 | Technology and video review | 14.0 |
| Licensing | 4.0 | Event operations | 10.5 |
| Final ticketing | 6.0 | Staff wages | 9.5 |
| | | Administration | 7.0 |
| | | Insurance | 6.0 |
| | | Security | 5.0 |
| | | Travel | 4.0 |
| | | Accommodation | 3.0 |
| | | Medical services | 3.0 |
| | | Official fees | 2.5 |
| | | Final venue hire | 1.5 |
| **Total** | **260.0** | **Total** | **120.0** |

The event operations line includes catering and match operations at the final. Those costs are recorded in their own categories, so the expenses report shows them with a budget of zero.

## Funding headroom

A forecast cannot show what can be paid. Headroom uses cash.

| Step | Forecast, £m | What the settlement-day figure uses |
| --- | ---: | --- |
| Opening cash | 40.0 | `opening_cash` |
| Plus central revenue | 260.0 | Money received by 28 December, including tickets for the final |
| Less operating costs | (120.0) | Costs paid by 28 December |
| Less broadcast distribution | (40.0) | Shares paid by 28 December |
| **Cash before prizes** | **140.0** | |
| Less costs incurred but unpaid | – | Costs recognised by 28 December and not yet paid |
| Less liquidity reserve | (30.0) | The same fixed £30m |
| **Funding headroom** | **110.0** | |

The forecast assumes that all revenue is collected and all costs are paid. The settlement-day figure assumes neither, so it is the one that decides what can be paid. An install check fails if headroom does not cover the approved pool.

You use the settlement-day figure on Days 20 and 21. The report `reports/competition_dashboard.sql`, released with Day 21, shows it line by line.

Four figures are easy to confuse:

| Figure | Meaning |
| --- | --- |
| Pool ceiling, £110m | The most the forecast could support |
| Approved pool, £100m | The limit actually approved |
| Net entitlement | What the rules and approved adjustments say clubs have earned |
| Funding headroom | The cash available on the day |

## Prize rules

The approved ruleset is `VL2026-RULES-V1`.

| Award | Trigger code | Amount | Paid |
| --- | --- | ---: | --- |
| Participation | `entry` | £1,500,000 | Once per eligible club |
| Group win | `group_win` | £200,000 | Per match, to the winner |
| Group draw | `group_draw` | £50,000 | Per match, to each club |
| Group qualification | `group_qualified` | £400,000 | Once per qualifier |
| Round of 16 | `r16_appearance` | £300,000 | Once, for both legs |
| Quarter-final | `qf_appearance` | £650,000 | Once, for both legs |
| Semi-final | `sf_appearance` | £1,000,000 | Once, for both legs |
| Runner-up | `runner_up` | £2,500,000 | One club |
| Champion | `champion` | £5,000,000 | One club |

Awards stack, with one exception: a club cannot be both champion and runner-up.

### The most the rules can award

This assumes that no group match is drawn.

| Component | Calculation | £m |
| --- | --- | ---: |
| Participation | 32 × 1.5 | 48.0 |
| Group wins | 96 × 0.2 | 19.2 |
| Qualification | 16 × 0.4 | 6.4 |
| Round of 16 | 16 × 0.3 | 4.8 |
| Quarter-finals | 8 × 0.65 | 5.2 |
| Semi-finals | 4 × 1.0 | 4.0 |
| Runner-up | 1 × 2.5 | 2.5 |
| Champion | 1 × 5.0 | 5.0 |
| **Total** | | **95.1** |

A draw pays £50,000 to each club, £100,000 together. A win pays £200,000. So each drawn group match lowers the total by £100,000:

> Gross awards: £95,100,000 − £100,000 × number of drawn group matches

You count the drawn matches and work out the gross awards on Day 19.

An approved positive adjustment is added on top of this figure. The pool limit still applies to the total.

## Adjustments

| Reference | Club ID | Amount | Status |
| --- | ---: | ---: | --- |
| `ADJ-2026-001` | 305 | −£150,000.00 | Approved |
| `ADJ-2026-002` | 403 | +£50,000.00 | Approved |
| `ADJ-2026-003` | 207 | −£12,345.67 | Approved |
| `ADJ-2026-004` | 104 | −£75,000.00 | Proposed |

Only the approved adjustments change what a club is owed. D19-Q05 adds them up. A proposed adjustment is shown separately and is not deducted. A deduction larger than the club's award is refused. It is never quietly cut to zero.

## Settlement states

```mermaid
stateDiagram-v2
    [*] --> proposed
    proposed --> approved
    approved --> paid
    approved --> partially_paid
    partially_paid --> partially_paid
    partially_paid --> paid
    proposed --> cancelled
    approved --> cancelled
```

| Change | Condition |
| --- | --- |
| Start to proposed | Approved rules and pool, no matches left to play, and no other live batch. The awards are frozen into the batch |
| Proposed to approved | A different person approves. The frozen amounts still match a fresh calculation. The total is within the pool and the cash available |
| Approved to paid | Every outstanding balance is paid in one transaction |
| Approved to partially paid | An agreed instalment is paid through `pay_obligation` |
| Partially paid to paid | Nothing is left outstanding |
| Proposed or approved to cancelled | No payment has been made |

A paid batch does not change. The functions that make these changes are described in [database architecture](documentation/database_architecture.md#settlement-functions). All payments are simulated, inside the training database.

## The three accounting identities

These must hold to the penny:

1. **Entitlement.** Gross awards plus approved signed adjustments gives net entitlement.
2. **Outstanding.** Approved net entitlement minus payments gives the amount still owed.
3. **Unallocated.** The approved pool minus net entitlement gives the part of the pool that no club has earned.

Entitlement that is not yet approved has its own column, `unapproved_amount`. It is not payable, so it is not part of the outstanding amount.

Day 19 produces the entitlements, and `reports/prize_distribution.sql` is released with it. Day 21 produces the approved, paid, outstanding and unallocated amounts for the settled season.

The unallocated pool is spare limit. It is not money owed to clubs.
