-- =====================================================================
-- Victors League - The Business of Football
-- File 07: views and functions
--
-- 1 early-lesson views   2 sporting views   3 finance views
-- 4 entitlement   5 report views   6 settlement functions   7 checks
--
-- Views hold no data of their own. Nothing here pays anyone until a
-- settlement function is called.
-- =====================================================================

begin;

set local search_path = vl;

-- ------------------------------------------------------------------
-- 1. Early-lesson views (small, no advanced answers inside)
-- ------------------------------------------------------------------

create view v_club_directory as
select c.club_id, c.club_code, c.club_name, n.country_name, c.city, c.founded_year,
       s.stadium_name as home_stadium, c.contact_email
from club c
join country n on n.country_id = c.country_id
join stadium s on s.stadium_id = c.home_stadium_id;
comment on view v_club_directory is 'Source view. One row per club (32). Combines club, country and stadium. First used in D01-Q01.';

create view v_club_disclosure as
select c.club_id, c.club_name, n.country_name, d.financial_year,
       d.disclosed_revenue, d.disclosed_operating_expenses, d.audit_status
from club_annual_disclosure d
join club c on c.club_id = d.club_id
join country n on n.country_id = c.country_id;
comment on view v_club_disclosure is 'Source view. One row per club per filed year. First used in D02-Q01.';

create view v_match_attendance as
select f.fixture_id, f.match_date, f.stage_code, f.is_neutral,
       case when f.is_neutral then null else f.home_club_id end as host_club_id,
       case when f.is_neutral then null else c.club_name end    as host_club_name,
       s.stadium_id, s.stadium_name, s.nominal_capacity, f.usable_capacity,
       a.turnstile_attendance
from attendance a
join fixture f on f.fixture_id = a.fixture_id
join stadium s on s.stadium_id = f.stadium_id
join club c    on c.club_id = f.home_club_id
where f.fixture_status = 'completed';
comment on view v_match_attendance is 'Source view. One row per completed match. The neutral final has no host club. First used in D03-Q04.';

create view v_player_contract as
select pc.player_contract_id, p.player_id, p.player_name, p.date_of_birth,
       p.position_code, pp.position_name, c.club_id, c.club_name,
       pc.start_date, pc.end_date, pc.contract_type, pc.annual_base_salary
from player_contract pc
join player p           on p.player_id = pc.player_id
join player_position pp on pp.position_code = p.position_code
join club c             on c.club_id = pc.club_id;
comment on view v_player_contract is 'Source view. One row per contract, not per player: filter by date to get a squad. First used in D04-Q01.';

create view v_staff_contract as
select sc.staff_contract_id, s.staff_id, s.staff_name, sc.employer_id, e.entity_name as employer_name,
       sc.role_code, r.role_name, r.department, sc.job_title, sc.start_date, sc.end_date,
       sc.annual_base_salary
from staff_contract sc
join staff_member s on s.staff_id = sc.staff_id
join staff_role r   on r.role_code = sc.role_code
join entity e       on e.entity_id = sc.employer_id;
comment on view v_staff_contract is 'Source view. One row per staff contract. First used in D04-Q05.';

-- ------------------------------------------------------------------
-- 2. Derived sporting views and as-of functions
-- ------------------------------------------------------------------

create function fixture_as_of(p_as_of date)
returns table (
    fixture_id integer, stage_code text, group_code char(1), matchday smallint,
    tie_id integer, leg_no smallint, match_date date,
    home_club_id integer, away_club_id integer, status_as_of text,
    home_goals smallint, away_goals smallint
)
language sql stable
as $$
    select f.fixture_id, f.stage_code, f.group_code, f.matchday, f.tie_id, f.leg_no, f.match_date,
           case when t.tie_id is null or t.sides_confirmed_on <= p_as_of then f.home_club_id end,
           case when t.tie_id is null or t.sides_confirmed_on <= p_as_of then f.away_club_id end,
           case when f.match_date <= p_as_of then 'completed' else 'scheduled' end,
           case when f.match_date <= p_as_of then r.home_goals end,
           case when f.match_date <= p_as_of then r.away_goals end
    from vl.fixture f
    left join vl.knockout_tie t   on t.tie_id = f.tie_id
    left join vl.fixture_result r on r.fixture_id = f.fixture_id
$$;
comment on function fixture_as_of(date) is 'The fixture list as it looked at the end of a date (inclusive). Hides later scores and undecided knockout sides. Changes nothing.';

create view v_match_side as
select f.fixture_id, f.season_id, f.stage_code, f.group_code, f.tie_id, f.match_date,
       f.home_club_id as club_id, f.away_club_id as opponent_id, 'home'::text as side,
       r.home_goals as goals_for, r.away_goals as goals_against,
       r.home_shootout as shootout_for, r.away_shootout as shootout_against
from fixture f join fixture_result r on r.fixture_id = f.fixture_id
where f.fixture_status = 'completed'
union all
select f.fixture_id, f.season_id, f.stage_code, f.group_code, f.tie_id, f.match_date,
       f.away_club_id, f.home_club_id, 'away'::text,
       r.away_goals, r.home_goals, r.away_shootout, r.home_shootout
from fixture f join fixture_result r on r.fixture_id = f.fixture_id
where f.fixture_status = 'completed';
comment on view v_match_side is 'Derived. Two rows per completed match, one for each club, with goals from that club''s side.';

create function group_standing_as_of(p_as_of date)
returns table (
    season_id smallint, group_code char(1), group_position integer, club_id integer,
    played integer, won integer, drawn integer, lost integer,
    goals_for integer, goals_against integer, goal_difference integer, points integer,
    draw_order smallint, decided_by_lot boolean
)
language sql stable
as $$
    with totals as (
        select e.season_id, e.group_code, e.club_id, e.draw_order,
               count(m.fixture_id)::integer as played,
               (count(*) filter (where m.goals_for > m.goals_against))::integer as won,
               (count(*) filter (where m.goals_for = m.goals_against))::integer as drawn,
               (count(*) filter (where m.goals_for < m.goals_against))::integer as lost,
               coalesce(sum(m.goals_for), 0)::integer as goals_for,
               coalesce(sum(m.goals_against), 0)::integer as goals_against
        from vl.season_entry e
        left join vl.v_match_side m
          on m.season_id = e.season_id and m.club_id = e.club_id
         and m.stage_code = 'GROUP' and m.match_date <= p_as_of
        group by e.season_id, e.group_code, e.club_id, e.draw_order
    ), scored as (
        select t.*, t.goals_for - t.goals_against as gd, t.won * 3 + t.drawn as pts
        from totals t
    )
    select s.season_id, s.group_code,
           (row_number() over (partition by s.season_id, s.group_code
                               order by s.pts desc, s.gd desc, s.goals_for desc, s.draw_order))::integer,
           s.club_id, s.played, s.won, s.drawn, s.lost, s.goals_for, s.goals_against,
           s.gd, s.pts, s.draw_order,
           count(*) over (partition by s.season_id, s.group_code, s.pts, s.gd, s.goals_for) > 1
    from scored s
$$;
comment on function group_standing_as_of(date) is 'Group tables at the end of a date. Every entrant appears, including clubs yet to play.';

create view v_group_standing as
select g.*
from season s
cross join lateral group_standing_as_of(s.settlement_date) g
where g.season_id = s.season_id;
comment on view v_group_standing is 'Derived. Final group tables, one row per club (32).';

create view v_knockout_tie_result as
with sides as (
    select t.tie_id, t.season_id, t.stage_code, t.slot_no, t.side_1_club_id, t.side_2_club_id,
           s.legs, count(m.fixture_id) as legs_played,
           sum(m.goals_for)        as side_1_goals,
           sum(m.goals_against)    as side_2_goals,
           max(m.shootout_for)     as side_1_shootout,
           max(m.shootout_against) as side_2_shootout
    from knockout_tie t
    join stage s on s.stage_code = t.stage_code
    left join v_match_side m on m.tie_id = t.tie_id and m.club_id = t.side_1_club_id
    group by t.tie_id, t.season_id, t.stage_code, t.slot_no, t.side_1_club_id, t.side_2_club_id, s.legs
), decided as (
    select sides.*,
           case when legs_played < legs then null
                when side_1_goals > side_2_goals then side_1_club_id
                when side_2_goals > side_1_goals then side_2_club_id
                when side_1_shootout > side_2_shootout then side_1_club_id
                when side_2_shootout > side_1_shootout then side_2_club_id
           end as winner_club_id
    from sides
)
select d.*,
       case when winner_club_id = side_1_club_id then side_2_club_id
            when winner_club_id = side_2_club_id then side_1_club_id end as loser_club_id,
       winner_club_id is not null and side_1_goals = side_2_goals as decided_by_shootout
from decided d;
comment on view v_knockout_tie_result is 'Derived. One row per knockout tie (15) with aggregate goals, shootout and winner. Shootout goals are never in the aggregate.';

-- ------------------------------------------------------------------
-- 3. Derived finance views: the common reporting surface
-- ------------------------------------------------------------------

create view v_contract_recognition as
with terms as (
    select c.*,
           (extract(year from end_date)::integer * 12 + extract(month from end_date)::integer)
         - (extract(year from start_date)::integer * 12 + extract(month from start_date)::integer) + 1
             as term_months
    from commercial_contract c
), months as (
    select t.contract_id, t.owner_id, t.partner_id, t.category_code, t.total_value, t.term_months,
           p.period_id, p.period_status, p.close_date,
           (extract(year from p.period_start)::integer * 12 + extract(month from p.period_start)::integer)
         - (extract(year from t.start_date)::integer * 12 + extract(month from t.start_date)::integer) + 1
             as month_no
    from terms t
    join reporting_period p on p.period_start between t.start_date and t.end_date
)
select contract_id, owner_id, partner_id, category_code, period_id, period_status, close_date,
       round(total_value * month_no / term_months, 2)
     - round(total_value * (month_no - 1) / term_months, 2) as amount
from months;
comment on view v_contract_recognition is 'Derived. One row per contract per month: even monthly recognition. Differences of cumulative rounding make the months of a whole term add up to the contract value exactly. A contract with months outside reporting_period has no rows for them, so its rows add up to less. Includes future months, flagged by period_status.';

create view v_broadcast_allocation as
with weights as (
    select g.season_id, g.club_id, g.points,
           sum(g.points) over (partition by g.season_id) as all_points,
           count(*) over (partition by g.season_id) as clubs,
           round(p.pool_amount * p.equal_share_pct / 100, 2) as equal_pot,
           p.pool_amount
    from v_group_standing g
    join broadcast_policy p on p.season_id = g.season_id
), raw as (
    select w.*,
           equal_pot / clubs as equal_raw,
           (pool_amount - equal_pot) * points / all_points as merit_raw
    from weights w
), floored as (
    select r.*, trunc(equal_raw + merit_raw, 2) as floor_amount,
           (equal_raw + merit_raw) - trunc(equal_raw + merit_raw, 2) as remainder
    from raw r
), ranked as (
    select f.*,
           row_number() over (partition by season_id order by remainder desc, club_id) as remainder_rank,
           round((pool_amount - sum(floor_amount) over (partition by season_id)) * 100) as pennies_left
    from floored f
)
select season_id, club_id, points,
       round(equal_raw, 6) as equal_share_unrounded,
       round(merit_raw, 6) as merit_share_unrounded,
       floor_amount + case when remainder_rank <= pennies_left then 0.01 else 0 end as allocated_amount,
       remainder_rank <= pennies_left as received_residual_penny
from ranked;
comment on view v_broadcast_allocation is 'Derived. One row per club. Truncate to pence, then give leftover pennies to the largest remainders, lowest club_id first on a tie.';

create view v_income_recognised as
select 'commercial_contract'::text as source_table, r.contract_id || ':' || r.period_id as source_key,
       r.owner_id, r.category_code, 'external'::text as movement_class,
       r.period_id, r.close_date as recognised_on, null::integer as fixture_id, r.amount
from v_contract_recognition r
where r.period_status = 'closed'
union all
select 'club_monthly_income', i.club_id || ':' || i.period_id || ':' || i.category_code,
       i.club_id, i.category_code, 'external', i.period_id, p.close_date, null, i.amount
from club_monthly_income i
join reporting_period p on p.period_id = i.period_id
union all
select 'ticket_sale', t.fixture_id || ':' || t.ticket_category_code,
       f.ticket_owner_id, 'ticketing', 'external', p.period_id, f.match_date, f.fixture_id,
       (t.tickets_sold - t.tickets_refunded) * t.unit_price
from ticket_sale t
join fixture f on f.fixture_id = t.fixture_id and f.fixture_status = 'completed'
join reporting_period p on f.match_date between p.period_start and p.period_end
union all
select 'internal_transfer', x.transfer_ref, x.receiver_id, y.income_category_code, y.movement_class,
       p.period_id, x.recognised_on, x.fixture_id, x.amount
from internal_transfer x
join transfer_type y on y.transfer_type = x.transfer_type
join reporting_period p on x.recognised_on between p.period_start and p.period_end
union all
select 'settlement_obligation', b.batch_ref || ':' || o.club_id, o.club_id,
       y.income_category_code, y.movement_class, p.period_id, b.approved_on, null, o.net_amount
