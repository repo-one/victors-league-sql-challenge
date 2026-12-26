-- @day: 06
-- @title: Fixtures and match results
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 06: Fixtures and match results
--
-- Lesson: daily-challenges/day-06.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D06-Q01: Show the fixture register
-- @kind: read
-- @order: kickoff_london, fixture_id
-- =====================================================================

-- @standard
select
    fixture_id,
    stage_code,
    group_code,
    matchday,
    tie_id,
    leg_no,
    kickoff_at at time zone 'Europe/London' as kickoff_london,
    home_club_id,
    away_club_id,
    stadium_id
from vl.fixture
order by kickoff_at, fixture_id;
-- @end

-- @overkill
-- Step 1: is one row really one match?
select
    count(*) as rows_in_register,
    count(distinct fixture.fixture_id) as different_fixtures
from vl.fixture as fixture;

-- Step 2: how many matches does each stage have, and when?
select
    fixture.stage_code,
    count(*) as fixtures,
    min(fixture.match_date) as first_date,
    max(fixture.match_date) as last_date
from vl.fixture as fixture
group by fixture.stage_code
order by first_date;

-- Step 3: what happens to the kick-off time when the clocks go back?
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.kickoff_at at time zone 'UTC' as kickoff_utc,
    fixture.kickoff_at at time zone 'Europe/London' as kickoff_london
from vl.fixture as fixture
where fixture.fixture_id in (1080, 1096)
order by fixture.fixture_id;

-- Answer: the same register, with every column qualified
select
    fixture.fixture_id,
    fixture.stage_code,
    fixture.group_code,
    fixture.matchday,
    fixture.tie_id,
    fixture.leg_no,
    fixture.kickoff_at at time zone 'Europe/London' as kickoff_london,
    fixture.home_club_id,
    fixture.away_club_id,
    fixture.stadium_id
from vl.fixture as fixture
order by
    fixture.kickoff_at,
    fixture.fixture_id;
-- @end


-- =====================================================================
-- @exercise D06-Q02: Add home and away club names
-- @kind: read
-- @order: match_date, fixture_id
-- =====================================================================

-- @standard
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    home_club.club_name as home_club_name,
    away_club.club_name as away_club_name
from vl.fixture as fixture
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
order by fixture.match_date, fixture.fixture_id;
-- @end

-- @overkill
-- Step 1: how many rows are there before the joins?
select count(*) as rows_before_joins
from vl.fixture as fixture;

-- Step 2: how many rows are there after the first join?
select count(*) as rows_after_home_join
from vl.fixture as fixture
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id;

-- Step 3: how many after both joins, and is each fixture still there once?
select
    count(*) as rows_after_both_joins,
    count(distinct fixture.fixture_id) as different_fixtures
from vl.fixture as fixture
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id;

-- Step 4: does any fixture show the same club on both sides?
select count(*) as clubs_playing_themselves
from vl.fixture as fixture
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
where home_club.club_name = away_club.club_name;

-- Answer: the same list, adding one name at a time
with fixture_with_home as (
    select
        fixture.fixture_id,
        fixture.match_date,
        fixture.stage_code,
        home_club.club_name as home_club_name,
        fixture.away_club_id
    from vl.fixture as fixture
    inner join vl.club as home_club
        on home_club.club_id = fixture.home_club_id
)
select
    fixture_with_home.fixture_id,
    fixture_with_home.match_date,
    fixture_with_home.stage_code,
    fixture_with_home.home_club_name,
    away_club.club_name as away_club_name
from fixture_with_home
inner join vl.club as away_club
    on away_club.club_id = fixture_with_home.away_club_id
order by
    fixture_with_home.match_date,
    fixture_with_home.fixture_id;
-- @end


-- =====================================================================
-- @exercise D06-Q03: List fixtures as of an earlier date
-- @kind: read
-- @order: match_date, fixture_id
-- =====================================================================

-- @standard
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.group_code,
    home_club.club_name as home_club_name,
    away_club.club_name as away_club_name,
    result.home_goals,
    result.away_goals,
    case
        when result.fixture_id is null then 'scheduled'
        else 'completed'
    end as status_on_date
from vl.fixture as fixture
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
left join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
    and fixture.match_date <= (
        select as_of_date
        from vl.named_date
        where date_code = 'AFTER_MD3'
    )
where fixture.stage_code = 'GROUP'
order by fixture.match_date, fixture.fixture_id;
-- @end

-- @overkill
-- Step 1: which date am I standing on?
select
    named_date.date_code,
    named_date.as_of_date,
    named_date.description
from vl.named_date as named_date
where named_date.date_code = 'AFTER_MD3';

