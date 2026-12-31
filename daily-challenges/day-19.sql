-- @day: 19
-- @title: Calculate entitlements
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 19: Calculate entitlements
--
-- Lesson: daily-challenges/day-19.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Nothing here approves or pays an
-- award. Place the cursor in one query and choose
-- SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D19-Q01: Calculate the participation awards
-- @kind: read
-- @order: club_id
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    entry.entry_status,
    rule.amount as award_amount
from vl.season_entry as entry
inner join vl.prize_ruleset as ruleset
    on ruleset.season_id = entry.season_id
    and ruleset.status = 'approved'
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
    and rule.trigger_event = 'entry'
inner join vl.club as club
    on club.club_id = entry.club_id
where entry.entry_status = 'eligible'
order by club.club_id;
-- @end

-- @overkill
-- Step 1: which rules are approved, and what does each one pay?
select
    ruleset.ruleset_ref,
    rule.trigger_event,
    rule.award_group,
    rule.award_basis,
    rule.exclusive_group,
    rule.amount
from vl.prize_ruleset as ruleset
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
where ruleset.status = 'approved'
order by
    rule.amount desc,
    rule.trigger_event;

-- Step 2: who entered, and with which status?
select
    entry.entry_status,
    count(*) as entries,
    count(distinct entry.club_id) as different_clubs
from vl.season_entry as entry
group by entry.entry_status
order by entry.entry_status;

-- Step 3: does count times rate agree with the database's own view?
with eligible as (
    select count(*) as entries
    from vl.season_entry as entry
    where entry.entry_status = 'eligible'
),
priced_by_view as (
    select sum(component.amount) as view_total
    from vl.v_entitlement_component as component
    where component.trigger_event = 'entry'
)
select
    eligible.entries,
    rule.amount as amount_each,
    eligible.entries * rule.amount as count_times_rate,
    priced_by_view.view_total
from vl.prize_ruleset as ruleset
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
cross join eligible
cross join priced_by_view
where ruleset.status = 'approved'
    and rule.trigger_event = 'entry';

-- Answer: the same awards, starting from the club register and keeping every club
select
    club.club_id,
    club.club_name,
    entry.entry_status,
    case
        when entry.entry_status = 'eligible' then rule.amount
        else 0.00
    end as award_amount
from vl.club as club
left join vl.season_entry as entry
    on entry.club_id = club.club_id
left join vl.prize_ruleset as ruleset
    on ruleset.season_id = entry.season_id
    and ruleset.status = 'approved'
left join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
    and rule.trigger_event = 'entry'
order by club.club_id;
-- @end


-- =====================================================================
-- @exercise D19-Q02: Calculate the win and draw awards
-- @kind: read
-- @order: fixture_id, club_id
-- =====================================================================

-- @standard
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
match_side as (
    select
        fixture.fixture_id,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
        and fixture.fixture_status = 'completed'
    union all
    select
        fixture.fixture_id,
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
        and fixture.fixture_status = 'completed'
),
outcome as (
    select
        fixture_id,
        club_id,
        goals_for,
        goals_against,
        case
            when goals_for > goals_against then 'group_win'
            when goals_for = goals_against then 'group_draw'
        end as trigger_event
    from match_side
)
select
    outcome.fixture_id,
    outcome.club_id,
    club.club_name,
    outcome.goals_for,
    outcome.goals_against,
    outcome.trigger_event,
    approved_rule.amount as award_amount
from outcome
inner join approved_rule
    on approved_rule.trigger_event = outcome.trigger_event
inner join vl.club as club
    on club.club_id = outcome.club_id
order by outcome.fixture_id, outcome.club_id;
-- @end