from settlement_obligation o
join settlement_batch b on b.batch_id = o.batch_id
                       and b.batch_status in ('approved', 'partially_paid', 'paid')
join transfer_type y on y.transfer_type = 'prize_award'
join reporting_period p on b.approved_on between p.period_start and p.period_end;
comment on view v_income_recognised is 'Derived. One row per recognised income event, positive GBP, with its owner and source key. Prizes appear only after a batch is approved.';

create view v_expense_recognised as
select 'expense'::text as source_table, e.expense_ref as source_key,
       e.owner_id, e.category_code, 'external'::text as movement_class,
       p.period_id, e.expense_date as recognised_on, e.fixture_id, e.amount
from expense e
join reporting_period p on e.expense_date between p.period_start and p.period_end
union all
select 'player_payroll', y.player_contract_id || ':' || y.period_id,
       c.club_id, 'player_wages', 'external', y.period_id, p.close_date, null,
       y.base_pay + y.bonus_pay + y.one_off_pay + y.employer_cost
from player_payroll y
join player_contract c on c.player_contract_id = y.player_contract_id
join reporting_period p on p.period_id = y.period_id
union all
select 'staff_payroll', y.staff_contract_id || ':' || y.period_id,
       c.employer_id, 'staff_wages', 'external', y.period_id, p.close_date, null,
       y.base_pay + y.bonus_pay + y.one_off_pay + y.employer_cost
from staff_payroll y
join staff_contract c on c.staff_contract_id = y.staff_contract_id
join reporting_period p on p.period_id = y.period_id
union all
select 'fixture_official', o.fixture_id || ':' || o.official_role,
       1, 'official_fees', 'external', p.period_id, f.match_date, f.fixture_id, o.fee_amount
from fixture_official o
join fixture f on f.fixture_id = o.fixture_id and f.fixture_status = 'completed'
join reporting_period p on f.match_date between p.period_start and p.period_end
union all
select 'internal_transfer', x.transfer_ref, x.payer_id, y.expense_category_code, y.movement_class,
       p.period_id, x.recognised_on, x.fixture_id, x.amount
from internal_transfer x
join transfer_type y on y.transfer_type = x.transfer_type
join reporting_period p on x.recognised_on between p.period_start and p.period_end
union all
select 'settlement_obligation', b.batch_ref || ':' || o.club_id, 1,
       y.expense_category_code, y.movement_class, p.period_id, b.approved_on, null, o.net_amount
from settlement_obligation o
join settlement_batch b on b.batch_id = o.batch_id
                       and b.batch_status in ('approved', 'partially_paid', 'paid')
join transfer_type y on y.transfer_type = 'prize_award'
join reporting_period p on b.approved_on between p.period_start and p.period_end;
comment on view v_expense_recognised is 'Derived. One row per recognised cost event, positive GBP, with its owner and source key.';

create view v_finance_movement as
select 'income'::text as direction, i.source_table, i.source_key, i.owner_id, i.category_code,
       i.movement_class, i.period_id, i.recognised_on, i.fixture_id,
       coalesce(f.stage_code, 'UNALLOCATED') as stage_code, i.amount as signed_amount
from v_income_recognised i
left join fixture f on f.fixture_id = i.fixture_id
union all
select 'expense', e.source_table, e.source_key, e.owner_id, e.category_code,
       e.movement_class, e.period_id, e.recognised_on, e.fixture_id,
       coalesce(f.stage_code, 'UNALLOCATED'), -e.amount
from v_expense_recognised e
left join fixture f on f.fixture_id = e.fixture_id;
comment on view v_finance_movement is 'Derived. The common reporting surface: income positive, cost negative. Sum of external and operating_transfer = operating result; add distribution for the post-distribution result.';

create view v_cash_movement as
select 'receipt'::text as source_table, r.receipt_ref as source_key, r.receiver_id as owner_id,
       r.received_on as cash_date, r.amount as signed_amount
from receipt r
union all
select 'club_monthly_income', i.club_id || ':' || i.period_id || ':' || i.category_code,
       i.club_id, p.close_date, i.amount
from club_monthly_income i join reporting_period p on p.period_id = i.period_id
union all
select 'ticket_sale', t.fixture_id || ':' || t.ticket_category_code, f.ticket_owner_id, f.match_date,
       (t.tickets_sold - t.tickets_refunded) * t.unit_price
from ticket_sale t join fixture f on f.fixture_id = t.fixture_id and f.fixture_status = 'completed'
union all
select 'expense_payment', y.payment_ref, e.owner_id, y.paid_on, -y.amount
from expense_payment y join expense e on e.expense_id = y.expense_id
union all
select 'player_payroll', y.player_contract_id || ':' || y.period_id, c.club_id, y.paid_on,
       -(y.base_pay + y.bonus_pay + y.one_off_pay + y.employer_cost)
from player_payroll y join player_contract c on c.player_contract_id = y.player_contract_id
union all
select 'staff_payroll', y.staff_contract_id || ':' || y.period_id, c.employer_id, y.paid_on,
       -(y.base_pay + y.bonus_pay + y.one_off_pay + y.employer_cost)
from staff_payroll y join staff_contract c on c.staff_contract_id = y.staff_contract_id
union all
select 'fixture_official', o.fixture_id || ':' || o.official_role, 1, o.paid_on, -o.fee_amount
from fixture_official o where o.paid_on is not null
union all
select 'internal_transfer', x.transfer_ref || ':in', x.receiver_id, x.paid_on, x.amount
from internal_transfer x where x.paid_on is not null
union all
select 'internal_transfer', x.transfer_ref || ':out', x.payer_id, x.paid_on, -x.amount
from internal_transfer x where x.paid_on is not null
union all
select 'settlement_payment', y.payment_ref || ':in', o.club_id, y.paid_on, y.amount
from settlement_payment y join settlement_obligation o on o.obligation_id = y.obligation_id
union all
select 'settlement_payment', y.payment_ref || ':out', 1, y.paid_on, -y.amount
from settlement_payment y;
comment on view v_cash_movement is 'Derived. One row per cash event per entity, dated when the cash moved. Start from opening_cash and use 2026 dates only.';

create view v_funding_headroom as
select s.season_id, s.settlement_date as as_of_date,
       oc.amount as opening_cash, c.cash_in, c.cash_out_before_prizes,
       oc.amount + c.cash_in - c.cash_out_before_prizes as cash_before_prizes,
       u.unpaid_costs, a.amount as liquidity_reserve,
       oc.amount + c.cash_in - c.cash_out_before_prizes - u.unpaid_costs - a.amount as funding_headroom
from season s
join opening_cash oc on oc.entity_id = 1
join funding_assumption a on a.season_id = s.season_id and a.assumption_code = 'liquidity_reserve'
cross join lateral (
    select coalesce(sum(m.signed_amount) filter (where m.signed_amount > 0), 0) as cash_in,
           coalesce(-sum(m.signed_amount) filter (where m.signed_amount < 0), 0) as cash_out_before_prizes
    from v_cash_movement m
    where m.owner_id = 1 and m.source_table <> 'settlement_payment'
      and m.cash_date between oc.as_of_date and s.settlement_date
) c
cross join lateral (
    select (select coalesce(sum(e.amount), 0) from v_expense_recognised e
            where e.owner_id = 1 and e.source_table <> 'settlement_obligation'
              and e.recognised_on <= s.settlement_date)
         - c.cash_out_before_prizes as unpaid_costs
) u;
comment on view v_funding_headroom is 'Derived. One row per season: cash the organiser can commit to prizes after unpaid costs and the reserve. Does not net off prizes already paid.';

-- ------------------------------------------------------------------
-- 4. Entitlement (read-only; never writes a payment)
-- ------------------------------------------------------------------

create view v_award_trigger as
select e.season_id, e.club_id, 'entry'::text as trigger_event,
       e.entry_id::text as trigger_key, null::integer as fixture_id
from season_entry e where e.entry_status = 'eligible'
union all
select m.season_id, m.club_id,
       case when m.goals_for > m.goals_against then 'group_win' else 'group_draw' end,
       m.fixture_id::text, m.fixture_id
from v_match_side m
where m.stage_code = 'GROUP' and m.goals_for >= m.goals_against
union all
select g.season_id, g.club_id, 'group_qualified', 'GROUP', null
from v_group_standing g where g.group_position <= 2
union all
select m.season_id, m.club_id, lower(m.stage_code) || '_appearance', m.stage_code, null
from v_match_side m
where m.stage_code in ('R16', 'QF', 'SF')
group by m.season_id, m.club_id, m.stage_code
union all
select t.season_id, x.club_id, x.trigger_event, 'FINAL', null
from v_knockout_tie_result t
cross join lateral (values (t.winner_club_id, 'champion'), (t.loser_club_id, 'runner_up'))
    as x (club_id, trigger_event)
where t.stage_code = 'FINAL' and t.winner_club_id is not null;
comment on view v_award_trigger is 'Derived. One row per award earned on the pitch, before pricing. Grouping by stage stops two legs paying twice.';

create view v_entitlement_component as
select a.season_id, r.ruleset_id, a.club_id, a.trigger_event, a.trigger_key, a.fixture_id,
       p.award_group, p.amount
from v_award_trigger a
join prize_ruleset r on r.season_id = a.season_id and r.status = 'approved'
join prize_rule p    on p.ruleset_id = r.ruleset_id and p.trigger_event = a.trigger_event;
comment on view v_entitlement_component is 'Derived. One row per priced award under the approved ruleset.';

create view v_club_entitlement as
select c.season_id, c.ruleset_id, c.club_id, c.gross_amount,
       coalesce(a.adjustment_amount, 0) as adjustment_amount,
       c.gross_amount + coalesce(a.adjustment_amount, 0) as net_amount
from (select season_id, ruleset_id, club_id, sum(amount) as gross_amount
      from v_entitlement_component group by season_id, ruleset_id, club_id) c
left join (select season_id, club_id, sum(amount) as adjustment_amount
           from prize_adjustment where status = 'approved'
           group by season_id, club_id) a
  on a.season_id = c.season_id and a.club_id = c.club_id;
comment on view v_club_entitlement is 'Derived. One row per club: gross award, approved adjustments, net. Not an approval and not a payment.';

-- ------------------------------------------------------------------
-- 5. Report views
-- ------------------------------------------------------------------

create view v_club_financial_year as
with movement as (
    select m.owner_id, p.financial_year,
           sum(m.signed_amount) filter (where m.direction = 'income' and m.movement_class = 'external') as external_income,
           sum(m.signed_amount) filter (where m.direction = 'income' and m.movement_class = 'operating_transfer') as transfer_income,
           -sum(m.signed_amount) filter (where m.direction = 'expense' and m.movement_class <> 'distribution') as operating_costs,
           sum(m.signed_amount) filter (where m.movement_class = 'distribution') as distributions
    from v_finance_movement m
    join reporting_period p on p.period_id = m.period_id
    group by m.owner_id, p.financial_year
), missing as (
    select r.club_id, p.financial_year, count(*) as missing_months
    from club_return r
    join reporting_period p on p.period_id = r.period_id
    where r.return_status = 'missing'
    group by r.club_id, p.financial_year
), years as (
    select distinct financial_year from reporting_period where period_status = 'closed'
)
select c.club_id, c.club_name, y.financial_year,
       coalesce(m.external_income, 0) as external_income,
       coalesce(m.transfer_income, 0) as transfer_income,
       m.operating_costs,
       coalesce(m.external_income, 0) + coalesce(m.transfer_income, 0) - m.operating_costs as operating_result,
       coalesce(m.distributions, 0) as distributions,
       coalesce(m.external_income, 0) + coalesce(m.transfer_income, 0) - m.operating_costs
           + coalesce(m.distributions, 0) as post_distribution_result,
       coalesce(x.missing_months, 0) as missing_months
from club c
cross join years y
left join movement m on m.owner_id = c.club_id and m.financial_year = y.financial_year
left join missing x  on x.club_id = c.club_id and x.financial_year = y.financial_year;
comment on view v_club_financial_year is 'Derived. One row per club per closed year. Costs and results are NULL for 2025 because no 2025 cost rows are held. missing_months above 0 means the income is incomplete.';

create view v_matchday_contribution as
select f.fixture_id, f.match_date, f.stage_code, f.stadium_id, f.ticket_owner_id, f.is_neutral,
       t.gross_receipts, t.refunds, t.gross_receipts - t.refunds as net_receipts,
       coalesce(x.match_costs, 0) as match_costs,
       t.gross_receipts - t.refunds - coalesce(x.match_costs, 0) as contribution,
       a.turnstile_attendance, f.usable_capacity,
       a.turnstile_attendance::numeric / f.usable_capacity as occupancy
from fixture f
join (select fixture_id, sum(tickets_sold * unit_price) as gross_receipts,
             sum(tickets_refunded * unit_price) as refunds
      from ticket_sale group by fixture_id) t on t.fixture_id = f.fixture_id
join attendance a on a.fixture_id = f.fixture_id
left join (select fixture_id, owner_id, sum(amount) as match_costs
           from expense where fixture_id is not null
           group by fixture_id, owner_id) x
  on x.fixture_id = f.fixture_id and x.owner_id = f.ticket_owner_id
where f.fixture_status = 'completed';
comment on view v_matchday_contribution is 'Derived. One row per completed match: the ticket owner''s net receipts less that owner''s costs for the match. Leaves out payroll, general overheads, officials and the visitors'' travel.';

