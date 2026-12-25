-- =====================================================================
-- Victors League - The Business of Football
-- File 04: indexes
--
-- Unique indexes here enforce rules that need a condition or an
-- expression. The rest support joins from the many side.
-- =====================================================================

begin;

set local search_path = vl;

create unique index club_name_normalised_uq on club (lower(regexp_replace(club_name, '\s+', ' ', 'g')));
create unique index fixture_group_pair_uq on fixture (season_id, group_code, home_club_id, away_club_id)
    where stage_code = 'GROUP';
create unique index fixture_tie_leg_uq on fixture (tie_id, leg_no) where tie_id is not null;
create unique index fixture_home_day_uq on fixture (home_club_id, match_date);
create unique index fixture_away_day_uq on fixture (away_club_id, match_date);
create unique index fixture_stadium_day_uq on fixture (stadium_id, match_date);
create index fixture_date_ix on fixture (match_date);
create index fixture_official_official_ix on fixture_official (official_id);
create index player_contract_club_ix on player_contract (club_id, start_date, end_date);
create index staff_contract_employer_ix on staff_contract (employer_id, role_code);
create index player_payroll_period_ix on player_payroll (period_id);
create index staff_payroll_period_ix on staff_payroll (period_id);
create index commercial_contract_owner_ix on commercial_contract (owner_id, category_code);
create index contract_instalment_due_ix on contract_instalment (due_date);
create index receipt_instalment_ix on receipt (instalment_id);
create index receipt_receiver_ix on receipt (receiver_id, received_on);
create index club_monthly_income_period_ix on club_monthly_income (period_id);
create index expense_owner_ix on expense (owner_id, expense_date);
create index expense_fixture_ix on expense (fixture_id) where fixture_id is not null;
create index expense_payment_expense_ix on expense_payment (expense_id);
create index internal_transfer_receiver_ix on internal_transfer (receiver_id);
create unique index prize_ruleset_one_approved_uq on prize_ruleset (season_id) where status = 'approved';
create unique index settlement_batch_one_live_uq on settlement_batch (pool_id) where batch_status <> 'cancelled';

commit;
