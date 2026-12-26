# Data dictionary

This page describes every table, view and function that the install scripts create. The table details come from `database/02_create_tables.sql`, `03_constraints.sql` and `04_indexes.sql`. If this page and those files ever disagree, the files are right.

See also the [relationship diagrams](documentation/entity_relationships.md), the [financial model](FINANCIAL_MODEL.md) and the [competition rules](COMPETITION_RULES.md).

## How to read it

| Term | Meaning |
| --- | --- |
| Units | Money is GBP, stored as `numeric(14,2)`. Unit prices are `numeric(10,2)`. Capacity, attendance and tickets are counts. |
| Sign | Source amounts are positive; the category says whether they are income or cost. `prize_adjustment.amount` is signed, and `settlement_obligation.adjustment_amount` copies that sign. Columns named `signed_amount` in views show costs and payments as negative. |
| Dates | Local London business dates. An end date is the last day covered. |
| Source | A recorded or seeded fact. |
| Derived | Calculated from source rows when you query it. A derived view stores nothing. |
| Posted | Calculated once, by `08_derived_postings.sql`, and then stored. |
| First used | The first exercise to use the object. "Through" means the exercise reads a view that reads it. "Overkill" means that only the overkill solution names it there. |

A primary key that is a plain number identifies a row but means nothing outside this database, except where the description says how it is built. The natural key is usually listed under "Also unique".

NULL never means zero here. The "NULL means" column says what it stands for.

## Names without a schema

Everything is in the `vl` schema unless the name shows another one. In a query, write the schema, for example `vl.club`.

The Day 17 script also creates `vl_lab.ticket_scan`, a disposable table, and drops it at the end. It is not part of the install.

## Tables

### Reference data and calendar

#### `country`

Reference list of countries and their invented associations.

- **One row is:** a country, including nationalities with no participating club.
- **Primary key:** `country_id`
- **Also unique:** `country_code`; `country_name`
- **Kind:** Source.
- **First used:** D01-Q01, through `v_club_directory`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `country_id` | `smallint` | Not allowed | Country. |
| `country_code` | `char(3)` | Not allowed | Three-letter code, upper case. |
| `country_name` | `text` | Not allowed | Name of the country. |
| `association_name` | `text` | Not allowed | Invented association name. |

#### `season`

Defines the season and its settlement date.

- **One row is:** a Victors League season.
- **Primary key:** `season_id`
- **Also unique:** `season_code`
- **Dates:** Local calendar dates.
- **Kind:** Source.
- **First used:** D09-Q04 (Overkill), through `v_group_standing`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `season_id` | `smallint` | Not allowed | Season. |
| `season_code` | `text` | Not allowed | Season label, such as `2026`. |
| `start_date` | `date` | Not allowed | First day of the season. |
| `end_date` | `date` | Not allowed | Date of the final. |
| `settlement_date` | `date` | Not allowed | Fixed date of the final settlement scenario. Never use current_date in its place. |

#### `reporting_period`

The date spine for monthly reports.

- **One row is:** a calendar month, January 2025 to March 2027.
- **Primary key:** `period_id`
- **Also unique:** `period_start`; `period_end`; `close_date`
- **Dates:** `close_date` is when the books closed. It is the month end, except December 2026, which closed early on 28 December.
- **Kind:** Source.
- **First used:** D05-Q01, through `v_income_recognised`; named directly in D10-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `period_id` | `integer` | Not allowed | Readable key yyyymm, for example 202612. |
| `financial_year` | `smallint` | Not allowed | Calendar year. |
| `period_start` | `date` | Not allowed | First day of the month. |
| `period_end` | `date` | Not allowed | Last day of the month. |
| `close_date` | `date` | Not allowed | Date the books closed. Month end, except December 2026 which closed early on 28 December for settlement. |
| `period_status` | `text` | Not allowed | closed = actuals loaded; future = schedule only, never recognised. |

#### `named_date`

Fixed as-of dates, so results never depend on the computer clock.

- **One row is:** a named date.
- **Primary key:** `date_code`
- **Dates:** `as_of_date` is inclusive.
- **Kind:** Source.
- **First used:** D04-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `date_code` | `text` | Not allowed | Code used in lessons, such as `NOV_CLOSE`. |
| `as_of_date` | `date` | Not allowed | The date itself. |
| `description` | `text` | Not allowed | Plain-language description. |

#### `entity`

Everyone who can own money.

- **One row is:** an owner: the organiser (1) or a club.
- **Primary key:** `entity_id`
- **Also unique:** `entity_name`
- **Kind:** Source.
- **First used:** D04-Q05, through `v_staff_contract`; named directly in D07-Q01 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `entity_id` | `integer` | Not allowed | Owner number. A club's is the same as its `club_id`. |
| `entity_type` | `text` | Not allowed | `organiser` or `club`. |
| `entity_name` | `text` | Not allowed | Name of the organiser or club. |

#### `stadium`

The clubs' home venues, one of which also stages the neutral final.

- **One row is:** a club venue (32).
- **Primary key:** `stadium_id`
- **Also unique:** `stadium_name`
- **Foreign keys:** `country_id` → `country` (`country_id`)
- **Kind:** Source.
- **First used:** D01-Q01, through `v_club_directory`; named directly in D03-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `stadium_id` | `integer` | Not allowed | Venue. Its number matches the club whose home it is. |
| `stadium_name` | `text` | Not allowed | Invented venue name. |
| `city` | `text` | Not allowed | City. |
| `country_id` | `smallint` | Not allowed | Country. |
| `nominal_capacity` | `integer` | Not allowed | Seats in the ground. |
| `opened_year` | `smallint` | Year not recorded | NULL means the year is not recorded. Used to contrast count(*) with count(column). |
| `match_operating_cost` | `numeric(14,2)` | Not allowed | Planning assumption in GBP per match. Not a posted cost; posted costs are in expense. |
| `security_cost_per_1000` | `numeric(14,2)` | Not allowed | Planning assumption in GBP per 1,000 usable seats. Not a posted cost. |
| `annual_maintenance_cost` | `numeric(14,2)` | Not allowed | Planning assumption in GBP per year. Not a posted cost. |

#### `club`

Identity of each participating club.

