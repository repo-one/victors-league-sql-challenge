-- =====================================================================
-- Victors League - The Business of Football
-- File 03: business rules and relationships
--
-- Unique and check rules first, then foreign keys, because a foreign
-- key needs the unique rule it points at. Rules that span several rows
-- cannot be written here; the check suite covers them.
-- =====================================================================

begin;

set local search_path = vl;

-- ------------------------------------------------------------------
-- 1. Unique and check rules
-- ------------------------------------------------------------------

alter table country
    add constraint country_country_code_uq unique (country_code),
    add constraint country_country_name_uq unique (country_name),
    add constraint country_code_upper check (country_code = upper(country_code));

alter table season
    add constraint season_season_code_uq unique (season_code),
    add constraint season_dates check (start_date <= end_date and end_date <= settlement_date);

alter table reporting_period
    add constraint reporting_period_period_start_uq unique (period_start),
    add constraint reporting_period_period_end_uq unique (period_end),
    add constraint reporting_period_close_date_uq unique (close_date),
    add constraint reporting_period_id_matches check
        (period_id = extract(year from period_start) * 100 + extract(month from period_start)),
    add constraint reporting_period_year_matches check (financial_year = extract(year from period_start)),
    add constraint reporting_period_month check
        (extract(day from period_start) = 1
         and extract(day from (period_end + 1)) = 1
         and period_end - period_start between 27 and 30),
    add constraint reporting_period_close check (close_date between period_start and period_end),
    add constraint reporting_period_status_ok check (period_status in ('closed', 'future'));

alter table entity
    add constraint entity_entity_name_uq unique (entity_name),
    add constraint entity_type_ok check (entity_type in ('organiser', 'club')),
    add constraint entity_id_range check
        ((entity_type = 'organiser' and entity_id = 1)
         or (entity_type = 'club' and entity_id between 101 and 408));

alter table stadium
    add constraint stadium_stadium_name_uq unique (stadium_name),
    add constraint stadium_capacity_ok check (nominal_capacity between 5000 and 100000),
    add constraint stadium_opened_ok check (opened_year between 1850 and 2026),
    add constraint stadium_costs_ok check
        (match_operating_cost >= 0 and security_cost_per_1000 >= 0 and annual_maintenance_cost >= 0);

alter table club
    add constraint club_club_code_uq unique (club_code),
    add constraint club_short_name_uq unique (short_name),
    add constraint club_home_stadium_id_uq unique (home_stadium_id),
    add constraint club_contact_email_uq unique (contact_email),
    add constraint club_code_format check (club_code ~ '^P[1-4]-0[1-8]$'),
    add constraint club_id_matches_code check
        (club_id = substr(club_code, 2, 1)::integer * 100 + substr(club_code, 4, 2)::integer),
    add constraint club_name_trimmed check (club_name = btrim(club_name) and club_name <> ''),
    add constraint club_founded_ok check (founded_year between 1850 and 2026),
    add constraint club_contact_example check (contact_email like '%.example');

alter table business_partner
    add constraint business_partner_partner_name_uq unique (partner_name),
    add constraint business_partner_type_ok check
        (partner_type in ('broadcaster', 'sponsor', 'licensee', 'supplier'));

alter table finance_category
    add constraint finance_category_category_name_uq unique (category_name),
    add constraint finance_category_direction_ok check (direction in ('income', 'expense')),
    add constraint finance_category_group_ok check (category_group in
        ('broadcast', 'commercial', 'matchday', 'other_income',
         'employment', 'match_cost', 'overhead', 'transfer')),
    add constraint finance_category_flags_ok check
        (direction = 'income' or (not is_commercial and not is_comparable));

alter table stage
    add constraint stage_stage_name_uq unique (stage_name),
    add constraint stage_stage_order_uq unique (stage_order),
    add constraint stage_code_ok check (stage_code in ('GROUP', 'R16', 'QF', 'SF', 'FINAL')),
    add constraint stage_legs_ok check (legs in (1, 2));

alter table competition_group
    add constraint competition_group_code_ok check (group_code in ('A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'));

