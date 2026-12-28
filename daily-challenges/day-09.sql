-- @day: 09
-- @title: Group-stage standings
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 09: Group-stage standings
--
-- Lesson: daily-challenges/day-09.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D09-Q01: Turn results into points
-- @kind: read
-- @order: fixture_id, side desc
-- =====================================================================

-- @standard
with group_match as (
    select
        fixture.fixture_id,
        fixture.group_code,
        fixture.home_club_id,
        fixture.away_club_id,
        result.home_goals,
        result.away_goals
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
)
select
    fixture_id,
    group_code,
    home_goals,
    away_goals,
    'home' as side,
    home_club_id as club_id,
    case
        when home_goals > away_goals then 3
        when home_goals = away_goals then 1
        else 0
    end as points
from group_match
union all
select
    fixture_id,
    group_code,
    home_goals,
    away_goals,
    'away' as side,
    away_club_id as club_id,
    case
        when away_goals > home_goals then 3
        when away_goals = home_goals then 1
        else 0
    end as points
from group_match
order by fixture_id, side desc;
-- @end

-- @overkill
-- Step 1: what is inside the named step, and how many points should it give out?
with group_match as (
    select
        fixture.fixture_id,
        result.home_goals,
        result.away_goals
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
)
select
    count(*) as rows_in_step,
    count(distinct group_match.fixture_id) as different_fixtures,
    count(*) filter (where group_match.home_goals = group_match.away_goals) as draws,
    3 * count(*)
        - count(*) filter (where group_match.home_goals = group_match.away_goals) as points_expected
from group_match;

-- Step 2: how many points did each match give out?
with match_side as (
    select
        fixture.fixture_id,
        case
            when result.home_goals > result.away_goals then 3
            when result.home_goals = result.away_goals then 1
            else 0
        end as points
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    union all
    select
        fixture.fixture_id,
        case
            when result.away_goals > result.home_goals then 3
            when result.away_goals = result.home_goals then 1
            else 0
        end as points
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
),
match_total as (
    select
        match_side.fixture_id,
        count(*) as side_rows,
        sum(match_side.points) as points_in_match
    from match_side
    group by match_side.fixture_id
)
select
    match_total.points_in_match,
    count(*) as matches,
    sum(match_total.side_rows) as side_rows,
    sum(match_total.points_in_match) as points_given
from match_total
group by match_total.points_in_match
order by match_total.points_in_match;

-- Step 3: does the prepared view hold the same goals for the same clubs?
with my_side as (
    select
        fixture.fixture_id,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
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
)
select
    count(*) as rows_in_view,
    count(my_side.club_id) as rows_found_in_mine,
    count(*) filter (
        where my_side.goals_for = view_side.goals_for
          and my_side.goals_against = view_side.goals_against
    ) as rows_with_same_goals
from vl.v_match_side as view_side
left join my_side
    on my_side.fixture_id = view_side.fixture_id
    and my_side.club_id = view_side.club_id
where view_side.stage_code = 'GROUP';

-- Answer: the same list, with the points rule written only once
with group_match as (
    select
        fixture.fixture_id,
        fixture.group_code,
        fixture.home_club_id,
        fixture.away_club_id,
        result.home_goals,
        result.away_goals
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
),
match_side as (
    select
        group_match.fixture_id,
        group_match.group_code,
        group_match.home_goals,
        group_match.away_goals,
        'home' as side,
        group_match.home_club_id as club_id,
        group_match.home_goals as goals_for,
        group_match.away_goals as goals_against
    from group_match
    union all
    select
        group_match.fixture_id,
        group_match.group_code,
        group_match.home_goals,
        group_match.away_goals,
        'away' as side,
        group_match.away_club_id as club_id,
        group_match.away_goals as goals_for,
        group_match.home_goals as goals_against
    from group_match
)
select
    match_side.fixture_id,
    match_side.group_code,
    match_side.home_goals,
    match_side.away_goals,
    match_side.side,
    match_side.club_id,
    case
        when match_side.goals_for > match_side.goals_against then 3
        when match_side.goals_for = match_side.goals_against then 1
        else 0
    end as points