create view v_final_classification as
with reached as (
    select m.season_id, m.club_id, max(s.stage_order) as stage_order
    from v_match_side m
    join stage s on s.stage_code = m.stage_code
    group by m.season_id, m.club_id
), placed as (
    select g.season_id, g.club_id, c.club_name, s.stage_code as highest_stage_code,
           s.stage_name as highest_stage, g.group_code, g.group_position,
           g.played, g.won, g.drawn, g.lost, g.goals_for, g.goals_against,
           g.goal_difference, g.points,
           case when f.winner_club_id = g.club_id then 1
                when f.loser_club_id = g.club_id then 2
                when s.stage_code = 'FINAL' then 1
                when s.stage_code = 'SF' then 3
                when s.stage_code = 'QF' then 5
                when s.stage_code = 'R16' then 9
                else 17 end as best_place,
           f.winner_club_id is not null as final_decided
    from v_group_standing g
    join club c    on c.club_id = g.club_id
    join reached r on r.season_id = g.season_id and r.club_id = g.club_id
    join stage s   on s.stage_order = r.stage_order
    left join v_knockout_tie_result f on f.season_id = g.season_id and f.stage_code = 'FINAL'
)
select p.season_id,
       row_number() over (partition by p.season_id
                          order by p.best_place, p.group_position, p.points desc,
                                   p.goal_difference desc, p.goals_for desc, p.club_id) as display_order,
       case p.best_place when 1 then case when p.final_decided then '1' else '1-2' end
                         when 2 then '2' when 3 then '3-4' when 5 then '5-8'
                         when 9 then '9-16' else '17-32' end as placement_band,
       case p.best_place when 1 then case when p.final_decided then 'Champion' else 'Finalist' end
                         when 2 then 'Runner-up' when 3 then 'Semi-finalist'
                         when 5 then 'Quarter-finalist' when 9 then 'Round of 16'
                         else 'Group stage' end as classification,
       p.club_id, p.club_name, p.highest_stage_code, p.highest_stage, p.group_code, p.group_position,
       p.played as group_played, p.won as group_won, p.drawn as group_drawn, p.lost as group_lost,
       p.goals_for as group_goals_for, p.goals_against as group_goals_against,
       p.goal_difference as group_goal_difference, p.points as group_points
from placed p;
comment on view v_final_classification is 'Derived. One row per club (32). Clubs sharing a placement_band finished level; display_order only fixes the print order.';

create view v_club_settlement as
with live as (
    select p.season_id, b.batch_id, b.batch_ref, b.batch_status
    from settlement_batch b
    join prize_pool p on p.pool_id = b.pool_id
    where b.batch_status <> 'cancelled'
), priced as (
    select l.season_id, o.club_id, k.trigger_event, k.amount
    from live l
    join settlement_obligation o on o.batch_id = l.batch_id
    join settlement_obligation_component k on k.obligation_id = o.obligation_id
    union all
    select e.season_id, e.club_id, e.trigger_event, e.amount
    from v_entitlement_component e
    where not exists (select 1 from live l where l.season_id = e.season_id)
), award as (
    select season_id, club_id, sum(amount) as gross,
           coalesce(sum(amount) filter (where trigger_event = 'entry'), 0) as participation,
           coalesce(sum(amount) filter (where trigger_event = 'group_win'), 0) as group_wins,
           coalesce(sum(amount) filter (where trigger_event = 'group_draw'), 0) as group_draws,
           coalesce(sum(amount) filter (where trigger_event = 'group_qualified'), 0) as qualification,
           coalesce(sum(amount) filter (where trigger_event in
               ('r16_appearance', 'qf_appearance', 'sf_appearance')), 0) as stage_appearances,
           coalesce(sum(amount) filter (where trigger_event in ('runner_up', 'champion')), 0) as finalist
    from priced
    group by season_id, club_id
), adjustment as (
    select season_id, club_id,
           coalesce(sum(amount) filter (where status = 'approved'), 0) as approved_amount,
           coalesce(sum(amount) filter (where status = 'proposed'), 0) as pending_amount,
           string_agg(adjustment_ref || ': ' || reason, '; ' order by adjustment_ref)
               filter (where status = 'approved') as reasons
    from prize_adjustment
    group by season_id, club_id
), paid as (
    select obligation_id, sum(amount) as amount_paid
    from settlement_payment
    group by obligation_id
), amounts as (
    select w.season_id, w.club_id, w.gross, w.participation, w.group_wins, w.group_draws,
           w.qualification, w.stage_appearances, w.finalist,
           coalesce(o.adjustment_amount, j.approved_amount, 0) as adjustments,
           coalesce(o.net_amount, w.gross + coalesce(j.approved_amount, 0)) as net,
           coalesce(j.pending_amount, 0) as pending_adjustments, j.reasons,
           l.batch_ref, o.obligation_status, coalesce(y.amount_paid, 0) as amount_paid,
           coalesce(o.obligation_status in ('approved', 'partially_paid', 'paid'), false) as is_approved
    from award w
    left join live l on l.season_id = w.season_id
    left join settlement_obligation o on o.batch_id = l.batch_id and o.club_id = w.club_id
    left join adjustment j on j.season_id = w.season_id and j.club_id = w.club_id
    left join paid y on y.obligation_id = o.obligation_id
)
select f.season_id, f.display_order, f.club_id, f.club_name, f.classification, f.placement_band,
       f.highest_stage, f.group_won, f.group_drawn, f.group_lost,
       a.participation, a.group_wins, a.group_draws, a.qualification, a.stage_appearances, a.finalist,
       a.gross as gross_entitlement, a.adjustments, a.reasons as adjustment_reasons,
       a.pending_adjustments, a.net as net_entitlement, a.batch_ref,
       case when a.is_approved then a.net else 0 end as approved_amount,
       case when a.is_approved then 0 else a.net end as unapproved_amount,
       a.amount_paid,
       case when a.is_approved then a.net - a.amount_paid else 0 end as outstanding,
       coalesce(a.obligation_status, 'not proposed') as payment_status
from v_final_classification f
join amounts a on a.season_id = f.season_id and a.club_id = f.club_id;
comment on view v_club_settlement is 'Derived. One row per club (32): awards, adjustments, approval, payment and balance. Uses frozen amounts once a batch exists, live entitlements before that.';

create view v_competition_dashboard as
with finance as (
    select s.season_id,
           coalesce(sum(m.signed_amount) filter (where m.direction = 'income' and m.movement_class <> 'distribution'), 0) as revenue,
           coalesce(-sum(m.signed_amount) filter (where m.direction = 'expense' and m.movement_class <> 'distribution'), 0) as operating_costs,
           coalesce(-sum(m.signed_amount) filter (where m.source_table = 'internal_transfer' and m.movement_class = 'distribution'), 0) as broadcast_distribution,
           coalesce(-sum(m.signed_amount) filter (where m.source_table = 'settlement_obligation'), 0) as prizes_recognised
    from season s
    join v_finance_movement m on m.owner_id = 1 and m.recognised_on between date_trunc('year', s.settlement_date::timestamp)::date and s.settlement_date
    group by s.season_id
), budget as (
    select b.season_id,
           sum(b.amount) filter (where c.direction = 'income') as revenue,
           sum(b.amount) filter (where c.direction = 'expense') as operating_costs
    from central_budget_line b
    join finance_category c on c.category_code = b.category_code
    group by b.season_id
), settled as (
    select season_id, sum(gross_entitlement) as gross, sum(adjustments) as adjustments,
           sum(net_entitlement) as net, sum(approved_amount) as approved,
           sum(unapproved_amount) as unapproved, sum(amount_paid) as paid,
           sum(outstanding) as outstanding
    from v_club_settlement
    group by season_id
)
select s.season_id, s.settlement_date as as_of_date, r.ruleset_ref,
       (select b.batch_ref from settlement_batch b
        where b.pool_id = p.pool_id and b.batch_status <> 'cancelled') as batch_ref,
       x.line_no, x.section, x.measure, x.amount
from season s
join finance f            on f.season_id = s.season_id
join budget g             on g.season_id = s.season_id
join settled t            on t.season_id = s.season_id
join v_funding_headroom h on h.season_id = s.season_id
join prize_pool p         on p.season_id = s.season_id
join prize_ruleset r      on r.season_id = s.season_id and r.status = 'approved'
join funding_assumption c on c.season_id = s.season_id and c.assumption_code = 'pool_ceiling'
cross join lateral (values
    (10, 'Operating', 'Revenue, budget', g.revenue),
    (11, 'Operating', 'Revenue, recognised', f.revenue),
    (12, 'Operating', 'Operating costs, budget', g.operating_costs),
    (13, 'Operating', 'Operating costs, recognised', f.operating_costs),
    (14, 'Operating', 'Operating surplus', f.revenue - f.operating_costs),
    (15, 'Operating', 'Broadcast distribution to clubs', f.broadcast_distribution),
    (16, 'Operating', 'Prize awards recognised', f.prizes_recognised),
    (17, 'Operating', 'Surplus after distributions',
         f.revenue - f.operating_costs - f.broadcast_distribution - f.prizes_recognised),
    (20, 'Cash', 'Cash before prizes', h.cash_before_prizes),
    (21, 'Cash', 'Unpaid operating costs', h.unpaid_costs),
    (22, 'Cash', 'Liquidity reserve', h.liquidity_reserve),
    (23, 'Cash', 'Funding headroom for prizes', h.funding_headroom),
    (24, 'Cash', 'Cash after prizes paid', h.cash_before_prizes - t.paid),
    (30, 'Prize pool', 'Pool ceiling', c.amount),
    (31, 'Prize pool', 'Approved pool', p.approved_amount),
    (32, 'Prize pool', 'Gross entitlement', t.gross),
    (33, 'Prize pool', 'Approved adjustments', t.adjustments),
    (34, 'Prize pool', 'Net entitlement', t.net),
    (35, 'Prize pool', 'Net entitlement not yet approved for payment', t.unapproved),
    (36, 'Prize pool', 'Net entitlement approved for payment', t.approved),
    (37, 'Prize pool', 'Prizes paid', t.paid),
    (38, 'Prize pool', 'Approved and still owed to clubs', t.outstanding),
    (39, 'Prize pool', 'Pool not allocated to any club', p.approved_amount - t.net)
) as x (line_no, section, measure, amount);
comment on view v_competition_dashboard is 'Derived. One row per organiser measure at the settlement date. The unallocated pool is a spare limit, not money owed to clubs.';

-- ------------------------------------------------------------------
-- 6. Settlement functions
--
-- The caller owns the transaction. Every failed check raises an error,
-- so nothing is left half done. All functions lock rows in one order:
-- pool, then batch, then obligations by club.
--
-- Error codes: VL100 wrong state, VL101 amounts changed, VL102 over the
-- pool limit, VL103 not enough cash, VL104 reference conflict,
-- VL105 not authorised.
-- ------------------------------------------------------------------

create function assert_settlement_valid(p_batch_id integer)
returns void
language plpgsql
set search_path = vl, pg_temp
as $$
declare
    l_season_id  smallint;
    l_ruleset_id integer;
    l_limit      numeric;
    l_total      numeric;
    l_headroom   numeric;
begin
    select p.season_id, b.ruleset_id, p.approved_amount
      into strict l_season_id, l_ruleset_id, l_limit
      from settlement_batch b
      join prize_pool p on p.pool_id = b.pool_id
     where b.batch_id = p_batch_id;

    if not exists (select 1 from prize_ruleset r
                   where r.ruleset_id = l_ruleset_id and r.status = 'approved') then
        raise exception 'The ruleset on this batch is not the approved one' using errcode = 'VL105';
    end if;

    -- Frozen awards must match a fresh calculation, in both directions.
    if exists (
        (select e.club_id, e.trigger_event, e.trigger_key, e.amount
           from v_entitlement_component e where e.season_id = l_season_id
         except
         select o.club_id, k.trigger_event, k.trigger_key, k.amount
           from settlement_obligation o
           join settlement_obligation_component k on k.obligation_id = o.obligation_id
          where o.batch_id = p_batch_id)
        union all
        (select o.club_id, k.trigger_event, k.trigger_key, k.amount
           from settlement_obligation o
           join settlement_obligation_component k on k.obligation_id = o.obligation_id
          where o.batch_id = p_batch_id
         except
         select e.club_id, e.trigger_event, e.trigger_key, e.amount
           from v_entitlement_component e where e.season_id = l_season_id)
    ) then
        raise exception 'The frozen awards no longer match the results and rules' using errcode = 'VL101';
    end if;

    if exists (
        select 1
          from (select * from settlement_obligation where batch_id = p_batch_id) o
          full join (select * from v_club_entitlement where season_id = l_season_id) e
            on e.club_id = o.club_id
         where o.club_id is null or e.club_id is null
            or o.gross_amount <> e.gross_amount
            or o.adjustment_amount <> e.adjustment_amount
            or o.net_amount <> e.net_amount
    ) then
        raise exception 'An obligation no longer matches the calculated entitlement' using errcode = 'VL101';
    end if;

    select sum(o.net_amount) into l_total from settlement_obligation o where o.batch_id = p_batch_id;
    if l_total > l_limit then
        raise exception 'Batch total % is over the approved pool %', l_total, l_limit using errcode = 'VL102';
    end if;

    select h.funding_headroom into l_headroom from v_funding_headroom h where h.season_id = l_season_id;
    if l_headroom is null or l_total > l_headroom then
        raise exception 'Batch total % is over the available cash %', l_total, l_headroom using errcode = 'VL103';
    end if;