alter table season_entry
    add constraint season_entry_club_uq unique (season_id, club_id),
    add constraint season_entry_group_club_uq unique (season_id, group_code, club_id),
    add constraint season_entry_group_pot_uq unique (season_id, group_code, pot),
    add constraint season_entry_group_lot_uq unique (season_id, group_code, draw_order),
    add constraint season_entry_seed_uq unique (season_id, seed_rank),
    add constraint season_entry_pot_ok check (pot between 1 and 4),
    add constraint season_entry_lot_ok check (draw_order between 1 and 4),
    add constraint season_entry_seed_ok check (seed_rank between 1 and 32),
    add constraint season_entry_domestic_ok check (domestic_position between 1 and 20),
    add constraint season_entry_status_ok check (entry_status in ('eligible', 'withdrawn'));

alter table knockout_tie
    add constraint knockout_tie_slot_uq unique (season_id, stage_code, slot_no),
    add constraint knockout_tie_side_1_once unique (season_id, stage_code, side_1_club_id),
    add constraint knockout_tie_side_2_once unique (season_id, stage_code, side_2_club_id),
    add constraint knockout_tie_distinct check (side_1_club_id <> side_2_club_id),
    add constraint knockout_tie_sources_distinct check (side_1_source <> side_2_source),
    add constraint knockout_tie_stage_slot_ok check
        ((stage_code = 'R16' and slot_no between 1 and 8)
         or (stage_code = 'QF' and slot_no between 1 and 4)
         or (stage_code = 'SF' and slot_no between 1 and 2)
         or (stage_code = 'FINAL' and slot_no = 1));

alter table fixture
    add constraint fixture_not_self check (home_club_id <> away_club_id),
    add constraint fixture_shape check
        ((stage_code = 'GROUP' and group_code is not null and matchday is not null
          and matchday between 1 and 6 and tie_id is null and leg_no is null)
         or (stage_code <> 'GROUP' and group_code is null and matchday is null
             and tie_id is not null and leg_no is not null and leg_no in (1, 2))),
    add constraint fixture_final_shape check
        (is_neutral = (stage_code = 'FINAL') and (stage_code <> 'FINAL' or leg_no = 1)),
    add constraint fixture_ticket_owner_ok check
        ((is_neutral and ticket_owner_id = 1) or (not is_neutral and ticket_owner_id = home_club_id)),
    add constraint fixture_local_date check
        (match_date = (kickoff_at at time zone 'Europe/London')::date),
    add constraint fixture_capacity_ok check (usable_capacity > 0),
    add constraint fixture_status_ok check (fixture_status in ('scheduled', 'completed', 'cancelled')),
    add constraint fixture_completion_ok check
        ((fixture_status = 'completed') = (completed_at is not null)
         and (completed_at is null or completed_at > kickoff_at));

alter table fixture_result
    add constraint fixture_result_goals_ok check (home_goals between 0 and 20 and away_goals between 0 and 20),
    add constraint fixture_result_shootout_ok check
        ((home_shootout is null and away_shootout is null)
         or (home_shootout is not null and away_shootout is not null
             and home_shootout >= 0 and away_shootout >= 0
             and home_shootout <> away_shootout));

alter table attendance
    add constraint attendance_ok check (turnstile_attendance >= 0 and no_shows >= 0);

alter table ticket_category
    add constraint ticket_category_ticket_category_name_uq unique (ticket_category_name),
    add constraint ticket_category_display_order_uq unique (display_order);

alter table ticket_sale
    add constraint ticket_sale_quantities_ok check
        (tickets_available >= 0 and tickets_sold >= 0 and tickets_refunded >= 0
         and tickets_complimentary >= 0
         and tickets_refunded <= tickets_sold
         and tickets_sold - tickets_refunded + tickets_complimentary <= tickets_available),
    add constraint ticket_sale_price_ok check (unit_price > 0);

alter table fixture_official
    add constraint fixture_official_once unique (fixture_id, official_id),
    add constraint fixture_official_role_ok check
        (official_role in ('referee', 'assistant_1', 'assistant_2', 'fourth_official', 'video_official')),
    add constraint fixture_official_fee_ok check (fee_amount > 0);

alter table player_position
    add constraint player_position_position_name_uq unique (position_name),
    add constraint player_position_display_order_uq unique (display_order),
    add constraint player_position_line_ok check
        (position_line in ('Goalkeeper', 'Defender', 'Midfielder', 'Forward'));

alter table player
    add constraint player_dob_ok check (date_of_birth between date '1985-01-01' and date '2010-12-31');

