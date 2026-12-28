# Day 09 · Group-stage standings

The group stage is over, and the operations desk needs the final tables. There is no stored table of points or positions. The database keeps the score of each match, and a prepared view works out the rest. Today I build the standings from the scores myself, one step at a time, and then check my table against that view.

[SQL for today](day-09.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can turn match scores into a ranked table, using named steps that you can inspect. You can also explain which rule put one club above another, and why two clubs with the same rank still need two different positions.

## One-minute recap

On [Day 08](day-08.md) I looked at payroll and operating costs. Three ideas from D08-Q03 come back today:

- Add up each source on its own before joining. Two totals with one row per club can then meet without repeating a row.
- Joining two detailed tables first causes a fan-out: rows repeat, and the totals grow with them.
- Two sources can also be stacked in one list with `union all`, with a label on each row. There the labels were for players and staff. Today they are `home` and `away`.

From [Day 06](day-06.md), remember that one match has a home side and an away side. That day also introduced the CTE, a query with a name, written after `with`. In today's Standard answers it does the main work.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-09.sql](day-09.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.fixture_result
order by fixture_id
limit 5;
```

You should see five results, one on each row. Each has a score for the home side and a score for the away side.

The two shootout columns are NULL, because group matches have no shootout. No column names the winner, or says how many points the result was worth.

These are the rules I need, from the [competition rules](../COMPETITION_RULES.md):

- A win is worth three points, a draw one and a defeat none.
- Clubs in a group are ranked by points, then goal difference, then goals scored.
- If clubs are still level, the lot decides. The lot was drawn before the first match, and 1 is best.
- The first two in each group reach the Round of 16.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. Each exercise builds on the one before it, but every query is complete and runs on its own.

| Exercise | Jump to an answer |
| --- | --- |
| [D09-Q01 · Turn results into points](#d09-q01--turn-results-into-points) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D09-Q02 · Count wins, draws and losses](#d09-q02--count-wins-draws-and-losses) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D09-Q03 · Calculate goals and goal difference](#d09-q03--calculate-goals-and-goal-difference) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D09-Q04 · Rank the clubs in each group](#d09-q04--rank-the-clubs-in-each-group) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D09-Q05 · List the 16 qualifiers](#d09-q05--list-the-16-qualifiers) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D09-Q01 · Turn results into points

### Purpose

**Level:** Intermediate · **You need:** the inner join from D06-Q02, and `case` from Day 05

> "Before anyone publishes a table, show me the points both clubs took from every group match of the 2026 season. I want to be able to check any one of them by hand." — Head of Competition Operations

The measure is points per club per match. An analyst builds this list first because the points and goals in a league table can be traced back to it.

### Before you start

- **Data:** the clean installed database, with the 2026 group stage completed.
- **Open:** `vl.fixture` and `vl.fixture_result`.
- **One row represents** one club in one group match, so each match gives two rows.
- **Columns to expect:** `fixture_id`, `group_code`, `home_goals`, `away_goals`, `side`, `club_id`, `points`.

### Your turn

Return two rows for every group match, one for each club, with the score as stored and the points that club earned. Sort by `fixture_id`, with the home side first.

<details>
<summary>Hint 1</summary>

Take one match that ended 2–1. How many points does the home club get, and how many does the away club get? You just applied the rule twice, from two directions.

</details>

<details>
<summary>Hint 2</summary>

Put the join of fixtures and results into a CTE called `group_match`. Select from it once for the home clubs and once for the away clubs, with `union all` between them.

</details>

**Check yourself:** the group stage has 96 matches, so you should have 192 rows. The two rows of a match should add up to three points, or to two after a draw.

### Standard solution

```sql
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
```

- `with group_match as (...)` names the first step: every group match with its score. Its grain is one row per match.
- The first `select` below it takes the home club of each match. The first `case` asks whether the home side scored more.
- `union all` adds the second `select` underneath and keeps every row.
- The second `select` takes the away club. Its `case` asks the same question from the other side, so the two goal columns change places.
- `'home' as side` writes a fixed word on every row of that half. Afterwards I can still see where a row came from.
- `order by fixture_id, side desc` sorts the combined list. In descending order, `home` comes before `away`.

A CTE is a step I can inspect. To look inside this one, copy the query between its brackets into the editor and run it alone. You should see 96 rows.

**A common mistake:** copying the first `case` into the second half without turning it round.

```sql
    case
        when home_goals > away_goals then 3
        when home_goals = away_goals then 1
        else 0
    end as points
```

Both clubs then get three points for a home win, and neither gets any for an away win. The query runs and still returns 192 rows, so the row count cannot warn you.

To catch it, add up the points in each match, as Step 2 does below. Only 2 and 3 are possible totals. This mistake gives 6 for a home win and 0 for an away win.

### Overkill solution

```sql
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
```

Step 1 looks inside the named step, which holds 96 rows and 96 different fixtures. It also works out the points to expect: three for each match, less one for each draw, because a draw gives out only two. With 24 draws, that is 288 less 24, or 264.

<!-- verified-output:D09-Q01:overkill-step-1 -->
| rows_in_step | different_fixtures | draws | points_expected |
| ---: | ---: | ---: | ---: |
| 96 | 96 | 24 | 264 |

1 row.
<!-- /verified-output -->

Step 2 builds the two-sided list, adds up each match, then counts the matches by their total. The only totals are 2, for the 24 draws, and 3, for the other 72 matches. The side rows add up to 192, and the points to the 264 from Step 1.

<!-- verified-output:D09-Q01:overkill-step-2 -->
| points_in_match | matches | side_rows | points_given |
| ---: | ---: | ---: | ---: |
| 2 | 24 | 48 | 48 |
| 3 | 72 | 144 | 216 |

2 rows.
<!-- /verified-output -->

Step 3 introduces a view that the database already has. `vl.v_match_side` holds two rows for every completed match, one per club. It shows goals from that club's side as `goals_for` and `goals_against`.

The step starts from the view's group rows and looks for each one in my own list. All three counts are 192, so the view and my list agree on every group match.

<!-- verified-output:D09-Q01:overkill-step-3 -->
| rows_in_view | rows_found_in_mine | rows_with_same_goals |
| ---: | ---: | ---: |
| 192 | 192 | 192 |

1 row.
<!-- /verified-output -->

The answer uses two CTEs, and the second reads the first. `match_side` turns each score round once. After that, one `case` is enough for both sides, so the points rule is written in a single place.

**What it costs:** three more queries, and a longer answer than the Standard one. In return, a change to the points rule needs one edit instead of two. Now that Step 3 has tested `vl.v_match_side`, later Overkill queries can lean on it for the group stage.

### Verified results

Both answers return 192 rows and seven columns in the same sequence, sorted by `fixture_id` with the home side first. The tables below show the first ten rows, which are both sides of matches 1001 to 1005.

Standard:

<!-- verified-output:D09-Q01:standard -->
| fixture_id | group_code | home_goals | away_goals | side | club_id | points |
| ---: | --- | ---: | ---: | --- | ---: | ---: |
| 1001 | A | 2 | 1 | home | 407 | 3 |
| 1001 | A | 2 | 1 | away | 308 | 0 |
| 1002 | A | 4 | 2 | home | 105 | 3 |
| 1002 | A | 4 | 2 | away | 201 | 0 |
| 1003 | B | 1 | 2 | home | 305 | 0 |
| 1003 | B | 1 | 2 | away | 408 | 3 |
| 1004 | B | 0 | 0 | home | 202 | 1 |
| 1004 | B | 0 | 0 | away | 108 | 1 |
| 1005 | C | 1 | 0 | home | 208 | 3 |
| 1005 | C | 1 | 0 | away | 403 | 0 |

First 10 of 192 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D09-Q01:overkill -->
| fixture_id | group_code | home_goals | away_goals | side | club_id | points |
| ---: | --- | ---: | ---: | --- | ---: | ---: |
| 1001 | A | 2 | 1 | home | 407 | 3 |
| 1001 | A | 2 | 1 | away | 308 | 0 |
| 1002 | A | 4 | 2 | home | 105 | 3 |
| 1002 | A | 4 | 2 | away | 201 | 0 |
| 1003 | B | 1 | 2 | home | 305 | 0 |
| 1003 | B | 1 | 2 | away | 408 | 3 |
| 1004 | B | 0 | 0 | home | 202 | 1 |
| 1004 | B | 0 | 0 | away | 108 | 1 |
| 1005 | C | 1 | 0 | home | 208 | 3 |
| 1005 | C | 1 | 0 | away | 403 | 0 |

First 10 of 192 rows.
<!-- /verified-output -->

### What it means

Read two rows together. Match 1001 ended 2–1, so club 407, at home, took three points and club 308 took none. Match 1004 ended 0–0, so clubs 202 and 108 took one each. If a club disputes its total, operations can filter its six rows and check it match by match.

The list covers group matches only. Knockout matches give no points. Without the filter, the query would hand out points for them all the same.

### Could we simplify or skip this?

**You can skip building the list if** you trust `vl.v_match_side` to hold two correct rows for each completed match. Step 3 tests that for the group stage. The primary key on `vl.fixture_result` helps too, because `fixture_id` allows only one result for each match.

**If that were not true,** a table built on the view would repeat its error. Reports that share the view could still agree with each other, so the error would be hard to see. Keep Step 3 whenever someone changes the view.

### Try one more thing

Add `and fixture.group_code = 'D'` below the `where` line inside the CTE. You change one line, and both halves follow. To verify it, check that you have 24 rows: 12 matches with two clubs each.

**You can now** name a step with a CTE, look inside it, and explain why one match becomes two rows.

## D09-Q02 · Count wins, draws and losses

### Purpose

**Level:** Intermediate · **You need:** the two-sided list from D09-Q01, and `filter (where ...)` from D02-Q01 and D07-Q03

> "For the 2026 group-stage programme, I need every club's record: played, won, drawn and lost. The numbers have to add up, because supporters will check." — Matchday Communications Officer

The measure is the number of group matches by outcome for each club. An analyst uses it as the first test of a league table, because wins, draws and losses must add up to matches played.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.fixture`, `vl.fixture_result` and `vl.club`.
- **One row represents** one club in the group stage.
- **Columns to expect:** `group_code`, `club_name`, `played`, `won`, `drawn`, `lost`.

### Your turn

Return each club's group record, sorted by `group_code` and then `club_name`.

<details>
<summary>Hint 1</summary>

What is the smallest list from which you could count wins with a pencil? Think of one row per club per match, with a single word on each row.

</details>

<details>
<summary>Hint 2</summary>

Build that list in a CTE, with a `case` that returns `win`, `draw` or `loss`. Then group by club, and count the rows once for each word.

</details>

**Check yourself:** you should have 32 rows, and `played` should be 6 on every one. On each row, the last three numbers should add up to it.

### Standard solution

```sql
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
```

- `match_side` is the list from D09-Q01 with a word in place of the points.
- `count(*) as played` counts all of a club's rows.
- `count(*) filter (where match_side.outcome = 'win')` counts only the rows that meet the condition. The other two lines do the same for draws and losses.
- `inner join vl.club` adds the name after the list is built, with one row for each club ID.
- `group by` includes `club.club_id`, so a club is identified by its key and not only by its name.

**A common mistake:** writing `union` instead of `union all`. Plain `union` removes repeated rows, and this list is full of them. Two wins by one club look the same, because the list holds only group, club and outcome. So at most three rows are left for each club: one win, one draw and one loss.

The result still has 32 rows. Worse, wins, draws and losses still add up to `played`, because the lost rows are missing from both. To catch it, compare `played` with a count from another source. Step 1 below counts matches in the fixture list, which knows nothing about outcomes.

### Overkill solution

```sql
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
```

Step 1 counts the group matches that the fixture list gives each club, then counts the clubs at each number. There is one line: six matches, 32 clubs.

<!-- verified-output:D09-Q02:overkill-step-1 -->
| matches_scheduled | clubs |
| ---: | ---: |
| 6 | 32 |

1 row.
<!-- /verified-output -->

Step 2 adds up the whole league. Every win is another club's loss, and both totals are 72. Every draw involves two clubs, so `drawn_sides` is 48, twice the 24 draws in D09-Q01.

<!-- verified-output:D09-Q02:overkill-step-2 -->
| side_rows | wins | drawn_sides | losses |
| ---: | ---: | ---: | ---: |
| 192 | 72 | 48 | 72 |

1 row.
<!-- /verified-output -->

Step 3 joins the two sources, one row per club on each side. Both were added up before the join, as on Day 08, so nothing multiplies. It counts the clubs whose record adds up to their number of scheduled matches. Both counts are 32, so no club has a match missing.

<!-- verified-output:D09-Q02:overkill-step-3 -->
| clubs_checked | clubs_that_add_up |
| ---: | ---: |
| 32 | 32 |

1 row.
<!-- /verified-output -->

The answer starts from `vl.season_entry`, so every club that entered has a row. It counts `match_side.fixture_id` for `played`, because a club with no match would still have one row after a left join.

**What it costs:** three more queries, and a condition repeated for each outcome. Step 3 is the one to keep. It compares two sources, and the row-by-row sum inside one table cannot do that.

### Verified results

Both answers return 32 rows and six columns in the same sequence, sorted by `group_code` and then `club_name`. The first ten rows cover Groups A and B and two clubs of Group C.

Standard:

<!-- verified-output:D09-Q02:standard -->
| group_code | club_name | played | won | drawn | lost |
| --- | --- | ---: | ---: | ---: | ---: |
| A | Hirnyky FC | 6 | 0 | 3 | 3 |
| A | Mørkeblå FC | 6 | 2 | 2 | 2 |
| A | Nerazzurri FC | 6 | 5 | 0 | 1 |
| A | Schwarzgelben FC | 6 | 1 | 3 | 2 |
| B | Blaugrana FC | 6 | 4 | 1 | 1 |
| B | Giallorossi FC | 6 | 2 | 2 | 2 |
| B | Owls FC | 6 | 2 | 2 | 2 |
| B | Roten Bullen FC | 6 | 1 | 1 | 4 |
| C | Partenopei FC | 6 | 0 | 2 | 4 |
| C | Rouge-et-Bleu FC | 6 | 2 | 2 | 2 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D09-Q02:overkill -->
| group_code | club_name | played | won | drawn | lost |
| --- | --- | ---: | ---: | ---: | ---: |
| A | Hirnyky FC | 6 | 0 | 3 | 3 |
| A | Mørkeblå FC | 6 | 2 | 2 | 2 |
| A | Nerazzurri FC | 6 | 5 | 0 | 1 |
| A | Schwarzgelben FC | 6 | 1 | 3 | 2 |
| B | Blaugrana FC | 6 | 4 | 1 | 1 |
| B | Giallorossi FC | 6 | 2 | 2 | 2 |
| B | Owls FC | 6 | 2 | 2 | 2 |
| B | Roten Bullen FC | 6 | 1 | 1 | 4 |
| C | Partenopei FC | 6 | 0 | 2 | 4 |
| C | Rouge-et-Bleu FC | 6 | 2 | 2 | 2 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Each row is a sentence for the programme. Nerazzurri FC played six, won five, drew none and lost one. The communications officer can print it knowing that the columns add up.

A record is not a ranking. In Group B, Giallorossi FC and Owls FC both won two, drew two and lost two, so they have the same points. Goals will have to separate them.

The list is in name order, so that it does not look like the final table.

### Could we simplify or skip this?

**You can skip the match count from the fixture list if** the group stage is complete and every club has played six. The installation check `group_points_add_up` confirms both that and the balance of wins and losses. It runs from [run_all_checks.sql](../database/checks/run_all_checks.sql).

**If that were not true,** a missing result would shorten the records of two clubs, and their own columns would still add up. During a season, keep Step 3, but count only the matches completed so far.

### Try one more thing

Add a `points` column after `lost`:

```sql
    3 * count(*) filter (where match_side.outcome = 'win')
        + count(*) filter (where match_side.outcome = 'draw') as points
```

Remember the comma after `lost`. To verify it, pick one club and find its `club_id` in `vl.club`. Then add up its six rows from D09-Q01.

**You can now** count outcomes in one pass, and explain why numbers that add up can still be wrong.

## D09-Q03 · Calculate goals and goal difference

### Purpose

**Level:** Intermediate · **You need:** the two-sided list from D09-Q01, and `sum` with `group by` from D05-Q01

> "Two clubs I look after finished their group on the same points. Please send goals for, goals against and goal difference for every club in the 2026 group stage, best difference first." — Club Services Manager

The measure is goals over six group matches. **Goal difference** is goals scored minus goals conceded, and it is the first tie-breaker after points.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.fixture`, `vl.fixture_result` and `vl.club`.
- **One row represents** one club in the group stage.
- **Columns to expect:** `group_code`, `club_name`, `goals_for`, `goals_against`, `goal_difference`.

### Your turn

Return goals for, goals against and goal difference for each club. Sort by `group_code`, then the best goal difference, then `club_name`.

<details>
<summary>Hint 1</summary>

A club wins 2–1 away. The stored score says home 1, away 2. Which of the two is its `goals_for`?

</details>

<details>
<summary>Hint 2</summary>

Build the two-sided list with the columns `goals_for` and `goals_against`. In the away half, take them from `away_goals` and `home_goals`, in that sequence. Then add up by club.

</details>

**Check yourself:** you should have 32 rows. Every goal scored is also a goal conceded, so the four differences in a group should add up to zero.

### Standard solution

```sql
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
```

- In the first half, `result.home_goals as goals_for` is the home club's own score.
- In the second half, the columns change places: `result.away_goals as goals_for`. The score now reads from the away club's side.
- `sum(match_side.goals_for) - sum(match_side.goals_against)` subtracts one total from the other for each club.
- `goal_difference desc` puts the best difference at the top of each group. The name settles the order when two are level.

**A common mistake:** leaving the away half in its stored sequence.

```sql
    select
        fixture.group_code,
        fixture.away_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
```

In the away club's record, a win now looks like a defeat, and a defeat like a win. The result still has 32 rows and believable numbers. Watch the aliases as well: `union all` matches columns by position, not by name. Swapping only the two names in the second half would change nothing, because the names come from the first half.

To catch it, add up the differences in each group, as Step 2 does below. A total other than zero means that at least one score is facing the wrong way.

### Overkill solution

```sql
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
```

Step 1 follows one club, number 102, through its six matches. The stored score is on the left and the turned score is on the right. On the three `away` rows, the two goal columns have changed places: 3–1 in match 1056 becomes 1 for and 3 against. On the three `home` rows they have not.

<!-- verified-output:D09-Q03:overkill-step-1 -->
| fixture_id | home_goals | away_goals | side | goals_for | goals_against |
| ---: | ---: | ---: | --- | ---: | ---: |
| 1007 | 1 | 1 | away | 1 | 1 |
| 1023 | 1 | 0 | home | 1 | 0 |
| 1040 | 1 | 2 | home | 1 | 2 |
| 1056 | 3 | 1 | away | 1 | 3 |
| 1071 | 3 | 0 | home | 3 | 0 |
| 1087 | 1 | 1 | away | 1 | 1 |

6 rows.
<!-- /verified-output -->

Step 2 adds up each group. All eight have 24 rows, the same total in both goal columns, and a difference of zero.

<!-- verified-output:D09-Q03:overkill-step-2 -->
| group_code | side_rows | goals_for | goals_against | difference |
| --- | ---: | ---: | ---: | ---: |
| A | 24 | 30 | 30 | 0 |
| B | 24 | 31 | 31 | 0 |
| C | 24 | 29 | 29 | 0 |
| D | 24 | 33 | 33 | 0 |
| E | 24 | 33 | 33 | 0 |
| F | 24 | 25 | 25 | 0 |
| G | 24 | 29 | 29 | 0 |
| H | 24 | 27 | 27 | 0 |

8 rows.
<!-- /verified-output -->

The zero has a limit. Suppose I turned both halves the wrong way round. Every positive difference would turn negative, and every negative one positive. The groups would still add up to zero. That is why Step 1 looks at real scores.

The answer takes a second route. `home_total` adds up each club's home matches, and `away_total` adds up its away matches. Each has one row per club before they meet, which is the Day 08 habit of adding up first and joining second.

**What it costs:** two more queries, and an answer that repeats its joins. The split is useful when someone asks for home and away form, because both totals are already there. For a plain goal difference I would keep the Standard answer.

### Verified results

Both answers return 32 rows and five columns in the same sequence, sorted by `group_code`, `goal_difference` from high to low, and `club_name`. The first ten rows cover Groups A and B and two clubs of Group C.

Standard:

<!-- verified-output:D09-Q03:standard -->
| group_code | club_name | goals_for | goals_against | goal_difference |
| --- | --- | ---: | ---: | ---: |
| A | Nerazzurri FC | 11 | 4 | 7 |
| A | Mørkeblå FC | 7 | 8 | -1 |
| A | Schwarzgelben FC | 7 | 8 | -1 |
| A | Hirnyky FC | 5 | 10 | -5 |
| B | Blaugrana FC | 11 | 6 | 5 |
| B | Giallorossi FC | 7 | 3 | 4 |
| B | Owls FC | 8 | 11 | -3 |
| B | Roten Bullen FC | 5 | 11 | -6 |
| C | Verdiblancos FC | 11 | 7 | 4 |
| C | Rouge-et-Bleu FC | 10 | 8 | 2 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D09-Q03:overkill -->
| group_code | club_name | goals_for | goals_against | goal_difference |
| --- | --- | ---: | ---: | ---: |
| A | Nerazzurri FC | 11 | 4 | 7 |
| A | Mørkeblå FC | 7 | 8 | -1 |
| A | Schwarzgelben FC | 7 | 8 | -1 |
| A | Hirnyky FC | 5 | 10 | -5 |
| B | Blaugrana FC | 11 | 6 | 5 |
| B | Giallorossi FC | 7 | 3 | 4 |
| B | Owls FC | 8 | 11 | -3 |
| B | Roten Bullen FC | 5 | 11 | -6 |
| C | Verdiblancos FC | 11 | 7 | 4 |
| C | Rouge-et-Bleu FC | 10 | 8 | 2 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

A positive difference means that a club scored more than it conceded over six matches. In Group B, Giallorossi FC has 4 and Owls FC has -3, and D09-Q02 gave them the same record. The Club Services Manager can use the two figures to explain why one finished above the other.

It is not the table itself. Points come first, so a club can finish below another with a worse goal difference, as Group C shows in D09-Q04.

One heavy win also moves the figure a lot. Club 102 ends on +1 in Step 1 above, and would be on -2 without its 3–0 win.

### Could we simplify or skip this?

**You can skip a check for missing clubs before joining `home_total` to `away_total` if** every club has played at home and away. The installation check `group_home_and_away` confirms that each of the 32 clubs has three home and three away group matches.

**If that were not true,** the inner join would drop clubs with no error. After matchday 1, each club had played once, either at home or away. No club would be in both totals, so the answer would be empty.

The Standard answer would still list all 32, because it stacks the matches instead of joining the totals.

### Try one more thing

Count the matches in which each club conceded nothing. Add `count(*) filter (where match_side.goals_against = 0) as clean_sheets` as a last column. To verify it, find club 102 in `vl.club`, then compare its number with the two zeros under `goals_against` in Step 1.

**You can now** turn an away score the right way round, and explain what a zero total shows and what it misses.

## D09-Q04 · Rank the clubs in each group

### Purpose

**Level:** Intermediate · **You need:** points from D09-Q01 and goal difference from D09-Q03

> "Please send the final 2026 group tables, in the order our rules give. Where clubs are level, I need to see it, and I still need one club in each place." — Head of Competition Operations

The measure is each club's position in its group. An analyst separates two questions here. Which clubs are level on results? And which place does each one take?

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.fixture`, `vl.fixture_result`, `vl.season_entry` and `vl.club`.
- **One row represents** one club in its group.
- **Columns to expect:** `group_code`, `group_position`, `group_rank`, `club_name`, `points`, `goal_difference`, `goals_for`, `draw_order`.

The lot is stored in `vl.season_entry.draw_order`. It is a number from 1 to 4, different for each club in a group.

### Your turn

Rank the clubs in each group by points, goal difference and goals scored. Show a rank that repeats when clubs are level on all three. Beside it, show a position that never repeats, because it also uses the lot. Sort by `group_code` and `group_position`.

<details>
<summary>Hint 1</summary>

If two clubs share second place, what number should the next club have? And if only two may advance, can two clubs share second place?

</details>

<details>
<summary>Hint 2</summary>

First reduce the matches to one row per club in a CTE. Then use `rank()` and `row_number()`, each with `over (partition by ... order by ...)`. Only one of them should see `draw_order`.

</details>

**Check yourself:** you should have 32 rows, and the positions in every group should be 1, 2, 3 and 4. In one group, a rank appears twice.

### Standard solution

```sql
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
```

- `match_side` is the two-sided list, with one row per club per match.
- `standing` reduces it to one row per club, with the three measures the rules need.
- `row_number() over (...)` numbers the clubs 1, 2, 3 and 4. This is a **window function**: it looks across related rows but keeps every row, where `group by` would merge them.
- `partition by entry.group_code` starts the numbering again in each group.
- The `order by` inside the brackets lists the sporting rules in sequence. Points, difference and goals run from high to low. The lot runs from low to high, because 1 is best.
- `rank() over (...)` uses the same rules without the lot. Level clubs share a number, and the next number is skipped.
- The last `order by` sorts the finished list. The ones inside `over` only decide the numbers.

Why show both? `group_rank` reports the results: our three measures could not separate these clubs. `group_position` gives the decision: this club takes the place.

**A common mistake:** using `row_number()` without the lot. It still returns 1, 2, 3 and 4, so the table looks complete. For level clubs, though, PostgreSQL may put either one first, and it may choose differently another day. A club could qualify by accident.

The result may even look right. When this version was tested, Merengues FC still came second in Group D, as the lot says. Nothing in the sort promised that.

To catch it, look for a row where `group_position` and `group_rank` differ. That club is level with the one above it, so something must break the tie. A correct order can be luck, so read the sort as well: end every `row_number()` sort on something unique.

### Overkill solution

```sql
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
```

All these Overkill queries read `vl.v_match_side`, which I tested in D09-Q01. That keeps each step short enough to read.

Step 1 checks `standing` before anything is ranked. It has 32 rows, 32 clubs and eight groups. The points add up to 264, the expected figure from D09-Q01, and the goal differences add up to zero.

<!-- verified-output:D09-Q04:overkill-step-1 -->
| rows_in_step | different_clubs | different_groups | total_points | total_goal_difference |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 32 | 8 | 264 | 0 |

1 row.
<!-- /verified-output -->

Step 2 is the most useful step today. It puts second and third place side by side in each group, by joining the ranked list to itself, which is called a **self-join**. The three gaps show how far apart they were, and `separated_by` names the first rule that split them.

<!-- verified-output:D09-Q04:overkill-step-2 -->
| group_code | second_club_name | third_club_name | points_gap | difference_gap | goals_gap | separated_by |
| --- | --- | --- | ---: | ---: | ---: | --- |
| A | Mørkeblå FC | Schwarzgelben FC | 2 | 0 | 0 | points |
| B | Giallorossi FC | Owls FC | 0 | 7 | -1 | goal difference |
| C | Schwaben FC | Rouge-et-Bleu FC | 2 | -1 | -5 | points |
| D | Merengues FC | Red Devils FC | 0 | 0 | 0 | lot |
| E | Dragões FC | Sang et Or FC | 7 | 9 | 6 | points |
| F | Leões FC | Trots van Zuid FC | 0 | 0 | 1 | goals scored |
| G | Villans FC | Kitrinomavri FC | 6 | 5 | 4 | points |
| H | Gunners FC | Dogues FC | 3 | 5 | 2 | points |

8 rows.
<!-- /verified-output -->

In five groups, points were enough. Read the other three closely, because the season was designed to show each later rule at work:

| Group | Level on | Separated by |
| --- | --- | --- |
| B | Points | Goal difference |
| F | Points and goal difference | Goals scored |
| D | Points, goal difference and goals scored | The lot |

In Group B, look at `goals_gap` too. It is -1, because Owls FC scored one goal more than Giallorossi FC. A later rule can favour the other club, and it does not matter once an earlier rule has decided.

Step 3 is the cross-check. `vl.v_group_standing` is the prepared view that later lessons use, and it applies the rules in its own code. All four counts are 32.

Both versions read `vl.v_match_side`, so this tests the points and the ranking, not the goals. Step 3 of D09-Q01 tested those.

<!-- verified-output:D09-Q04:overkill-step-3 -->
| clubs_in_view | clubs_found_in_mine | same_position | same_figures |
| ---: | ---: | ---: | ---: |
| 32 | 32 | 32 | 32 |

1 row.
<!-- /verified-output -->

The answer shows what a rank means, with no window function. It joins each club to the rivals ahead of it, counts them and adds one. A club with nobody ahead is first.

`(a, b, c) > (x, y, z)` compares the first pair, and moves to the next pair only when the first is level. That is how the tie-break rules work too. The minus sign on `draw_order` turns "lowest is best" into "highest is best", so one comparison covers all four rules.

**What it costs:** three more queries, and a self-join that is harder to read than a window. I would keep the Standard answer at work, with Step 2 beside it for anyone who asks why.

### Verified results

Both answers return 32 rows and eight columns in the same sequence, sorted by `group_code` and `group_position`. The first ten rows cover Groups A and B and the start of C. Scroll to Group D in your own grid to see the repeated rank: 1, 2, 2, 4.

Standard:

<!-- verified-output:D09-Q04:standard -->
| group_code | group_position | group_rank | club_name | points | goal_difference | goals_for | draw_order |
| --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| A | 1 | 1 | Nerazzurri FC | 15 | 7 | 11 | 3 |
| A | 2 | 2 | Mørkeblå FC | 8 | -1 | 7 | 1 |
| A | 3 | 3 | Schwarzgelben FC | 6 | -1 | 7 | 4 |
| A | 4 | 4 | Hirnyky FC | 3 | -5 | 5 | 2 |
| B | 1 | 1 | Blaugrana FC | 13 | 5 | 11 | 4 |
| B | 2 | 2 | Giallorossi FC | 8 | 4 | 7 | 3 |
| B | 3 | 3 | Owls FC | 8 | -3 | 8 | 2 |
| B | 4 | 4 | Roten Bullen FC | 4 | -6 | 5 | 1 |
| C | 1 | 1 | Verdiblancos FC | 12 | 4 | 11 | 1 |
| C | 2 | 2 | Schwaben FC | 10 | 1 | 5 | 2 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D09-Q04:overkill -->
| group_code | group_position | group_rank | club_name | points | goal_difference | goals_for | draw_order |
| --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| A | 1 | 1 | Nerazzurri FC | 15 | 7 | 11 | 3 |
| A | 2 | 2 | Mørkeblå FC | 8 | -1 | 7 | 1 |
| A | 3 | 3 | Schwarzgelben FC | 6 | -1 | 7 | 4 |
| A | 4 | 4 | Hirnyky FC | 3 | -5 | 5 | 2 |
| B | 1 | 1 | Blaugrana FC | 13 | 5 | 11 | 4 |
| B | 2 | 2 | Giallorossi FC | 8 | 4 | 7 | 3 |
| B | 3 | 3 | Owls FC | 8 | -3 | 8 | 2 |
| B | 4 | 4 | Roten Bullen FC | 4 | -6 | 5 | 1 |
| C | 1 | 1 | Verdiblancos FC | 12 | 4 | 11 | 1 |
| C | 2 | 2 | Schwaben FC | 10 | 1 | 5 | 2 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

In seven groups, results alone gave every club its own rank. In Group D, Merengues FC and Red Devils FC have the same points, goal difference and goals scored: all three gaps in Step 2 are zero.

The lot gave second place to Merengues FC. Red Devils FC went out level on every measure that our rules use.

Operations can now answer Red Devils FC with the rule and the number. The lot was drawn before the first match, and `draw_order` holds it for both clubs. The table cannot say which club was better. Results between the two clubs are not part of these rules, so I do not bring them in.

### Could we simplify or skip this?

**You can skip a check for repeated positions if** the last column in the `row_number()` sort is unique within the group. Here it is. The constraint `season_entry_group_lot_uq` refuses two clubs with the same `draw_order` in one group.

**If that were not true,** two level clubs could share a lot, and their positions could swap between runs. There would be no error, only two reports that disagree.

You cannot skip the lot itself. Two clubs can finish level on all three measures, as Group D shows.

### Try one more thing

Build the table as it stood after matchday 3. Add this rule below both `where` lines in `match_side`:

```sql
      and fixture.match_date <= (
          select as_of_date
          from vl.named_date
          where date_code = 'AFTER_MD3'
      )
```

To verify it, compare your positions with the prepared function:

```sql
select
    group_code,
    group_position,
    club_id,
    played,
    points
from vl.group_standing_as_of((
    select as_of_date
    from vl.named_date
    where date_code = 'AFTER_MD3'
))
order by group_code, group_position;
```

Every club should have played three, and both lists should show the same points at each position.

**You can now** rank within a group, and explain when to show a shared rank and when to insist on a unique position.

## D09-Q05 · List the 16 qualifiers

### Purpose

**Level:** Intermediate · **You need:** the ranked table from D09-Q04

> "Which 16 clubs reached the Round of 16 in 2026, and as what: group winner or runner-up? Please confirm that the list matches the bracket we hold." — Head of Competition Operations

The measure is the number of qualifying clubs, two from each group. An analyst checks this list against the bracket, because fixtures, travel and prize money all follow from it.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.fixture`, `vl.fixture_result`, `vl.season_entry`, `vl.club` and `vl.knockout_tie`.
- **One row represents** one club that qualified from its group. In `vl.knockout_tie`, one row represents one pairing, with two clubs on it.
- **Columns to expect:** `group_code`, `group_position`, `bracket_place`, `club_name`, `points`, `goal_difference`, `goals_for`.

A **bracket** is the fixed plan of who meets whom in the knockout rounds. It uses short codes for places: `1A` is the winner of Group A, and `2B` is the runner-up of Group B.

### Your turn

Return the first two clubs in each group, with a `bracket_place` such as `1A`. Sort by `group_code` and `group_position`.

<details>
<summary>Hint 1</summary>

You already have a ranked table. Which of its two numbers guarantees exactly two clubs from each group?

</details>

<details>
<summary>Hint 2</summary>

A window function cannot be used in `where`. Put the ranking in its own CTE, then filter that CTE by position. `concat` joins a number and a letter into one code.

</details>

**Check yourself:** you should have 16 rows, with positions 1 and 2 for each of the eight groups.

### Standard solution

```sql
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
```

- `match_side` and `standing` are the same steps as in D09-Q04.
- `ranked` adds the position. It is a separate step because `where` runs before window functions, so the filter cannot see a number that does not exist yet.
- `where ranked.group_position <= 2` keeps the first two in each group.
- `concat(ranked.group_position, ranked.group_code)` joins its values into one piece of text, such as `1A`.

Read the names from top to bottom: `match_side`, `standing`, `ranked`. Each CTE does one job, so I can stop at any of them and look.

**A common mistake:** filtering on the shared rank, with `rank()` and `<= 2`. It feels right, because second place is second place. In Group D two clubs share rank 2, so three clubs go through, and the list has 17 rows for a bracket with 16 places.

To catch it, count the qualifiers in each group, as Step 1 does below. A rank may repeat, so it cannot promise a fixed number of rows.

### Overkill solution

```sql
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
```

Step 1 counts the clubs that each kind of ranking lets through. Position gives two in every group. Rank gives three in Group D, which would make 17 in all.

<!-- verified-output:D09-Q05:overkill-step-1 -->
| group_code | through_by_position | through_by_rank |
| --- | ---: | ---: |
| A | 2 | 2 |
| B | 2 | 2 |
| C | 2 | 2 |
| D | 2 | 3 |
| E | 2 | 2 |
| F | 2 | 2 |
| G | 2 | 2 |
| H | 2 | 2 |

8 rows.
<!-- /verified-output -->

Step 2 reads the other source. Each Round of 16 pairing holds two clubs on one row. I stack side 1 and side 2 with `union all`, just as I did with home and away. The eight pairings give 16 places and 16 different clubs.

<!-- verified-output:D09-Q05:overkill-step-2 -->
| places_in_bracket | different_places | different_clubs |
| ---: | ---: | ---: |
| 16 | 16 | 16 |

1 row.
<!-- /verified-output -->

Step 3 compares the two lists. `except` returns the rows of the first list that do not appear in the second. I run it in both directions, because each direction finds only one kind of error. Both differences are zero, beside 16 qualifiers.

<!-- verified-output:D09-Q05:overkill-step-3 -->
| qualifiers | missing_from_bracket | extra_in_bracket |
| ---: | ---: | ---: |
| 16 | 0 | 0 |

1 row.
<!-- /verified-output -->

The comparison uses the place as well as the club. The right 16 clubs in the wrong places would still be a wrong bracket.

The answer starts from the bracket and joins the ranked table to it, on both club and place. Every row is therefore confirmed by two sources. If they disagreed, a row would disappear, so read Step 3 before trusting the list.

**What it costs:** three more queries. Steps 1 and 3 are long, because each must build the ranking again. Step 3 is the one to run before publishing, because a wrong participant is harder to correct once the list is out.

### Verified results

Both answers return 16 rows and seven columns in the same sequence, sorted by `group_code` and `group_position`. The first ten rows cover Groups A to E.

Standard:

<!-- verified-output:D09-Q05:standard -->
| group_code | group_position | bracket_place | club_name | points | goal_difference | goals_for |
| --- | ---: | --- | --- | ---: | ---: | ---: |
| A | 1 | 1A | Nerazzurri FC | 15 | 7 | 11 |
| A | 2 | 2A | Mørkeblå FC | 8 | -1 | 7 |
| B | 1 | 1B | Blaugrana FC | 13 | 5 | 11 |
| B | 2 | 2B | Giallorossi FC | 8 | 4 | 7 |
| C | 1 | 1C | Verdiblancos FC | 12 | 4 | 11 |
| C | 2 | 2C | Schwaben FC | 10 | 1 | 5 |
| D | 1 | 1D | Kanaryalar FC | 11 | 0 | 10 |
| D | 2 | 2D | Merengues FC | 8 | 1 | 8 |
| E | 1 | 1E | Reds FC | 13 | 12 | 16 |
| E | 2 | 2E | Dragões FC | 13 | 5 | 9 |

First 10 of 16 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D09-Q05:overkill -->
| group_code | group_position | bracket_place | club_name | points | goal_difference | goals_for |
| --- | ---: | --- | --- | ---: | ---: | ---: |
| A | 1 | 1A | Nerazzurri FC | 15 | 7 | 11 |
| A | 2 | 2A | Mørkeblå FC | 8 | -1 | 7 |
| B | 1 | 1B | Blaugrana FC | 13 | 5 | 11 |
| B | 2 | 2B | Giallorossi FC | 8 | 4 | 7 |
| C | 1 | 1C | Verdiblancos FC | 12 | 4 | 11 |
| C | 2 | 2C | Schwaben FC | 10 | 1 | 5 |
| D | 1 | 1D | Kanaryalar FC | 11 | 0 | 10 |
| D | 2 | 2D | Merengues FC | 8 | 1 | 8 |
| E | 1 | 1E | Reds FC | 13 | 12 | 16 |
| E | 2 | 2E | Dragões FC | 13 | 5 | 9 |

First 10 of 16 rows.
<!-- /verified-output -->

### What it means

Each row gives a club its place in the next round. Our bracket sends `1C` to meet `2D`, so Verdiblancos FC plays Merengues FC, and the group winner has the second leg at home. Operations can confirm fixtures and travel from this list, and finance knows which clubs have earned the qualification award.

This is why the tie-breaks must be fixed before the first match. If the league chose a rule after seeing Group D, it would be choosing the club. A documented rule gives the same 16 clubs to everyone who applies it to the same results.

The list says who qualified, not how the groups compare. Dragões FC came second in Group E with 13 points, and Kanaryalar FC won Group D with 11. Each group is its own contest.

### Could we simplify or skip this?

**You can skip the ranking and read `vl.v_group_standing` with `group_position <= 2` if** the prepared view follows the same rules. Step 3 of D09-Q04 showed that it agrees with mine. The installation check `knockout_participants_proved` goes further: it works out every knockout side from the results and compares it with the stored club.

**If that were not true,** the bracket could hold a club that did not qualify. No constraint checks for that: the foreign keys `knockout_tie_side_1_fk` and `knockout_tie_side_2_fk` only require a club that entered the season. Keep the comparison whenever results or the bracket are loaded again.

### Try one more thing

Change `<= 2` to `= 3` in the Standard answer to see the clubs that just missed out. To verify it, check that you have eight rows, one from each group. Then find the Group D club, and compare its three measures with the runner-up's.

**You can now** pick a fixed number of rows from each group, and explain why the list must be checked in both directions.

## Reflection

Today the scores of 96 matches became 192 rows, then 32 clubs, then 16 qualifiers. The habit I am keeping is to give each change of grain its own named step. I also want to know its row count before I move on.

Before you close DBeaver, explain to someone, or write down, why the runner-up in Group D went through. Then say why `rank()` alone could not tell you.

**Optional next action:** run Step 2 of D09-Q04 again and pick a group other than B, D or F. Say in one sentence what separated second from third.

## Next: Day 10

Next I put financial and sporting performance side by side: which clubs earn the most, which spend the most, and who moved up since last year. `rank` returns, beside other window functions such as `dense_rank` and `lag`. Nothing needs resetting before you start.
