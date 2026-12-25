-- =====================================================================
-- Victors League - The Business of Football
-- File 08: rows worked out in SQL from the seeded facts
--
-- Payroll for 2026, the broadcast distribution and the final venue hire.
-- Needs files 05, 06 and 07. Running it twice fails and changes nothing.
-- =====================================================================

begin;

set local search_path = vl;

-- ------------------------------------------------------------------
-- 1. Player payroll
--
-- A full month is round(salary * m / 12, 2) less the same figure for the
-- month before, so twelve months add up to the salary exactly.
-- A part month is shared out by calendar days.
-- ------------------------------------------------------------------

insert into player_payroll (player_contract_id, period_id, base_pay, bonus_pay, one_off_pay, employer_cost, paid_on)
with months as (
    select period_id, period_start, period_end,
           extract(month from period_start)::integer as month_no,
           period_end - period_start + 1 as days_in_month
    from reporting_period
    where financial_year = 2026 and period_status = 'closed'
), wins as materialized (
    select club_id, match_date
    from v_match_side
    where goals_for > goals_against
), spell as (
    select c.player_contract_id, c.club_id, c.win_bonus, m.period_id, m.month_no, m.days_in_month,
           greatest(c.start_date, m.period_start) as first_day,
           least(c.end_date, m.period_end) as last_day,
           round(c.annual_base_salary * m.month_no / 12, 2)
         - round(c.annual_base_salary * (m.month_no - 1) / 12, 2) as full_month
    from player_contract c
    join months m on c.start_date <= m.period_end and c.end_date >= m.period_start
    where c.annual_base_salary is not null
), pay as (
    select s.player_contract_id, s.period_id, s.month_no,
           case when s.last_day - s.first_day + 1 = s.days_in_month then s.full_month
                else round(s.full_month * (s.last_day - s.first_day + 1) / s.days_in_month, 2) end as base_pay,
           s.win_bonus * (select count(*) from wins w
                          where w.club_id = s.club_id
                            and w.match_date between s.first_day and s.last_day) as bonus_pay
    from spell s
)
select player_contract_id, period_id, base_pay, bonus_pay, 0,
       round((base_pay + bonus_pay) * 0.15, 2),
       make_date(2026, month_no, case when month_no = 12 then 23 else 25 end)
from pay
order by player_contract_id, period_id;

-- ------------------------------------------------------------------
-- 2. Staff payroll
--
-- Same monthly rule. Club managers earn 5,000 for each match won on
-- goals. The outgoing manager of club 304 has a one-off payment.
-- ------------------------------------------------------------------

insert into staff_payroll (staff_contract_id, period_id, base_pay, bonus_pay, one_off_pay, employer_cost, paid_on)
with months as (
    select period_id, period_start, period_end,
           extract(month from period_start)::integer as month_no,
           period_end - period_start + 1 as days_in_month
    from reporting_period
    where financial_year = 2026 and period_status = 'closed'
), wins as materialized (
    select club_id, match_date
    from v_match_side
    where goals_for > goals_against
), spell as (
    select c.staff_contract_id, c.employer_id, c.role_code, c.end_date, m.period_id, m.month_no, m.days_in_month,
           greatest(c.start_date, m.period_start) as first_day,
           least(coalesce(c.end_date, m.period_end), m.period_end) as last_day,
           round(c.annual_base_salary * m.month_no / 12, 2)
         - round(c.annual_base_salary * (m.month_no - 1) / 12, 2) as full_month
    from staff_contract c
    join months m on c.start_date <= m.period_end
                 and (c.end_date is null or c.end_date >= m.period_start)
), pay as (
    select s.staff_contract_id, s.period_id, s.month_no,
           case when s.last_day - s.first_day + 1 = s.days_in_month then s.full_month
                else round(s.full_month * (s.last_day - s.first_day + 1) / s.days_in_month, 2) end as base_pay,
           case when s.role_code = 'manager'
                then 5000.00 * (select count(*) from wins w
                                where w.club_id = s.employer_id
                                  and w.match_date between s.first_day and s.last_day)
                else 0 end as bonus_pay,
           case when s.employer_id = 304 and s.role_code = 'manager'
                 and s.end_date = date '2026-10-14' and s.period_id = 202610
                then 6000000.00 else 0 end as one_off_pay
    from spell s
)
select staff_contract_id, period_id, base_pay, bonus_pay, one_off_pay,
       round((base_pay + bonus_pay + one_off_pay) * 0.15, 2),
       make_date(2026, month_no, case when month_no = 12 then 23 else 25 end)
from pay
order by staff_contract_id, period_id;

-- ------------------------------------------------------------------
-- 3. Transfers from the organiser to clubs
-- ------------------------------------------------------------------

insert into internal_transfer (transfer_ref, transfer_type, payer_id, receiver_id, fixture_id, recognised_on, amount, paid_on)
select 'VL2026-BC-' || a.club_id, 'broadcast_distribution', 1, a.club_id, null,
       p.recognised_on, a.allocated_amount, p.payment_date
from v_broadcast_allocation a
join broadcast_policy p on p.season_id = a.season_id
where a.allocated_amount > 0
order by a.club_id;

insert into internal_transfer (transfer_ref, transfer_type, payer_id, receiver_id, fixture_id, recognised_on, amount, paid_on)
select 'VL2026-VH-' || f.fixture_id, 'venue_hire', 1, c.club_id, f.fixture_id,
       f.match_date, 1500000.00, date '2026-12-21'
from fixture f
join club c on c.home_stadium_id = f.stadium_id
where f.is_neutral;

commit;

-- Refresh planner statistics after the load. Safe to run at any time.
analyze;
