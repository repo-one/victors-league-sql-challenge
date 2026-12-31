-- =====================================================================
-- Victors League - The Business of Football
-- Report: tournament standings
-- 1. Final group tables. 2. Knockout ties. 3. Final classification.
-- =====================================================================

-- 1. One row per club. The top two in each group advance.
select g.group_code, g.group_position, c.club_name, g.played, g.won, g.drawn, g.lost,
       g.goals_for, g.goals_against, g.goal_difference, g.points,
       g.group_position <= 2 as qualified,
       g.decided_by_lot
from vl.v_group_standing g
join vl.club c on c.club_id = g.club_id
order by g.group_code, g.group_position;

-- 2. One row per tie. Shootout goals are never part of the aggregate.
select s.stage_name, t.slot_no, a.club_name as side_1, b.club_name as side_2,
       t.side_1_goals || '-' || t.side_2_goals as aggregate_score,
       t.side_1_shootout || '-' || t.side_2_shootout as shootout_score,
       w.club_name as winner
from vl.v_knockout_tie_result t
join vl.stage s on s.stage_code = t.stage_code
join vl.club a  on a.club_id = t.side_1_club_id
join vl.club b  on b.club_id = t.side_2_club_id
left join vl.club w on w.club_id = t.winner_club_id
order by s.stage_order, t.slot_no;

-- 3. One row per club. Clubs in the same band finished level; the order
--    inside a band is for display only.
select f.placement_band, f.classification, f.club_name, f.group_code, f.group_position, f.group_points
from vl.v_final_classification f
order by f.display_order;
