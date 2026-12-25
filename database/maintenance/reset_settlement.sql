-- =====================================================================
-- Victors League - The Business of Football
-- Settlement reset. Empties the five settlement tables and restarts
-- their numbering. Clubs, results, rules and adjustments are untouched.
-- =====================================================================

begin;

truncate table
    vl.settlement_payment,
    vl.settlement_event,
    vl.settlement_obligation_component,
    vl.settlement_obligation,
    vl.settlement_batch
    restart identity;

commit;

select 'settlement batches left' as measure, count(*) as row_count
from vl.settlement_batch;