from match_side
order by
    match_side.fixture_id,
    match_side.side desc;
-- @end


-- =====================================================================
-- @exercise D09-Q02: Count wins, draws and losses
-- @kind: read
-- @order: group_code, club_name
-- =====================================================================

-- @standard
with match_side as (
    select
        fixture.group_code,
        fixture.home_club_id as club_id,
        case
            when result.home_goals > result.away_goals then 'win'
            when result.home_goals = result.away_goals then 'draw'
            else 'loss'
        end as outcome
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    union all
    select
        fixture.group_code,
        fixture.away_club_id as club_id,
        case
            when result.away_goals > result.home_goals then 'win'
            when result.away_goals = result.home_goals then 'draw'
            else 'loss'
        end as outcome
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
)
select
    match_side.group_code,
    club.club_name,
    count(*) as played,
    count(*) filter (where match_side.outcome = 'win') as won,
    count(*) filter (where match_side.outcome = 'draw') as drawn,
    count(*) filter (where match_side.outcome = 'loss') as lost
from match_side
inner join vl.club as club
    on club.club_id = match_side.club_id
group by
    match_side.group_code,
    club.club_id,
    club.club_name
order by match_side.group_code, club.club_name;
-- @end

-- @overkill
-- Step 1: how many group matches does the fixture list give each club?
with club_schedule as (
    select
        entry.club_id,
        count(fixture.fixture_id) as matches_scheduled
    from vl.season_entry as entry
    left join vl.fixture as fixture
        on fixture.stage_code = 'GROUP'
        and (
            fixture.home_club_id = entry.club_id
            or fixture.away_club_id = entry.club_id
        )
    group by entry.club_id
)
select
    club_schedule.matches_scheduled,
    count(*) as clubs
from club_schedule
group by club_schedule.matches_scheduled
order by club_schedule.matches_scheduled;

-- Step 2: across the league, does every win have a loss?
select
    count(*) as side_rows,
    count(*) filter (where match_side.goals_for > match_side.goals_against) as wins,
    count(*) filter (where match_side.goals_for = match_side.goals_against) as drawn_sides,
    count(*) filter (where match_side.goals_for < match_side.goals_against) as losses
from vl.v_match_side as match_side
where match_side.stage_code = 'GROUP';

-- Step 3: does any club's record miss a match from the fixture list?
with club_schedule as (
    select
        entry.club_id,
        count(fixture.fixture_id) as matches_scheduled
    from vl.season_entry as entry
    left join vl.fixture as fixture
        on fixture.stage_code = 'GROUP'
        and (
            fixture.home_club_id = entry.club_id
            or fixture.away_club_id = entry.club_id
        )
    group by entry.club_id
),
club_record as (
    select
        match_side.club_id,
        count(*) filter (where match_side.goals_for > match_side.goals_against) as won,
        count(*) filter (where match_side.goals_for = match_side.goals_against) as drawn,
        count(*) filter (where match_side.goals_for < match_side.goals_against) as lost
    from vl.v_match_side as match_side
    where match_side.stage_code = 'GROUP'
    group by match_side.club_id
)
select
    count(*) as clubs_checked,
    count(*) filter (
        where club_record.won + club_record.drawn + club_record.lost
            = club_schedule.matches_scheduled
    ) as clubs_that_add_up
from club_schedule
left join club_record
    on club_record.club_id = club_schedule.club_id;

