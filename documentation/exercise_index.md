# Exercise index

The course has 105 follow-along exercises: five on each of 21 lesson-days. This page lists them all, including lessons that are not released yet. The [schedule in the README](../README.md#schedule) shows which days are out and links to them.

Each day has a lesson, `daily-challenges/day-NN.md`, and the SQL to run, `daily-challenges/day-NN.sql`. Every exercise has a standard and an overkill solution.

The level describes the work in that phase. It is not a promise about the reader: 21 days will not make anyone an expert.

Objects are in the `vl` schema unless another schema is shown. For Days 01 to 09, the first names are read by the standard solution, and any after "Overkill:" only by the overkill solution. The [data dictionary](../DATA_DICTIONARY.md) describes each object.

## Phase 1: Learn the database

### Day 01: Meet the clubs

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D01-Q01 | Show the complete club register | Beginner | `select *` and `from`, and checking the row count | `v_club_directory`. Overkill: `club` |
| D01-Q02 | Make a short contact list | Beginner | Choosing columns and renaming headings with `as` | `v_club_directory` |
| D01-Q03 | Sort the clubs from A to Z | Beginner | `order by`, and how accents sort | `v_club_directory` |
| D01-Q04 | Find the clubs from England | Beginner | `where` with the `=` operator | `v_club_directory` |
| D01-Q05 | Return the first ten clubs | Beginner | `limit` after a meaningful `order by` | `v_club_directory` |

### Day 02: Filter club finances

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D02-Q01 | Find clubs with revenue above £50 million | Beginner | A strict comparison and its boundary | `v_club_disclosure` |
| D02-Q02 | Find high-cost clubs that need a follow-up | Beginner | `and` with `or`, and why parentheses matter | `v_club_disclosure` |
| D02-Q03 | Find clubs inside a revenue band | Beginner | `between` includes both ends | `v_club_disclosure` |
| D02-Q04 | Shortlist clubs from selected countries | Beginner | `in`, combined with a money condition | `v_club_disclosure` |
| D02-Q05 | List incomplete annual disclosures | Beginner | `is null`, and NULL against zero | `v_club_disclosure` |

### Day 03: Stadiums and attendance

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D03-Q01 | Count the registered venues | Beginner | `count(*)` against `count(column)` | `stadium`. Overkill: `club` |
| D03-Q02 | Find the largest venue, including ties | Beginner | `max` in a subquery | `stadium` |
| D03-Q03 | Work out average capacity and its range | Beginner | `avg`, `min`, `max` and rounding | `stadium` |
| D03-Q04 | Add up group-stage attendance | Beginner | `sum` over a filtered set of matches | `v_match_attendance`. Overkill: `fixture` |
| D03-Q05 | Find the highest average home attendance | Beginner | A first `group by`, and what an average divides by | `v_match_attendance` |

### Day 04: Players and staff

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D04-Q01 | Show one squad on a fixed date | Beginner | An as-of date tested with `between` | `v_player_contract`, `named_date` |
| D04-Q02 | List the goalkeepers | Beginner | Filtering by a code and showing its label | `v_player_contract`, `named_date`. Overkill: `player_position` |
| D04-Q03 | Find players above a salary limit | Beginner | Comparisons that leave out NULL | `v_player_contract`, `named_date` |
| D04-Q04 | List the positions in use | Beginner | `distinct` against a full lookup table | `v_player_contract`, `named_date`. Overkill: `player_position` |
| D04-Q05 | Search staff job titles | Beginner | `ilike` patterns against an agreed code | `v_staff_contract`, `named_date` |

### Day 05: Build the first financial snapshot

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D05-Q01 | Total recognised revenue by club | Beginner | `sum` with `group by`, and a name look-up | `club`, `v_income_recognised` |
| D05-Q02 | Total operating costs by club | Beginner | Grouping with the scope shown in the result | `club`, `v_expense_recognised` |
| D05-Q03 | Average player salary by club | Beginner | How NULL changes the denominator | `v_player_contract`, `named_date` |
| D05-Q04 | Find the clubs with high total costs | Beginner | `having` against `where` | `club`, `v_expense_recognised` |
| D05-Q05 | Build the first financial snapshot | Beginner | `case` labels that test for missing data first | `v_club_directory`, `v_match_attendance`, `v_club_financial_year`. Overkill: `club_return`, `stadium`, `v_income_recognised`, `v_expense_recognised`, `club` |

## Phase 2: Work like an analyst

### Day 06: Fixtures and match results

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D06-Q01 | Show the fixture register | Intermediate | A table at its native grain, with London kick-off times | `fixture` |
| D06-Q02 | Add home and away club names | Intermediate | Two inner joins to one table, with aliases | `fixture`, `club` |
| D06-Q03 | List fixtures as of an earlier date | Intermediate | `left join`, with the date rule in `on` | `fixture`, `club`, `fixture_result`, `named_date`. Overkill: `fixture_as_of` |
| D06-Q04 | Report scores, aggregates and shootouts | Intermediate | Joining results at two levels of detail | `fixture`, `fixture_result`, `club`, `v_knockout_tie_result` |
| D06-Q05 | Count each club's completed matches | Intermediate | Counting from both sides and keeping zeros | `season_entry`, `club`, `fixture_as_of`, `named_date` |

### Day 07: Commercial revenue

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D07-Q01 | Calculate the organiser's broadcast income | Intermediate | Filtering by owner, category and period | `v_income_recognised`. Overkill: `entity`, `commercial_contract`, `v_contract_recognition`, `receipt`, `contract_instalment`, `named_date` |
| D07-Q02 | Total club sponsorship, keeping every club | Intermediate | `left join` with `coalesce` | `club`, `v_income_recognised`. Overkill: `commercial_contract`, `v_contract_recognition` |
| D07-Q03 | Compare commercial streams by club | Intermediate | Conditional aggregation: `sum` with `filter` | `club_return`, `club`, `v_income_recognised`. Overkill: `finance_category`, `v_contract_recognition`, `club_monthly_income` |
| D07-Q04 | Find the leading commercial earners | Intermediate | Reading a common table expression twice, with a stable sort | `v_income_recognised`, `club`. Overkill: `club_return`, `finance_category` |
| D07-Q05 | Show each stream as a share of the total | Intermediate | Decimal division and `nullif` | `club_return`, `club`, `v_income_recognised`. Overkill: `finance_category` |

### Day 08: Payroll and operating costs

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D08-Q01 | Calculate annual player payroll | Intermediate | Adding pay components across two joins | `player_payroll`, `player_contract`, `club` |
| D08-Q02 | Calculate annual staff payroll | Intermediate | Choosing which employees are in scope | `staff_payroll`, `staff_contract`, `club`. Overkill: `entity` |
| D08-Q03 | Compare player and staff costs | Intermediate | Adding up before joining, to avoid a fan-out | `club`, `player_payroll`, `player_contract`, `staff_payroll`, `staff_contract` |
| D08-Q04 | Find the highest employment costs | Intermediate | Combining two subtotals and showing the parts | `club`, `player_payroll`, `player_contract`, `staff_payroll`, `staff_contract`. Overkill: `v_expense_recognised` |
| D08-Q05 | Measure payroll against revenue | Intermediate | Ratios with zero or missing income | `club`, `v_expense_recognised`, `v_income_recognised`, `club_return`. Overkill: `player_payroll`, `staff_payroll`, `staff_contract`, `player_contract` |

### Day 09: Group-stage standings

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D09-Q01 | Turn results into points | Intermediate | `union all`: one match becomes two rows | `fixture`, `fixture_result`. Overkill: `v_match_side` |
| D09-Q02 | Count wins, draws and losses | Intermediate | Conditional counts that must add up | `fixture`, `fixture_result`, `club`. Overkill: `season_entry`, `v_match_side` |
| D09-Q03 | Calculate goals and goal difference | Intermediate | Turning away scores the right way round | `fixture`, `fixture_result`, `club`. Overkill: `v_match_side`, `season_entry` |
| D09-Q04 | Rank the clubs in each group | Intermediate | Window functions: `rank` against `row_number` | `fixture`, `fixture_result`, `season_entry`, `club`. Overkill: `v_match_side`, `v_group_standing` |
| D09-Q05 | List the 16 qualifiers | Intermediate | Filtering a ranked result and comparing two lists | `fixture`, `fixture_result`, `season_entry`, `club`. Overkill: `v_match_side`, `knockout_tie` |

### Day 10: Financial and sporting performance

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D10-Q01 | Rank clubs by revenue | Intermediate | `rank` with a tie | `v_income_recognised` |
| D10-Q02 | Rank clubs by operating costs | Intermediate | `rank` against `dense_rank` | `v_expense_recognised` |
| D10-Q03 | Compare positions across years | Intermediate | `lag` and `lead` | `v_income_recognised`, `club_return` |
| D10-Q04 | Calculate comparable revenue growth | Intermediate | Safe division with a missing or zero base | `v_income_recognised`, `finance_category` |
| D10-Q05 | Build the performance overview | Intermediate | Joining summaries that share one row per club | `v_group_standing`, `v_income_recognised`, `v_expense_recognised`, `v_match_attendance` |

## Phase 3: Analyse the whole competition

### Day 11: Broadcasting distributions

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D11-Q01 | Inspect the broadcast agreements | Advanced | Joining an agreement to its parties | `commercial_contract`, `business_partner`, `entity` |
| D11-Q02 | Total broadcast income by agreement | Advanced | Avoiding repeated amounts from a one-to-many join | `v_contract_recognition`, `receipt` |
| D11-Q03 | Separate late payments from those not yet due | Advanced | Comparing a schedule with cash at a cut-off | `contract_instalment`, `receipt` |
| D11-Q04 | Share out the broadcast distribution | Advanced | Proportional sharing and leftover pennies | `broadcast_policy`, `v_group_standing`, `internal_transfer` |
| D11-Q05 | Reconcile contracted, due, recognised and received | Advanced | One common table expression per measure | `commercial_contract`, `contract_instalment`, `v_contract_recognition`, `receipt` |

### Day 12: Sponsorship timing

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D12-Q01 | List active sponsors on a date | Advanced | Inclusive date ranges | `commercial_contract`, `business_partner` |
| D12-Q02 | Separate expired and future agreements | Advanced | `case` on dates | `commercial_contract` |
| D12-Q03 | Show sponsorship income by month | Advanced | Grouping by month and reconciling to the year | `v_income_recognised` |
| D12-Q04 | Find the highest-value sponsors | Advanced | Choosing one definition of value | `commercial_contract`, `business_partner` |
| D12-Q05 | Estimate next quarter's sponsorship | Advanced | Projecting from signed schedules | `contract_instalment`, `v_contract_recognition` |

### Day 13: Matchday contribution

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D13-Q01 | Calculate match ticket receipts | Advanced | Gross, refunds and net from one table | `ticket_sale`, `fixture` |
| D13-Q02 | Summarise the costs of each match | Advanced | Matching cost owner to ticket owner | `expense`, `fixture` |
| D13-Q03 | Calculate matchday contribution | Advanced | Aggregating both sides before the join | `ticket_sale`, `expense` |
| D13-Q04 | Rank the stadiums | Advanced | Total against average per match | `ticket_sale`, `expense`, `stadium` |
| D13-Q05 | Compare full grounds with profitable ones | Advanced | Reading two measures side by side | `ticket_sale`, `expense`, `stadium`, `attendance` |

### Day 14: Payroll detail and windows

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D14-Q01 | Show payroll detail beside the club total | Advanced | `sum` as a window function | `player_payroll`, `player_contract` |
| D14-Q02 | Break down staff costs by month | Advanced | Separating recurring pay from one-off items | `staff_payroll`, `staff_contract` |
| D14-Q03 | Rank the best-paid players in each club | Advanced | Ranking inside a partition | `v_player_contract` |
| D14-Q04 | Compare salaries with the position average | Advanced | `avg` as a window function | `v_player_contract` |
| D14-Q05 | Track employment costs against income | Advanced | Monthly comparison across all periods | `player_payroll`, `staff_payroll`, `v_income_recognised`, `reporting_period` |

### Day 15: Consolidated reporting

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D15-Q01 | Combine the income streams | Advanced | `union all` against `union` | `commercial_contract`, `club_monthly_income`, `ticket_sale` |
| D15-Q02 | Combine the cost sources | Advanced | `union all` without posting a cost twice | `expense`, `player_payroll`, `staff_payroll`, `fixture_official` |
| D15-Q03 | Compare the months in income and costs | Advanced | `intersect` and `except` | `v_income_recognised`, `v_expense_recognised` |
| D15-Q04 | Build the consolidated club report | Advanced | Labelling activity, zero and unknown | `v_income_recognised`, `v_expense_recognised`, `club_return` |
| D15-Q05 | Build the organiser's income and cost report | Advanced | Removing internal transfers on consolidation | `v_finance_movement` |

### Day 16: Trends and a simple forecast

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D16-Q01 | Show the monthly revenue trend | Advanced | A date spine that keeps empty months | `reporting_period`, `v_income_recognised` |
| D16-Q02 | Show the monthly cost trend | Advanced | The same spine on the same basis | `reporting_period`, `v_expense_recognised` |
| D16-Q03 | Calculate cumulative revenue | Advanced | A running total with an explicit window frame | `reporting_period`, `v_income_recognised` |
| D16-Q04 | Calculate a rolling cost average | Advanced | A three-month window frame | `reporting_period`, `v_expense_recognised` |
| D16-Q05 | Deliver the financial pack and a forecast | Advanced | A forecast fixed before the actual is read | `reporting_period`, `v_income_recognised` |

## Phase 4: Performance, controls and settlement

### Day 17: Query performance

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D17-Q01 | Read a query plan | Expert | `explain` | `v_finance_movement` |
| D17-Q02 | Compare estimated and actual rows | Expert | `explain (analyze, buffers)` | `v_finance_movement` |
| D17-Q03 | Add an index in a disposable schema | Expert | `create index` and how to remove it | `vl_lab.ticket_scan` |
| D17-Q04 | Compare plans before and after the index | Expert | Same rows, different plan | `vl_lab.ticket_scan` |
| D17-Q05 | Write a performance diagnosis | Expert | Selectivity, and when a full scan is right | `vl_lab.ticket_scan` |

### Day 18: Financial controls

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D18-Q01 | Find repeated cost records | Expert | Grouping by a business key | `vl_staging.expense_import` |
| D18-Q02 | Find costs with an unknown club | Expert | Anti-join, and a refused insert | `vl_staging.expense_import`, `club`, `expense` |
| D18-Q03 | Classify unmatched receipts | Expert | Optional gaps against invalid references | `vl_staging.receipt_import`, `receipt`, `commercial_contract` |
| D18-Q04 | Reconcile a file with its control total | Expert | Tracing a difference to rows | `vl_staging.expense_import`, `vl_staging.import_control` |
| D18-Q05 | Prove that a rollback protects the data | Expert | `begin`, a refused change and `rollback` | `expense` |

### Day 19: Calculate entitlements

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D19-Q01 | Calculate the participation awards | Expert | Joining entries to a rule | `season_entry`, `prize_rule` |
| D19-Q02 | Calculate the win and draw awards | Expert | Pricing each match result | `fixture_result`, `prize_rule` |
| D19-Q03 | Calculate the stage awards | Expert | One award for two legs | `fixture`, `v_group_standing`, `prize_rule` |
| D19-Q04 | Calculate the finalist awards | Expert | Two awards that exclude each other | `v_knockout_tie_result`, `prize_rule` |
| D19-Q05 | Assemble every club's entitlement | Expert | Reconciling components, adjustments and pool | `season_entry`, `fixture_result`, `v_group_standing`, `v_knockout_tie_result`, `prize_rule`, `prize_adjustment`, `prize_pool` |

### Day 20: Prepare the payments

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D20-Q01 | Prepare the payment schedule | Expert | A read-only schedule checked against its source | `v_club_entitlement`, `prize_pool` |
| D20-Q02 | Find outstanding and partial payments | Expert | Balances at a cut-off | `vl_practice.obligation`, `vl_practice.payment` |
| D20-Q03 | Test the payment controls | Expert | Refusals raised by a function | `propose_settlement`, `approve_settlement`, `settle_batch`, `pay_obligation` |
| D20-Q04 | Make the practice payments | Expert | A write inside a transaction, then rolled back | `settlement_batch`, `settlement_obligation`, `settlement_payment` |
| D20-Q05 | Reconcile proposed, approved and paid | Expert | Control totals inside a transaction | `settlement_batch`, `settlement_obligation`, `settlement_payment`, `prize_pool` |

### Day 21: Settle the season

| ID | Follow-along exercise | Level | Main SQL idea | Objects used |
| --- | --- | --- | --- | --- |
| D21-Q01 | Classify all 32 clubs | Expert | Placement bands and an independent check | `v_group_standing`, `v_knockout_tie_result`, `v_final_classification` |
| D21-Q02 | Identify the champion and runner-up | Expert | Reading a final that may go to a shootout | `fixture_result`, `v_knockout_tie_result` |
| D21-Q03 | Verify the final entitlements | Expert | Comparing a frozen batch with a fresh calculation | `v_club_entitlement`, `v_entitlement_component`, `prize_adjustment` |
| D21-Q04 | Settle the season | Expert | A controlled function, a retry and a refusal | `settle_batch`, `settlement_payment` |
| D21-Q05 | Deliver the settlement report and dashboard | Expert | Reconciling the whole model | `v_club_settlement`, `v_competition_dashboard`, `v_cash_movement` |