-- @overkill
-- Step 1: from the matches and the rules alone, how much should be awarded?
with group_match as (
    select
        count(*) as matches,
        count(*) filter (where result.home_goals = result.away_goals) as drawn_matches
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
        and fixture.fixture_status = 'completed'
),
rate as (
    select
        max(rule.amount) filter (where rule.trigger_event = 'group_win') as per_win,
        max(rule.amount) filter (where rule.trigger_event = 'group_draw') as per_draw
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
)
select
    group_match.matches,
    group_match.drawn_matches,
    group_match.matches * rate.per_win as if_no_draws,
    rate.per_win - 2 * rate.per_draw as less_per_draw,
    group_match.matches * rate.per_win
        - group_match.drawn_matches * (rate.per_win - 2 * rate.per_draw) as expected_total
from group_match
cross join rate;

-- Step 2: what does the database's own view award?
select
    component.trigger_event,
    count(*) as awards,
    count(distinct component.fixture_id) as different_matches,
    min(component.amount) as amount_each,
    sum(component.amount) as view_total
from vl.v_entitlement_component as component
where component.award_group = 'group_result'
group by component.trigger_event
order by component.trigger_event;

-- Step 3: do the wins and draws in the group table give each club the same money?
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
by_match as (
    select
        match_side.club_id,
        sum(approved_rule.amount) as match_awards
    from vl.v_match_side as match_side
    inner join approved_rule
        on (approved_rule.trigger_event = 'group_win' and match_side.goals_for > match_side.goals_against)
        or (approved_rule.trigger_event = 'group_draw' and match_side.goals_for = match_side.goals_against)
    where match_side.stage_code = 'GROUP'
    group by match_side.club_id
),
by_table as (
    select
        standing.club_id,
        standing.won * win_rule.amount + standing.drawn * draw_rule.amount as table_awards
    from vl.v_group_standing as standing
    inner join approved_rule as win_rule
        on win_rule.trigger_event = 'group_win'
    inner join approved_rule as draw_rule
        on draw_rule.trigger_event = 'group_draw'
)
select
    count(*) as clubs_in_table,
    count(*) filter (
        where coalesce(by_match.match_awards, 0.00) = by_table.table_awards
    ) as clubs_that_agree,
    sum(by_table.table_awards) as table_total,
    sum(by_match.match_awards) as match_total
from by_table
left join by_match
    on by_match.club_id = by_table.club_id;

-- Answer: the same awards, with each rule choosing the results it pays for
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
)
select
    match_side.fixture_id,
    match_side.club_id,
    club.club_name,
    match_side.goals_for,
    match_side.goals_against,
    approved_rule.trigger_event,
    approved_rule.amount as award_amount
from vl.v_match_side as match_side
inner join approved_rule
    on (approved_rule.trigger_event = 'group_win' and match_side.goals_for > match_side.goals_against)
    or (approved_rule.trigger_event = 'group_draw' and match_side.goals_for = match_side.goals_against)
inner join vl.club as club
    on club.club_id = match_side.club_id
where match_side.stage_code = 'GROUP'
order by
    match_side.fixture_id,
    match_side.club_id;
-- @end


-- =====================================================================
-- @exercise D19-Q03: Calculate the stage awards
-- @kind: read
-- @order: club_id, then the sequence of the stages
-- =====================================================================

-- @standard
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
knockout_side as (
    select
        stage_code,
        home_club_id as club_id
    from vl.fixture
    where stage_code in ('R16', 'QF', 'SF')
        and fixture_status = 'completed'
    union all
    select
        stage_code,
        away_club_id as club_id
    from vl.fixture
    where stage_code in ('R16', 'QF', 'SF')
        and fixture_status = 'completed'
),
stage_reached as (
    select
        club_id,
        'GROUP' as stage_code,
        played as matches_played,
        'group_qualified' as trigger_event
    from vl.v_group_standing
    where group_position <= 2
    union all
    select
        club_id,
        stage_code,
        count(*) as matches_played,
        concat(lower(stage_code), '_appearance') as trigger_event
    from knockout_side
    group by
        club_id,
        stage_code
)
select
    stage_reached.club_id,
    club.club_name,
    stage.stage_name,
    stage_reached.matches_played,
    stage_reached.trigger_event,
    approved_rule.amount as award_amount