-- Answer: the same record, starting from the clubs that entered
with club_record as (
    select
        entry.group_code,
        entry.club_id,
        count(match_side.fixture_id) as played,
        count(*) filter (where match_side.goals_for > match_side.goals_against) as won,
        count(*) filter (where match_side.goals_for = match_side.goals_against) as drawn,
        count(*) filter (where match_side.goals_for < match_side.goals_against) as lost
    from vl.season_entry as entry
    left join vl.v_match_side as match_side
        on match_side.club_id = entry.club_id
        and match_side.stage_code = 'GROUP'
    group by
        entry.group_code,
        entry.club_id
)
select
    club_record.group_code,
    club.club_name,
    club_record.played,
    club_record.won,
    club_record.drawn,
    club_record.lost
from club_record
inner join vl.club as club
    on club.club_id = club_record.club_id
order by
    club_record.group_code,
    club.club_name;
-- @end


-- =====================================================================
-- @exercise D09-Q03: Calculate goals and goal difference
-- @kind: read
-- @order: group_code, goal_difference desc, club_name
-- =====================================================================

-- @standard
with match_side as (
    select
        fixture.group_code,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    union all
    select
        fixture.group_code,
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
)
select
    match_side.group_code,
    club.club_name,
    sum(match_side.goals_for) as goals_for,
    sum(match_side.goals_against) as goals_against,
    sum(match_side.goals_for) - sum(match_side.goals_against) as goal_difference
from match_side
inner join vl.club as club
    on club.club_id = match_side.club_id
group by
    match_side.group_code,
    club.club_id,
    club.club_name
order by match_side.group_code, goal_difference desc, club.club_name;
-- @end

-- @overkill
-- Step 1: for one club, do the turned scores agree with the stored ones?
select
    match_side.fixture_id,
    result.home_goals,
    result.away_goals,
    match_side.side,
    match_side.goals_for,
    match_side.goals_against
from vl.v_match_side as match_side
inner join vl.fixture_result as result
    on result.fixture_id = match_side.fixture_id
where match_side.club_id = 102
  and match_side.stage_code = 'GROUP'
order by match_side.fixture_id;

-- Step 2: do goals for and goals against cancel out in every group?
with match_side as (
    select
        fixture.group_code,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    union all
    select
        fixture.group_code,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
)
select
    match_side.group_code,
    count(*) as side_rows,
    sum(match_side.goals_for) as goals_for,
    sum(match_side.goals_against) as goals_against,
    sum(match_side.goals_for - match_side.goals_against) as difference
from match_side
group by match_side.group_code
order by match_side.group_code;

-- Answer: the same goals, adding home and away matches separately first
with home_total as (
    select
        fixture.home_club_id as club_id,
        sum(result.home_goals) as scored,
        sum(result.away_goals) as conceded
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    group by fixture.home_club_id
),
away_total as (
    select
        fixture.away_club_id as club_id,
        sum(result.away_goals) as scored,
        sum(result.home_goals) as conceded
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    group by fixture.away_club_id
)
select
    entry.group_code,
    club.club_name,
    home_total.scored + away_total.scored as goals_for,
    home_total.conceded + away_total.conceded as goals_against,
    (home_total.scored + away_total.scored)
        - (home_total.conceded + away_total.conceded) as goal_difference
from vl.season_entry as entry
inner join vl.club as club
    on club.club_id = entry.club_id
inner join home_total
    on home_total.club_id = entry.club_id
inner join away_total
    on away_total.club_id = entry.club_id
order by
    entry.group_code,
    goal_difference desc,
    club.club_name;
-- @end


-- =====================================================================
-- @exercise D09-Q04: Rank the clubs in each group
-- @kind: read
-- @order: group_code, group_position
-- =====================================================================

-- @standard
with match_side as (
    select
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    union all
    select
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
),
standing as (
    select
        club_id,
        sum(case
            when goals_for > goals_against then 3
            when goals_for = goals_against then 1
            else 0
        end) as points,
        sum(goals_for) - sum(goals_against) as goal_difference,
        sum(goals_for) as goals_for
    from match_side
    group by club_id
)
select
    entry.group_code,
    row_number() over (
        partition by entry.group_code
        order by
            standing.points desc,
            standing.goal_difference desc,
            standing.goals_for desc,
            entry.draw_order
    ) as group_position,
    rank() over (
        partition by entry.group_code
        order by
            standing.points desc,
            standing.goal_difference desc,
            standing.goals_for desc
    ) as group_rank,
    club.club_name,
    standing.points,
    standing.goal_difference,
    standing.goals_for,
    entry.draw_order