end;
$$;
comment on function assert_settlement_valid(integer) is 'Raises an error if a batch no longer matches the results, the approved rules, the pool limit or the available cash.';

create function propose_settlement(p_batch_ref text, p_calculation_date date, p_actor text)
returns table (outcome text, payee_count integer, total_amount numeric)
language plpgsql
set search_path = vl, pg_temp
as $$
declare
    l_season_id  smallint;
    l_pool_id    integer;
    l_ruleset_id integer;
    l_batch      settlement_batch%rowtype;
    l_batch_id   integer;
    l_count      integer;
    l_total      numeric;
    l_bad_club   integer;
begin
    select s.season_id, p.pool_id into l_season_id, l_pool_id
      from season s
      join prize_pool p on p.season_id = s.season_id
     where s.end_date <= p_calculation_date
     order by s.end_date desc
     limit 1;
    if l_pool_id is null then
        raise exception 'No finished season with a prize pool on %', p_calculation_date using errcode = 'VL100';
    end if;

    perform 1 from prize_pool p
      where p.pool_id = l_pool_id and p.pool_status = 'approved' for update;
    if not found then
        raise exception 'The prize pool is not approved' using errcode = 'VL105';
    end if;

    select b.* into l_batch from settlement_batch b where b.batch_ref = p_batch_ref;
    if found then
        if l_batch.batch_status = 'cancelled' or l_batch.calculation_date <> p_calculation_date then
            raise exception 'Reference % is already used by another batch', p_batch_ref using errcode = 'VL104';
        end if;
        select count(*)::integer, sum(o.net_amount) into l_count, l_total
          from settlement_obligation o where o.batch_id = l_batch.batch_id;
        return query select 'already_proposed'::text, l_count, l_total;
        return;
    end if;

    if exists (select 1 from settlement_batch b
               where b.pool_id = l_pool_id and b.batch_status <> 'cancelled') then
        raise exception 'This pool already has a live batch' using errcode = 'VL104';
    end if;
    if exists (select 1 from fixture f
               where f.season_id = l_season_id and f.fixture_status = 'scheduled') then
        raise exception 'The season still has matches to play' using errcode = 'VL100';
    end if;

    select r.ruleset_id into l_ruleset_id
      from prize_ruleset r where r.season_id = l_season_id and r.status = 'approved';
    if l_ruleset_id is null then
        raise exception 'The season has no approved ruleset' using errcode = 'VL105';
    end if;

    select e.club_id into l_bad_club
      from v_club_entitlement e
     where e.season_id = l_season_id and e.net_amount < 0
     order by e.club_id limit 1;
    if l_bad_club is not null then
        raise exception 'Deductions for club % are larger than its awards', l_bad_club using errcode = 'VL105';
    end if;

    insert into settlement_batch (batch_ref, pool_id, ruleset_id, calculation_date, proposed_by)
    values (p_batch_ref, l_pool_id, l_ruleset_id, p_calculation_date, p_actor)
    returning settlement_batch.batch_id into l_batch_id;

    insert into settlement_obligation (batch_id, club_id, gross_amount, adjustment_amount, net_amount)
    select l_batch_id, e.club_id, e.gross_amount, e.adjustment_amount, e.net_amount
      from v_club_entitlement e
     where e.season_id = l_season_id
     order by e.club_id;

    insert into settlement_obligation_component (obligation_id, trigger_event, trigger_key, fixture_id, amount)
    select o.obligation_id, k.trigger_event, k.trigger_key, k.fixture_id, k.amount
      from settlement_obligation o
      join v_entitlement_component k on k.club_id = o.club_id and k.season_id = l_season_id
     where o.batch_id = l_batch_id;

    perform assert_settlement_valid(l_batch_id);

    select count(*)::integer, sum(o.net_amount) into l_count, l_total
      from settlement_obligation o where o.batch_id = l_batch_id;
    insert into settlement_event (batch_id, event_type, event_on, actor, detail)
    values (l_batch_id, 'proposed', p_calculation_date, p_actor,
            l_count || ' obligations, net ' || l_total);
    return query select 'proposed'::text, l_count, l_total;
end;
$$;
comment on function propose_settlement(text, date, text) is 'Freezes every club''s entitlement into a new batch. Pays nothing. The same reference again changes nothing.';

create function approve_settlement(p_batch_ref text, p_approved_on date, p_actor text)
returns table (outcome text, payee_count integer, total_amount numeric)
language plpgsql
set search_path = vl, pg_temp
as $$
declare
    l_batch settlement_batch%rowtype;
    l_count integer;
    l_total numeric;
begin
    perform 1 from prize_pool p
      where p.pool_id = (select b.pool_id from settlement_batch b where b.batch_ref = p_batch_ref)
      for update;
    select b.* into l_batch from settlement_batch b where b.batch_ref = p_batch_ref for update;
    if not found then
        raise exception 'No batch with reference %', p_batch_ref using errcode = 'VL104';
    end if;
    perform 1 from settlement_obligation o
      where o.batch_id = l_batch.batch_id order by o.club_id for update;

    select count(*)::integer, sum(o.net_amount) into l_count, l_total
      from settlement_obligation o where o.batch_id = l_batch.batch_id;

    if l_batch.batch_status in ('approved', 'partially_paid', 'paid') then
        return query select 'already_approved'::text, l_count, l_total;
        return;
    elsif l_batch.batch_status <> 'proposed' then
        raise exception 'Batch % is %, so it cannot be approved', p_batch_ref, l_batch.batch_status
            using errcode = 'VL100';
    end if;
    if p_actor = l_batch.proposed_by then
        raise exception 'The person who proposed a batch cannot approve it' using errcode = 'VL105';
    end if;

    perform assert_settlement_valid(l_batch.batch_id);

    update settlement_batch b
       set batch_status = 'approved', approved_by = p_actor, approved_on = p_approved_on
     where b.batch_id = l_batch.batch_id;
    update settlement_obligation o set obligation_status = 'approved'
     where o.batch_id = l_batch.batch_id;
    insert into settlement_event (batch_id, event_type, event_on, actor, detail)
    values (l_batch.batch_id, 'approved', p_approved_on, p_actor,
            l_count || ' obligations, net ' || l_total);
    return query select 'approved'::text, l_count, l_total;
end;
$$;
comment on function approve_settlement(text, date, text) is 'Approves a proposed batch after checking it again. The approver must differ from the proposer.';

create function settle_batch(p_batch_ref text, p_paid_on date, p_actor text)
returns table (outcome text, payee_count integer, total_amount numeric)
language plpgsql
set search_path = vl, pg_temp
as $$
declare
    l_batch settlement_batch%rowtype;
    l_count integer;
    l_total numeric;
begin
    perform 1 from prize_pool p
      where p.pool_id = (select b.pool_id from settlement_batch b where b.batch_ref = p_batch_ref)
      for update;
    -- Read the state only after the lock, so a second session sees the first one's work.
    select b.* into l_batch from settlement_batch b where b.batch_ref = p_batch_ref for update;
    if not found then
        raise exception 'No batch with reference %', p_batch_ref using errcode = 'VL104';
    end if;
    perform 1 from settlement_obligation o
      where o.batch_id = l_batch.batch_id order by o.club_id for update;

    if l_batch.batch_status = 'paid' then
        return query select 'already_settled'::text, 0, 0.00::numeric;
        return;
    elsif l_batch.batch_status not in ('approved', 'partially_paid') then
        raise exception 'Batch % is %, so it cannot be paid', p_batch_ref, l_batch.batch_status
            using errcode = 'VL100';
    end if;
    if p_paid_on < l_batch.approved_on then
        raise exception 'Payment date % is before approval on %', p_paid_on, l_batch.approved_on
            using errcode = 'VL105';
    end if;

    perform assert_settlement_valid(l_batch.batch_id);

    with balance as (
        select o.obligation_id, o.club_id,
               o.net_amount - coalesce(sum(y.amount), 0) as amount_due,
               coalesce(max(y.instalment_no), 0) + 1 as next_no
          from settlement_obligation o
          left join settlement_payment y on y.obligation_id = o.obligation_id
         where o.batch_id = l_batch.batch_id
         group by o.obligation_id, o.club_id, o.net_amount
    ), posted as (
        insert into settlement_payment (payment_ref, obligation_id, instalment_no, paid_on, amount, paid_by)
        select p_batch_ref || '-' || d.club_id || '-' || lpad(d.next_no::text, 2, '0'),
               d.obligation_id, d.next_no, p_paid_on, d.amount_due, p_actor
          from balance d
         where d.amount_due > 0
         order by d.club_id
        returning settlement_payment.amount
    )
    select count(*)::integer, coalesce(sum(t.amount), 0) into l_count, l_total from posted t;

    update settlement_obligation o set obligation_status = 'paid' where o.batch_id = l_batch.batch_id;
    update settlement_batch b set batch_status = 'paid' where b.batch_id = l_batch.batch_id;
    insert into settlement_event (batch_id, event_type, event_on, actor, detail)
    values (l_batch.batch_id, 'paid', p_paid_on, p_actor, l_count || ' payments, total ' || l_total);
    return query select 'settled'::text, l_count, l_total;
end;
$$;
comment on function settle_batch(text, date, text) is 'Pays every outstanding balance in an approved batch. Running it again pays nothing and returns already_settled.';

create function pay_obligation(p_batch_ref text, p_club_id integer, p_instalment_no integer,
                               p_amount numeric, p_paid_on date, p_actor text)
returns table (outcome text, payee_count integer, total_amount numeric)
language plpgsql
set search_path = vl, pg_temp
as $$
declare
    l_batch      settlement_batch%rowtype;
    l_obligation settlement_obligation%rowtype;
    l_payment    settlement_payment%rowtype;
    l_paid       numeric;
    l_next_no    integer;
    l_status     text;
begin
    perform 1 from prize_pool p
      where p.pool_id = (select b.pool_id from settlement_batch b where b.batch_ref = p_batch_ref)
      for update;
    select b.* into l_batch from settlement_batch b where b.batch_ref = p_batch_ref for update;
    if not found then
        raise exception 'No batch with reference %', p_batch_ref using errcode = 'VL104';
    end if;
    select o.* into l_obligation from settlement_obligation o
     where o.batch_id = l_batch.batch_id and o.club_id = p_club_id for update;
    if not found then
        raise exception 'Club % is not a payee in batch %', p_club_id, p_batch_ref using errcode = 'VL105';
    end if;

    select y.* into l_payment from settlement_payment y
     where y.obligation_id = l_obligation.obligation_id and y.instalment_no = p_instalment_no;
    if found then
        if l_payment.amount = p_amount and l_payment.paid_on = p_paid_on then
            return query select 'already_paid'::text, 0, 0.00::numeric;
            return;
        end if;
        raise exception 'Instalment % was already paid with different details', p_instalment_no
            using errcode = 'VL104';
    end if;

    if l_batch.batch_status not in ('approved', 'partially_paid') then
        raise exception 'Batch % is %, so it cannot be paid', p_batch_ref, l_batch.batch_status
            using errcode = 'VL100';
    end if;
    if p_paid_on < l_batch.approved_on then
        raise exception 'Payment date % is before approval on %', p_paid_on, l_batch.approved_on
            using errcode = 'VL105';
    end if;

    select coalesce(sum(y.amount), 0), coalesce(max(y.instalment_no), 0) + 1 into l_paid, l_next_no
      from settlement_payment y where y.obligation_id = l_obligation.obligation_id;
    if p_instalment_no is distinct from l_next_no then
        raise exception 'The next instalment number is %', l_next_no using errcode = 'VL104';
    end if;
    if p_amount is null or p_amount <= 0 or p_amount <> round(p_amount, 2) then
        raise exception 'The amount must be positive, in whole pence' using errcode = 'VL105';
    end if;
    if l_paid + p_amount > l_obligation.net_amount then
        raise exception 'This would pay club % more than it is owed', p_club_id using errcode = 'VL102';
    end if;

    perform assert_settlement_valid(l_batch.batch_id);

    insert into settlement_payment (payment_ref, obligation_id, instalment_no, paid_on, amount, paid_by)
    values (p_batch_ref || '-' || p_club_id || '-' || lpad(p_instalment_no::text, 2, '0'),
            l_obligation.obligation_id, p_instalment_no, p_paid_on, p_amount, p_actor);

    update settlement_obligation o
       set obligation_status = case when l_paid + p_amount = o.net_amount then 'paid' else 'partially_paid' end
     where o.obligation_id = l_obligation.obligation_id;
    select case when bool_and(o.obligation_status = 'paid') then 'paid' else 'partially_paid' end
      into l_status
      from settlement_obligation o where o.batch_id = l_batch.batch_id;
    update settlement_batch b set batch_status = l_status where b.batch_id = l_batch.batch_id;
    insert into settlement_event (batch_id, event_type, event_on, actor, detail)
    values (l_batch.batch_id, l_status, p_paid_on, p_actor,
            'Club ' || p_club_id || ', instalment ' || p_instalment_no || ', ' || p_amount);
    return query select 'instalment_paid'::text, 1, p_amount;