from stage_reached
inner join approved_rule
    on approved_rule.trigger_event = stage_reached.trigger_event
inner join vl.stage as stage
    on stage.stage_code = stage_reached.stage_code
inner join vl.club as club
    on club.club_id = stage_reached.club_id
order by stage_reached.club_id, stage.stage_order;
-- @end

-- @overkill
-- Step 1: what would happen if every leg earned the award?
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
)
select
    match_side.stage_code,
    count(distinct match_side.tie_id) as ties,
    count(*) as rows_by_match,
    count(distinct match_side.club_id) as different_clubs,
    sum(approved_rule.amount) as wrong_total_by_match,
    count(distinct match_side.club_id) * min(approved_rule.amount) as right_total_by_club
from vl.v_match_side as match_side
inner join approved_rule
    on approved_rule.trigger_event = concat(lower(match_side.stage_code), '_appearance')
group by match_side.stage_code
order by rows_by_match desc;

-- Step 2: are the qualifiers the same clubs that played in the Round of 16?
with qualifier as (
    select standing.club_id
    from vl.v_group_standing as standing
    where standing.group_position <= 2
),
round_of_16 as (
    select distinct match_side.club_id
    from vl.v_match_side as match_side
    where match_side.stage_code = 'R16'
)
select
    count(qualifier.club_id) as qualifiers,
    count(round_of_16.club_id) as round_of_16_clubs,
    count(*) filter (where round_of_16.club_id is null) as qualified_but_did_not_play,
    count(*) filter (where qualifier.club_id is null) as played_but_did_not_qualify
from qualifier
full join round_of_16
    on round_of_16.club_id = qualifier.club_id;

-- Step 3: what does the database's own view award for each stage?
select
    component.trigger_event,
    count(*) as awards,
    count(distinct component.club_id) as different_clubs,
    min(component.amount) as amount_each,
    sum(component.amount) as view_total
from vl.v_entitlement_component as component
where component.award_group in ('qualification', 'stage')
group by component.trigger_event
order by
    awards desc,
    component.trigger_event;

-- Answer: the same awards, starting from the ties, which hold each pairing once
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
stage_reached as (
    select
        standing.club_id,
        'GROUP' as stage_code,
        standing.played as matches_played,
        'group_qualified' as trigger_event
    from vl.v_group_standing as standing
    where standing.group_position <= 2
    union all
    select
        tie.side_1_club_id as club_id,
        tie.stage_code,
        tie.legs_played as matches_played,
        concat(lower(tie.stage_code), '_appearance') as trigger_event
    from vl.v_knockout_tie_result as tie
    where tie.legs_played > 0
    union all
    select
        tie.side_2_club_id as club_id,
        tie.stage_code,
        tie.legs_played as matches_played,
        concat(lower(tie.stage_code), '_appearance') as trigger_event
    from vl.v_knockout_tie_result as tie
    where tie.legs_played > 0
)
select
    stage_reached.club_id,
    club.club_name,
    stage.stage_name,
    stage_reached.matches_played,
    stage_reached.trigger_event,
    approved_rule.amount as award_amount
from stage_reached
inner join approved_rule
    on approved_rule.trigger_event = stage_reached.trigger_event
inner join vl.stage as stage
    on stage.stage_code = stage_reached.stage_code
inner join vl.club as club
    on club.club_id = stage_reached.club_id
order by
    stage_reached.club_id,
    stage.stage_order;
-- @end


-- =====================================================================
-- @exercise D19-Q04: Calculate the finalist awards
-- @kind: read
-- @order: award_amount desc, club_id
-- =====================================================================