from standing
inner join vl.season_entry as entry
    on entry.club_id = standing.club_id
inner join vl.club as club
    on club.club_id = standing.club_id
order by entry.group_code, group_position;
-- @end

-- @overkill
-- Step 1: is the step before the ranking one row per club, with every point in it?
with standing as (
    select
        match_side.group_code,
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for - match_side.goals_against) as goal_difference
    from vl.v_match_side as match_side
    where match_side.stage_code = 'GROUP'
    group by
        match_side.group_code,
        match_side.club_id
)
select
    count(*) as rows_in_step,
    count(distinct standing.club_id) as different_clubs,
    count(distinct standing.group_code) as different_groups,
    sum(standing.points) as total_points,
    sum(standing.goal_difference) as total_goal_difference
from standing;

-- Step 2: in each group, what separated second place from third?
with standing as (
    select
        match_side.group_code,
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for - match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from vl.v_match_side as match_side
    where match_side.stage_code = 'GROUP'
    group by
        match_side.group_code,
        match_side.club_id
),
ranked as (
    select
        standing.group_code,
        standing.club_id,
        standing.points,
        standing.goal_difference,
        standing.goals_for,
        row_number() over (
            partition by standing.group_code
            order by
                standing.points desc,
                standing.goal_difference desc,
                standing.goals_for desc,
                entry.draw_order
        ) as group_position
    from standing
    inner join vl.season_entry as entry
        on entry.club_id = standing.club_id
)
select
    second_place.group_code,
    second_club.club_name as second_club_name,
    third_club.club_name as third_club_name,
    second_place.points - third_place.points as points_gap,
    second_place.goal_difference - third_place.goal_difference as difference_gap,
    second_place.goals_for - third_place.goals_for as goals_gap,
    case
        when second_place.points > third_place.points then 'points'
        when second_place.goal_difference > third_place.goal_difference then 'goal difference'
        when second_place.goals_for > third_place.goals_for then 'goals scored'
        else 'lot'
    end as separated_by
from ranked as second_place
inner join ranked as third_place
    on third_place.group_code = second_place.group_code
    and third_place.group_position = 3
inner join vl.club as second_club
    on second_club.club_id = second_place.club_id
inner join vl.club as third_club
    on third_club.club_id = third_place.club_id
where second_place.group_position = 2
order by second_place.group_code;

-- Step 3: does my table agree with the prepared one, club by club?
with standing as (
    select
        match_side.group_code,
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for - match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from vl.v_match_side as match_side
    where match_side.stage_code = 'GROUP'
    group by
        match_side.group_code,
        match_side.club_id
),
ranked as (
    select
        standing.club_id,
        standing.points,
        standing.goal_difference,
        standing.goals_for,
        row_number() over (
            partition by standing.group_code
            order by
                standing.points desc,
                standing.goal_difference desc,
                standing.goals_for desc,
                entry.draw_order
        ) as group_position
    from standing
    inner join vl.season_entry as entry
        on entry.club_id = standing.club_id
)
select
    count(*) as clubs_in_view,
    count(ranked.club_id) as clubs_found_in_mine,
    count(*) filter (
        where ranked.group_position = view_standing.group_position
    ) as same_position,
    count(*) filter (
        where ranked.points = view_standing.points
          and ranked.goal_difference = view_standing.goal_difference
          and ranked.goals_for = view_standing.goals_for
    ) as same_figures
from vl.v_group_standing as view_standing
left join ranked
    on ranked.club_id = view_standing.club_id;

