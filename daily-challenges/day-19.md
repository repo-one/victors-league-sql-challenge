# Day 19 · Calculate entitlements

The matches are over, and the clubs are asking what they have earned. The league approved its prize rules before the season, and it has approved a pool of £100,000,000.

Today I turn the recorded results into money, one award at a time. Then I put the parts together for all 32 clubs and reconcile them to the pool.

[SQL for today](day-19.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can price an event from a table of rules, and say who is eligible and why. You can reach a total in two ways and compare them. You can also explain why an entitlement is neither an approval nor a payment.

## One-minute recap

On [Day 18](day-18.md) I tested two files before anything was loaded. Four ideas come back today:

- A repeated record is defined by its business key, not by how the row looks. Today the key of an award decides how often it counts: once per club, per match or per stage.
- An empty link can be fine, while a reference to nothing is an error. Most clubs have no adjustment today, and that is a normal gap.
- A gap against a control total is explained only when specific rows add up to it. Today I work out each total a second way, from the rates in the rules and a few counts.
- A rollback left the books as they were. Today needs none, because every query only reads.

Two older ideas do much of the work:

- The two-sided match list from [Day 09](day-09.md) gives one row per club per match.
- Conditional totals with `filter` from [Day 07](day-07.md) put several measures on one line.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. If you stopped in the middle of Day 18, run `rollback;` first.
2. In DBeaver, open [day-19.sql](day-19.sql) and check that the editor uses your `victors_league` connection.
3. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select
    trigger_event,
    description,
    amount
from vl.prize_rule
order by amount desc;
```

You should see nine rules, from £5,000,000.00 down to £50,000.00. Each one names the event that earns the award in `trigger_event`, and gives its price in `amount`.

### The rule for today

No prize amount is typed into a query. The price comes from `vl.prize_rule`, and the reason comes from a recorded result. If the league changes a price, the queries stay the same.

A rule gives a price. It does not say which clubs earned it. Working that out is the job of each exercise:

| Exercise | One award for each | Who is eligible |
| --- | --- | --- |
| D19-Q01 | Club | It entered, and its entry is `eligible` |
| D19-Q02 | Club and group match | It won or drew the match |
| D19-Q03 | Club and stage | It finished in the top two of its group, or played in the round |
| D19-Q04 | Place in the final | It won or lost the final |

### Three words to keep apart

An **entitlement** is what the rules say a club has earned, after approved adjustments. It is a calculation. An approval is a decision that someone makes and records, and a payment moves cash.

The league has approved the rules, the pool and three adjustments. It has not approved any club's prize for payment, and it has paid none. The [financial model](../FINANCIAL_MODEL.md#prize-rules) has the full rules.

The database holds one season. After D19-Q01 I leave the season out of my queries, and D19-Q05 says what that depends on.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks.

| Exercise | Jump to an answer |
| --- | --- |
| [D19-Q01 · Calculate the participation awards](#d19-q01--calculate-the-participation-awards) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D19-Q02 · Calculate the win and draw awards](#d19-q02--calculate-the-win-and-draw-awards) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D19-Q03 · Calculate the stage awards](#d19-q03--calculate-the-stage-awards) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D19-Q04 · Calculate the finalist awards](#d19-q04--calculate-the-finalist-awards) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D19-Q05 · Assemble every club's entitlement](#d19-q05--assemble-every-clubs-entitlement) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D19-Q01 · Calculate the participation awards

### Purpose

**Level:** Expert · **You need:** the inner join from D06-Q02, and the left join from D06-Q03

> "Start with the simplest award. For the 2026 season, list every club that earned the participation award, and the amount." — Prize Fund Manager

The measure is the participation award in GBP, once for each eligible club. An analyst starts here because the total is easy to check by hand, so a fault in the method shows early.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.season_entry`, `vl.prize_ruleset`, `vl.prize_rule` and `vl.club`. Overkill also opens `vl.v_entitlement_component`.
- **One row represents** one club with an eligible entry in the season.
- **Columns to expect:** `club_id`, `club_name`, `entry_status`, `award_amount`.

A **ruleset** is one version of the prize rules. `vl.prize_ruleset` holds the versions, with a status of `draft`, `approved` or `superseded`. Only an approved version may price an award.

### Your turn

List each club with an eligible entry and the amount of the approved `entry` rule. Sort by `club_id`.

<details>
<summary>Hint 1</summary>

An entry does not hold a ruleset number. Which column do an entry and a ruleset have in common?

</details>

<details>
<summary>Hint 2</summary>

Join `vl.season_entry` to `vl.prize_ruleset` on `season_id`, and keep the approved version. Then join `vl.prize_rule` on `ruleset_id`, and keep one `trigger_event`.

</details>

**Check yourself:** you should have 32 rows of £1,500,000.00. Together they make £48,000,000.00.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    entry.entry_status,
    rule.amount as award_amount
from vl.season_entry as entry
inner join vl.prize_ruleset as ruleset
    on ruleset.season_id = entry.season_id
    and ruleset.status = 'approved'
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
    and rule.trigger_event = 'entry'
inner join vl.club as club
    on club.club_id = entry.club_id
where entry.entry_status = 'eligible'
order by club.club_id;
```

- `ruleset.season_id = entry.season_id` finds the rules for the season that the club entered.
- `ruleset.status = 'approved'` leaves out any draft or replaced version.
- `rule.trigger_event = 'entry'` picks one rule out of nine.
- `where entry.entry_status = 'eligible'` decides who earns the award. A club that withdrew could stay in the table with the status `withdrawn`, and this line would leave it out.

**A common mistake:** leaving out `rule.trigger_event = 'entry'`. Each club then meets all nine rules. The result has 288 rows and adds up to £371,200,000.00, more than three times the whole pool.

It is easy to miss, because there is no error, and each row holds a real club and a real price. The clue is the repeat: the first nine rows are all Roten FC. To catch it, compare the row count with the number of eligible clubs, which Step 2 below shows.

### Overkill solution

```sql
-- Step 1: which rules are approved, and what does each one pay?
select
    ruleset.ruleset_ref,
    rule.trigger_event,
    rule.award_group,
    rule.award_basis,
    rule.exclusive_group,
    rule.amount
from vl.prize_ruleset as ruleset
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
where ruleset.status = 'approved'
order by
    rule.amount desc,
    rule.trigger_event;

-- Step 2: who entered, and with which status?
select
    entry.entry_status,
    count(*) as entries,
    count(distinct entry.club_id) as different_clubs
from vl.season_entry as entry
group by entry.entry_status
order by entry.entry_status;

-- Step 3: does count times rate agree with the database's own view?
with eligible as (
    select count(*) as entries
    from vl.season_entry as entry
    where entry.entry_status = 'eligible'
),
priced_by_view as (
    select sum(component.amount) as view_total
    from vl.v_entitlement_component as component
    where component.trigger_event = 'entry'
)
select
    eligible.entries,
    rule.amount as amount_each,
    eligible.entries * rule.amount as count_times_rate,
    priced_by_view.view_total
from vl.prize_ruleset as ruleset
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
cross join eligible
cross join priced_by_view
where ruleset.status = 'approved'
    and rule.trigger_event = 'entry';

-- Answer: the same awards, starting from the club register and keeping every club
select
    club.club_id,
    club.club_name,
    entry.entry_status,
    case
        when entry.entry_status = 'eligible' then rule.amount
        else 0.00
    end as award_amount
from vl.club as club
left join vl.season_entry as entry
    on entry.club_id = club.club_id
left join vl.prize_ruleset as ruleset
    on ruleset.season_id = entry.season_id
    and ruleset.status = 'approved'
left join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
    and rule.trigger_event = 'entry'
order by club.club_id;
```

Step 1 lists the approved rules. `award_basis` says what earns each award: an entry, a match, a stage or a place in the final.

`exclusive_group` is NULL for seven rules, which marks them as awards that stack with every other one. The first two rows share the value `final_placing`, and D19-Q04 comes back to them.

<!-- verified-output:D19-Q01:overkill-step-1 -->
| ruleset_ref | trigger_event | award_group | award_basis | exclusive_group | amount |
| --- | --- | --- | --- | --- | ---: |
| VL2026-RULES-V1 | champion | finalist | placement | final_placing | 5000000.00 |
| VL2026-RULES-V1 | runner_up | finalist | placement | final_placing | 2500000.00 |
| VL2026-RULES-V1 | entry | participation | per_entry | [NULL] | 1500000.00 |
| VL2026-RULES-V1 | sf_appearance | stage | per_stage | [NULL] | 1000000.00 |
| VL2026-RULES-V1 | qf_appearance | stage | per_stage | [NULL] | 650000.00 |
| VL2026-RULES-V1 | group_qualified | qualification | per_stage | [NULL] | 400000.00 |
| VL2026-RULES-V1 | r16_appearance | stage | per_stage | [NULL] | 300000.00 |
| VL2026-RULES-V1 | group_win | group_result | per_match | [NULL] | 200000.00 |
| VL2026-RULES-V1 | group_draw | group_result | per_match | [NULL] | 50000.00 |

9 rows.
<!-- /verified-output -->

Step 2 counts the entries by status. There is one line: 32 eligible entries from 32 different clubs. No club has withdrawn.

<!-- verified-output:D19-Q01:overkill-step-2 -->
| entry_status | entries | different_clubs |
| --- | ---: | ---: |
| eligible | 32 | 32 |

1 row.
<!-- /verified-output -->

Step 3 gets the total in two ways. The rule gives 32 × £1,500,000.00.

The database has its own calculation, the view `vl.v_entitlement_component`, with one row for each award. Both give £48,000,000.00.

<!-- verified-output:D19-Q01:overkill-step-3 -->
| entries | amount_each | count_times_rate | view_total |
| ---: | ---: | ---: | ---: |
| 32 | 1500000.00 | 48000000.00 | 48000000.00 |

1 row.
<!-- /verified-output -->

I use that view all day as a control, and I do not build an answer from it. It was written separately from my queries, but it reads the same results and rules. So it can catch many faults in my SQL, and it cannot catch a wrong score.

Later today, some of my queries read the same group table and tie views as it does. A fault in one of those would show in both.

The answer starts from `vl.club` and keeps every club. A withdrawn club would show its status and 0.00, where the Standard answer would leave it out. Today both give the same 32 rows.

**What it costs:** three more queries and a longer list of joins. I would keep Step 3 at work, because one line shows the count, the rate and the control.

### Verified results

Both answers return 32 rows and four columns in the same sequence, sorted by `club_id`. The previews show the first ten.

Standard:

<!-- verified-output:D19-Q01:standard -->
| club_id | club_name | entry_status | award_amount |
| ---: | --- | --- | ---: |
| 101 | Roten FC | eligible | 1500000.00 |
| 102 | Merengues FC | eligible | 1500000.00 |
| 103 | Rouge-et-Bleu FC | eligible | 1500000.00 |
| 104 | Reds FC | eligible | 1500000.00 |
| 105 | Nerazzurri FC | eligible | 1500000.00 |
| 106 | Citizens FC | eligible | 1500000.00 |
| 107 | Gunners FC | eligible | 1500000.00 |
| 108 | Blaugrana FC | eligible | 1500000.00 |
| 201 | Schwarzgelben FC | eligible | 1500000.00 |
| 202 | Giallorossi FC | eligible | 1500000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D19-Q01:overkill -->
| club_id | club_name | entry_status | award_amount |
| ---: | --- | --- | ---: |
| 101 | Roten FC | eligible | 1500000.00 |
| 102 | Merengues FC | eligible | 1500000.00 |
| 103 | Rouge-et-Bleu FC | eligible | 1500000.00 |
| 104 | Reds FC | eligible | 1500000.00 |
| 105 | Nerazzurri FC | eligible | 1500000.00 |
| 106 | Citizens FC | eligible | 1500000.00 |
| 107 | Gunners FC | eligible | 1500000.00 |
| 108 | Blaugrana FC | eligible | 1500000.00 |
| 201 | Schwarzgelben FC | eligible | 1500000.00 |
| 202 | Giallorossi FC | eligible | 1500000.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Roten FC, in the first row, has earned £1,500,000.00 for taking part, and so has each of the other 31 clubs. Results play no part in this award.

The £48,000,000.00 is also the largest single line in the season's awards, as D19-Q05 shows. The Prize Fund Manager can budget for it as soon as the entries are confirmed.

The list does not say that anyone has been paid, or that a payment is approved. It says that 32 entries meet the condition of one rule.

### Could we simplify or skip this?

**You can skip the join to `vl.prize_ruleset`, and read `vl.prize_rule` directly, if** the database holds only one version of the rules. Today it does: `VL2026-RULES-V1`, version 1.

**If that were not true,** a draft for next year would add a second set of prices, and each club could appear twice. The unique index `prize_ruleset_one_approved_uq` allows one approved version for each season. It puts no limit on drafts. So keep the status filter, because it is the part that uses this guarantee.

### Try one more thing

Change `'entry'` to `'group_qualified'` in the Standard answer. The query still runs and gives 32 rows, now of £400,000.00 each. That is £12,800,000.00, twice what the qualifiers earned.

To verify it, compare it with `group_qualified` in Step 3 of D19-Q03, which shows £6,400,000.00. The price was right and the clubs were wrong.

**You can now** join events to a rule, and explain why a price list cannot tell you who is eligible.

## D19-Q02 · Calculate the win and draw awards

### Purpose

**Level:** Expert · **You need:** the two-sided match list from D09-Q01, and conditional counts from D07-Q03

> "Clubs will ask about single matches. For the 2026 group stage, show me each win and each draw that earned money. Include the score." — Head of Competition Operations

The measure is the award in GBP for one club in one group match. An analyst keeps the match number on every line, so that a club can check its total against its own results.

### Before you start

- **Data:** the clean installed database, with the 96 group matches completed.
- **Open:** `vl.fixture`, `vl.fixture_result`, `vl.prize_ruleset`, `vl.prize_rule` and `vl.club`. Overkill also opens `vl.v_match_side`, `vl.v_group_standing` and `vl.v_entitlement_component`.
- **One row represents** one club that earned an award in one group match. A win gives one row and a draw gives two.
- **Columns to expect:** `fixture_id`, `club_id`, `club_name`, `goals_for`, `goals_against`, `trigger_event`, `award_amount`.

### Your turn

Return one row for each win and each drawn side in the group stage, priced from the approved rules. Leave the defeats out. Sort by `fixture_id`, then `club_id`.

<details>
<summary>Hint 1</summary>

One match ends 2–1 and another ends 0–0. How many awards does each one give, and to whom?

</details>

<details>
<summary>Hint 2</summary>

Build the two-sided list from Day 09. Use `case` to turn each score into the code of a rule, `group_win` or `group_draw`. What should a defeat turn into, so that it finds no rule?

</details>

**Check yourself:** you should have 120 rows, which are 72 wins and 48 drawn sides. They make £16,800,000.00.

### Standard solution

```sql
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
match_side as (
    select
        fixture.fixture_id,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
        and fixture.fixture_status = 'completed'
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
        and fixture.fixture_status = 'completed'
),
outcome as (
    select
        fixture_id,
        club_id,
        goals_for,
        goals_against,
        case
            when goals_for > goals_against then 'group_win'
            when goals_for = goals_against then 'group_draw'
        end as trigger_event
    from match_side
)
select
    outcome.fixture_id,
    outcome.club_id,
    club.club_name,
    outcome.goals_for,
    outcome.goals_against,
    outcome.trigger_event,
    approved_rule.amount as award_amount
from outcome
inner join approved_rule
    on approved_rule.trigger_event = outcome.trigger_event
inner join vl.club as club
    on club.club_id = outcome.club_id
order by outcome.fixture_id, outcome.club_id;
```

- `approved_rule` brings the prices down to one short list. D19-Q03 and D19-Q04 start with the same step.
- `match_side` is the two-sided list: one row per club per group match, with the goals seen from that club's side.
- `fixture_status = 'completed'` matters because the rule pays for completed matches.
- `outcome` turns each score into the code of a rule. The `case` has no `else`, so a defeat gives NULL.
- `inner join approved_rule` finds the price. NULL never matches with the `=` operator, so the 72 defeats drop out here.

**A common mistake:** ending the `case` with `else 'group_draw'`, because the win has been dealt with and one line looks enough. Now each defeat earns the draw award as well. There is no error.

The result has 192 rows and adds up to £20,400,000.00. To catch it, compare the total with the most that 96 matches can earn. Step 1 below shows it as £19,200,000.00, with no draws at all.

### Overkill solution

```sql
-- Step 1: from the matches and the rules alone, how much should be awarded?
with group_match as (
    select
        count(*) as matches,
        count(*) filter (where result.home_goals = result.away_goals) as drawn_matches
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
        and fixture.fixture_status = 'completed'
),
rate as (
    select
        max(rule.amount) filter (where rule.trigger_event = 'group_win') as per_win,
        max(rule.amount) filter (where rule.trigger_event = 'group_draw') as per_draw
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
)
select
    group_match.matches,
    group_match.drawn_matches,
    group_match.matches * rate.per_win as if_no_draws,
    rate.per_win - 2 * rate.per_draw as less_per_draw,
    group_match.matches * rate.per_win
        - group_match.drawn_matches * (rate.per_win - 2 * rate.per_draw) as expected_total
from group_match
cross join rate;

-- Step 2: what does the database's own view award?
select
    component.trigger_event,
    count(*) as awards,
    count(distinct component.fixture_id) as different_matches,
    min(component.amount) as amount_each,
    sum(component.amount) as view_total
from vl.v_entitlement_component as component
where component.award_group = 'group_result'
group by component.trigger_event
order by component.trigger_event;

-- Step 3: do the wins and draws in the group table give each club the same money?
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
by_match as (
    select
        match_side.club_id,
        sum(approved_rule.amount) as match_awards
    from vl.v_match_side as match_side
    inner join approved_rule
        on (approved_rule.trigger_event = 'group_win' and match_side.goals_for > match_side.goals_against)
        or (approved_rule.trigger_event = 'group_draw' and match_side.goals_for = match_side.goals_against)
    where match_side.stage_code = 'GROUP'
    group by match_side.club_id
),
by_table as (
    select
        standing.club_id,
        standing.won * win_rule.amount + standing.drawn * draw_rule.amount as table_awards
    from vl.v_group_standing as standing
    inner join approved_rule as win_rule
        on win_rule.trigger_event = 'group_win'
    inner join approved_rule as draw_rule
        on draw_rule.trigger_event = 'group_draw'
)
select
    count(*) as clubs_in_table,
    count(*) filter (
        where coalesce(by_match.match_awards, 0.00) = by_table.table_awards
    ) as clubs_that_agree,
    sum(by_table.table_awards) as table_total,
    sum(by_match.match_awards) as match_total
from by_table
left join by_match
    on by_match.club_id = by_table.club_id;

-- Answer: the same awards, with each rule choosing the results it pays for
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
)
select
    match_side.fixture_id,
    match_side.club_id,
    club.club_name,
    match_side.goals_for,
    match_side.goals_against,
    approved_rule.trigger_event,
    approved_rule.amount as award_amount
