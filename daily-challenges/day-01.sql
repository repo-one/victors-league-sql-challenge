-- @day: 01
-- @title: Meet the clubs
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 01: Meet the clubs
--
-- Lesson: daily-challenges/day-01.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D01-Q01: Show the complete club register
-- @kind: read
-- @order: none
-- =====================================================================

-- @standard
select *
from vl.v_club_directory;
-- @end

-- @overkill
-- Step 1: count the clubs in the table that stores them
select count(*) as clubs_in_table
from vl.club;

-- Step 2: count the rows in the view I am about to read
select count(*) as rows_in_directory
from vl.v_club_directory;

-- Answer: the same register, with every column named and a fixed order
select
    directory.club_id,
    directory.club_code,
    directory.club_name,
    directory.country_name,
    directory.city,
    directory.founded_year,
    directory.home_stadium,
    directory.contact_email
from vl.v_club_directory as directory
order by directory.club_id;
-- @end


-- =====================================================================
-- @exercise D01-Q02: Make a short contact list
-- @kind: read
-- @order: none
-- =====================================================================

-- @standard
select
    club_name as club,
    country_name as country,
    contact_email
from vl.v_club_directory;
-- @end

-- @overkill
-- Step 1: does every club have an email address, and are they all different?
select
    count(*) as clubs,
    count(directory.contact_email) as emails_present,
    count(distinct directory.contact_email) as different_emails
from vl.v_club_directory as directory;

-- Answer: the same list, with every column qualified and a deliberate sort
select
    directory.club_name as club,
    directory.country_name as country,
    directory.contact_email
from vl.v_club_directory as directory
order by directory.club_name;
-- @end


-- =====================================================================
-- @exercise D01-Q03: Sort the clubs from A to Z
-- @kind: read
-- @order: club_name
-- =====================================================================

-- @standard
select
    club_name,
    country_name
from vl.v_club_directory
order by club_name;
-- @end

-- @overkill
-- Step 1: which names should be first and last?
select
    min(directory.club_name) as first_club,
    max(directory.club_name) as last_club
from vl.v_club_directory as directory;

-- Step 2: where does this database put an accented letter?
select sample.word
from (values ('Zebra'), ('Éclair'), ('Apple')) as sample (word)
order by sample.word;

-- Answer: the same sorted list, with every column qualified
select
    directory.club_name,
    directory.country_name
from vl.v_club_directory as directory
order by directory.club_name asc;
-- @end


-- =====================================================================
-- @exercise D01-Q04: Find the clubs from England
-- @kind: read
-- @order: club_name
-- =====================================================================

-- @standard
select
    club_name,
    country_name,
    city,
    home_stadium
from vl.v_club_directory
where country_name = 'England'
order by club_name;
-- @end

-- @overkill
-- Step 1: how is each country spelt, and how many clubs does it have?
select
    directory.country_name,
    count(*) as clubs
from vl.v_club_directory as directory
group by directory.country_name
order by clubs desc, directory.country_name;

-- Answer: the same clubs, with every column qualified
select
    directory.club_name,
    directory.country_name,
    directory.city,
    directory.home_stadium
from vl.v_club_directory as directory
where directory.country_name = 'England'
order by directory.club_name;
-- @end


-- =====================================================================
-- @exercise D01-Q05: Return the first ten clubs
-- @kind: read
-- @order: club_name
-- =====================================================================

-- @standard
select
    club_name,
    country_name
from vl.v_club_directory
order by club_name
limit 10;
-- @end

-- @overkill
-- Step 1: look either side of the cut, at the 10th and 11th names
select directory.club_name
from vl.v_club_directory as directory
order by directory.club_name
limit 2 offset 9;

-- Answer: the same ten clubs, using the standard SQL spelling of limit
select
    directory.club_name,
    directory.country_name
from vl.v_club_directory as directory
order by directory.club_name
fetch first 10 rows only;
-- @end