-- Step 2: how many group fixtures are there before I join any results?
select count(*) as rows_before_join
from vl.fixture as fixture
where fixture.stage_code = 'GROUP';

-- Step 3: how many rows are there after the left join, and how many matched?
select
    count(*) as rows_after_join,
    count(distinct fixture.fixture_id) as different_fixtures,
    count(result.fixture_id) as fixtures_with_result,
    count(*) - count(result.fixture_id) as fixtures_without_result
from vl.fixture as fixture
left join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
    and fixture.match_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'AFTER_MD3'
    )
where fixture.stage_code = 'GROUP';

-- Step 4: when are the fixtures without a result due to be played?
select
    fixture.match_date,
    count(*) as fixtures_waiting
from vl.fixture as fixture
left join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
    and fixture.match_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'AFTER_MD3'
    )
where fixture.stage_code = 'GROUP'
  and result.fixture_id is null
group by fixture.match_date
order by fixture.match_date;

-- Answer: the same schedule, from the prepared as-of function
with schedule_on_date as (
    select
        schedule.fixture_id,
        schedule.match_date,
        schedule.group_code,
        schedule.home_club_id,
        schedule.away_club_id,
        schedule.home_goals,
        schedule.away_goals,
        schedule.status_as_of
    from vl.fixture_as_of((
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'AFTER_MD3'
    )) as schedule
    where schedule.stage_code = 'GROUP'
)
select
    schedule_on_date.fixture_id,
    schedule_on_date.match_date,
    schedule_on_date.group_code,
    home_club.club_name as home_club_name,
    away_club.club_name as away_club_name,
    schedule_on_date.home_goals,
    schedule_on_date.away_goals,
    schedule_on_date.status_as_of as status_on_date
from schedule_on_date
inner join vl.club as home_club
    on home_club.club_id = schedule_on_date.home_club_id
inner join vl.club as away_club
    on away_club.club_id = schedule_on_date.away_club_id
order by
    schedule_on_date.match_date,
    schedule_on_date.fixture_id;
-- @end


-- =====================================================================
-- @exercise D06-Q04: Report scores, aggregates and shootouts
-- @kind: read
-- @order: match_date desc, fixture_id
-- =====================================================================

-- @standard
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.leg_no,
    home_club.club_name as home_club_name,
    result.home_goals,
    result.away_goals,
    away_club.club_name as away_club_name,
    tie.side_1_goals as home_aggregate,
    tie.side_2_goals as away_aggregate,
    result.home_shootout,
    result.away_shootout
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
left join vl.v_knockout_tie_result as tie
    on tie.tie_id = fixture.tie_id
    and fixture.leg_no = 2
order by fixture.match_date desc, fixture.fixture_id;
-- @end

-- @overkill
-- Step 1: does the row count move at any join?
select
    (
        select count(*)
        from vl.fixture as fixture
    ) as fixtures,
    (
        select count(*)
        from vl.fixture as fixture
        inner join vl.fixture_result as result
            on result.fixture_id = fixture.fixture_id
    ) as rows_after_results,
    (
        select count(*)
        from vl.fixture as fixture
        inner join vl.fixture_result as result
            on result.fixture_id = fixture.fixture_id
        inner join vl.club as home_club
            on home_club.club_id = fixture.home_club_id
        inner join vl.club as away_club
            on away_club.club_id = fixture.away_club_id
    ) as rows_after_names,
    (
        select count(*)
        from vl.fixture as fixture
        inner join vl.fixture_result as result
            on result.fixture_id = fixture.fixture_id
        inner join vl.club as home_club
            on home_club.club_id = fixture.home_club_id
        inner join vl.club as away_club
            on away_club.club_id = fixture.away_club_id
        left join vl.v_knockout_tie_result as tie
            on tie.tie_id = fixture.tie_id
            and fixture.leg_no = 2
    ) as rows_after_aggregates;

-- Step 2: which score fields are filled in at each stage?
select
    fixture.stage_code,
    count(*) as rows_with_score,
    count(tie.tie_id) as rows_with_aggregate,
    count(*) - count(tie.tie_id) as rows_without_aggregate,
    count(result.home_shootout) as rows_with_shootout
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
left join vl.v_knockout_tie_result as tie
    on tie.tie_id = fixture.tie_id
    and fixture.leg_no = 2
group by fixture.stage_code
order by min(fixture.match_date);

-- Step 3: which matches went to a shootout?
select
    fixture.fixture_id,
    fixture.stage_code,
    fixture.leg_no,
    result.home_goals,
    result.away_goals,
    tie.side_1_goals as home_aggregate,
    tie.side_2_goals as away_aggregate,
    result.home_shootout,
    result.away_shootout
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
left join vl.v_knockout_tie_result as tie
    on tie.tie_id = fixture.tie_id
    and fixture.leg_no = 2