from vl.v_match_side as match_side
inner join approved_rule
    on (approved_rule.trigger_event = 'group_win' and match_side.goals_for > match_side.goals_against)
    or (approved_rule.trigger_event = 'group_draw' and match_side.goals_for = match_side.goals_against)
inner join vl.club as club
    on club.club_id = match_side.club_id
where match_side.stage_code = 'GROUP'
order by
    match_side.fixture_id,
    match_side.club_id;
```

Step 1 works out the total before any award is listed. A win pays £200,000.00. A draw pays £50,000.00 twice, so each drawn match costs £100,000.00 less than a won one.

There are 96 matches and 24 draws. That is £19,200,000.00 less £2,400,000.00, or £16,800,000.00.

<!-- verified-output:D19-Q02:overkill-step-1 -->
| matches | drawn_matches | if_no_draws | less_per_draw | expected_total |
| ---: | ---: | ---: | ---: | ---: |
| 96 | 24 | 19200000.00 | 100000.00 | 16800000.00 |

1 row.
<!-- /verified-output -->

Step 2 reads the database's own view. It has 48 draw awards from 24 matches, two for each, and 72 win awards from 72 matches, one for each. The totals are £2,400,000.00 and £14,400,000.00.

<!-- verified-output:D19-Q02:overkill-step-2 -->
| trigger_event | awards | different_matches | amount_each | view_total |
| --- | ---: | ---: | ---: | ---: |
| group_draw | 48 | 24 | 50000.00 | 2400000.00 |
| group_win | 72 | 72 | 200000.00 | 14400000.00 |

2 rows.
<!-- /verified-output -->

Step 3 tests each club as well as the total. `by_match` adds up match awards. `by_table` takes the wins and draws from the final group table and multiplies them by the rates.

All 32 clubs agree, and both totals are £16,800,000.00.

<!-- verified-output:D19-Q02:overkill-step-3 -->
| clubs_in_table | clubs_that_agree | table_total | match_total |
| ---: | ---: | ---: | ---: |
| 32 | 32 | 16800000.00 | 16800000.00 |

1 row.
<!-- /verified-output -->

The answer turns the join round. It uses `vl.v_match_side`, which I tested in D09-Q01, and lets each rule choose the results it pays for. No `case` is needed, and a defeat fits neither condition.

**What it costs:** three more queries, and a join with two conditions that takes longer to read. Step 1 is the one I would keep. It needs only counts and rates, so it can be checked on paper.

### Verified results

Both answers return 120 rows and seven columns in the same sequence, sorted by `fixture_id` and then `club_id`. The first ten rows cover matches 1001 to 1008.

Standard:

<!-- verified-output:D19-Q02:standard -->
| fixture_id | club_id | club_name | goals_for | goals_against | trigger_event | award_amount |
| ---: | ---: | --- | ---: | ---: | --- | ---: |
| 1001 | 407 | Mørkeblå FC | 2 | 1 | group_win | 200000.00 |
| 1002 | 105 | Nerazzurri FC | 4 | 2 | group_win | 200000.00 |
| 1003 | 408 | Owls FC | 2 | 1 | group_win | 200000.00 |
| 1004 | 108 | Blaugrana FC | 0 | 0 | group_draw | 50000.00 |
| 1004 | 202 | Giallorossi FC | 0 | 0 | group_draw | 50000.00 |
| 1005 | 208 | Verdiblancos FC | 1 | 0 | group_win | 200000.00 |
| 1006 | 103 | Rouge-et-Bleu FC | 3 | 0 | group_win | 200000.00 |
| 1007 | 102 | Merengues FC | 1 | 1 | group_draw | 50000.00 |
| 1007 | 401 | Sešívaní FC | 1 | 1 | group_draw | 50000.00 |
| 1008 | 307 | Kanaryalar FC | 3 | 2 | group_win | 200000.00 |

First 10 of 120 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D19-Q02:overkill -->
| fixture_id | club_id | club_name | goals_for | goals_against | trigger_event | award_amount |
| ---: | ---: | --- | ---: | ---: | --- | ---: |
| 1001 | 407 | Mørkeblå FC | 2 | 1 | group_win | 200000.00 |
| 1002 | 105 | Nerazzurri FC | 4 | 2 | group_win | 200000.00 |
| 1003 | 408 | Owls FC | 2 | 1 | group_win | 200000.00 |
| 1004 | 108 | Blaugrana FC | 0 | 0 | group_draw | 50000.00 |
| 1004 | 202 | Giallorossi FC | 0 | 0 | group_draw | 50000.00 |
| 1005 | 208 | Verdiblancos FC | 1 | 0 | group_win | 200000.00 |
| 1006 | 103 | Rouge-et-Bleu FC | 3 | 0 | group_win | 200000.00 |
| 1007 | 102 | Merengues FC | 1 | 1 | group_draw | 50000.00 |
| 1007 | 401 | Sešívaní FC | 1 | 1 | group_draw | 50000.00 |
| 1008 | 307 | Kanaryalar FC | 3 | 2 | group_win | 200000.00 |

First 10 of 120 rows.
<!-- /verified-output -->

### What it means

Match 1001 has one row: Mørkeblå FC won 2–1 and earned £200,000.00. Match 1007 has two, because Merengues FC and Sešívaní FC drew 1–1 and earned £50,000.00 each.

If a club questions its total, operations can filter this list to that club and go through it match by match. The decision it supports is a simple one: agree the match list first, and argue about money afterwards.

The list covers group matches only. A win in a knockout match earns no bonus under these rules, because the money there comes from reaching the round.

### Could we simplify or skip this?

**You can skip `fixture_status = 'completed'` if** results are stored only for completed matches. Today they are, and this count gives zero:

```sql
select count(*) as results_too_early
from vl.fixture_result as result
inner join vl.fixture as fixture
    on fixture.fixture_id = result.fixture_id