alter table player_contract
    add constraint player_contract_start_uq unique (player_id, start_date),
    add constraint player_contract_dates_ok check (start_date <= end_date),
    add constraint player_contract_type_ok check (contract_type in ('permanent', 'loan_in')),
    add constraint player_contract_salary_ok check
        ((contract_type = 'permanent' and annual_base_salary is not null and annual_base_salary > 0)
         or (contract_type = 'loan_in' and annual_base_salary is null)),
    add constraint player_contract_bonus_ok check
        (win_bonus >= 0 and (bonus_eligible or win_bonus = 0));

alter table staff_role
    add constraint staff_role_role_name_uq unique (role_name),
    add constraint staff_role_department_ok check
        (department in ('Football', 'Medical', 'Analysis', 'Administration', 'Commercial', 'Finance'));

alter table staff_contract
    add constraint staff_contract_start_uq unique (staff_id, start_date),
    add constraint staff_contract_dates_ok check (end_date is null or start_date <= end_date),
    add constraint staff_contract_salary_ok check (annual_base_salary > 0);

alter table player_payroll
    add constraint player_payroll_grain_uq unique (player_contract_id, period_id),
    add constraint player_payroll_amounts_ok check
        (base_pay >= 0 and bonus_pay >= 0 and one_off_pay >= 0 and employer_cost >= 0);

alter table staff_payroll
    add constraint staff_payroll_grain_uq unique (staff_contract_id, period_id),
    add constraint staff_payroll_amounts_ok check
        (base_pay >= 0 and bonus_pay >= 0 and one_off_pay >= 0 and employer_cost >= 0);

alter table commercial_contract
    add constraint commercial_contract_contract_ref_uq unique (contract_ref),
    add constraint commercial_contract_category_ok check (category_code in
        ('broadcast_rights', 'title_sponsorship', 'commercial_partnership', 'licensing', 'club_sponsorship')),
    add constraint commercial_contract_owner_ok check ((owner_id = 1) = (category_code <> 'club_sponsorship')),
    add constraint commercial_contract_months_ok check
        (start_date < end_date
         and extract(day from start_date) = 1
         and extract(day from (end_date + 1)) = 1),
    add constraint commercial_contract_signed_ok check (signed_on <= start_date),
    add constraint commercial_contract_value_ok check (total_value > 0);

alter table contract_instalment
    add constraint contract_instalment_invoice_ref_uq unique (invoice_ref),
    add constraint contract_instalment_no_uq unique (contract_id, instalment_no),
    add constraint contract_instalment_amount_ok check (amount > 0),
    add constraint contract_instalment_dates_ok check (issued_on is null or issued_on <= due_date);

alter table receipt
    add constraint receipt_receipt_ref_uq unique (receipt_ref),
    add constraint receipt_amount_ok check (amount > 0),
    add constraint receipt_unallocated_note check (instalment_id is not null or receipt_note is not null);

alter table club_monthly_income
    add constraint club_monthly_income_category_ok check
        (category_code in ('merchandise', 'domestic_operations')),
    add constraint club_monthly_income_amount_ok check (amount > 0);

alter table club_return
    add constraint club_return_status_ok check (return_status in ('submitted', 'nil', 'missing')),
    add constraint club_return_date_ok check ((return_status = 'missing') = (submitted_on is null));

alter table club_annual_disclosure
    add constraint club_annual_disclosure_year_ok check (financial_year in (2024, 2025)),
    add constraint club_annual_disclosure_audit_ok check (audit_status in ('audited', 'unaudited', 'not_filed')),
    add constraint club_annual_disclosure_filed_ok check
        ((audit_status = 'not_filed') = (filed_on is null)),
    add constraint club_annual_disclosure_amounts_ok check
        (disclosed_revenue >= 0 and disclosed_operating_expenses >= 0);

alter table expense
    add constraint expense_expense_ref_uq unique (expense_ref),
    add constraint expense_amount_ok check (amount > 0),
    add constraint expense_category_ok check (category_code in
        ('travel', 'accommodation', 'catering', 'security', 'match_operations', 'medical',
         'stadium_maintenance', 'insurance', 'technology', 'broadcast_production',
         'marketing', 'administration', 'equipment', 'event_operations'));

alter table expense_payment
    add constraint expense_payment_payment_ref_uq unique (payment_ref),
    add constraint expense_payment_amount_ok check (amount > 0);

alter table opening_cash
    add constraint opening_cash_date_ok check (as_of_date = date '2026-01-01');

alter table central_budget_line
    add constraint central_budget_line_amount_ok check (amount > 0);

