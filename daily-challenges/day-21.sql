-- @day: 21
-- @title: Settle the season
-- @format: 1

-- Before you start, run the whole script database/scenarios/setup_day21.sql.
-- It leaves one approved and unpaid batch, VL2026-FINAL. You do not need Day 20.
--
-- D21-Q01 to Q03 only read. D21-Q04 pays the batch and keeps the payments.
-- D21-Q05 makes sure the batch is paid, then reports on it.
-- Run the setup script again before you repeat D21-Q04 or move to its other solution.
--
-- Run one solution at a time. In DBeaver, select the text between a solution
-- marker and its end marker, then choose SQL Editor > Execute SQL script.
-- For D21-Q04, run one statement at a time with SQL Editor > Execute SQL query,
-- because some statements fail on purpose.


-- =====================================================================
-- @exercise D21-Q01: Classify all 32 clubs
-- @kind: read
-- @order: best place, group_position, group_points desc, goal difference desc, goals scored desc, club_id
-- =====================================================================

-- @standard
with placed as (
    select
        standing.club_id,
        standing.group_code,
        standing.group_position,
        standing.points,
        standing.goal_difference,
        standing.goals_for,
        case
            when won_final.tie_id is not null then 1
            when lost_tie.stage_code = 'FINAL' then 2
            when lost_tie.stage_code = 'SF' then 3
            when lost_tie.stage_code = 'QF' then 5
            when lost_tie.stage_code = 'R16' then 9
            when standing.group_position > 2 then 17
        end as best_place
    from vl.v_group_standing as standing
    left join vl.v_knockout_tie_result as lost_tie
        on lost_tie.loser_club_id = standing.club_id
    left join vl.v_knockout_tie_result as won_final
        on won_final.winner_club_id = standing.club_id
        and won_final.stage_code = 'FINAL'
)
select
    case
        when placed.best_place = 1 then '1'
        when placed.best_place = 2 then '2'
        when placed.best_place = 3 then '3-4'
        when placed.best_place = 5 then '5-8'
        when placed.best_place = 9 then '9-16'
        when placed.best_place = 17 then '17-32'
    end as placement_band,
    case
        when placed.best_place = 1 then 'Champion'
        when placed.best_place = 2 then 'Runner-up'
        when placed.best_place = 3 then 'Semi-finalist'
        when placed.best_place = 5 then 'Quarter-finalist'
        when placed.best_place = 9 then 'Round of 16'
        when placed.best_place = 17 then 'Group stage'
    end as classification,
    club.club_name,
    placed.group_code,
    placed.group_position,
    placed.points as group_points
from placed
inner join vl.club as club
    on club.club_id = placed.club_id
order by
    placed.best_place,
    placed.group_position,
    placed.points desc,
    placed.goal_difference desc,
    placed.goals_for desc,
    placed.club_id;
-- @end

-- @overkill
-- Step 1: do the ways out of the competition account for every club that entered?
with way_out as (
    select
        (
            select count(distinct tie.loser_club_id)
            from vl.v_knockout_tie_result as tie
        ) as knockout_losers,
        (
            select count(tie.winner_club_id)
            from vl.v_knockout_tie_result as tie
            where tie.stage_code = 'FINAL'
        ) as final_winners,
        (
            select count(*)
            from vl.v_group_standing as standing
            where standing.group_position > 2
        ) as group_exits,
        (
            select count(*)
            from vl.season_entry as entry
        ) as clubs_entered
)
select
    way_out.knockout_losers,
    way_out.final_winners,
    way_out.group_exits,
    way_out.knockout_losers + way_out.final_winners + way_out.group_exits as clubs_accounted_for,
    way_out.clubs_entered
from way_out;

