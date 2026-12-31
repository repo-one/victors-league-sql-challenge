-- =====================================================================
-- Victors League - The Business of Football
-- Day 21 starting point: one approved, unpaid batch, VL2026-FINAL.
--
-- Clears any earlier settlement first, so it is safe to run again and
-- does not need Day 20. D21-Q04 then pays the batch.
-- =====================================================================

begin;

truncate table
    vl.settlement_payment,
    vl.settlement_event,
    vl.settlement_obligation_component,
    vl.settlement_obligation,
    vl.settlement_batch
    restart identity;

select * from vl.propose_settlement('VL2026-FINAL', date '2026-12-28', 'Settlement Analyst');

select * from vl.approve_settlement('VL2026-FINAL', date '2026-12-28', 'Finance Director');

commit;

select b.batch_ref, b.batch_status, count(o.obligation_id) as clubs, sum(o.net_amount) as approved_amount
from vl.settlement_batch b
join vl.settlement_obligation o on o.batch_id = b.batch_id
group by b.batch_ref, b.batch_status;
