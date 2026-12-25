-- Test fixture. The /* ... */ notes tell the pretend server in
-- test_verify.py what to return. This is not a lesson.
-- @day: 01
-- @title: Fixture day
-- @format: 1

-- @session
set work_mem = '4MB';
-- @end

-- @exercise D01-Q01: Read with an order
-- @kind: read
-- @order: club_id

-- @standard
select club_id, club_name /*grid club_id,club_name|101,Alpha|102,Beta*/
from vl.club
order by club_id;
-- @end

-- @overkill
-- Step 1: count first; a semicolon ; in a comment is harmless
select count(*) as clubs /*grid clubs|2*/ from vl.club where club_name <> 'a;b';
-- Answer
with c as (select * from vl.club) select club_id, club_name /*grid club_id,club_name|101,Alpha|102,Beta*/
from c
order by club_id;
-- @end

-- @exercise D01-Q02: Read without an order
-- @kind: read
-- @order: none
-- @standard
select code /*grid code|A|B|B*/ from vl.club;
-- @end
-- @overkill
select code /*grid code|B|A|B*/ from vl.club;
-- @end

-- @exercise D01-Q03: Change and roll back
-- @kind: write
-- @transaction: rollback
-- @standard
begin;
update vl.club set club_name = 'x' /*set 7*/;
select 1 as done /*grid done|1*/;
rollback;
-- @end
-- @overkill
start transaction;
savepoint before_bad_row;
-- @expect-error: 23503
insert into vl.expense values (1) /*error 23503*/;
rollback to savepoint before_bad_row;
do $body$ begin perform 1; end; $body$ /*set 7*/;
select 2 as done /*grid done|2*/;
rollback;
-- @end
-- @check
select n from vl.state /*state*/;
-- @end

-- @exercise D01-Q04: Change and keep
-- @kind: write
-- @transaction: commit
-- @baseline: database/scenarios/setup_nine.sql
-- @standard
update vl.club set club_name = 'x' /*set 12*/;
select 1 as done /*grid done|1*/;
-- @end
-- @overkill
begin;
update vl.club set club_name = 'x' /*set 12*/;
commit;
select 1 as done /*grid done|1*/;
-- @end
-- @check
select n from vl.state /*state*/;
-- @end

-- @exercise D01-Q05: Look at a plan
-- @kind: control
-- @standard
explain select 1 /*grid QUERY PLAN|cost 1*/;
-- @end
-- @overkill
explain (analyze) select 1 /*grid QUERY PLAN|cost 2*/;
-- @end
-- @check
select n from vl.state /*state*/;
-- @end
