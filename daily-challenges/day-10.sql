-- @day: 10
-- @title: Financial and sporting performance
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 10: Financial and sporting performance
--
-- Lesson: daily-challenges/day-10.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D10-Q01: Rank clubs by revenue
-- @kind: read
-- @order: revenue_rank, club_id
-- =====================================================================

-- @standard
with club_revenue as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recognised_revenue
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class = 'external'
        and income.owner_id <> 1
    group by income.owner_id
)
select
    rank() over (order by club_revenue.recognised_revenue desc) as revenue_rank,
    club.club_id,
    club.club_name,
    club_revenue.recognised_revenue
from club_revenue
inner join vl.club as club
    on club.club_id = club_revenue.club_id
order by
    revenue_rank,
    club.club_id;
-- @end

-- @overkill
-- Step 1: is it one row per club, and are there as many ranks as different amounts?
with club_revenue as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recognised_revenue
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class = 'external'
        and income.owner_id <> 1
    group by income.owner_id
),
ranked as (
    select
        club_revenue.club_id,
        club_revenue.recognised_revenue,
        rank() over (order by club_revenue.recognised_revenue desc) as revenue_rank
    from club_revenue
)
select
    count(*) as rows_in_step,
    count(distinct ranked.club_id) as different_clubs,
    count(distinct ranked.recognised_revenue) as different_amounts,
    count(distinct ranked.revenue_rank) as different_ranks
from ranked;

-- Step 2: which clubs share a rank, and who comes just before and after them?
with club_revenue as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recognised_revenue
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class = 'external'
        and income.owner_id <> 1
    group by income.owner_id
),
ranked as (
    select
        club_revenue.club_id,
        club_revenue.recognised_revenue,
        rank() over (order by club_revenue.recognised_revenue desc) as revenue_rank
    from club_revenue
)
select
    ranked.revenue_rank,
    ranked.club_id,
    club.club_name,
    ranked.recognised_revenue
from ranked
inner join vl.club as club
    on club.club_id = ranked.club_id
where ranked.revenue_rank between 16 and 19
order by
    ranked.revenue_rank,
    ranked.club_id;

-- Answer: the same ranking, with the total and the rank in one query
select
    rank() over (order by sum(income.amount) desc) as revenue_rank,
    club.club_id,
    club.club_name,
    sum(income.amount) as recognised_revenue
from vl.club as club
inner join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.movement_class = 'external'
    and income.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by
    revenue_rank,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D10-Q02: Rank clubs by operating costs
-- @kind: read
-- @order: cost_rank, club_id
-- =====================================================================

-- @standard
with club_cost as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    rank() over (order by club_cost.operating_costs desc) as cost_rank,
    dense_rank() over (order by club_cost.operating_costs desc) as cost_dense_rank,
    club.club_id,
    club.club_name,
    club_cost.operating_costs
from club_cost
inner join vl.club as club
    on club.club_id = club_cost.club_id
order by
    cost_rank,
    club.club_id;
-- @end

-- @overkill
-- Step 1: how far does each kind of rank count?
with club_cost as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
),
ranked as (
    select
        club_cost.club_id,
        club_cost.operating_costs,
        rank() over (order by club_cost.operating_costs desc) as cost_rank,
        dense_rank() over (order by club_cost.operating_costs desc) as cost_dense_rank
    from club_cost
)
select
    count(*) as clubs,
    count(distinct ranked.operating_costs) as different_costs,
    max(ranked.cost_rank) as last_rank,
    max(ranked.cost_dense_rank) as last_dense_rank
from ranked;

-- Step 2: did the two level clubs spend their money in the same way?
select
    club.club_id,
    club.club_name,
    sum(cost.amount) filter (where category.category_group = 'employment') as employment_costs,
    sum(cost.amount) filter (where category.category_group = 'match_cost') as match_costs,
    sum(cost.amount) filter (where category.category_group = 'overhead') as overheads,
    sum(cost.amount) as operating_costs
from vl.v_expense_recognised as cost
inner join vl.finance_category as category
    on category.category_code = cost.category_code
inner join vl.club as club
    on club.club_id = cost.owner_id
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id in (105, 107)
group by
    club.club_id,
    club.club_name