where fixture.fixture_status <> 'completed';
```

**If that were not true,** a half-time score saved in `vl.fixture_result` could already be priced as a win or a draw. No constraint links a result to the status of its match, so PostgreSQL would accept it. The rule says "completed", and I keep the filter that says the same.

### Try one more thing

Turn the list into one row per club. Keep the three CTEs, and replace everything from the last `select` with this:

```sql
select
    club.club_name,
    count(*) as awards,
    sum(approved_rule.amount) as group_awards
from outcome
inner join approved_rule
    on approved_rule.trigger_event = outcome.trigger_event
inner join vl.club as club
    on club.club_id = outcome.club_id
group by
    club.club_id,
    club.club_name
order by group_awards desc, club.club_name;
```

To verify it, check that you have 32 rows. Blauw-Zwart FC and Nerazzurri FC come first with £1,000,000.00 each, for five wins.

**You can now** price each result from a rule, and use the number of draws to predict the total.

## D19-Q03 · Calculate the stage awards

### Purpose

**Level:** Expert · **You need:** ties and legs from D06-Q01, and qualification from D09-Q05

> "For 2026, show what each club earned for getting out of its group and for each knockout round it played in before the final. Each of those rounds has two matches, and we pay for the round once." — Prize Fund Manager

The measure is the award in GBP for one club at one stage. An analyst states the grain before pricing anything here, because counting a knockout award by match would double it.

### Before you start

- **Data:** the clean installed database, with every knockout match completed.
- **Open:** `vl.fixture`, `vl.v_group_standing`, `vl.stage`, `vl.prize_ruleset`, `vl.prize_rule` and `vl.club`. Overkill also opens `vl.v_match_side`, `vl.v_knockout_tie_result` and `vl.v_entitlement_component`.
- **One row represents** one club at one stage that earned it an award.
- **Columns to expect:** `club_id`, `club_name`, `stage_name`, `matches_played`, `trigger_event`, `award_amount`.

Two kinds of award meet in this list. The first two clubs in each group earn `group_qualified`.

Playing in the Round of 16, a quarter-final or a semi-final earns `r16_appearance`, `qf_appearance` or `sf_appearance`. The final has its own awards, in D19-Q04.

### Your turn

Return one row for each club and stage that earned an award, with the number of matches the club played there. Sort by `club_id`, and then in the sequence of the stages.

<details>
<summary>Hint 1</summary>

A club plays two matches in a quarter-final, one at home and one away. How many rows does it have in a two-sided match list? How many awards has it earned?

</details>

<details>
<summary>Hint 2</summary>

Stack the home and away clubs of the knockout matches, then group by `club_id` and `stage_code` before you join a price. Add the qualifiers from `vl.v_group_standing` with `union all`.

</details>

**Check yourself:** you should have 44 rows: 16 qualifiers, 16 clubs in the Round of 16, eight in the quarter-finals and four in the semi-finals. They make £20,400,000.00, and `matches_played` is 2 on each knockout row.

### Standard solution

```sql
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
knockout_side as (
    select
        stage_code,
        home_club_id as club_id
    from vl.fixture
    where stage_code in ('R16', 'QF', 'SF')
        and fixture_status = 'completed'
    union all
    select
        stage_code,
        away_club_id as club_id
    from vl.fixture
    where stage_code in ('R16', 'QF', 'SF')
        and fixture_status = 'completed'
),
stage_reached as (
    select
        club_id,
        'GROUP' as stage_code,
        played as matches_played,
        'group_qualified' as trigger_event
    from vl.v_group_standing
    where group_position <= 2
    union all
    select
        club_id,
        stage_code,
        count(*) as matches_played,
        concat(lower(stage_code), '_appearance') as trigger_event
    from knockout_side
    group by
        club_id,
        stage_code
)
select
    stage_reached.club_id,
    club.club_name,
    stage.stage_name,
    stage_reached.matches_played,
    stage_reached.trigger_event,
    approved_rule.amount as award_amount
from stage_reached
inner join approved_rule
    on approved_rule.trigger_event = stage_reached.trigger_event
inner join vl.stage as stage
    on stage.stage_code = stage_reached.stage_code
inner join vl.club as club
    on club.club_id = stage_reached.club_id