end;
$$;
comment on function pay_obligation(text, integer, integer, numeric, date, text) is 'Pays one agreed instalment to one club. Repeating the same instalment changes nothing; changing its amount is refused.';

create function cancel_settlement(p_batch_ref text, p_actor text)
returns table (outcome text, payee_count integer, total_amount numeric)
language plpgsql
set search_path = vl, pg_temp
as $$
declare
    l_batch settlement_batch%rowtype;
    l_count integer;
begin
    perform 1 from prize_pool p
      where p.pool_id = (select b.pool_id from settlement_batch b where b.batch_ref = p_batch_ref)
      for update;
    select b.* into l_batch from settlement_batch b where b.batch_ref = p_batch_ref for update;
    if not found then
        raise exception 'No batch with reference %', p_batch_ref using errcode = 'VL104';
    end if;
    if l_batch.batch_status = 'cancelled' then
        return query select 'already_cancelled'::text, 0, 0.00::numeric;
        return;
    elsif l_batch.batch_status not in ('proposed', 'approved') then
        raise exception 'Batch % has payments, so it cannot be cancelled', p_batch_ref using errcode = 'VL100';
    end if;
    perform 1 from settlement_obligation o
      where o.batch_id = l_batch.batch_id order by o.club_id for update;
    update settlement_obligation o set obligation_status = 'cancelled' where o.batch_id = l_batch.batch_id;
    get diagnostics l_count = row_count;
    update settlement_batch b set batch_status = 'cancelled' where b.batch_id = l_batch.batch_id;
    insert into settlement_event (batch_id, event_type, event_on, actor, detail)
    values (l_batch.batch_id, 'cancelled', coalesce(l_batch.approved_on, l_batch.calculation_date),
            p_actor, l_count || ' obligations cancelled');
    return query select 'cancelled'::text, l_count, 0.00::numeric;
end;
$$;
comment on function cancel_settlement(text, text) is 'Cancels a batch that has no payments. The event carries the batch''s own date, not the computer clock.';

-- ------------------------------------------------------------------
-- 7. Check suite
--
-- Each function returns check_name, status (pass, fail or skip) and
-- detail. checks/run_all_checks.sql runs them all and raises an error
-- if anything fails.
-- ------------------------------------------------------------------

create view v_control_total as
select 'goals_total'::text as control_name,
       (select sum(home_goals + away_goals) from fixture_result)::numeric as actual_value
union all select 'group_draws', (select count(*) from fixture f join fixture_result r on r.fixture_id = f.fixture_id
                                 where f.stage_code = 'GROUP' and r.home_goals = r.away_goals)
union all select 'attendance_total', (select sum(turnstile_attendance) from attendance)
union all select 'tickets_sold_total', (select sum(tickets_sold) from ticket_sale)
union all select 'ticket_net_receipts_total', (select sum((tickets_sold - tickets_refunded) * unit_price) from ticket_sale)
union all select 'final_net_receipts', (select sum((tickets_sold - tickets_refunded) * unit_price) from ticket_sale where fixture_id = 5001)
union all select 'official_fees_total', (select sum(fee_amount) from fixture_official)
union all select 'expense_total', (select sum(amount) from expense)
union all select 'expense_paid_total', (select sum(amount) from expense_payment)
union all select 'contract_value_total', (select sum(total_value) from commercial_contract)
union all select 'receipt_total', (select sum(amount) from receipt)
union all select 'club_monthly_income_total', (select sum(amount) from club_monthly_income)
union all select 'player_payroll_total', (select sum(base_pay + bonus_pay + one_off_pay + employer_cost) from player_payroll)
union all select 'staff_payroll_total', (select sum(base_pay + bonus_pay + one_off_pay + employer_cost) from staff_payroll)
union all select 'gross_awards_total', (select sum(gross_amount) from v_club_entitlement)
union all select 'net_entitlement_total', (select sum(net_amount) from v_club_entitlement)
union all select 'champion_club_id', (select winner_club_id from v_knockout_tie_result where stage_code = 'FINAL')
union all select 'runner_up_club_id', (select loser_club_id from v_knockout_tie_result where stage_code = 'FINAL')
union all select 'player_payroll_' || c.club_id, sum(y.base_pay + y.bonus_pay + y.one_off_pay + y.employer_cost)
          from player_payroll y join player_contract c on c.player_contract_id = y.player_contract_id group by c.club_id
union all select 'staff_payroll_' || c.employer_id, sum(y.base_pay + y.bonus_pay + y.one_off_pay + y.employer_cost)
          from staff_payroll y join staff_contract c on c.staff_contract_id = y.staff_contract_id group by c.employer_id
union all select 'broadcast_share_' || receiver_id, amount from internal_transfer where transfer_type = 'broadcast_distribution'
union all select 'external_income_' || club_id, external_income from v_club_financial_year where financial_year = 2026
union all select 'operating_costs_' || club_id, operating_costs from v_club_financial_year where financial_year = 2026;
comment on view v_control_total is 'Derived. Each total recalculated in PostgreSQL, to compare with control_total from the Python generator.';