-- @standard
with approved_rule as (
    select
        rule.trigger_event,
        rule.exclusive_group,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
finalist as (
    select
        tie_id,
        winner_club_id as club_id,
        'champion' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
    union all
    select
        tie_id,
        loser_club_id as club_id,
        'runner_up' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
)
select
    finalist.tie_id,
    finalist.trigger_event,
    approved_rule.exclusive_group,
    finalist.club_id,
    club.club_name,
    approved_rule.amount as award_amount
from finalist
inner join approved_rule
    on approved_rule.trigger_event = finalist.trigger_event
inner join vl.club as club
    on club.club_id = finalist.club_id
order by award_amount desc, finalist.club_id;
-- @end

-- @overkill
-- Step 1: how was the final decided?
select
    fixture.tie_id,
    fixture.fixture_id,
    result.home_goals,
    result.away_goals,
    result.home_shootout,
    result.away_shootout,
    tie.decided_by_shootout
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
inner join vl.v_knockout_tie_result as tie
    on tie.tie_id = fixture.tie_id
where fixture.stage_code = 'FINAL';

-- Step 2: does any club hold two awards that exclude each other?
with held as (
    select
        component.club_id,
        rule.exclusive_group,
        count(*) as awards_held
    from vl.v_entitlement_component as component
    inner join vl.prize_rule as rule
        on rule.ruleset_id = component.ruleset_id
        and rule.trigger_event = component.trigger_event
    where rule.exclusive_group is not null
    group by
        component.club_id,
        rule.exclusive_group
)
select
    held.exclusive_group,
    sum(held.awards_held) as awards,
    count(*) as different_clubs,
    max(held.awards_held) as most_for_one_club
from held
group by held.exclusive_group;

-- Step 3: do the two rates add up to the total in the database's own view?
with priced_by_view as (
    select sum(component.amount) as view_total
    from vl.v_entitlement_component as component
    where component.award_group = 'finalist'
)
select
    count(*) as finalist_rules,
    sum(rule.amount) as rule_total,
    priced_by_view.view_total
from vl.prize_ruleset as ruleset
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
cross join priced_by_view
where ruleset.status = 'approved'
    and rule.award_group = 'finalist'
group by priced_by_view.view_total;

-- Answer: the same two awards, decided from the score and the shootout
with approved_rule as (
    select
        rule.trigger_event,
        rule.exclusive_group,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
final_side as (
    select
        fixture.tie_id,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against,
        coalesce(result.home_shootout, 0) as shootout_for,
        coalesce(result.away_shootout, 0) as shootout_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'FINAL'
    union all
    select
        fixture.tie_id,
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against,
        coalesce(result.away_shootout, 0) as shootout_for,
        coalesce(result.home_shootout, 0) as shootout_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'FINAL'
),
finalist as (
    select
        final_side.tie_id,
        final_side.club_id,
        case
            when (final_side.goals_for, final_side.shootout_for)
                > (final_side.goals_against, final_side.shootout_against) then 'champion'
            when (final_side.goals_for, final_side.shootout_for)
                < (final_side.goals_against, final_side.shootout_against) then 'runner_up'
        end as trigger_event
    from final_side
)
select
    finalist.tie_id,
    finalist.trigger_event,
    approved_rule.exclusive_group,
    finalist.club_id,
    club.club_name,
    approved_rule.amount as award_amount
from finalist
inner join approved_rule
    on approved_rule.trigger_event = finalist.trigger_event
inner join vl.club as club
    on club.club_id = finalist.club_id
order by
    award_amount desc,
    finalist.club_id;
-- @end


-- =====================================================================
-- @exercise D19-Q05: Assemble every club's entitlement
-- @kind: read
-- @order: net_amount desc, club_id
-- =====================================================================

-- @standard
with club_match as (
    select
        fixture.stage_code,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.fixture_status = 'completed'
    union all
    select
        fixture.stage_code,
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.fixture_status = 'completed'
),
earned as (
    select
        club_id,
        'entry' as trigger_event
    from vl.season_entry
    where entry_status = 'eligible'
    union all
    select
        club_id,
        case
            when goals_for > goals_against then 'group_win'
            when goals_for = goals_against then 'group_draw'
        end as trigger_event
    from club_match
    where stage_code = 'GROUP'
    union all
    select
        club_id,
        'group_qualified' as trigger_event
    from vl.v_group_standing
    where group_position <= 2
    union all
    select
        club_id,
        concat(lower(stage_code), '_appearance') as trigger_event
    from club_match
    where stage_code in ('R16', 'QF', 'SF')
    group by
        club_id,
        stage_code
    union all
    select
        winner_club_id as club_id,
        'champion' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
    union all
    select
        loser_club_id as club_id,
        'runner_up' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
),
award as (
    select
        earned.club_id,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'participation'), 0.00) as participation,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'group_result'), 0.00) as group_results,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'qualification'), 0.00) as qualification,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'stage'), 0.00) as stages,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'finalist'), 0.00) as finalist,
        sum(rule.amount) as gross_amount
    from earned
    inner join vl.prize_rule as rule
        on rule.trigger_event = earned.trigger_event
    inner join vl.prize_ruleset as ruleset
        on ruleset.ruleset_id = rule.ruleset_id
        and ruleset.status = 'approved'
    group by earned.club_id
),
adjustment as (
    select
        club_id,
        coalesce(sum(amount) filter (where status = 'approved'), 0.00) as approved_adjustment,
        coalesce(sum(amount) filter (where status = 'proposed'), 0.00) as proposed_adjustment
    from vl.prize_adjustment
    group by club_id
),
entitlement as (
    select
        award.club_id,
        club.club_name,
        award.participation,
        award.group_results,
        award.qualification,
        award.stages,
        award.finalist,
        award.gross_amount,
        coalesce(adjustment.approved_adjustment, 0.00) as approved_adjustment,
        award.gross_amount + coalesce(adjustment.approved_adjustment, 0.00) as net_amount,
        coalesce(adjustment.proposed_adjustment, 0.00) as proposed_adjustment
    from award
    inner join vl.club as club
        on club.club_id = award.club_id
    left join adjustment
        on adjustment.club_id = award.club_id
)
select
    cast(null as integer) as club_id,
    'All clubs' as club_name,
    sum(participation) as participation,
    sum(group_results) as group_results,
    sum(qualification) as qualification,
    sum(stages) as stages,
    sum(finalist) as finalist,
    sum(gross_amount) as gross_amount,
    sum(approved_adjustment) as approved_adjustment,
    sum(net_amount) as net_amount,
    sum(proposed_adjustment) as proposed_adjustment,
    (select approved_amount from vl.prize_pool) - sum(net_amount) as unallocated_pool
