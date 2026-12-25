-- @day: 03
-- @title: Stadiums and attendance
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 03: Stadiums and attendance
--
-- Lesson: daily-challenges/day-03.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D03-Q01: Count the registered venues
-- @kind: read
-- @order: none
-- =====================================================================

-- @standard
select
    count(*) as registered_venues,
    count(opened_year) as opening_years_recorded
from vl.stadium;
-- @end

-- @overkill
-- Step 1: how many clubs are there, and how many different home grounds?
select
    count(*) as clubs,
    count(distinct club.home_stadium_id) as different_home_grounds
from vl.club as club;

-- Step 2: which venues have no opening year?
select
    venue.stadium_id,
    venue.stadium_name,
    venue.opened_year
from vl.stadium as venue
where venue.opened_year is null
order by venue.stadium_id;

-- Answer: the same two counts, with the column qualified
select
    count(*) as registered_venues,
    count(venue.opened_year) as opening_years_recorded
from vl.stadium as venue;
-- @end


-- =====================================================================
-- @exercise D03-Q02: Find the largest venue, including ties
-- @kind: read
-- @order: stadium_name
-- =====================================================================

-- @standard
select
    stadium_name,
    city,
    nominal_capacity
from vl.stadium
where nominal_capacity = (
    select max(nominal_capacity)
    from vl.stadium
)
order by stadium_name;
-- @end

-- @overkill
-- Step 1: what is the largest capacity?
select max(venue.nominal_capacity) as largest_capacity
from vl.stadium as venue;

-- Step 2: which venues are at the top of the list?
select
    venue.stadium_name,
    venue.nominal_capacity
from vl.stadium as venue
order by venue.nominal_capacity desc, venue.stadium_name
limit 5;

-- Answer: every venue at the largest capacity, with every column qualified
select
    venue.stadium_name,
    venue.city,
    venue.nominal_capacity
from vl.stadium as venue
where venue.nominal_capacity = (
    select max(any_venue.nominal_capacity)
    from vl.stadium as any_venue
)
order by venue.stadium_name;
-- @end


-- =====================================================================
-- @exercise D03-Q03: Work out average capacity and its range
-- @kind: read
-- @order: none
-- =====================================================================

-- @standard
select
    count(*) as venues,
    round(avg(nominal_capacity), 0) as average_capacity,
    min(nominal_capacity) as smallest_capacity,
    max(nominal_capacity) as largest_capacity,
    max(nominal_capacity) - min(nominal_capacity) as capacity_range
from vl.stadium;
-- @end

-- @overkill
-- Step 1: what goes into the average?
select
    count(*) as venues,
    count(venue.nominal_capacity) as capacities_present,
    sum(venue.nominal_capacity) as total_seats
from vl.stadium as venue;

-- Step 2: what happens to the part after the decimal point?
select
    avg(venue.nominal_capacity) as exact_average,
    round(avg(venue.nominal_capacity), 0) as rounded_average,
    sum(venue.nominal_capacity) / count(*) as whole_number_division
from vl.stadium as venue;

-- Answer: the same summary, with the average written as a division
select
    count(*) as venues,
    round(sum(venue.nominal_capacity)::numeric / count(*), 0) as average_capacity,
    min(venue.nominal_capacity) as smallest_capacity,
    max(venue.nominal_capacity) as largest_capacity,
    max(venue.nominal_capacity) - min(venue.nominal_capacity) as capacity_range
from vl.stadium as venue;
-- @end


-- =====================================================================
-- @exercise D03-Q04: Add up group-stage attendance
-- @kind: read
-- @order: none
-- =====================================================================

-- @standard
select
    count(*) as matches_counted,
    sum(turnstile_attendance) as total_attendance
from vl.v_match_attendance
where stage_code = 'GROUP';
-- @end

-- @overkill
-- Step 1: what does one row look like before I add anything up?
select
    crowd.fixture_id,
    crowd.stage_code,
    crowd.host_club_name,
    crowd.stadium_name,
    crowd.turnstile_attendance
from vl.v_match_attendance as crowd
where crowd.stage_code = 'GROUP'
order by crowd.fixture_id
limit 5;

-- Step 2: does each match appear only once?
select
    count(*) as rows_in_slice,
    count(distinct crowd.fixture_id) as different_matches
from vl.v_match_attendance as crowd
where crowd.stage_code = 'GROUP';

-- Step 3: how many completed group matches does the fixture list hold?
select count(*) as completed_group_matches
from vl.fixture as fixture
where fixture.stage_code = 'GROUP'
  and fixture.fixture_status = 'completed';

-- Answer: the same total, with every column qualified
select
    count(*) as matches_counted,
    sum(crowd.turnstile_attendance) as total_attendance
from vl.v_match_attendance as crowd
where crowd.stage_code = 'GROUP';
-- @end


-- =====================================================================
-- @exercise D03-Q05: Find the highest average home attendance
-- @kind: read
-- @order: unrounded average desc, host_club_name
-- =====================================================================

-- @standard
select
    host_club_name,
    count(*) as home_matches,
    round(avg(turnstile_attendance), 0) as average_attendance
from vl.v_match_attendance
where is_neutral = false
group by host_club_name
order by avg(turnstile_attendance) desc, host_club_name;
-- @end

-- @overkill
-- Step 1: how many matches are there, and how many have a host club?
select
    count(*) as rows_in_view,
    count(distinct crowd.fixture_id) as different_matches,
    count(crowd.host_club_id) as matches_with_host,
    count(distinct crowd.host_club_id) as host_clubs
from vl.v_match_attendance as crowd;

-- Step 2: which match am I leaving out?
select
    crowd.fixture_id,
    crowd.stage_code,
    crowd.stadium_name,
    crowd.host_club_name,
    crowd.turnstile_attendance
from vl.v_match_attendance as crowd
where crowd.host_club_id is null;

-- Answer: the same list, with the average written as a division
select
    crowd.host_club_name,
    count(*) as home_matches,
    round(sum(crowd.turnstile_attendance)::numeric / count(*), 0) as average_attendance
from vl.v_match_attendance as crowd
where crowd.host_club_id is not null
group by
    crowd.host_club_id,
    crowd.host_club_name
order by
    sum(crowd.turnstile_attendance)::numeric / count(*) desc,
    crowd.host_club_name;
-- @end
