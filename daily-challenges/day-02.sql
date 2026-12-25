-- @day: 02
-- @title: Filter club finances
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 02: Filter club finances
--
-- Lesson: daily-challenges/day-02.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
--
-- Amounts are in pounds: fifty million is 50000000, with no commas.
-- =====================================================================


-- =====================================================================
-- @exercise D02-Q01: Find clubs with revenue above £50 million
-- @kind: read
-- @order: disclosed_revenue desc, club_name
-- =====================================================================

-- @standard
select
    club_name,
    country_name,
    disclosed_revenue
from vl.v_club_disclosure
where financial_year = 2025
    and disclosed_revenue > 50000000
order by disclosed_revenue desc, club_name;
-- @end

-- @overkill
-- Step 1: which years are here, and where does each club fall?
select
    disclosure.financial_year,
    count(*) as clubs,
    count(*) filter (where disclosure.disclosed_revenue > 50000000) as above_line,
    count(*) filter (where disclosure.disclosed_revenue <= 50000000) as on_or_below_line,
    count(*) filter (where disclosure.disclosed_revenue is null) as not_disclosed
from vl.v_club_disclosure as disclosure
group by disclosure.financial_year
order by disclosure.financial_year;

-- Step 2: which clubs are within one pound of the line?
select
    disclosure.club_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.disclosed_revenue >= 49999999
    and disclosure.disclosed_revenue <= 50000001
order by disclosure.disclosed_revenue, disclosure.club_name;

-- Answer: the same clubs, with every column qualified
select
    disclosure.club_name,
    disclosure.country_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (disclosure.disclosed_revenue > 50000000)
order by disclosure.disclosed_revenue desc, disclosure.club_name;
-- @end


-- =====================================================================
-- @exercise D02-Q02: Find high-cost clubs that need a follow-up
-- @kind: read
-- @order: disclosed_operating_expenses desc, club_name
-- =====================================================================

-- @standard
select
    club_name,
    disclosed_revenue,
    disclosed_operating_expenses,
    audit_status
from vl.v_club_disclosure
where financial_year = 2025
    and disclosed_operating_expenses > 30000000
    and (
        audit_status = 'unaudited'
        or disclosed_operating_expenses > disclosed_revenue
    )
order by disclosed_operating_expenses desc, club_name;
-- @end

-- @overkill
-- Step 1: among the high-cost clubs, how many meet each reason?
select
    count(*) as high_cost_clubs,
    count(*) filter (
        where disclosure.audit_status = 'unaudited'
    ) as unaudited,
    count(*) filter (
        where disclosure.disclosed_operating_expenses > disclosure.disclosed_revenue
    ) as costs_above_revenue,
    count(*) filter (
        where disclosure.audit_status = 'unaudited'
            and disclosure.disclosed_operating_expenses > disclosure.disclosed_revenue
    ) as both_reasons
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.disclosed_operating_expenses > 30000000;

-- Step 2: does any club sit exactly on the £30 million limit?
select
    disclosure.club_name,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.disclosed_operating_expenses = 30000000
order by disclosure.club_name;

-- Answer: the same follow-up list, with each condition in its own parentheses
select
    disclosure.club_name,
    disclosure.disclosed_revenue,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (disclosure.disclosed_operating_expenses > 30000000)
    and (
        (disclosure.audit_status = 'unaudited')
        or (disclosure.disclosed_operating_expenses > disclosure.disclosed_revenue)
    )
order by disclosure.disclosed_operating_expenses desc, disclosure.club_name;
-- @end


-- =====================================================================
-- @exercise D02-Q03: Find clubs inside a revenue band
-- @kind: read
-- @order: disclosed_revenue, club_name
-- =====================================================================

-- @standard
select
    club_name,
    country_name,
    disclosed_revenue
from vl.v_club_disclosure
where financial_year = 2025
    and disclosed_revenue between 30000000 and 50000000
