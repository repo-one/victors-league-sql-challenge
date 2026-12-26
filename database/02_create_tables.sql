-- =====================================================================
-- Victors League - The Business of Football
-- File 02: create the tables
--
-- Tables, primary keys and not-null rules. Other rules are in file 03.
--
-- Conventions
--   * money is numeric(14,2) in GBP, stored as a positive amount; the
--     table or category says whether it is income or cost
--   * the only signed source amount is prize_adjustment.amount
--   * club_id = pot * 100 + slot, so P1-01 is 101 and P4-08 is 408
--   * a club has the same number as club_id and entity_id; the
--     organiser is entity 1
--   * dates are local Europe/London business dates
-- =====================================================================

begin;

set local search_path = vl;

-- ------------------------------------------------------------------
-- 1. Reference data and calendar
-- ------------------------------------------------------------------

create table country (
    country_id        smallint primary key,
    country_code      char(3)  not null,
    country_name      text     not null,
    association_name  text     not null
);
comment on table country is 'One row per country. Includes nationalities that have no participating club.';

create table season (
    season_id        smallint primary key,
    season_code      text not null,
    start_date       date not null,
    end_date         date not null,
    settlement_date  date not null
);
comment on table season is 'One row per Victors League season. 2026 is the first season.';
comment on column season.settlement_date is 'Fixed date of the final settlement scenario. Never use current_date in its place.';

create table reporting_period (
    period_id       integer primary key,
    financial_year  smallint not null,
    period_start    date not null,
    period_end      date not null,
    close_date      date not null,
    period_status   text not null
);
comment on table reporting_period is 'One row per calendar month, January 2025 to March 2027. This is the date spine.';
comment on column reporting_period.period_id is 'Readable key yyyymm, for example 202612.';
comment on column reporting_period.close_date is 'Date the books closed. Month end, except December 2026 which closed early on 28 December for settlement.';
comment on column reporting_period.period_status is 'closed = actuals loaded; future = schedule only, never recognised.';

create table named_date (
    date_code    text primary key,
    as_of_date   date not null,
    description  text not null
);
comment on table named_date is 'Fixed as-of dates used by the lessons, so results never depend on the computer clock.';

create table entity (
    entity_id    integer primary key,
    entity_type  text not null,
    entity_name  text not null
);
comment on table entity is 'Whoever can own money: the organiser (1) and the 32 clubs. Every income and cost row points here.';

create table stadium (
    stadium_id                   integer primary key,
    stadium_name                 text not null,
    city                         text not null,
    country_id                   smallint not null,
    nominal_capacity             integer not null,
    opened_year                  smallint,
    match_operating_cost         numeric(14,2) not null,
    security_cost_per_1000       numeric(14,2) not null,
    annual_maintenance_cost      numeric(14,2) not null
);
comment on table stadium is 'One row per fictional club venue (32). The neutral final uses one of these, not a 33rd venue.';
comment on column stadium.opened_year is 'NULL means the year is not recorded. Used to contrast count(*) with count(column).';
comment on column stadium.match_operating_cost is 'Planning assumption in GBP per match. Not a posted cost; posted costs are in expense.';
comment on column stadium.security_cost_per_1000 is 'Planning assumption in GBP per 1,000 usable seats. Not a posted cost.';
comment on column stadium.annual_maintenance_cost is 'Planning assumption in GBP per year. Not a posted cost.';

create table club (
    club_id          integer primary key,
    club_code        text not null,
    club_name        text not null,
    short_name       text not null,
    country_id       smallint not null,
    city             text not null,
    founded_year     smallint not null,
    home_stadium_id  integer not null,
    contact_email    text not null
);
comment on table club is 'One row per fictional participating club (32). Reserve names stay in the provenance register only.';
comment on column club.club_code is 'Pot and slot, for example P1-01.';
comment on column club.contact_email is 'Fictional address on the reserved .example domain. Cannot receive mail.';

create table business_partner (
    partner_id    integer primary key,
    partner_name  text not null,
    partner_type  text not null
);
comment on table business_partner is 'One row per invented external company that pays or supplies an entity.';

