-- =====================================================================
-- Victors League - The Business of Football
-- Report: final settlement
-- Works before, during and after the settlement. Before a batch exists the
-- status is 'not proposed' and the amounts are live calculations.
-- =====================================================================

-- 1. One row per participating club.
select s.club_name, s.classification, s.placement_band, s.highest_stage,
       s.group_won, s.group_drawn, s.group_lost,
       s.participation, s.group_wins, s.group_draws, s.qualification,
       s.stage_appearances, s.finalist,
       s.gross_entitlement, s.adjustments, s.adjustment_reasons, s.pending_adjustments,
       s.net_entitlement, s.approved_amount, s.amount_paid, s.outstanding, s.payment_status
from vl.v_club_settlement s
order by s.display_order;

-- 2. Control total. Both differences should be 0.00.
select count(*) as clubs,
       sum(s.net_entitlement) as net_entitlement,
       sum(s.approved_amount) as approved,
       sum(s.amount_paid) as paid,
       sum(s.outstanding) as outstanding,
       sum(s.gross_entitlement + s.adjustments - s.net_entitlement) as award_difference,
       sum(s.amount_paid) - (select coalesce(sum(y.amount), 0) from vl.settlement_payment y) as payment_difference
from vl.v_club_settlement s;

-- 3. Payment list. Empty until the batch is paid.
select y.payment_ref, c.club_name, y.instalment_no, y.paid_on, y.amount
from vl.settlement_payment y
join vl.settlement_obligation o on o.obligation_id = y.obligation_id
join vl.club c on c.club_id = o.club_id
order by y.payment_ref;