alter table funding_assumption
    add constraint funding_assumption_code_ok check
        (assumption_code in ('liquidity_reserve', 'broadcast_distribution', 'pool_ceiling')),
    add constraint funding_assumption_amount_ok check (amount >= 0);

alter table broadcast_policy
    add constraint broadcast_policy_pct_ok check
        (equal_share_pct >= 0 and merit_share_pct >= 0 and equal_share_pct + merit_share_pct = 100),
    add constraint broadcast_policy_amount_ok check (pool_amount > 0),
    add constraint broadcast_policy_dates_ok check
        (approved_on <= recognised_on and recognised_on <= payment_date);

alter table transfer_type
    add constraint transfer_type_class_ok check (movement_class in ('operating_transfer', 'distribution'));

alter table internal_transfer
    add constraint internal_transfer_transfer_ref_uq unique (transfer_ref),
    add constraint internal_transfer_not_prize check (transfer_type <> 'prize_award'),
    add constraint internal_transfer_sides check (payer_id <> receiver_id),
    add constraint internal_transfer_amount_ok check (amount > 0),
    add constraint internal_transfer_paid_ok check (paid_on is null or paid_on >= recognised_on);

alter table prize_ruleset
    add constraint prize_ruleset_ruleset_ref_uq unique (ruleset_ref),
    add constraint prize_ruleset_version_uq unique (season_id, version_no),
    add constraint prize_ruleset_status_ok check (status in ('draft', 'approved', 'superseded')),
    add constraint prize_ruleset_approval_ok check
        (status = 'draft' or (approved_on is not null and approved_by is not null));

alter table prize_rule
    add constraint prize_rule_event_ok check (trigger_event in
        ('entry', 'group_win', 'group_draw', 'group_qualified', 'r16_appearance',
         'qf_appearance', 'sf_appearance', 'runner_up', 'champion')),
    add constraint prize_rule_group_ok check
        (award_group in ('participation', 'group_result', 'qualification', 'stage', 'finalist')),
    add constraint prize_rule_basis_ok check (award_basis in ('per_entry', 'per_match', 'per_stage', 'placement')),
    add constraint prize_rule_amount_ok check (amount > 0);

alter table prize_pool
    add constraint prize_pool_season_id_uq unique (season_id),
    add constraint prize_pool_amount_ok check (approved_amount > 0),
    add constraint prize_pool_status_ok check (pool_status in ('approved', 'closed'));

alter table prize_adjustment
    add constraint prize_adjustment_adjustment_ref_uq unique (adjustment_ref),
    add constraint prize_adjustment_amount_ok check (amount <> 0),
    add constraint prize_adjustment_status_ok check (status in ('proposed', 'approved', 'rejected')),
    add constraint prize_adjustment_authority check
        ((status = 'approved') = (authorised_on is not null and authorised_by is not null));

alter table settlement_batch
    add constraint settlement_batch_batch_ref_uq unique (batch_ref),
    add constraint settlement_batch_status_ok check
        (batch_status in ('proposed', 'approved', 'partially_paid', 'paid', 'cancelled')),
    add constraint settlement_batch_approval_ok check
        (batch_status in ('proposed', 'cancelled') or (approved_by is not null and approved_on is not null)),
    add constraint settlement_batch_two_people check (approved_by is null or approved_by <> proposed_by),
    add constraint settlement_batch_approved_on_ok check (approved_on is null or approved_on >= calculation_date);

alter table settlement_obligation
    add constraint settlement_obligation_club_uq unique (batch_id, club_id),
    add constraint settlement_obligation_sum check (net_amount = gross_amount + adjustment_amount),
    add constraint settlement_obligation_not_negative check (gross_amount >= 0 and net_amount >= 0),
    add constraint settlement_obligation_status_ok check
        (obligation_status in ('proposed', 'approved', 'partially_paid', 'paid', 'cancelled'));

alter table settlement_obligation_component
    add constraint settlement_component_amount_ok check (amount > 0);

alter table settlement_payment
    add constraint settlement_payment_payment_ref_uq unique (payment_ref),
    add constraint settlement_payment_instalment_uq unique (obligation_id, instalment_no),
    add constraint settlement_payment_no_ok check (instalment_no > 0),
    add constraint settlement_payment_amount_ok check (amount > 0);

alter table settlement_event
    add constraint settlement_event_type_ok check
        (event_type in ('proposed', 'approved', 'paid', 'partially_paid', 'cancelled'));