order by stage_reached.club_id, stage.stage_order;
```

- `knockout_side` lists both clubs of every completed match in the three rounds. A club has two rows for each round, one from each leg.
- `stage_reached` starts with the qualifiers: the first two places in `vl.v_group_standing`, the view I checked in D09-Q04.
- Its second half groups by `club_id` and `stage_code`. This is where two legs become one row, before any price is joined.
- `concat(lower(stage_code), '_appearance')` builds the code of the rule. `lower` changes capitals to small letters, so `QF` gives `qf_appearance`.
- `vl.stage` gives each stage its name, and its `stage_order` puts the stages in sequence.

**A common mistake:** joining the price to `knockout_side` and leaving out the `group by`. Each leg then earns the award, and all three rounds are doubled. The result has 72 rows and £34,400,000.00, where the right answer has 44 rows and £20,400,000.00.

It is easy to miss, because the clubs are right and each amount is a real price, so single rows look fine.

To catch it, compare the number of awards with the number of different clubs in each round. Step 1 below does that, and shows the doubled totals once.

### Overkill solution

```sql
-- Step 1: what would happen if every leg earned the award?
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
)
select
    match_side.stage_code,
    count(distinct match_side.tie_id) as ties,
    count(*) as rows_by_match,
    count(distinct match_side.club_id) as different_clubs,
    sum(approved_rule.amount) as wrong_total_by_match,
    count(distinct match_side.club_id) * min(approved_rule.amount) as right_total_by_club
from vl.v_match_side as match_side
inner join approved_rule
    on approved_rule.trigger_event = concat(lower(match_side.stage_code), '_appearance')
group by match_side.stage_code
order by rows_by_match desc;

-- Step 2: are the qualifiers the same clubs that played in the Round of 16?
with qualifier as (
    select standing.club_id
    from vl.v_group_standing as standing
    where standing.group_position <= 2
),
round_of_16 as (
    select distinct match_side.club_id
    from vl.v_match_side as match_side
    where match_side.stage_code = 'R16'
)
select
    count(qualifier.club_id) as qualifiers,
    count(round_of_16.club_id) as round_of_16_clubs,
    count(*) filter (where round_of_16.club_id is null) as qualified_but_did_not_play,
    count(*) filter (where qualifier.club_id is null) as played_but_did_not_qualify
from qualifier
full join round_of_16
    on round_of_16.club_id = qualifier.club_id;

-- Step 3: what does the database's own view award for each stage?
select
    component.trigger_event,
    count(*) as awards,
    count(distinct component.club_id) as different_clubs,
    min(component.amount) as amount_each,
    sum(component.amount) as view_total
from vl.v_entitlement_component as component
where component.award_group in ('qualification', 'stage')
group by component.trigger_event
order by
    awards desc,
    component.trigger_event;