from entitlement
union all
select
    club_id,
    club_name,
    participation,
    group_results,
    qualification,
    stages,
    finalist,
    gross_amount,
    approved_adjustment,
    net_amount,
    proposed_adjustment,
    null as unallocated_pool
from entitlement
order by net_amount desc, club_id;
-- @end

-- @overkill
-- Step 1: how many of each award are there, and does count times rate give the total?
select
    component.award_group,
    component.trigger_event,
    count(*) as awards,
    rule.amount as amount_each,
    count(*) * rule.amount as count_times_rate,
    sum(component.amount) as view_total
from vl.v_entitlement_component as component
inner join vl.prize_rule as rule
    on rule.ruleset_id = component.ruleset_id
    and rule.trigger_event = component.trigger_event
group by
    component.award_group,
    component.trigger_event,
    rule.amount
order by
    view_total desc,
    component.trigger_event;

-- Step 2: which adjustments count, and what do they add up to?
select
    adjustment.adjustment_ref,
    adjustment.club_id,
    club.club_name,
    adjustment.status,
    adjustment.amount,
    case when adjustment.status = 'approved' then adjustment.amount else 0.00 end as amount_applied,
    sum(case when adjustment.status = 'approved' then adjustment.amount else 0.00 end) over (
        order by adjustment.adjustment_ref
    ) as applied_so_far