create table finance_category (
    category_code    text primary key,
    category_name    text not null,
    direction        text not null,
    category_group   text not null,
    is_commercial    boolean not null default false,
    is_comparable    boolean not null default false,
    source_table     text not null
);
comment on table finance_category is 'One row per income or expense category.';
comment on column finance_category.is_commercial is 'Marks a commercial stream: title sponsorship, commercial partnerships, club sponsorship and merchandise. Day 07 adds up the two that belong to clubs.';
comment on column finance_category.is_comparable is 'Club stream that existed in both 2025 and 2026, so it belongs in like-for-like growth.';
comment on column finance_category.source_table is 'The single table allowed to supply this category. Protects against double counting.';
-- ------------------------------------------------------------------
-- 2. Competition
-- ------------------------------------------------------------------

create table stage (
    stage_code   text primary key,
    stage_name   text not null,
    stage_order  smallint not null,
    legs         smallint not null
);
comment on table stage is 'One row per competition stage.';
comment on column stage.legs is 'Meetings per pairing. Group pairs meet twice, home and away.';

create table competition_group (
    season_id   smallint not null,
    group_code  char(1) not null,
    primary key (season_id, group_code)
);
comment on table competition_group is 'One row per group per season (8).';

create table season_entry (
    entry_id             integer primary key,
    season_id            smallint not null,
    club_id              integer not null,
    group_code           char(1) not null,
    pot                  smallint not null,
    seed_rank            smallint not null,
    draw_order           smallint not null,
    domestic_position    smallint not null,
    entry_status         text not null default 'eligible'
);
comment on table season_entry is 'One row per club per season. Holds the draw result.';
comment on column season_entry.draw_order is 'Lot drawn before the first match, unique in the group. Sets the fixture pattern and is the last tie-breaker (1 is best).';
comment on column season_entry.domestic_position is 'Fictional finishing position in the club''s domestic league.';

create table knockout_tie (
    tie_id              integer primary key,
    season_id           smallint not null,
    stage_code          text not null,
    slot_no             smallint not null,
    side_1_source       text not null,
    side_2_source       text not null,
    side_1_club_id      integer not null,
    side_2_club_id      integer not null,
    sides_confirmed_on  date not null
);
comment on table knockout_tie is 'One row per knockout pairing (15). Two legs, except the final.';
comment on column knockout_tie.side_1_source is 'Bracket rule that fills side 1: 1A = winner of group A, 2B = runner-up of group B, R16-1 = winner of that tie.';
comment on column knockout_tie.side_1_club_id is 'Recorded participant. An install check proves it matches the club derived from results.';
comment on column knockout_tie.sides_confirmed_on is 'First date both sides were known. As-of reports hide the names before it.';

create table fixture (
    fixture_id       integer primary key,
    season_id        smallint not null,
    stage_code       text not null,
    group_code       char(1),
    matchday         smallint,
    tie_id           integer,
    leg_no           smallint,
    home_club_id     integer not null,
    away_club_id     integer not null,
    stadium_id       integer not null,
    is_neutral       boolean not null default false,
    match_date       date not null,
    kickoff_at       timestamptz not null,
    usable_capacity  integer not null,
    ticket_owner_id  integer not null,
    fixture_status   text not null,
    completed_at     timestamptz
);
comment on table fixture is 'One row per match (125). A two-leg tie is two rows.';
comment on column fixture.home_club_id is 'Nominal home side. At the neutral final this carries no venue or ticket ownership.';
comment on column fixture.ticket_owner_id is 'Entity that keeps the ticket money: the home club, or the organiser for the final.';
comment on column fixture.usable_capacity is 'Seats that could be sold for this match after held-back seats. Never above the stadium''s nominal capacity (checked by query).';
comment on column fixture.match_date is 'Local London date, tied to kickoff_at by a check, so beginners can filter a plain date.';

create table fixture_result (
    fixture_id      integer primary key,
    home_goals      smallint not null,
    away_goals      smallint not null,
    home_shootout   smallint,
    away_shootout   smallint
);
comment on table fixture_result is 'One row per completed match. A fixture with no row here has not been played.';
comment on column fixture_result.home_shootout is 'Penalty shootout score. NULL when there was no shootout. Never added to goals.';

create table attendance (
    fixture_id            integer primary key,
    turnstile_attendance  integer not null,
    no_shows              integer not null,
    verified_on           date not null
);
comment on table attendance is 'One verified snapshot per completed match.';
comment on column attendance.turnstile_attendance is 'People through the gate = sold - refunded + complimentary - no-shows.';
comment on column attendance.no_shows is 'Valid ticket holders, paid or complimentary, who did not enter. No refund is due.';

