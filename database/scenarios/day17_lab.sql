-- =====================================================================
-- Victors League - The Business of Football
-- Day 17 lab: 500,000 invented turnstile scans in a disposable schema.
--
-- Run one step at a time for the lesson. Running the whole file is also
-- safe: the last step removes everything it made.
-- Timings, costs and plan wording vary by machine and version. The row
-- counts do not.
-- =====================================================================

-- Step 1. Build the lab table. It has no index except its primary key.
drop schema if exists vl_lab cascade;

create schema vl_lab;

create table vl_lab.ticket_scan (
    scan_id        integer primary key,
    fixture_id     integer not null,
    entry_gate     smallint not null,
    seconds_early  integer not null
);

insert into vl_lab.ticket_scan (scan_id, fixture_id, entry_gate, seconds_early)
select g.n, f.fixture_id, 1 + (g.n / 125) % 20, (g.n::bigint * 7919 % 7200)::integer
from generate_series(1, 500000) as g (n)
join (select fixture_id, row_number() over (order by fixture_id) - 1 as position
      from vl.fixture) f on f.position = g.n % 125
order by g.n;

analyze vl_lab.ticket_scan;

-- Step 2. Before the index: one gate at one match, 200 rows out of 500,000.
explain (analyze, buffers)
select count(*), avg(seconds_early)
from vl_lab.ticket_scan
where fixture_id = 1007 and entry_gate = 3;

select count(*) as scans, round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007 and entry_gate = 3;

-- Step 3. Add an index that serves that filter.
create index ticket_scan_fixture_gate_ix on vl_lab.ticket_scan (fixture_id, entry_gate);

analyze vl_lab.ticket_scan;

-- Step 4. After the index: same question, same answer, different plan.
explain (analyze, buffers)
select count(*), avg(seconds_early)
from vl_lab.ticket_scan
where fixture_id = 1007 and entry_gate = 3;

select count(*) as scans, round(avg(seconds_early), 2) as average_seconds_early
from vl_lab.ticket_scan
where fixture_id = 1007 and entry_gate = 3;

-- Step 5. A wide filter. Reading the whole table is the sensible plan.
explain (analyze, buffers)
select count(*), avg(seconds_early)
from vl_lab.ticket_scan
where entry_gate <= 18;

-- Step 6. What the index costs in space.
select pg_size_pretty(pg_relation_size('vl_lab.ticket_scan')) as table_size,
       pg_size_pretty(pg_relation_size('vl_lab.ticket_scan_fixture_gate_ix')) as index_size;

-- Step 7. Remove the lab.
drop schema vl_lab cascade;
