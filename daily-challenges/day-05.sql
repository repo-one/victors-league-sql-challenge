-- @day: 05
-- @title: Build the first financial snapshot
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 05: Build the first financial snapshot
--
-- Lesson: daily-challenges/day-05.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D05-Q01: Total recognised revenue by club
-- @kind: read
-- @order: recognised_income desc, club_id
-- =====================================================================

-- @standard
select
    income.owner_id as club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = income.owner_id
    ) as club_name,
    sum(income.amount) as recognised_income
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612
    and income.movement_class = 'external'
    and income.owner_id <> 1
group by income.owner_id
order by recognised_income desc, club_id;
-- @end

-- @overkill
-- Step 1: what kinds of income do the clubs have in 2026?
select
    income.movement_class,
    count(distinct income.owner_id) as clubs,
    count(*) as income_rows,
    sum(income.amount) as total_amount
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612
    and income.owner_id <> 1
group by income.movement_class
order by income.movement_class;

-- Step 2: what is inside one club's income?
select
    income.movement_class,
    income.category_code,
    count(*) as income_rows,
    sum(income.amount) as total_amount
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612
    and income.owner_id = 106
group by
    income.movement_class,
    income.category_code
order by
    income.movement_class,
    income.category_code;

-- Answer: the same totals, starting from the list of clubs
select
    club.club_id,
    club.club_name,
    (
        select sum(income.amount)
        from vl.v_income_recognised as income
        where income.owner_id = club.club_id
            and income.period_id between 202601 and 202612
            and income.movement_class = 'external'
    ) as recognised_income
from vl.club as club
order by recognised_income desc, club.club_id;
-- @end


-- =====================================================================
-- @exercise D05-Q02: Total operating costs by club
-- @kind: read
-- @order: operating_costs desc, club_id
-- =====================================================================

-- @standard
select
    cost.owner_id as club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = cost.owner_id
    ) as club_name,
    min(cost.period_id) as first_month,
    max(cost.period_id) as last_month,
    sum(cost.amount) as operating_costs
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by cost.owner_id
order by operating_costs desc, club_id;
-- @end

-- @overkill
-- Step 1: which costs are in scope, and where does each one come from?
select
    cost.source_table,
    cost.category_code,
    count(distinct cost.owner_id) as clubs,
    sum(cost.amount) as total_amount
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by
    cost.source_table,
    cost.category_code
order by total_amount desc, cost.category_code;

-- Step 2: does any cost appear more than once?
select
    cost.source_table,
    count(*) as cost_rows,
    count(distinct cost.source_key) as different_keys
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by cost.source_table
order by cost.source_table;

-- Answer: the same totals, added up by category first and then by club
select
    category_total.club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = category_total.club_id
    ) as club_name,
    min(category_total.first_month) as first_month,
    max(category_total.last_month) as last_month,
    sum(category_total.category_cost) as operating_costs
from (
    select
        cost.owner_id as club_id,
        cost.category_code,
        min(cost.period_id) as first_month,
        max(cost.period_id) as last_month,
        sum(cost.amount) as category_cost
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by
        cost.owner_id,
        cost.category_code
) as category_total
group by category_total.club_id
order by operating_costs desc, club_id;
-- @end


-- =====================================================================
-- @exercise D05-Q03: Average player salary by club
-- @kind: read
-- @order: unrounded average desc, club_name
-- =====================================================================

-- @standard
select
    contract.club_name,
    count(*) as players,
    count(contract.annual_base_salary) as salaries_known,
    round(avg(contract.annual_base_salary), 0) as average_salary
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by contract.club_name
order by avg(contract.annual_base_salary) desc, contract.club_name;
-- @end

-- @overkill
-- Step 1: is one contract one player on this date, and how many salaries are missing?
select
    count(*) as contracts,
    count(distinct contract.player_id) as different_players,
    count(contract.annual_base_salary) as salaries_known,
    count(*) - count(contract.annual_base_salary) as salaries_missing
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date;

-- Step 2: whose salary is missing, and why?
select
    contract.club_id,
    contract.club_name,
    contract.player_name,
    contract.contract_type,
    contract.annual_base_salary