from vl.prize_adjustment as adjustment
inner join vl.club as club
    on club.club_id = adjustment.club_id
order by adjustment.adjustment_ref;

-- Step 3: from the rules and the shape of the season, what should the gross total be?
with rate as (
    select
        max(rule.amount) filter (where rule.trigger_event = 'entry') as entry,
        max(rule.amount) filter (where rule.trigger_event = 'group_win') as group_win,
        max(rule.amount) filter (where rule.trigger_event = 'group_draw') as group_draw,
        max(rule.amount) filter (where rule.trigger_event = 'group_qualified') as group_qualified,
        max(rule.amount) filter (where rule.trigger_event = 'r16_appearance') as r16,
        max(rule.amount) filter (where rule.trigger_event = 'qf_appearance') as qf,
        max(rule.amount) filter (where rule.trigger_event = 'sf_appearance') as sf,
        sum(rule.amount) filter (where rule.award_group = 'finalist') as finalists
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
entry_list as (
    select count(*) as entries
    from vl.season_entry as entry
    where entry.entry_status = 'eligible'
),
season_shape as (
    select
        count(distinct fixture.group_code) as groups_played,
        count(*) filter (where fixture.stage_code = 'GROUP') as group_matches,
        count(*) filter (
            where fixture.stage_code = 'GROUP'
                and result.home_goals = result.away_goals
        ) as drawn_matches,
        count(distinct fixture.tie_id) filter (where fixture.stage_code = 'R16') as r16_ties,
        count(distinct fixture.tie_id) filter (where fixture.stage_code = 'QF') as qf_ties,
        count(distinct fixture.tie_id) filter (where fixture.stage_code = 'SF') as sf_ties
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
),
control as (
    select
        entry_list.entries * rate.entry
            + season_shape.group_matches * rate.group_win
            + season_shape.groups_played * 2 * rate.group_qualified
            + season_shape.r16_ties * 2 * rate.r16
            + season_shape.qf_ties * 2 * rate.qf
            + season_shape.sf_ties * 2 * rate.sf
            + rate.finalists as total_without_draws,
        season_shape.drawn_matches,
        season_shape.drawn_matches * (rate.group_win - 2 * rate.group_draw) as less_for_draws
    from season_shape
    cross join entry_list
    cross join rate
)
select
    control.total_without_draws,
    control.drawn_matches,
    control.less_for_draws,
    control.total_without_draws - control.less_for_draws as expected_gross
from control;

-- Step 4: does the database's own view agree, and what is left of the pool?
select
    count(*) as clubs,
    sum(entitlement.gross_amount) as gross_amount,
    sum(entitlement.adjustment_amount) as approved_adjustment,
    sum(entitlement.net_amount) as net_amount,
    pool.approved_amount as approved_pool,
    pool.approved_amount - sum(entitlement.net_amount) as unallocated_pool
from vl.v_club_entitlement as entitlement
inner join vl.prize_pool as pool
    on pool.season_id = entitlement.season_id
group by
    pool.pool_id,
    pool.approved_amount;

-- Answer: the same lines, from counts for each club and one row of rates
with rate as (
    select
        max(rule.amount) filter (where rule.trigger_event = 'entry') as entry,
        max(rule.amount) filter (where rule.trigger_event = 'group_win') as group_win,
        max(rule.amount) filter (where rule.trigger_event = 'group_draw') as group_draw,
        max(rule.amount) filter (where rule.trigger_event = 'group_qualified') as group_qualified,
        max(rule.amount) filter (where rule.trigger_event = 'r16_appearance') as r16,
        max(rule.amount) filter (where rule.trigger_event = 'qf_appearance') as qf,
        max(rule.amount) filter (where rule.trigger_event = 'sf_appearance') as sf,
        max(rule.amount) filter (where rule.trigger_event = 'champion') as champion,
        max(rule.amount) filter (where rule.trigger_event = 'runner_up') as runner_up
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
tie_count as (
    select
        entry.club_id,
        count(*) filter (where tie.stage_code = 'R16') as r16_ties,
        count(*) filter (where tie.stage_code = 'QF') as qf_ties,
        count(*) filter (where tie.stage_code = 'SF') as sf_ties,
        count(*) filter (where tie.stage_code = 'FINAL' and tie.winner_club_id = entry.club_id) as finals_won,
        count(*) filter (where tie.stage_code = 'FINAL' and tie.loser_club_id = entry.club_id) as finals_lost
    from vl.season_entry as entry
    left join vl.v_knockout_tie_result as tie
        on entry.club_id in (tie.side_1_club_id, tie.side_2_club_id)
        and tie.legs_played > 0
    group by entry.club_id
),
adjustment as (
    select
        entry.club_id,
        coalesce(sum(change.amount) filter (where change.status = 'approved'), 0.00) as approved_adjustment,
        coalesce(sum(change.amount) filter (where change.status = 'proposed'), 0.00) as proposed_adjustment
    from vl.season_entry as entry
    left join vl.prize_adjustment as change
        on change.club_id = entry.club_id
    group by entry.club_id
),
award as (
    select
        entry.club_id,
        rate.entry as participation,
        standing.won * rate.group_win + standing.drawn * rate.group_draw as group_results,
        case when standing.group_position <= 2 then rate.group_qualified else 0.00 end as qualification,
        tie_count.r16_ties * rate.r16
            + tie_count.qf_ties * rate.qf
            + tie_count.sf_ties * rate.sf as stages,
        tie_count.finals_won * rate.champion
            + tie_count.finals_lost * rate.runner_up as finalist
    from vl.season_entry as entry
    inner join vl.v_group_standing as standing
        on standing.club_id = entry.club_id
    inner join tie_count
        on tie_count.club_id = entry.club_id
    cross join rate
    where entry.entry_status = 'eligible'
),
gross as (
    select
        award.club_id,
        award.participation + award.group_results + award.qualification
            + award.stages + award.finalist as gross_amount
    from award
),
entitlement as (
    select
        award.club_id,
        club.club_name,
        award.participation,
        award.group_results,
        award.qualification,
        award.stages,
        award.finalist,
        gross.gross_amount,
        adjustment.approved_adjustment,
        gross.gross_amount + adjustment.approved_adjustment as net_amount,
        adjustment.proposed_adjustment
    from award
    inner join gross
        on gross.club_id = award.club_id
    inner join adjustment
        on adjustment.club_id = award.club_id
    inner join vl.club as club
        on club.club_id = award.club_id
)
select
    cast(null as integer) as club_id,
    'All clubs' as club_name,
    sum(entitlement.participation) as participation,
    sum(entitlement.group_results) as group_results,
    sum(entitlement.qualification) as qualification,
    sum(entitlement.stages) as stages,
    sum(entitlement.finalist) as finalist,
    sum(entitlement.gross_amount) as gross_amount,
    sum(entitlement.approved_adjustment) as approved_adjustment,
    sum(entitlement.net_amount) as net_amount,
    sum(entitlement.proposed_adjustment) as proposed_adjustment,
    (select pool.approved_amount from vl.prize_pool as pool) - sum(entitlement.net_amount) as unallocated_pool
from entitlement
union all
select
    entitlement.club_id,
    entitlement.club_name,
    entitlement.participation,
    entitlement.group_results,
    entitlement.qualification,
    entitlement.stages,
    entitlement.finalist,
    entitlement.gross_amount,
    entitlement.approved_adjustment,
    entitlement.net_amount,
    entitlement.proposed_adjustment,
    null as unallocated_pool
from entitlement
order by
    net_amount desc,
    club_id;
-- @end