create table ticket_category (
    ticket_category_code  text primary key,
    ticket_category_name  text not null,
    display_order         smallint not null
);
comment on table ticket_category is 'General admission, premium, hospitality and corporate.';

create table ticket_sale (
    fixture_id            integer not null,
    ticket_category_code  text not null,
    tickets_available     integer not null,
    tickets_sold          integer not null,
    tickets_refunded      integer not null default 0,
    tickets_complimentary integer not null default 0,
    unit_price            numeric(10,2) not null,
    primary key (fixture_id, ticket_category_code)
);
comment on table ticket_sale is 'One row per match and ticket category (500).';
comment on column ticket_sale.tickets_sold is 'Paid tickets issued before refunds. Gross receipts = tickets_sold * unit_price.';
comment on column ticket_sale.tickets_refunded is 'Refunded at full unit price before kick-off. Net receipts = (sold - refunded) * unit_price.';
comment on column ticket_sale.unit_price is 'GBP. Hospitality and corporate prices include the whole package, so there is no separate hospitality income stream.';

create table official (
    official_id    integer primary key,
    official_name  text not null,
    country_id     smallint not null
);
comment on table official is 'One row per fictional match official.';

create table fixture_official (
    fixture_id     integer not null,
    official_role  text not null,
    official_id    integer not null,
    fee_amount     numeric(14,2) not null,
    paid_on        date,
    primary key (fixture_id, official_role)
);
comment on table fixture_official is 'One row per match and official role (625). The fee is an organiser cost and is not repeated in expense.';
-- ------------------------------------------------------------------
-- 3. People, contracts of employment, payroll
-- ------------------------------------------------------------------

create table player_position (
    position_code   text primary key,
    position_name   text not null,
    position_line   text not null,
    display_order   smallint not null
);
comment on table player_position is 'Allowed positions. One allowed value (SW) has no current player, by design.';

create table player (
    player_id      integer primary key,
    player_name    text not null,
    country_id     smallint not null,
    date_of_birth  date not null,
    position_code  text not null
);
comment on table player is 'One row per fictional player. country_id is nationality.';

create table player_contract (
    player_contract_id  integer primary key,
    player_id           integer not null,
    club_id             integer not null,
    start_date          date not null,
    end_date            date not null,
    annual_base_salary  numeric(14,2),
    contract_type       text not null default 'permanent',
    bonus_eligible      boolean not null default false,
    win_bonus           numeric(14,2) not null default 0
);
comment on table player_contract is 'One row per player per club spell. end_date is the last day covered (inclusive). Spells never overlap (checked by query).';
comment on column player_contract.annual_base_salary is 'Contracted GBP per year. Excludes win bonuses, one-off payments and employer costs. NULL = loan player paid by a parent club that has not disclosed the salary.';
comment on column player_contract.win_bonus is 'GBP for each Victors League match won on goals while under contract. Shootout wins do not count.';

create table staff_role (
    role_code        text primary key,
    role_name        text not null,
    department       text not null
);
comment on table staff_role is 'Agreed role codes. Trust these over free-text job titles.';

create table staff_member (
    staff_id    integer primary key,
    staff_name  text not null
);
comment on table staff_member is 'One row per fictional non-playing employee.';

create table staff_contract (
    staff_contract_id   integer primary key,
    staff_id            integer not null,
    employer_id         integer not null,
    role_code           text not null,
    job_title           text,
    start_date          date not null,
    end_date            date,
    annual_base_salary  numeric(14,2) not null
);
comment on table staff_contract is 'One row per staff member per spell. A club''s current manager is derived from here (role_code = manager).';
comment on column staff_contract.job_title is 'Free text as typed. Can be NULL or inconsistent; role_code is the reliable field.';
comment on column staff_contract.end_date is 'Last day covered (inclusive). NULL = open-ended.';

create table player_payroll (
    player_payroll_id   integer generated always as identity primary key,
    player_contract_id  integer not null,
    period_id           integer not null,
    base_pay            numeric(14,2) not null,
    bonus_pay           numeric(14,2) not null default 0,
    one_off_pay         numeric(14,2) not null default 0,
    employer_cost       numeric(14,2) not null,
    paid_on             date not null
);
comment on table player_payroll is 'One row per player contract per month of 2026. Total cost = base + bonus + one-off + employer cost.';
comment on column player_payroll.employer_cost is 'Fictional flat 15 per cent of base + bonus + one-off, rounded to the penny per row.';

