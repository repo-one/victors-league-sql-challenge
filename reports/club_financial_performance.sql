-- =====================================================================
-- Victors League - The Business of Football
-- Report: club financial performance
-- One row per club for 2026, closed at 28 December 2026, in GBP.
-- Operating result is before the broadcast distribution and prizes.
-- =====================================================================

select v.club_name,
       v.external_income,
       v.transfer_income,
       v.operating_costs,
       v.operating_result,
       v.distributions,
       v.post_distribution_result,
       round(100 * v.operating_result / nullif(v.external_income + v.transfer_income, 0), 1) as operating_margin_pct,
       case when v.missing_months > 0 then 'Incomplete: ' || v.missing_months || ' monthly return missing'
            when v.operating_result > 0 then 'Operating profit'
            when v.operating_result < 0 then 'Operating loss'
            else 'Break-even' end as result_label
from vl.v_club_financial_year v
where v.financial_year = 2026
order by v.operating_result desc, v.club_id;