-- Answer: the same awards, starting from the ties, which hold each pairing once
with approved_rule as (
    select
        rule.trigger_event,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
stage_reached as (
    select
        standing.club_id,
        'GROUP' as stage_code,
        standing.played as matches_played,
        'group_qualified' as trigger_event
    from vl.v_group_standing as standing
    where standing.group_position <= 2
    union all
    select
        tie.side_1_club_id as club_id,
        tie.stage_code,
        tie.legs_played as matches_played,
        concat(lower(tie.stage_code), '_appearance') as trigger_event
    from vl.v_knockout_tie_result as tie
    where tie.legs_played > 0
    union all
    select
        tie.side_2_club_id as club_id,
        tie.stage_code,
        tie.legs_played as matches_played,
        concat(lower(tie.stage_code), '_appearance') as trigger_event
    from vl.v_knockout_tie_result as tie
    where tie.legs_played > 0
)
select
    stage_reached.club_id,
    club.club_name,
    stage.stage_name,
    stage_reached.matches_played,
    stage_reached.trigger_event,
    approved_rule.amount as award_amount
from stage_reached
inner join approved_rule
    on approved_rule.trigger_event = stage_reached.trigger_event
inner join vl.stage as stage
    on stage.stage_code = stage_reached.stage_code
inner join vl.club as club
    on club.club_id = stage_reached.club_id
order by
    stage_reached.club_id,
    stage.stage_order;
```

Step 1 makes the mistake on purpose. In the Round of 16, eight ties give 32 rows by match for 16 different clubs. Counting by row gives £9,600,000.00, and counting by club gives £4,800,000.00.

Add up the three rows below: the wrong way comes to £28,000,000.00 and the right way to £14,000,000.00.

<!-- verified-output:D19-Q03:overkill-step-1 -->
| stage_code | ties | rows_by_match | different_clubs | wrong_total_by_match | right_total_by_club |
| --- | ---: | ---: | ---: | ---: | ---: |
| R16 | 8 | 32 | 16 | 9600000.00 | 4800000.00 |
| QF | 4 | 16 | 8 | 10400000.00 | 5200000.00 |
| SF | 2 | 8 | 4 | 8000000.00 | 4000000.00 |

3 rows.
<!-- /verified-output -->

Step 2 compares two sources with a full join, from D15-Q01. The 16 qualifiers come from the group tables, and the 16 clubs of the next round from the matches. No club is in only one of the lists.

<!-- verified-output:D19-Q03:overkill-step-2 -->
| qualifiers | round_of_16_clubs | qualified_but_did_not_play | played_but_did_not_qualify |
| ---: | ---: | ---: | ---: |
| 16 | 16 | 0 | 0 |

1 row.
<!-- /verified-output -->

Step 3 reads the database's own view. It gives 16, 16, eight and four awards, and no club is counted twice at the same stage. The totals are £6,400,000.00, £4,800,000.00, £5,200,000.00 and £4,000,000.00.

<!-- verified-output:D19-Q03:overkill-step-3 -->
| trigger_event | awards | different_clubs | amount_each | view_total |
| --- | ---: | ---: | ---: | ---: |
| group_qualified | 16 | 16 | 400000.00 | 6400000.00 |
| r16_appearance | 16 | 16 | 300000.00 | 4800000.00 |
| qf_appearance | 8 | 8 | 650000.00 | 5200000.00 |
| sf_appearance | 4 | 4 | 1000000.00 | 4000000.00 |

4 rows.
<!-- /verified-output -->

The answer avoids the legs altogether. `vl.v_knockout_tie_result` has one row per tie, with both clubs on it.

I stack side 1 and side 2, so each club appears once for each round from the start. `legs_played > 0` keeps out a tie that has not been played yet.

**What it costs:** three more queries. The answer itself is about as long as the Standard one, and I like it for a rule that pays by round. The Standard version is better when someone wants to see the matches behind an award.

### Verified results

Both answers return 44 rows and six columns in the same sequence, sorted by `club_id` and then by stage. The first ten rows cover clubs 101, 102, 104 and 105, and the start of 107. Clubs 103 and 106 are missing because they did not qualify.

Standard:

<!-- verified-output:D19-Q03:standard -->
| club_id | club_name | stage_name | matches_played | trigger_event | award_amount |
| ---: | --- | --- | ---: | --- | ---: |
| 101 | Roten FC | Group stage | 6 | group_qualified | 400000.00 |
| 101 | Roten FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 102 | Merengues FC | Group stage | 6 | group_qualified | 400000.00 |
| 102 | Merengues FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 104 | Reds FC | Group stage | 6 | group_qualified | 400000.00 |
| 104 | Reds FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 104 | Reds FC | Quarter-final | 2 | qf_appearance | 650000.00 |
| 105 | Nerazzurri FC | Group stage | 6 | group_qualified | 400000.00 |
| 105 | Nerazzurri FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 107 | Gunners FC | Group stage | 6 | group_qualified | 400000.00 |

First 10 of 44 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D19-Q03:overkill -->
| club_id | club_name | stage_name | matches_played | trigger_event | award_amount |
| ---: | --- | --- | ---: | --- | ---: |
| 101 | Roten FC | Group stage | 6 | group_qualified | 400000.00 |
| 101 | Roten FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 102 | Merengues FC | Group stage | 6 | group_qualified | 400000.00 |
| 102 | Merengues FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 104 | Reds FC | Group stage | 6 | group_qualified | 400000.00 |
| 104 | Reds FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 104 | Reds FC | Quarter-final | 2 | qf_appearance | 650000.00 |
| 105 | Nerazzurri FC | Group stage | 6 | group_qualified | 400000.00 |
| 105 | Nerazzurri FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 107 | Gunners FC | Group stage | 6 | group_qualified | 400000.00 |

First 10 of 44 rows.
<!-- /verified-output -->

### What it means

Reds FC has three rows. It qualified from its group, then played two matches in the Round of 16 and two in a quarter-final. For those four knockout matches it has earned two awards, £300,000.00 and £650,000.00.

The Prize Fund Manager can use this list to answer a club that expected to be paid for each leg. The rule pays for playing in the round, and winning or losing the tie makes no difference to it.

The list shows appearance, not progress. Reds FC lost its quarter-final, and its quarter-final row has the same amount as the row of a club that won. You can tell only because it has no semi-final row.

### Could we simplify or skip this?

**You can skip the grouping if** you start from the ties, and no club is in two ties of the same round. The Overkill answer does this.

Three constraints on `vl.knockout_tie` cover most of that. `knockout_tie_side_1_once` and `knockout_tie_side_2_once` stop a club from being on the same side twice in a round, and `knockout_tie_distinct` stops it from meeting itself.

**If that were not true,** a club could earn two awards for one round. There is a gap: no constraint refuses a club on side 1 of one tie and side 2 of another.

The check `knockout_participants_proved` covers it for the installed season, in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql). It works out all 30 places in the bracket again from the results. Count the different clubs whenever a bracket is loaded.

### Try one more thing

Add up the money by stage. Keep the CTEs of the Standard answer, and replace everything from the last `select` with this:

```sql
select
    stage.stage_name,
    count(*) as awards,
    sum(approved_rule.amount) as stage_total
from stage_reached
inner join approved_rule
    on approved_rule.trigger_event = stage_reached.trigger_event
inner join vl.stage as stage
    on stage.stage_code = stage_reached.stage_code
group by
    stage.stage_order,
    stage.stage_name
order by stage.stage_order;
```

To verify it, compare the four totals with Step 3. The Group stage row is the qualification award.

**You can now** choose the grain of an award before you price it, and show what the wrong grain would cost.

## D19-Q04 · Calculate the finalist awards

### Purpose

**Level:** Expert · **You need:** the shootout from D06-Q04, and the row comparison from D09-Q04

> "Two awards depend on the 2026 final. Show me which club earns each one, and show me that no club can hold both." — Chair of the Finance Committee

The measure is the award in GBP for each place in the final. An analyst checks these two lines with extra care, because they are the largest single awards in the rules.

### Before you start

- **Data:** the clean installed database, with the final completed.
- **Open:** `vl.v_knockout_tie_result`, `vl.prize_ruleset`, `vl.prize_rule` and `vl.club`. Overkill also opens `vl.fixture`, `vl.fixture_result` and `vl.v_entitlement_component`.
- **One row represents** one place in the final, with the club that took it.
- **Columns to expect:** `tie_id`, `trigger_event`, `exclusive_group`, `club_id`, `club_name`, `award_amount`.

Awards normally stack: a club keeps its earlier awards when it earns a new one. These two are **mutually exclusive**, which means that one club cannot earn both. The reason is in the results: the final is one tie, with one winner and one loser.

The rules mark the pair with the same `exclusive_group`. That is a label, and no constraint enforces it. The winner of the final earns the rule `champion`, and the losing finalist earns `runner_up`.

### Your turn

Return the two awards for the final, tie 51, with the club that earned each. Take the winner and the loser from `vl.v_knockout_tie_result`. Sort by amount, highest first.

<details>
<summary>Hint 1</summary>

The view has one row for the final, with a winner column and a loser column. How do you turn one row with two clubs into two rows with one club?

</details>

<details>
<summary>Hint 2</summary>

Select the winner with the code `champion`, then the loser with the code `runner_up`, with `union all` between them. Join each code to its rule.

</details>

**Check yourself:** you should have two rows with two different clubs, for £5,000,000.00 and £2,500,000.00. Together they make £7,500,000.00.

### Standard solution

```sql
with approved_rule as (
    select
        rule.trigger_event,
        rule.exclusive_group,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
finalist as (
    select
        tie_id,
        winner_club_id as club_id,
        'champion' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
    union all
    select
        tie_id,
        loser_club_id as club_id,
        'runner_up' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
)
select
    finalist.tie_id,
    finalist.trigger_event,
    approved_rule.exclusive_group,
    finalist.club_id,
    club.club_name,
    approved_rule.amount as award_amount
from finalist
inner join approved_rule
    on approved_rule.trigger_event = finalist.trigger_event
inner join vl.club as club
    on club.club_id = finalist.club_id
order by award_amount desc, finalist.club_id;
```

- `where stage_code = 'FINAL'` keeps one tie out of 15.
- The first half of `finalist` takes the winner and writes the code of its award beside it. The second half does the same for the loser.
- `union all` turns one row with two clubs into two rows with one club each.
- `inner join approved_rule` gives each code its own price and its `exclusive_group`.

In the view, the winner and the loser come from the same row, and the loser is the side that did not win. `knockout_tie_distinct` refuses a tie between a club and itself, so these are two different clubs.

**A common mistake:** joining the rules on their group instead of their code, with `approved_rule.exclusive_group = 'final_placing'`. Both finalists then meet both rules. The result has four rows and £15,000,000.00, twice the right total, and each club holds both amounts.

No constraint on `vl.prize_rule` prevents it. My query has to respect the label. To catch it, count the awards per club within the group, as Step 2 below does for the database's own view.

### Overkill solution

```sql
-- Step 1: how was the final decided?
select
    fixture.tie_id,
    fixture.fixture_id,
    result.home_goals,
    result.away_goals,
    result.home_shootout,
    result.away_shootout,
    tie.decided_by_shootout
from vl.fixture as fixture
inner join vl.fixture_result as result
    on result.fixture_id = fixture.fixture_id
inner join vl.v_knockout_tie_result as tie
    on tie.tie_id = fixture.tie_id
where fixture.stage_code = 'FINAL';

-- Step 2: does any club hold two awards that exclude each other?
with held as (
    select
        component.club_id,
        rule.exclusive_group,
        count(*) as awards_held
    from vl.v_entitlement_component as component
    inner join vl.prize_rule as rule
        on rule.ruleset_id = component.ruleset_id
        and rule.trigger_event = component.trigger_event
    where rule.exclusive_group is not null
    group by
        component.club_id,
        rule.exclusive_group
)
select
    held.exclusive_group,
    sum(held.awards_held) as awards,
    count(*) as different_clubs,
    max(held.awards_held) as most_for_one_club
from held
group by held.exclusive_group;

-- Step 3: do the two rates add up to the total in the database's own view?
with priced_by_view as (
    select sum(component.amount) as view_total
    from vl.v_entitlement_component as component
    where component.award_group = 'finalist'
)
select
    count(*) as finalist_rules,
    sum(rule.amount) as rule_total,
    priced_by_view.view_total
from vl.prize_ruleset as ruleset
inner join vl.prize_rule as rule
    on rule.ruleset_id = ruleset.ruleset_id
cross join priced_by_view
where ruleset.status = 'approved'
    and rule.award_group = 'finalist'
group by priced_by_view.view_total;

-- Answer: the same two awards, decided from the score and the shootout
with approved_rule as (
    select
        rule.trigger_event,
        rule.exclusive_group,
        rule.amount
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
final_side as (
    select
        fixture.tie_id,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against,
        coalesce(result.home_shootout, 0) as shootout_for,
        coalesce(result.away_shootout, 0) as shootout_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'FINAL'
    union all
    select
        fixture.tie_id,
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against,
        coalesce(result.away_shootout, 0) as shootout_for,
        coalesce(result.home_shootout, 0) as shootout_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'FINAL'
),
finalist as (
    select
        final_side.tie_id,
        final_side.club_id,
        case
            when (final_side.goals_for, final_side.shootout_for)
                > (final_side.goals_against, final_side.shootout_against) then 'champion'
            when (final_side.goals_for, final_side.shootout_for)
                < (final_side.goals_against, final_side.shootout_against) then 'runner_up'
        end as trigger_event
    from final_side
)
select
    finalist.tie_id,
    finalist.trigger_event,
    approved_rule.exclusive_group,
    finalist.club_id,
    club.club_name,
    approved_rule.amount as award_amount
from finalist
inner join approved_rule
    on approved_rule.trigger_event = finalist.trigger_event
inner join vl.club as club
    on club.club_id = finalist.club_id
order by
    award_amount desc,
    finalist.club_id;
```

Step 1 looks at the match itself. The final ended 1–1, so goals did not separate the clubs. The shootout did: 1 for the home side and 3 for the away side.

<!-- verified-output:D19-Q04:overkill-step-1 -->
| tie_id | fixture_id | home_goals | away_goals | home_shootout | away_shootout | decided_by_shootout |
| ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 51 | 5001 | 1 | 1 | 1 | 3 | t |

1 row.
<!-- /verified-output -->

Step 2 tests the exclusion in the database's own view. It counts how many awards each club holds in the group `final_placing`, then keeps the highest count. There are two awards, two different clubs, and at most one for each club.

<!-- verified-output:D19-Q04:overkill-step-2 -->
| exclusive_group | awards | different_clubs | most_for_one_club |
| --- | ---: | ---: | ---: |
| final_placing | 2 | 2 | 1 |

1 row.
<!-- /verified-output -->

Step 3 adds the two rates. The rules give £7,500,000.00, and so does the view.

<!-- verified-output:D19-Q04:overkill-step-3 -->
| finalist_rules | rule_total | view_total |
| ---: | ---: | ---: |
| 2 | 7500000.00 | 7500000.00 |

1 row.
<!-- /verified-output -->

The answer decides the final again from `vl.fixture_result`. Goals come first, and the shootout counts only when they are level. That is what the row comparison does: `(goals_for, shootout_for) > (goals_against, shootout_against)`.

`coalesce` gives 0 to each side when there was no shootout. If a match were level with no shootout recorded, neither comparison would be true and nobody would get an award.

**What it costs:** three more queries, and a rule about shootouts that now lives in two places. I would run it once, before a large award is approved, and keep the Standard answer afterwards.

### Verified results

Both answers return two rows and six columns, sorted by `award_amount` from high to low.

Standard:

<!-- verified-output:D19-Q04:standard -->
| tie_id | trigger_event | exclusive_group | club_id | club_name | award_amount |
| ---: | --- | --- | ---: | --- | ---: |
| 51 | champion | final_placing | 204 | Villans FC | 5000000.00 |
| 51 | runner_up | final_placing | 202 | Giallorossi FC | 2500000.00 |

2 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D19-Q04:overkill -->
| tie_id | trigger_event | exclusive_group | club_id | club_name | award_amount |
| ---: | --- | --- | ---: | --- | ---: |
| 51 | champion | final_placing | 204 | Villans FC | 5000000.00 |
| 51 | runner_up | final_placing | 202 | Giallorossi FC | 2500000.00 |

2 rows.
<!-- /verified-output -->

### What it means

The winner of the final has earned £5,000,000.00 and the losing finalist £2,500,000.00. The first row holds twice as much as the second, and the match behind them ended level. A shootout decided which club gets the larger award.

The committee can use the two rows to check which clubs earned the awards, before anyone prepares a payment. They come on top of what both clubs earned earlier in the season.

The query trusts the recorded score. If the shootout had been typed in the wrong way round, both totals would still agree and the clubs would be swapped. You would need the match report to see it.

### Could we simplify or skip this?

**You can skip reading the score yourself if** you trust `winner_club_id` in `vl.v_knockout_tie_result`. The Overkill answer reaches the same two clubs from the match, without that column.

Two guarantees help. The check constraint `fixture_result_shootout_ok` refuses a shootout that ends level. The check `shootout_only_when_level`, in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql), looks for a level tie with no shootout, or a shootout that was not needed. It finds 0 of either.

**If that were not true,** and the final were level with no shootout, the view would have no winner and no loser. Both rows would disappear, because the inner join to `vl.club` finds no club for NULL. You would see an empty result, not a wrong one. Keep the check on the number of rows.

### Try one more thing

In the Overkill answer, compare goals only. Write `final_side.goals_for > final_side.goals_against` in the first condition, and `<` in the second. To verify it, check that the result is empty: the final was level on goals.

**You can now** price two awards that exclude each other, and show that two different clubs earned them.

## D19-Q05 · Assemble every club's entitlement

### Purpose

**Level:** Expert · **You need:** all four earlier exercises, and the left join with `coalesce` from D07-Q02

> "One page for the 2026 season: what each club has earned, by type of award, with the approved adjustments. Show the total against the £100 million pool, and keep anything not yet approved out of it." — Chief Financial Officer

The measure is net entitlement in GBP for each club: gross awards plus approved adjustments. An analyst shows the parts beside the total, so that each figure can be traced to the exercise that produced it.

### Before you start

- **Data:** the clean installed database. No prize batch has been proposed, approved or paid.
- **Open:** `vl.season_entry`, `vl.fixture`, `vl.fixture_result`, `vl.v_group_standing`, `vl.v_knockout_tie_result`, `vl.prize_ruleset`, `vl.prize_rule`, `vl.prize_adjustment`, `vl.prize_pool` and `vl.club`. Overkill also opens `vl.v_entitlement_component` and `vl.v_club_entitlement`.
- **One row represents** one club. The row `All clubs` is the total.
- **Columns to expect:** `club_id`, `club_name`, `participation`, `group_results`, `qualification`, `stages`, `finalist`, `gross_amount`, `approved_adjustment`, `net_amount`, `proposed_adjustment`, `unallocated_pool`.

An **adjustment** is a change to a club's award for a stated reason, such as a deduction for a late squad list. Its amount is signed: negative takes money away and positive adds it. It counts only when its status is `approved`.

### Your turn

Return one row per club with the five kinds of award, the gross amount, the approved adjustment and the net amount. Show the proposed adjustment in its own column, and leave it out of the net.

Add a total row with the part of the pool that is not used. Sort by `net_amount`, highest first, then `club_id`.

<details>
<summary>Hint 1</summary>

Can you write one list with a single line for each award of the season, whatever its type? It needs only two columns before you add a price.

</details>

<details>
<summary>Hint 2</summary>

Stack the events from D19-Q01 to Q04 with `union all`, as `club_id` and `trigger_event`. Join the prices once, and total them per club with `filter`. Bring the adjustments to one row per club in their own CTE before you join them.

</details>

**Check yourself:** you should have 33 rows: 32 clubs and the total. The total row should show a gross amount of £92,700,000.00, a net amount of £92,587,654.33 and £7,412,345.67 of the pool not used.

### Standard solution

```sql
with club_match as (
    select
        fixture.stage_code,
        fixture.home_club_id as club_id,
        result.home_goals as goals_for,
        result.away_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.fixture_status = 'completed'
    union all
    select
        fixture.stage_code,
        fixture.away_club_id as club_id,
        result.away_goals as goals_for,
        result.home_goals as goals_against
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
    where fixture.fixture_status = 'completed'
),
earned as (
    select
        club_id,
        'entry' as trigger_event
    from vl.season_entry
    where entry_status = 'eligible'
    union all
    select
        club_id,
        case
            when goals_for > goals_against then 'group_win'
            when goals_for = goals_against then 'group_draw'
        end as trigger_event
    from club_match
    where stage_code = 'GROUP'
    union all
    select
        club_id,
        'group_qualified' as trigger_event
    from vl.v_group_standing
    where group_position <= 2
    union all
    select
        club_id,
        concat(lower(stage_code), '_appearance') as trigger_event
    from club_match
    where stage_code in ('R16', 'QF', 'SF')
    group by
        club_id,
        stage_code
    union all
    select
        winner_club_id as club_id,
        'champion' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
    union all
    select
        loser_club_id as club_id,
        'runner_up' as trigger_event
    from vl.v_knockout_tie_result
    where stage_code = 'FINAL'
),
award as (
    select
        earned.club_id,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'participation'), 0.00) as participation,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'group_result'), 0.00) as group_results,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'qualification'), 0.00) as qualification,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'stage'), 0.00) as stages,
        coalesce(sum(rule.amount) filter (where rule.award_group = 'finalist'), 0.00) as finalist,
        sum(rule.amount) as gross_amount
    from earned
    inner join vl.prize_rule as rule
        on rule.trigger_event = earned.trigger_event
    inner join vl.prize_ruleset as ruleset
        on ruleset.ruleset_id = rule.ruleset_id
        and ruleset.status = 'approved'
    group by earned.club_id
),
adjustment as (
    select
        club_id,
        coalesce(sum(amount) filter (where status = 'approved'), 0.00) as approved_adjustment,
        coalesce(sum(amount) filter (where status = 'proposed'), 0.00) as proposed_adjustment
    from vl.prize_adjustment
    group by club_id
),
entitlement as (
    select
        award.club_id,
        club.club_name,
        award.participation,
        award.group_results,
        award.qualification,
        award.stages,
        award.finalist,
        award.gross_amount,
        coalesce(adjustment.approved_adjustment, 0.00) as approved_adjustment,
        award.gross_amount + coalesce(adjustment.approved_adjustment, 0.00) as net_amount,
        coalesce(adjustment.proposed_adjustment, 0.00) as proposed_adjustment
    from award
    inner join vl.club as club
        on club.club_id = award.club_id
    left join adjustment
        on adjustment.club_id = award.club_id
)
select
    cast(null as integer) as club_id,
    'All clubs' as club_name,
    sum(participation) as participation,
    sum(group_results) as group_results,
    sum(qualification) as qualification,
    sum(stages) as stages,
    sum(finalist) as finalist,
    sum(gross_amount) as gross_amount,
    sum(approved_adjustment) as approved_adjustment,
    sum(net_amount) as net_amount,
    sum(proposed_adjustment) as proposed_adjustment,
    (select approved_amount from vl.prize_pool) - sum(net_amount) as unallocated_pool