where result.home_shootout is not null
order by fixture.fixture_id;

-- Answer: the same report, with each aggregate added up from its two legs
with tie_aggregate as (
    select
        second_leg.fixture_id,
        second_result.home_goals + first_result.away_goals as home_aggregate,
        second_result.away_goals + first_result.home_goals as away_aggregate
    from vl.fixture as second_leg
    inner join vl.fixture as first_leg
        on first_leg.tie_id = second_leg.tie_id
        and first_leg.leg_no = 1
        and first_leg.home_club_id = second_leg.away_club_id
    inner join vl.fixture_result as second_result
        on second_result.fixture_id = second_leg.fixture_id
    inner join vl.fixture_result as first_result
        on first_result.fixture_id = first_leg.fixture_id
    where second_leg.leg_no = 2
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.leg_no,
    home_club.club_name as home_club_name,
    result.home_goals,
    result.away_goals,
    away_club.club_name as away_club_name,
    tie_aggregate.home_aggregate,
    tie_aggregate.away_aggregate,
    result.home_shootout,
    result.away_shootout
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
left join tie_aggregate
    on tie_aggregate.fixture_id = fixture.fixture_id
order by
    fixture.match_date desc,
    fixture.fixture_id;
-- @end


-- =====================================================================
-- @exercise D06-Q05: Count each club's completed matches
-- @kind: read
-- @order: completed_matches, group_code, club_name
-- =====================================================================

-- @standard
select
    entry.group_code,
    club.club_name,
    count(fixture.fixture_id) as completed_matches
from vl.season_entry as entry
inner join vl.club as club
    on club.club_id = entry.club_id
left join vl.fixture_as_of((
    select as_of_date
    from vl.named_date
    where date_code = 'OPENING_NIGHT'
)) as fixture
    on fixture.status_as_of = 'completed'
    and (
        fixture.home_club_id = entry.club_id
        or fixture.away_club_id = entry.club_id
    )
group by
    entry.group_code,
    club.club_id,
    club.club_name
order by completed_matches, entry.group_code, club.club_name;
-- @end

-- @overkill
-- Step 1: how many clubs entered, and how many matches were complete that night?
select
    (
        select count(*)
        from vl.season_entry as entry
    ) as clubs_entered,
    (
        select count(*)
        from vl.fixture_as_of((
            select named_date.as_of_date
            from vl.named_date as named_date
            where named_date.date_code = 'OPENING_NIGHT'
        )) as fixture
        where fixture.status_as_of = 'completed'
    ) as completed_fixtures;

-- Step 2: what does the left join do to the number of rows?
select
    count(*) as rows_after_join,
    count(distinct entry.club_id) as different_clubs,
    count(fixture.fixture_id) as club_appearances
from vl.season_entry as entry
left join vl.fixture_as_of((
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'OPENING_NIGHT'
)) as fixture
    on fixture.status_as_of = 'completed'
    and (
        fixture.home_club_id = entry.club_id
        or fixture.away_club_id = entry.club_id
    );

-- Step 3: which groups are the clubs without a match in?
select
    entry.group_code,
    count(*) as clubs_waiting
from vl.season_entry as entry
left join vl.fixture_as_of((
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'OPENING_NIGHT'
)) as fixture
    on fixture.status_as_of = 'completed'
    and (
        fixture.home_club_id = entry.club_id
        or fixture.away_club_id = entry.club_id
    )
where fixture.fixture_id is null
group by entry.group_code
order by entry.group_code;

-- Answer: the same count, from a list with one row per club per match
with completed_fixture as (
    select
        fixture.fixture_id,
        fixture.home_club_id,
        fixture.away_club_id
    from vl.fixture_as_of((
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'OPENING_NIGHT'
    )) as fixture
    where fixture.status_as_of = 'completed'
),
appearance as (
    select
        completed_fixture.fixture_id,
        completed_fixture.home_club_id as club_id
    from completed_fixture
    union all
    select
        completed_fixture.fixture_id,
        completed_fixture.away_club_id as club_id
    from completed_fixture
)
select
    entry.group_code,
    club.club_name,
    count(appearance.fixture_id) as completed_matches
from vl.season_entry as entry
inner join vl.club as club
    on club.club_id = entry.club_id
left join appearance
    on appearance.club_id = entry.club_id
group by
    entry.group_code,
    club.club_id,
    club.club_name
order by
    completed_matches,
    entry.group_code,
    club.club_name;
-- @end