create table staff_payroll (
    staff_payroll_id   integer generated always as identity primary key,
    staff_contract_id  integer not null,
    period_id          integer not null,
    base_pay           numeric(14,2) not null,
    bonus_pay          numeric(14,2) not null default 0,
    one_off_pay        numeric(14,2) not null default 0,
    employer_cost      numeric(14,2) not null,
    paid_on            date not null
);
comment on table staff_payroll is 'One row per staff contract per month of 2026. Managers are staff. Includes organiser staff.';
comment on column staff_payroll.one_off_pay is 'Termination or similar payment. The October 2026 manager change is recorded here.';
-- ------------------------------------------------------------------
-- 4. Contracts, schedule, cash, other club income, disclosures
-- ------------------------------------------------------------------

create table commercial_contract (
    contract_id    integer primary key,
    contract_ref   text not null,
    owner_id       integer not null,
    partner_id     integer not null,
    category_code  text not null,
    framework_ref  text,
    signed_on      date not null,
    start_date     date not null,
    end_date       date not null,
    total_value    numeric(14,2) not null
);
comment on table commercial_contract is 'One row per income agreement. owner_id receives the money.';
comment on column commercial_contract.total_value is 'GBP for the whole term, which can span several years. Not the same as this year''s income.';
comment on column commercial_contract.end_date is 'Last day covered (inclusive), always a month end.';
comment on column commercial_contract.framework_ref is 'Shared reference when one sponsor signs with several clubs. Each club still has its own contract and value.';

create table contract_instalment (
    instalment_id  integer primary key,
    contract_id    integer not null,
    instalment_no  smallint not null,
    invoice_ref    text not null,
    issued_on      date,
    due_date       date not null,
    amount         numeric(14,2) not null
);
comment on table contract_instalment is 'One row per scheduled payment of a contract. Instalments add up to the contract value (checked by query).';
comment on column contract_instalment.issued_on is 'Invoice date. NULL = scheduled, not yet invoiced.';

create table receipt (
    receipt_id     integer primary key,
    receipt_ref    text not null,
    receiver_id    integer not null,
    partner_id     integer not null,
    instalment_id  integer,
    received_on    date not null,
    amount         numeric(14,2) not null,
    receipt_note   text
);
comment on table receipt is 'One row per amount banked against a contract. One instalment can have several receipts.';
comment on column receipt.instalment_id is 'NULL = a legitimate payment on account, not yet matched to an instalment. It is cash, not income.';

create table club_monthly_income (
    club_id        integer not null,
    period_id      integer not null,
    category_code  text not null,
    amount         numeric(14,2) not null,
    primary key (club_id, period_id, category_code)
);
comment on table club_monthly_income is 'One row per club, month and stream for income with no contract behind it. Assumed collected in the same month.';
comment on column club_monthly_income.category_code is 'merchandise, or domestic_operations = all income from the club''s activity outside the Victors League.';

create table club_return (
    club_id        integer not null,
    period_id      integer not null,
    return_status  text not null,
    submitted_on   date,
    primary key (club_id, period_id)
);
comment on table club_return is 'One row per club and month saying whether the monthly income return arrived. Separates zero from unknown.';
comment on column club_return.return_status is 'submitted = rows expected; nil = club confirmed zero; missing = unknown, do not treat as zero.';

create table club_annual_disclosure (
    club_id                       integer not null,
    financial_year                smallint not null,
    disclosed_revenue             numeric(14,2),
    disclosed_operating_expenses  numeric(14,2),
    audit_status                  text not null,
    filed_on                      date,
    primary key (club_id, financial_year)
);
comment on table club_annual_disclosure is 'One row per club and financial year as filed: 2024 and 2025. 2026 is still open and has no row.';
comment on column club_annual_disclosure.disclosed_revenue is 'GBP. NULL = not disclosed (unknown). 0.00 = the club reported no revenue.';
comment on column club_annual_disclosure.disclosed_operating_expenses is 'GBP as filed. NULL = not disclosed. No transaction detail is held for 2024 or 2025 costs.';

create table expense (
    expense_id     integer primary key,
    expense_ref    text not null,
    owner_id       integer not null,
    category_code  text not null,
    partner_id     integer,
    fixture_id     integer,
    expense_date   date not null,
    amount         numeric(14,2) not null,
    description    text not null
);
comment on table expense is 'One row per recognised operating cost of 2026. Payroll, official fees and transfers live in their own tables and are barred here.';
comment on column expense.expense_date is 'Date the cost was incurred, which decides its period. Payment dates are in expense_payment.';
comment on column expense.fixture_id is 'NULL = not attributable to one match. Shown as UNALLOCATED in stage reports.';