-- Step 2: do the raw scores of Group D give the same table as the view?
with match_side as (
    select
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.group_code = 'D'
    union all
    select
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.group_code = 'D'
),
rebuilt as (
    select
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for) - sum(match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from match_side
    group by match_side.club_id
)
select
    club.club_name,
    rebuilt.points,
    rebuilt.goal_difference,
    rebuilt.goals_for,
    entry.draw_order,
    row_number() over (
        order by
            rebuilt.points desc,
            rebuilt.goal_difference desc,
            rebuilt.goals_for desc,
            entry.draw_order
    ) as position_from_scores,
    standing.group_position as position_in_view
from rebuilt
inner join vl.season_entry as entry
    on entry.club_id = rebuilt.club_id
inner join vl.v_group_standing as standing
    on standing.club_id = rebuilt.club_id
inner join vl.club as club
    on club.club_id = rebuilt.club_id
order by position_from_scores;

-- Step 3: how many matches did the clubs in each band of the finished view play?
with club_match as (
    select fixture.home_club_id as club_id
    from vl.fixture as fixture
    where fixture.fixture_status = 'completed'
    union all
    select fixture.away_club_id as club_id
    from vl.fixture as fixture
    where fixture.fixture_status = 'completed'
),
club_total as (
    select
        club_match.club_id,
        count(*) as matches_played
    from club_match
    group by club_match.club_id
)
select
    classified.placement_band,
    classified.classification,
    count(*) as clubs,
    min(club_total.matches_played) as fewest_matches,
    max(club_total.matches_played) as most_matches,
    sum(club_total.matches_played) as club_matches
from vl.v_final_classification as classified
inner join club_total
    on club_total.club_id = classified.club_id
group by
    classified.placement_band,
    classified.classification
order by min(classified.display_order);

-- Answer: place each club by the last stage it played in, not by the tie it lost
with club_stage as (
    select
        fixture.home_club_id as club_id,
        stage.stage_order
    from vl.fixture as fixture
    inner join vl.stage as stage
        on stage.stage_code = fixture.stage_code
    where fixture.fixture_status = 'completed'
    union all
    select
        fixture.away_club_id as club_id,
        stage.stage_order
    from vl.fixture as fixture
    inner join vl.stage as stage
        on stage.stage_code = fixture.stage_code
    where fixture.fixture_status = 'completed'
),
last_stage as (
    select
        club_stage.club_id,
        max(club_stage.stage_order) as stage_order
    from club_stage
    group by club_stage.club_id
),
placed as (
    select
        last_stage.club_id,
        case
            when won_final.tie_id is not null then 1
            when stage.stage_code = 'FINAL' then 2
            when stage.stage_code = 'SF' then 3
            when stage.stage_code = 'QF' then 5
            when stage.stage_code = 'R16' then 9
            when stage.stage_code = 'GROUP' then 17
        end as best_place
    from last_stage
    inner join vl.stage as stage
        on stage.stage_order = last_stage.stage_order
    left join vl.v_knockout_tie_result as won_final
        on won_final.winner_club_id = last_stage.club_id
        and won_final.stage_code = 'FINAL'
)
select
    case
        when placed.best_place = 1 then '1'
        when placed.best_place = 2 then '2'
        when placed.best_place = 3 then '3-4'
        when placed.best_place = 5 then '5-8'
        when placed.best_place = 9 then '9-16'
        when placed.best_place = 17 then '17-32'
    end as placement_band,
    case
        when placed.best_place = 1 then 'Champion'
        when placed.best_place = 2 then 'Runner-up'
        when placed.best_place = 3 then 'Semi-finalist'
        when placed.best_place = 5 then 'Quarter-finalist'
        when placed.best_place = 9 then 'Round of 16'
        when placed.best_place = 17 then 'Group stage'
    end as classification,
    club.club_name,
    standing.group_code,
    standing.group_position,
    standing.points as group_points
from placed
inner join vl.v_group_standing as standing
    on standing.club_id = placed.club_id
inner join vl.club as club
    on club.club_id = placed.club_id
order by
    placed.best_place,
    standing.group_position,
    standing.points desc,
    standing.goal_difference desc,
    standing.goals_for desc,
    placed.club_id;
