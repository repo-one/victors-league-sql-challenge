-- @day: 17
-- @title: Query performance
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 17: Query performance
--
-- Lesson: daily-challenges/day-17.md
-- Connect to the victors_league database first, in auto-commit mode.
-- Exercises 1 and 2 only read. Exercises 3 to 5 build a practice table
-- in the schema vl_lab and remove it again. If you stop halfway, run
--     rollback;
--     drop schema if exists vl_lab cascade;
-- Select one whole block and choose SQL Editor > Execute SQL script, or
-- place the cursor in one query and choose SQL Editor > Execute SQL query.
-- Your plans may differ from the ones in the lesson.
-- =====================================================================


-- =====================================================================
-- @exercise D17-Q01: Read a query plan
-- @kind: control
-- =====================================================================

-- @standard
explain
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
-- @end

-- @overkill
-- Step 1: how big does PostgreSQL think each table is?
select
    table_info.relname as table_name,
    cast(table_info.reltuples as bigint) as estimated_rows,
    table_info.relpages as estimated_pages
from pg_catalog.pg_class as table_info
where table_info.oid in (
    to_regclass('vl.player_payroll'),
    to_regclass('vl.player_contract'),
    to_regclass('vl.club')
)
order by
    table_info.reltuples desc,
    table_info.relname;

-- Step 2: which indexes could it choose from?
select
    table_index.tablename as table_name,
    table_index.indexname as index_name,
    table_index.indexdef as index_definition
from pg_catalog.pg_indexes as table_index
where table_index.schemaname = 'vl'
    and table_index.tablename in ('player_payroll', 'player_contract', 'club')
order by
    table_index.tablename desc,
    table_index.indexname;

-- Step 3: what is the shape of the plan, without the numbers?
explain (costs off)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;

-- Answer: the full plan, with the columns each step passes on
explain (verbose, settings)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
-- @end

-- @check
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
-- @end


-- =====================================================================
-- @exercise D17-Q02: Compare estimated and actual rows
-- @kind: control
-- =====================================================================

-- @standard
explain (analyze, buffers)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
-- @end