- **One row is:** a participating club (32).
- **Primary key:** `club_id`
- **Also unique:** `club_code`; `short_name`; `home_stadium_id`; `contact_email`; `lower(regexp_replace(club_name, '\s+', ' ', 'g'))`
- **Foreign keys:** `club_id` → `entity` (`entity_id`); `country_id` → `country` (`country_id`); `home_stadium_id` → `stadium` (`stadium_id`)
- **Kind:** Source.
- **First used:** D01-Q01, through `v_club_directory` and named directly (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `club_code` | `text` | Not allowed | Pot and slot, for example P1-01. |
| `club_name` | `text` | Not allowed | Full fictional name. |
| `short_name` | `text` | Not allowed | Name without the suffix. |
| `country_id` | `smallint` | Not allowed | Country. |
| `city` | `text` | Not allowed | City. |
| `founded_year` | `smallint` | Not allowed | Fictional founding year. |
| `home_stadium_id` | `integer` | Not allowed | The club's own ground. |
| `contact_email` | `text` | Not allowed | Fictional address on the reserved .example domain. Cannot receive mail. |

#### `business_partner`

Invented outside companies that pay or supply an entity.

- **One row is:** a company.
- **Primary key:** `partner_id`
- **Also unique:** `partner_name`
- **Kind:** Source.
- **First used:** D11-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `partner_id` | `integer` | Not allowed | Outside company. |
| `partner_name` | `text` | Not allowed | Invented company name. |
| `partner_type` | `text` | Not allowed | `broadcaster`, `sponsor`, `licensee` or `supplier`. |

#### `finance_category`

The list of income and cost categories, and the one table allowed to supply each.

- **One row is:** a category.
- **Primary key:** `category_code`
- **Also unique:** `category_name`
- **Kind:** Source.
- **First used:** D07-Q03 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `category_code` | `text` | Not allowed | Income or cost category. |
| `category_name` | `text` | Not allowed | Display name. |
| `direction` | `text` | Not allowed | `income` or `expense`. |
| `category_group` | `text` | Not allowed | Wider grouping, such as `matchday` or `overhead`. |
| `is_commercial` | `boolean` | Not allowed | Marks a commercial stream: title sponsorship, commercial partnerships, club sponsorship and merchandise. Day 07 adds up the two that belong to clubs. |
| `is_comparable` | `boolean` | Not allowed | Club stream that existed in both 2025 and 2026, so it belongs in like-for-like growth. |
| `source_table` | `text` | Not allowed | The single table allowed to supply this category. Protects against double counting. |

### Competition, attendance and tickets

#### `stage`

The competition stages.

- **One row is:** a stage (5).
- **Primary key:** `stage_code`
- **Also unique:** `stage_name`; `stage_order`
- **Kind:** Source.
- **First used:** D03-Q04, opened to find the stage codes; read by a query from D06-Q04, through `v_knockout_tie_result`; named directly in D19-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `stage_code` | `text` | Not allowed | `GROUP`, `R16`, `QF`, `SF` or `FINAL`. |
| `stage_name` | `text` | Not allowed | Display name. |
| `stage_order` | `smallint` | Not allowed | Order in which stages are played, 1 to 5. |
| `legs` | `smallint` | Not allowed | Meetings per pairing. Group pairs meet twice, home and away. |

#### `competition_group`

The eight groups.

- **One row is:** a group in a season.
- **Primary key:** `season_id`, `group_code`
- **Foreign keys:** `season_id` → `season` (`season_id`)
- **Kind:** Source.
- **First used:** Not named by an exercise; it supports `season_entry`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `season_id` | `smallint` | Not allowed | Season. |
| `group_code` | `char(1)` | Not allowed | Group letter, A to H. |

#### `season_entry`

A club's entry in a season, with the result of the draw.

- **One row is:** a club in a season.
- **Primary key:** `entry_id`
- **Also unique:** `season_id, club_id`; `season_id, group_code, club_id`; `season_id, group_code, pot`; `season_id, group_code, draw_order`; `season_id, seed_rank`
- **Foreign keys:** `season_id` → `season` (`season_id`); `club_id` → `club` (`club_id`); `season_id, group_code` → `competition_group` (`season_id, group_code`)
- **Kind:** Source.
- **First used:** D06-Q05.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `entry_id` | `integer` | Not allowed | Entry number. |
| `season_id` | `smallint` | Not allowed | Season. |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `group_code` | `char(1)` | Not allowed | Group letter, A to H. |
| `pot` | `smallint` | Not allowed | Draw pot, 1 to 4. |
| `seed_rank` | `smallint` | Not allowed | Seeding position, 1 to 32. |
| `draw_order` | `smallint` | Not allowed | Lot drawn before the first match, unique in the group. Sets the fixture pattern and is the last tie-breaker (1 is best). |
| `domestic_position` | `smallint` | Not allowed | Fictional finishing position in the club's domestic league. |
| `entry_status` | `text` | Not allowed | `eligible` or `withdrawn`. Only eligible entries earn the participation award. |

#### `knockout_tie`

The bracket: who meets whom, and the rule that put them there.

- **One row is:** a knockout pairing (15).
- **Primary key:** `tie_id`
- **Also unique:** `season_id, stage_code, slot_no`; `season_id, stage_code, side_1_club_id`; `season_id, stage_code, side_2_club_id`
- **Foreign keys:** `season_id` → `season` (`season_id`); `stage_code` → `stage` (`stage_code`); `season_id, side_1_club_id` → `season_entry` (`season_id, club_id`); `season_id, side_2_club_id` → `season_entry` (`season_id, club_id`)
- **Dates:** `sides_confirmed_on` is the first date both sides were known.
- **Kind:** Source; the club IDs are proved against results by a check.
- **First used:** D06-Q04, through `v_knockout_tie_result`; named directly in D09-Q05 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `tie_id` | `integer` | Not allowed | Knockout pairing. |
| `season_id` | `smallint` | Not allowed | Season. |
| `stage_code` | `text` | Not allowed | `GROUP`, `R16`, `QF`, `SF` or `FINAL`. |
| `slot_no` | `smallint` | Not allowed | Position in the bracket for that stage. |
| `side_1_source` | `text` | Not allowed | Bracket rule that fills side 1: 1A = winner of group A, 2B = runner-up of group B, R16-1 = winner of that tie. |
| `side_2_source` | `text` | Not allowed | Bracket rule that fills side 2, written like side 1. |
| `side_1_club_id` | `integer` | Not allowed | Recorded participant. An install check proves it matches the club derived from results. |
| `side_2_club_id` | `integer` | Not allowed | Recorded participant, proved in the same way as side 1. |
| `sides_confirmed_on` | `date` | Not allowed | First date both sides were known. As-of reports hide the names before it. |

#### `fixture`

The match schedule.

- **One row is:** a match (125). A two-leg tie is two rows.
- **Primary key:** `fixture_id`
- **Also unique:** `season_id, group_code, home_club_id, away_club_id where stage_code = 'GROUP'`; `tie_id, leg_no where tie_id is not null`; `home_club_id, match_date`; `away_club_id, match_date`; `stadium_id, match_date`
- **Foreign keys:** `season_id` → `season` (`season_id`); `stage_code` → `stage` (`stage_code`); `tie_id` → `knockout_tie` (`tie_id`); `stadium_id` → `stadium` (`stadium_id`); `ticket_owner_id` → `entity` (`entity_id`); `season_id, home_club_id` → `season_entry` (`season_id, club_id`); `season_id, away_club_id` → `season_entry` (`season_id, club_id`); `season_id, group_code, home_club_id` → `season_entry` (`season_id, group_code, club_id`); `season_id, group_code, away_club_id` → `season_entry` (`season_id, group_code, club_id`)
- **Dates:** `match_date` is the London date. `kickoff_at` and `completed_at` are moments in time.
- **Kind:** Source.
- **First used:** D03-Q04, through `v_match_attendance` and named directly (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `fixture_id` | `integer` | Not allowed | Match. The number shows the stage: 1001 upwards for groups, 5001 for the final. |
| `season_id` | `smallint` | Not allowed | Season. |
| `stage_code` | `text` | Not allowed | `GROUP`, `R16`, `QF`, `SF` or `FINAL`. |
| `group_code` | `char(1)` | Knockout match | Group letter, A to H. |
| `matchday` | `smallint` | Knockout match | Group matchday, 1 to 6. |
| `tie_id` | `integer` | Group match | Knockout pairing. |
| `leg_no` | `smallint` | Group match | Leg of the tie, 1 or 2. The final is 1. |
| `home_club_id` | `integer` | Not allowed | Nominal home side. At the neutral final this carries no venue or ticket ownership. |
| `away_club_id` | `integer` | Not allowed | Away side. |
| `stadium_id` | `integer` | Not allowed | Venue. Its number matches the club whose home it is. |
| `is_neutral` | `boolean` | Not allowed | True only for the final. |
| `match_date` | `date` | Not allowed | Local London date, tied to kickoff_at by a check, so beginners can filter a plain date. |
| `kickoff_at` | `timestamptz` | Not allowed | Kick-off time. |
| `usable_capacity` | `integer` | Not allowed | Seats that could be sold for this match after held-back seats. Never above the stadium's nominal capacity (checked by query). |
| `ticket_owner_id` | `integer` | Not allowed | Entity that keeps the ticket money: the home club, or the organiser for the final. |
| `fixture_status` | `text` | Not allowed | `scheduled`, `completed` or `cancelled`. |
| `completed_at` | `timestamptz` | Not completed | When the match finished. |

#### `fixture_result`

Scores of completed matches.

- **One row is:** a completed match. No row means not played.
- **Primary key:** `fixture_id`
- **Foreign keys:** `fixture_id` → `fixture` (`fixture_id`)
- **Kind:** Source.
- **First used:** D06-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `fixture_id` | `integer` | Not allowed | Match. The number shows the stage: 1001 upwards for groups, 5001 for the final. |
| `home_goals` | `smallint` | Not allowed | Goals by the home side. |
| `away_goals` | `smallint` | Not allowed | Goals by the away side. |
| `home_shootout` | `smallint` | No shootout | Penalty shootout score. NULL when there was no shootout. Never added to goals. |
| `away_shootout` | `smallint` | No shootout | Penalty shootout score of the away side. |

#### `attendance`

Verified turnstile counts.

- **One row is:** a completed match.
- **Primary key:** `fixture_id`
- **Foreign keys:** `fixture_id` → `fixture` (`fixture_id`)
- **Dates:** `verified_on` is the date the count was confirmed.
- **Kind:** Source.
- **First used:** D03-Q04, through `v_match_attendance`; named directly in D13-Q05.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `fixture_id` | `integer` | Not allowed | Match. The number shows the stage: 1001 upwards for groups, 5001 for the final. |
| `turnstile_attendance` | `integer` | Not allowed | People through the gate = sold - refunded + complimentary - no-shows. |
| `no_shows` | `integer` | Not allowed | Valid ticket holders, paid or complimentary, who did not enter. No refund is due. |
| `verified_on` | `date` | Not allowed | Date the count was verified. |

#### `ticket_category`

The four kinds of ticket.

- **One row is:** a ticket category.
- **Primary key:** `ticket_category_code`
- **Also unique:** `ticket_category_name`; `display_order`
- **Kind:** Source.
- **First used:** D13-Q01 (Overkill), as the lookup for `ticket_sale`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `ticket_category_code` | `text` | Not allowed | `general`, `premium`, `hospitality` or `corporate`. |
| `ticket_category_name` | `text` | Not allowed | Display name. |
| `display_order` | `smallint` | Not allowed | Order for display. |

#### `ticket_sale`

Ticket quantities and prices.

- **One row is:** a match and ticket category (500).
- **Primary key:** `fixture_id`, `ticket_category_code`
- **Foreign keys:** `fixture_id` → `fixture` (`fixture_id`); `ticket_category_code` → `ticket_category` (`ticket_category_code`)
- **Dates:** No date of its own. Income and cash both take the match date.
- **Kind:** Source.
- **First used:** D05-Q01, through `v_income_recognised`; named directly in D13-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `fixture_id` | `integer` | Not allowed | Match. The number shows the stage: 1001 upwards for groups, 5001 for the final. |
| `ticket_category_code` | `text` | Not allowed | `general`, `premium`, `hospitality` or `corporate`. |
| `tickets_available` | `integer` | Not allowed | Seats offered in this category. |
| `tickets_sold` | `integer` | Not allowed | Paid tickets issued before refunds. Gross receipts = tickets_sold * unit_price. |
| `tickets_refunded` | `integer` | Not allowed | Refunded at full unit price before kick-off. Net receipts = (sold - refunded) * unit_price. |
| `tickets_complimentary` | `integer` | Not allowed | Free tickets issued. They bring in no money. |
| `unit_price` | `numeric(10,2)` | Not allowed | GBP. Hospitality and corporate prices include the whole package, so there is no separate hospitality income stream. |

#### `official`

Fictional match officials.

- **One row is:** an official.
- **Primary key:** `official_id`
- **Foreign keys:** `country_id` → `country` (`country_id`)
- **Kind:** Source.
- **First used:** Not named by an exercise; it supports `fixture_official`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `official_id` | `integer` | Not allowed | Official. |
| `official_name` | `text` | Not allowed | Fictional name. |
| `country_id` | `smallint` | Not allowed | Country. |

#### `fixture_official`

Who officiated each match and the fee.

- **One row is:** a match and official role (625).
- **Primary key:** `fixture_id`, `official_role`
- **Also unique:** `fixture_id, official_id`
- **Foreign keys:** `fixture_id` → `fixture` (`fixture_id`); `official_id` → `official` (`official_id`)
- **Dates:** The cost is recognised on the match date. `paid_on` is the cash date.
- **Kind:** Source.
- **First used:** D05-Q02, through `v_expense_recognised`; named directly in D15-Q02.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `fixture_id` | `integer` | Not allowed | Match. The number shows the stage: 1001 upwards for groups, 5001 for the final. |
| `official_role` | `text` | Not allowed | `referee`, `assistant_1`, `assistant_2`, `fourth_official` or `video_official`. |
| `official_id` | `integer` | Not allowed | Official. |
| `fee_amount` | `numeric(14,2)` | Not allowed | Fee in GBP. |
| `paid_on` | `date` | Not paid | Date the cash moved. |

### People and payroll

#### `player_position`

Allowed playing positions.

- **One row is:** a position.
- **Primary key:** `position_code`
- **Also unique:** `position_name`; `display_order`
- **Kind:** Source.
- **First used:** D04-Q01, through `v_player_contract`; named directly in D04-Q02 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `position_code` | `text` | Not allowed | Position code, such as `GK`. |
| `position_name` | `text` | Not allowed | Display name. |
| `position_line` | `text` | Not allowed | `Goalkeeper`, `Defender`, `Midfielder` or `Forward`. |
| `display_order` | `smallint` | Not allowed | Order for display. |

#### `player`

Fictional players.

- **One row is:** a player.
- **Primary key:** `player_id`
- **Foreign keys:** `country_id` → `country` (`country_id`); `position_code` → `player_position` (`position_code`)
- **Kind:** Source.
- **First used:** D04-Q01, through `v_player_contract`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `player_id` | `integer` | Not allowed | Player. |
| `player_name` | `text` | Not allowed | Fictional name. |
| `country_id` | `smallint` | Not allowed | Country. |
| `date_of_birth` | `date` | Not allowed | Date of birth. |
| `position_code` | `text` | Not allowed | Position code, such as `GK`. |

#### `player_contract`

A player's spell at a club and the agreed pay.

- **One row is:** a player's spell at a club. A player who moved has more than one.
- **Primary key:** `player_contract_id`
- **Also unique:** `player_id, start_date`
- **Foreign keys:** `player_id` → `player` (`player_id`); `club_id` → `club` (`club_id`)
- **Dates:** Start and end are both inclusive.
- **Kind:** Source.
- **First used:** D04-Q01, through `v_player_contract`; named directly in D08-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `player_contract_id` | `integer` | Not allowed | Player contract. |
| `player_id` | `integer` | Not allowed | Player. |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `start_date` | `date` | Not allowed | First day covered. |
| `end_date` | `date` | Not allowed | Last day covered (inclusive). |
| `annual_base_salary` | `numeric(14,2)` | Loan player whose salary is undisclosed | Contracted GBP per year. Excludes win bonuses, one-off payments and employer costs. NULL = loan player paid by a parent club that has not disclosed the salary. |
| `contract_type` | `text` | Not allowed | `permanent` or `loan_in`. |
| `bonus_eligible` | `boolean` | Not allowed | Whether win bonuses apply. |
| `win_bonus` | `numeric(14,2)` | Not allowed | GBP for each Victors League match won on goals while under contract. Shootout wins do not count. |

#### `staff_role`

Agreed staff role codes.

- **One row is:** a role.
- **Primary key:** `role_code`
- **Also unique:** `role_name`
- **Kind:** Source.
- **First used:** D04-Q05, opened to find the role codes and read through `v_staff_contract`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `role_code` | `text` | Not allowed | Agreed role. |
| `role_name` | `text` | Not allowed | Display name. |
| `department` | `text` | Not allowed | Department the role belongs to. |

#### `staff_member`

Fictional non-playing employees.

- **One row is:** a person.
- **Primary key:** `staff_id`
- **Kind:** Source.
- **First used:** D04-Q05, through `v_staff_contract`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `staff_id` | `integer` | Not allowed | Staff member. |
| `staff_name` | `text` | Not allowed | Fictional name. |

#### `staff_contract`

A staff member's spell with an employer.

- **One row is:** a staff member's spell.
- **Primary key:** `staff_contract_id`
- **Also unique:** `staff_id, start_date`
- **Foreign keys:** `staff_id` → `staff_member` (`staff_id`); `employer_id` → `entity` (`entity_id`); `role_code` → `staff_role` (`role_code`)
- **Dates:** Start and end are both inclusive.
- **Kind:** Source.
- **First used:** D04-Q05, through `v_staff_contract`; named directly in D08-Q02.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `staff_contract_id` | `integer` | Not allowed | Staff contract. |
| `staff_id` | `integer` | Not allowed | Staff member. |
| `employer_id` | `integer` | Not allowed | Entity that employs the person: a club or the organiser. |
| `role_code` | `text` | Not allowed | Agreed role. |
| `job_title` | `text` | Title not recorded | Free text as typed. Can be NULL or inconsistent; role_code is the reliable field. |
| `start_date` | `date` | Not allowed | First day covered. |
| `end_date` | `date` | Open-ended | Last day covered (inclusive). NULL = open-ended. |
| `annual_base_salary` | `numeric(14,2)` | Not allowed | Contracted GBP per year, before bonuses, one-off payments and employer costs. |

#### `player_payroll`

Player pay for 2026.

- **One row is:** a player contract and month.
- **Primary key:** `player_payroll_id`
- **Also unique:** `player_contract_id, period_id`
- **Foreign keys:** `player_contract_id` → `player_contract` (`player_contract_id`); `period_id` → `reporting_period` (`period_id`)
- **Dates:** `period_id` decides the reporting month. `paid_on` is the cash date.
- **Kind:** Posted by file 08 from contracts and results.
- **First used:** D05-Q02, through `v_expense_recognised`; named directly in D08-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `player_payroll_id` | `integer` | Not allowed | Generated row number. |
| `player_contract_id` | `integer` | Not allowed | Player contract. |
| `period_id` | `integer` | Not allowed | Month, as yyyymm. |
| `base_pay` | `numeric(14,2)` | Not allowed | Basic pay for the month, in GBP. |
| `bonus_pay` | `numeric(14,2)` | Not allowed | Win bonuses for the month, in GBP. |
| `one_off_pay` | `numeric(14,2)` | Not allowed | One-off payment for the month, in GBP. |
| `employer_cost` | `numeric(14,2)` | Not allowed | Fictional flat 15 per cent of base + bonus + one-off, rounded to the penny per row. |
| `paid_on` | `date` | Not allowed | Date the cash moved. |

#### `staff_payroll`

Staff pay for 2026, including managers and organiser staff.

- **One row is:** a staff contract and month.
- **Primary key:** `staff_payroll_id`
- **Also unique:** `staff_contract_id, period_id`
- **Foreign keys:** `staff_contract_id` → `staff_contract` (`staff_contract_id`); `period_id` → `reporting_period` (`period_id`)
- **Dates:** `period_id` decides the reporting month. `paid_on` is the cash date.
- **Kind:** Posted by file 08 from contracts and results.
- **First used:** D05-Q02, through `v_expense_recognised`; named directly in D08-Q02.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `staff_payroll_id` | `integer` | Not allowed | Generated row number. |
| `staff_contract_id` | `integer` | Not allowed | Staff contract. |
| `period_id` | `integer` | Not allowed | Month, as yyyymm. |
| `base_pay` | `numeric(14,2)` | Not allowed | Basic pay for the month, in GBP. |
| `bonus_pay` | `numeric(14,2)` | Not allowed | Win bonuses for the month, in GBP. |
| `one_off_pay` | `numeric(14,2)` | Not allowed | Termination or similar payment. The October 2026 manager change is recorded here. |
| `employer_cost` | `numeric(14,2)` | Not allowed | Fictional flat 15 per cent of base, bonus and one-off pay, in GBP. |
| `paid_on` | `date` | Not allowed | Date the cash moved. |

### Contracts, income, costs and transfers

#### `commercial_contract`

Income agreements with outside companies.

- **One row is:** an agreement.
- **Primary key:** `contract_id`
- **Also unique:** `contract_ref`
- **Foreign keys:** `owner_id` → `entity` (`entity_id`); `partner_id` → `business_partner` (`partner_id`); `category_code` → `finance_category` (`category_code`)
- **Dates:** Start and end are both inclusive and cover whole months.
- **Kind:** Source.
- **First used:** D05-Q01, through `v_income_recognised`; named directly in D07-Q01 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `contract_id` | `integer` | Not allowed | Income agreement. |
| `contract_ref` | `text` | Not allowed | Agreement reference, such as `VL-C-0001`. |
| `owner_id` | `integer` | Not allowed | Entity that owns the income or cost. |
| `partner_id` | `integer` | Not allowed | Outside company. |
| `category_code` | `text` | Not allowed | Income or cost category. |
| `framework_ref` | `text` | Not part of a shared agreement | Shared reference when one sponsor signs with several clubs. Each club still has its own contract and value. |
| `signed_on` | `date` | Not allowed | Date signed. |
| `start_date` | `date` | Not allowed | First day covered. |
| `end_date` | `date` | Not allowed | Last day covered (inclusive), always a month end. |
| `total_value` | `numeric(14,2)` | Not allowed | GBP for the whole term, which can span several years. Not the same as this year's income. |

#### `contract_instalment`

The payment schedule of each agreement.

- **One row is:** a scheduled payment.
- **Primary key:** `instalment_id`
- **Also unique:** `invoice_ref`; `contract_id, instalment_no`
- **Foreign keys:** `contract_id` → `commercial_contract` (`contract_id`)
- **Dates:** `issued_on` is the invoice date. `due_date` is when payment is owed.
- **Kind:** Source.
- **First used:** D07-Q01 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `instalment_id` | `integer` | Not allowed | Scheduled payment. |
| `contract_id` | `integer` | Not allowed | Income agreement. |
| `instalment_no` | `smallint` | Not allowed | Instalment number, counted from 1. |
| `invoice_ref` | `text` | Not allowed | Invoice reference. |
| `issued_on` | `date` | Not yet invoiced | Invoice date. NULL = scheduled, not yet invoiced. |
| `due_date` | `date` | Not allowed | Date payment is due. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |

#### `receipt`

Money banked against agreements.

- **One row is:** an amount banked. One instalment can have several.
- **Primary key:** `receipt_id`
- **Also unique:** `receipt_ref`
- **Foreign keys:** `receiver_id` → `entity` (`entity_id`); `partner_id` → `business_partner` (`partner_id`); `instalment_id` → `contract_instalment` (`instalment_id`)
- **Dates:** `received_on` is the cash date.
- **Kind:** Source.
- **First used:** D07-Q01 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `receipt_id` | `integer` | Not allowed | Receipt. |
| `receipt_ref` | `text` | Not allowed | Receipt reference. |
| `receiver_id` | `integer` | Not allowed | Entity that received the money. |
| `partner_id` | `integer` | Not allowed | Outside company. |
| `instalment_id` | `integer` | Payment on account, not matched yet | NULL = a legitimate payment on account, not yet matched to an instalment. It is cash, not income. |
| `received_on` | `date` | Not allowed | Date banked. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |
| `receipt_note` | `text` | No note needed | Explanation. |

#### `club_monthly_income`

Club income that has no contract behind it.

- **One row is:** a club, month and income stream.
- **Primary key:** `club_id`, `period_id`, `category_code`
- **Foreign keys:** `club_id` → `club` (`club_id`); `period_id` → `reporting_period` (`period_id`); `category_code` → `finance_category` (`category_code`)
- **Dates:** Treated as earned and collected on the period's `close_date`.
- **Kind:** Source.
- **First used:** D05-Q01, through `v_income_recognised`; named directly in D07-Q03 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `period_id` | `integer` | Not allowed | Month, as yyyymm. |
| `category_code` | `text` | Not allowed | merchandise, or domestic_operations = all income from the club's activity outside the Victors League. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |

#### `club_return`

Says whether a club's monthly income return arrived. It separates zero from unknown.

- **One row is:** a club and month.
- **Primary key:** `club_id`, `period_id`
- **Foreign keys:** `club_id` → `club` (`club_id`); `period_id` → `reporting_period` (`period_id`)
- **Dates:** `submitted_on` is the date the return arrived.
- **Kind:** Source.
- **First used:** D05-Q05, through `v_club_financial_year` and named directly (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `period_id` | `integer` | Not allowed | Month, as yyyymm. |
| `return_status` | `text` | Not allowed | submitted = rows expected; nil = club confirmed zero; missing = unknown, do not treat as zero. |
| `submitted_on` | `date` | Return is missing | Date the return arrived. |

#### `club_annual_disclosure`

Annual figures as filed by each club.

- **One row is:** a club and filed year, 2024 or 2025.
- **Primary key:** `club_id`, `financial_year`
- **Foreign keys:** `club_id` → `club` (`club_id`)
- **Dates:** `filed_on` is the filing date.
- **Kind:** Source.
- **First used:** D02-Q01, through `v_club_disclosure`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `financial_year` | `smallint` | Not allowed | Calendar year. |
| `disclosed_revenue` | `numeric(14,2)` | Not disclosed (unknown) | GBP. NULL = not disclosed (unknown). 0.00 = the club reported no revenue. |
| `disclosed_operating_expenses` | `numeric(14,2)` | Not disclosed (unknown) | GBP as filed. NULL = not disclosed. No transaction detail is held for 2024 or 2025 costs. |
| `audit_status` | `text` | Not allowed | `audited`, `unaudited` or `not_filed`. |
| `filed_on` | `date` | Not filed | Date filed. |

#### `expense`

Operating costs of 2026, other than payroll, official fees and transfers.

- **One row is:** a recognised cost.
- **Primary key:** `expense_id`
- **Also unique:** `expense_ref`
- **Foreign keys:** `owner_id` → `entity` (`entity_id`); `category_code` → `finance_category` (`category_code`); `partner_id` → `business_partner` (`partner_id`); `fixture_id` → `fixture` (`fixture_id`)
- **Dates:** `expense_date` is when the cost was incurred, not paid.
- **Kind:** Source.
- **First used:** D05-Q02, through `v_expense_recognised`; named directly in D13-Q02.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `expense_id` | `integer` | Not allowed | Cost. |
| `expense_ref` | `text` | Not allowed | Cost reference. |
| `owner_id` | `integer` | Not allowed | Entity that owns the income or cost. |
| `category_code` | `text` | Not allowed | Income or cost category. |
| `partner_id` | `integer` | No supplier recorded | Supplier. |
| `fixture_id` | `integer` | Not tied to one match | NULL = not attributable to one match. Shown as UNALLOCATED in stage reports. |
| `expense_date` | `date` | Not allowed | Date the cost was incurred, which decides its period. Payment dates are in expense_payment. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |
| `description` | `text` | Not allowed | Plain-language description. |

#### `expense_payment`

Payments of costs.

- **One row is:** a payment. A cost with no row here is unpaid.
- **Primary key:** `expense_payment_id`
- **Also unique:** `payment_ref`
- **Foreign keys:** `expense_id` → `expense` (`expense_id`)
- **Dates:** `paid_on` is the cash date.
- **Kind:** Source.
- **First used:** D16-Q02 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `expense_payment_id` | `integer` | Not allowed | Payment of a cost. |
| `payment_ref` | `text` | Not allowed | Payment reference. |
| `expense_id` | `integer` | Not allowed | Cost. |
| `paid_on` | `date` | Not allowed | Date the cash moved. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |

#### `opening_cash`

Cash held at the start of the year.

- **One row is:** an entity.
- **Primary key:** `entity_id`
- **Foreign keys:** `entity_id` → `entity` (`entity_id`)
- **Dates:** Start of 1 January 2026.
- **Kind:** Source.
- **First used:** D20-Q01 (Overkill), through `v_funding_headroom`; named directly in D20-Q03 (Overkill).

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `entity_id` | `integer` | Not allowed | Owner number. A club's is the same as its `club_id`. |
| `as_of_date` | `date` | Not allowed | The date itself. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |

#### `central_budget_line`

The organiser's approved budget.

- **One row is:** a budget category in a season.
- **Primary key:** `season_id`, `category_code`
- **Foreign keys:** `season_id` → `season` (`season_id`); `category_code` → `finance_category` (`category_code`)
- **Dates:** `approved_on` is the decision date.
- **Kind:** Source.
- **First used:** D21-Q05, through `v_competition_dashboard`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `season_id` | `smallint` | Not allowed | Season. |
| `category_code` | `text` | Not allowed | Income or cost category. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |
| `approved_on` | `date` | Not allowed | Date approved. |
| `scope_note` | `text` | Not allowed | What the line covers. |

#### `funding_assumption`

Amounts used to judge what the organiser can afford.

- **One row is:** an assumption in a season.
- **Primary key:** `season_id`, `assumption_code`
- **Foreign keys:** `season_id` → `season` (`season_id`)
- **Kind:** Source.
- **First used:** D20-Q01 (Overkill), through `v_funding_headroom`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `season_id` | `smallint` | Not allowed | Season. |
| `assumption_code` | `text` | Not allowed | `liquidity_reserve`, `broadcast_distribution` or `pool_ceiling`. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |
| `description` | `text` | Not allowed | Plain-language description. |

#### `broadcast_policy`

How the central broadcast distribution is shared.

- **One row is:** a season.
- **Primary key:** `season_id`
- **Foreign keys:** `season_id` → `season` (`season_id`)
- **Dates:** Approved, recognised and paid are three separate dates.
- **Kind:** Source.
- **First used:** D11-Q04.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `season_id` | `smallint` | Not allowed | Season. |
| `pool_amount` | `numeric(14,2)` | Not allowed | Amount shared, in GBP. |
| `equal_share_pct` | `numeric(5,2)` | Not allowed | Per cent shared evenly. |
| `merit_share_pct` | `numeric(5,2)` | Not allowed | Per cent shared by group points. |
| `approved_on` | `date` | Not allowed | Date approved. |
| `recognised_on` | `date` | Not allowed | Date both sides report the amount. |
| `payment_date` | `date` | Not allowed | Date paid. |

#### `transfer_type`

Maps each kind of internal transfer to the category each side reports.

- **One row is:** a transfer type.
- **Primary key:** `transfer_type`
- **Foreign keys:** `income_category_code` → `finance_category` (`category_code`); `expense_category_code` → `finance_category` (`category_code`)
- **Kind:** Source.
- **First used:** D05-Q01, through `v_income_recognised`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `transfer_type` | `text` | Not allowed | `broadcast_distribution`, `prize_award` or `venue_hire`. |
| `movement_class` | `text` | Not allowed | operating_transfer counts in operating result; distribution counts only after it. Both vanish on consolidation. |
| `income_category_code` | `text` | Not allowed | Category the receiver reports. |
| `expense_category_code` | `text` | Not allowed | Category the payer reports. |

#### `internal_transfer`

Broadcast shares and final venue hire paid by the organiser to clubs.

- **One row is:** a transfer. Both sides report from the same row.
- **Primary key:** `transfer_id`
- **Also unique:** `transfer_ref`
- **Foreign keys:** `transfer_type` → `transfer_type` (`transfer_type`); `payer_id` → `entity` (`entity_id`); `receiver_id` → `entity` (`entity_id`); `fixture_id` → `fixture` (`fixture_id`)
- **Dates:** `recognised_on` decides the reporting month. `paid_on` is the cash date.
- **Kind:** Posted by file 08.
- **First used:** D05-Q01, through `v_income_recognised`; named directly in D11-Q04.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `transfer_id` | `integer` | Not allowed | Generated row number. |
| `transfer_ref` | `text` | Not allowed | Transfer reference. |
| `transfer_type` | `text` | Not allowed | `broadcast_distribution`, `prize_award` or `venue_hire`. |
| `payer_id` | `integer` | Not allowed | Entity that pays. |
| `receiver_id` | `integer` | Not allowed | Entity that received the money. |
| `fixture_id` | `integer` | Not tied to one match | Match. The number shows the stage: 1001 upwards for groups, 5001 for the final. |
| `recognised_on` | `date` | Not allowed | Date both sides report the amount. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |
| `paid_on` | `date` | Not paid | Date the cash moved. |

### Prize rules and settlement

#### `prize_ruleset`

Versions of the prize rules.

- **One row is:** a version in a season.
- **Primary key:** `ruleset_id`
- **Also unique:** `ruleset_ref`; `season_id, version_no`; `season_id where status = 'approved'`
- **Foreign keys:** `season_id` → `season` (`season_id`)
- **Dates:** `approved_on` is the decision date.
- **Kind:** Source.
- **First used:** D19-Q01, as the parent of `prize_rule`.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `ruleset_id` | `integer` | Not allowed | Prize ruleset. |
| `ruleset_ref` | `text` | Not allowed | Ruleset reference. |
| `season_id` | `smallint` | Not allowed | Season. |
| `version_no` | `smallint` | Not allowed | Version within the season. |
| `status` | `text` | Not allowed | `draft`, `approved` or `superseded`. |
| `approved_on` | `date` | Draft | Date approved. |
| `approved_by` | `text` | Draft | Role that approved it. |

#### `prize_rule`

What each result is worth.

- **One row is:** an award in a ruleset.
- **Primary key:** `ruleset_id`, `trigger_event`
- **Foreign keys:** `ruleset_id` → `prize_ruleset` (`ruleset_id`)
- **Kind:** Source.
- **First used:** D19-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `ruleset_id` | `integer` | Not allowed | Prize ruleset. |
| `trigger_event` | `text` | Not allowed | Result that earns the award, such as `group_win`. |
| `award_group` | `text` | Not allowed | Wider grouping, such as `stage`. |
| `description` | `text` | Not allowed | Plain-language description. |
| `award_basis` | `text` | Not allowed | `per_entry`, `per_match`, `per_stage` or `placement`. |
| `exclusive_group` | `text` | Stacks with every other award | Awards sharing a value here are meant never to go to the same club. This is a label: no constraint enforces it. NULL = stacks with everything. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |

#### `prize_pool`

The approved spending limit. Settlement functions lock this row first.

- **One row is:** a season.
- **Primary key:** `pool_id`
- **Also unique:** `season_id`
- **Foreign keys:** `season_id` → `season` (`season_id`)
- **Dates:** `approved_on` is the decision date.
- **Kind:** Source.
- **First used:** D19-Q05.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `pool_id` | `integer` | Not allowed | Prize pool. |
| `season_id` | `smallint` | Not allowed | Season. |
| `approved_amount` | `numeric(14,2)` | Not allowed | Approved limit in GBP. |
| `pool_status` | `text` | Not allowed | `approved` or `closed`. |
| `approved_on` | `date` | Not allowed | Date approved. |
| `approved_by` | `text` | Not allowed | Role that approved it. |

#### `prize_adjustment`

Approved, proposed or rejected changes to a club's award.

- **One row is:** a change.
- **Primary key:** `adjustment_id`
- **Also unique:** `adjustment_ref`
- **Foreign keys:** `season_id, club_id` → `season_entry` (`season_id, club_id`)
- **Dates:** `raised_on` and `authorised_on` are separate dates.
- **Kind:** Source.
- **First used:** D19-Q05.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `adjustment_id` | `integer` | Not allowed | Adjustment. |
| `adjustment_ref` | `text` | Not allowed | Adjustment reference. |
| `season_id` | `smallint` | Not allowed | Season. |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `amount` | `numeric(14,2)` | Not allowed | Signed GBP: negative reduces what the club is owed. Only approved rows count. |
| `reason` | `text` | Not allowed | Why the change was made. |
| `evidence_ref` | `text` | Not allowed | Reference of the supporting record. |
| `status` | `text` | Not allowed | `proposed`, `approved` or `rejected`. |
| `raised_on` | `date` | Not allowed | Date raised. |
| `authorised_on` | `date` | Not approved | Date authorised. |
| `authorised_by` | `text` | Not approved | Role that authorised it. |

#### `settlement_batch`

A settlement run and its state. Empty after installation.

- **One row is:** a run.
- **Primary key:** `batch_id`
- **Also unique:** `batch_ref`; `pool_id where batch_status <> 'cancelled'`
- **Foreign keys:** `pool_id` → `prize_pool` (`pool_id`); `ruleset_id` → `prize_ruleset` (`ruleset_id`)
- **Dates:** `calculation_date` and `approved_on` are business dates.
- **Kind:** Written by the settlement functions.
- **First used:** D05-Q01, through `v_income_recognised`, which it adds nothing to until a batch is approved; used directly in D20-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `batch_id` | `integer` | Not allowed | Settlement batch, a generated number. |
| `batch_ref` | `text` | Not allowed | Batch reference, such as `VL2026-FINAL`. |
| `pool_id` | `integer` | Not allowed | Prize pool. |
| `ruleset_id` | `integer` | Not allowed | Prize ruleset. |
| `calculation_date` | `date` | Not allowed | Date the entitlements were calculated for. |
| `batch_status` | `text` | Not allowed | `proposed`, `approved`, `partially_paid`, `paid` or `cancelled`. |
| `proposed_by` | `text` | Not allowed | Who proposed the batch. |
| `approved_by` | `text` | Not approved | Who approved the batch. Never the person who proposed it. |
| `approved_on` | `date` | Not approved | Date approved. |

#### `settlement_obligation`

What the organiser owes each club in a run. Empty after installation.

- **One row is:** a club in a batch.
- **Primary key:** `obligation_id`
- **Also unique:** `batch_id, club_id`
- **Foreign keys:** `batch_id` → `settlement_batch` (`batch_id`); `club_id` → `club` (`club_id`)
- **Dates:** Uses the dates on its batch.
- **Kind:** Written by the settlement functions.
- **First used:** D05-Q01, through `v_income_recognised`, which it adds nothing to until a batch is approved; used directly in D20-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `obligation_id` | `integer` | Not allowed | Obligation. |
| `batch_id` | `integer` | Not allowed | Settlement batch, a generated number. |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `gross_amount` | `numeric(14,2)` | Not allowed | Awards before adjustments, in GBP. |
| `adjustment_amount` | `numeric(14,2)` | Not allowed | Approved adjustments, signed, in GBP. |
| `net_amount` | `numeric(14,2)` | Not allowed | Amount owed to the club, in GBP. |
| `obligation_status` | `text` | Not allowed | The same states as the batch. |

#### `settlement_obligation_component`

The awards frozen into an obligation when it was proposed. Empty after installation.

- **One row is:** an award in an obligation.
- **Primary key:** `obligation_id`, `trigger_event`, `trigger_key`
- **Foreign keys:** `obligation_id` → `settlement_obligation` (`obligation_id`); `fixture_id` → `fixture` (`fixture_id`)
- **Dates:** Uses the dates on its batch.
- **Kind:** Written by the settlement functions.
- **First used:** D20-Q03, written by `propose_settlement`; named directly in D20-Q05.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `obligation_id` | `integer` | Not allowed | Obligation. |
| `trigger_event` | `text` | Not allowed | Result that earns the award, such as `group_win`. |
| `trigger_key` | `text` | Not allowed | What earned it: entry id, fixture id or stage code, as text. |
| `fixture_id` | `integer` | Award not earned by one match | Match. The number shows the stage: 1001 upwards for groups, 5001 for the final. |
| `amount` | `numeric(14,2)` | Not allowed | Award in GBP. |

#### `settlement_payment`

Simulated payments. Empty after installation.

- **One row is:** a payment to one club.
- **Primary key:** `settlement_payment_id`
- **Also unique:** `payment_ref`; `obligation_id, instalment_no`
- **Foreign keys:** `obligation_id` → `settlement_obligation` (`obligation_id`)
- **Dates:** `paid_on` is the cash date.
- **Kind:** Written by the settlement functions.
- **First used:** D20-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `settlement_payment_id` | `integer` | Not allowed | Generated row number. |
| `payment_ref` | `text` | Not allowed | Payment reference. |
| `obligation_id` | `integer` | Not allowed | Obligation. |
| `instalment_no` | `smallint` | Not allowed | Instalment number, counted from 1. |
| `paid_on` | `date` | Not allowed | Date the cash moved. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |
| `paid_by` | `text` | Not allowed | Who made the payment. |

#### `settlement_event`

Audit trail of successful settlement changes. Empty after installation.

- **One row is:** a change to a batch.
- **Primary key:** `event_id`
- **Foreign keys:** `batch_id` → `settlement_batch` (`batch_id`)
- **Dates:** `event_on` is the business date. `recorded_at` is the real clock time.
- **Kind:** Written by the settlement functions.
- **First used:** D20-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `event_id` | `bigint` | Not allowed | Generated row number. |
| `batch_id` | `integer` | Not allowed | Settlement batch, a generated number. |
| `event_type` | `text` | Not allowed | `proposed`, `approved`, `partially_paid`, `paid` or `cancelled`. |
| `event_on` | `date` | Not allowed | Business date of the change. |
| `actor` | `text` | Not allowed | Who made the change. |
| `detail` | `text` | Not allowed | Short summary of the change. |
| `recorded_at` | `timestamptz` | Not allowed | Real clock time. Leave it out of published expected results. |

### Control, staging and practice

#### `control_total`

Totals calculated in Python, without PostgreSQL, for the checks to compare.

- **One row is:** a control.
- **Primary key:** `control_name`
- **Kind:** Source, from the generator.
- **First used:** D13-Q01 (Overkill); also read by the check suite.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `control_name` | `text` | Not allowed | Name of the total. |
| `expected_value` | `numeric(18,2)` | Not allowed | Value calculated in Python. GBP for money, a plain number otherwise. |

#### `vl_staging.import_control`

What the sender of each import file said to expect.

- **One row is:** an import file.
- **Primary key:** `import_file`
- **Kind:** Source, kept outside `vl`.
- **First used:** D18-Q04.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `import_file` | `text` | Not allowed | Import file name. |
| `expected_rows` | `integer` | Not allowed | Rows the sender said to expect. |
| `expected_amount` | `numeric(14,2)` | Not allowed | GBP the sender said to expect. |

#### `vl_staging.expense_import`

Unvalidated cost lines, with deliberate faults.

- **One row is:** a line received.
- **Primary key:** `import_row_id`
- **Dates:** `expense_date` as sent.
- **Kind:** Source, kept outside `vl`.
- **First used:** D18-Q01.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `import_row_id` | `integer` | Not allowed | Line number in the staging table. |
| `import_file` | `text` | Not allowed | Import file name. |
| `supplier_ref` | `text` | Missing from the file | Supplier's own reference. |
| `club_code` | `text` | Missing from the file | Club code as sent. |
| `category_code` | `text` | Missing from the file | Category as sent. |
| `fixture_id` | `integer` | No match given | Match as sent. Not checked. |
| `expense_date` | `date` | Missing from the file | Date of the cost as sent. |
| `amount` | `numeric(14,2)` | Missing from the file | GBP. |
| `description` | `text` | Missing from the file | Plain-language description. |

#### `vl_staging.receipt_import`

Unvalidated receipt lines, with deliberate faults.

- **One row is:** a line received.
- **Primary key:** `import_row_id`
- **Dates:** `received_on` as sent.
- **Kind:** Source, kept outside `vl`.
- **First used:** D18-Q03.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `import_row_id` | `integer` | Not allowed | Line number in the staging table. |
| `import_file` | `text` | Not allowed | Import file name. |
| `receipt_ref` | `text` | Missing from the file | Receipt reference. |
| `contract_ref` | `text` | Missing from the file | Agreement reference as sent. |
| `payer_name` | `text` | Missing from the file | Payer as sent. |
| `received_on` | `date` | Missing from the file | Date banked. |
| `amount` | `numeric(14,2)` | Missing from the file | GBP. |
| `receipt_note` | `text` | Missing from the file | Explanation. |

#### `vl_practice.obligation`

Practice obligations with invented amounts.

- **One row is:** an obligation to one club.
- **Primary key:** `obligation_id`
- **Also unique:** `club_id`
- **Foreign keys:** `club_id` → `vl.club` (`club_id`)
- **Dates:** `approved_on` is the approval date.
- **Kind:** Source, kept outside `vl`.
- **First used:** D20-Q02.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `obligation_id` | `integer` | Not allowed | Obligation. |
| `club_id` | `integer` | Not allowed | Club. Pot times 100 plus slot, such as 101. |
| `net_amount` | `numeric(14,2)` | Not allowed | Amount owed to the club, in GBP. |
| `approved_on` | `date` | Not approved, so not payable | Date approved. |

#### `vl_practice.payment`

Practice payments, including one after the cut-off.

- **One row is:** a payment.
- **Primary key:** `payment_ref`
- **Also unique:** `obligation_id, instalment_no`
- **Foreign keys:** `obligation_id` → `vl_practice.obligation` (`obligation_id`)
- **Dates:** `paid_on` is the cash date.
- **Kind:** Source, kept outside `vl`.
- **First used:** D20-Q02.

| Column | Type | NULL means | Meaning |
| --- | --- | --- | --- |
| `payment_ref` | `text` | Not allowed | Payment reference. |
| `obligation_id` | `integer` | Not allowed | Obligation. |
| `instalment_no` | `smallint` | Not allowed | Instalment number, counted from 1. |
| `paid_on` | `date` | Not allowed | Date the cash moved. |
| `amount` | `numeric(14,2)` | Not allowed | GBP. |

## Views

All views are in `vl`.

### `v_club_directory`

One row per club (32). Combines club, country and stadium.

- **One row is:** a club (32).
- **Kind:** Source.
- **Reads from:** `club`, `country`, `stadium`.
- **NULL:** None expected.
- **First used:** D01-Q01.
- **Columns:** `club_id`, `club_code`, `club_name`, `country_name`, `city`, `founded_year`, `home_stadium`, `contact_email`

### `v_club_disclosure`

One row per club per filed year.

- **One row is:** a club and filed year.
- **Kind:** Source.
- **Reads from:** `club_annual_disclosure`, `club`, `country`.
- **NULL:** A NULL amount was not disclosed.
- **First used:** D02-Q01.
- **Columns:** `club_id`, `club_name`, `country_name`, `financial_year`, `disclosed_revenue`, `disclosed_operating_expenses`, `audit_status`

### `v_match_attendance`

One row per completed match. The neutral final has no host club.

- **One row is:** a completed match.
- **Kind:** Source.
- **Reads from:** `attendance`, `fixture`, `stadium`, `club`.
- **NULL:** NULL host: the neutral final has no host club.
- **First used:** D03-Q04.
- **Columns:** `fixture_id`, `match_date`, `stage_code`, `is_neutral`, `host_club_id`, `host_club_name`, `stadium_id`, `stadium_name`, `nominal_capacity`, `usable_capacity`, `turnstile_attendance`

### `v_player_contract`

One row per contract, not per player: filter by date to get a squad.

- **One row is:** a player contract, not a player.
- **Kind:** Source.
- **Reads from:** `player_contract`, `player`, `player_position`, `club`.
- **NULL:** NULL salary: loan player, undisclosed.
- **First used:** D04-Q01.
- **Columns:** `player_contract_id`, `player_id`, `player_name`, `date_of_birth`, `position_code`, `position_name`, `club_id`, `club_name`, `start_date`, `end_date`, `contract_type`, `annual_base_salary`

### `v_staff_contract`

One row per staff contract.

- **One row is:** a staff contract.
- **Kind:** Source.
- **Reads from:** `staff_contract`, `staff_member`, `staff_role`, `entity`.
- **NULL:** NULL `job_title`: not recorded. NULL `end_date`: open-ended.
- **First used:** D04-Q05.
- **Columns:** `staff_contract_id`, `staff_id`, `staff_name`, `employer_id`, `employer_name`, `role_code`, `role_name`, `department`, `job_title`, `start_date`, `end_date`, `annual_base_salary`

### `v_match_side`

Two rows per completed match, one for each club, with goals from that club's side.

- **One row is:** a club in a completed match, so two rows a match.
- **Kind:** Derived.
- **Reads from:** `fixture`, `fixture_result`.
- **NULL:** NULL `group_code`: knockout. NULL `tie_id`: group match. NULL shootout: none held.
- **First used:** D06-Q04, through `v_knockout_tie_result`; named directly in D09-Q01 (Overkill).
- **Columns:** `fixture_id`, `season_id`, `stage_code`, `group_code`, `tie_id`, `match_date`, `club_id`, `opponent_id`, `side`, `goals_for`, `goals_against`, `shootout_for`, `shootout_against`

### `v_group_standing`

Final group tables, one row per club (32).

- **One row is:** a club (32).
- **Kind:** Derived.
- **Reads from:** `group_standing_as_of`, `season`.
- **NULL:** None expected.
- **First used:** D09-Q04 (Overkill), after the lesson builds the same table by hand.
- **Columns:** `season_id`, `group_code`, `group_position`, `club_id`, `played`, `won`, `drawn`, `lost`, `goals_for`, `goals_against`, `goal_difference`, `points`, `draw_order`, `decided_by_lot`

### `v_knockout_tie_result`

One row per knockout tie (15) with aggregate goals, shootout and winner. Shootout goals are never in the aggregate.

- **One row is:** a knockout tie (15).
- **Kind:** Derived.
- **Reads from:** `knockout_tie`, `stage`, `v_match_side`.
- **NULL:** NULL shootout: none held. NULL winner and loser: not decided.
- **First used:** D06-Q04.
- **Columns:** `tie_id`, `season_id`, `stage_code`, `slot_no`, `side_1_club_id`, `side_2_club_id`, `legs`, `legs_played`, `side_1_goals`, `side_2_goals`, `side_1_shootout`, `side_2_shootout`, `winner_club_id`, `loser_club_id`, `decided_by_shootout`

### `v_contract_recognition`

One row per contract per month: even monthly recognition. Differences of cumulative rounding make the months of a whole term add up to the contract value exactly. A contract with months outside reporting_period has no rows for them, so its rows add up to less. Includes future months, flagged by period_status.

- **One row is:** an agreement and month.
- **Kind:** Derived.
- **Reads from:** `commercial_contract`, `reporting_period`.
- **NULL:** None expected. Months outside the calendar have no row.
- **First used:** D05-Q01, through `v_income_recognised`; named directly in D07-Q01 (Overkill).
- **Columns:** `contract_id`, `owner_id`, `partner_id`, `category_code`, `period_id`, `period_status`, `close_date`, `amount`

### `v_broadcast_allocation`

One row per club. Truncate to pence, then give leftover pennies to the largest remainders, lowest club_id first on a tie.

- **One row is:** a club.
- **Kind:** Derived.
- **Reads from:** `v_group_standing`, `broadcast_policy`.
- **NULL:** None expected.
- **First used:** D11-Q04 (Overkill). File 08 posts the shares from it, and the exercise works them out again from the policy.
- **Columns:** `season_id`, `club_id`, `points`, `equal_share_unrounded`, `merit_share_unrounded`, `allocated_amount`, `received_residual_penny`

### `v_income_recognised`

One row per recognised income event, positive GBP, with its owner and source key. Prizes appear only after a batch is approved.

- **One row is:** a recognised income event.
- **Kind:** Derived.
- **Reads from:** `v_contract_recognition`, `club_monthly_income`, `ticket_sale`, `internal_transfer`, `settlement_obligation`.
- **NULL:** NULL `fixture_id`: not tied to one match.
- **First used:** D05-Q01.
- **Columns:** `source_table`, `source_key`, `owner_id`, `category_code`, `movement_class`, `period_id`, `recognised_on`, `fixture_id`, `amount`

### `v_expense_recognised`

One row per recognised cost event, positive GBP, with its owner and source key.

- **One row is:** a recognised cost event.
- **Kind:** Derived.
- **Reads from:** `expense`, `player_payroll`, `staff_payroll`, `fixture_official`, `internal_transfer`, `settlement_obligation`.
- **NULL:** NULL `fixture_id`: not tied to one match.
- **First used:** D05-Q02.
- **Columns:** `source_table`, `source_key`, `owner_id`, `category_code`, `movement_class`, `period_id`, `recognised_on`, `fixture_id`, `amount`

### `v_finance_movement`

The common reporting surface: income positive, cost negative. Sum of external and operating_transfer = operating result; add distribution for the post-distribution result.

- **One row is:** a recognised event, income or cost.
- **Kind:** Derived.
- **Reads from:** `v_income_recognised`, `v_expense_recognised`, `fixture`.
- **NULL:** NULL `fixture_id` goes with `stage_code` `UNALLOCATED`.
- **First used:** D05-Q05, through `v_club_financial_year`; named directly in D15-Q05.
- **Columns:** `direction`, `source_table`, `source_key`, `owner_id`, `category_code`, `movement_class`, `period_id`, `recognised_on`, `fixture_id`, `stage_code`, `signed_amount`

### `v_cash_movement`

One row per cash event per entity, dated when the cash moved. Start from opening_cash and use 2026 dates only.

- **One row is:** a cash event for one entity.
- **Kind:** Derived.
- **Reads from:** `receipt`, `club_monthly_income`, `ticket_sale`, `expense_payment`, `player_payroll`, `staff_payroll`, `fixture_official`, `internal_transfer`, `settlement_payment`.
- **NULL:** None expected.
- **First used:** D20-Q01 (Overkill), through `v_funding_headroom`; named directly in D21-Q05.
- **Columns:** `source_table`, `source_key`, `owner_id`, `cash_date`, `signed_amount`

### `v_funding_headroom`

One row per season: cash the organiser can commit to prizes after unpaid costs and the reserve. Does not net off prizes already paid.

- **One row is:** a season.
- **Kind:** Derived.
- **Reads from:** `season`, `opening_cash`, `funding_assumption`, `v_cash_movement`, `v_expense_recognised`.
- **NULL:** None expected.
- **First used:** D20-Q01 (Overkill); read by the settlement functions from D20-Q03.
- **Columns:** `season_id`, `as_of_date`, `opening_cash`, `cash_in`, `cash_out_before_prizes`, `cash_before_prizes`, `unpaid_costs`, `liquidity_reserve`, `funding_headroom`

### `v_award_trigger`

One row per award earned on the pitch, before pricing. Grouping by stage stops two legs paying twice.

- **One row is:** an award earned, before pricing.
- **Kind:** Derived.
- **Reads from:** `season_entry`, `v_match_side`, `v_group_standing`, `v_knockout_tie_result`.
- **NULL:** NULL `fixture_id`: not earned by one match.
- **First used:** D19-Q01 (Overkill), through `v_entitlement_component`.
- **Columns:** `season_id`, `club_id`, `trigger_event`, `trigger_key`, `fixture_id`

### `v_entitlement_component`

One row per priced award under the approved ruleset.

- **One row is:** a priced award.
- **Kind:** Derived.
- **Reads from:** `v_award_trigger`, `prize_ruleset`, `prize_rule`.
- **NULL:** NULL `fixture_id`: not earned by one match.
- **First used:** D19-Q01 (Overkill).
- **Columns:** `season_id`, `ruleset_id`, `club_id`, `trigger_event`, `trigger_key`, `fixture_id`, `award_group`, `amount`

### `v_club_entitlement`

One row per club: gross award, approved adjustments, net. Not an approval and not a payment.

- **One row is:** a club (32).
- **Kind:** Derived.
- **Reads from:** `v_entitlement_component`, `prize_adjustment`.
- **NULL:** None expected. No approved adjustment shows as zero.
- **First used:** D19-Q05 (Overkill); read by a standard solution from D20-Q01.
- **Columns:** `season_id`, `ruleset_id`, `club_id`, `gross_amount`, `adjustment_amount`, `net_amount`

### `v_club_financial_year`

One row per club per closed year. Costs and results are NULL for 2025 because no 2025 cost rows are held. missing_months above 0 means the income is incomplete.

- **One row is:** a club and closed year.
- **Kind:** Derived.
- **Reads from:** `club`, `reporting_period`, `v_finance_movement`, `club_return`.
- **NULL:** NULL costs and results: no cost rows are held for 2025.
- **First used:** D05-Q05. It also feeds the club performance report released with Day 10.
- **Columns:** `club_id`, `club_name`, `financial_year`, `external_income`, `transfer_income`, `operating_costs`, `operating_result`, `distributions`, `post_distribution_result`, `missing_months`

### `v_matchday_contribution`

One row per completed match: the ticket owner's net receipts less that owner's costs for the match. Leaves out payroll, general overheads, officials and the visitors' travel.

- **One row is:** a completed match.
- **Kind:** Derived.
- **Reads from:** `fixture`, `ticket_sale`, `attendance`, `expense`.
- **NULL:** None expected.
- **First used:** D13-Q03 (Overkill). The standard solutions of Day 13 build the same measure by hand.
- **Columns:** `fixture_id`, `match_date`, `stage_code`, `stadium_id`, `ticket_owner_id`, `is_neutral`, `gross_receipts`, `refunds`, `net_receipts`, `match_costs`, `contribution`, `turnstile_attendance`, `usable_capacity`, `occupancy`

### `v_final_classification`

One row per club (32). Clubs sharing a placement_band finished level; display_order only fixes the print order.

- **One row is:** a club (32).
- **Kind:** Derived.
- **Reads from:** `v_group_standing`, `club`, `v_match_side`, `stage`, `v_knockout_tie_result`.
- **NULL:** None expected.
- **First used:** D21-Q01 (Overkill).
- **Columns:** `season_id`, `display_order`, `placement_band`, `classification`, `club_id`, `club_name`, `highest_stage_code`, `highest_stage`, `group_code`, `group_position`, `group_played`, `group_won`, `group_drawn`, `group_lost`, `group_goals_for`, `group_goals_against`, `group_goal_difference`, `group_points`

### `v_club_settlement`

One row per club (32): awards, adjustments, approval, payment and balance. Uses frozen amounts once a batch exists, live entitlements before that.

- **One row is:** a club (32).
- **Kind:** Derived.
- **Reads from:** `v_final_classification`, `v_entitlement_component`, `prize_adjustment`, settlement tables.
- **NULL:** NULL `batch_ref`: no batch yet. NULL `adjustment_reasons`: no approved adjustment.
- **First used:** D21-Q04.
- **Columns:** `season_id`, `display_order`, `club_id`, `club_name`, `classification`, `placement_band`, `highest_stage`, `group_won`, `group_drawn`, `group_lost`, `participation`, `group_wins`, `group_draws`, `qualification`, `stage_appearances`, `finalist`, `gross_entitlement`, `adjustments`, `adjustment_reasons`, `pending_adjustments`, `net_entitlement`, `batch_ref`, `approved_amount`, `unapproved_amount`, `amount_paid`, `outstanding`, `payment_status`

### `v_competition_dashboard`

One row per organiser measure at the settlement date. The unallocated pool is a spare limit, not money owed to clubs.

- **One row is:** an organiser measure.
- **Kind:** Derived.
- **Reads from:** `v_finance_movement`, `central_budget_line`, `v_club_settlement`, `v_funding_headroom`, `prize_pool`, `prize_ruleset`, `funding_assumption`.
- **NULL:** NULL `batch_ref`: no batch yet.
- **First used:** D21-Q05.
- **Columns:** `season_id`, `as_of_date`, `ruleset_ref`, `batch_ref`, `line_no`, `section`, `measure`, `amount`

### `v_control_total`

Each total recalculated in PostgreSQL, to compare with control_total from the Python generator.

- **One row is:** a control total.
- **Kind:** Derived.
- **Reads from:** Base tables, `v_club_entitlement`, `v_knockout_tie_result`, `v_club_financial_year`.
- **NULL:** A NULL value would mean its source rows are missing.
- **First used:** None; read by the check suite.
- **Columns:** `control_name`, `actual_value`

## Functions

| Function | What it does |
| --- | --- |
| `fixture_as_of(date)` | The fixture list as it looked at the end of a date (inclusive). Hides later scores and undecided knockout sides. Changes nothing. |
| `group_standing_as_of(date)` | Group tables at the end of a date. Every entrant appears, including clubs yet to play. |
| `assert_settlement_valid(integer)` | Raises an error if a batch no longer matches the results, the approved rules, the pool limit or the available cash. |
| `propose_settlement(text, date, text)` | Freezes every club's entitlement into a new batch. Pays nothing. The same reference again changes nothing. |
| `approve_settlement(text, date, text)` | Approves a proposed batch after checking it again. The approver must differ from the proposer. |
| `settle_batch(text, date, text)` | Pays every outstanding balance in an approved batch. Running it again pays nothing and returns already_settled. |
| `pay_obligation(text, integer, integer, numeric, date, text)` | Pays one agreed instalment to one club. Repeating the same instalment changes nothing; changing its amount is refused. |
| `cancel_settlement(text, text)` | Cancels a batch that has no payments. The event carries the batch's own date, not the computer clock. |
| `integrity_check()` | Checks counts, results, bracket, capacity, contracts, reconciliation and awards. Reads only. |
| `scenario_check()` | Checks that the planted cases the lessons rely on are really in the data. Reads only. |
| `expect_rejection(text, text, text)` | Runs a statement that should be refused. Passes only on the expected error code. The change is always undone. |
| `negative_control()` | Tries fifteen invalid changes. Every one must be refused. Leaves the data as it was. |
| `settlement_control()` | Runs a whole settlement with every refusal case, then undoes it. Skipped if a live batch exists. |

`propose_settlement`, `approve_settlement`, `settle_batch`, `pay_obligation` and `cancel_settlement` change data. Each returns `outcome`, `payee_count` and `total_amount`. `assert_settlement_valid` returns nothing: it either passes or raises an error. The check functions return `check_name`, `status` and `detail`. `fixture_as_of` is first used in D06-Q03 (Overkill), and `group_standing_as_of` in the extension to D09-Q04. See [database architecture](documentation/database_architecture.md) for how they fit together.