from entitlement
union all
select
    club_id,
    club_name,
    participation,
    group_results,
    qualification,
    stages,
    finalist,
    gross_amount,
    approved_adjustment,
    net_amount,
    proposed_adjustment,
    null as unallocated_pool
from entitlement
order by net_amount desc, club_id;
```

Read it as five steps, and run each one on its own if you like:

- `club_match` is the two-sided list, for all stages this time.
- `earned` stacks every event that could earn money, in two columns. The parts are the four earlier exercises.
- `award` joins the prices once and adds them up per club. `filter` sends each amount to the column for its `award_group`. A defeat has no code, so it finds no price.
- `adjustment` brings `vl.prize_adjustment` to one row per club, with approved and proposed amounts in separate columns.
- `entitlement` puts the two together. The left join keeps the 28 clubs that have no adjustment, and `coalesce` gives them 0.00.

The last part writes the total and the club rows, with `union all`. `cast(null as integer)` gives the total row an empty club number of the right type.

`unallocated_pool` is NULL on the club rows. The pool is one limit for all clubs together, so the figure means nothing for a single club.

**A common mistake:** adding up `vl.prize_adjustment` without looking at `status`. Reds FC then loses £75,000.00 for a charge that is still under appeal. The net total falls from £92,587,654.33 to £92,512,654.33.

That figure looks fine, and it is still inside the pool. To catch it, list the adjustments with their status, as Step 2 below does, and compare the total you applied with the approved ones.

### Overkill solution

```sql
-- Step 1: how many of each award are there, and does count times rate give the total?
select
    component.award_group,
    component.trigger_event,
    count(*) as awards,
    rule.amount as amount_each,
    count(*) * rule.amount as count_times_rate,
    sum(component.amount) as view_total
from vl.v_entitlement_component as component
inner join vl.prize_rule as rule
    on rule.ruleset_id = component.ruleset_id
    and rule.trigger_event = component.trigger_event
group by
    component.award_group,
    component.trigger_event,
    rule.amount
order by
    view_total desc,
    component.trigger_event;

-- Step 2: which adjustments count, and what do they add up to?
select
    adjustment.adjustment_ref,
    adjustment.club_id,
    club.club_name,
    adjustment.status,
    adjustment.amount,
    case when adjustment.status = 'approved' then adjustment.amount else 0.00 end as amount_applied,
    sum(case when adjustment.status = 'approved' then adjustment.amount else 0.00 end) over (
        order by adjustment.adjustment_ref
    ) as applied_so_far
from vl.prize_adjustment as adjustment
inner join vl.club as club
    on club.club_id = adjustment.club_id
order by adjustment.adjustment_ref;