-- @end


-- =====================================================================
-- @exercise D21-Q02: Identify the champion and runner-up
-- @kind: read
-- @order: none
-- =====================================================================

-- @standard
select
    fixture.match_date,
    home_club.club_name as home_club_name,
    result.home_goals,
    result.away_goals,
    away_club.club_name as away_club_name,
    result.home_shootout,
    result.away_shootout,
    case
        when tie.decided_by_shootout then 'shootout'
        else 'goals'
    end as decided_by,
    champion.club_name as champion,
    runner_up.club_name as runner_up
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
inner join vl.v_knockout_tie_result as tie
    on tie.tie_id = fixture.tie_id
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
inner join vl.club as champion
    on champion.club_id = tie.winner_club_id
inner join vl.club as runner_up
    on runner_up.club_id = tie.loser_club_id
where fixture.stage_code = 'FINAL';
-- @end

-- @overkill
-- Step 1: is there one final, has it been played, and was the ground neutral?
select
    count(*) as finals,
    count(*) filter (where fixture.fixture_status = 'completed') as finals_played,
    count(*) filter (where fixture.is_neutral) as at_neutral_ground
from vl.fixture as fixture
where fixture.stage_code = 'FINAL';

-- Step 2: does a rule that looks only at goals name the right winner of a level tie?
select
    tie.stage_code,
    side_1.club_name as side_1_name,
    tie.side_1_goals,
    tie.side_2_goals,
    side_2.club_name as side_2_name,
    tie.side_1_shootout,
    tie.side_2_shootout,
    case
        when tie.side_1_goals > tie.side_2_goals then side_1.club_name
        else side_2.club_name
    end as winner_by_goals_only,
    winner.club_name as recorded_winner
from vl.v_knockout_tie_result as tie
inner join vl.club as side_1
    on side_1.club_id = tie.side_1_club_id
inner join vl.club as side_2
    on side_2.club_id = tie.side_2_club_id
inner join vl.club as winner
    on winner.club_id = tie.winner_club_id
where tie.decided_by_shootout
order by tie.tie_id;

-- Step 3: which finalists do the control totals name, worked out outside PostgreSQL?
select
    control.control_name,
    club.club_name
from vl.control_total as control
inner join vl.club as club
    on club.club_id = control.expected_value
where control.control_name in ('champion_club_id', 'runner_up_club_id')
order by control.control_name;

-- Answer: decide the final from its stored score, goals first and then the shootout
with final_match as (
    select
        fixture.match_date,
        home_club.club_name as home_club_name,
        result.home_goals,
        result.away_goals,
        away_club.club_name as away_club_name,
        result.home_shootout,
        result.away_shootout,
        case
            when result.home_goals > result.away_goals then 'home'
            when result.away_goals > result.home_goals then 'away'
            when result.home_shootout > result.away_shootout then 'home'
            when result.away_shootout > result.home_shootout then 'away'
        end as winning_side
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    inner join vl.club as home_club
        on home_club.club_id = fixture.home_club_id
    inner join vl.club as away_club
        on away_club.club_id = fixture.away_club_id
    where fixture.stage_code = 'FINAL'
)
select
    final_match.match_date,
    final_match.home_club_name,
    final_match.home_goals,
    final_match.away_goals,
    final_match.away_club_name,
    final_match.home_shootout,
    final_match.away_shootout,
    case
        when final_match.home_goals = final_match.away_goals then 'shootout'
        else 'goals'
    end as decided_by,
    case
        when final_match.winning_side = 'home' then final_match.home_club_name
        when final_match.winning_side = 'away' then final_match.away_club_name
    end as champion,
    case
        when final_match.winning_side = 'home' then final_match.away_club_name
        when final_match.winning_side = 'away' then final_match.home_club_name
    end as runner_up
from final_match;
-- @end


-- =====================================================================
-- @exercise D21-Q03: Verify the final entitlements
-- @kind: read
-- @order: net_amount desc, club_id
-- @baseline: database/scenarios/setup_day21.sql
-- =====================================================================