order by disclosed_revenue, club_name;
-- @end

-- @overkill
-- Step 1: which clubs are within one pound of either end?
select
    disclosure.club_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and (
        (disclosure.disclosed_revenue >= 29999999 and disclosure.disclosed_revenue <= 30000001)
        or (disclosure.disclosed_revenue >= 49999999 and disclosure.disclosed_revenue <= 50000001)
    )
order by disclosure.disclosed_revenue, disclosure.club_name;

-- Step 2: does every club fall in exactly one place?
select
    count(*) as clubs,
    count(*) filter (where disclosure.disclosed_revenue < 30000000) as below_band,
    count(*) filter (where disclosure.disclosed_revenue between 30000000 and 50000000) as inside_band,
    count(*) filter (where disclosure.disclosed_revenue > 50000000) as above_band,
    count(*) filter (where disclosure.disclosed_revenue is null) as not_disclosed
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025;

-- Answer: the same band, with both ends written out
select
    disclosure.club_name,
    disclosure.country_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (
        disclosure.disclosed_revenue >= 30000000
        and disclosure.disclosed_revenue <= 50000000
    )
order by disclosure.disclosed_revenue, disclosure.club_name;
-- @end


-- =====================================================================
-- @exercise D02-Q04: Shortlist clubs from selected countries
-- @kind: read
-- @order: country_name, disclosed_revenue desc, club_name
-- =====================================================================

-- @standard
select
    country_name,
    club_name,
    disclosed_revenue
from vl.v_club_disclosure
where financial_year = 2025
    and country_name in ('Germany', 'Italy', 'Spain')
    and disclosed_revenue > 50000000
order by country_name, disclosed_revenue desc, club_name;
-- @end

-- @overkill
-- Step 1: does each country match, and how many of its clubs pass?
select
    disclosure.country_name,
    count(*) as clubs,
    count(*) filter (where disclosure.disclosed_revenue > 50000000) as above_line
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.country_name in ('Germany', 'Italy', 'Spain')
group by disclosure.country_name
order by disclosure.country_name;

-- Answer: the same shortlist, with the country list written out in parentheses
select
    disclosure.country_name,
    disclosure.club_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (
        disclosure.country_name = 'Germany'
        or disclosure.country_name = 'Italy'
        or disclosure.country_name = 'Spain'
    )
    and (disclosure.disclosed_revenue > 50000000)
order by disclosure.country_name, disclosure.disclosed_revenue desc, disclosure.club_name;
-- @end


-- =====================================================================
-- @exercise D02-Q05: List incomplete annual disclosures
-- @kind: read
-- @order: club_name
-- =====================================================================

-- @standard
select
    club_name,
    disclosed_revenue,
    disclosed_operating_expenses,
    audit_status
from vl.v_club_disclosure
where financial_year = 2025
    and (
        disclosed_revenue is null
        or disclosed_operating_expenses is null
    )
order by club_name;
-- @end

-- @overkill
-- Step 1: how many figures are present, and how many are missing?
select
    count(*) as clubs,
    count(disclosure.disclosed_revenue) as revenue_present,
    count(*) - count(disclosure.disclosed_revenue) as revenue_missing,
    count(disclosure.disclosed_operating_expenses) as costs_present,
    count(*) - count(disclosure.disclosed_operating_expenses) as costs_missing
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025;

-- Step 2: which clubs reported a true zero?
select
    disclosure.club_name,
    disclosure.disclosed_revenue,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and (
        disclosure.disclosed_revenue = 0
        or disclosure.disclosed_operating_expenses = 0
    )
order by disclosure.club_name;

-- Answer: the same follow-up list, with every column qualified
select
    disclosure.club_name,
    disclosure.disclosed_revenue,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (
        (disclosure.disclosed_revenue is null)
        or (disclosure.disclosed_operating_expenses is null)
    )
order by disclosure.club_name;
-- @end
