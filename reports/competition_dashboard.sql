-- =====================================================================
-- Victors League - The Business of Football
-- Report: competition dashboard
-- Organiser position at 28 December 2026, in GBP. One row per measure.
-- Works before and after the settlement.
-- =====================================================================

select d.as_of_date, d.ruleset_ref, coalesce(d.batch_ref, 'none') as batch_ref,
       d.section, d.measure, d.amount
from vl.v_competition_dashboard d
order by d.line_no;
