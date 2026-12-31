# Day 21 · Settle the season

The final has been played and the awards are worked out. Today I close the season. I place all 32 clubs, name the winner, check what each club is owed, pay one approved batch once, and check that the records agree.

This is a simulation inside a teaching database. There is no bank and no real money, and a "payment" is a row that a function records.

[SQL for today](day-21.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can settle a season through one controlled function and say who decides whether the payment is kept. You can show that a repeat pays nothing and that an amount over the limit is refused. You can also reconcile the result to the penny and audit the batch yourself.

## One-minute recap

On [Day 20](day-20.md) I rehearsed the payments. Four ideas from it come back today:

- An amount moves through four states: calculated, proposed, approved and paid. The schedule was still a calculation, checked against its source.
- In the part-paid practice snapshot, a balance was the approved amount less what was paid by the cut-off date.
- A payment has to pass controls. A fault is refused with an error code, and a repeat of the same call pays nothing more.
- The practice payments were written inside a transaction and rolled back, so no batch was left behind.

The amounts come from [Day 19](day-19.md), where 198 awards and three approved adjustments became one figure for each club.

The main difference today is that I commit.

## Set up

**Required state:** the installed `victors_league` database, with one approved and unpaid batch called `VL2026-FINAL`. A setup script prepares it. You do not need to have done Day 20.

1. In DBeaver, check that the connection is in **Auto-commit** mode. If the transaction menu on the toolbar offers **Switch to auto-commit**, choose it. If a transaction from another day may still be open, run `rollback;` first.
2. Open [setup_day21.sql](../database/scenarios/setup_day21.sql) and check that the editor uses your `victors_league` connection.
3. Run the whole file with **SQL Editor > Execute SQL script**.
4. Read the last result. It should have one row: `VL2026-FINAL`, `approved`, 32 clubs and £92,587,654.33.
5. Open [day-21.sql](day-21.sql) with the same connection.

The script empties the five settlement tables first. Then the Settlement Analyst proposes the batch and the Finance Director approves it, both dated 28 December 2026. You can run it again whenever you want this starting point back.

### Where the database stands after each exercise

| After | Batch status | Payments | To repeat it |
| --- | --- | ---: | --- |
| The setup script | `approved` | 0 | Run the script again |
| D21-Q01, Q02 and Q03 | `approved` | 0 | Run them as often as you like, because they only read |
| D21-Q04 | `paid` | 32 | Run the setup script first |
| D21-Q05 | `paid` | 32 | Run it as often as you like |

D21-Q04 and Q05 keep their changes. That is the point of the day, and the setup script takes you back. Run it before you repeat D21-Q04, and between its Standard and Overkill solutions.

### If a statement fails

D21-Q04 contains calls that are refused on purpose. The comment above each one gives the code to expect. Run that exercise one statement at a time, from top to bottom.

1. Read the code and the message, then close it.
2. Go to the next line in the script, `rollback;` or `rollback to savepoint ...;`, and run it with **SQL Editor > Execute SQL query**. The last refusal in the Overkill block is outside a transaction, so it needs no rollback.
3. If you are lost, run `rollback;` and then the setup script. You are back at the start.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

| Exercise | Jump to an answer |
| --- | --- |
| [D21-Q01 · Classify all 32 clubs](#d21-q01--classify-all-32-clubs) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D21-Q02 · Identify the champion and runner-up](#d21-q02--identify-the-champion-and-runner-up) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D21-Q03 · Verify the final entitlements](#d21-q03--verify-the-final-entitlements) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D21-Q04 · Settle the season](#d21-q04--settle-the-season) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D21-Q05 · Deliver the settlement report and dashboard](#d21-q05--deliver-the-settlement-report-and-dashboard) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D21-Q01 · Classify all 32 clubs

### Purpose

**Level:** Expert · **You need:** the group tables from Day 09, the ties from D06-Q04 and `case` from D05-Q05

> "I want the final classification for the 2026 season: every club that entered, once, with the place it earned. If two clubs went out in the same round, do not pretend that one finished above the other." — Head of Competition Operations

The measure is the placement band, such as `5-8` for the four losing quarter-finalists. An analyst checks this list first, because the stage awards depend on how far each club went.

### Before you start

- **Data:** the completed 2026 season. The batch plays no part in this exercise.
- **Open:** `vl.v_group_standing`, `vl.v_knockout_tie_result` and `vl.club`. Overkill also opens `vl.fixture`, `vl.fixture_result`, `vl.stage`, `vl.season_entry` and `vl.v_final_classification`.
- **One row represents** one club.
- **Columns to expect:** `placement_band`, `classification`, `club_name`, `group_code`, `group_position`, `group_points`.

A **placement band** is a range of places shared by clubs that went out at the same stage. The [competition rules](../COMPETITION_RULES.md) fix the bands. They also fix the print order inside a band: group position, points, goal difference, goals scored, then club ID.

### Your turn

Return one row for each club with its band, its classification and its group record. Sort by the best place in the band, then by the print order above.

<details>
<summary>Hint 1</summary>

In how many ways can a club leave this competition? Which club never leaves it by losing?

</details>

<details>
<summary>Hint 2</summary>

Start from the 32 group rows. Left join the tie that each club lost, and left join the final that one club won. Then turn the stage into a number with `case`.

</details>

**Check yourself:** you should have 32 rows, and the bands should hold 1, 1, 2, 4, 8 and 16 clubs. No band should be `[NULL]`.

### Standard solution

```sql
with placed as (
    select
        standing.club_id,
        standing.group_code,
        standing.group_position,
        standing.points,
        standing.goal_difference,
        standing.goals_for,
        case
            when won_final.tie_id is not null then 1
            when lost_tie.stage_code = 'FINAL' then 2
            when lost_tie.stage_code = 'SF' then 3
            when lost_tie.stage_code = 'QF' then 5
            when lost_tie.stage_code = 'R16' then 9
            when standing.group_position > 2 then 17
        end as best_place
    from vl.v_group_standing as standing
    left join vl.v_knockout_tie_result as lost_tie
        on lost_tie.loser_club_id = standing.club_id
    left join vl.v_knockout_tie_result as won_final
        on won_final.winner_club_id = standing.club_id
        and won_final.stage_code = 'FINAL'
)
select
    case
        when placed.best_place = 1 then '1'
        when placed.best_place = 2 then '2'
        when placed.best_place = 3 then '3-4'
        when placed.best_place = 5 then '5-8'
        when placed.best_place = 9 then '9-16'
        when placed.best_place = 17 then '17-32'
    end as placement_band,
    case
        when placed.best_place = 1 then 'Champion'
        when placed.best_place = 2 then 'Runner-up'
        when placed.best_place = 3 then 'Semi-finalist'
        when placed.best_place = 5 then 'Quarter-finalist'
        when placed.best_place = 9 then 'Round of 16'
        when placed.best_place = 17 then 'Group stage'
    end as classification,
    club.club_name,
    placed.group_code,
    placed.group_position,
    placed.points as group_points
from placed
inner join vl.club as club
    on club.club_id = placed.club_id
order by
    placed.best_place,
    placed.group_position,
    placed.points desc,
    placed.goal_difference desc,
    placed.goals_for desc,
    placed.club_id;
```

- `vl.v_group_standing` has one row for each club, so it is a safe place to start.
- `lost_tie` finds the knockout tie that a club lost. A club loses at most one, because losing ends its season.
- `won_final` finds the one club that won the final. It has no lost tie, so it needs its own join.
- `best_place` is the first place in the band. It is a number, so it sorts correctly. The text `17-32` would sort before `2`.
- `when standing.group_position > 2 then 17` names the group exits by rule. There is no `else`, so a club that fits nowhere gets NULL and appears at the bottom.

**A common mistake:** reading only the lost ties, and ending the `case` with `else 17`. The query runs and returns 32 rows. The winner of the final never lost a tie, so it lands among the group exits, which now number 17.

It is easy to miss, because the row count is right. To catch it, count the clubs in each band, as Step 3 does below.

### Overkill solution

```sql
-- Step 1: do the ways out of the competition account for every club that entered?
with way_out as (
    select
        (
            select count(distinct tie.loser_club_id)
            from vl.v_knockout_tie_result as tie
        ) as knockout_losers,
        (
            select count(tie.winner_club_id)
            from vl.v_knockout_tie_result as tie
            where tie.stage_code = 'FINAL'
        ) as final_winners,
        (
            select count(*)
            from vl.v_group_standing as standing
            where standing.group_position > 2
        ) as group_exits,
        (
            select count(*)
            from vl.season_entry as entry
        ) as clubs_entered
)
select
    way_out.knockout_losers,
    way_out.final_winners,
    way_out.group_exits,
    way_out.knockout_losers + way_out.final_winners + way_out.group_exits as clubs_accounted_for,
    way_out.clubs_entered
from way_out;

-- Step 2: do the raw scores of Group D give the same table as the view?
with match_side as (
    select
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.group_code = 'D'
    union all
    select
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.group_code = 'D'
),
rebuilt as (
    select
        match_side.club_id,
        sum(case
            when match_side.goals_for > match_side.goals_against then 3
            when match_side.goals_for = match_side.goals_against then 1
            else 0
        end) as points,
        sum(match_side.goals_for) - sum(match_side.goals_against) as goal_difference,
        sum(match_side.goals_for) as goals_for
    from match_side
    group by match_side.club_id
)
select
    club.club_name,
    rebuilt.points,
    rebuilt.goal_difference,
    rebuilt.goals_for,
    entry.draw_order,
    row_number() over (
        order by
            rebuilt.points desc,
            rebuilt.goal_difference desc,
            rebuilt.goals_for desc,
            entry.draw_order
    ) as position_from_scores,
    standing.group_position as position_in_view
from rebuilt
inner join vl.season_entry as entry
    on entry.club_id = rebuilt.club_id
inner join vl.v_group_standing as standing
    on standing.club_id = rebuilt.club_id
inner join vl.club as club
    on club.club_id = rebuilt.club_id
order by position_from_scores;

-- Step 3: how many matches did the clubs in each band of the finished view play?
with club_match as (
    select fixture.home_club_id as club_id
    from vl.fixture as fixture
    where fixture.fixture_status = 'completed'
    union all
    select fixture.away_club_id as club_id
    from vl.fixture as fixture
    where fixture.fixture_status = 'completed'
),
club_total as (
    select
        club_match.club_id,
        count(*) as matches_played
    from club_match
    group by club_match.club_id
)
select
    classified.placement_band,
    classified.classification,
    count(*) as clubs,
    min(club_total.matches_played) as fewest_matches,
    max(club_total.matches_played) as most_matches,
    sum(club_total.matches_played) as club_matches
from vl.v_final_classification as classified
inner join club_total
    on club_total.club_id = classified.club_id
group by
    classified.placement_band,
    classified.classification
order by min(classified.display_order);

-- Answer: place each club by the last stage it played in, not by the tie it lost
with club_stage as (
    select
        fixture.home_club_id as club_id,
        stage.stage_order
    from vl.fixture as fixture
    inner join vl.stage as stage
        on stage.stage_code = fixture.stage_code
    where fixture.fixture_status = 'completed'
    union all
    select
        fixture.away_club_id as club_id,
        stage.stage_order
    from vl.fixture as fixture
    inner join vl.stage as stage
        on stage.stage_code = fixture.stage_code
    where fixture.fixture_status = 'completed'
),
last_stage as (
    select
        club_stage.club_id,
        max(club_stage.stage_order) as stage_order
    from club_stage
    group by club_stage.club_id
),
placed as (
    select
        last_stage.club_id,
        case
            when won_final.tie_id is not null then 1
            when stage.stage_code = 'FINAL' then 2
            when stage.stage_code = 'SF' then 3
            when stage.stage_code = 'QF' then 5
            when stage.stage_code = 'R16' then 9
            when stage.stage_code = 'GROUP' then 17
        end as best_place
    from last_stage
    inner join vl.stage as stage
        on stage.stage_order = last_stage.stage_order
    left join vl.v_knockout_tie_result as won_final
        on won_final.winner_club_id = last_stage.club_id
        and won_final.stage_code = 'FINAL'
)
select
    case
        when placed.best_place = 1 then '1'
        when placed.best_place = 2 then '2'
        when placed.best_place = 3 then '3-4'
        when placed.best_place = 5 then '5-8'
        when placed.best_place = 9 then '9-16'
        when placed.best_place = 17 then '17-32'
    end as placement_band,
    case
        when placed.best_place = 1 then 'Champion'
        when placed.best_place = 2 then 'Runner-up'
        when placed.best_place = 3 then 'Semi-finalist'
        when placed.best_place = 5 then 'Quarter-finalist'
        when placed.best_place = 9 then 'Round of 16'
        when placed.best_place = 17 then 'Group stage'
    end as classification,
    club.club_name,
    standing.group_code,
    standing.group_position,
    standing.points as group_points
from placed
inner join vl.v_group_standing as standing
    on standing.club_id = placed.club_id
inner join vl.club as club
    on club.club_id = placed.club_id
order by
    placed.best_place,
    standing.group_position,
    standing.points desc,
    standing.goal_difference desc,
    standing.goals_for desc,
    placed.club_id;
```

Step 1 counts the ways out. Fifteen different clubs lost a tie, one won the final, and 16 did not leave their group. That makes 32, the number that entered.

<!-- verified-output:D21-Q01:overkill-step-1 -->
| knockout_losers | final_winners | group_exits | clubs_accounted_for | clubs_entered |
| ---: | ---: | ---: | ---: | ---: |
| 15 | 1 | 16 | 32 | 32 |

1 row.
<!-- /verified-output -->

Step 2 rebuilds one table from the match scores, without the view. I chose Group D because it needs the last rule. Merengues FC and Red Devils FC are level on points, goal difference and goals scored, so the lot decides.

<!-- verified-output:D21-Q01:overkill-step-2 -->
| club_name | points | goal_difference | goals_for | draw_order | position_from_scores | position_in_view |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Kanaryalar FC | 11 | 0 | 10 | 4 | 1 | 1 |
| Merengues FC | 8 | 1 | 8 | 2 | 2 | 2 |
| Red Devils FC | 8 | 1 | 8 | 3 | 3 | 3 |
| Sešívaní FC | 5 | -2 | 7 | 1 | 4 | 4 |

4 rows.
<!-- /verified-output -->

Step 3 opens the finished view, `vl.v_final_classification`, and tests it against the fixture list. A group exit means six matches, and each two-leg round adds two. The finalists played 13.

The last column adds up to 250, which is two clubs in each of 125 matches.

<!-- verified-output:D21-Q01:overkill-step-3 -->
| placement_band | classification | clubs | fewest_matches | most_matches | club_matches |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Champion | 1 | 13 | 13 | 13 |
| 2 | Runner-up | 1 | 13 | 13 | 13 |
| 3-4 | Semi-finalist | 2 | 12 | 12 | 24 |
| 5-8 | Quarter-finalist | 4 | 10 | 10 | 40 |
| 9-16 | Round of 16 | 8 | 8 | 8 | 64 |
| 17-32 | Group stage | 16 | 6 | 6 | 96 |

6 rows.
<!-- /verified-output -->

The answer takes a second route. Standard asks which tie a club lost, and this one asks which stage it last played in. The two questions give the same 32 places.

Both routes still trust the tie view for the winner of the final, and the group table view for the group columns. I check the winner from the stored score in D21-Q02.

**What it costs:** three more queries and a longer answer. Step 3 is the one to keep, because it tests the bands against something that does not know about bands.

### Verified results

Both answers return 32 rows and six columns in the same sequence, from the champion down to the group exits.

Standard:

<!-- verified-output:D21-Q01:standard -->
| placement_band | classification | club_name | group_code | group_position | group_points |
| --- | --- | --- | --- | ---: | ---: |
| 1 | Champion | Villans FC | G | 2 | 10 |
| 2 | Runner-up | Giallorossi FC | B | 2 | 8 |
| 3-4 | Semi-finalist | Blaugrana FC | B | 1 | 13 |
| 3-4 | Semi-finalist | Gunners FC | H | 2 | 10 |
| 5-8 | Quarter-finalist | Reds FC | E | 1 | 13 |
| 5-8 | Quarter-finalist | Verdiblancos FC | C | 1 | 12 |
| 5-8 | Quarter-finalist | Kanaryalar FC | D | 1 | 11 |
| 5-8 | Quarter-finalist | Dragões FC | E | 2 | 13 |
| 9-16 | Round of 16 | Nerazzurri FC | A | 1 | 15 |
| 9-16 | Round of 16 | Blauw-Zwart FC | H | 1 | 15 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D21-Q01:overkill -->
| placement_band | classification | club_name | group_code | group_position | group_points |
| --- | --- | --- | --- | ---: | ---: |
| 1 | Champion | Villans FC | G | 2 | 10 |
| 2 | Runner-up | Giallorossi FC | B | 2 | 8 |
| 3-4 | Semi-finalist | Blaugrana FC | B | 1 | 13 |
| 3-4 | Semi-finalist | Gunners FC | H | 2 | 10 |
| 5-8 | Quarter-finalist | Reds FC | E | 1 | 13 |
| 5-8 | Quarter-finalist | Verdiblancos FC | C | 1 | 12 |
| 5-8 | Quarter-finalist | Kanaryalar FC | D | 1 | 11 |
| 5-8 | Quarter-finalist | Dragões FC | E | 2 | 13 |
| 9-16 | Round of 16 | Nerazzurri FC | A | 1 | 15 |
| 9-16 | Round of 16 | Blauw-Zwart FC | H | 1 | 15 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Compare rows eight and nine. Dragões FC took 13 points in its group and Nerazzurri FC took 15, yet Dragões FC finished higher. It reached the quarter-finals, and Nerazzurri FC went out in the Round of 16.

Operations can publish the bands, and finance can use them to see which stage awards to expect.

The order inside a band has no meaning beyond the page. Reds FC is printed above Dragões FC, and both finished in places 5 to 8.

### Could we simplify or skip this?

**You can skip building the bands, and read `vl.v_final_classification`, if** the view has been checked against the results. The check `classification_bands`, in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql), confirms 32 rows and the size of each band.

**If that were not true,** a club could sit in the wrong band while the totals still looked complete. The check counts clubs and does not ask whether they are the right ones. Keep a second route, such as today's, for the list that is published.

### Try one more thing

In Step 2 of the Overkill solution, change both `'D'` filters to `'G'` and run it. To verify it, check that the two position columns agree on all four rows, and that the points are 14, 10, 4 and 4.

**You can now** place every club in a competition, and show by a second route that nobody is missing.

## D21-Q02 · Identify the champion and runner-up

### Purpose

**Level:** Expert · **You need:** the shootout from D06-Q04, and joining one table twice from D06-Q02

> "Give me the 2026 final on one line: the score, how it was decided, who won and who came second. I will read it out, so it has to be right." — Chief Executive of the Victors League

The measure is goals first and the shootout second. An analyst keeps them apart, because a shootout decides a match and adds nothing to its score.

### Before you start

- **Data:** the completed 2026 season, with the final played on 19 December.
- **Open:** `vl.fixture`, `vl.fixture_result`, `vl.v_knockout_tie_result` and `vl.club`. Overkill also opens `vl.control_total`.
- **One row represents** the final.
- **Columns to expect:** `match_date`, `home_club_name`, `home_goals`, `away_goals`, `away_club_name`, `home_shootout`, `away_shootout`, `decided_by`, `champion`, `runner_up`.

The final is one match at a neutral ground. "Home" only says which club is named first.

### Your turn

Return one row for the final. Show the score, the shootout in its own two columns and how the match was decided. Then name the champion and the runner-up.

<details>
<summary>Hint 1</summary>

After how many goals each did the match end? If that is level, which columns still separate the clubs?

</details>

<details>
<summary>Hint 2</summary>

`vl.v_knockout_tie_result` names the winner and the loser by ID. Join `vl.club` once for each of the four roles, with its own alias.

</details>

**Check yourself:** you should have one row. The two goal columns should be level, the two shootout columns should not, and the champion should have the higher shootout score.

### Standard solution

```sql
select
    fixture.match_date,
    home_club.club_name as home_club_name,
    result.home_goals,
    result.away_goals,
    away_club.club_name as away_club_name,
    result.home_shootout,
    result.away_shootout,
    case
        when tie.decided_by_shootout then 'shootout'
        else 'goals'
    end as decided_by,
    champion.club_name as champion,
    runner_up.club_name as runner_up
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
inner join vl.v_knockout_tie_result as tie
    on tie.tie_id = fixture.tie_id
inner join vl.club as home_club
    on home_club.club_id = fixture.home_club_id
inner join vl.club as away_club
    on away_club.club_id = fixture.away_club_id
inner join vl.club as champion
    on champion.club_id = tie.winner_club_id
inner join vl.club as runner_up
    on runner_up.club_id = tie.loser_club_id
where fixture.stage_code = 'FINAL';
```

- `fixture_result` supplies the stored score, with goals and shootout in separate columns.
- `tie.winner_club_id` and `tie.loser_club_id` supply the outcome. The view compares goals first and looks at the shootout only if they are level.
- `vl.club` is joined four times, once for each role: home, away, champion and runner-up.
- The inner joins to `champion` and `runner_up` need a decided final. Before the match was played, this query would return no row, and that is the honest answer.

**A common mistake:** writing "if the home side scored more, home wins, otherwise away wins". For this final it even names the right club, but for the wrong reason. The `otherwise` catches every draw and gives it to the away side.

It is easy to miss, because the one result you look at is correct. To catch it, try the rule on another level tie, as Step 2 does below.

### Overkill solution

```sql
-- Step 1: is there one final, has it been played, and was the ground neutral?
select
    count(*) as finals,
    count(*) filter (where fixture.fixture_status = 'completed') as finals_played,
    count(*) filter (where fixture.is_neutral) as at_neutral_ground
from vl.fixture as fixture
where fixture.stage_code = 'FINAL';

-- Step 2: does a rule that looks only at goals name the right winner of a level tie?
select
    tie.stage_code,
    side_1.club_name as side_1_name,
    tie.side_1_goals,
    tie.side_2_goals,
    side_2.club_name as side_2_name,
    tie.side_1_shootout,
    tie.side_2_shootout,
    case
        when tie.side_1_goals > tie.side_2_goals then side_1.club_name
        else side_2.club_name
    end as winner_by_goals_only,
    winner.club_name as recorded_winner
from vl.v_knockout_tie_result as tie
inner join vl.club as side_1
    on side_1.club_id = tie.side_1_club_id
inner join vl.club as side_2
    on side_2.club_id = tie.side_2_club_id
inner join vl.club as winner
    on winner.club_id = tie.winner_club_id
where tie.decided_by_shootout
order by tie.tie_id;

-- Step 3: which finalists do the control totals name, worked out outside PostgreSQL?
select
    control.control_name,
    club.club_name
from vl.control_total as control
inner join vl.club as club
    on club.club_id = control.expected_value
where control.control_name in ('champion_club_id', 'runner_up_club_id')
order by control.control_name;

-- Answer: decide the final from its stored score, goals first and then the shootout
with final_match as (
    select
        fixture.match_date,
        home_club.club_name as home_club_name,
        result.home_goals,
        result.away_goals,
        away_club.club_name as away_club_name,
        result.home_shootout,
        result.away_shootout,
        case
            when result.home_goals > result.away_goals then 'home'
            when result.away_goals > result.home_goals then 'away'
            when result.home_shootout > result.away_shootout then 'home'
            when result.away_shootout > result.home_shootout then 'away'
        end as winning_side
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    inner join vl.club as home_club
        on home_club.club_id = fixture.home_club_id
    inner join vl.club as away_club
        on away_club.club_id = fixture.away_club_id
    where fixture.stage_code = 'FINAL'
)
select
    final_match.match_date,
    final_match.home_club_name,
    final_match.home_goals,
    final_match.away_goals,
    final_match.away_club_name,
    final_match.home_shootout,
    final_match.away_shootout,
    case
        when final_match.home_goals = final_match.away_goals then 'shootout'
        else 'goals'
    end as decided_by,
    case
        when final_match.winning_side = 'home' then final_match.home_club_name
        when final_match.winning_side = 'away' then final_match.away_club_name
    end as champion,
    case
        when final_match.winning_side = 'home' then final_match.away_club_name
        when final_match.winning_side = 'away' then final_match.home_club_name
    end as runner_up
from final_match;
```

Step 1 checks that I am reading the right match. There is one final, it has been played, and the ground was neutral.

<!-- verified-output:D21-Q02:overkill-step-1 -->
| finals | finals_played | at_neutral_ground |
| ---: | ---: | ---: |
| 1 | 1 | 1 |

1 row.
<!-- /verified-output -->

Step 2 puts the goals-only rule beside the recorded winner, for both ties that went to a shootout. It is right for the final and wrong for the Round of 16. There Verdiblancos FC won the shootout 4–3, and the rule picks Merengues FC.

<!-- verified-output:D21-Q02:overkill-step-2 -->
| stage_code | side_1_name | side_1_goals | side_2_goals | side_2_name | side_1_shootout | side_2_shootout | winner_by_goals_only | recorded_winner |
| --- | --- | ---: | ---: | --- | ---: | ---: | --- | --- |
| R16 | Verdiblancos FC | 1 | 1 | Merengues FC | 4 | 3 | Merengues FC | Verdiblancos FC |
| FINAL | Giallorossi FC | 1 | 1 | Villans FC | 1 | 3 | Villans FC | Villans FC |

2 rows.
<!-- /verified-output -->

Step 3 asks a source that PostgreSQL did not work out. The totals in `vl.control_total` were calculated by the script that generated the data, before the installation. They name the same two clubs.

<!-- verified-output:D21-Q02:overkill-step-3 -->
| control_name | club_name |
| --- | --- |
| champion_club_id | Villans FC |
| runner_up_club_id | Giallorossi FC |

2 rows.
<!-- /verified-output -->

The answer decides the final itself. The `case` has four conditions in order: goals for one side, goals for the other, then the shootout in the same way. If none applies, `winning_side` stays NULL and no champion is named.

**What it costs:** three more queries and a rule written by hand. Step 2 is the one to keep. It tests the rule where it can fail, not where it happens to work.

### Verified results

Both answers return one row and ten columns. No order was requested, and one row needs none.

Standard:

<!-- verified-output:D21-Q02:standard -->
| match_date | home_club_name | home_goals | away_goals | away_club_name | home_shootout | away_shootout | decided_by | champion | runner_up |
| --- | --- | ---: | ---: | --- | ---: | ---: | --- | --- | --- |
| 2026-12-19 | Giallorossi FC | 1 | 1 | Villans FC | 1 | 3 | shootout | Villans FC | Giallorossi FC |

1 row.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D21-Q02:overkill -->
| match_date | home_club_name | home_goals | away_goals | away_club_name | home_shootout | away_shootout | decided_by | champion | runner_up |
| --- | --- | ---: | ---: | --- | ---: | ---: | --- | --- | --- |
| 2026-12-19 | Giallorossi FC | 1 | 1 | Villans FC | 1 | 3 | shootout | Villans FC | Giallorossi FC |

1 row.
<!-- /verified-output -->

### What it means

**Villans FC is the champion of the 2026 Victors League, and Giallorossi FC is the runner-up.**

The final ended 1–1, and Villans FC won the shootout 3–1.

The Chief Executive can read out both facts. The match was drawn, and Villans FC won the final. Adding the shootout to the goals would give a score of 4–2, and that match was never played.

For finance, the row settles which club earns £5,000,000 and which earns £2,500,000. It says nothing about money yet. The next exercise does.

### Could we simplify or skip this?

**You can skip the test for a level shootout if** the database refuses one. The check constraint `fixture_result_shootout_ok` does: the two shootout scores are both missing or both present, and never level.

**If that were not true,** a final could be stored as 1–1 with a shootout of 3–3. Standard would return no row. Overkill would return the match with no champion.

Keep the fourth condition instead of an `else`, so that a gap stays visible.

### Try one more thing

Follow the champion through the knockout rounds:

```sql
select
    tie.stage_code,
    side_1.club_name as side_1_name,
    tie.side_1_goals,
    tie.side_2_goals,
    side_2.club_name as side_2_name,
    tie.decided_by_shootout
from vl.v_knockout_tie_result as tie
inner join vl.club as side_1
    on side_1.club_id = tie.side_1_club_id
inner join vl.club as side_2
    on side_2.club_id = tie.side_2_club_id
where tie.winner_club_id = (
    select final.winner_club_id
    from vl.v_knockout_tie_result as final
    where final.stage_code = 'FINAL'
)
order by tie.tie_id;
```

To verify it, check that you have four rows, one for each knockout stage. Villans FC scored 5, 5, 4 and 1. The first three are totals over two legs, and only the final needed a shootout.

**You can now** read a winner from a drawn match, and explain why a right answer is not proof of a right rule.

## D21-Q03 · Verify the final entitlements

### Purpose

**Level:** Expert · **You need:** the entitlements from D19-Q05, and the full join from D15-Q01

> "Before I release the 2026 settlement, show me that the approved batch still says what the results and the rules say. All 32 clubs, line by line. A matching total is not enough for me." — Finance Director

The measure is the difference in GBP between each amount calculated now and the amount frozen in the batch. An analyst runs this last check because results, rules or adjustments could change after approval.

### Before you start

- **Data:** the Day 21 starting point, with `VL2026-FINAL` approved. The payment does not change the amounts compared here, so you can also run it afterwards.
- **Open:** `vl.v_club_entitlement`, `vl.settlement_batch`, `vl.settlement_obligation` and `vl.club`. Overkill also opens `vl.v_entitlement_component`, `vl.settlement_obligation_component`, `vl.prize_adjustment`, `vl.prize_ruleset`, `vl.prize_pool` and `vl.v_funding_headroom`.
- **One row represents** one club.
- **Columns to expect:** `club_name`, `gross_amount`, `adjustment_amount`, `net_amount`, `frozen_net_amount`, `difference`.

**Frozen** means copied into the batch when it was proposed. The view calculates again each time you read it. The obligation keeps the amount that was approved.

**The adjustment policy:** only an adjustment with the status `approved` changes what a club is owed. A proposed one is shown and not counted.

### Your turn

Return one row for each club with its gross award, its adjustment, its net amount now, the net amount in the batch and the difference. Sort by the net amount, largest first, then by `club_id`.

<details>
<summary>Hint 1</summary>

If a club were in the batch and not in the calculation, would your join show it? What about the other way round?

</details>

<details>
<summary>Hint 2</summary>

Put the obligations of `VL2026-FINAL` in a CTE. Then use a full join on `club_id`, and take the club ID from whichever side has it.

</details>

**Check yourself:** you should have 32 rows, and every difference should be `0.00`. The net amounts should add up to £92,587,654.33.

### Standard solution

```sql
with frozen as (
    select
        obligation.club_id,
        obligation.net_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    club.club_name,
    entitlement.gross_amount,
    entitlement.adjustment_amount,
    entitlement.net_amount,
    frozen.net_amount as frozen_net_amount,
    entitlement.net_amount - frozen.net_amount as difference
from vl.v_club_entitlement as entitlement
full join frozen
    on frozen.club_id = entitlement.club_id
inner join vl.club as club
    on club.club_id = coalesce(entitlement.club_id, frozen.club_id)
order by entitlement.net_amount desc, club.club_id;
```

- `frozen` holds the approved amounts of one batch, found by its reference.
- `vl.v_club_entitlement` calculates each club's amount again from the results, the approved rules and the approved adjustments.
- `full join` keeps a club that is on only one side. Its `difference` would be NULL, not zero.
- `coalesce(entitlement.club_id, frozen.club_id)` takes the ID from the side that has one, so the club still gets its name.
- `order by entitlement.net_amount desc` puts NULL first in PostgreSQL, so a club that is missing from the calculation would appear at the top.

**A common mistake:** adding up all the adjustments without looking at their status. Reds FC would then lose £75,000.00 for a charge that is still under appeal. The query would show £3,625,000.00 instead of £3,700,000.00.

It is easy to miss, because the total moves by less than a tenth of one per cent. To catch it, look for a difference that is not zero, or list the adjustments with their status, as Step 2 does below.

### Overkill solution

```sql
-- Step 1: which batch is this, under which rules, and who proposed and approved it?
select
    batch.batch_ref,
    batch.calculation_date,
    ruleset.ruleset_ref,
    ruleset.status as ruleset_status,
    batch.proposed_by,
    batch.approved_by,
    batch.approved_on
from vl.settlement_batch as batch
inner join vl.prize_ruleset as ruleset
    on ruleset.ruleset_id = batch.ruleset_id
where batch.batch_ref = 'VL2026-FINAL';

-- Step 2: which adjustments exist, and which of them count?
select
    adjustment.adjustment_ref,
    club.club_name,
    adjustment.amount,
    adjustment.status,
    adjustment.authorised_by,
    adjustment.reason
from vl.prize_adjustment as adjustment
inner join vl.club as club
    on club.club_id = adjustment.club_id
order by adjustment.adjustment_ref;

-- Step 3: does every single award match, not only the club totals?
with frozen_award as (
    select
        obligation.club_id,
        component.trigger_event,
        component.trigger_key,
        component.amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    inner join vl.settlement_obligation_component as component
        on component.obligation_id = obligation.obligation_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    count(award.club_id) as awards_now,
    count(frozen_award.club_id) as awards_in_batch,
    count(*) filter (where award.amount = frozen_award.amount) as awards_that_match,
    count(*) filter (where award.club_id is null) as only_in_batch,
    count(*) filter (where frozen_award.club_id is null) as missing_from_batch
from vl.v_entitlement_component as award
full join frozen_award
    on frozen_award.club_id = award.club_id
    and frozen_award.trigger_event = award.trigger_event
    and frozen_award.trigger_key = award.trigger_key;

-- Step 4: does the batch fit inside the approved pool and the available cash?
with batch_total as (
    select sum(obligation.net_amount) as net_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    batch_total.net_amount as batch_amount,
    pool.approved_amount as pool_limit,
    pool.approved_amount - batch_total.net_amount as left_in_pool,
    headroom.funding_headroom,
    headroom.funding_headroom - batch_total.net_amount as headroom_left
from batch_total
cross join vl.prize_pool as pool
inner join vl.v_funding_headroom as headroom
    on headroom.season_id = pool.season_id;

-- Answer: rebuild each amount from single awards and approved adjustments, then compare
with award_total as (
    select
        award.club_id,
        sum(award.amount) as gross_amount
    from vl.v_entitlement_component as award
    group by award.club_id
),
adjustment_total as (
    select
        adjustment.club_id,
        sum(adjustment.amount) as adjustment_amount
    from vl.prize_adjustment as adjustment
    where adjustment.status = 'approved'
    group by adjustment.club_id
),
rebuilt as (
    select
        award_total.club_id,
        award_total.gross_amount,
        coalesce(adjustment_total.adjustment_amount, 0) as adjustment_amount,
        award_total.gross_amount + coalesce(adjustment_total.adjustment_amount, 0) as net_amount
    from award_total
    left join adjustment_total
        on adjustment_total.club_id = award_total.club_id
),
frozen as (
    select
        obligation.club_id,
        obligation.net_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
)
select
    club.club_name,
    rebuilt.gross_amount,
    rebuilt.adjustment_amount,
    rebuilt.net_amount,
    frozen.net_amount as frozen_net_amount,
    rebuilt.net_amount - frozen.net_amount as difference
from rebuilt
full join frozen
    on frozen.club_id = rebuilt.club_id
inner join vl.club as club
    on club.club_id = coalesce(rebuilt.club_id, frozen.club_id)
order by
    rebuilt.net_amount desc,
    club.club_id;
```

Step 1 checks the authority. The batch uses the approved ruleset, and it was proposed and approved under two different names.

<!-- verified-output:D21-Q03:overkill-step-1 -->
| batch_ref | calculation_date | ruleset_ref | ruleset_status | proposed_by | approved_by | approved_on |
| --- | --- | --- | --- | --- | --- | --- |
| VL2026-FINAL | 2026-12-28 | VL2026-RULES-V1 | approved | Settlement Analyst | Finance Director | 2026-12-28 |

1 row.
<!-- /verified-output -->

Step 2 lists the adjustments. Three are approved, and together they come to −£112,345.67.

The fourth, −£75,000.00 for Reds FC, is only proposed. Nobody has authorised it, so it stays out.

<!-- verified-output:D21-Q03:overkill-step-2 -->
| adjustment_ref | club_name | amount | status | authorised_by | reason |
| --- | --- | ---: | --- | --- | --- |
| ADJ-2026-001 | Roten Bullen FC | -150000.00 | approved | Finance Committee Chair | Late submission of the squad list |
| ADJ-2026-002 | Schwaben FC | 50000.00 | approved | Finance Committee Chair | Contribution to emergency pitch repairs |
| ADJ-2026-003 | Blauw-Zwart FC | -12345.67 | approved | Finance Committee Chair | Recovery of damaged video review equipment |
| ADJ-2026-004 | Reds FC | -75000.00 | proposed | [NULL] | Crowd control charge under appeal |

4 rows.
<!-- /verified-output -->

Step 3 goes below the club totals and compares single awards. There are 198 now and 198 in the batch, and all 198 match on club, reason and amount. Two wrong awards that cancel out inside one club would show here and not in the answer.

<!-- verified-output:D21-Q03:overkill-step-3 -->
| awards_now | awards_in_batch | awards_that_match | only_in_batch | missing_from_batch |
| ---: | ---: | ---: | ---: | ---: |
| 198 | 198 | 198 | 0 | 0 |

1 row.
<!-- /verified-output -->

Step 4 tests the two limits. The batch leaves £7,412,345.67 of the pool unused. Against the funding headroom, which is cash after unpaid costs and the reserve, it leaves £8,249,211.67.

The second limit is separate, because an approved pool does not put money in an account.

<!-- verified-output:D21-Q03:overkill-step-4 -->
| batch_amount | pool_limit | left_in_pool | funding_headroom | headroom_left |
| ---: | ---: | ---: | ---: | ---: |
| 92587654.33 | 100000000.00 | 7412345.67 | 100836866.00 | 8249211.67 |

1 row.
<!-- /verified-output -->

The answer rebuilds the net amount from single awards and approved adjustments, with the policy written out in `where adjustment.status = 'approved'`.

**What it costs:** four more queries. Step 3 is the one to keep, because it is the finest comparison.

### Verified results

Both answers return 32 rows and six columns in the same sequence, sorted by `net_amount` from the largest, then by `club_id`.

Standard:

<!-- verified-output:D21-Q03:standard -->
| club_name | gross_amount | adjustment_amount | net_amount | frozen_net_amount | difference |
| --- | ---: | ---: | ---: | ---: | ---: |
| Villans FC | 9500000.00 | 0 | 9500000.00 | 9500000.00 | 0.00 |
| Giallorossi FC | 6850000.00 | 0 | 6850000.00 | 6850000.00 | 0.00 |
| Blaugrana FC | 4700000.00 | 0 | 4700000.00 | 4700000.00 | 0.00 |
| Gunners FC | 4500000.00 | 0 | 4500000.00 | 4500000.00 | 0.00 |
| Reds FC | 3700000.00 | 0 | 3700000.00 | 3700000.00 | 0.00 |
| Dragões FC | 3700000.00 | 0 | 3700000.00 | 3700000.00 | 0.00 |
| Verdiblancos FC | 3600000.00 | 0 | 3600000.00 | 3600000.00 | 0.00 |
| Kanaryalar FC | 3550000.00 | 0 | 3550000.00 | 3550000.00 | 0.00 |
| Nerazzurri FC | 3200000.00 | 0 | 3200000.00 | 3200000.00 | 0.00 |
| Blauw-Zwart FC | 3200000.00 | -12345.67 | 3187654.33 | 3187654.33 | 0.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D21-Q03:overkill -->
| club_name | gross_amount | adjustment_amount | net_amount | frozen_net_amount | difference |
| --- | ---: | ---: | ---: | ---: | ---: |
| Villans FC | 9500000.00 | 0 | 9500000.00 | 9500000.00 | 0.00 |
| Giallorossi FC | 6850000.00 | 0 | 6850000.00 | 6850000.00 | 0.00 |
| Blaugrana FC | 4700000.00 | 0 | 4700000.00 | 4700000.00 | 0.00 |
| Gunners FC | 4500000.00 | 0 | 4500000.00 | 4500000.00 | 0.00 |
| Reds FC | 3700000.00 | 0 | 3700000.00 | 3700000.00 | 0.00 |
| Dragões FC | 3700000.00 | 0 | 3700000.00 | 3700000.00 | 0.00 |
| Verdiblancos FC | 3600000.00 | 0 | 3600000.00 | 3600000.00 | 0.00 |
| Kanaryalar FC | 3550000.00 | 0 | 3550000.00 | 3550000.00 | 0.00 |
| Nerazzurri FC | 3200000.00 | 0 | 3200000.00 | 3200000.00 | 0.00 |
| Blauw-Zwart FC | 3200000.00 | -12345.67 | 3187654.33 | 3187654.33 | 0.00 |

First 10 of 32 rows.
<!-- /verified-output -->

A plain `0` in `adjustment_amount` means that the club has no approved adjustment. It is the same zero as `0.00`, supplied by `coalesce` where no adjustment row counts.

### What it means

Villans FC is owed £9,500,000.00, and the batch says the same. Further down, Blauw-Zwart FC earned £3,200,000.00 and is owed £3,187,654.33, because an approved adjustment recovers £12,345.67 for damaged equipment.

The Finance Director can release the batch. Its amounts are the ones the results and the approved rules give today.

The check has a limit. It compares the batch with the recorded results. If a score had been recorded wrongly, both sides would carry the same mistake.

### Could we simplify or skip this?

**You can skip this comparison if** the payment goes through `vl.settle_batch`. That function calls `vl.assert_settlement_valid`, which compares every frozen award and every obligation with a new calculation. A mismatch is refused with `VL101`.

**If someone typed payment rows by hand,** nothing would make that comparison. Keep your own list in any case. The function answers with an error or without one, and the Finance Director asked to see 32 lines.

### Try one more thing

List the awards behind the largest amount:

```sql
select
    trigger_event,
    trigger_key,
    amount
from vl.v_entitlement_component
where club_id = 204
order by amount desc, trigger_event, trigger_key;
```

To verify it, check that you have ten rows and that they add up to £9,500,000.00. Three are group wins of £200,000.00, and one is a group draw of £50,000.00.

**You can now** compare an approved batch with its source, down to the single award.

## D21-Q04 · Settle the season

### Purpose

**Level:** Expert · **You need:** a transaction and a savepoint from D17-Q03, an expected error from Day 18, and `vl.settle_batch` from Day 20

> "Pay the approved 2026 batch, once. Before you do, show me that it cannot go over the limit. Afterwards, show me that a second click pays nothing." — Finance Director

The measure is the amount paid in GBP and the number of payments. An analyst keeps the readings before and after, as evidence of what the run changed.

### Before you start

- **Data:** the Day 21 starting point, with `VL2026-FINAL` approved and unpaid. If you have already paid it, run the setup script again.
- **Open:** `vl.v_club_settlement`, `vl.prize_pool` and `vl.settlement_obligation`. Overkill also opens `vl.settlement_batch`, `vl.settlement_payment` and `vl.settlement_event`.
- **One row represents** the whole batch, as long as every club has the same status.
- **Columns to expect:** `batch_ref`, `payment_status`, `clubs`, `approved`, `paid`, `outstanding`.
- **What will change:** 32 rows in `vl.settlement_payment` and one in `vl.settlement_event`. The batch and its 32 obligations change from `approved` to `paid`.
- **How to reset:** run the whole of [setup_day21.sql](../database/scenarios/setup_day21.sql) again.

**Run the setup script between Standard and Overkill too.** On a paid batch the tests end differently. `vl.settle_batch` answers `already_settled` before it looks at the limit, so the test with the smaller pool is not refused.

By its source, `vl.pay_obligation` would also refuse with another code. It finds instalment 1 already paid with a different amount, which is `VL104` and not `VL102`.

#### Who owns the transaction?

`vl.settle_batch` pays, but it does not commit. Whoever calls it decides whether the payments stay, so the **caller owns the transaction**.

| You write | What happens to the payments |
| --- | --- |
| `begin;`, the call, `commit;` | They are kept |
| `begin;`, the call, `rollback;` | They are undone, together with the audit entry |
| The call on its own, in Auto-commit mode | They are kept as soon as the call succeeds |

If a check inside the function fails, it raises an error, and that call pays nobody.

### Your turn

Read the batch. In one transaction, make the pool a penny too small, try to pay, and roll back. In a second transaction, pay and commit.

Then make the same call again, and read the batch once more.

<details>
<summary>Hint 1</summary>

The function takes no amount. Which number in the database could you change to put the batch over the limit? How do you make sure that the change does not stay?

</details>

<details>
<summary>Hint 2</summary>

Set `approved_amount` in `vl.prize_pool` to the sum of the obligations less 0.01. Call `vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer')` three times: refused, paid and repeated.

</details>

**Check yourself:** the first call should fail with `VL102`. The second should return `settled`, 32 and £92,587,654.33. The third should return `already_settled`, 0 and £0.00.

### Standard solution

```sql
-- Step 1: the batch before anyone is paid
select
    batch_ref,
    payment_status,
    count(*) as clubs,
    sum(approved_amount) as approved,
    sum(amount_paid) as paid,
    sum(outstanding) as outstanding
from vl.v_club_settlement
group by
    batch_ref,
    payment_status;

begin;

-- A test: make the pool one penny smaller than the batch
update vl.prize_pool
set approved_amount = (select sum(net_amount) from vl.settlement_obligation) - 0.01
where pool_id = 1;

-- Expect error VL102: the batch is over the approved pool
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

rollback;

begin;

-- Step 2: pay every outstanding balance in the batch
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

commit;

-- Step 3: the same call again, as if someone had pressed the button twice
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

-- Answer: the batch after payment
select
    batch_ref,
    payment_status,
    count(*) as clubs,
    sum(approved_amount) as approved,
    sum(amount_paid) as paid,
    sum(outstanding) as outstanding
from vl.v_club_settlement
group by
    batch_ref,
    payment_status;
```

- Step 1 groups the clubs by status. One row means that all 32 are in the same state.
- `update vl.prize_pool` sets the limit to £92,587,654.32, one penny less than the batch. Only my own transaction can see this.
- The first call is refused with `VL102` and the message "Batch total 92587654.33 is over the approved pool 92587654.32". You can check the penny.
- `rollback` clears the error and puts the limit back to £100,000,000.00.
- The second transaction holds the call that pays. The function checks the approval, the date, the frozen amounts, the limit and the cash before it adds a payment.
- `commit` keeps the 32 payments, the new statuses and the audit entry together.
- Step 3 is the same call. The batch is already `paid`, so the function returns `already_settled` and adds nothing.

**A common mistake:** leaving out `commit`. The function has said `settled`, and a query in the same connection shows 32 payments. If the connection then closes, PostgreSQL undoes all of them.

It is easy to miss, because every result you saw was correct inside your own transaction. To catch it, run `rollback;` after you think you have finished, and run the last query again. If the status is still `paid`, the payment was committed.

### Overkill solution

Run the setup script before this block.

```sql
-- Step 1: the batch, its payments and its audit trail before I start
select
    batch.batch_status,
    (select count(*) from vl.settlement_obligation as obligation) as obligations,
    (select count(*) from vl.settlement_payment as payment) as payments,
    (select count(*) from vl.settlement_event as event) as events,
    (select pool.approved_amount from vl.prize_pool as pool) as pool_limit
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-FINAL';

begin;

savepoint before_tests;

-- Expect error VL102: one penny more than club 204 is owed
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-FINAL', 204, 1, 9500000.01, date '2026-12-28', 'Payments Officer') as instalment;

rollback to savepoint before_tests;

-- A second test: make the pool one penny smaller than the batch
update vl.prize_pool
set approved_amount = (select sum(obligation.net_amount) from vl.settlement_obligation as obligation) - 0.01
where pool_id = 1;

-- Expect error VL102: the batch is over the approved pool
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

rollback to savepoint before_tests;

-- Step 2: did the two refusals leave anything behind?
select
    batch.batch_status,
    (select count(*) from vl.settlement_obligation as obligation) as obligations,
    (select count(*) from vl.settlement_payment as payment) as payments,
    (select count(*) from vl.settlement_event as event) as events,
    (select pool.approved_amount from vl.prize_pool as pool) as pool_limit
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-FINAL';

-- Step 3: pay every outstanding balance in the batch
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 4: before I commit, was each club paid once and exactly?
with paid as (
    select
        payment.obligation_id,
        count(*) as payments,
        sum(payment.amount) as amount_paid
    from vl.settlement_payment as payment
    group by payment.obligation_id
)
select
    count(*) as obligations,
    count(*) filter (where paid.payments = 1) as paid_once,
    count(*) filter (where paid.amount_paid = obligation.net_amount) as paid_exactly,
    sum(obligation.net_amount) as approved,
    sum(paid.amount_paid) as paid
from vl.settlement_batch as batch
inner join vl.settlement_obligation as obligation
    on obligation.batch_id = batch.batch_id
left join paid
    on paid.obligation_id = obligation.obligation_id
where batch.batch_ref = 'VL2026-FINAL';

commit;

-- Step 5: the same call again, after the commit
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

-- Expect error VL100: a paid batch cannot be cancelled
select cancellation.outcome, cancellation.payee_count, cancellation.total_amount
from vl.cancel_settlement('VL2026-FINAL', 'Payments Officer') as cancellation;

-- Step 6: who did what, according to the audit trail?
select
    event.event_type,
    event.event_on,
    event.actor,
    event.detail
from vl.settlement_event as event
order by event.event_id;

-- Answer: the batch after payment
select
    settlement.batch_ref,
    settlement.payment_status,
    count(*) as clubs,
    sum(settlement.approved_amount) as approved,
    sum(settlement.amount_paid) as paid,
    sum(settlement.outstanding) as outstanding
from vl.v_club_settlement as settlement
group by
    settlement.batch_ref,
    settlement.payment_status;
```

Step 1 records the starting state: an approved batch, no payments, and two events from the setup.

<!-- verified-output:D21-Q04:overkill-step-1 -->
| batch_status | obligations | payments | events | pool_limit |
| --- | ---: | ---: | ---: | ---: |
| approved | 32 | 0 | 2 | 100000000.00 |

1 row.
<!-- /verified-output -->

Then come two tests in one transaction. Each goes back to the savepoint, as in D18-Q05. The third test comes after the payment.

| What I try | Code | What refuses it |
| --- | --- | --- |
| Pay club 204, Villans FC, £9,500,000.01 | `VL102` | `vl.pay_obligation`: one penny more than the club is owed |
| Pay the batch with a pool one penny too small | `VL102` | `vl.assert_settlement_valid`, called by `vl.settle_batch` |
| Cancel the batch after it is paid | `VL100` | `vl.cancel_settlement`: a batch with payments stays |

There are two limits here, one for each club and one for the batch. They share a code, so read the message as well. These are the messages from the test run, in the order of the table:

- `VL102`: "This would pay club 204 more than it is owed"
- `VL102`: "Batch total 92587654.33 is over the approved pool 92587654.32"
- `VL100`: "Batch VL2026-FINAL has payments, so it cannot be cancelled"

Step 2 reads the state again. It is the same as in Step 1, and the pool is back at £100,000,000.00.

<!-- verified-output:D21-Q04:overkill-step-2 -->
| batch_status | obligations | payments | events | pool_limit |
| --- | ---: | ---: | ---: | ---: |
| approved | 32 | 0 | 2 | 100000000.00 |

1 row.
<!-- /verified-output -->

Step 3 pays the batch.

<!-- verified-output:D21-Q04:overkill-step-3 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| settled | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

Step 4 is my gate before `commit`. It looks at each club: 32 obligations, 32 paid once and 32 paid exactly. If one of these counts were lower, I would write `rollback` instead.

<!-- verified-output:D21-Q04:overkill-step-4 -->
| obligations | paid_once | paid_exactly | approved | paid |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 32 | 32 | 92587654.33 | 92587654.33 |

1 row.
<!-- /verified-output -->

Step 5 repeats the call after the commit. This can happen in real work: the answer was slow, and somebody tried again.

<!-- verified-output:D21-Q04:overkill-step-5 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| already_settled | 0 | 0.00 |

1 row.
<!-- /verified-output -->

Step 6 reads the audit trail. It has three entries, under three different job titles. The refused calls and the repeat left none, because the functions write an entry only when they change the batch.

<!-- verified-output:D21-Q04:overkill-step-6 -->
| event_type | event_on | actor | detail |
| --- | --- | --- | --- |
| proposed | 2026-12-28 | Settlement Analyst | 32 obligations, net 92587654.33 |
| approved | 2026-12-28 | Finance Director | 32 obligations, net 92587654.33 |
| paid | 2026-12-28 | Payments Officer | 32 payments, total 92587654.33 |

3 rows.
<!-- /verified-output -->

**What it costs:** a long block that needs your attention at each refusal. In real work I would test the limits on a practice batch, as on Day 20. For the real run I would keep Steps 1, 4 and 6.

### Verified results

Both answers return one row and six columns. Both solutions leave the same state: one paid batch, 32 payments and three events.

Before, from Standard Step 1:

<!-- verified-output:D21-Q04:standard-step-1 -->
| batch_ref | payment_status | clubs | approved | paid | outstanding |
| --- | --- | ---: | ---: | ---: | ---: |
| VL2026-FINAL | approved | 32 | 92587654.33 | 0 | 92587654.33 |

1 row.
<!-- /verified-output -->

The call that pays, from Standard Step 2:

<!-- verified-output:D21-Q04:standard-step-2 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| settled | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

The repeat, from Standard Step 3:

<!-- verified-output:D21-Q04:standard-step-3 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| already_settled | 0 | 0.00 |

1 row.
<!-- /verified-output -->

After, Standard:

<!-- verified-output:D21-Q04:standard -->
| batch_ref | payment_status | clubs | approved | paid | outstanding |
| --- | --- | ---: | ---: | ---: | ---: |
| VL2026-FINAL | paid | 32 | 92587654.33 | 92587654.33 | 0.00 |

1 row.
<!-- /verified-output -->

After, Overkill:

<!-- verified-output:D21-Q04:overkill -->
| batch_ref | payment_status | clubs | approved | paid | outstanding |
| --- | --- | ---: | ---: | ---: | ---: |
| VL2026-FINAL | paid | 32 | 92587654.33 | 92587654.33 | 0.00 |

1 row.
<!-- /verified-output -->

### What it means

The batch went from £92,587,654.33 outstanding to £0.00, in 32 payments. The second click paid nothing. In the league's records, all 32 clubs, Villans FC included, are now `paid`.

What if two people click at the same moment? The function locks the prize pool before it reads the batch status. The second call therefore waits until the first transaction ends.

The automated check of this course runs that case with two connections. One returned `settled` with 32 payments. The other waited about two seconds, until the first had committed, and returned `already_settled`.

The controls guard this route only. Someone who can write to the tables could add a payment row without the function. A production system would also restrict who may write.

### Could we simplify or skip this?

**You can skip looking for an earlier payment before you call the function if** you call `vl.settle_batch` with the same batch reference. It reads the status under a lock and pays only what is still open.

Two unique constraints stand behind it. `settlement_payment_payment_ref_uq` refuses a payment reference that exists already. `settlement_payment_instalment_uq` refuses the same instalment number twice for one club in a batch.

**If you paid by typing rows,** the constraints would still refuse an exact repeat. They would not refuse a second instalment that takes a club above its amount, because no constraint compares payments with what is owed. The check `payments_within_obligation` would report it, but only when someone runs it. Keep the reading after the run, whichever route you use.

### Try one more thing

Make a spelling mistake in the reference:

```sql
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINALE', date '2026-12-28', 'Payments Officer');
```

To verify it, look at the code. The source of the function refuses an unknown reference with `VL104` and "No batch with reference VL2026-FINALE", before it writes anything. The automated run does not make this call, so your own screen is the evidence.

Then run the last query of the Standard block. It should still show `paid`, 32 clubs and nothing outstanding.

**You can now** pay a batch once, say who decided to keep the payments, and explain why the same call pays nothing the second time.

## D21-Q05 · Deliver the settlement report and dashboard

### Purpose

**Level:** Expert · **You need:** the paid batch from D21-Q04, and the reconciliation from D20-Q05

> "Close the 2026 season for me. I want what each club received, where the league stands on 28 December, and proof that approved, due, paid, outstanding and unallocated all agree. If something does not, name the rows." — Chair of the Finance Committee

The measure is the difference in GBP between two readings of the same amount. An analyst delivers the report and the evidence together, so that a reader does not have to take the report on trust.

### Before you start

- **Data:** the paid batch from D21-Q04. If you skipped that exercise, run the setup script, and this one pays the batch for you.
- **Open:** `vl.v_club_settlement`, `vl.v_competition_dashboard`, `vl.v_cash_movement`, `vl.settlement_payment` and `vl.prize_pool`. Overkill also opens `vl.settlement_batch`, `vl.settlement_obligation`, `vl.settlement_obligation_component`, `vl.prize_adjustment`, `vl.v_club_entitlement`, `vl.v_club_financial_year`, `vl.opening_cash`, `vl.named_date` and `vl.club`.
- **One row represents** one comparison in the answer. In the two reports before it, one row represents a club or a measure.
- **Columns to expect:** `check_no`, `comparison`, `first_amount`, `second_amount`, `difference`.
- **What will change:** nothing after D21-Q04. From an unpaid batch, the same changes as in D21-Q04.
- **How to reset:** run the whole of [setup_day21.sql](../database/scenarios/setup_day21.sql) again.

The block starts by calling `vl.settle_batch`, even though you have just paid. That is on purpose. The call either pays the open balances or finds nothing to pay. Both routes end with a paid batch, 32 payments and three events.

| Where you come from | What Step 1 shows |
| --- | --- |
| D21-Q04, batch already paid | `already_settled`, 0 and 0.00 |
| The setup script, batch unpaid | `settled`, 32 and 92587654.33 |

These are the five amounts and the rules that connect them:

| Amount | Meaning | Rule |
| --- | --- | --- |
| Due | What the clubs have earned | Gross awards plus approved adjustments |
| Approved | The part of it that may be paid | Here, all of it |
| Paid | The payments recorded | The sum of the payment rows |
| Outstanding | Money still owed to clubs | Approved minus paid |
| Unallocated | The part of the pool that is owed to nobody | Pool limit minus due. Here that is also the pool limit minus approved |

### Your turn

Make sure the batch is paid. Show the club settlement report and the competition dashboard. Then compare the amounts in pairs, one row for each pair, with the difference.

<details>
<summary>Hint 1</summary>

A report cannot confirm itself. For each total in the report, where else in the database is the same amount recorded?

</details>

<details>
<summary>Hint 2</summary>

Put the report totals in one CTE, and the same amounts read from other places in another. The organiser's cash is in `vl.v_cash_movement`, with owner 1 and a negative sign. Stack the pairs with `union all`.

</details>

**Check yourself:** you should have 32 clubs, 23 measures and six comparisons. All six differences should be `0.00`. The unallocated amount should be £7,412,345.67.

### Standard solution

```sql
begin;

-- Step 1: make sure the batch is paid. After D21-Q04 this adds nothing
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer');

commit;

-- Step 2: the club settlement report, one row for each club
select
    club_name,
    classification,
    gross_entitlement,
    adjustments,
    net_entitlement,
    amount_paid,
    outstanding,
    payment_status
from vl.v_club_settlement
order by display_order;

-- Step 3: the competition dashboard, one row for each measure
select
    section,
    measure,
    amount
from vl.v_competition_dashboard
order by line_no;

-- Answer: six comparisons that should each end on 0.00
with report as (
    select
        sum(gross_entitlement) as gross,
        sum(adjustments) as adjustments,
        sum(net_entitlement) as due,
        sum(approved_amount) as approved,
        sum(amount_paid) as paid,
        sum(outstanding) as outstanding
    from vl.v_club_settlement
),
ledger as (
    select
        (select approved_amount from vl.prize_pool) as pool_limit,
        (select amount from vl.v_competition_dashboard where line_no = 39) as unallocated,
        (select sum(amount) from vl.settlement_payment) as payments,
        (
            select -sum(signed_amount)
            from vl.v_cash_movement
            where source_table = 'settlement_payment'
                and owner_id = 1
        ) as cash_out
),
check_line as (
    select
        1 as check_no,
        'gross awards plus adjustments against due' as comparison,
        report.gross + report.adjustments as first_amount,
        report.due as second_amount
    from report
    union all
    select
        2 as check_no,
        'due against approved' as comparison,
        report.due as first_amount,
        report.approved as second_amount
    from report
    union all
    select
        3 as check_no,
        'due minus paid against outstanding' as comparison,
        report.due - report.paid as first_amount,
        report.outstanding as second_amount
    from report
    union all
    select
        4 as check_no,
        'pool limit minus approved against unallocated' as comparison,
        ledger.pool_limit - report.approved as first_amount,
        ledger.unallocated as second_amount
    from report
    cross join ledger
    union all
    select
        5 as check_no,
        'paid in the report against payment rows' as comparison,
        report.paid as first_amount,
        ledger.payments as second_amount
    from report
    cross join ledger
    union all
    select
        6 as check_no,
        'payment rows against organiser cash out' as comparison,
        ledger.payments as first_amount,
        ledger.cash_out as second_amount
    from ledger
)
select
    check_no,
    comparison,
    first_amount,
    second_amount,
    first_amount - second_amount as difference
from check_line
order by check_no;
```

- Step 1 makes the call explained above. It says `already_settled` if you come from D21-Q04, and `settled` if you come from the setup script.
- Step 2 reads the finished report view. `outstanding` should be 0.00 on all 32 rows.
- Step 3 reads the organiser's side: operating figures, cash and prize pool.
- `report` adds up the club report into one row.
- `ledger` collects the same amounts from other places: the pool, the dashboard, the payment rows and the organiser's cash movements. The minus sign turns money going out into a positive amount.
- `check_line` stacks six pairs, and the last `select` subtracts them in one place.

**A common mistake:** reporting the £7,412,345.67 as money still owed to clubs. It sits near the outstanding line on the dashboard, and both sound like unfinished business.

Outstanding is a debt, and it is £0.00. Unallocated is a spare limit.

To catch the mix-up, ask which club would receive the money. Nobody can name one, because the 32 obligations are paid in full.

### Overkill solution

```sql
begin;

-- Step 1: make sure the batch is paid. After D21-Q04 this adds nothing
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-FINAL', date '2026-12-28', 'Payments Officer') as settlement;

commit;

-- Step 2: which rows lead from the pool limit to the unallocated amount?
with bridge as (
    select
        1 as line_no,
        'Approved pool' as item,
        pool.approved_amount as amount
    from vl.prize_pool as pool
    union all
    select
        2 as line_no,
        'Gross awards, 32 clubs' as item,
        -sum(component.amount) as amount
    from vl.settlement_obligation_component as component
    union all
    select
        2 + row_number() over (order by adjustment.adjustment_ref) as line_no,
        concat(adjustment.adjustment_ref, ', ', club.club_name) as item,
        -adjustment.amount as amount
    from vl.prize_adjustment as adjustment
    inner join vl.club as club
        on club.club_id = adjustment.club_id
    where adjustment.status = 'approved'
)
select
    bridge.line_no,
    bridge.item,
    bridge.amount,
    sum(bridge.amount) over (order by bridge.line_no) as left_in_pool
from bridge
order by bridge.line_no;

-- Step 3: the batch audit. Is every club in the batch right on its own?
with award_total as (
    select
        component.obligation_id,
        sum(component.amount) as awards
    from vl.settlement_obligation_component as component
    group by component.obligation_id
),
paid as (
    select
        payment.obligation_id,
        count(*) as payments,
        sum(payment.amount) as amount_paid
    from vl.settlement_payment as payment
    group by payment.obligation_id
)
select
    batch.batch_ref,
    count(*) as clubs,
    count(*) filter (
        where award_total.awards + obligation.adjustment_amount = obligation.net_amount
    ) as awards_add_up,
    count(*) filter (where paid.payments = 1) as paid_once,
    count(*) filter (where paid.amount_paid = obligation.net_amount) as paid_exactly,
    count(*) filter (where paid.amount_paid > obligation.net_amount) as paid_too_much,
    count(*) filter (where paid.obligation_id is null) as not_paid
from vl.settlement_batch as batch
inner join vl.settlement_obligation as obligation
    on obligation.batch_id = batch.batch_id
left join award_total
    on award_total.obligation_id = obligation.obligation_id
left join paid
    on paid.obligation_id = obligation.obligation_id
where batch.batch_ref = 'VL2026-FINAL'
group by batch.batch_ref;

-- Step 4: what did the prize change for three clubs with different seasons?
with cash_position as (
    select
        opening.entity_id as club_id,
        opening.amount + sum(movement.signed_amount) filter (
            where movement.source_table <> 'settlement_payment'
        ) as cash_before_prizes,
        opening.amount + sum(movement.signed_amount) as cash_after_prizes
    from vl.opening_cash as opening
    inner join vl.v_cash_movement as movement
        on movement.owner_id = opening.entity_id
        and movement.cash_date >= opening.as_of_date
    where opening.entity_id in (202, 204, 306)
        and movement.cash_date <= (
            select dates.as_of_date
            from vl.named_date as dates
            where dates.date_code = 'SETTLEMENT'
        )
    group by
        opening.entity_id,
        opening.amount
)
select
    settlement.club_name,
    settlement.classification,
    finance.operating_result,
    settlement.net_entitlement as prize,
    finance.post_distribution_result,
    round(finance.operating_costs / 12, 2) as average_month_of_costs,
    cash_position.cash_before_prizes,
    cash_position.cash_after_prizes
from vl.v_club_settlement as settlement
inner join vl.v_club_financial_year as finance
    on finance.club_id = settlement.club_id
    and finance.financial_year = 2026
inner join cash_position
    on cash_position.club_id = settlement.club_id
order by settlement.display_order;

-- Answer: the same six comparisons, from the tables behind the reports
with club_line as (
    select
        obligation.obligation_id,
        obligation.adjustment_amount,
        obligation.net_amount,
        case
            when obligation.obligation_status in ('approved', 'partially_paid', 'paid') then obligation.net_amount
            else 0.00
        end as approved_amount
    from vl.settlement_batch as batch
    inner join vl.settlement_obligation as obligation
        on obligation.batch_id = batch.batch_id
    where batch.batch_ref = 'VL2026-FINAL'
),
award_total as (
    select
        component.obligation_id,
        sum(component.amount) as awards
    from vl.settlement_obligation_component as component
    group by component.obligation_id
),
paid as (
    select
        payment.obligation_id,
        sum(payment.amount) as amount_paid
    from vl.settlement_payment as payment
    group by payment.obligation_id
),
report as (
    select
        sum(award_total.awards) as gross,
        sum(club_line.adjustment_amount) as adjustments,
        sum(club_line.net_amount) as due,
        sum(club_line.approved_amount) as approved,
        sum(coalesce(paid.amount_paid, 0.00)) as paid,
        sum(club_line.approved_amount - coalesce(paid.amount_paid, 0.00)) as outstanding
    from club_line
    left join award_total
        on award_total.obligation_id = club_line.obligation_id
    left join paid
        on paid.obligation_id = club_line.obligation_id
),
ledger as (
    select
        (select pool.approved_amount from vl.prize_pool as pool) as pool_limit,
        (
            select pool.approved_amount - sum(entitlement.net_amount)
            from vl.prize_pool as pool
            inner join vl.v_club_entitlement as entitlement
                on entitlement.season_id = pool.season_id
            group by pool.approved_amount
        ) as unallocated,
        (select sum(payment.amount) from vl.settlement_payment as payment) as payments,
        (
            select -sum(movement.signed_amount)
            from vl.v_cash_movement as movement
            where movement.source_table = 'settlement_payment'
                and movement.owner_id = 1
        ) as cash_out
),
check_line as (
    select
        1 as check_no,
        'gross awards plus adjustments against due' as comparison,
        report.gross + report.adjustments as first_amount,
        report.due as second_amount
    from report
    union all
    select
        2 as check_no,
        'due against approved' as comparison,
        report.due as first_amount,
        report.approved as second_amount
    from report
    union all
    select
        3 as check_no,
        'due minus paid against outstanding' as comparison,
        report.due - report.paid as first_amount,
        report.outstanding as second_amount
    from report
    union all
    select
        4 as check_no,
        'pool limit minus approved against unallocated' as comparison,
        ledger.pool_limit - report.approved as first_amount,
        ledger.unallocated as second_amount
    from report
    cross join ledger
    union all
    select
        5 as check_no,
        'paid in the report against payment rows' as comparison,
        report.paid as first_amount,
        ledger.payments as second_amount
    from report
    cross join ledger
    union all
    select
        6 as check_no,
        'payment rows against organiser cash out' as comparison,
        ledger.payments as first_amount,
        ledger.cash_out as second_amount
    from ledger
)
select
    check_line.check_no,
    check_line.comparison,
    check_line.first_amount,
    check_line.second_amount,
    check_line.first_amount - check_line.second_amount as difference
from check_line
order by check_line.check_no;
```

Step 1 is the same call. The automated check gives each solution a fresh, unpaid batch, so the result shown here says `settled`.

If you have paid already, yours says `already_settled`, 0 and `0.00`. The function returns before it writes anything, so the steps after it read the same paid batch either way.

<!-- verified-output:D21-Q05:overkill-step-1 -->
| outcome | payee_count | total_amount |
| --- | ---: | ---: |
| settled | 32 | 92587654.33 |

1 row.
<!-- /verified-output -->

Step 2 explains the unallocated amount with named rows. It starts from the pool limit, takes away the gross awards, and then applies each approved adjustment.

A deduction leaves more in the pool, so it appears here with a plus sign. The last line reaches £7,412,345.67.

<!-- verified-output:D21-Q05:overkill-step-2 -->
| line_no | item | amount | left_in_pool |
| ---: | --- | ---: | ---: |
| 1 | Approved pool | 100000000.00 | 100000000.00 |
| 2 | Gross awards, 32 clubs | -92700000.00 | 7300000.00 |
| 3 | ADJ-2026-001, Roten Bullen FC | 150000.00 | 7450000.00 |
| 4 | ADJ-2026-002, Schwaben FC | -50000.00 | 7400000.00 |
| 5 | ADJ-2026-003, Blauw-Zwart FC | 12345.67 | 7412345.67 |

5 rows.
<!-- /verified-output -->

Step 3 is the batch audit. Totals can hide two mistakes that cancel out, so this query tests each club and counts how many pass. You should see 32 in the first four counts and 0 in the last two.

<!-- verified-output:D21-Q05:overkill-step-3 -->
| batch_ref | clubs | awards_add_up | paid_once | paid_exactly | paid_too_much | not_paid |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| VL2026-FINAL | 32 | 32 | 32 | 32 | 0 | 0 |

1 row.
<!-- /verified-output -->

Step 4 compares the results and the money of three clubs in 2026:

- **Giallorossi FC** reached the final and made an operating loss of £4,650,412.44. The broadcast share and the prize turn that into £3,434,436.05 after distributions.
- **Submarino FC** went out in the group stage and made an operating profit of £9,009,491.16, more than either finalist.
- **Villans FC** had £5,035,947.23 in cash before prizes. An average month of its costs is £5,370,212.24, so the champion did not hold enough for one more average month. After the prize it holds £14,535,947.23.

<!-- verified-output:D21-Q05:overkill-step-4 -->
| club_name | classification | operating_result | prize | post_distribution_result | average_month_of_costs | cash_before_prizes | cash_after_prizes |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Villans FC | Champion | 1557453.18 | 9500000.00 | 12413513.79 | 5370212.24 | 5035947.23 | 14535947.23 |
| Giallorossi FC | Runner-up | -4650412.44 | 6850000.00 | 3434436.05 | 8304201.04 | 28781298.44 | 35631298.44 |
| Submarino FC | Group stage | 9009491.16 | 1700000.00 | 11641309.34 | 3082542.40 | 11034534.27 | 12734534.27 |

3 rows.
<!-- /verified-output -->

The answer makes the same six comparisons without the two report views. It adds up the obligations, frozen awards and payments directly. It still uses the entitlement view and the cash view.

**What it costs:** a long query that repeats work the views have already done. Step 3 is the one to keep. It is short, it looks at single clubs, and it can fail.

### Verified results

Both answers return six rows and five columns in the same sequence, sorted by `check_no`.

The club settlement report, from Standard Step 2:

<!-- verified-output:D21-Q05:standard-step-2 -->
| club_name | classification | gross_entitlement | adjustments | net_entitlement | amount_paid | outstanding | payment_status |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| Villans FC | Champion | 9500000.00 | 0.00 | 9500000.00 | 9500000.00 | 0.00 | paid |
| Giallorossi FC | Runner-up | 6850000.00 | 0.00 | 6850000.00 | 6850000.00 | 0.00 | paid |
| Blaugrana FC | Semi-finalist | 4700000.00 | 0.00 | 4700000.00 | 4700000.00 | 0.00 | paid |
| Gunners FC | Semi-finalist | 4500000.00 | 0.00 | 4500000.00 | 4500000.00 | 0.00 | paid |
| Reds FC | Quarter-finalist | 3700000.00 | 0.00 | 3700000.00 | 3700000.00 | 0.00 | paid |
| Verdiblancos FC | Quarter-finalist | 3600000.00 | 0.00 | 3600000.00 | 3600000.00 | 0.00 | paid |
| Kanaryalar FC | Quarter-finalist | 3550000.00 | 0.00 | 3550000.00 | 3550000.00 | 0.00 | paid |
| Dragões FC | Quarter-finalist | 3700000.00 | 0.00 | 3700000.00 | 3700000.00 | 0.00 | paid |
| Nerazzurri FC | Round of 16 | 3200000.00 | 0.00 | 3200000.00 | 3200000.00 | 0.00 | paid |
| Blauw-Zwart FC | Round of 16 | 3200000.00 | -12345.67 | 3187654.33 | 3187654.33 | 0.00 | paid |

First 10 of 32 rows.
<!-- /verified-output -->

The competition dashboard, from Standard Step 3. The plain `0` is the same zero as `0.00`:

<!-- verified-output:D21-Q05:standard-step-3 rows=1-23 -->
| section | measure | amount |
| --- | --- | ---: |
| Operating | Revenue, budget | 260000000.00 |
| Operating | Revenue, recognised | 260236866.00 |
| Operating | Operating costs, budget | 120000000.00 |
| Operating | Operating costs, recognised | 118400000.00 |
| Operating | Operating surplus | 141836866.00 |
| Operating | Broadcast distribution to clubs | 40000000.00 |
| Operating | Prize awards recognised | 92587654.33 |
| Operating | Surplus after distributions | 9249211.67 |
| Cash | Cash before prizes | 137236866.00 |
| Cash | Unpaid operating costs | 6400000.00 |
| Cash | Liquidity reserve | 30000000.00 |
| Cash | Funding headroom for prizes | 100836866.00 |
| Cash | Cash after prizes paid | 44649211.67 |
| Prize pool | Pool ceiling | 110000000.00 |
| Prize pool | Approved pool | 100000000.00 |
| Prize pool | Gross entitlement | 92700000.00 |
| Prize pool | Approved adjustments | -112345.67 |
| Prize pool | Net entitlement | 92587654.33 |
| Prize pool | Net entitlement not yet approved for payment | 0 |
| Prize pool | Net entitlement approved for payment | 92587654.33 |
| Prize pool | Prizes paid | 92587654.33 |
| Prize pool | Approved and still owed to clubs | 0.00 |
| Prize pool | Pool not allocated to any club | 7412345.67 |

Rows 1 to 23 of 23.
<!-- /verified-output -->

Standard:

<!-- verified-output:D21-Q05:standard -->
| check_no | comparison | first_amount | second_amount | difference |
| ---: | --- | ---: | ---: | ---: |
| 1 | gross awards plus adjustments against due | 92587654.33 | 92587654.33 | 0.00 |
| 2 | due against approved | 92587654.33 | 92587654.33 | 0.00 |
| 3 | due minus paid against outstanding | 0.00 | 0.00 | 0.00 |
| 4 | pool limit minus approved against unallocated | 7412345.67 | 7412345.67 | 0.00 |
| 5 | paid in the report against payment rows | 92587654.33 | 92587654.33 | 0.00 |
| 6 | payment rows against organiser cash out | 92587654.33 | 92587654.33 | 0.00 |

6 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D21-Q05:overkill -->
| check_no | comparison | first_amount | second_amount | difference |
| ---: | --- | ---: | ---: | ---: |
| 1 | gross awards plus adjustments against due | 92587654.33 | 92587654.33 | 0.00 |
| 2 | due against approved | 92587654.33 | 92587654.33 | 0.00 |
| 3 | due minus paid against outstanding | 0.00 | 0.00 | 0.00 |
| 4 | pool limit minus approved against unallocated | 7412345.67 | 7412345.67 | 0.00 |
| 5 | paid in the report against payment rows | 92587654.33 | 92587654.33 | 0.00 |
| 6 | payment rows against organiser cash out | 92587654.33 | 92587654.33 | 0.00 |

6 rows.
<!-- /verified-output -->

### What it means

Read the answer from the top. The clubs earned £92,587,654.33 after adjustments, all of it was approved, and all of it was paid.

Nothing is outstanding. The cash view shows the same amount leaving the organiser. That view is built from the payment rows, so comparison 6 tests the reporting. In a real league I would compare the payments with a bank statement.

On the dashboard, the league keeps £44,649,211.67 in cash after the prizes. Of that, £6,400,000.00 is for operating costs not yet paid and £30,000,000.00 is the reserve. That leaves £8,249,211.67, the same headroom as in D21-Q03 Step 4. The Finance Committee can discuss that amount.

A prize is not a cure. Villans FC holds more cash, but its operating result was £1,557,453.18, and a £9,500,000.00 prize may not come again.

These figures use the season's early close on 28 December 2026. They describe a fictional league, and they say nothing about a real one.

### Could we simplify or skip this?

**You can skip comparisons 1 and 3 if** the integrity checks have passed on the settled database. `club_settlement_report` tests both rules for each club, and `payments_within_obligation` compares each club's payments with its amount. You find them in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql).

**If nobody ran them,** the report would still look complete. Its totals come from one view, so they could agree with each other and still disagree with the payment rows. Keep comparison 5 beside any payment report, because it reaches outside the report.

### Try one more thing

Open the finished report, [final_settlement.sql](../reports/final_settlement.sql), and run it with **SQL Editor > Execute SQL script**.

To verify it, check that you get three results. After the payment, the second shows 32 clubs and two differences of zero, and the third lists 32 payments. In that list, find `VL2026-FINAL-204-01`: £9,500,000.00 for Villans FC.

The automated run opens this report twice: with no batch, when the payment list is empty, and again after it has paid the batch. The figures above come from the second run.

**You can now** deliver a settlement report together with the comparisons that support it.

## Phase 4 recap

That was the last exercise, and the end of Phase 4. Here is what each day added:

| Day | What I can do now | The question I ask first |
| --- | --- | --- |
| 17 | Read a query plan and test an index | How many rows did it read, and how many did it need? |
| 18 | Find bad rows and undo a failed change | What can this check not see? |
| 19 | Turn results into awards | Is this paid per club, per match or per stage? |
| 20 | Rehearse a payment and test its controls | Which state is this amount in? |
| 21 | Settle once, and reconcile | Who can undo this, and how would I know it is right? |

## Reflection

Today one function call moved 32 obligations from approved to paid. Most of the work was around it: a check before, a gate in the middle and a comparison after. The habit I am keeping is to decide what would make me roll back before I run the call.

Before you close DBeaver, explain to someone, or write down, why `already_settled` is a good answer and not an error. Then say why £7,412,345.67 is not a debt.

**Optional next action:** audit the batch yourself, as described below.

## The end of the course

On [Day 01](day-01.md) I listed 32 clubs. Now each of them has a place, an amount and a payment reference. You can trace the amount back to matches, rules and approved adjustments.

### Run the final reports

Each report is one file, and all four only read. Open the file and choose **SQL Editor > Execute SQL script**. Run them after D21-Q04, because two of them show the state of the batch.

| Report | The question it answers |
| --- | --- |
| [tournament_standings.sql](../reports/tournament_standings.sql) | Who finished where? |
| [prize_distribution.sql](../reports/prize_distribution.sql) | What did the rules award, before and after adjustments? |
| [final_settlement.sql](../reports/final_settlement.sql) | What was each club owed and paid? |
| [competition_dashboard.sql](../reports/competition_dashboard.sql) | Where does the league stand? |

The first two show the same figures before and after the payment. The other two change with it. With no batch, the settlement report shows `not proposed` for every club and an empty payment list. The dashboard then shows no prizes paid. The automated run opens these two again after it has paid the batch: the settlement report then shows `paid` for all 32 clubs, and the dashboard shows £92,587,654.33 of prizes paid.

`prize_distribution.sql` came with Day 19, and the other three are new today. Three more came with earlier days: [club_financial_performance.sql](../reports/club_financial_performance.sql) with Day 10, and [competition_revenue.sql](../reports/competition_revenue.sql) and [competition_expenses.sql](../reports/competition_expenses.sql) with Day 15.

### Audit the batch

Step 3 of the D21-Q05 Overkill solution is a short audit. An audit is worth more once you have seen it fail:

1. Run it now. `clubs`, `awards_add_up`, `paid_once` and `paid_exactly` should all be 32, and the last two columns 0.
2. Run the setup script, then the audit again. The batch is now approved and has no payments. `awards_add_up` should stay at 32, `paid_once` and `paid_exactly` should fall to 0, and `not_paid` should rise to 32.
3. Run the call from Step 1 of D21-Q05 to pay the batch, and the audit once more. You should be back at the first answer.

The automated run made this audit only on a paid batch. The numbers in step 2 follow from the query and from the 32 unpaid obligations it read before D21-Q04. Your own screen is the evidence.

### Leave the database tidy

If you want to go back to an earlier day, run [reset_settlement.sql](../database/maintenance/reset_settlement.sql). A saved settlement changes the finance reports, because prizes count as income once a batch is approved. Run it before [run_all_checks.sql](../database/checks/run_all_checks.sql) too, which skips its settlement test while a batch exists.

### What you can do now, and what this does not make you

If you worked through the exercises, you have practised asking what one row of a table represents. You have joined, grouped and ranked, and checked for rows that were lost or repeated.

You have kept unknown apart from zero, and earned apart from paid. You have changed data inside a transaction, and checked an answer by a second route.

Twenty-one days will not make anyone an expert. This database is small, its rows were made for teaching, and its faults were planted where you could find them. Real work can bring faults that nobody planned, colleagues who need an answer today, and rules that nobody wrote down.

What carries over is the order of work. Ask what a row represents, count before you trust, and compare the result with something that could disagree.