create function integrity_check()
returns table (check_name text, status text, detail text)
language sql stable
set search_path = vl, pg_temp
as $$
with final as (
    select * from v_knockout_tie_result where stage_code = 'FINAL'
), round_dates as (
    select s.stage_order * 10 + coalesce(f.matchday, f.leg_no) as round_no,
           min(f.match_date) as first_day, max(f.match_date) as last_day
    from fixture f join stage s on s.stage_code = f.stage_code
    group by 1
), bracket (stage_code, slot_no, side_1_source, side_2_source) as (
    values ('R16', 1, '1A', '2B'), ('R16', 2, '1C', '2D'), ('R16', 3, '1E', '2F'), ('R16', 4, '1G', '2H'),
           ('R16', 5, '1B', '2A'), ('R16', 6, '1D', '2C'), ('R16', 7, '1F', '2E'), ('R16', 8, '1H', '2G'),
           ('QF', 1, 'R16-1', 'R16-2'), ('QF', 2, 'R16-3', 'R16-4'),
           ('QF', 3, 'R16-5', 'R16-6'), ('QF', 4, 'R16-7', 'R16-8'),
           ('SF', 1, 'QF-1', 'QF-2'), ('SF', 2, 'QF-3', 'QF-4'),
           ('FINAL', 1, 'SF-1', 'SF-2')
), derived_source as (
    select g.group_position::text || g.group_code as source_code, g.club_id
    from v_group_standing g where g.group_position <= 2
    union all
    select t.stage_code || '-' || t.slot_no, t.winner_club_id
    from v_knockout_tie_result t where t.stage_code <> 'FINAL'
), sides as (
    select tie_id, side_1_source as source_code, side_1_club_id as club_id from knockout_tie
    union all
    select tie_id, side_2_source, side_2_club_id from knockout_tie
), ticket as (
    select fixture_id, sum(tickets_available) as seats,
           sum(tickets_sold - tickets_refunded + tickets_complimentary) as holders
    from ticket_sale group by fixture_id
), month_no as (
    select contract_id, total_value,
           (extract(year from end_date) * 12 + extract(month from end_date))
         - (extract(year from start_date) * 12 + extract(month from start_date)) + 1 as term,
           greatest(least((2026 * 12 + 12) - (extract(year from start_date) * 12 + extract(month from start_date)) + 1,
                 (extract(year from end_date) * 12 + extract(month from end_date))
               - (extract(year from start_date) * 12 + extract(month from start_date)) + 1), 0) as closed_to,
           greatest(least((2025 * 12) - (extract(year from start_date) * 12 + extract(month from start_date)) + 1,
                 (extract(year from end_date) * 12 + extract(month from end_date))
               - (extract(year from start_date) * 12 + extract(month from start_date)) + 1), 0) as before_window
    from commercial_contract
), source_total (direction, source_table, amount) as (
    select 'income', 'commercial_contract',
           (select sum(round(total_value * closed_to / term, 2) - round(total_value * before_window / term, 2)) from month_no)
    union all select 'income', 'club_monthly_income', (select sum(amount) from club_monthly_income)
    union all select 'income', 'ticket_sale', (select sum((tickets_sold - tickets_refunded) * unit_price) from ticket_sale)
    union all select 'income', 'internal_transfer', (select sum(amount) from internal_transfer)
    union all select 'expense', 'internal_transfer', (select sum(amount) from internal_transfer)
    union all select 'expense', 'expense', (select sum(amount) from expense)
    union all select 'expense', 'player_payroll', (select sum(base_pay + bonus_pay + one_off_pay + employer_cost) from player_payroll)
    union all select 'expense', 'staff_payroll', (select sum(base_pay + bonus_pay + one_off_pay + employer_cost) from staff_payroll)
    union all select 'expense', 'fixture_official', (select sum(fee_amount) from fixture_official)
    union all select d.direction, 'settlement_obligation',
           (select sum(o.net_amount) from settlement_obligation o
            where o.obligation_status in ('approved', 'partially_paid', 'paid'))
           from (values ('income'), ('expense')) d (direction)
), view_total as (
    select m.direction, m.source_table, sum(abs(m.signed_amount)) as amount
    from v_finance_movement m group by m.direction, m.source_table
), organiser as (
    select coalesce(sum(m.signed_amount) filter (where m.source_table = 'commercial_contract' and m.period_id between 202601 and 202612), 0) as contract_income,
           coalesce(-sum(m.signed_amount) filter (where m.direction = 'expense' and m.movement_class <> 'distribution'), 0) as costs
    from v_finance_movement m where m.owner_id = 1
), overdue as (
    select sum(i.amount - coalesce(r.received, 0)) as amount
    from contract_instalment i
    join commercial_contract c on c.contract_id = i.contract_id and c.owner_id = 1
    left join (select instalment_id, sum(amount) as received from receipt
               where received_on <= date '2026-12-28' group by instalment_id) r on r.instalment_id = i.instalment_id
    where i.due_date <= date '2026-12-28'
), result (sort_no, check_name, ok, detail) as (
    -- Counts and keys
    select 100, 'clubs_and_entries',
           (select count(*) from club) = 32 and (select count(*) from season_entry) = 32
           and (select count(*) from stadium) = 32 and (select count(*) from entity) = 33,
           (select count(*) from club) || ' clubs, ' || (select count(*) from season_entry) || ' entries, '
           || (select count(*) from stadium) || ' stadiums, ' || (select count(*) from entity) || ' entities'
    union all
    select 101, 'club_and_entity_names_agree', count(*) = 0, count(*) || ' clubs named differently in entity'
    from club c join entity e on e.entity_id = c.club_id where e.entity_name <> c.club_name
    union all
    select 102, 'eight_groups_of_four', count(*) = 8 and min(n) = 4 and max(n) = 4,
           count(*) || ' groups, sizes ' || min(n) || ' to ' || max(n)
    from (select count(*) as n from season_entry group by season_id, group_code) g
    union all
    select 103, 'pot_matches_club_id', count(*) = 0, count(*) || ' entries in the wrong pot'
    from season_entry where pot <> club_id / 100
    union all
    select 104, 'no_same_country_group', count(*) = 0, count(*) || ' groups with two clubs from one country'
    from (select 1 from season_entry e join club c on c.club_id = e.club_id
          group by e.season_id, e.group_code, c.country_id having count(*) > 1) g
    union all
    select 105, 'reporting_periods', count(*) = 27 and count(*) filter (where period_status = 'closed') = 24,
           count(*) || ' months, ' || count(*) filter (where period_status = 'closed') || ' closed'
    from reporting_period
    union all
    -- The expected bytes are UTF-8, written in hex so this file cannot be garbled.
    select 106, 'accented_names_stored_correctly', count(*) = 1,
           count(*) || ' of 1 known accented name (club 203) matches byte for byte'
    from club where club_id = 203 and convert_to(club_name, 'UTF8') = decode('4c65c3b56573204643', 'hex')
    -- Fixtures and calendar
    union all
    select 200, 'fixtures_by_stage',
           count(*) = 125 and count(*) filter (where stage_code = 'GROUP') = 96
           and count(*) filter (where stage_code = 'R16') = 16 and count(*) filter (where stage_code = 'QF') = 8
           and count(*) filter (where stage_code = 'SF') = 4 and count(*) filter (where stage_code = 'FINAL') = 1,
           count(*) || ' fixtures, ' || count(*) filter (where stage_code = 'GROUP') || ' in groups'
    from fixture
    union all
    select 201, 'group_home_and_away', count(*) = 32 and bool_and(home_n = 3 and away_n = 3),
           count(*) filter (where home_n = 3 and away_n = 3) || ' clubs with 3 home and 3 away'
    from (select e.club_id,
                 count(*) filter (where f.home_club_id = e.club_id) as home_n,
                 count(*) filter (where f.away_club_id = e.club_id) as away_n
          from season_entry e
          left join fixture f on f.stage_code = 'GROUP' and e.club_id in (f.home_club_id, f.away_club_id)
          group by e.club_id) x
    union all
    select 202, 'one_match_per_club_per_day', count(*) = 0, count(*) || ' clubs with two matches in a day'
    from (select 1 from v_match_side group by club_id, match_date having count(*) > 1) x
    union all
    select 203, 'rounds_do_not_overlap', count(*) = 13 and bool_and(first_day > previous_day or previous_day is null),
           count(*) || ' rounds, ' || count(*) filter (where first_day <= previous_day) || ' overlaps'
    from (select r.*, lag(last_day) over (order by round_no) as previous_day from round_dates r) x
    union all
    select 204, 'season_complete_by_settlement',
           bool_and(f.fixture_status = 'completed' and f.match_date between s.start_date and s.settlement_date),
           'last match ' || max(f.match_date) || ', settlement ' || max(s.settlement_date)
    from fixture f join season s on s.season_id = f.season_id
    union all
    select 205, 'venue_matches_home_club', count(*) = 0, count(*) || ' matches at the wrong ground'
    from fixture f join club c on c.club_id = f.home_club_id
    where not f.is_neutral and f.stadium_id <> c.home_stadium_id
    union all
    select 206, 'final_is_neutral', count(*) = 1, count(*) || ' finals away from both finalists'' grounds'
    from fixture f
    where f.stage_code = 'FINAL' and f.is_neutral
      and f.stadium_id not in (select c.home_stadium_id from club c where c.club_id in (f.home_club_id, f.away_club_id))
    -- Results and bracket
    union all
    select 300, 'every_match_has_result_and_attendance',
           count(*) = count(r.fixture_id) and count(*) = count(a.fixture_id),
           count(r.fixture_id) || ' results, ' || count(a.fixture_id) || ' attendances'
    from fixture f
    left join fixture_result r on r.fixture_id = f.fixture_id
    left join attendance a on a.fixture_id = f.fixture_id
    where f.fixture_status = 'completed'
    union all
    select 300, 'attendance_only_for_completed_matches', count(*) = 0,
           count(*) || ' attendance rows for matches not completed'
    from attendance a join fixture f on f.fixture_id = a.fixture_id
    where f.fixture_status <> 'completed'
    union all
    select 301, 'group_points_add_up',
           sum(g.points) = 288 - max(d.draws) and sum(g.goal_difference) = 0
           and sum(g.won) = sum(g.lost) and sum(g.drawn) = 2 * max(d.draws) and bool_and(g.played = 6),
           sum(g.points) || ' points, ' || max(d.draws) || ' draws'
    from v_group_standing g
    cross join (select count(*) as draws from fixture f join fixture_result r on r.fixture_id = f.fixture_id
                where f.stage_code = 'GROUP' and r.home_goals = r.away_goals) d
    union all
    select 302, 'one_winner_per_tie',
           count(*) = 15 and count(winner_club_id) = 15 and bool_and(legs_played = legs),
           count(winner_club_id) || ' of ' || count(*) || ' ties decided'
    from v_knockout_tie_result
    union all
    select 303, 'tie_sides_match_fixtures', count(*) = 0, count(*) || ' legs with the wrong home or away side'
    from fixture f join knockout_tie t on t.tie_id = f.tie_id
    where f.stage_code <> t.stage_code
       or f.home_club_id <> case when f.leg_no = 2 or t.stage_code = 'FINAL' then t.side_1_club_id else t.side_2_club_id end
       or f.away_club_id <> case when f.leg_no = 2 or t.stage_code = 'FINAL' then t.side_2_club_id else t.side_1_club_id end
    union all
    select 304, 'shootout_only_when_level', count(*) = 0, count(*) || ' ties with a missing or unneeded shootout'
    from v_knockout_tie_result where (side_1_goals = side_2_goals) <> (side_1_shootout is not null)
    union all
    select 305, 'shootout_in_deciding_match_only', count(*) = 0, count(*) || ' shootouts in the wrong match'
    from fixture f join fixture_result r on r.fixture_id = f.fixture_id
    where r.home_shootout is not null and not (f.stage_code = 'FINAL' or (f.leg_no is not null and f.leg_no = 2))
    union all
    select 306, 'bracket_follows_rules', count(*) = 15 and count(t.tie_id) = 15, count(t.tie_id) || ' of 15 slots match the bracket rule'
    from bracket b
    left join knockout_tie t on t.stage_code = b.stage_code and t.slot_no = b.slot_no
                            and t.side_1_source = b.side_1_source and t.side_2_source = b.side_2_source
    union all
    select 307, 'knockout_participants_proved',
           count(*) = 30 and count(*) filter (where d.club_id = s.club_id) = 30,
           count(*) filter (where d.club_id = s.club_id) || ' of 30 sides match the club worked out from results'
    from sides s left join derived_source d on d.source_code = s.source_code
    union all
    select 308, 'sixteen_qualifiers', count(distinct club_id) = 16, count(distinct club_id) || ' clubs in the Round of 16'
    from v_match_side where stage_code = 'R16'
    union all
    select 309, 'sides_confirmed_in_time', count(*) = 0, count(*) || ' ties confirmed too early or too late'
    from knockout_tie t
    where t.sides_confirmed_on > (select min(f.match_date) from fixture f where f.tie_id = t.tie_id)
       or t.sides_confirmed_on < (select max(f.match_date) from fixture f
              left join knockout_tie k on k.tie_id = f.tie_id
              where (t.stage_code = 'R16' and f.group_code in (right(t.side_1_source, 1), right(t.side_2_source, 1)))
                 or (t.stage_code <> 'R16' and k.stage_code || '-' || k.slot_no in (t.side_1_source, t.side_2_source)))
    union all
    select 310, 'one_champion_one_runner_up',
           count(*) = 1 and bool_and(winner_club_id is not null and winner_club_id <> loser_club_id),
           'champion ' || max(winner_club_id) || ', runner-up ' || max(loser_club_id)
    from final
    union all
    select 311, 'classification_bands',
           count(*) = 32 and count(*) filter (where placement_band = '1') = 1 and count(*) filter (where placement_band = '2') = 1
           and count(*) filter (where placement_band = '3-4') = 2 and count(*) filter (where placement_band = '5-8') = 4
           and count(*) filter (where placement_band = '9-16') = 8 and count(*) filter (where placement_band = '17-32') = 16,
           count(*) || ' clubs classified'
    from v_final_classification
    -- Attendance, tickets, officials
    union all
    select 400, 'attendance_within_capacity', count(*) = 125
           and bool_and(a.turnstile_attendance <= f.usable_capacity and f.usable_capacity <= s.nominal_capacity),
           count(*) filter (where a.turnstile_attendance > f.usable_capacity or f.usable_capacity > s.nominal_capacity) || ' matches over capacity'
    from attendance a join fixture f on f.fixture_id = a.fixture_id join stadium s on s.stadium_id = f.stadium_id
    union all
    select 401, 'seats_offered_within_usable', count(*) = 125 and bool_and(t.seats <= f.usable_capacity),
           count(*) filter (where t.seats > f.usable_capacity) || ' matches offering too many seats'
    from ticket t join fixture f on f.fixture_id = t.fixture_id
    union all
    select 402, 'attendance_matches_tickets', count(*) = 125 and bool_and(t.holders - a.no_shows = a.turnstile_attendance),
           count(*) filter (where t.holders - a.no_shows <> a.turnstile_attendance) || ' matches do not agree'
    from attendance a join ticket t on t.fixture_id = a.fixture_id
    union all
    select 403, 'four_ticket_categories_per_match', count(*) = 500, count(*) || ' rows' from ticket_sale
    union all
    select 404, 'five_officials_per_match', count(*) = 625, count(*) || ' appointments' from fixture_official
    union all
    select 405, 'officials_are_neutral', count(*) = 0, count(*) || ' officials from a competing club''s country'
    from fixture_official o join official p on p.official_id = o.official_id
    join fixture f on f.fixture_id = o.fixture_id
    join club c on c.club_id in (f.home_club_id, f.away_club_id) and c.country_id = p.country_id
    union all
    select 406, 'officials_one_match_a_day', count(*) = 0, count(*) || ' officials double-booked'
    from (select 1 from fixture_official o join fixture f on f.fixture_id = o.fixture_id
          group by o.official_id, f.match_date having count(*) > 1) x
    -- People and payroll
    union all
    select 500, 'player_contracts_do_not_overlap', count(*) = 0, count(*) || ' overlapping pairs'
    from player_contract a join player_contract b on b.player_id = a.player_id
         and b.player_contract_id > a.player_contract_id and a.start_date <= b.end_date and b.start_date <= a.end_date
    union all
    select 501, 'staff_contracts_do_not_overlap', count(*) = 0, count(*) || ' overlapping pairs'
    from staff_contract a join staff_contract b on b.staff_id = a.staff_id
         and b.staff_contract_id > a.staff_contract_id
         and a.start_date <= coalesce(b.end_date, date '9999-12-31') and b.start_date <= coalesce(a.end_date, date '9999-12-31')
    union all
    select 502, 'twenty_five_players_per_squad', count(*) = 192 and min(n) = 25 and max(n) = 25,
           'squads from ' || min(n) || ' to ' || max(n) || ' over six dates'
    from (select d.date_code, c.club_id, count(p.player_contract_id) as n
          from named_date d cross join club c
          left join player_contract p on p.club_id = c.club_id and d.as_of_date between p.start_date and p.end_date
          group by d.date_code, c.club_id) x
    union all
    select 503, 'one_manager_per_club', count(*) = 32 and min(n) = 1 and max(n) = 1, 'managers per club ' || min(n) || ' to ' || max(n)
    from (select c.club_id, count(s.staff_contract_id) as n
          from club c left join staff_contract s on s.employer_id = c.club_id and s.role_code = 'manager'
               and date '2026-12-28' between s.start_date and coalesce(s.end_date, date '9999-12-31')
          group by c.club_id) x
    union all
    select 504, 'payroll_rows_complete',
           (select count(*) from player_payroll) =
           (select count(*) from player_contract c join reporting_period p on p.financial_year = 2026
                and c.start_date <= p.period_end and c.end_date >= p.period_start where c.annual_base_salary is not null)
           and (select count(*) from staff_payroll) =
           (select count(*) from staff_contract c join reporting_period p on p.financial_year = 2026
                and c.start_date <= p.period_end and coalesce(c.end_date, date '9999-12-31') >= p.period_start),
           (select count(*) from player_payroll) || ' player rows, ' || (select count(*) from staff_payroll) || ' staff rows'
    union all
    select 505, 'full_year_pay_matches_salary', count(*) = 0, count(*) || ' full-year contracts out by a penny or more'
    from (select c.player_contract_id from player_contract c join player_payroll y on y.player_contract_id = c.player_contract_id
          where c.start_date <= date '2026-01-01' and c.end_date >= date '2026-12-31'
          group by c.player_contract_id, c.annual_base_salary having sum(y.base_pay) <> c.annual_base_salary) x
    -- Contracts and cash
    union all
    select 600, 'instalments_match_contract_value', count(*) = 0, count(*) || ' contracts do not add up'
    from (select c.contract_id from commercial_contract c
          left join contract_instalment i on i.contract_id = c.contract_id
          group by c.contract_id, c.total_value having coalesce(sum(i.amount), 0) <> c.total_value) x
    union all
    select 601, 'receipts_within_instalment', count(*) = 0, count(*) || ' instalments over-received'
    from (select i.instalment_id from contract_instalment i join receipt r on r.instalment_id = i.instalment_id
          group by i.instalment_id, i.amount having sum(r.amount) > i.amount) x
    union all
    select 602, 'receipts_belong_to_contract', count(*) = 0, count(*) || ' receipts with the wrong payer or receiver'
    from receipt r join contract_instalment i on i.instalment_id = r.instalment_id
    join commercial_contract c on c.contract_id = i.contract_id
    where r.receiver_id <> c.owner_id or r.partner_id <> c.partner_id
    union all
    select 603, 'expense_payments_within_expense', count(*) = 0, count(*) || ' costs overpaid'
    from (select e.expense_id from expense e join expense_payment y on y.expense_id = e.expense_id
          group by e.expense_id, e.amount having sum(y.amount) > e.amount) x
    union all
    select 604, 'cash_not_after_settlement_date', count(*) = 0, count(*) || ' cash rows after 28 December 2026'
    from v_cash_movement where cash_date > date '2026-12-28'
    union all
    select 605, 'income_rows_match_returns', count(*) = 0, count(*) || ' club months that disagree with the return status'
    from (select r.club_id from club_return r
          left join club_monthly_income i on i.club_id = r.club_id and i.period_id = r.period_id
          group by r.club_id, r.period_id, r.return_status
          having (r.return_status = 'submitted') <> (count(i.amount) > 0)) x
    union all
    select 606, 'returns_complete', count(*) = 768, count(*) || ' club months' from club_return
    union all
    select 607, 'disclosed_2025_revenue_matches_sources', count(*) = 0, count(*) || ' clubs disagree'
    from club_annual_disclosure d join v_club_financial_year v on v.club_id = d.club_id and v.financial_year = d.financial_year
    where d.financial_year = 2025 and d.disclosed_revenue is not null and d.disclosed_revenue <> v.external_income
    -- Four proofs that the reporting surface reconciles
    union all
    select 700, 'proof_1_view_totals_match_sources', count(*) = 11 and bool_and(coalesce(s.amount, 0) = coalesce(v.amount, 0)),
           count(*) filter (where coalesce(s.amount, 0) <> coalesce(v.amount, 0)) || ' of ' || count(*) || ' sources differ'
           || coalesce(': ' || string_agg(coalesce(s.source_table, v.source_table), ', ')
                       filter (where coalesce(s.amount, 0) <> coalesce(v.amount, 0)), '')
    from source_total s full join view_total v on v.direction = s.direction and v.source_table = s.source_table
    union all
    select 701, 'proof_2_source_keys_unique', count(*) = 0, count(*) || ' repeated keys'
    from (select 1 from v_finance_movement group by direction, source_table, source_key having count(*) > 1) x
    union all
    select 702, 'proof_3_category_has_one_source', count(*) = 0, count(*) || ' movements from the wrong table or side'
    from v_finance_movement m join finance_category c on c.category_code = m.category_code
    where c.source_table <> m.source_table or c.direction <> m.direction
    union all
    select 703, 'proof_4_control_' || coalesce(t.control_name, 'totals_loaded'),
           t.expected_value is not null and a.actual_value is not null and a.actual_value = t.expected_value,
           case when t.control_name is null then 'control_total is empty'
                else 'expected ' || t.expected_value || ', found ' || coalesce(a.actual_value::text, 'nothing') end
    from (select 1) one left join control_total t on true
    left join v_control_total a on a.control_name = t.control_name
    -- Organiser finance
    union all
    select 800, 'budget_totals',
           sum(b.amount) filter (where c.direction = 'income') = 260000000
           and sum(b.amount) filter (where c.direction = 'expense') = 120000000,
           'income ' || sum(b.amount) filter (where c.direction = 'income')
           || ', costs ' || sum(b.amount) filter (where c.direction = 'expense')
    from central_budget_line b join finance_category c on c.category_code = b.category_code
    union all
    select 801, 'organiser_contract_income', contract_income = 254000000, 'recognised ' || contract_income from organiser
    union all
    select 802, 'organiser_contract_receipts', coalesce(sum(amount), 0) = 243000000, 'received ' || coalesce(sum(amount), 0)
    from receipt where receiver_id = 1 and received_on between date '2026-01-01' and date '2026-12-28'
    union all
    select 803, 'organiser_overdue', amount = 7500000, 'overdue ' || amount from overdue
    union all
    select 804, 'organiser_costs', costs = 118400000, 'recognised ' || costs from organiser
    union all
    select 805, 'funding_headroom', h.unpaid_costs = 6400000 and h.funding_headroom >= p.approved_amount,
           'unpaid costs ' || h.unpaid_costs || ', headroom ' || h.funding_headroom || ', pool ' || p.approved_amount
    from v_funding_headroom h join prize_pool p on p.season_id = h.season_id
    union all
    select 806, 'broadcast_shares',
           count(*) = 32 and sum(a.allocated_amount) = 40000000
           and count(*) filter (where t.amount = a.allocated_amount) = 32,
           count(*) || ' shares, total ' || sum(a.allocated_amount)
    from v_broadcast_allocation a
    left join internal_transfer t on t.receiver_id = a.club_id and t.transfer_type = 'broadcast_distribution'
    union all
    select 807, 'transfers_cancel_out', coalesce(sum(signed_amount), 0) = 0, 'left over ' || coalesce(sum(signed_amount), 0)
    from v_finance_movement where movement_class <> 'external'
    -- Awards and settlement
    union all
    select 900, 'gross_awards_formula',
           sum(amount) = 95100000 - 100000 * (count(*) filter (where trigger_event = 'group_draw') / 2)
           and sum(amount) filter (where award_group <> 'group_result') = 75900000,
           'gross ' || sum(amount)
    from v_entitlement_component
    union all
    select 901, 'award_counts',
           count(*) filter (where trigger_event = 'entry') = 32 and count(*) filter (where trigger_event = 'group_qualified') = 16
           and count(*) filter (where trigger_event = 'r16_appearance') = 16 and count(*) filter (where trigger_event = 'qf_appearance') = 8
           and count(*) filter (where trigger_event = 'sf_appearance') = 4 and count(*) filter (where trigger_event = 'runner_up') = 1
           and count(*) filter (where trigger_event = 'champion') = 1,
           count(*) || ' awards'
    from v_entitlement_component
    union all
    select 902, 'approved_adjustments', coalesce(sum(amount), 0) = -112345.67, 'total ' || coalesce(sum(amount), 0)
    from prize_adjustment where status = 'approved'
    union all
    select 903, 'entitlement_within_pool', count(*) = 32 and min(e.net_amount) >= 0 and sum(e.net_amount) <= max(p.approved_amount),
           'net ' || sum(e.net_amount) || ' against ' || max(p.approved_amount)
    from v_club_entitlement e join prize_pool p on p.season_id = e.season_id
    union all
    select 904, 'payments_within_obligation', count(*) = 0, count(*) || ' obligations overpaid or with the wrong status'
    from (select o.obligation_id from settlement_obligation o
          left join settlement_payment y on y.obligation_id = o.obligation_id
          group by o.obligation_id, o.net_amount, o.obligation_status
          having coalesce(sum(y.amount), 0) > o.net_amount
              or (o.obligation_status = 'paid') <> (coalesce(sum(y.amount), 0) = o.net_amount and o.net_amount > 0)
              or (o.obligation_status in ('proposed', 'approved', 'cancelled') and count(y.amount) > 0)) x
    union all
    select 905, 'components_match_obligation', count(*) = 0, count(*) || ' obligations do not match their awards'
    from (select o.obligation_id from settlement_obligation o
          left join settlement_obligation_component k on k.obligation_id = o.obligation_id
          group by o.obligation_id, o.gross_amount having coalesce(sum(k.amount), 0) <> o.gross_amount) x
    union all
    select 906, 'club_settlement_report', count(*) = 32
           and bool_and(gross_entitlement + adjustments = net_entitlement and approved_amount - amount_paid = outstanding
                        and approved_amount + unapproved_amount = net_entitlement
                        and participation + group_wins + group_draws + qualification + stage_appearances + finalist = gross_entitlement),
           count(*) || ' rows, net ' || sum(net_entitlement)
    from v_club_settlement
    union all
    select 907, 'dashboard_has_every_line', count(*) = 23 and count(amount) = 23, count(amount) || ' measures with a value'
    from v_competition_dashboard
)
select r.check_name, case when r.ok then 'pass' else 'fail' end, r.detail
from result r
order by r.sort_no, r.check_name
$$;
comment on function integrity_check() is 'Checks counts, results, bracket, capacity, contracts, reconciliation and awards. Reads only.';