create table expense_payment (
    expense_payment_id  integer primary key,
    payment_ref         text not null,
    expense_id          integer not null,
    paid_on             date not null,
    amount              numeric(14,2) not null
);
comment on table expense_payment is 'One row per payment of an expense. No row = unpaid. Payments never exceed the expense (checked by query).';

create table opening_cash (
    entity_id   integer primary key,
    as_of_date  date not null,
    amount      numeric(14,2) not null
);
comment on table opening_cash is 'One row per entity: available cash at the start of 1 January 2026.';
-- ------------------------------------------------------------------
-- 5. Central budget, broadcast policy, transfers
-- ------------------------------------------------------------------

create table central_budget_line (
    season_id      smallint not null,
    category_code  text not null,
    amount         numeric(14,2) not null,
    approved_on    date not null,
    scope_note     text not null,
    primary key (season_id, category_code)
);
comment on table central_budget_line is 'One row per organiser budget category. Income adds up to 260m and operating cost to 120m.';

create table funding_assumption (
    season_id        smallint not null,
    assumption_code  text not null,
    amount           numeric(14,2) not null,
    description      text not null,
    primary key (season_id, assumption_code)
);
comment on table funding_assumption is 'Configurable amounts used in the funding headroom calculation.';

create table broadcast_policy (
    season_id          smallint primary key,
    pool_amount        numeric(14,2) not null,
    equal_share_pct    numeric(5,2) not null,
    merit_share_pct    numeric(5,2) not null,
    approved_on        date not null,
    recognised_on      date not null,
    payment_date       date not null
);
comment on table broadcast_policy is 'How the central broadcast distribution is shared: an even part plus a part in proportion to group points.';

create table transfer_type (
    transfer_type          text primary key,
    movement_class         text not null,
    income_category_code   text not null,
    expense_category_code  text not null
);
comment on table transfer_type is 'Maps one internal transfer to the category each side reports.';
comment on column transfer_type.movement_class is 'operating_transfer counts in operating result; distribution counts only after it. Both vanish on consolidation.';

create table internal_transfer (
    transfer_id     integer generated always as identity primary key,
    transfer_ref    text not null,
    transfer_type   text not null,
    payer_id        integer not null,
    receiver_id     integer not null,
    fixture_id      integer,
    recognised_on   date not null,
    amount          numeric(14,2) not null,
    paid_on         date
);
comment on table internal_transfer is 'One row per transfer between the organiser and a club. Both sides report from this row. Prize awards are read from settlement instead.';
-- ------------------------------------------------------------------
-- 6. Prize rules and settlement
-- ------------------------------------------------------------------

create table prize_ruleset (
    ruleset_id    integer primary key,
    ruleset_ref   text not null,
    season_id     smallint not null,
    version_no    smallint not null,
    status        text not null,
    approved_on   date,
    approved_by   text
);
comment on table prize_ruleset is 'One row per version of the prize rules. Only one approved version per season.';

create table prize_rule (
    ruleset_id        integer not null,
    trigger_event     text not null,
    award_group       text not null,
    description       text not null,
    award_basis       text not null,
    exclusive_group   text,
    amount            numeric(14,2) not null,
    primary key (ruleset_id, trigger_event)
);
comment on table prize_rule is 'One row per award in a ruleset. Amount is GBP per trigger.';
comment on column prize_rule.exclusive_group is 'Awards sharing a value here are meant never to go to the same club. This is a label: no constraint enforces it. NULL = stacks with everything.';

create table prize_pool (
    pool_id          integer primary key,
    season_id        smallint not null,
    approved_amount  numeric(14,2) not null,
    pool_status      text not null,
    approved_on      date not null,
    approved_by      text not null
);
comment on table prize_pool is 'One row per season: the approved spending limit. This row is the lock that serialises settlement.';

create table prize_adjustment (
    adjustment_id   integer primary key,
    adjustment_ref  text not null,
    season_id       smallint not null,
    club_id         integer not null,
    amount          numeric(14,2) not null,
    reason          text not null,
    evidence_ref    text not null,
    status          text not null,
    raised_on       date not null,
    authorised_on   date,
    authorised_by   text
);
comment on table prize_adjustment is 'One row per authorised or proposed change to a club''s award.';
comment on column prize_adjustment.amount is 'Signed GBP: negative reduces what the club is owed. Only approved rows count.';