-- @overkill
-- Step 1: how many rows should each stage hold?
select
    (
        select count(*)
        from vl.player_payroll as payroll
    ) as payroll_rows,
    (
        select count(*)
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as rows_in_period,
    count(*) as rows_after_joins,
    count(distinct club.club_id) as clubs
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612;

-- Step 2: what does the planner know about the payroll columns?
select
    column_stats.attname as column_name,
    column_stats.n_distinct as distinct_estimate,
    column_stats.null_frac as null_share
from pg_catalog.pg_stats as column_stats
where column_stats.schemaname = 'vl'
    and column_stats.tablename = 'player_payroll'
    and column_stats.attname in ('period_id', 'player_contract_id')
order by column_stats.attname;

-- Step 3: what did the planner expect, before anything ran?
explain
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;

-- Answer: the same plan with actual rows, loops and buffers, and no clock
explain (analyze, buffers, timing off, summary off)
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
-- @end

-- @check
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
-- @end


-- =====================================================================
-- @exercise D17-Q03: Add an index in a disposable schema
-- @kind: write
-- @transaction: rollback
-- =====================================================================

-- @standard
begin;

-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

-- Add an index for one gate at one match
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Answer: the indexes on the lab table, inside the transaction
select
    indexname as index_name,
    indexdef as index_definition
from pg_catalog.pg_indexes
where schemaname = 'vl_lab'
order by indexname;

rollback;
-- @end

-- @overkill
begin;

-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

analyze vl_lab.ticket_scan;

-- Step 1: what share of the table does the filter want?
select
    count(*) as rows_in_table,
    count(*) filter (
        where scan.fixture_id = 1007
            and scan.entry_gate = 3
    ) as rows_wanted,
    round(
        100.0 * count(*) filter (
            where scan.fixture_id = 1007
                and scan.entry_gate = 3
        ) / count(*),
        2
    ) as percent_wanted
from vl_lab.ticket_scan as scan;

-- Step 2: which indexes exist already?
select
    lab_index.indexname as index_name,
    lab_index.indexdef as index_definition
from pg_catalog.pg_indexes as lab_index
where lab_index.schemaname = 'vl_lab'
order by lab_index.indexname;

-- Add an index for one gate at one match
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 3: how much space does the new index take?
select
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan')) as table_size,
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan_fixture_gate_ix')) as index_size;

-- Practise removing the index alone, with a way back
savepoint before_drop;

drop index vl_lab.ticket_scan_fixture_gate_ix;

-- Step 4: did dropping the index touch the rows?
select
    (
        select count(*)
        from vl_lab.ticket_scan as scan
    ) as rows_in_table,
    (
        select count(*)
        from pg_catalog.pg_indexes as lab_index
        where lab_index.schemaname = 'vl_lab'
    ) as indexes_left;

rollback to savepoint before_drop;

-- Answer: the indexes on the lab table, with the new one back
select
    lab_index.indexname as index_name,
    lab_index.indexdef as index_definition
from pg_catalog.pg_indexes as lab_index
where lab_index.schemaname = 'vl_lab'
order by lab_index.indexname;

rollback;
-- @end

-- @check
select
    (
        select count(*)
        from pg_catalog.pg_namespace
        where nspname = 'vl_lab'
    ) as lab_schemas,
    (
        select count(*)
        from pg_catalog.pg_tables
        where schemaname = 'vl_lab'
    ) as lab_tables,
    (
        select count(*)
        from pg_catalog.pg_indexes
        where schemaname = 'vl_lab'
    ) as lab_indexes;
-- @end


-- =====================================================================
-- @exercise D17-Q04: Compare plans before and after the index
-- @kind: control
-- =====================================================================

-- @standard
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

analyze vl_lab.ticket_scan;

-- Step 1: the plan before the index
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Step 2: the answer before the index
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Add the index
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 3: the plan after the index
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Answer: the same question, after the index
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Remove the lab
drop schema vl_lab cascade;
-- @end

-- @overkill
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

analyze vl_lab.ticket_scan;

-- Step 1: which server and which settings produced these plans?
select
    current_setting('server_version') as server_version,
    current_setting('shared_buffers') as shared_buffers,
    current_setting('random_page_cost') as random_page_cost,
    current_setting('max_parallel_workers_per_gather') as workers_per_gather;

-- Step 2: what do the statistics say about the two filter columns?
select
    column_stats.attname as column_name,
    column_stats.n_distinct as distinct_estimate
from pg_catalog.pg_stats as column_stats
where column_stats.schemaname = 'vl_lab'
    and column_stats.tablename = 'ticket_scan'
    and column_stats.attname in ('fixture_id', 'entry_gate')
order by column_stats.attname;

-- Keep the answer from before the index
create table vl_lab.answer_before as
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Step 3: the plan before the index, without the clock
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Add the index
create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 4: the plan after the index, without the clock
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Answer: did the index change the answer?
with answer_after as (
    select
        count(*) as scans,
        round(avg(scan.seconds_early), 2) as average_seconds_early
    from vl_lab.ticket_scan as scan
    where scan.fixture_id = 1007
        and scan.entry_gate = 3
)
select
    answer_before.scans as scans_before,
    answer_after.scans as scans_after,
    answer_before.average_seconds_early as average_before,
    answer_after.average_seconds_early as average_after,
    case
        when answer_before.scans = answer_after.scans
            and answer_before.average_seconds_early = answer_after.average_seconds_early then 'yes'
        else 'no'
    end as same_answer
from vl_lab.answer_before as answer_before
cross join answer_after;

-- Remove the lab
drop schema vl_lab cascade;
-- @end

-- @check
select
    (
        select count(*)
        from pg_catalog.pg_namespace
        where nspname = 'vl_lab'
    ) as lab_schemas,
    (
        select count(*)
        from pg_catalog.pg_tables
        where schemaname = 'vl_lab'
    ) as lab_tables,
    (
        select count(*)
        from pg_catalog.pg_indexes
        where schemaname = 'vl_lab'
    ) as lab_indexes;
-- @end


-- =====================================================================
-- @exercise D17-Q05: Write a performance diagnosis
-- @kind: control
-- =====================================================================

-- @standard
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 1: the plan for a narrow filter
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3;

-- Step 2: the plan for a wide filter
explain (analyze, buffers)
select
    count(*) as scans,
    round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where entry_gate <= 18;

-- Step 3: what the index costs in space
select
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan')) as table_size,
    pg_size_pretty(pg_relation_size('vl_lab.ticket_scan_fixture_gate_ix')) as index_size;

-- Answer: how much of the table does each filter keep?
select
    'one gate at one match' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan
where fixture_id = 1007
    and entry_gate = 3
union all
select
    'gates 1 to 18' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan
where entry_gate <= 18
order by rows_kept;

-- Remove the lab
drop schema vl_lab cascade;
-- @end

-- @overkill
-- Build the lab table: 500,000 invented scans
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
with match_list as (
    select
        fixture_id,
        row_number() over (order by fixture_id) - 1 as match_no
    from vl.fixture
)
select
    series.scan_id,
    match_list.fixture_id,
    1 + (series.scan_id / 125) % 20 as entry_gate,
    cast(cast(series.scan_id as bigint) * 7919 % 7200 as integer) as seconds_early
from generate_series(1, 500000) as series (scan_id)
inner join match_list
    on match_list.match_no = series.scan_id % 125
order by series.scan_id;

create index ticket_scan_fixture_gate_ix
    on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 1: one gate at one match uses both index columns
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3;

-- Step 2: one match uses the first index column
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007;

-- Step 3: one gate uses the second index column alone
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.entry_gate = 3;

-- Step 4: gates 1 to 18 keep most of the table
explain (analyze, buffers, timing off, summary off)
select
    count(*) as scans,
    round(avg(scan.seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan as scan
where scan.entry_gate <= 18;

-- Step 5: how large is each object, in pages of 8 kB?
select
    lab_object.relname as object_name,
    lab_object.relpages as estimated_pages,
    pg_size_pretty(pg_relation_size(lab_object.oid)) as object_size
from pg_catalog.pg_class as lab_object
where lab_object.oid in (
    to_regclass('vl_lab.ticket_scan'),
    to_regclass('vl_lab.ticket_scan_pkey'),
    to_regclass('vl_lab.ticket_scan_fixture_gate_ix')
)
order by lab_object.relname;

-- Answer: how much of the table does each of the four filters keep?
select
    'one gate at one match' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
    and scan.entry_gate = 3
union all
select
    'one match' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.fixture_id = 1007
union all
select
    'one gate' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.entry_gate = 3
union all
select
    'gates 1 to 18' as filter_used,
    count(*) as rows_kept,
    round(100.0 * count(*) / (select count(*) from vl_lab.ticket_scan), 2) as percent_of_table
from vl_lab.ticket_scan as scan
where scan.entry_gate <= 18
order by rows_kept;

-- Remove the lab
drop schema vl_lab cascade;
-- @end

-- @check
select
    (
        select count(*)
        from pg_catalog.pg_namespace
        where nspname = 'vl_lab'
    ) as lab_schemas,
    (
        select count(*)
        from pg_catalog.pg_tables
        where schemaname = 'vl_lab'
    ) as lab_tables,
    (
        select count(*)
        from pg_catalog.pg_indexes
        where schemaname = 'vl_lab'
    ) as lab_indexes;
-- @end