-- Answer: the same table, counting the clubs ahead instead of using a window
with standing as (
    select
        entry.group_code,
        entry.club_id,
        entry.draw_order,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for - match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from vl.season_entry as entry
    inner join vl.v_match_side as match_side
        on match_side.club_id = entry.club_id
        and match_side.stage_code = 'GROUP'
    group by
        entry.group_code,
        entry.club_id,
        entry.draw_order
),
club_ahead as (
    select
        standing.club_id,
        count(rival.club_id) as ahead_with_lot,
        count(rival.club_id) filter (
            where (rival.points, rival.goal_difference, rival.goals_for)
                > (standing.points, standing.goal_difference, standing.goals_for)
        ) as ahead_on_results
    from standing
    left join standing as rival
        on rival.group_code = standing.group_code
        and (rival.points, rival.goal_difference, rival.goals_for, -rival.draw_order)
            > (standing.points, standing.goal_difference, standing.goals_for, -standing.draw_order)
    group by standing.club_id
)
select
    standing.group_code,
    club_ahead.ahead_with_lot + 1 as group_position,
    club_ahead.ahead_on_results + 1 as group_rank,
    club.club_name,
    standing.points,
    standing.goal_difference,
    standing.goals_for,
    standing.draw_order
from standing
inner join club_ahead
    on club_ahead.club_id = standing.club_id
inner join vl.club as club
    on club.club_id = standing.club_id
order by
    standing.group_code,
    group_position;
-- @end


-- =====================================================================
-- @exercise D09-Q05: List the 16 qualifiers
-- @kind: read
-- @order: group_code, group_position
-- =====================================================================

-- @standard
with match_side as (
    select
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
    union all
    select
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
),
standing as (
    select
        club_id,
        sum(case
            when goals_for > goals_against then 3
            when goals_for = goals_against then 1
            else 0
        end) as points,
        sum(goals_for) - sum(goals_against) as goal_difference,
        sum(goals_for) as goals_for
    from match_side
    group by club_id
),
ranked as (
    select
        entry.group_code,
        row_number() over (
            partition by entry.group_code
            order by
                standing.points desc,
                standing.goal_difference desc,
                standing.goals_for desc,
                entry.draw_order
        ) as group_position,
        standing.club_id,
        standing.points,
        standing.goal_difference,
        standing.goals_for
    from standing
    inner join vl.season_entry as entry
        on entry.club_id = standing.club_id
)
select
    ranked.group_code,
    ranked.group_position,
    concat(ranked.group_position, ranked.group_code) as bracket_place,
    club.club_name,
    ranked.points,
    ranked.goal_difference,
    ranked.goals_for
from ranked
inner join vl.club as club
    on club.club_id = ranked.club_id
where ranked.group_position <= 2
order by ranked.group_code, ranked.group_position;
-- @end

-- @overkill
-- Step 1: how many clubs does each kind of ranking let through?
with standing as (
    select
        match_side.group_code,
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for - match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from vl.v_match_side as match_side
    where match_side.stage_code = 'GROUP'
    group by
        match_side.group_code,
        match_side.club_id
),
ranked as (
    select
        standing.group_code,
        standing.club_id,
        row_number() over (
            partition by standing.group_code
            order by
                standing.points desc,
                standing.goal_difference desc,
                standing.goals_for desc,
                entry.draw_order
        ) as group_position,
        rank() over (
            partition by standing.group_code
            order by
                standing.points desc,
                standing.goal_difference desc,
                standing.goals_for desc
        ) as group_rank
    from standing
    inner join vl.season_entry as entry
        on entry.club_id = standing.club_id
)
select
    ranked.group_code,
    count(*) filter (where ranked.group_position <= 2) as through_by_position,
    count(*) filter (where ranked.group_rank <= 2) as through_by_rank
from ranked
group by ranked.group_code
order by ranked.group_code;