alter table vl_practice.obligation
    add constraint vl_practice_obligation_club_id_uq unique (club_id),
    add constraint vl_practice_obligation_net_amount_ok check (net_amount >= 0);

alter table vl_practice.payment
    add constraint vl_practice_payment_amount_ok check (amount > 0),
    add constraint vl_practice_payment_obligation_id_instalment_no_uq unique (obligation_id, instalment_no);

-- ------------------------------------------------------------------
-- 2. Foreign keys
-- ------------------------------------------------------------------

alter table stadium
    add constraint stadium_country_id_fk foreign key (country_id) references country;

alter table club
    add constraint club_club_id_fk foreign key (club_id) references entity (entity_id),
    add constraint club_country_id_fk foreign key (country_id) references country,
    add constraint club_home_stadium_id_fk foreign key (home_stadium_id) references stadium;

alter table competition_group
    add constraint competition_group_season_id_fk foreign key (season_id) references season;

alter table season_entry
    add constraint season_entry_season_id_fk foreign key (season_id) references season,
    add constraint season_entry_club_id_fk foreign key (club_id) references club,
    add constraint season_entry_group_fk foreign key (season_id, group_code) references competition_group;

alter table knockout_tie
    add constraint knockout_tie_season_id_fk foreign key (season_id) references season,
    add constraint knockout_tie_stage_code_fk foreign key (stage_code) references stage,
    add constraint knockout_tie_side_1_fk foreign key (season_id, side_1_club_id)
        references season_entry (season_id, club_id),
    add constraint knockout_tie_side_2_fk foreign key (season_id, side_2_club_id)
        references season_entry (season_id, club_id);

alter table fixture
    add constraint fixture_season_id_fk foreign key (season_id) references season,
    add constraint fixture_stage_code_fk foreign key (stage_code) references stage,
    add constraint fixture_tie_id_fk foreign key (tie_id) references knockout_tie,
    add constraint fixture_stadium_id_fk foreign key (stadium_id) references stadium,
    add constraint fixture_ticket_owner_id_fk foreign key (ticket_owner_id) references entity,
    add constraint fixture_home_entry_fk foreign key (season_id, home_club_id)
        references season_entry (season_id, club_id),
    add constraint fixture_away_entry_fk foreign key (season_id, away_club_id)
        references season_entry (season_id, club_id),
    add constraint fixture_home_group_fk foreign key (season_id, group_code, home_club_id)
        references season_entry (season_id, group_code, club_id),
    add constraint fixture_away_group_fk foreign key (season_id, group_code, away_club_id)
        references season_entry (season_id, group_code, club_id);

alter table fixture_result
    add constraint fixture_result_fixture_id_fk foreign key (fixture_id) references fixture;

alter table attendance
    add constraint attendance_fixture_id_fk foreign key (fixture_id) references fixture;

alter table ticket_sale
    add constraint ticket_sale_fixture_id_fk foreign key (fixture_id) references fixture,
    add constraint ticket_sale_ticket_category_code_fk foreign key (ticket_category_code) references ticket_category;

alter table official
    add constraint official_country_id_fk foreign key (country_id) references country;

alter table fixture_official
    add constraint fixture_official_fixture_id_fk foreign key (fixture_id) references fixture,
    add constraint fixture_official_official_id_fk foreign key (official_id) references official;

alter table player
    add constraint player_country_id_fk foreign key (country_id) references country,
    add constraint player_position_code_fk foreign key (position_code) references player_position;

alter table player_contract
    add constraint player_contract_player_id_fk foreign key (player_id) references player,
    add constraint player_contract_club_id_fk foreign key (club_id) references club;

alter table staff_contract
    add constraint staff_contract_staff_id_fk foreign key (staff_id) references staff_member,
    add constraint staff_contract_employer_id_fk foreign key (employer_id) references entity,
    add constraint staff_contract_role_code_fk foreign key (role_code) references staff_role;

alter table player_payroll
    add constraint player_payroll_player_contract_id_fk foreign key (player_contract_id) references player_contract,
    add constraint player_payroll_period_id_fk foreign key (period_id) references reporting_period;

alter table staff_payroll
    add constraint staff_payroll_staff_contract_id_fk foreign key (staff_contract_id) references staff_contract,
    add constraint staff_payroll_period_id_fk foreign key (period_id) references reporting_period;

