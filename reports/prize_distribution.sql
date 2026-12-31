-- =====================================================================
-- Victors League - The Business of Football
-- Report: prize distribution
-- What the approved rules say each club has earned, in GBP. This is an
-- entitlement: not an approval and not a payment.
-- =====================================================================

-- 1. One row per award type, then a total.
select coalesce(e.trigger_event, 'total') as award,
       count(*) as awards,
       case when grouping(e.trigger_event) = 0 then min(e.amount) end as amount_each,
       sum(e.amount) as total_amount
from vl.v_entitlement_component e
group by rollup (e.trigger_event)
order by grouping(e.trigger_event), total_amount desc, award;

-- 2. One row per club.
select c.club_name, e.gross_amount, e.adjustment_amount, e.net_amount
from vl.v_club_entitlement e
join vl.club c on c.club_id = e.club_id
order by e.net_amount desc, e.club_id;

-- 3. Pool check. Unallocated means spare limit, not money owed.
select p.approved_amount as approved_pool,
       sum(e.gross_amount) as gross_entitlement,
       sum(e.adjustment_amount) as adjustments,
       sum(e.net_amount) as net_entitlement,
       p.approved_amount - sum(e.net_amount) as unallocated
from vl.prize_pool p
join vl.v_club_entitlement e on e.season_id = p.season_id
group by p.pool_id, p.approved_amount;
