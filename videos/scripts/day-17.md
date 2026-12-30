# Day 17 video · Same answer, less work?

| | |
| --- | --- |
| **Main exercise** | D17-Q04, Standard solution |
| **Hook** | Can an index change the work, but not the answer? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The block creates the schema `vl_lab` and drops it in its last line. If you stop early, run `drop schema if exists vl_lab cascade;`. |
| **Lesson link** | [Day 17 lesson](../../daily-challenges/day-17.md), exercise D17-Q04 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Can an index change the work, but not the answer? |
| 4–12 s | Half a million turnstile scans. I want two hundred of them: one gate at one match. First, I read the plan without an index. |
| 12–23 s | Explain analyze runs the query and shows its steps. Without the index, PostgreSQL has to read the whole table. Then I add one, and look at that step again. |
| 23–27 s | Two hundred scans, before and after. The answer did not move. |
| 27–30 s | Try the wide filter. Next, financial controls. |

The voiceover does not say which plan appears after the index, because that depends on the server. On the test server, PostgreSQL 16 and 18 both used the new index, and the buffers fell from 2,703 to 206. The 19–23 s caption can be "This time it uses the index", but only if the plan in the recording names `ticket_scan_fixture_gate_ix`.

## SQL to select

In [day-17.sql](../../daily-challenges/day-17.sql), go to `D17-Q04`. The block is everything between `-- @standard` and `-- @end`, without those two marker lines:

```sql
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
```

Before recording, run the statements one at a time, down to and including Step 2, and keep both results. During the recording, run the rest one at a time with **SQL Editor > Execute SQL query**. Drop the schema after the last shot.

## Visible result

- **Columns:** `scans`, `average_seconds_early`
- **Rows:** one row, first from Step 2 and then from the answer, with 200 highlighted both times
- **Order:** none needed for one row

The recording must show the same rows.

<!-- verified-output:D17-Q04:standard -->
| scans | average_seconds_early |
| ---: | ---: |
| 200 | 3606.00 |

1 row.
<!-- /verified-output -->

The plan after the index is also on screen. This is the one from the test server, on PostgreSQL 16.

The recording must show the same plan shape and the same actual row counts. Costs, estimates, buffers and timings can differ.

<!-- verified-output:D17-Q04:standard-step-3 -->
```text
Aggregate  (cost=610.71..610.72 rows=1 width=40) (actual time=0.420..0.420 rows=1 loops=1)
  Buffers: shared hit=203 read=3
  ->  Bitmap Heap Scan on ticket_scan  (cost=6.40..609.74 rows=193 width=4) (actual time=0.089..0.384 rows=200 loops=1)
        Recheck Cond: ((fixture_id = 1007) AND (entry_gate = 3))
        Heap Blocks: exact=200
        Buffers: shared hit=203 read=3
        ->  Bitmap Index Scan on ticket_scan_fixture_gate_ix  (cost=0.00..6.35 rows=193 width=0) (actual time=0.064..0.065 rows=200 loops=1)
              Index Cond: ((fixture_id = 1007) AND (entry_gate = 3))
              Buffers: shared hit=3 read=3
Planning:
  Buffers: shared hit=11 read=1
Planning Time: 0.188 ms
Execution Time: 0.450 ms
```
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 17" and the hook. |
| 4–12 s | The Step 1 plan, run before recording. Zoom in on the step that reads `ticket_scan` (a `Parallel Seq Scan` on the test server), then on `Rows Removed by Filter`. |
| 12–23 s | The SQL editor. Zoom in on `explain (analyze, buffers)`, then on `create index` and its two columns. Execute the index at about 17 s, `analyze` at 19 s and Step 3 at 21 s. |
| 23–27 s | The two answer grids, one above the other. Highlight 200 in both. |
| 27–30 s | Point at the two filter lines, then show the end card: "Day 18: Financial controls". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Same answer, less work? |
| 4–12 s | 500,000 scans. I need 200 |
| 12–15 s | `explain (analyze)` runs the query |
| 15–19 s | An index on match, then gate |
| 19–23 s | Look at the same step again |
| 23–27 s | 200 before, 200 after |
| 27–30 s | Your turn: `entry_gate <= 18` |

## Public caption (optional)

Day 17 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today is about query performance. The lesson has five follow-along exercises: read a query plan, compare estimated and actual rows, add an index in a practice schema, compare the plans before and after, and write a short diagnosis. Your plans will not be identical to mine, so the lesson shows what to look for in your own.

The lesson and database are free to use. Clubs, people and amounts are fictional, and so are the turnstile scans.