create table settlement_batch (
    batch_id          integer generated always as identity primary key,
    batch_ref         text not null,
    pool_id           integer not null,
    ruleset_id        integer not null,
    calculation_date  date not null,
    batch_status      text not null default 'proposed',
    proposed_by       text not null,
    approved_by       text,
    approved_on       date
);
comment on table settlement_batch is 'One row per settlement run. Empty in the baseline. Only one live batch per pool.';

create table settlement_obligation (
    obligation_id       integer generated always as identity primary key,
    batch_id            integer not null,
    club_id             integer not null,
    gross_amount        numeric(14,2) not null,
    adjustment_amount   numeric(14,2) not null default 0,
    net_amount          numeric(14,2) not null,
    obligation_status   text not null default 'proposed'
);
comment on table settlement_obligation is 'One row per club in a batch: what the organiser owes it. Empty in the baseline.';

create table settlement_obligation_component (
    obligation_id  integer not null,
    trigger_event  text not null,
    trigger_key    text not null,
    fixture_id     integer,
    amount         numeric(14,2) not null,
    primary key (obligation_id, trigger_event, trigger_key)
);
comment on table settlement_obligation_component is 'One row per award frozen into an obligation when the batch was proposed. The key stops the same award being counted twice.';
comment on column settlement_obligation_component.trigger_key is 'What earned it: entry id, fixture id or stage code, as text.';

create table settlement_payment (
    settlement_payment_id  integer generated always as identity primary key,
    payment_ref            text not null,
    obligation_id          integer not null,
    instalment_no          smallint not null,
    paid_on                date not null,
    amount                 numeric(14,2) not null,
    paid_by                text not null
);
comment on table settlement_payment is 'One row per simulated payment. A second instalment is a new number; a repeated payment repeats the reference and is refused.';

create table settlement_event (
    event_id     bigint generated always as identity primary key,
    batch_id     integer not null,
    event_type   text not null,
    event_on     date not null,
    actor        text not null,
    detail       text not null,
    recorded_at  timestamptz not null default clock_timestamp()
);
comment on table settlement_event is 'Audit trail of successful changes. Written in the same transaction, so a rolled-back attempt leaves no event.';
comment on column settlement_event.recorded_at is 'Real clock time. Leave it out of published expected results.';
-- ------------------------------------------------------------------
-- 7. Staging and practice schemas
-- ------------------------------------------------------------------

create table vl_staging.import_control (
    import_file      text primary key,
    expected_rows    integer not null,
    expected_amount  numeric(14,2) not null
);
comment on table vl_staging.import_control is 'One row per import file: the count and total the sender said to expect.';

create table vl_staging.expense_import (
    import_row_id  integer primary key,
    import_file    text not null,
    supplier_ref   text,
    club_code      text,
    category_code  text,
    fixture_id     integer,
    expense_date   date,
    amount         numeric(14,2),
    description    text
);
comment on table vl_staging.expense_import is 'One row per line received. Deliberately holds duplicates and unknown clubs. Never copied into vl.';

create table vl_staging.receipt_import (
    import_row_id  integer primary key,
    import_file    text not null,
    receipt_ref    text,
    contract_ref   text,
    payer_name     text,
    received_on    date,
    amount         numeric(14,2),
    receipt_note   text
);
comment on table vl_staging.receipt_import is 'One row per receipt line received. Holds a missing optional reference and an invalid contract reference.';

create table vl_practice.obligation (
    obligation_id  integer primary key,
    club_id        integer not null,
    net_amount     numeric(14,2) not null,
    approved_on    date
);
comment on table vl_practice.obligation is 'One row per practice obligation. Invented round amounts, unrelated to the real entitlements.';

create table vl_practice.payment (
    payment_ref    text primary key,
    obligation_id  integer not null,
    instalment_no  smallint not null,
    paid_on        date not null,
    amount         numeric(14,2) not null
);
comment on table vl_practice.payment is 'One row per practice payment, including one dated after the cut-off.';

-- ------------------------------------------------------------------
-- 8. Independent control totals
-- ------------------------------------------------------------------

create table control_total (
    control_name    text primary key,
    expected_value  numeric(18,2) not null
);
comment on table control_total is 'One row per total calculated by the Python generator without PostgreSQL. The checks recompute each one from the tables.';

commit;
