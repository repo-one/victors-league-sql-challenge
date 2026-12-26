# Day 06 · Fixtures and match results

The operations desk of the Victors League wants a match list that people can read. The database stores a match as a row of numbers: this club at home, that club away, this stadium. Today I turn those numbers into names and scores, and I check after every join that no match has vanished or appeared twice.

[SQL for today](day-06.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

**Phase 2 starts here.** In Phase 1, prepared views did most of the combining for me. From today I join the tables myself. The exercises move from Beginner to Intermediate, and each one still has a Standard answer that is enough on its own.

## Objective

By the end of today you can join one table to another, join the same table twice, and keep rows that have no partner. You can also show that a join did not change the number of matches.

## One-minute recap

On [Day 05](day-05.md) I built the first financial snapshot. Four ideas from it come back today:

- A look-up is a subquery that brings back one value for each row, such as the club name in D05-Q01. A join brings whole rows together.
- `group by` makes one row for each group, and `count` works inside that group.
- `case` turns a condition into a label, as it did in the snapshot in D05-Q05.
- An unknown amount is not a zero. The same care applies today to a match with no score.

From Day 01, keep the grain in mind: what one row represents. Every join today is a chance to change it by accident.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-06.sql](day-06.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.fixture
order by fixture_id
limit 5;
```

You should see five matches, one on each row. Find `home_club_id` and `away_club_id`. They hold numbers, and D06-Q02 turns them into names.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. From today, Overkill also counts the rows before and after a join.

| Exercise | Jump to an answer |
| --- | --- |
| [D06-Q01 · Show the fixture register](#d06-q01--show-the-fixture-register) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D06-Q02 · Add home and away club names](#d06-q02--add-home-and-away-club-names) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D06-Q03 · List fixtures as of an earlier date](#d06-q03--list-fixtures-as-of-an-earlier-date) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D06-Q04 · Report scores, aggregates and shootouts](#d06-q04--report-scores-aggregates-and-shootouts) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D06-Q05 · Count each club's completed matches](#d06-q05--count-each-clubs-completed-matches) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D06-Q01 · Show the fixture register

### Purpose

**Level:** Intermediate · **You need:** choosing columns and sorting, from Day 01

> "Please send me every fixture of the 2026 season in kick-off order, with its stage, its time and the ID numbers. I'll match it against our venue bookings." — Fixtures Coordinator

The measure is the number of fixtures. An analyst starts with the register as it is stored, because every later report about matches should agree with it.

### Before you start

- **Data:** the clean installed database, with the 2026 season completed.
- **Open:** `vl.fixture`.
- **One row represents** one match. A knockout tie over two matches is two rows.
- **Columns to expect:** `fixture_id`, `stage_code`, `group_code`, `matchday`, `tie_id`, `leg_no`, `kickoff_london`, `home_club_id`, `away_club_id`, `stadium_id`.

### Your turn

Return every fixture with those ten columns. Show the kick-off in London time, and sort by kick-off and then by `fixture_id`.

<details>
<summary>Hint 1</summary>

Many matches kick off at the same moment. Which column can settle the order between them?

</details>

<details>
<summary>Hint 2</summary>

Everything is in one table, so you need no join. Write `kickoff_at at time zone 'Europe/London'` and give the result a heading.

</details>

**Check yourself:** the season has 96 group matches and 29 knockout matches, so you should have 125 rows.

### Standard solution

```sql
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
```

- `from vl.fixture` reads the table at its **native grain**, which is the level of detail it is stored at. Here that is one match.
- `kickoff_at at time zone 'Europe/London'` shows the time on a London clock, wherever your computer is.
- `order by kickoff_at, fixture_id` sorts by time. The ID then fixes the order of matches that start together.

Some columns are empty on purpose. A group match has a `group_code` and a `matchday`. A knockout match has a `tie_id` and a `leg_no` instead. A **tie** is one knockout pairing, and a **leg** is one of its matches.

**A common mistake:** showing `kickoff_at` as it comes. The value is right, but the display follows the time zone of your connection. A colleague abroad can then see a different hour for the same match. To catch it, put two clocks side by side for one match before the clocks change and one after:

```sql
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.kickoff_at at time zone 'UTC' as kickoff_utc,
    fixture.kickoff_at at time zone 'Europe/London' as kickoff_london
from vl.fixture as fixture
where fixture.fixture_id in (1080, 1096)
order by fixture.fixture_id;
```

The London column should show 20:00 on both rows, because every match in this season starts at 20:00 in London.

### Overkill solution

```sql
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
```

Step 1 counts the rows, then counts each different `fixture_id` once. Both numbers are 125, so one row really is one match.

<!-- verified-output:D06-Q01:overkill-step-1 -->
| rows_in_register | different_fixtures |
| ---: | ---: |
| 125 | 125 |

1 row.
<!-- /verified-output -->

Step 2 counts the matches at each stage and shows the first and last date. The counts agree with the format: eight groups of 12 make 96, then 16, 8, 4 and 1.

<!-- verified-output:D06-Q01:overkill-step-2 -->
| stage_code | fixtures | first_date | last_date |
| --- | ---: | --- | --- |
| GROUP | 96 | 2026-09-01 | 2026-10-28 |
| R16 | 16 | 2026-11-03 | 2026-11-11 |
| QF | 8 | 2026-11-17 | 2026-11-25 |
| SF | 4 | 2026-12-01 | 2026-12-09 |
| FINAL | 1 | 2026-12-19 | 2026-12-19 |

5 rows.
<!-- /verified-output -->

Step 3 compares two clocks. UTC never changes for summer time, so the match on 21 October starts at 19:00 there and at 20:00 in London. By 28 October the clocks have gone back, and both show 20:00.

<!-- verified-output:D06-Q01:overkill-step-3 -->
| fixture_id | match_date | kickoff_utc | kickoff_london |
| ---: | --- | --- | --- |
| 1080 | 2026-10-21 | 2026-10-21 19:00:00 | 2026-10-21 20:00:00 |
| 1096 | 2026-10-28 | 2026-10-28 20:00:00 | 2026-10-28 20:00:00 |

2 rows.
<!-- /verified-output -->

The answer is the same query with every column qualified. That starts to matter in the next exercise, where one table appears twice and its column names appear twice too.

**What it costs:** three more queries. Step 2 is the one I would keep, because a missing match shows up as a wrong count beside the right stage.

### Verified results

Both answers return 125 rows and ten columns in the same sequence, sorted by kick-off and then `fixture_id`. The tables below show the first ten, which are all group matches.

Standard:

<!-- verified-output:D06-Q01:standard -->
| fixture_id | stage_code | group_code | matchday | tie_id | leg_no | kickoff_london | home_club_id | away_club_id | stadium_id |
| ---: | --- | --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| 1001 | GROUP | A | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 407 | 308 | 407 |
| 1002 | GROUP | A | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 105 | 201 | 105 |
| 1003 | GROUP | B | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 305 | 408 | 305 |
| 1004 | GROUP | B | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 202 | 108 | 202 |
| 1005 | GROUP | C | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 208 | 403 | 208 |
| 1006 | GROUP | C | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 304 | 103 | 304 |
| 1007 | GROUP | D | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 401 | 102 | 401 |
| 1008 | GROUP | D | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 206 | 307 | 206 |
| 1009 | GROUP | E | 1 | [NULL] | [NULL] | 2026-09-02 20:00:00 | 205 | 406 | 205 |
| 1010 | GROUP | E | 1 | [NULL] | [NULL] | 2026-09-02 20:00:00 | 104 | 306 | 104 |

First 10 of 125 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D06-Q01:overkill -->
| fixture_id | stage_code | group_code | matchday | tie_id | leg_no | kickoff_london | home_club_id | away_club_id | stadium_id |
| ---: | --- | --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| 1001 | GROUP | A | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 407 | 308 | 407 |
| 1002 | GROUP | A | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 105 | 201 | 105 |
| 1003 | GROUP | B | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 305 | 408 | 305 |
| 1004 | GROUP | B | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 202 | 108 | 202 |
| 1005 | GROUP | C | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 208 | 403 | 208 |
| 1006 | GROUP | C | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 304 | 103 | 304 |
| 1007 | GROUP | D | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 401 | 102 | 401 |
| 1008 | GROUP | D | 1 | [NULL] | [NULL] | 2026-09-01 20:00:00 | 206 | 307 | 206 |
| 1009 | GROUP | E | 1 | [NULL] | [NULL] | 2026-09-02 20:00:00 | 205 | 406 | 205 |
| 1010 | GROUP | E | 1 | [NULL] | [NULL] | 2026-09-02 20:00:00 | 104 | 306 | 104 |

First 10 of 125 rows.
<!-- /verified-output -->

### What it means

Read the first row across. Fixture 1001 is a group A match on matchday 1. It starts at 20:00 on 1 September 2026, and brings club 308 to club 407 at stadium 407. The coordinator can match it to a booking by `stadium_id` and time. A booking with no fixture, or a fixture with no booking, needs a phone call.

The register counts matches. It does not count pairings: the Round of 16 has 16 fixtures in Step 2 but only eight ties, because each tie has two legs. It also shows IDs, which suit a system better than a reader.

### Could we simplify or skip this?

**You can skip Step 1 if** the database refuses a repeated `fixture_id`. This one does, because `fixture_id` is the primary key of `vl.fixture`. PostgreSQL keeps a primary key unique and never NULL.

**If that were not true,** a match loaded twice could be counted twice in any report built on this table. The key does not prove that all the matches were loaded, so keep the count by stage after any reload.

### Try one more thing

Show only the quarter-finals by adding `where stage_code = 'QF'` before `order by`. To verify it, check that you have eight rows, and that each `tie_id` appears twice.

**You can now** read a table at its native grain, and explain why 16 fixtures can be eight ties.

## D06-Q02 · Add home and away club names

### Purpose

**Level:** Intermediate · **You need:** the register from D06-Q01, and aliases from Day 01

> "I can't read out club numbers at the briefing. Can I have the 2026 fixture list with the home and away names, in date order?" — Matchday Communications Officer

The measure is still the number of fixtures, now with a name for each side. An analyst does this to nearly every table of IDs before anyone else sees it.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.fixture` and `vl.club`.
- **One row represents** one match in `vl.fixture` and in the answer. In `vl.club`, one row represents one club.
- **Columns to expect:** `fixture_id`, `match_date`, `stage_code`, `home_club_name`, `away_club_name`.

### Your turn

Return one row for each fixture with both club names, sorted by `match_date` and then `fixture_id`.

<details>
<summary>Hint 1</summary>

Pick one fixture and find its two club names by hand in `vl.club`. How many times did you look in that table?

</details>

<details>
<summary>Hint 2</summary>

Join `vl.club` once for the home side and once for the away side. Give each copy its own alias, and match `club_id` to a different fixture column each time.

</details>

**Check yourself:** you should still have 125 rows. No row should show the same club twice.

### Standard solution

```sql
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
```

- `inner join vl.club as home_club` places a club row beside each fixture row. A **join** combines rows from two tables, and an **inner join** keeps only the rows that find a match.
- `on home_club.club_id = fixture.home_club_id` is the matching rule: the club whose ID is in the home column.
- The second join reads the same table again, and matches it to `away_club_id`.
- `home_club.club_name as home_club_name` takes the name from the first copy, and `away_club.club_name` takes it from the second.

There is only one club table. The aliases let it play two roles in one query. Without them, PostgreSQL could not tell which `club_name` I mean, and it refuses to use the same table name twice.

**A common mistake:** copying the first join and forgetting to change the column after the `=` operator.

```sql
select
    fixture.fixture_id,
    home_club.club_name as home_club_name,
    away_club.club_name as away_club_name
from vl.fixture as fixture
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.home_club_id
order by fixture.fixture_id;
```

There is no error, and the row count is still 125. On every row, the home club is simply playing itself. To catch it, count the rows where both names match, as Step 4 does below. Use your own `on` lines in that check, and expect zero.

### Overkill solution

```sql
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
```

Steps 1 to 3 count the rows before the joins, after the first one and after both. A join can remove rows that find no partner, or repeat rows that find several. A steady row count is not quite enough, because one lost row and one repeated row would cancel out. Step 3 therefore counts the different fixtures too. All the numbers are 125, so neither has happened.

Step 1, before the joins:

<!-- verified-output:D06-Q02:overkill-step-1 -->
| rows_before_joins |
| ---: |
| 125 |

1 row.
<!-- /verified-output -->

Step 2, after the home join:

<!-- verified-output:D06-Q02:overkill-step-2 -->
| rows_after_home_join |
| ---: |
| 125 |

1 row.
<!-- /verified-output -->

Step 3, after both joins, with the number of different fixtures beside it:

<!-- verified-output:D06-Q02:overkill-step-3 -->
| rows_after_both_joins | different_fixtures |
| ---: | ---: |
| 125 | 125 |

1 row.
<!-- /verified-output -->

Step 4 is the check from the last section. A row count cannot see a wrong name, so this asks a separate question. The answer is zero, as it should be.

<!-- verified-output:D06-Q02:overkill-step-4 -->
| clubs_playing_themselves |
| ---: |
| 0 |

1 row.
<!-- /verified-output -->

The answer adds one name at a time. `with fixture_with_home as (...)` gives a query a name, so that the next part can read it like a table. This is called a **common table expression**, or CTE. Its grain is one row per fixture, and I can run the inside on its own to look at it.

**What it costs:** four more queries, and a longer answer to maintain. For two simple joins I would keep the Standard answer, plus Steps 3 and 4.

### Verified results

Both answers return 125 rows and five columns in the same sequence, sorted by `match_date` and then `fixture_id`. The tables below show the first ten.

Standard:

<!-- verified-output:D06-Q02:standard -->
| fixture_id | match_date | stage_code | home_club_name | away_club_name |
| ---: | --- | --- | --- | --- |
| 1001 | 2026-09-01 | GROUP | Mørkeblå FC | Hirnyky FC |
| 1002 | 2026-09-01 | GROUP | Nerazzurri FC | Schwarzgelben FC |
| 1003 | 2026-09-01 | GROUP | Roten Bullen FC | Owls FC |
| 1004 | 2026-09-01 | GROUP | Giallorossi FC | Blaugrana FC |
| 1005 | 2026-09-01 | GROUP | Verdiblancos FC | Schwaben FC |
| 1006 | 2026-09-01 | GROUP | Partenopei FC | Rouge-et-Bleu FC |
| 1007 | 2026-09-01 | GROUP | Sešívaní FC | Merengues FC |
| 1008 | 2026-09-01 | GROUP | Red Devils FC | Kanaryalar FC |
| 1009 | 2026-09-02 | GROUP | Dragões FC | Sang et Or FC |
| 1010 | 2026-09-02 | GROUP | Reds FC | Submarino FC |

First 10 of 125 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D06-Q02:overkill -->
| fixture_id | match_date | stage_code | home_club_name | away_club_name |
| ---: | --- | --- | --- | --- |
| 1001 | 2026-09-01 | GROUP | Mørkeblå FC | Hirnyky FC |
| 1002 | 2026-09-01 | GROUP | Nerazzurri FC | Schwarzgelben FC |
| 1003 | 2026-09-01 | GROUP | Roten Bullen FC | Owls FC |
| 1004 | 2026-09-01 | GROUP | Giallorossi FC | Blaugrana FC |
| 1005 | 2026-09-01 | GROUP | Verdiblancos FC | Schwaben FC |
| 1006 | 2026-09-01 | GROUP | Partenopei FC | Rouge-et-Bleu FC |
| 1007 | 2026-09-01 | GROUP | Sešívaní FC | Merengues FC |
| 1008 | 2026-09-01 | GROUP | Red Devils FC | Kanaryalar FC |
| 1009 | 2026-09-02 | GROUP | Dragões FC | Sang et Or FC |
| 1010 | 2026-09-02 | GROUP | Reds FC | Submarino FC |

First 10 of 125 rows.
<!-- /verified-output -->

### What it means

Each row can now be read aloud. The first one says that on 1 September 2026, Mørkeblå FC hosts Hirnyky FC. In D06-Q01 the same match was 407 against 308. The communications officer can write the briefing without looking up a club number.

The last of the 125 rows, beyond the ten shown here, needs care. It is the final, which is played at a neutral ground. Its "home" club is only the side named first. Do not tell anyone that the club is hosting the match.

### Could we simplify or skip this?

**You can skip the row counts if** every ID in the fixture finds exactly one club. This database guarantees it:

- `club_id` is the primary key of `vl.club`, so an ID never finds two clubs.
- `home_club_id` and `away_club_id` are `not null`.
- The foreign keys `fixture_home_entry_fk` and `fixture_away_entry_fk` tie both to `vl.season_entry`, and `season_entry_club_id_fk` ties that to `vl.club`.

**If that were not true,** a fixture with an unknown club would disappear from an inner join, with no error. Keep the counts when you join tables from a file or another system. Keep Step 4 whenever you copy a join, because no constraint can check your `on` line.

### Try one more thing

Add `home_club.city as home_club_city` after the home name. To verify it, check that you still have 125 rows, and compare one city with `vl.club`. For the final, that city is the club's own and not the venue's.

**You can now** join one table twice, and explain what each alias stands for.

## D06-Q03 · List fixtures as of an earlier date

### Purpose

**Level:** Intermediate · **You need:** two joins from D06-Q02, and `case` from Day 05

> "Show me the 2026 group schedule as it stood after matchday 3. I need the scores we had by then, and the matches still to come." — Head of Competition Operations

The measure is the number of group fixtures, split into completed and scheduled. An analyst rebuilds an earlier view like this to explain a decision that was made at the time.

### Before you start

- **Data:** the clean installed database. The whole season is stored, so later scores must be hidden by the query.
- **Open:** `vl.fixture`, `vl.fixture_result`, `vl.club` and `vl.named_date`. The date is the one stored under the code `AFTER_MD3`.
- **One row represents** one group match, whether or not it had been played by that date.
- **Columns to expect:** `fixture_id`, `match_date`, `group_code`, `home_club_name`, `away_club_name`, `home_goals`, `away_goals`, `status_on_date`.

### Your turn

List all the group fixtures, sorted by `match_date` and then `fixture_id`. Show the score only if the match was played on or before the `AFTER_MD3` date. Label each row `completed` or `scheduled` as of that date.

<details>
<summary>Hint 1</summary>

What should a match in October look like in this list: a missing row, or a row with an empty score?

</details>

<details>
<summary>Hint 2</summary>

Use `left join` for the results, and put the date rule in the `on` clause beside the ID rule. `case when result.fixture_id is null` then tells you which matches found no result.

</details>

**Check yourself:** you should have all 96 group fixtures. Three of the six matchdays are complete, so half of them should have a score.

### Standard solution

```sql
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
```

- `left join vl.fixture_result` keeps every row on its left, the fixtures. A **left join** fills the columns from the right-hand table with NULL when nothing matches.
- `on result.fixture_id = fixture.fixture_id` finds the result of this match.
- `and fixture.match_date <= (...)` accepts the result only if the match had been played by the date. The subquery reads that date from `vl.named_date`.
- `case when result.fixture_id is null` labels the fixtures that found no eligible result.
- `where fixture.stage_code = 'GROUP'` limits the fixtures, not the results.

I do not use the stored `fixture_status` here. It describes the finished season, in which every match is completed. The question is about September.

**A common mistake:** moving the date rule from `on` to `where`. The `on` clause decides which results may join. The `where` clause runs afterwards and removes whole rows, so every scheduled match disappears. What remains is a tidy list with a score on every line. To catch it, count the fixtures before the join and after it:

```sql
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
```

`rows_after_join` should be 96. With the date rule in `where`, it falls to 48.

### Overkill solution

```sql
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
```

Step 1 shows the date I am using, 30 September 2026, and what it stands for.

<!-- verified-output:D06-Q03:overkill-step-1 -->
| date_code | as_of_date | description |
| --- | --- | --- |
| AFTER_MD3 | 2026-09-30 | Halfway through the group stage |

1 row.
<!-- /verified-output -->

Step 2 counts the group fixtures before any result is joined.

<!-- verified-output:D06-Q03:overkill-step-2 -->
| rows_before_join |
| ---: |
| 96 |

1 row.
<!-- /verified-output -->

Step 3 counts again after the left join. `count(result.fixture_id)` skips NULL, so it counts only the fixtures that found a result. The first two numbers match the 96 in Step 2, and the last two add up to it: 48 and 48.

<!-- verified-output:D06-Q03:overkill-step-3 -->
| rows_after_join | different_fixtures | fixtures_with_result | fixtures_without_result |
| ---: | ---: | ---: | ---: |
| 96 | 96 | 48 | 48 |

1 row.
<!-- /verified-output -->

Step 4 looks at the unmatched rows. `where result.fixture_id is null` keeps the fixtures that found nothing, which is called an **anti-join**. All six dates are in October, after the date in Step 1.

<!-- verified-output:D06-Q03:overkill-step-4 -->
| match_date | fixtures_waiting |
| --- | ---: |
| 2026-10-13 | 8 |
| 2026-10-14 | 8 |
| 2026-10-20 | 8 |
| 2026-10-21 | 8 |
| 2026-10-27 | 8 |
| 2026-10-28 | 8 |

6 rows.
<!-- /verified-output -->

The answer takes a second route. `vl.fixture_as_of` is a **function**: a saved query that needs an input, here a date. It returns the fixture list as it looked at the end of that day. The double brackets are deliberate: the outer pair belongs to the function, and the inner pair to the subquery.

**What it costs:** four more queries and a CTE. The function makes the answer safer to reuse, but it hides the date rule from the reader.

### Verified results

Both answers return 96 rows and eight columns in the same sequence, sorted by `match_date` and then `fixture_id`. The first ten rows are early matches, so they all have a score. Step 4 counts the matches without one, date by date.

Standard:

<!-- verified-output:D06-Q03:standard -->
| fixture_id | match_date | group_code | home_club_name | away_club_name | home_goals | away_goals | status_on_date |
| ---: | --- | --- | --- | --- | ---: | ---: | --- |
| 1001 | 2026-09-01 | A | Mørkeblå FC | Hirnyky FC | 2 | 1 | completed |
| 1002 | 2026-09-01 | A | Nerazzurri FC | Schwarzgelben FC | 4 | 2 | completed |
| 1003 | 2026-09-01 | B | Roten Bullen FC | Owls FC | 1 | 2 | completed |
| 1004 | 2026-09-01 | B | Giallorossi FC | Blaugrana FC | 0 | 0 | completed |
| 1005 | 2026-09-01 | C | Verdiblancos FC | Schwaben FC | 1 | 0 | completed |
| 1006 | 2026-09-01 | C | Partenopei FC | Rouge-et-Bleu FC | 0 | 3 | completed |
| 1007 | 2026-09-01 | D | Sešívaní FC | Merengues FC | 1 | 1 | completed |
| 1008 | 2026-09-01 | D | Red Devils FC | Kanaryalar FC | 2 | 3 | completed |
| 1009 | 2026-09-02 | E | Dragões FC | Sang et Or FC | 2 | 0 | completed |
| 1010 | 2026-09-02 | E | Reds FC | Submarino FC | 7 | 1 | completed |

First 10 of 96 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D06-Q03:overkill -->
| fixture_id | match_date | group_code | home_club_name | away_club_name | home_goals | away_goals | status_on_date |
| ---: | --- | --- | --- | --- | ---: | ---: | --- |
| 1001 | 2026-09-01 | A | Mørkeblå FC | Hirnyky FC | 2 | 1 | completed |
| 1002 | 2026-09-01 | A | Nerazzurri FC | Schwarzgelben FC | 4 | 2 | completed |
| 1003 | 2026-09-01 | B | Roten Bullen FC | Owls FC | 1 | 2 | completed |
| 1004 | 2026-09-01 | B | Giallorossi FC | Blaugrana FC | 0 | 0 | completed |
| 1005 | 2026-09-01 | C | Verdiblancos FC | Schwaben FC | 1 | 0 | completed |
| 1006 | 2026-09-01 | C | Partenopei FC | Rouge-et-Bleu FC | 0 | 3 | completed |
| 1007 | 2026-09-01 | D | Sešívaní FC | Merengues FC | 1 | 1 | completed |
| 1008 | 2026-09-01 | D | Red Devils FC | Kanaryalar FC | 2 | 3 | completed |
| 1009 | 2026-09-02 | E | Dragões FC | Sang et Or FC | 2 | 0 | completed |
| 1010 | 2026-09-02 | E | Reds FC | Submarino FC | 7 | 1 | completed |

First 10 of 96 rows.
<!-- /verified-output -->

### What it means

A row with an empty score is a match that had not been played by that date. Step 4 shows 48 of them, eight on each of six dates from 13 to 28 October. The Head of Competition Operations can see that half of the group stage was left, and which dates still needed officials and stewards.

An empty score is not 0–0. Fixture 1004, Giallorossi FC against Blaugrana FC, was goalless, so it has two zeros and the label `completed`. The list also stops at the end of a day, so it cannot show the position at half-time on a match night.

### Could we simplify or skip this?

**You can skip the hand-built date rule if** you trust `vl.fixture_as_of`. Its definition is in [07_views_and_functions.sql](../database/07_views_and_functions.sql), and it uses the same date rule: a match counts from its `match_date`. The matching answers show that the two agree for this date. One difference remains. The function sets the label from the date alone, while my query also needs a result to exist. Here every match has one, as the installation check `every_match_has_result_and_attendance` confirms.

**If the function used another rule,** the matches played on the date itself could change label, with no error to explain it. Read the definition once before you rely on it.

You can also skip the check for repeated fixtures. `fixture_id` is the primary key of `vl.fixture_result`, so a match can never find two results.

### Try one more thing

Ask for the completed matches only, by changing `left join` to `inner join`. To verify it, check that you have 48 rows and that every label says `completed`.

**You can now** keep rows that have no match, and explain the difference between a rule in `on` and a rule in `where`.

## D06-Q04 · Report scores, aggregates and shootouts

### Purpose

**Level:** Intermediate · **You need:** `inner join` from D06-Q02, and `left join` from D06-Q03

> "I need the full 2026 results report, latest match first. Show both clubs and the score. Where a tie was settled over two legs, or on penalties, show that too, but keep the numbers apart." — Head of Results and Records

The measure is goals, at two levels: in one match, and across a tie. An analyst keeps them in separate columns so that nobody adds them together.

### Before you start

- **Data:** the clean installed database, with the season completed.
- **Open:** `vl.fixture`, `vl.fixture_result`, `vl.club` and `vl.v_knockout_tie_result`.
- **One row represents** one match in the answer. In `vl.v_knockout_tie_result`, one row represents one tie.
- **Columns to expect:** `fixture_id`, `match_date`, `stage_code`, `leg_no`, `home_club_name`, `home_goals`, `away_goals`, `away_club_name`, `home_aggregate`, `away_aggregate`, `home_shootout`, `away_shootout`.

The **aggregate** is the total of a club's goals over the two legs of a tie. This is the football word, not the kind of function from D03-Q01. A **shootout** is a series of penalties that settles a tie or a final when the goals are level. There is no extra time in this competition. Not every match has an aggregate or a shootout:

| Stage | Score | Aggregate | Shootout |
| --- | --- | --- | --- |
| Group | Always | Never | Never |
| Round of 16, quarter-final, semi-final | Always | On the second leg | On the second leg, if the aggregate is level |
| Final | Always | Never, because it is one match | If the score is level |

### Your turn

Return every match with both club names and its score. Add the aggregate on second legs only, and the shootout where there was one. Sort by `match_date`, latest first, and then by `fixture_id`.

<details>
<summary>Hint 1</summary>

A tie has one aggregate but two matches. On which of the two rows is the aggregate final?

</details>

<details>
<summary>Hint 2</summary>

Join the tie view with `left join`, so that group matches stay. Match on `tie_id`, and add `fixture.leg_no = 2` to the `on` clause.

</details>

**Check yourself:** you should have 125 rows. The final should have a score, no aggregate, and a shootout if the score is level.

### Standard solution

```sql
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
```

- `inner join vl.fixture_result` adds the score. A match with no result would be left out, which is right for a results report.
- The two joins to `vl.club` are the ones from D06-Q02.
- `left join vl.v_knockout_tie_result as tie` adds the aggregate where there is one, and keeps the other matches.
- `and fixture.leg_no = 2` allows the aggregate only on the second leg.
- `tie.side_1_goals as home_aggregate` works because side 1 of a tie always hosts the second leg.
- `home_shootout` comes from the result and stays in its own column. It is never part of the goals.

**A common mistake:** joining the tie on `tie_id` alone. Each two-leg tie then finds both of its matches, and the aggregate appears twice. On the first leg it is also the wrong way round, because side 1 is the away club there. Even the final gains an aggregate, although it is one match. The row count is still 125, so it does not reveal the mistake. To catch it, count the aggregates at each stage:

```sql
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
```

Each two-leg stage should have an aggregate on half of its rows. The final should have none.

### Overkill solution

```sql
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
```

Step 1 follows the row count through the joins, in one row. Each query in brackets returns one number. All four are 125, so no join changed the total.

<!-- verified-output:D06-Q04:overkill-step-1 -->
| fixtures | rows_after_results | rows_after_names | rows_after_aggregates |
| ---: | ---: | ---: | ---: |
| 125 | 125 | 125 | 125 |

1 row.
<!-- /verified-output -->

Step 2 counts the filled fields at each stage, so I can compare them with the table of stages at the start of this exercise. `rows_without_aggregate` counts the rows that only a left join keeps: 111 of the 125.

<!-- verified-output:D06-Q04:overkill-step-2 -->
| stage_code | rows_with_score | rows_with_aggregate | rows_without_aggregate | rows_with_shootout |
| --- | ---: | ---: | ---: | ---: |
| GROUP | 96 | 0 | 96 | 0 |
| R16 | 16 | 8 | 8 | 1 |
| QF | 8 | 4 | 4 | 0 |
| SF | 4 | 2 | 2 | 0 |
| FINAL | 1 | 0 | 1 | 1 |

5 rows.
<!-- /verified-output -->

Step 3 lists the two matches with a shootout. Fixture 2010 is a second leg, and its aggregate is level at 1–1. The final has no aggregate, and its score is level at 1–1.

<!-- verified-output:D06-Q04:overkill-step-3 -->
| fixture_id | stage_code | leg_no | home_goals | away_goals | home_aggregate | away_aggregate | home_shootout | away_shootout |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 2010 | R16 | 2 | 0 | 0 | 1 | 1 | 4 | 3 |
| 5001 | FINAL | 1 | 1 | 1 | [NULL] | [NULL] | 1 | 3 |

2 rows.
<!-- /verified-output -->

The answer adds up each aggregate itself, without the view. The CTE `tie_aggregate` has one row per second leg, and reads `vl.fixture` twice: once as `second_leg` and once as `first_leg`. The clubs swap ends between legs. So the home club's total is its home goals now, plus its away goals from the first leg.

**What it costs:** three more queries, and a CTE that reads two tables twice each. In return, the aggregate no longer depends on which club the view calls side 1.

### Verified results

Both answers return 125 rows and twelve columns in the same sequence, sorted by `match_date` with the latest first, and then `fixture_id`. The tables below show the first ten: the final, both legs of the semi-finals, and five quarter-final matches.

Standard:

<!-- verified-output:D06-Q04:standard -->
| fixture_id | match_date | stage_code | leg_no | home_club_name | home_goals | away_goals | away_club_name | home_aggregate | away_aggregate | home_shootout | away_shootout |
| ---: | --- | --- | ---: | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 5001 | 2026-12-19 | FINAL | 1 | Giallorossi FC | 1 | 1 | Villans FC | [NULL] | [NULL] | 1 | 3 |
| 4004 | 2026-12-09 | SF | 2 | Blaugrana FC | 1 | 3 | Villans FC | 2 | 4 | [NULL] | [NULL] |
| 4003 | 2026-12-08 | SF | 2 | Giallorossi FC | 2 | 0 | Gunners FC | 3 | 0 | [NULL] | [NULL] |
| 4002 | 2026-12-02 | SF | 1 | Villans FC | 1 | 1 | Blaugrana FC | [NULL] | [NULL] | [NULL] | [NULL] |
| 4001 | 2026-12-01 | SF | 1 | Gunners FC | 0 | 1 | Giallorossi FC | [NULL] | [NULL] | [NULL] | [NULL] |
| 3007 | 2026-11-25 | QF | 2 | Blaugrana FC | 2 | 0 | Kanaryalar FC | 3 | 1 | [NULL] | [NULL] |
| 3008 | 2026-11-25 | QF | 2 | Dragões FC | 2 | 2 | Villans FC | 3 | 5 | [NULL] | [NULL] |
| 3005 | 2026-11-24 | QF | 2 | Giallorossi FC | 1 | 1 | Verdiblancos FC | 2 | 1 | [NULL] | [NULL] |
| 3006 | 2026-11-24 | QF | 2 | Reds FC | 1 | 1 | Gunners FC | 1 | 2 | [NULL] | [NULL] |
| 3003 | 2026-11-18 | QF | 1 | Kanaryalar FC | 1 | 1 | Blaugrana FC | [NULL] | [NULL] | [NULL] | [NULL] |

First 10 of 125 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D06-Q04:overkill -->
| fixture_id | match_date | stage_code | leg_no | home_club_name | home_goals | away_goals | away_club_name | home_aggregate | away_aggregate | home_shootout | away_shootout |
| ---: | --- | --- | ---: | --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| 5001 | 2026-12-19 | FINAL | 1 | Giallorossi FC | 1 | 1 | Villans FC | [NULL] | [NULL] | 1 | 3 |
| 4004 | 2026-12-09 | SF | 2 | Blaugrana FC | 1 | 3 | Villans FC | 2 | 4 | [NULL] | [NULL] |
| 4003 | 2026-12-08 | SF | 2 | Giallorossi FC | 2 | 0 | Gunners FC | 3 | 0 | [NULL] | [NULL] |
| 4002 | 2026-12-02 | SF | 1 | Villans FC | 1 | 1 | Blaugrana FC | [NULL] | [NULL] | [NULL] | [NULL] |
| 4001 | 2026-12-01 | SF | 1 | Gunners FC | 0 | 1 | Giallorossi FC | [NULL] | [NULL] | [NULL] | [NULL] |
| 3007 | 2026-11-25 | QF | 2 | Blaugrana FC | 2 | 0 | Kanaryalar FC | 3 | 1 | [NULL] | [NULL] |
| 3008 | 2026-11-25 | QF | 2 | Dragões FC | 2 | 2 | Villans FC | 3 | 5 | [NULL] | [NULL] |
| 3005 | 2026-11-24 | QF | 2 | Giallorossi FC | 1 | 1 | Verdiblancos FC | 2 | 1 | [NULL] | [NULL] |
| 3006 | 2026-11-24 | QF | 2 | Reds FC | 1 | 1 | Gunners FC | 1 | 2 | [NULL] | [NULL] |
| 3003 | 2026-11-18 | QF | 1 | Kanaryalar FC | 1 | 1 | Blaugrana FC | [NULL] | [NULL] | [NULL] | [NULL] |

First 10 of 125 rows.
<!-- /verified-output -->

### What it means

Take a second leg and read it from the home club's side. In fixture 3006, Reds FC drew 1–1 at home to Gunners FC. The aggregate is 1 for Reds FC and 2 for Gunners FC, so Gunners FC won the tie although nobody won on the night. The score describes the match, and the aggregate describes the tie. The records team can publish both, because each has its own columns.

A shootout settles a level tie, but it does not add goals. Fixture 2010 in Step 3 stays 0–0 on the night and 1–1 on aggregate, with the 4 and the 3 in columns of their own. If a sponsor asks how many goals were scored in 2026, add up `home_goals` and `away_goals` and leave the other four columns alone.

### Could we simplify or skip this?

**You can skip the longer aggregate, and use `side_1_goals` as the home total, if** side 1 always hosts the second leg. The installation check `tie_sides_match_fixtures` confirms it. It runs from [run_all_checks.sql](../database/checks/run_all_checks.sql) and compares every knockout match with its tie.

**If that were not true,** some aggregates could be printed the wrong way round, and the wrong club could seem to have won the tie. The numbers would still look reasonable. Run the check again after any change to the fixtures.

The check constraint `fixture_result_shootout_ok` makes both shootout scores present or both absent, and never level. So testing one of the two columns for NULL is enough.

### Try one more thing

Show the knockout matches only, by adding `where fixture.stage_code <> 'GROUP'` before `order by`. The `<>` operator is the one from D05-Q01. To verify it, check that you have 29 rows. With the latest first, they are the final, four semi-final matches, eight quarter-final matches and 16 from the Round of 16.

**You can now** join data stored at two different levels, and explain why the aggregate belongs on one row only.

## D06-Q05 · Count each club's completed matches

### Purpose

**Level:** Intermediate · **You need:** `left join` from D06-Q03, and `group by` from D03-Q05

> "It's the morning after opening night of the 2026 season. How many matches has each club completed? List every club, with those still waiting at the top." — Club Services Manager

The measure is completed matches per club, home and away together. An analyst counts matches played before comparing any totals, because clubs that have played less have had less chance to score or earn.

### Before you start

- **Data:** the clean installed database, seen as of the date stored under the code `OPENING_NIGHT`.
- **Open:** `vl.season_entry`, `vl.club` and the function `vl.fixture_as_of`.
- **One row represents** one club in the 2026 season, including clubs with no match yet.
- **Columns to expect:** `group_code`, `club_name`, `completed_matches`.

### Your turn

Count the matches each club had completed by the end of opening night, at home or away. Include clubs with none. Sort by the count, then `group_code`, then `club_name`.

<details>
<summary>Hint 1</summary>

Which table lists every club, whether it has played or not? Start there, not with the matches.

</details>

<details>
<summary>Hint 2</summary>

Left join the completed fixtures where the club is the home side `or` the away side. Then count a column from the fixture, not the rows.

</details>

**Check yourself:** you should have 32 rows. Groups A to D play on the first night and E to H on the next, so half of the clubs should show zero.

### Standard solution

```sql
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
```

- `from vl.season_entry as entry` starts with every club that entered, so no club depends on having played.
- `vl.fixture_as_of((...)) as fixture` gives the fixture list at the end of opening night. It is the function from the Overkill answer to D06-Q03: it takes a date, here from a subquery.
- `on fixture.status_as_of = 'completed'` accepts only the matches completed by then. The rule is in `on`, so clubs without a match stay.
- `fixture.home_club_id = entry.club_id or fixture.away_club_id = entry.club_id` finds the club on either side. The brackets keep the two halves of the `or` together.
- `count(fixture.fixture_id)` counts the matches that were found. For a club with none, the ID is NULL and the count is zero.

**A common mistake:** writing `count(*)`. The left join keeps a row for a club with no match, and `count(*)` counts that row. Every club then shows one completed match, which looks right on the morning after opening night. To catch it, count both ways over the whole list:

```sql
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
```

`rows_after_join` counts rows, and `club_appearances` counts matches found. They differ by the number of clubs still waiting.

### Overkill solution

```sql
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
```

Step 1 sets my expectations: the number of clubs, and the number of matches completed that night. There are 32 clubs and eight matches. Each match has two clubs, so I expect 16 appearances. An **appearance** here means one club in one match.

<!-- verified-output:D06-Q05:overkill-step-1 -->
| clubs_entered | completed_fixtures |
| ---: | ---: |
| 32 | 8 |

1 row.
<!-- /verified-output -->

Step 2 is the check from the last section. There are still 32 rows, one for each club, because nobody has played twice yet. The 16 appearances are double the eight matches in Step 1. The gap of 16 is the clubs still waiting.

<!-- verified-output:D06-Q05:overkill-step-2 -->
| rows_after_join | different_clubs | club_appearances |
| ---: | ---: | ---: |
| 32 | 32 | 16 |

1 row.
<!-- /verified-output -->

Step 3 is an anti-join like the one in D06-Q03. It shows the groups of the 16 clubs that found no match: all four clubs in each of E, F, G and H.

<!-- verified-output:D06-Q05:overkill-step-3 -->
| group_code | clubs_waiting |
| --- | ---: |
| E | 4 |
| F | 4 |
| G | 4 |
| H | 4 |

4 rows.
<!-- /verified-output -->

The answer builds the appearances as a list. `union all` puts one result under another and keeps every row. The first part takes the home club of each match and the second takes the away club. After that, the join needs no `or`.

**What it costs:** three more queries and two CTEs. The appearance list is worth the lines when you need more than a count, because each club then has its own row for each match.

### Verified results

Both answers return 32 rows and three columns in the same sequence, sorted by `completed_matches`, `group_code` and `club_name`. The first ten rows show clubs still waiting to play. The full list has 16 clubs with zero and 16 with one.

Standard:

<!-- verified-output:D06-Q05:standard -->
| group_code | club_name | completed_matches |
| --- | --- | ---: |
| E | Dragões FC | 0 |
| E | Reds FC | 0 |
| E | Sang et Or FC | 0 |
| E | Submarino FC | 0 |
| F | Athletiker FC | 0 |
| F | Citizens FC | 0 |
| F | Leões FC | 0 |
| F | Trots van Zuid FC | 0 |
| G | Gule Horde FC | 0 |
| G | Kitrinomavri FC | 0 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D06-Q05:overkill -->
| group_code | club_name | completed_matches |
| --- | --- | ---: |
| E | Dragões FC | 0 |
| E | Reds FC | 0 |
| E | Sang et Or FC | 0 |
| E | Submarino FC | 0 |
| F | Athletiker FC | 0 |
| F | Citizens FC | 0 |
| F | Leões FC | 0 |
| F | Trots van Zuid FC | 0 |
| G | Gule Horde FC | 0 |
| G | Kitrinomavri FC | 0 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

A zero says that the club is in the competition and has not played yet. Dragões FC, at the top, is one of the 16. Its first match is the next evening, as the list in D06-Q02 shows. The Club Services Manager can send those clubs their last reminders, and send the other 16 the forms for after a match.

A zero here says nothing about how good a club is. It only reflects the calendar. The count covers completed matches, home and away, and it stops at the end of 1 September.

### Could we simplify or skip this?

**You can skip the left join, and start from the matches, if** every club has already played by your date. That is certainly true by the end of the group stage. The installation check `group_home_and_away` confirms that each of the 32 clubs has three home and three away group matches.

**If you assumed it on opening night,** half of the clubs would be missing from the list, with no error. The manager would never see the clubs they most need to contact. Keep the left join in any report that can run early in a season.

One more guarantee helps. `season_entry_club_uq` allows a club only one entry in each season, so no club is counted twice. This database holds one season. With a second one, you would also need to filter by season.

### Try one more thing

Change `OPENING_NIGHT` to `AFTER_MD3`. Every club should then show three completed matches. To verify it, change it again to `GROUP_END`, and check that every club shows six.

**You can now** count from both sides of a match, and explain why a club with no matches still belongs in the answer.

## Reflection

Today I used three kinds of combination: an inner join, two joins to one table, and a left join. The habit I am keeping is to count the rows before and after each join. Then I ask a second question, because a wrong `on` line can leave the count unchanged.

Before you close DBeaver, explain to someone, or write down, why the date rule in D06-Q03 belongs in `on` and not in `where`.

**Optional next action:** run D06-Q03 with `OPENING_NIGHT` instead of `AFTER_MD3`. You should still have 96 rows, and only eight of them should have a score.

## Next: Day 07

Next I go back to the money and look at commercial revenue: broadcasting, sponsorship and merchandise. The left join comes back too, because a club with no sponsor still belongs in the report. Nothing needs resetting before you start.