order by club.club_id;

-- Answer: the same two ranks, one from counting clubs and one from counting costs
with club_cost as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    (
        select count(*)
        from club_cost as dearer
        where dearer.operating_costs > club_cost.operating_costs
    ) + 1 as cost_rank,
    (
        select count(distinct dearer.operating_costs)
        from club_cost as dearer
        where dearer.operating_costs > club_cost.operating_costs
    ) + 1 as cost_dense_rank,
    club.club_id,
    club.club_name,
    club_cost.operating_costs
from club_cost
inner join vl.club as club
    on club.club_id = club_cost.club_id
order by
    cost_rank,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D10-Q03: Compare positions across years
-- @kind: read
-- @order: current_rank, club_id
-- =====================================================================

-- @standard
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status <> 'missing') as returns_received
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where income.movement_class = 'external'
    group by
        income.owner_id,
        period.financial_year
),
club_year as (
    select
        year_return.club_id,
        year_return.financial_year,
        case
            when year_return.returns_received > 0 then coalesce(year_income.income_total, 0.00)
        end as revenue
    from year_return
    left join year_income
        on year_income.club_id = year_return.club_id
        and year_income.financial_year = year_return.financial_year
),
ranked as (
    select
        club_id,
        financial_year,
        case
            when revenue is not null then rank() over (
                partition by financial_year
                order by revenue desc nulls last
            )
        end as revenue_rank
    from club_year
),
compared as (
    select
        club_id,
        financial_year,
        revenue_rank as current_rank,
        lag(revenue_rank) over (
            partition by club_id
            order by financial_year
        ) as previous_rank
    from ranked
)
select
    compared.current_rank,
    club.club_id,
    club.club_name,
    compared.previous_rank,
    compared.previous_rank - compared.current_rank as places_gained,
    case
        when compared.previous_rank is null then 'No 2025 rank'
        when compared.current_rank < compared.previous_rank then 'Up'
        when compared.current_rank > compared.previous_rank then 'Down'
        else 'Same'
    end as movement
from compared
inner join vl.club as club
    on club.club_id = compared.club_id
where compared.financial_year = 2026
order by
    compared.current_rank,
    club.club_id;
-- @end

-- @overkill
-- Step 1: does every club have a row for both years, and which revenue is not known?
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status <> 'missing') as returns_received
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where income.movement_class = 'external'
    group by
        income.owner_id,
        period.financial_year
)
select
    year_return.financial_year,
    count(*) as clubs,
    count(year_income.club_id) as clubs_with_income,
    count(*) filter (where year_return.returns_received = 0) as clubs_with_no_return,
    count(*) filter (where year_return.returns_received between 1 and 11) as clubs_with_part_year
from year_return
left join year_income
    on year_income.club_id = year_return.club_id
    and year_income.financial_year = year_return.financial_year
group by year_return.financial_year
order by year_return.financial_year;

-- Step 2: what do lag and lead see from each row of three clubs?
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status <> 'missing') as returns_received
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where income.movement_class = 'external'
    group by
        income.owner_id,
        period.financial_year
),
club_year as (
    select
        year_return.club_id,
        year_return.financial_year,
        year_return.returns_received,
        case
            when year_return.returns_received > 0 then coalesce(year_income.income_total, 0.00)
        end as revenue
    from year_return
    left join year_income
        on year_income.club_id = year_return.club_id
        and year_income.financial_year = year_return.financial_year
),
ranked as (
    select
        club_year.club_id,
        club_year.financial_year,
        club_year.returns_received,
        club_year.revenue,
        case
            when club_year.revenue is not null then rank() over (
                partition by club_year.financial_year
                order by club_year.revenue desc nulls last
            )
        end as revenue_rank
    from club_year
),
compared as (
    select
        ranked.club_id,
        ranked.financial_year,
        ranked.returns_received,
        ranked.revenue,
        ranked.revenue_rank,
        lag(ranked.revenue_rank) over (
            partition by ranked.club_id
            order by ranked.financial_year
        ) as lag_rank,
        lead(ranked.revenue_rank) over (
            partition by ranked.club_id
            order by ranked.financial_year
        ) as lead_rank
    from ranked
)
select
    compared.club_id,
    compared.financial_year,
    compared.returns_received,
    compared.revenue,
    compared.revenue_rank,
    compared.lag_rank,
    compared.lead_rank