-- @standard
with frozen as (
    select
        obligation.club_id,
        obligation.net_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    club.club_name,
    entitlement.gross_amount,
    entitlement.adjustment_amount,
    entitlement.net_amount,
    frozen.net_amount as frozen_net_amount,
    entitlement.net_amount - frozen.net_amount as difference
from vl.v_club_entitlement as entitlement
full join frozen
    on frozen.club_id = entitlement.club_id
inner join vl.club as club
    on club.club_id = coalesce(entitlement.club_id, frozen.club_id)
order by entitlement.net_amount desc, club.club_id;
-- @end

-- @overkill
-- Step 1: which batch is this, under which rules, and who proposed and approved it?
select
    batch.batch_ref,
    batch.calculation_date,
    ruleset.ruleset_ref,
    ruleset.status as ruleset_status,
    batch.proposed_by,
    batch.approved_by,
    batch.approved_on
from vl.settlement_batch as batch
inner join vl.prize_ruleset as ruleset
    on ruleset.ruleset_id = batch.ruleset_id
where batch.batch_ref = 'VL2026-FINAL';

-- Step 2: which adjustments exist, and which of them count?
select
    adjustment.adjustment_ref,
    club.club_name,
    adjustment.amount,
    adjustment.status,
    adjustment.authorised_by,
    adjustment.reason
from vl.prize_adjustment as adjustment
inner join vl.club as club
    on club.club_id = adjustment.club_id
order by adjustment.adjustment_ref;

-- Step 3: does every single award match, not only the club totals?
with frozen_award as (
    select
        obligation.club_id,
        component.trigger_event,
        component.trigger_key,
        component.amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    inner join vl.settlement_obligation_component as component
        on component.obligation_id = obligation.obligation_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    count(award.club_id) as awards_now,
    count(frozen_award.club_id) as awards_in_batch,
    count(*) filter (where award.amount = frozen_award.amount) as awards_that_match,
    count(*) filter (where award.club_id is null) as only_in_batch,
    count(*) filter (where frozen_award.club_id is null) as missing_from_batch
from vl.v_entitlement_component as award
full join frozen_award
    on frozen_award.club_id = award.club_id
    and frozen_award.trigger_event = award.trigger_event
    and frozen_award.trigger_key = award.trigger_key;

-- Step 4: does the batch fit inside the approved pool and the available cash?
with batch_total as (
    select sum(obligation.net_amount) as net_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    batch_total.net_amount as batch_amount,
    pool.approved_amount as pool_limit,
    pool.approved_amount - batch_total.net_amount as left_in_pool,
    headroom.funding_headroom,
    headroom.funding_headroom - batch_total.net_amount as headroom_left
from batch_total
cross join vl.prize_pool as pool
inner join vl.v_funding_headroom as headroom
    on headroom.season_id = pool.season_id;

-- Answer: rebuild each amount from single awards and approved adjustments, then compare
with award_total as (
    select
        award.club_id,
        sum(award.amount) as gross_amount
    from vl.v_entitlement_component as award
    group by award.club_id
),
adjustment_total as (
    select
        adjustment.club_id,
        sum(adjustment.amount) as adjustment_amount
    from vl.prize_adjustment as adjustment
    where adjustment.status = 'approved'
    group by adjustment.club_id
),
rebuilt as (
    select
        award_total.club_id,
        award_total.gross_amount,
        coalesce(adjustment_total.adjustment_amount, 0) as adjustment_amount,
        award_total.gross_amount + coalesce(adjustment_total.adjustment_amount, 0) as net_amount
    from award_total
    left join adjustment_total
        on adjustment_total.club_id = award_total.club_id
),
frozen as (
    select
        obligation.club_id,
        obligation.net_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    club.club_name,
    rebuilt.gross_amount,
    rebuilt.adjustment_amount,
    rebuilt.net_amount,
    frozen.net_amount as frozen_net_amount,
    rebuilt.net_amount - frozen.net_amount as difference
from rebuilt
full join frozen
    on frozen.club_id = rebuilt.club_id
inner join vl.club as club
    on club.club_id = coalesce(rebuilt.club_id, frozen.club_id)
order by
    rebuilt.net_amount desc,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D21-Q04: Settle the season
-- @kind: write
-- @baseline: database/scenarios/setup_day21.sql
-- @transaction: commit
-- =====================================================================

-- @standard
-- Step 1: the batch before anyone is paid
select
    batch_ref,
    payment_status,
    count(*) as clubs,
    sum(approved_amount) as approved,
    sum(amount_paid) as paid,
    sum(outstanding) as outstanding
from vl.v_club_settlement
group by
    batch_ref,
    payment_status;

begin;

-- A test: make the pool one penny smaller than the batch
update vl.prize_pool
set approved_amount = (select sum(net_amount) from vl.settlement_obligation) - 0.01
where pool_id = 1;

-- Expect error VL102: the batch is over the approved pool
-- @expect-error: VL102
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

rollback;

begin;

-- Step 2: pay every outstanding balance in the batch
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

commit;

-- Step 3: the same call again, as if someone had pressed the button twice
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

-- Answer: the batch after payment
select
    batch_ref,
    payment_status,
    count(*) as clubs,
    sum(approved_amount) as approved,
    sum(amount_paid) as paid,
    sum(outstanding) as outstanding
from vl.v_club_settlement
group by
    batch_ref,
    payment_status;
-- @end

-- @overkill
-- Step 1: the batch, its payments and its audit trail before I start
select
    batch.batch_status,
    (select count(*) from vl.settlement_obligation as obligation) as obligations,
    (select count(*) from vl.settlement_payment as payment) as payments,
    (select count(*) from vl.settlement_event as event) as events,
    (select pool.approved_amount from vl.prize_pool as pool) as pool_limit
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-FINAL';

begin;

savepoint before_tests;

-- Expect error VL102: one penny more than club 204 is owed
-- @expect-error: VL102
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-FINAL', 204, 1, 9500000.01, date '2026-12-28', 'Payments Officer') as instalment;

rollback to savepoint before_tests;

-- A second test: make the pool one penny smaller than the batch
update vl.prize_pool
set approved_amount = (select sum(obligation.net_amount) from vl.settlement_obligation as obligation) - 0.01
where pool_id = 1;

-- Expect error VL102: the batch is over the approved pool
-- @expect-error: VL102
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

rollback to savepoint before_tests;

-- Step 2: did the two refusals leave anything behind?
select
    batch.batch_status,
    (select count(*) from vl.settlement_obligation as obligation) as obligations,
    (select count(*) from vl.settlement_payment as payment) as payments,
    (select count(*) from vl.settlement_event as event) as events,
    (select pool.approved_amount from vl.prize_pool as pool) as pool_limit
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-FINAL';

-- Step 3: pay every outstanding balance in the batch
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 4: before I commit, was each club paid once and exactly?
with paid as (
    select
        payment.obligation_id,
        count(*) as payments,
        sum(payment.amount) as amount_paid
    from vl.settlement_payment as payment
    group by payment.obligation_id
)
select
    count(*) as obligations,
    count(*) filter (where paid.payments = 1) as paid_once,
    count(*) filter (where paid.amount_paid = obligation.net_amount) as paid_exactly,
    sum(obligation.net_amount) as approved,
    sum(paid.amount_paid) as paid
from vl.settlement_batch as batch
inner join vl.settlement_obligation as obligation
    on obligation.batch_id = batch.batch_id
left join paid
    on paid.obligation_id = obligation.obligation_id
where batch.batch_ref = 'VL2026-FINAL';

commit;

-- Step 5: the same call again, after the commit
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

-- Expect error VL100: a paid batch cannot be cancelled
-- @expect-error: VL100
select cancellation.outcome, cancellation.payee_count, cancellation.total_amount
from vl.cancel_settlement('VL2026-FINAL', 'Payments Officer') as cancellation;

-- Step 6: who did what, according to the audit trail?
select
    event.event_type,
    event.event_on,
    event.actor,
    event.detail
from vl.settlement_event as event
order by event.event_id;

-- Answer: the batch after payment
select
    settlement.batch_ref,
    settlement.payment_status,
    count(*) as clubs,
    sum(settlement.approved_amount) as approved,
    sum(settlement.amount_paid) as paid,
    sum(settlement.outstanding) as outstanding
from vl.v_club_settlement as settlement
group by
    settlement.batch_ref,
    settlement.payment_status;
-- @end

-- @check
select
    batch.batch_ref,
    batch.batch_status,
    batch.approved_by,
    batch.approved_on,
    pool.approved_amount as pool_limit
from vl.settlement_batch as batch
inner join vl.prize_pool as pool
    on pool.pool_id = batch.pool_id
order by batch.batch_ref;

select
    obligation.club_id,
    obligation.net_amount,
    obligation.obligation_status,
    payment.payment_ref,
    payment.instalment_no,
    payment.paid_on,
    payment.amount,
    payment.paid_by
from vl.settlement_obligation as obligation
left join vl.settlement_payment as payment
    on payment.obligation_id = obligation.obligation_id
order by
    obligation.club_id,
    payment.instalment_no;

select
    event_type,
    event_on,
    actor,
    detail
from vl.settlement_event
order by event_id;
-- @end


-- =====================================================================
-- @exercise D21-Q05: Deliver the settlement report and dashboard
-- @kind: write
-- @baseline: database/scenarios/setup_day21.sql
-- @transaction: commit
-- =====================================================================

-- @standard
begin;

-- Step 1: make sure the batch is paid. After D21-Q04 this adds nothing
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

commit;

-- Step 2: the club settlement report, one row for each club
select
    club_name,
    classification,
    gross_entitlement,
    adjustments,
    net_entitlement,
    amount_paid,
    outstanding,
    payment_status
from vl.v_club_settlement
order by display_order;

-- Step 3: the competition dashboard, one row for each measure
select
    section,
    measure,
    amount
from vl.v_competition_dashboard
order by line_no;

-- Answer: six comparisons that should each end on 0.00
with report as (
    select
        sum(gross_entitlement) as gross,
        sum(adjustments) as adjustments,
        sum(net_entitlement) as due,
        sum(approved_amount) as approved,
        sum(amount_paid) as paid,
        sum(outstanding) as outstanding
    from vl.v_club_settlement
),
ledger as (
    select
        (select approved_amount from vl.prize_pool) as pool_limit,
        (select amount from vl.v_competition_dashboard where line_no = 39) as unallocated,
        (select sum(amount) from vl.settlement_payment) as payments,
        (
            select -sum(signed_amount)
            from vl.v_cash_movement
            where source_table = 'settlement_payment'
                and owner_id = 1
        ) as cash_out
),
check_line as (
    select
        1 as check_no,
        'gross awards plus adjustments against due' as comparison,
        report.gross + report.adjustments as first_amount,
        report.due as second_amount
    from report
    union all
    select
        2 as check_no,
        'due against approved' as comparison,
        report.due as first_amount,
        report.approved as second_amount
    from report
    union all
    select
        3 as check_no,
        'due minus paid against outstanding' as comparison,
        report.due - report.paid as first_amount,
        report.outstanding as second_amount
    from report
    union all
    select
        4 as check_no,
        'pool limit minus approved against unallocated' as comparison,
        ledger.pool_limit - report.approved as first_amount,
        ledger.unallocated as second_amount
    from report
    cross join ledger
    union all
    select
        5 as check_no,
        'paid in the report against payment rows' as comparison,
        report.paid as first_amount,
        ledger.payments as second_amount
    from report
    cross join ledger
    union all
    select
        6 as check_no,
        'payment rows against organiser cash out' as comparison,
        ledger.payments as first_amount,
        ledger.cash_out as second_amount
    from ledger
)
select
    check_no,
    comparison,
    first_amount,
    second_amount,
    first_amount - second_amount as difference
from check_line
order by check_no;
-- @end

-- @overkill
begin;

-- Step 1: make sure the batch is paid. After D21-Q04 this adds nothing
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

commit;

-- Step 2: which rows lead from the pool limit to the unallocated amount?
with bridge as (
    select
        1 as line_no,
        'Approved pool' as item,
        pool.approved_amount as amount
    from vl.prize_pool as pool
    union all
    select
        2 as line_no,
        'Gross awards, 32 clubs' as item,
        -sum(component.amount) as amount
    from vl.settlement_obligation_component as component
    union all
    select
        2 + row_number() over (order by adjustment.adjustment_ref) as line_no,
        concat(adjustment.adjustment_ref, ', ', club.club_name) as item,
        -adjustment.amount as amount
    from vl.prize_adjustment as adjustment
    inner join vl.club as club
        on club.club_id = adjustment.club_id
    where adjustment.status = 'approved'
)
select
    bridge.line_no,
    bridge.item,
    bridge.amount,
    sum(bridge.amount) over (order by bridge.line_no) as left_in_pool
from bridge
order by bridge.line_no;

-- Step 3: the batch audit. Is every club in the batch right on its own?
with award_total as (
    select
        component.obligation_id,
        sum(component.amount) as awards
    from vl.settlement_obligation_component as component
    group by component.obligation_id
),
paid as (
    select
        payment.obligation_id,
        count(*) as payments,
        sum(payment.amount) as amount_paid
    from vl.settlement_payment as payment
    group by payment.obligation_id
)
select
    batch.batch_ref,
    count(*) as clubs,
    count(*) filter (
        where award_total.awards + obligation.adjustment_amount = obligation.net_amount
    ) as awards_add_up,
    count(*) filter (where paid.payments = 1) as paid_once,
    count(*) filter (where paid.amount_paid = obligation.net_amount) as paid_exactly,
    count(*) filter (where paid.amount_paid > obligation.net_amount) as paid_too_much,
    count(*) filter (where paid.obligation_id is null) as not_paid
from vl.settlement_batch as batch
inner join vl.settlement_obligation as obligation
    on obligation.batch_id = batch.batch_id
left join award_total
    on award_total.obligation_id = obligation.obligation_id
left join paid
    on paid.obligation_id = obligation.obligation_id
where batch.batch_ref = 'VL2026-FINAL'
group by batch.batch_ref;

-- Step 4: what did the prize change for three clubs with different seasons?
with cash_position as (
    select
        opening.entity_id as club_id,
        opening.amount + sum(movement.signed_amount) filter (
            where movement.source_table <> 'settlement_payment'
        ) as cash_before_prizes,
        opening.amount + sum(movement.signed_amount) as cash_after_prizes
    from vl.opening_cash as opening
    inner join vl.v_cash_movement as movement
        on movement.owner_id = opening.entity_id
        and movement.cash_date >= opening.as_of_date
    where opening.entity_id in (202, 204, 306)
        and movement.cash_date <= (
            select dates.as_of_date
            from vl.named_date as dates
            where dates.date_code = 'SETTLEMENT'
        )
    group by
        opening.entity_id,
        opening.amount
)
select
    settlement.club_name,
    settlement.classification,
    finance.operating_result,
    settlement.net_entitlement as prize,
    finance.post_distribution_result,
    round(finance.operating_costs / 12, 2) as average_month_of_costs,
    cash_position.cash_before_prizes,
    cash_position.cash_after_prizes
from vl.v_club_settlement as settlement
inner join vl.v_club_financial_year as finance
    on finance.club_id = settlement.club_id
    and finance.financial_year = 2026
inner join cash_position
    on cash_position.club_id = settlement.club_id
order by settlement.display_order;

-- Answer: the same six comparisons, from the tables behind the reports
with club_line as (
    select
        obligation.obligation_id,
        obligation.adjustment_amount,
        obligation.net_amount,
        case
            when obligation.obligation_status in ('approved', 'partially_paid', 'paid') then obligation.net_amount
            else 0.00
        end as approved_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
),
award_total as (
    select
        component.obligation_id,
        sum(component.amount) as awards
    from vl.settlement_obligation_component as component
    group by component.obligation_id
),
paid as (
    select
        payment.obligation_id,
        sum(payment.amount) as amount_paid
    from vl.settlement_payment as payment
    group by payment.obligation_id
),
report as (
    select
        sum(award_total.awards) as gross,
        sum(club_line.adjustment_amount) as adjustments,
        sum(club_line.net_amount) as due,
        sum(club_line.approved_amount) as approved,
        sum(coalesce(paid.amount_paid, 0.00)) as paid,
        sum(club_line.approved_amount - coalesce(paid.amount_paid, 0.00)) as outstanding
    from club_line
    left join award_total
        on award_total.obligation_id = club_line.obligation_id
    left join paid
        on paid.obligation_id = club_line.obligation_id
),
ledger as (
    select
        (select pool.approved_amount from vl.prize_pool as pool) as pool_limit,
        (
            select pool.approved_amount - sum(entitlement.net_amount)
            from vl.prize_pool as pool
            inner join vl.v_club_entitlement as entitlement
                on entitlement.season_id = pool.season_id
            group by pool.approved_amount
        ) as unallocated,
        (select sum(payment.amount) from vl.settlement_payment as payment) as payments,
        (
            select -sum(movement.signed_amount)
            from vl.v_cash_movement as movement
            where movement.source_table = 'settlement_payment'
                and movement.owner_id = 1
        ) as cash_out
),
check_line as (
    select
        1 as check_no,
        'gross awards plus adjustments against due' as comparison,
        report.gross + report.adjustments as first_amount,
        report.due as second_amount
    from report
    union all
    select
        2 as check_no,
        'due against approved' as comparison,
        report.due as first_amount,
        report.approved as second_amount
    from report
    union all
    select
        3 as check_no,
        'due minus paid against outstanding' as comparison,
        report.due - report.paid as first_amount,
        report.outstanding as second_amount
    from report
    union all
    select
        4 as check_no,
        'pool limit minus approved against unallocated' as comparison,
        ledger.pool_limit - report.approved as first_amount,
        ledger.unallocated as second_amount
    from report
    cross join ledger
    union all
    select
        5 as check_no,
        'paid in the report against payment rows' as comparison,
        report.paid as first_amount,
        ledger.payments as second_amount
    from report
    cross join ledger
    union all
    select
        6 as check_no,
        'payment rows against organiser cash out' as comparison,
        ledger.payments as first_amount,
        ledger.cash_out as second_amount
    from ledger
)
select
    check_line.check_no,
    check_line.comparison,
    check_line.first_amount,
    check_line.second_amount,
    check_line.first_amount - check_line.second_amount as difference
from check_line
order by check_line.check_no;
-- @end

-- @check
select
    batch.batch_ref,
    batch.batch_status,
    batch.approved_by,
    batch.approved_on,
    pool.approved_amount as pool_limit
from vl.settlement_batch as batch
inner join vl.prize_pool as pool
    on pool.pool_id = batch.pool_id
order by batch.batch_ref;

select
    obligation.club_id,
    obligation.net_amount,
    obligation.obligation_status,
    payment.payment_ref,
    payment.instalment_no,
    payment.paid_on,
    payment.amount,
    payment.paid_by
from vl.settlement_obligation as obligation
left join vl.settlement_payment as payment
    on payment.obligation_id = obligation.obligation_id
order by
    obligation.club_id,
    payment.instalment_no;

select
    event_type,
    event_on,
    actor,
    detail
from vl.settlement_event
order by event_id;
-- @end