-- Step 2: how many clubs are stored in the Round of 16 bracket?
with bracket as (
    select
        tie.side_1_source as bracket_place,
        tie.side_1_club_id as club_id
    from vl.knockout_tie as tie
    where tie.stage_code = 'R16'
    union all
    select
        tie.side_2_source as bracket_place,
        tie.side_2_club_id as club_id
    from vl.knockout_tie as tie
    where tie.stage_code = 'R16'
)
select
    count(*) as places_in_bracket,
    count(distinct bracket.bracket_place) as different_places,
    count(distinct bracket.club_id) as different_clubs
from bracket;

-- Step 3: is any qualifier missing from the bracket, or any bracket club not a qualifier?
with standing as (
    select
        match_side.group_code,
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for - match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from vl.v_match_side as match_side
    where match_side.stage_code = 'GROUP'
    group by
        match_side.group_code,
        match_side.club_id
),
ranked as (
    select
        standing.group_code,
        standing.club_id,
        row_number() over (
            partition by standing.group_code
            order by
                standing.points desc,
                standing.goal_difference desc,
                standing.goals_for desc,
                entry.draw_order
        ) as group_position
    from standing
    inner join vl.season_entry as entry
        on entry.club_id = standing.club_id
),
qualifier as (
    select
        concat(ranked.group_position, ranked.group_code) as bracket_place,
        ranked.club_id
    from ranked
    where ranked.group_position <= 2
),
bracket as (
    select
        tie.side_1_source as bracket_place,
        tie.side_1_club_id as club_id
    from vl.knockout_tie as tie
    where tie.stage_code = 'R16'
    union all
    select
        tie.side_2_source as bracket_place,
        tie.side_2_club_id as club_id
    from vl.knockout_tie as tie
    where tie.stage_code = 'R16'
),
missing_from_bracket as (
    select
        qualifier.bracket_place,
        qualifier.club_id
    from qualifier
    except
    select
        bracket.bracket_place,
        bracket.club_id
    from bracket
),
extra_in_bracket as (
    select
        bracket.bracket_place,
        bracket.club_id
    from bracket
    except
    select
        qualifier.bracket_place,
        qualifier.club_id
    from qualifier
)
select
    (select count(*) from qualifier) as qualifiers,
    (select count(*) from missing_from_bracket) as missing_from_bracket,
    (select count(*) from extra_in_bracket) as extra_in_bracket;

-- Answer: the same 16 clubs, starting from the places in the bracket
with bracket as (
    select
        tie.side_1_source as bracket_place,
        tie.side_1_club_id as club_id
    from vl.knockout_tie as tie
    where tie.stage_code = 'R16'
    union all
    select
        tie.side_2_source as bracket_place,
        tie.side_2_club_id as club_id
    from vl.knockout_tie as tie
    where tie.stage_code = 'R16'
),
standing as (
    select
        match_side.group_code,
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for - match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from vl.v_match_side as match_side
    where match_side.stage_code = 'GROUP'
    group by
        match_side.group_code,
        match_side.club_id
),
ranked as (
    select
        standing.group_code,
        row_number() over (
            partition by standing.group_code
            order by
                standing.points desc,
                standing.goal_difference desc,
                standing.goals_for desc,
                entry.draw_order
        ) as group_position,
        standing.club_id,
        standing.points,
        standing.goal_difference,
        standing.goals_for
    from standing
    inner join vl.season_entry as entry
        on entry.club_id = standing.club_id
)
select
    ranked.group_code,
    ranked.group_position,
    bracket.bracket_place,
    club.club_name,
    ranked.points,
    ranked.goal_difference,
    ranked.goals_for
from bracket
inner join ranked
    on ranked.club_id = bracket.club_id
    and concat(ranked.group_position, ranked.group_code) = bracket.bracket_place
inner join vl.club as club
    on club.club_id = bracket.club_id
order by
    ranked.group_code,
    ranked.group_position;
-- @end