create function scenario_check()
returns table (check_name text, status text, detail text)
language sql stable
set search_path = vl, pg_temp
as $$
with y as (
    select * from v_club_financial_year where financial_year = 2026
), tied as (
    select g.group_code, a.points = b.points as same_points,
           a.goal_difference = b.goal_difference as same_difference,
           a.goals_for = b.goals_for as same_goals
    from (select distinct group_code from v_group_standing) g
    join v_group_standing a on a.group_code = g.group_code and a.group_position = 2
    join v_group_standing b on b.group_code = g.group_code and b.group_position = 3
), pay as (
    select c.club_id, sum(p.base_pay + p.bonus_pay + p.one_off_pay + p.employer_cost) as amount
    from player_payroll p join player_contract c on c.player_contract_id = p.player_contract_id group by c.club_id
), staff_pay as (
    select c.employer_id as club_id, sum(p.base_pay + p.bonus_pay + p.one_off_pay + p.employer_cost) as amount
    from staff_payroll p join staff_contract c on c.staff_contract_id = p.staff_contract_id group by c.employer_id
), commercial as (
    select i.owner_id as club_id, sum(i.amount) as amount
    from v_income_recognised i join finance_category c on c.category_code = i.category_code
    where c.is_commercial and i.owner_id <> 1 and i.period_id between 202601 and 202612 group by i.owner_id
), host as (
    select ticket_owner_id as club_id, avg(turnstile_attendance) as attendance,
           avg(occupancy) as occupancy, avg(contribution) as contribution
    from v_matchday_contribution where not is_neutral group by ticket_owner_id
), closing as (
    select o.entity_id as club_id, o.amount + coalesce(sum(m.signed_amount), 0) as cash
    from opening_cash o left join v_cash_movement m on m.owner_id = o.entity_id
         and m.source_table <> 'settlement_payment' and m.cash_date between date '2026-01-01' and date '2026-12-28'
    group by o.entity_id, o.amount
), result (sort_no, check_name, ok, detail) as (
    select 1, 'tie_split_by_goal_difference', bool_and(same_points and not same_difference), 'group B' from tied where group_code = 'B'
    union all select 2, 'tie_split_by_goals_scored', bool_and(same_points and same_difference and not same_goals), 'group F' from tied where group_code = 'F'
    union all select 3, 'tie_split_by_lot', bool_and(same_points and same_difference and same_goals), 'group D' from tied where group_code = 'D'
    union all select 4, 'aggregate_shootout', bool_and(decided_by_shootout), 'Round of 16, slot 2'
              from v_knockout_tie_result where stage_code = 'R16' and slot_no = 2
    union all select 5, 'clear_aggregate_win', bool_and(abs(side_1_goals - side_2_goals) >= 3), 'Round of 16, slot 5'
              from v_knockout_tie_result where stage_code = 'R16' and slot_no = 5
    union all select 6, 'final_shootout', bool_and(decided_by_shootout), 'final' from v_knockout_tie_result where stage_code = 'FINAL'
    union all select 10, 'big_commercial_club',
              (select amount from commercial where club_id = 101) >= 1.15 * (select max(amount) from commercial where club_id <> 101),
              'club 101 ' || (select amount from commercial where club_id = 101)
    union all select 11, 'largest_capacity_tie', array_agg(stadium_id order by stadium_id) = array[102, 103], count(*) || ' stadiums'
              from stadium where nominal_capacity = (select max(nominal_capacity) from stadium)
    union all select 12, 'strong_gate', (select club_id from host order by attendance desc, club_id limit 1) = 103, 'club 103 should lead'
    union all select 13, 'high_wage_bill', (p.amount + s.amount) > 0.8 * y.external_income,
              'club 104 ratio ' || round((p.amount + s.amount) / nullif(y.external_income, 0), 3)
              from y join pay p on p.club_id = y.club_id join staff_pay s on s.club_id = y.club_id where y.club_id = 104
    union all select 14, 'costly_deep_run', f.highest_stage_code = 'FINAL' and y.operating_result < 0, 'club 202 result ' || y.operating_result
              from y join v_final_classification f on f.club_id = y.club_id where y.club_id = 202
    union all select 15, 'weak_cash_good_result', y.operating_result > 0 and c.cash < y.operating_costs / 12,
              'club 204 result ' || y.operating_result || ', cash ' || c.cash
              from y join closing c on c.club_id = y.club_id where y.club_id = 204
    union all select 16, 'profitable_early_exit', f.highest_stage_code = 'GROUP' and y.operating_result > 0, 'club 306 result ' || y.operating_result
              from y join v_final_classification f on f.club_id = y.club_id where y.club_id = 306
    union all select 17, 'busy_ground_lower_contribution', a.occupancy > b.occupancy and a.contribution < b.contribution,
              'club 407 ' || round(a.contribution, 2) || ' a match, club 103 ' || round(b.contribution, 2)
              from host a join host b on b.club_id = 103 where a.club_id = 407
    union all select 18, 'no_sponsorship_rows', count(*) = 0, count(*) || ' contracts at club 408' from commercial_contract where owner_id = 408
    union all select 19, 'empty_income_month', count(*) = 0, count(*) || ' rows for club 408 in June 2026'
              from v_income_recognised where owner_id = 408 and period_id = 202606
    union all select 20, 'income_tie', a.external_income = b.external_income, 'clubs 205 and 303: ' || a.external_income || ', ' || b.external_income
              from y a join y b on b.club_id = 303 where a.club_id = 205
    union all select 21, 'cost_tie', a.operating_costs = b.operating_costs, 'clubs 105 and 107: ' || a.operating_costs || ', ' || b.operating_costs
              from y a join y b on b.club_id = 107 where a.club_id = 105
    union all select 22, 'unknown_and_zero_disclosures',
              count(*) filter (where club_id = 307 and disclosed_revenue is null) = 1
              and count(*) filter (where club_id = 206 and disclosed_operating_expenses is null and disclosed_revenue is not null) = 1
              and count(*) filter (where club_id = 406 and disclosed_revenue = 0) = 1
              and count(*) filter (where disclosed_revenue is null or disclosed_operating_expenses is null) = 2,
              count(*) filter (where disclosed_revenue is null or disclosed_operating_expenses is null) || ' incomplete rows for 2025'
              from club_annual_disclosure where financial_year = 2025
    union all select 23, 'disclosure_boundaries',
              count(*) filter (where (club_id, disclosed_revenue) in
                  ((205, 50000000.00), (204, 50000000.01), (302, 30000000.00), (304, 29999999.99))) = 4
              and count(*) filter (where club_id = 301 and disclosed_operating_expenses = 30000000.00) = 1, 'five planted values'
              from club_annual_disclosure where financial_year = 2025
    union all select 24, 'salary_boundary', count(*) filter (where annual_base_salary = 5000000) = 1
              and count(*) filter (where annual_base_salary = 9500000) = 2, 'club 104'
              from player_contract where club_id = 104 and date '2026-12-28' between start_date and end_date
    union all select 25, 'undisclosed_salaries', count(*) = 3 and count(*) filter (where club_id = 207) = 2, count(*) || ' loan players'
              from player_contract where annual_base_salary is null
    union all select 26, 'unused_position', count(*) = 0, count(*) || ' players in position SW' from player where position_code = 'SW'
    union all select 27, 'manager_change', count(*) = 2 and sum(p.one_off_pay) = 6000000, count(*) || ' October manager rows at club 304'
              from staff_payroll p join staff_contract c on c.staff_contract_id = p.staff_contract_id
              where c.employer_id = 304 and c.role_code = 'manager' and p.period_id = 202610
    union all select 28, 'staged_expenses', count(*) = 60 and max(c.expected_rows) = 57 and sum(e.amount) - max(c.expected_amount) = 16725.65,
              count(*) || ' rows, over by ' || (sum(e.amount) - max(c.expected_amount))
              from vl_staging.expense_import e join vl_staging.import_control c on c.import_file = e.import_file
    union all select 29, 'staged_receipts', count(*) = 40 and max(c.expected_rows) = 40 and sum(r.amount) = max(c.expected_amount)
              and count(*) filter (where r.contract_ref is null) = 2
              and count(*) filter (where r.contract_ref in ('VL-C-9999', 'VL-C-0000')) = 2, count(*) || ' rows'
              from vl_staging.receipt_import r join vl_staging.import_control c on c.import_file = r.import_file
    union all select 30, 'practice_balance', sum(o.net_amount - coalesce(p.paid, 0)) = 3749999.50, 'open ' || sum(o.net_amount - coalesce(p.paid, 0))
              from vl_practice.obligation o
              left join (select obligation_id, sum(amount) as paid from vl_practice.payment
                         where paid_on <= date '2026-12-28' group by obligation_id) p on p.obligation_id = o.obligation_id
              where o.approved_on is not null
)
select r.check_name, case when r.ok then 'pass' else 'fail' end, r.detail
from result r
order by r.sort_no
$$;
comment on function scenario_check() is 'Checks that the planted cases the lessons rely on are really in the data. Reads only.';

