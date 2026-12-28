# Day 09 video · Level on everything

| | |
| --- | --- |
| **Main exercise** | D09-Q04, Standard solution |
| **Hook** | Two clubs level on everything. Who goes through? |
| **Length and format** | About 30 seconds, vertical 1080 × 1920, 30 fps |
| **Baseline** | The clean installed `victors_league` database. The query only reads, so no reset is needed. |
| **Lesson link** | [Day 09 lesson](../../daily-challenges/day-09.md), exercise D09-Q04 |

## Voiceover

| Time | Say |
| --- | --- |
| 0–4 s | Two clubs level on everything. Who goes through? |
| 4–12 s | The top two in each group advance. I need one clear place for every club, even when their results are level. |
| 12–23 s | In a group, rank gives level clubs the same number. Row number never repeats. I learned to add the lot to its sort, so rules break the tie, not chance. |
| 23–27 s | Group D: they share a rank, but not a place. |
| 27–30 s | Try it after matchday three. Next, money. |

## SQL to select

In [day-09.sql](../../daily-challenges/day-09.sql), go to `D09-Q04`. Select everything between `-- @standard` and `-- @end`, without those two marker lines:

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

Choose **SQL Editor > Execute SQL query**.

## Visible result

- **Columns:** `group_code`, `group_position`, `group_rank`, `club_name`, `points`, `goal_difference`, `goals_for`, `draw_order`
- **Rows:** the four rows of Group D, which are rows 13 to 16 of 32, with the two clubs on rank 2, Merengues FC and Red Devils FC, highlighted
- **Order:** `group_code`, then `group_position`

The recording must show the same rows.

<!-- verified-output:D09-Q04:standard rows=13-16 -->
| group_code | group_position | group_rank | club_name | points | goal_difference | goals_for | draw_order |
| --- | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| D | 1 | 1 | Kanaryalar FC | 11 | 0 | 10 | 4 |
| D | 2 | 2 | Merengues FC | 8 | 1 | 8 | 2 |
| D | 3 | 2 | Red Devils FC | 8 | 1 | 8 | 3 |
| D | 4 | 4 | Sešívaní FC | 5 | -2 | 7 | 1 |

Rows 13 to 16 of 32.
<!-- /verified-output -->

## Shot list

| Time | Picture |
| --- | --- |
| 0–4 s | Dark navy card in white and gold: "Victors League", "Day 09" and the hook. |
| 4–12 s | The Group D rows from a grid run before recording. Crop to the club name and the three measures, with ranks and positions out of frame. |
| 12–23 s | The SQL editor, cropped to the last `select`. Zoom in on `rank()`, then `row_number()`, then `entry.draw_order`. Execute at about 21 s. |
| 23–27 s | The result grid, scrolled to Group D. Highlight the repeated number in `group_rank`, then 2 and 3 in `group_position`. |
| 27–30 s | Point at the two `where` lines in the first step, then show the end card: "Day 10: Financial and sporting performance". |

Before recording, enlarge the editor and grid text. Hide the connection panel and anything else on the desktop that is not part of the lesson.

## On-screen captions

| Time | Caption |
| --- | --- |
| 0–4 s | Level on everything. Who advances? |
| 4–12 s | Two places per group |
| 12–15 s | `rank()`: level clubs share a number |
| 15–18 s | `row_number()`: no repeats in a group |
| 18–23 s | The lot goes last in the sort |
| 23–27 s | Same rank, different place |
| 27–30 s | Your turn: the table after matchday 3 |

## Public caption (optional)

Day 09 of Victors League — The Business of Football, a 21-day SQL series built on a fictional football competition.

Today the group tables are built from the match scores, and a lot settles the one place that scores cannot. The lesson has five follow-along exercises: turn results into points, count wins, draws and losses, calculate goal difference, rank each group, and list the 16 qualifiers. Each one has a short answer and a longer one that checks it.

The lesson and database are free to use. Clubs, people and amounts are fictional.