from vl.v_player_contract as contract
where contract.annual_base_salary is null
    and (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
order by contract.club_id, contract.player_id;

-- Step 3: for those two clubs, what if I divided by every player?
select
    contract.club_name,
    round(avg(contract.annual_base_salary), 0) as average_of_known,
    round(sum(contract.annual_base_salary) / count(*), 0) as average_over_everyone
from vl.v_player_contract as contract
where contract.club_id in (207, 402)
    and (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
group by contract.club_name
order by contract.club_name;

-- Answer: the same list, with the denominator written out
select
    contract.club_name,
    count(*) as players,
    count(contract.annual_base_salary) as salaries_known,
    round(
        sum(contract.annual_base_salary) / count(contract.annual_base_salary), 0
    ) as average_salary
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.club_id,
    contract.club_name
order by
    sum(contract.annual_base_salary) / count(contract.annual_base_salary) desc,
    contract.club_name;
-- @end


-- =====================================================================
-- @exercise D05-Q04: Find the clubs with high total costs
-- @kind: read
-- @order: operating_costs desc, club_id
-- =====================================================================

-- @standard
select
    cost.owner_id as club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = cost.owner_id
    ) as club_name,
    sum(cost.amount) as operating_costs
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
group by cost.owner_id
having sum(cost.amount) > 100000000
order by operating_costs desc, club_id;
-- @end

-- @overkill
-- Step 1: is any single cost above the limit?
select
    count(*) as cost_rows,
    max(cost.amount) as largest_single_cost,
    count(*) filter (where cost.amount > 100000000) as rows_above_limit
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1;

-- Step 2: what happens if I drop the smaller costs before adding up?
select
    cost.owner_id as club_id,
    sum(cost.amount) as costs_from_large_rows
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
    and cost.movement_class <> 'distribution'
    and cost.owner_id <> 1
    and cost.amount > 250000
group by cost.owner_id
having sum(cost.amount) > 100000000
order by costs_from_large_rows desc, club_id;

-- Answer: the same clubs, with the totals finished before the filter
select
    club_total.club_id,
    (
        select club.club_name
        from vl.club as club
        where club.club_id = club_total.club_id
    ) as club_name,
    club_total.operating_costs
from (
    select
        cost.owner_id as club_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
        and cost.movement_class <> 'distribution'
        and cost.owner_id <> 1
    group by cost.owner_id
) as club_total
where club_total.operating_costs > 100000000
order by club_total.operating_costs desc, club_total.club_id;
-- @end


-- =====================================================================
-- @exercise D05-Q05: Build the first financial snapshot
-- @kind: read
-- @order: club_name
-- =====================================================================

-- @standard
select
    summary.club_name,
    (
        select directory.home_stadium
        from vl.v_club_directory as directory
        where directory.club_id = summary.club_id
    ) as home_stadium,
    (
        select round(avg(crowd.turnstile_attendance), 0)
        from vl.v_match_attendance as crowd
        where crowd.host_club_id = summary.club_id
    ) as average_home_attendance,
    summary.external_income + summary.transfer_income as recorded_income,
    summary.operating_costs,
    case
        when summary.missing_months = 0 then summary.operating_result
    end as operating_result,
    case
        when summary.missing_months > 0
            or summary.operating_result is null then 'Incomplete'
        when summary.operating_result > 0 then 'Profit'
        when summary.operating_result < 0 then 'Loss'
        else 'Break-even'
    end as financial_label
from vl.v_club_financial_year as summary
where summary.financial_year = 2026
order by summary.club_name;
-- @end

-- @overkill
-- Step 1: which monthly returns were not a normal submission?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status
from vl.club_return as monthly
where monthly.period_id between 202601 and 202612
    and monthly.return_status <> 'submitted'
order by monthly.club_id, monthly.period_id;

-- Step 2: how many clubs should get each label?
select
    count(*) as clubs,
    count(*) filter (where summary.missing_months > 0) as incomplete,
    count(*) filter (
        where summary.missing_months = 0
            and summary.operating_result > 0
    ) as in_profit,
    count(*) filter (
        where summary.missing_months = 0
            and summary.operating_result < 0
    ) as in_loss
from vl.v_club_financial_year as summary
where summary.financial_year = 2026;

-- Answer: the same snapshot, built from the detail for each club
select
    snapshot.club_name,
    snapshot.home_stadium,
    snapshot.average_home_attendance,
    snapshot.recorded_income,
    snapshot.operating_costs,
    case
        when snapshot.missing_months = 0
            then snapshot.recorded_income - snapshot.operating_costs
    end as operating_result,
    case
        when snapshot.missing_months > 0
            or snapshot.recorded_income is null
            or snapshot.operating_costs is null then 'Incomplete'
        when snapshot.recorded_income > snapshot.operating_costs then 'Profit'
        when snapshot.recorded_income < snapshot.operating_costs then 'Loss'
        else 'Break-even'
    end as financial_label
from (
    select
        club.club_name,
        (
            select venue.stadium_name
            from vl.stadium as venue
            where venue.stadium_id = club.home_stadium_id
        ) as home_stadium,
        (
            select round(avg(crowd.turnstile_attendance), 0)
            from vl.v_match_attendance as crowd
            where crowd.host_club_id = club.club_id
        ) as average_home_attendance,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            where income.owner_id = club.club_id
                and income.period_id between 202601 and 202612
                and income.movement_class <> 'distribution'
        ) as recorded_income,
        (
            select sum(cost.amount)
            from vl.v_expense_recognised as cost
            where cost.owner_id = club.club_id
                and cost.period_id between 202601 and 202612
                and cost.movement_class <> 'distribution'
        ) as operating_costs,
        (
            select count(*)
            from vl.club_return as monthly
            where monthly.club_id = club.club_id
                and monthly.period_id between 202601 and 202612
                and monthly.return_status = 'missing'
        ) as missing_months
    from vl.club as club
) as snapshot
order by snapshot.club_name;
-- @end