create function expect_rejection(p_check_name text, p_statement text, p_sqlstate text)
returns table (check_name text, status text, detail text)
language plpgsql
set search_path = vl, pg_temp
as $$
declare
    l_state   text;
    l_message text;
begin
    begin
        execute p_statement;
        raise exception 'the database accepted it' using errcode = 'VL001';
    exception when others then
        get stacked diagnostics l_state = returned_sqlstate, l_message = message_text;
    end;
    return query select p_check_name,
        case when l_state = p_sqlstate then 'pass' else 'fail' end,
        l_state || ': ' || l_message;
end;
$$;
comment on function expect_rejection(text, text, text) is 'Runs a statement that should be refused. Passes only on the expected error code. The change is always undone.';

create function negative_control()
returns table (check_name text, status text, detail text)
language sql volatile
set search_path = vl, pg_temp
as $$
select x.check_name, x.status, x.detail
from (values
    (1, 'rejects_club_playing_itself', '23514',
     'update vl.fixture set away_club_id = home_club_id where fixture_id = 1001'),
    (2, 'rejects_unknown_club_in_fixture', '23503',
     'update vl.fixture set home_club_id = 199, ticket_owner_id = 199 where fixture_id = 1001'),
    (3, 'rejects_duplicate_club_name', '23505',
     'update vl.club set club_name = (select upper(c.club_name) from vl.club c where c.club_id = 101) where club_id = 102'),
    (4, 'rejects_unknown_expense_owner', '23503',
     'insert into vl.expense (expense_id, expense_ref, owner_id, category_code, expense_date, amount, description)
      values (-1, ''TEST-OWNER'', 509, ''insurance'', ''2026-11-30'', 10, ''test'')'),
    (5, 'rejects_payroll_as_expense', '23514',
     'insert into vl.expense (expense_id, expense_ref, owner_id, category_code, expense_date, amount, description)
      values (-1, ''TEST-PAYROLL'', 101, ''player_wages'', ''2026-11-30'', 10, ''test'')'),
    (6, 'rejects_second_attendance', '23505',
     'insert into vl.attendance select * from vl.attendance where fixture_id = 1001'),
    (7, 'rejects_overselling', '23514',
     'update vl.ticket_sale set tickets_sold = tickets_available + tickets_refunded + 1 where fixture_id = 1001'),
    (8, 'rejects_negative_receipt', '23514',
     'update vl.receipt set amount = -amount where receipt_id = (select min(receipt_id) from vl.receipt)'),
    (9, 'rejects_repeated_receipt_reference', '23505',
     'insert into vl.receipt (receipt_id, receipt_ref, receiver_id, partner_id, instalment_id, received_on, amount, receipt_note)
      select -1, receipt_ref, receiver_id, partner_id, instalment_id, received_on, amount, receipt_note
      from vl.receipt order by receipt_id limit 1'),
    (10, 'rejects_unexplained_receipt', '23514',
     'update vl.receipt set instalment_id = null, receipt_note = null where receipt_id = (select min(receipt_id) from vl.receipt)'),
    (11, 'rejects_level_shootout', '23514',
     'update vl.fixture_result set home_shootout = 4, away_shootout = 4 where fixture_id = 5001'),
    (12, 'rejects_repeated_payroll_month', '23505',
     'insert into vl.player_payroll (player_contract_id, period_id, base_pay, employer_cost, paid_on)
      select player_contract_id, period_id, base_pay, employer_cost, paid_on
      from vl.player_payroll order by player_payroll_id limit 1'),
    (13, 'rejects_second_approved_ruleset', '23505',
     'insert into vl.prize_ruleset (ruleset_id, ruleset_ref, season_id, version_no, status, approved_on, approved_by)
      select 9999, ''TEST-RULES'', season_id, 99, ''approved'', ''2026-12-28'', ''test'' from vl.season limit 1'),
    (14, 'rejects_unauthorised_adjustment', '23514',
     'update vl.prize_adjustment set authorised_by = null where status = ''approved'''),
    (15, 'rejects_transfer_to_self', '23514',
     'update vl.internal_transfer set receiver_id = payer_id')
) as t (sort_no, check_name, expected_state, statement)
cross join lateral expect_rejection(t.check_name, t.statement, t.expected_state) x
order by t.sort_no
$$;
comment on function negative_control() is 'Tries fifteen invalid changes. Every one must be refused. Leaves the data as it was.';

create function settlement_control()
returns table (check_name text, status text, detail text)
language plpgsql
set search_path = vl, pg_temp
as $$
#variable_conflict use_column
declare
    l_ref      constant text := 'VL-CONTROL-TEST';
    l_names    text[] := '{}';
    l_ok       boolean[] := '{}';
    l_details  text[] := '{}';
    l_outcome  text;
    l_count    integer;
    l_total    numeric;
    l_expected numeric;
    l_state    text;
    l_rows     bigint;
begin
    if exists (select 1 from settlement_batch b where b.batch_status <> 'cancelled') then
        return query select 'settlement_controls'::text, 'skip'::text,
            'A live batch exists. Run maintenance/reset_settlement.sql, then try again.'::text;
        return;
    end if;

    select sum(e.net_amount) into l_expected from v_club_entitlement e;

    -- Everything in this block is undone by the VL999 error at its end.
    begin
        select f.outcome, f.payee_count, f.total_amount into l_outcome, l_count, l_total
          from propose_settlement(l_ref, date '2026-12-28', 'Test Preparer') f;
        l_names := l_names || 'settlement_proposes_32_clubs'::text;
        l_ok := l_ok || coalesce(l_outcome = 'proposed' and l_count = 32 and l_total = l_expected, false);
        l_details := l_details || concat_ws(' ', l_outcome, l_count, l_total);

        select f.outcome into l_outcome from propose_settlement(l_ref, date '2026-12-28', 'Test Preparer') f;
        l_names := l_names || 'settlement_repeat_proposal_is_harmless'::text;
        l_ok := l_ok || (l_outcome = 'already_proposed' and (select count(*) from settlement_obligation) = 32);
        l_details := l_details || l_outcome;

        l_state := 'accepted';
        begin
            perform * from settle_batch(l_ref, date '2026-12-28', 'Test Payer');
        exception when others then l_state := sqlstate;
        end;
        l_names := l_names || 'settlement_refuses_unapproved_batch'::text;
        l_ok := l_ok || (l_state = 'VL100');
        l_details := l_details || l_state;

        l_state := 'accepted';
        begin
            perform * from approve_settlement(l_ref, date '2026-12-28', 'Test Preparer');
        exception when others then l_state := sqlstate;
        end;
        l_names := l_names || 'settlement_refuses_self_approval'::text;
        l_ok := l_ok || (l_state = 'VL105');
        l_details := l_details || l_state;

        l_state := 'accepted';
        begin
            update settlement_obligation set gross_amount = gross_amount + 1, net_amount = net_amount + 1
             where club_id = 101;
            perform * from approve_settlement(l_ref, date '2026-12-28', 'Test Approver');
        exception when others then l_state := sqlstate;
        end;
        l_names := l_names || 'settlement_refuses_altered_amount'::text;
        l_ok := l_ok || (l_state = 'VL101');
        l_details := l_details || l_state;

        perform * from approve_settlement(l_ref, date '2026-12-28', 'Test Approver');

        l_state := 'accepted';
        begin
            update prize_pool set approved_amount = l_expected - 0.01;
            perform * from settle_batch(l_ref, date '2026-12-28', 'Test Payer');
        exception when others then l_state := sqlstate;
        end;
        l_names := l_names || 'settlement_refuses_over_pool_limit'::text;
        l_ok := l_ok || (l_state = 'VL102');
        l_details := l_details || l_state;

        l_state := 'accepted';
        begin
            update opening_cash set amount = amount - 50000000 where entity_id = 1;
            perform * from settle_batch(l_ref, date '2026-12-28', 'Test Payer');
        exception when others then l_state := sqlstate;
        end;
        l_names := l_names || 'settlement_refuses_without_cash'::text;
        l_ok := l_ok || (l_state = 'VL103');
        l_details := l_details || l_state;

        select count(*) into l_rows from settlement_payment;
        l_names := l_names || 'settlement_failure_pays_nobody'::text;
        l_ok := l_ok || (l_rows = 0);
        l_details := l_details || (l_rows || ' payments after the refusals');

        select f.outcome into l_outcome
          from pay_obligation(l_ref, 101, 1, 100000.50, date '2026-12-28', 'Test Payer') f;
        select concat_ws(', ', l_outcome, f.outcome) into l_outcome
          from pay_obligation(l_ref, 101, 1, 100000.50, date '2026-12-28', 'Test Payer') f;
        select count(*) into l_rows from settlement_payment;
        l_names := l_names || 'settlement_instalment_and_repeat'::text;
        l_ok := l_ok || (l_outcome = 'instalment_paid, already_paid' and l_rows = 1
                         and (select b.batch_status from settlement_batch b where b.batch_ref = l_ref) = 'partially_paid');
        l_details := l_details || l_outcome;

        l_state := 'accepted';
        begin
            perform * from pay_obligation(l_ref, 101, 1, 200000.00, date '2026-12-28', 'Test Payer');
        exception when others then l_state := sqlstate;
        end;
        l_names := l_names || 'settlement_refuses_changed_instalment'::text;
        l_ok := l_ok || (l_state = 'VL104');
        l_details := l_details || l_state;

        select f.outcome, f.payee_count into l_outcome, l_count
          from settle_batch(l_ref, date '2026-12-28', 'Test Payer') f;
        select sum(y.amount) into l_total from settlement_payment y;
        l_names := l_names || 'settlement_pays_exact_total'::text;
        l_ok := l_ok || coalesce(l_outcome = 'settled' and l_count = 32 and l_total = l_expected, false);
        l_details := l_details || concat_ws(' ', l_outcome, l_count, l_total);

        select f.outcome, f.payee_count into l_outcome, l_count
          from settle_batch(l_ref, date '2026-12-28', 'Test Payer') f;
        select count(*) into l_rows from settlement_payment;
        l_names := l_names || 'settlement_retry_pays_nothing'::text;
        l_ok := l_ok || (l_outcome = 'already_settled' and l_count = 0 and l_rows = 33);
        l_details := l_details || concat_ws(' ', l_outcome, l_rows, 'payments');

        select count(*) into l_rows from integrity_check() c where c.status = 'fail';
        l_names := l_names || 'integrity_holds_when_settled'::text;
        l_ok := l_ok || (l_rows = 0);
        l_details := l_details || (l_rows || ' failures in the settled state');

        raise exception 'undo the test' using errcode = 'VL999';
    exception when sqlstate 'VL999' then null;
    end;

    select (select count(*) from settlement_batch where batch_ref = l_ref) + (select count(*) from settlement_payment)
      into l_rows;
    l_names := l_names || 'settlement_rollback_leaves_nothing'::text;
    l_ok := l_ok || (l_rows = 0);
    l_details := l_details || (l_rows || ' rows left');

    return query
    select u.name, case when u.ok then 'pass' else 'fail' end, u.info
    from unnest(l_names, l_ok, l_details) with ordinality as u (name, ok, info, n)
    order by u.n;
end;
$$;
comment on function settlement_control() is 'Runs a whole settlement with every refusal case, then undoes it. Skipped if a live batch exists.';

commit;