-- Step 3: from the rules and the shape of the season, what should the gross total be?
with rate as (
    select
        max(rule.amount) filter (where rule.trigger_event = 'entry') as entry,
        max(rule.amount) filter (where rule.trigger_event = 'group_win') as group_win,
        max(rule.amount) filter (where rule.trigger_event = 'group_draw') as group_draw,
        max(rule.amount) filter (where rule.trigger_event = 'group_qualified') as group_qualified,
        max(rule.amount) filter (where rule.trigger_event = 'r16_appearance') as r16,
        max(rule.amount) filter (where rule.trigger_event = 'qf_appearance') as qf,
        max(rule.amount) filter (where rule.trigger_event = 'sf_appearance') as sf,
        sum(rule.amount) filter (where rule.award_group = 'finalist') as finalists
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
entry_list as (
    select count(*) as entries
    from vl.season_entry as entry
    where entry.entry_status = 'eligible'
),
season_shape as (
    select
        count(distinct fixture.group_code) as groups_played,
        count(*) filter (where fixture.stage_code = 'GROUP') as group_matches,
        count(*) filter (
            where fixture.stage_code = 'GROUP'
                and result.home_goals = result.away_goals
        ) as drawn_matches,
        count(distinct fixture.tie_id) filter (where fixture.stage_code = 'R16') as r16_ties,
        count(distinct fixture.tie_id) filter (where fixture.stage_code = 'QF') as qf_ties,
        count(distinct fixture.tie_id) filter (where fixture.stage_code = 'SF') as sf_ties
    from vl.fixture as fixture
    inner join vl.fixture_result as result
        on result.fixture_id = fixture.fixture_id
),
control as (
    select
        entry_list.entries * rate.entry
            + season_shape.group_matches * rate.group_win
            + season_shape.groups_played * 2 * rate.group_qualified
            + season_shape.r16_ties * 2 * rate.r16
            + season_shape.qf_ties * 2 * rate.qf
            + season_shape.sf_ties * 2 * rate.sf
            + rate.finalists as total_without_draws,
        season_shape.drawn_matches,
        season_shape.drawn_matches * (rate.group_win - 2 * rate.group_draw) as less_for_draws
    from season_shape
    cross join entry_list
    cross join rate
)
select
    control.total_without_draws,
    control.drawn_matches,
    control.less_for_draws,
    control.total_without_draws - control.less_for_draws as expected_gross
from control;

-- Step 4: does the database's own view agree, and what is left of the pool?
select
    count(*) as clubs,
    sum(entitlement.gross_amount) as gross_amount,
    sum(entitlement.adjustment_amount) as approved_adjustment,
    sum(entitlement.net_amount) as net_amount,
    pool.approved_amount as approved_pool,
    pool.approved_amount - sum(entitlement.net_amount) as unallocated_pool
from vl.v_club_entitlement as entitlement
inner join vl.prize_pool as pool
    on pool.season_id = entitlement.season_id
group by
    pool.pool_id,
    pool.approved_amount;

-- Answer: the same lines, from counts for each club and one row of rates
with rate as (
    select
        max(rule.amount) filter (where rule.trigger_event = 'entry') as entry,
        max(rule.amount) filter (where rule.trigger_event = 'group_win') as group_win,
        max(rule.amount) filter (where rule.trigger_event = 'group_draw') as group_draw,
        max(rule.amount) filter (where rule.trigger_event = 'group_qualified') as group_qualified,
        max(rule.amount) filter (where rule.trigger_event = 'r16_appearance') as r16,
        max(rule.amount) filter (where rule.trigger_event = 'qf_appearance') as qf,
        max(rule.amount) filter (where rule.trigger_event = 'sf_appearance') as sf,
        max(rule.amount) filter (where rule.trigger_event = 'champion') as champion,
        max(rule.amount) filter (where rule.trigger_event = 'runner_up') as runner_up
    from vl.prize_ruleset as ruleset
    inner join vl.prize_rule as rule
        on rule.ruleset_id = ruleset.ruleset_id
    where ruleset.status = 'approved'
),
tie_count as (
    select
        entry.club_id,
        count(*) filter (where tie.stage_code = 'R16') as r16_ties,
        count(*) filter (where tie.stage_code = 'QF') as qf_ties,
        count(*) filter (where tie.stage_code = 'SF') as sf_ties,
        count(*) filter (where tie.stage_code = 'FINAL' and tie.winner_club_id = entry.club_id) as finals_won,
        count(*) filter (where tie.stage_code = 'FINAL' and tie.loser_club_id = entry.club_id) as finals_lost
    from vl.season_entry as entry
    left join vl.v_knockout_tie_result as tie
        on entry.club_id in (tie.side_1_club_id, tie.side_2_club_id)
        and tie.legs_played > 0
    group by entry.club_id
),
adjustment as (
    select
        entry.club_id,
        coalesce(sum(change.amount) filter (where change.status = 'approved'), 0.00) as approved_adjustment,
        coalesce(sum(change.amount) filter (where change.status = 'proposed'), 0.00) as proposed_adjustment
    from vl.season_entry as entry
    left join vl.prize_adjustment as change
        on change.club_id = entry.club_id
    group by entry.club_id
),
award as (
    select
        entry.club_id,
        rate.entry as participation,
        standing.won * rate.group_win + standing.drawn * rate.group_draw as group_results,
        case when standing.group_position <= 2 then rate.group_qualified else 0.00 end as qualification,
        tie_count.r16_ties * rate.r16
            + tie_count.qf_ties * rate.qf
            + tie_count.sf_ties * rate.sf as stages,
        tie_count.finals_won * rate.champion
            + tie_count.finals_lost * rate.runner_up as finalist
    from vl.season_entry as entry
    inner join vl.v_group_standing as standing
        on standing.club_id = entry.club_id
    inner join tie_count
        on tie_count.club_id = entry.club_id
    cross join rate
    where entry.entry_status = 'eligible'
),
gross as (
    select
        award.club_id,
        award.participation + award.group_results + award.qualification
            + award.stages + award.finalist as gross_amount
    from award
),
entitlement as (
    select
        award.club_id,
        club.club_name,
        award.participation,
        award.group_results,
        award.qualification,
        award.stages,
        award.finalist,
        gross.gross_amount,
        adjustment.approved_adjustment,
        gross.gross_amount + adjustment.approved_adjustment as net_amount,
        adjustment.proposed_adjustment
    from award
    inner join gross
        on gross.club_id = award.club_id
    inner join adjustment
        on adjustment.club_id = award.club_id
    inner join vl.club as club
        on club.club_id = award.club_id
)
select
    cast(null as integer) as club_id,
    'All clubs' as club_name,
    sum(entitlement.participation) as participation,
    sum(entitlement.group_results) as group_results,
    sum(entitlement.qualification) as qualification,
    sum(entitlement.stages) as stages,
    sum(entitlement.finalist) as finalist,
    sum(entitlement.gross_amount) as gross_amount,
    sum(entitlement.approved_adjustment) as approved_adjustment,
    sum(entitlement.net_amount) as net_amount,
    sum(entitlement.proposed_adjustment) as proposed_adjustment,
    (select pool.approved_amount from vl.prize_pool as pool) - sum(entitlement.net_amount) as unallocated_pool
from entitlement
union all
select
    entitlement.club_id,
    entitlement.club_name,
    entitlement.participation,
    entitlement.group_results,
    entitlement.qualification,
    entitlement.stages,
    entitlement.finalist,
    entitlement.gross_amount,
    entitlement.approved_adjustment,
    entitlement.net_amount,
    entitlement.proposed_adjustment,
    null as unallocated_pool
from entitlement
order by
    net_amount desc,
    club_id;
```

Step 1 reads the database's own list of awards. There are nine lines, and on each one the number of awards times the rate gives the total. The number of awards comes from the view in both columns, so compare them with your four exercises:

| Awards | Exercise | Total |
| --- | --- | ---: |
| `entry` | D19-Q01 | £48,000,000.00 |
| `group_win`, `group_draw` | D19-Q02 | £16,800,000.00 |
| `group_qualified` and the three appearances | D19-Q03 | £20,400,000.00 |
| `champion`, `runner_up` | D19-Q04 | £7,500,000.00 |
| **Gross** | | **£92,700,000.00** |

<!-- verified-output:D19-Q05:overkill-step-1 -->
| award_group | trigger_event | awards | amount_each | count_times_rate | view_total |
| --- | --- | ---: | ---: | ---: | ---: |
| participation | entry | 32 | 1500000.00 | 48000000.00 | 48000000.00 |
| group_result | group_win | 72 | 200000.00 | 14400000.00 | 14400000.00 |
| qualification | group_qualified | 16 | 400000.00 | 6400000.00 | 6400000.00 |
| stage | qf_appearance | 8 | 650000.00 | 5200000.00 | 5200000.00 |
| finalist | champion | 1 | 5000000.00 | 5000000.00 | 5000000.00 |
| stage | r16_appearance | 16 | 300000.00 | 4800000.00 | 4800000.00 |
| stage | sf_appearance | 4 | 1000000.00 | 4000000.00 | 4000000.00 |
| finalist | runner_up | 1 | 2500000.00 | 2500000.00 | 2500000.00 |
| group_result | group_draw | 48 | 50000.00 | 2400000.00 | 2400000.00 |

9 rows.
<!-- /verified-output -->

Step 2 lists the four adjustments. Two deductions and one addition are approved. `applied_so_far` is a running total, from D16-Q03, and ends at -£112,345.67.

The fourth row has a status of `proposed`, so it adds nothing.

<!-- verified-output:D19-Q05:overkill-step-2 -->
| adjustment_ref | club_id | club_name | status | amount | amount_applied | applied_so_far |
| --- | ---: | --- | --- | ---: | ---: | ---: |
| ADJ-2026-001 | 305 | Roten Bullen FC | approved | -150000.00 | -150000.00 | -150000.00 |
| ADJ-2026-002 | 403 | Schwaben FC | approved | 50000.00 | 50000.00 | -100000.00 |
| ADJ-2026-003 | 207 | Blauw-Zwart FC | approved | -12345.67 | -12345.67 | -112345.67 |
| ADJ-2026-004 | 104 | Reds FC | proposed | -75000.00 | 0.00 | -112345.67 |

4 rows.
<!-- /verified-output -->

Step 3 gets to the gross total without listing one award. It counts entries, matches, groups and ties, multiplies each by its rate, and adds the two finalist awards.

With no draws, the awards would come to £95,100,000.00. The 24 draws take off £2,400,000.00, which leaves £92,700,000.00.

<!-- verified-output:D19-Q05:overkill-step-3 -->
| total_without_draws | drawn_matches | less_for_draws | expected_gross |
| ---: | ---: | ---: | ---: |
| 95100000.00 | 24 | 2400000.00 | 92700000.00 |

1 row.
<!-- /verified-output -->

Step 4 reads `vl.v_club_entitlement`, the view that the settlement will use, and sets it against the pool. It gives the same gross, adjustment, net and unallocated amounts as my total row.

<!-- verified-output:D19-Q05:overkill-step-4 -->
| clubs | gross_amount | approved_adjustment | net_amount | approved_pool | unallocated_pool |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 32 | 92700000.00 | -112345.67 | 92587654.33 | 100000000.00 | 7412345.67 |

1 row.
<!-- /verified-output -->

The answer takes a second route to every club row. Standard lists the awards and adds them up. Here each club has one row of counts, such as wins, draws and ties, and one row of rates prices them all.

An award that was listed twice in only one version would show as a difference between the two. Both versions take the qualifiers and the finalists from the same views, so those two columns are not a second opinion.

**What it costs:** four more queries, and a second long answer to maintain. Before a payment run of this size I would do it. For a quick repeat after one adjustment changes, the Standard answer with Step 3 beside it is enough.

Both are written for a finished season. Earlier than that, the current top two of each group would count as qualified, and Step 3 would include the two finalist awards before the final is played.

### Verified results

Both answers return 33 rows and 12 columns in the same sequence, sorted by `net_amount` from high to low and then `club_id`. The first ten rows are the total and nine clubs. `All clubs` comes first because its net amount is the largest.

`[NULL]` marks an empty cell: the total row has no `club_id`, and a club row has no `unallocated_pool`.

Standard:

<!-- verified-output:D19-Q05:standard -->
| club_id | club_name | participation | group_results | qualification | stages | finalist | gross_amount | approved_adjustment | net_amount | proposed_adjustment | unallocated_pool |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [NULL] | All clubs | 48000000.00 | 16800000.00 | 6400000.00 | 14000000.00 | 7500000.00 | 92700000.00 | -112345.67 | 92587654.33 | -75000.00 | 7412345.67 |
| 204 | Villans FC | 1500000.00 | 650000.00 | 400000.00 | 1950000.00 | 5000000.00 | 9500000.00 | 0.00 | 9500000.00 | 0.00 | [NULL] |
| 202 | Giallorossi FC | 1500000.00 | 500000.00 | 400000.00 | 1950000.00 | 2500000.00 | 6850000.00 | 0.00 | 6850000.00 | 0.00 | [NULL] |
| 108 | Blaugrana FC | 1500000.00 | 850000.00 | 400000.00 | 1950000.00 | 0.00 | 4700000.00 | 0.00 | 4700000.00 | 0.00 | [NULL] |
| 107 | Gunners FC | 1500000.00 | 650000.00 | 400000.00 | 1950000.00 | 0.00 | 4500000.00 | 0.00 | 4500000.00 | 0.00 | [NULL] |
| 104 | Reds FC | 1500000.00 | 850000.00 | 400000.00 | 950000.00 | 0.00 | 3700000.00 | 0.00 | 3700000.00 | -75000.00 | [NULL] |
| 205 | Dragões FC | 1500000.00 | 850000.00 | 400000.00 | 950000.00 | 0.00 | 3700000.00 | 0.00 | 3700000.00 | 0.00 | [NULL] |
| 208 | Verdiblancos FC | 1500000.00 | 750000.00 | 400000.00 | 950000.00 | 0.00 | 3600000.00 | 0.00 | 3600000.00 | 0.00 | [NULL] |
| 307 | Kanaryalar FC | 1500000.00 | 700000.00 | 400000.00 | 950000.00 | 0.00 | 3550000.00 | 0.00 | 3550000.00 | 0.00 | [NULL] |
| 105 | Nerazzurri FC | 1500000.00 | 1000000.00 | 400000.00 | 300000.00 | 0.00 | 3200000.00 | 0.00 | 3200000.00 | 0.00 | [NULL] |

First 10 of 33 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D19-Q05:overkill -->
| club_id | club_name | participation | group_results | qualification | stages | finalist | gross_amount | approved_adjustment | net_amount | proposed_adjustment | unallocated_pool |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [NULL] | All clubs | 48000000.00 | 16800000.00 | 6400000.00 | 14000000.00 | 7500000.00 | 92700000.00 | -112345.67 | 92587654.33 | -75000.00 | 7412345.67 |
| 204 | Villans FC | 1500000.00 | 650000.00 | 400000.00 | 1950000.00 | 5000000.00 | 9500000.00 | 0.00 | 9500000.00 | 0.00 | [NULL] |
| 202 | Giallorossi FC | 1500000.00 | 500000.00 | 400000.00 | 1950000.00 | 2500000.00 | 6850000.00 | 0.00 | 6850000.00 | 0.00 | [NULL] |
| 108 | Blaugrana FC | 1500000.00 | 850000.00 | 400000.00 | 1950000.00 | 0.00 | 4700000.00 | 0.00 | 4700000.00 | 0.00 | [NULL] |
| 107 | Gunners FC | 1500000.00 | 650000.00 | 400000.00 | 1950000.00 | 0.00 | 4500000.00 | 0.00 | 4500000.00 | 0.00 | [NULL] |
| 104 | Reds FC | 1500000.00 | 850000.00 | 400000.00 | 950000.00 | 0.00 | 3700000.00 | 0.00 | 3700000.00 | -75000.00 | [NULL] |
| 205 | Dragões FC | 1500000.00 | 850000.00 | 400000.00 | 950000.00 | 0.00 | 3700000.00 | 0.00 | 3700000.00 | 0.00 | [NULL] |
| 208 | Verdiblancos FC | 1500000.00 | 750000.00 | 400000.00 | 950000.00 | 0.00 | 3600000.00 | 0.00 | 3600000.00 | 0.00 | [NULL] |
| 307 | Kanaryalar FC | 1500000.00 | 700000.00 | 400000.00 | 950000.00 | 0.00 | 3550000.00 | 0.00 | 3550000.00 | 0.00 | [NULL] |
| 105 | Nerazzurri FC | 1500000.00 | 1000000.00 | 400000.00 | 300000.00 | 0.00 | 3200000.00 | 0.00 | 3200000.00 | 0.00 | [NULL] |

First 10 of 33 rows.
<!-- /verified-output -->

The last row of the Standard answer is the club with the largest deduction:

<!-- verified-output:D19-Q05:standard rows=last -->
| club_id | club_name | participation | group_results | qualification | stages | finalist | gross_amount | approved_adjustment | net_amount | proposed_adjustment | unallocated_pool |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 305 | Roten Bullen FC | 1500000.00 | 250000.00 | 0.00 | 0.00 | 0.00 | 1750000.00 | -150000.00 | 1600000.00 | 0.00 | [NULL] |

Row 33 of 33.
<!-- /verified-output -->

### What it means

Read one club across. Reds FC has £1,500,000.00 for taking part, £850,000.00 for group results, £400,000.00 for qualifying and £950,000.00 for two knockout rounds. That makes £3,700,000.00.

Its proposed deduction of £75,000.00 stands beside the total and does not change it. If the appeal fails and the deduction is approved, the net amount becomes £3,625,000.00.

Roten Bullen FC is the last row. It earned £1,750,000.00, and an approved deduction of £150,000.00 leaves £1,600,000.00.

The total row reconciles to the pool:

| Step | Amount |
| --- | ---: |
| Approved pool | £100,000,000.00 |
| Gross awards | £92,700,000.00 |
| Approved adjustments | -£112,345.67 |
| Net entitlement | £92,587,654.33 |
| Unallocated | £7,412,345.67 |

**Unallocated** means spare limit. No club earned it, and it is not money owed to anyone. The Chief Financial Officer can now decide whether to put the net amount forward for approval.

The page is still only a calculation. Nobody has approved these amounts for payment, no payment exists, and it does not show whether the league has the cash.

The report [prize_distribution.sql](../reports/prize_distribution.sql) reads the database's own views. Its second result lists the same 32 clubs in the same sequence, with the same gross, adjustment and net amounts. It writes 0 where my answer writes 0.00. Its third result gives the same pool figures. Run it next to your answer.

### Could we simplify or skip this?

**You can skip carrying `season_id` through the steps if** the database holds one season. Today `vl.season` has one row, and the pool look-up depends on that as well.

**If that were not true,** two seasons of results could be added together, under both sets of prices. You would notice when a second pool was added, because the look-up would then return two rows. PostgreSQL would stop with error 21000: "more than one row returned by a subquery used as an expression". Before next season is loaded, add `season_id` to each step and to each join.

You can skip the calculation itself and read `vl.v_club_entitlement` once your own version has agreed with it. Repeat the comparison whenever a rule or that view changes.

### Try one more thing

Compare your figures with the database's view, club by club. Keep the CTEs of the Standard answer, and replace everything from the `select` that starts with `cast(null as integer)` with this:

```sql
select
    count(*) as clubs_in_view,
    count(*) filter (
        where entitlement.gross_amount = control.gross_amount
            and entitlement.approved_adjustment = control.adjustment_amount
            and entitlement.net_amount = control.net_amount
    ) as clubs_that_agree,
    max(abs(entitlement.net_amount - control.net_amount)) as largest_gap
from vl.v_club_entitlement as control
left join entitlement
    on entitlement.club_id = control.club_id;
```

To verify it, check that both counts are 32 and the largest gap is 0.00. Two totals can agree while two clubs are wrong by opposite amounts, and this test would find them.

**You can now** assemble an entitlement from its parts, and say what is earned, what is only proposed and what is spare.

## Reflection

Today 198 awards became 32 amounts and one total. The habit I am keeping is to write the grain of an award before its price: per club, per match or per stage. After that, I work out the total from the rates and a few counts, and see whether my list agrees.

Before you close DBeaver, explain to someone, or write down, why two legs of a quarter-final earn one award. Then say why £7,412,345.67 of the pool is not owed to anyone.

**Optional next action:** pick a club from the middle of your D19-Q05 answer, and rebuild its gross amount by hand from D19-Q01 to Q03.

## Next: Day 20

Next I prepare the payments in [Day 20](day-20.md). The entitlements become a payment schedule, and I look at balances that are only partly paid. I also test the controls that a payment has to pass, and make practice payments inside a transaction that is rolled back. Last, I reconcile what was proposed, approved and paid.

Today changed nothing, so there is nothing to reset before you start.
