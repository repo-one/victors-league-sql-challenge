# Day 19 video · Two matches, one award

| | |
| --- | --- |
| **Main exercise** | D19-Q03, Standard solution |
| **Hook** | Two matches. One prize. My query counted it twice. |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 19 lesson](../../daily-challenges/day-19.md), exercise D19-Q03 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Two matches. One prize. My query counted it twice. |
| 4–12 s | Before the final, clubs earn money for each knockout round they play. A round has two legs, but the rule pays once. |
| 12–23 s | I list both clubs in each knockout match. Then I group by club and stage, so two legs become one row. Then I join the price. |
| 23–27 s | Reds: four knockout matches, two knockout awards. |
| 27–30 s | Add it up by stage. Next, payments. |

## SQL to select

In [day-19.sql](../../daily-challenges/day-19.sql), go to `D19-Q03`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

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

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `club_id`, `club_name`, `stage_name`, `matches_played`, `trigger_event`, `award_amount`
- **Rows:** the three rows of Reds FC, which are rows 5 to 7 of 44, with `matches_played` and `award_amount` highlighted
- **Order:** `club_id`, then the sequence of the stages

The recording must show the same rows.

<!-- verified-output:D19-Q03:standard rows=5-7 -->
| club_id | club_name | stage_name | matches_played | trigger_event | award_amount |
| ---: | --- | --- | ---: | --- | ---: |
| 104 | Reds FC | Group stage | 6 | group_qualified | 400000.00 |
| 104 | Reds FC | Round of 16 | 2 | r16_appearance | 300000.00 |
| 104 | Reds FC | Quarter-final | 2 | qf_appearance | 650000.00 |

Rows 5 to 7 of 44.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 19" and the hook. |
| 4–12 s | Step 1 of the Overkill solution, run before recording. Zoom in on `stage_code`, then on the last two columns, `wrong_total_by_match` and `right_total_by_club`. The caption adds up their three rows. |
| 12–23 s | The SQL editor. Zoom in on `knockout_side`, then on the `group by`, then on `inner join approved_rule`. Execute at about 21 s. |
| 23–27 s | The result grid, cropped to rows 5 to 7. Highlight 2 and 2 in `matches_played`, then the two amounts in `award_amount`. |
| 27–30 s | Point at `stage_name`, then show the end card: "Day 20: Prepare the payments". |

Keep the rest of the grid out of frame. Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Two matches. One prize. |
| 4–12 s | Counted by leg: £28m. By the rule: £14m |
| 12–16 s | List both clubs in each knockout match |
| 16–19 s | Group by club and stage |
| 19–23 s | Then join the price |
| 23–27 s | Four matches, two awards |
| 27–30 s | Your turn: total by stage |

## Public caption (optional)

Day 19 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today match results become prize entitlements. The lesson has five follow-along exercises. Four price one kind of award each: taking part, wins and draws, the stages reached and the final. The fifth puts every club's entitlement on one page.

Prices come from a table of rules, and each total is checked against those rules and against the database's own view. An entitlement is a calculation, not an approval and not a payment.

The lesson and database are free to use. Clubs, people and amounts are fictional.