from compared
where compared.club_id in (107, 307, 406)
order by
    compared.club_id,
    compared.financial_year;

-- Answer: the same comparison, standing on 2025 and looking forward with lead
with club_year as (
    select
        monthly.club_id,
        period.financial_year,
        case
            when count(*) filter (where monthly.return_status <> 'missing') > 0 then coalesce(
                (
                    select sum(income.amount)
                    from vl.v_income_recognised as income
                    inner join vl.reporting_period as income_period
                        on income_period.period_id = income.period_id
                    where income.owner_id = monthly.club_id
                        and income_period.financial_year = period.financial_year
                        and income.movement_class = 'external'
                ),
                0.00
            )
        end as revenue
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
ranked as (
    select
        club_year.club_id,
        club_year.financial_year,
        case
            when club_year.revenue is not null then rank() over (
                partition by club_year.financial_year
                order by club_year.revenue desc nulls last
            )
        end as revenue_rank
    from club_year
),
compared as (
    select
        ranked.club_id,
        ranked.financial_year,
        ranked.revenue_rank as previous_rank,
        lead(ranked.revenue_rank) over (
            partition by ranked.club_id
            order by ranked.financial_year
        ) as current_rank
    from ranked
)
select
    compared.current_rank,
    club.club_id,
    club.club_name,
    compared.previous_rank,
    compared.previous_rank - compared.current_rank as places_gained,
    case
        when compared.previous_rank is null then 'No 2025 rank'
        when compared.current_rank < compared.previous_rank then 'Up'
        when compared.current_rank > compared.previous_rank then 'Down'
        else 'Same'
    end as movement
from compared
inner join vl.club as club
    on club.club_id = compared.club_id
where compared.financial_year = 2025
order by
    compared.current_rank,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D10-Q04: Calculate comparable revenue growth
-- @kind: read
-- @order: growth_pct desc nulls first, club_id
-- =====================================================================

-- @standard
with club_income as (
    select
        income.owner_id as club_id,
        sum(income.amount) filter (where income.period_id between 202501 and 202512) as income_2025,
        sum(income.amount) filter (where income.period_id between 202601 and 202612) as income_2026
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where category.is_comparable = true
    group by income.owner_id
),
return_gap as (
    select
        club_id,
        count(*) filter (where period_id between 202501 and 202512) as missing_2025,
        count(*) filter (where period_id between 202601 and 202612) as missing_2026
    from vl.club_return
    where return_status = 'missing'
    group by club_id
),
comparable as (
    select
        club.club_id,
        club.club_name,
        case
            when coalesce(return_gap.missing_2025, 0) = 0 then coalesce(club_income.income_2025, 0.00)
        end as revenue_2025,
        case
            when coalesce(return_gap.missing_2026, 0) = 0 then coalesce(club_income.income_2026, 0.00)
        end as revenue_2026
    from vl.club as club
    left join club_income
        on club_income.club_id = club.club_id
    left join return_gap
        on return_gap.club_id = club.club_id
)
select
    club_id,
    club_name,
    revenue_2025,
    revenue_2026,
    round(100 * (revenue_2026 - revenue_2025) / nullif(revenue_2025, 0), 1) as growth_pct,
    case
        when revenue_2025 is null
            or revenue_2026 is null then 'Unknown: return missing'
        when revenue_2025 = 0 then 'Undefined: no 2025 revenue'
        else 'Measured'
    end as growth_status
from comparable
order by
    growth_pct desc nulls first,
    club_id;
-- @end

-- @overkill
-- Step 1: which kinds of income did clubs have in both years?
select
    income.category_code,
    category.is_comparable,
    sum(income.amount) filter (where income.period_id between 202501 and 202512) as income_2025,
    sum(income.amount) filter (where income.period_id between 202601 and 202612) as income_2026
from vl.v_income_recognised as income
inner join vl.finance_category as category
    on category.category_code = income.category_code
where income.owner_id <> 1
group by
    income.category_code,
    category.is_comparable
order by
    category.is_comparable desc,
    income.category_code;

-- Step 2: which returns were missing or nil, and in which year?
select
    monthly.club_id,
    period.financial_year,
    monthly.return_status,
    count(*) as months
from vl.club_return as monthly
inner join vl.reporting_period as period
    on period.period_id = monthly.period_id
where monthly.return_status <> 'submitted'
group by
    monthly.club_id,
    period.financial_year,
    monthly.return_status
order by
    monthly.club_id,
    period.financial_year;

-- Step 3: for one club, how much would ticket income change the growth?
with one_club as (
    select
        income.owner_id as club_id,
        sum(income.amount) filter (
            where category.is_comparable = true
                and income.period_id between 202501 and 202512
        ) as comparable_2025,
        sum(income.amount) filter (
            where category.is_comparable = true
                and income.period_id between 202601 and 202612
        ) as comparable_2026,
        sum(income.amount) filter (
            where income.category_code = 'ticketing'
                and income.period_id between 202601 and 202612
        ) as tickets_2026
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where income.owner_id = 407
    group by income.owner_id
)
select
    one_club.club_id,
    one_club.comparable_2025,
    one_club.comparable_2026,
    one_club.tickets_2026,
    round(
        100 * (one_club.comparable_2026 - one_club.comparable_2025) / one_club.comparable_2025, 1
    ) as growth_without_tickets,
    round(
        100 * (one_club.comparable_2026 + one_club.tickets_2026 - one_club.comparable_2025)
            / one_club.comparable_2025, 1
    ) as growth_with_tickets
from one_club;

-- Answer: the same growth, with one row per club and year, and lag for the year before
with year_return as (
    select
        monthly.club_id,
        period.financial_year,
        count(*) filter (where monthly.return_status = 'missing') as missing_months
    from vl.club_return as monthly
    inner join vl.reporting_period as period
        on period.period_id = monthly.period_id
    group by
        monthly.club_id,
        period.financial_year
),
year_income as (
    select
        income.owner_id as club_id,
        period.financial_year,
        sum(income.amount) as income_total
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    inner join vl.reporting_period as period
        on period.period_id = income.period_id
    where category.is_comparable = true
    group by
        income.owner_id,
        period.financial_year
),
club_year as (
    select
        year_return.club_id,
        year_return.financial_year,
        case
            when year_return.missing_months = 0 then coalesce(year_income.income_total, 0.00)
        end as revenue
    from year_return
    left join year_income
        on year_income.club_id = year_return.club_id
        and year_income.financial_year = year_return.financial_year
),
compared as (
    select
        club_year.club_id,
        club_year.financial_year,
        lag(club_year.revenue) over (
            partition by club_year.club_id
            order by club_year.financial_year
        ) as revenue_2025,
        club_year.revenue as revenue_2026
    from club_year
)
select
    club.club_id,
    club.club_name,
    compared.revenue_2025,
    compared.revenue_2026,
    case
        when compared.revenue_2025 > 0
            then round(100 * compared.revenue_2026 / compared.revenue_2025 - 100, 1)
    end as growth_pct,
    case
        when compared.revenue_2025 is null
            or compared.revenue_2026 is null then 'Unknown: return missing'
        when compared.revenue_2025 = 0 then 'Undefined: no 2025 revenue'
        else 'Measured'
    end as growth_status
from compared
inner join vl.club as club
    on club.club_id = compared.club_id
where compared.financial_year = 2026
order by
    growth_pct desc nulls first,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D10-Q05: Build the performance overview
-- @kind: read
-- @order: operating_result desc nulls last, club_name
-- =====================================================================

-- @standard
with sporting as (
    select
        club_id,
        concat(group_position, group_code) as group_place,
        points
    from vl.v_group_standing
),
income_total as (
    select
        owner_id as club_id,
        sum(amount) as recorded_income
    from vl.v_income_recognised
    where period_id between 202601 and 202612
        and movement_class <> 'distribution'
        and owner_id <> 1
    group by owner_id
),
cost_total as (
    select
        owner_id as club_id,
        sum(amount) as operating_costs
    from vl.v_expense_recognised
    where period_id between 202601 and 202612
        and movement_class <> 'distribution'
        and owner_id <> 1
    group by owner_id
),
return_check as (
    select
        club_id,
        count(*) filter (where return_status = 'missing') as missing_months
    from vl.club_return
    where period_id between 202601 and 202612
    group by club_id
),
venue as (
    select
        host_club_id as club_id,
        avg(turnstile_attendance) as average_crowd
    from vl.v_match_attendance
    where is_neutral = false
    group by host_club_id
),
overview as (
    select
        club.club_name,
        sporting.group_place,
        sporting.points,
        income_total.recorded_income,
        cost_total.operating_costs,
        case
            when return_check.missing_months = 0
                then income_total.recorded_income - cost_total.operating_costs
        end as operating_result,
        return_check.missing_months,
        venue.average_crowd
    from vl.club as club
    inner join sporting
        on sporting.club_id = club.club_id
    inner join income_total
        on income_total.club_id = club.club_id
    inner join cost_total
        on cost_total.club_id = club.club_id
    inner join return_check
        on return_check.club_id = club.club_id
    inner join venue
        on venue.club_id = club.club_id
),
ranked as (
    select
        overview.*,
        rank() over (order by points desc) as points_rank,
        rank() over (order by operating_costs desc) as cost_rank,
        case
            when operating_result is not null
                then rank() over (order by operating_result desc nulls last)
        end as result_rank,
        rank() over (order by average_crowd desc) as crowd_rank
    from overview
)
select
    club_name,
    group_place,
    points,
    points_rank,
    recorded_income,
    operating_costs,
    cost_rank,
    operating_result,
    result_rank,
    missing_months,
    round(average_crowd, 0) as average_home_crowd,
    crowd_rank,
    concat_ws(
        ', ',
        case when points_rank = 1 then 'most points' end,
        case when cost_rank = 1 then 'highest costs' end,
        case when result_rank = 1 then 'best result' end,
        case when crowd_rank = 1 then 'biggest crowd' end
    ) as first_for
from ranked
order by
    operating_result desc nulls last,
    club_name;
-- @end

-- @overkill
-- Step 1: does each summary have one row per club?
with sporting as (
    select standing.club_id
    from vl.v_group_standing as standing
),
income_total as (
    select income.owner_id as club_id
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class <> 'distribution'
        and income.owner_id <> 1
    group by income.owner_id
),
cost_total as (
    select cost.owner_id as club_id
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
),
return_check as (
    select monthly.club_id
    from vl.club_return as monthly
    where monthly.period_id between 202601 and 202612
    group by monthly.club_id
),
venue as (
    select crowd.host_club_id as club_id
    from vl.v_match_attendance as crowd
    where crowd.is_neutral = false
    group by crowd.host_club_id
),
stacked as (
    select
        'sporting' as summary,
        sporting.club_id
    from sporting
    union all
    select
        'income_total' as summary,
        income_total.club_id
    from income_total
    union all
    select
        'cost_total' as summary,
        cost_total.club_id
    from cost_total
    union all
    select
        'return_check' as summary,
        return_check.club_id
    from return_check
    union all
    select
        'venue' as summary,
        venue.club_id
    from venue
)
select
    stacked.summary,
    count(*) as rows_in_summary,
    count(distinct stacked.club_id) as different_clubs
from stacked
group by stacked.summary
order by stacked.summary;

-- Step 2: what happens to one club's costs if its home matches are joined as separate rows?
with cost_total as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    cost_total.club_id,
    count(*) as rows_after_join,
    max(cost_total.operating_costs) as true_costs,
    sum(cost_total.operating_costs) as repeated_costs
from cost_total
inner join vl.v_match_attendance as crowd
    on crowd.host_club_id = cost_total.club_id
where cost_total.club_id = 106
group by cost_total.club_id;

-- Step 3: who is first for each measure, and is anyone level with them?
with measure as (
    select
        'most points' as first_for,
        standing.club_id,
        standing.points as figure
    from vl.v_group_standing as standing
    union all
    select
        'highest costs' as first_for,
        summary.club_id,
        summary.operating_costs as figure
    from vl.v_club_financial_year as summary
    where summary.financial_year = 2026
    union all
    select
        'best result' as first_for,
        summary.club_id,
        summary.operating_result as figure
    from vl.v_club_financial_year as summary
    where summary.financial_year = 2026
        and summary.missing_months = 0
    union all
    select
        'biggest crowd' as first_for,
        crowd.host_club_id as club_id,
        round(avg(crowd.turnstile_attendance), 0) as figure
    from vl.v_match_attendance as crowd
    where crowd.is_neutral = false
    group by crowd.host_club_id
),
ranked as (
    select
        measure.first_for,
        measure.club_id,
        measure.figure,
        rank() over (
            partition by measure.first_for
            order by measure.figure desc
        ) as measure_rank
    from measure
)
select
    ranked.first_for,
    club.club_name,
    ranked.figure
from ranked
inner join vl.club as club
    on club.club_id = ranked.club_id
where ranked.measure_rank = 1
order by
    ranked.first_for,
    club.club_name;

-- Step 4: do my totals agree with the view behind the finished report?
with income_total as (
    select
        income.owner_id as club_id,
        sum(income.amount) as recorded_income
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
        and income.movement_class <> 'distribution'
        and income.owner_id <> 1
    group by income.owner_id
),
cost_total as (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
)
select
    count(*) as clubs_in_view,
    count(*) filter (
        where income_total.recorded_income = summary.external_income + summary.transfer_income
    ) as same_income,
    count(*) filter (
        where cost_total.operating_costs = summary.operating_costs
    ) as same_costs,
    count(*) filter (
        where income_total.recorded_income - cost_total.operating_costs = summary.operating_result
    ) as same_result,
    count(*) filter (where summary.missing_months > 0) as incomplete_clubs
from vl.v_club_financial_year as summary
left join income_total
    on income_total.club_id = summary.club_id
left join cost_total
    on cost_total.club_id = summary.club_id
where summary.financial_year = 2026;

-- Answer: the same overview, with the money taken from the view behind the report
with venue as (
    select
        crowd.host_club_id as club_id,
        avg(crowd.turnstile_attendance) as average_crowd
    from vl.v_match_attendance as crowd
    where crowd.is_neutral = false
    group by crowd.host_club_id
),
overview as (
    select
        summary.club_name,
        concat(standing.group_position, standing.group_code) as group_place,
        standing.points,
        summary.external_income + summary.transfer_income as recorded_income,
        summary.operating_costs,
        case
            when summary.missing_months = 0 then summary.operating_result
        end as operating_result,
        summary.missing_months,
        venue.average_crowd
    from vl.v_club_financial_year as summary
    inner join vl.v_group_standing as standing
        on standing.club_id = summary.club_id
    inner join venue
        on venue.club_id = summary.club_id
    where summary.financial_year = 2026
),
ranked as (
    select
        overview.club_name,
        overview.group_place,
        overview.points,
        overview.recorded_income,
        overview.operating_costs,
        overview.operating_result,
        overview.missing_months,
        overview.average_crowd,
        rank() over (order by overview.points desc) as points_rank,
        rank() over (order by overview.operating_costs desc) as cost_rank,
        case
            when overview.operating_result is not null
                then rank() over (order by overview.operating_result desc nulls last)
        end as result_rank,
        rank() over (order by overview.average_crowd desc) as crowd_rank
    from overview
)
select
    ranked.club_name,
    ranked.group_place,
    ranked.points,
    ranked.points_rank,
    ranked.recorded_income,
    ranked.operating_costs,
    ranked.cost_rank,
    ranked.operating_result,
    ranked.result_rank,
    ranked.missing_months,
    round(ranked.average_crowd, 0) as average_home_crowd,
    ranked.crowd_rank,
    concat_ws(
        ', ',
        case when ranked.points_rank = 1 then 'most points' end,
        case when ranked.cost_rank = 1 then 'highest costs' end,
        case when ranked.result_rank = 1 then 'best result' end,
        case when ranked.crowd_rank = 1 then 'biggest crowd' end
    ) as first_for
from ranked
order by
    ranked.operating_result desc nulls last,
    ranked.club_name;
-- @end