alter table commercial_contract
    add constraint commercial_contract_owner_id_fk foreign key (owner_id) references entity,
    add constraint commercial_contract_partner_id_fk foreign key (partner_id) references business_partner,
    add constraint commercial_contract_category_code_fk foreign key (category_code) references finance_category;

alter table contract_instalment
    add constraint contract_instalment_contract_id_fk foreign key (contract_id) references commercial_contract;

alter table receipt
    add constraint receipt_receiver_id_fk foreign key (receiver_id) references entity,
    add constraint receipt_partner_id_fk foreign key (partner_id) references business_partner,
    add constraint receipt_instalment_id_fk foreign key (instalment_id) references contract_instalment;

alter table club_monthly_income
    add constraint club_monthly_income_club_id_fk foreign key (club_id) references club,
    add constraint club_monthly_income_period_id_fk foreign key (period_id) references reporting_period,
    add constraint club_monthly_income_category_code_fk foreign key (category_code) references finance_category;

alter table club_return
    add constraint club_return_club_id_fk foreign key (club_id) references club,
    add constraint club_return_period_id_fk foreign key (period_id) references reporting_period;

alter table club_annual_disclosure
    add constraint club_annual_disclosure_club_id_fk foreign key (club_id) references club;

alter table expense
    add constraint expense_owner_id_fk foreign key (owner_id) references entity,
    add constraint expense_category_code_fk foreign key (category_code) references finance_category,
    add constraint expense_partner_id_fk foreign key (partner_id) references business_partner,
    add constraint expense_fixture_id_fk foreign key (fixture_id) references fixture;

alter table expense_payment
    add constraint expense_payment_expense_id_fk foreign key (expense_id) references expense;

alter table opening_cash
    add constraint opening_cash_entity_id_fk foreign key (entity_id) references entity;

alter table central_budget_line
    add constraint central_budget_line_season_id_fk foreign key (season_id) references season,
    add constraint central_budget_line_category_code_fk foreign key (category_code) references finance_category;

alter table funding_assumption
    add constraint funding_assumption_season_id_fk foreign key (season_id) references season;

alter table broadcast_policy
    add constraint broadcast_policy_season_id_fk foreign key (season_id) references season;

alter table transfer_type
    add constraint transfer_type_income_category_code_fk foreign key (income_category_code) references finance_category,
    add constraint transfer_type_expense_category_code_fk foreign key (expense_category_code) references finance_category;

alter table internal_transfer
    add constraint internal_transfer_transfer_type_fk foreign key (transfer_type) references transfer_type,
    add constraint internal_transfer_payer_id_fk foreign key (payer_id) references entity,
    add constraint internal_transfer_receiver_id_fk foreign key (receiver_id) references entity,
    add constraint internal_transfer_fixture_id_fk foreign key (fixture_id) references fixture;

alter table prize_ruleset
    add constraint prize_ruleset_season_id_fk foreign key (season_id) references season;

alter table prize_rule
    add constraint prize_rule_ruleset_id_fk foreign key (ruleset_id) references prize_ruleset;

alter table prize_pool
    add constraint prize_pool_season_id_fk foreign key (season_id) references season;

alter table prize_adjustment
    add constraint prize_adjustment_entry_fk foreign key (season_id, club_id)
        references season_entry (season_id, club_id);

alter table settlement_batch
    add constraint settlement_batch_pool_id_fk foreign key (pool_id) references prize_pool,
    add constraint settlement_batch_ruleset_id_fk foreign key (ruleset_id) references prize_ruleset;

alter table settlement_obligation
    add constraint settlement_obligation_batch_id_fk foreign key (batch_id) references settlement_batch,
    add constraint settlement_obligation_club_id_fk foreign key (club_id) references club;

alter table settlement_obligation_component
    add constraint settlement_obligation_component_obligation_id_fk foreign key (obligation_id) references settlement_obligation on delete cascade,
    add constraint settlement_obligation_component_fixture_id_fk foreign key (fixture_id) references fixture;

alter table settlement_payment
    add constraint settlement_payment_obligation_id_fk foreign key (obligation_id) references settlement_obligation;

alter table settlement_event
    add constraint settlement_event_batch_id_fk foreign key (batch_id) references settlement_batch;

alter table vl_practice.obligation
    add constraint vl_practice_obligation_club_id_fk foreign key (club_id) references vl.club;

alter table vl_practice.payment
    add constraint vl_practice_payment_obligation_id_fk foreign key (obligation_id) references vl_practice.obligation;

commit;
