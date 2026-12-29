-- @day: 14
-- @title: Payroll detail and windows
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 14: Payroll detail and windows
--
-- Lesson: daily-challenges/day-14.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D14-Q01: Show payroll detail beside the club total
-- @kind: read
-- @order: club_id, period_id
-- =====================================================================

-- @standard
with payroll_by_month as (
    select
        contract.club_id,
        payroll.period_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
        and contract.club_id in (104, 304)
    group by
        contract.club_id,
        payroll.period_id
)
select
    club.club_id,
    club.club_name,
    payroll_by_month.period_id,
    payroll_by_month.player_payroll_cost,
    sum(payroll_by_month.player_payroll_cost) over (
        partition by payroll_by_month.club_id
    ) as club_year_total,
    round(
        100 * payroll_by_month.player_payroll_cost
        / sum(payroll_by_month.player_payroll_cost) over (
            partition by payroll_by_month.club_id
        ),
        1
    ) as pct_of_year
from payroll_by_month
inner join vl.club as club
    on club.club_id = payroll_by_month.club_id
order by
    club.club_id,
    payroll_by_month.period_id;
-- @end

-- @overkill
-- Step 1: how many payroll rows, contracts and months are behind each club?
select
    contract.club_id,
    count(*) as payroll_rows,
    count(distinct payroll.player_contract_id) as contracts_paid,
    count(distinct payroll.period_id) as months_covered
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
where payroll.period_id between 202601 and 202612
    and contract.club_id in (104, 304)
group by contract.club_id
order by contract.club_id;

-- Step 2: what does group by say each club total should be?
select
    contract.club_id,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as club_year_total
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
where payroll.period_id between 202601 and 202612
    and contract.club_id in (104, 304)
group by contract.club_id
order by contract.club_id;

-- Step 3: what happens if somebody adds up the repeated total?
with payroll_by_month as (
    select
        contract.club_id,
        payroll.period_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
        and contract.club_id in (104, 304)
    group by
        contract.club_id,
        payroll.period_id
),
month_with_total as (
    select
        payroll_by_month.club_id,
        payroll_by_month.player_payroll_cost,
        sum(payroll_by_month.player_payroll_cost) over (
            partition by payroll_by_month.club_id
        ) as club_year_total
    from payroll_by_month
)
select
    month_with_total.club_id,
    count(*) as month_rows,
    sum(month_with_total.player_payroll_cost) as months_added_up,
    sum(month_with_total.club_year_total) as wrong_total
from month_with_total
group by month_with_total.club_id
order by month_with_total.club_id;

-- Answer: the same rows, with the total made by group by and joined back
with payroll_by_month as (
    select
        contract.club_id,
        payroll.period_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
        and contract.club_id in (104, 304)
    group by
        contract.club_id,
        payroll.period_id
),
payroll_by_club as (
    select
        payroll_by_month.club_id,
        sum(payroll_by_month.player_payroll_cost) as club_year_total
    from payroll_by_month
    group by payroll_by_month.club_id
)
select
    club.club_id,
    club.club_name,
    payroll_by_month.period_id,
    payroll_by_month.player_payroll_cost,
    payroll_by_club.club_year_total,
    round(
        100 * payroll_by_month.player_payroll_cost
        / payroll_by_club.club_year_total,
        1
    ) as pct_of_year
from payroll_by_month
inner join payroll_by_club
    on payroll_by_club.club_id = payroll_by_month.club_id
inner join vl.club as club
    on club.club_id = payroll_by_month.club_id
order by
    club.club_id,
    payroll_by_month.period_id;
-- @end


-- =====================================================================
-- @exercise D14-Q02: Break down staff costs by month
-- @kind: read
-- @order: period_id
-- =====================================================================

-- @standard
select
    payroll.period_id,
    count(*) as contracts_paid,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and payroll.period_id between 202601 and 202612
group by payroll.period_id
order by payroll.period_id;
-- @end

-- @overkill
-- Step 1: which managers were paid in October, and for which days?
select
    contract.staff_contract_id,
    contract.role_code,
    contract.start_date,
    contract.end_date,
    payroll.base_pay,
    payroll.one_off_pay,
    payroll.employer_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and contract.role_code = 'manager'
    and payroll.period_id = 202610
order by contract.start_date;

-- Step 2: do the four parts reach the yearly total, and is employer cost 15% on every row?
select
    count(*) as payroll_rows,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost,
    count(*) filter (
        where payroll.employer_cost <> round(
            0.15 * (payroll.base_pay + payroll.bonus_pay + payroll.one_off_pay),
            2
        )
    ) as rows_not_at_15_pct
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and payroll.period_id between 202601 and 202612;

-- Step 3: how much of October came from the one-off payment and the employer cost on it?
select
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as october_cost,
    sum(round(1.15 * payroll.one_off_pay, 2)) as from_one_off,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) - sum(round(1.15 * payroll.one_off_pay, 2)) as everything_else
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
    and payroll.period_id = 202610;

-- Answer: the same months, starting from the calendar so that a gap would show
with staff_month as (
    select
        payroll.period_id,
        count(*) as contracts_paid,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where contract.employer_id = 304
    group by payroll.period_id
)
select
    calendar.period_id,
    staff_month.contracts_paid,
    staff_month.base_pay,
    staff_month.bonus_pay,
    staff_month.one_off_pay,
    staff_month.employer_cost,
    staff_month.base_pay + staff_month.bonus_pay
        + staff_month.one_off_pay
        + staff_month.employer_cost as staff_payroll_cost
from vl.reporting_period as calendar
left join staff_month
    on staff_month.period_id = calendar.period_id
where calendar.period_id between 202601 and 202612
order by calendar.period_id;
-- @end


-- =====================================================================
-- @exercise D14-Q03: Rank the best-paid players in each club
-- @kind: read
-- @order: club_id, salary_rank, player_id
-- =====================================================================

-- @standard
with ranked as (
    select
        club_id,
        club_name,
        rank() over (
            partition by club_id
            order by annual_base_salary desc
        ) as salary_rank,
        player_id,
        player_name,
        position_name,
        annual_base_salary,
        count(*) over (
            partition by
                club_id,
                annual_base_salary
        ) as players_on_salary
    from vl.v_player_contract
    where annual_base_salary is not null
        and (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        ) between start_date and end_date
)
select
    club_id,
    club_name,
    salary_rank,
    player_id,
    player_name,
    position_name,
    annual_base_salary,
    players_on_salary
from ranked
where salary_rank <= 2
order by
    club_id,
    salary_rank,
    player_id;
-- @end

-- @overkill
-- Step 1: who is in the comparison, and who cannot be ranked?
select
    count(*) as players_on_date,
    count(contract.annual_base_salary) as players_ranked,
    count(*) - count(contract.annual_base_salary) as salary_not_disclosed,
    count(distinct contract.club_id) as clubs
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date;

-- Step 2: what would the ranking say if the unknown salaries stayed in?
with ranked as (
    select
        contract.club_id,
        rank() over (
            partition by contract.club_id
            order by contract.annual_base_salary desc
        ) as salary_rank,
        contract.player_id,
        contract.player_name,
        contract.contract_type,
        contract.annual_base_salary
    from vl.v_player_contract as contract
    where contract.club_id in (207, 402)
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
)
select
    ranked.club_id,
    ranked.salary_rank,
    ranked.player_id,
    ranked.player_name,
    ranked.contract_type,
    ranked.annual_base_salary
from ranked
where ranked.salary_rank <= 2
order by
    ranked.club_id,
    ranked.salary_rank,
    ranked.player_id;

-- Step 3: at a club with a shared salary, how do three ways of numbering differ?
with numbered as (
    select
        contract.player_id,
        contract.player_name,
        contract.annual_base_salary,
        rank() over (
            order by contract.annual_base_salary desc
        ) as salary_rank,
        dense_rank() over (
            order by contract.annual_base_salary desc
        ) as salary_level,
        row_number() over (
            order by contract.annual_base_salary desc, contract.player_id
        ) as list_position
    from vl.v_player_contract as contract
    where contract.club_id = 104
        and contract.annual_base_salary is not null
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
)
select
    numbered.player_id,
    numbered.player_name,
    numbered.annual_base_salary,
    numbered.salary_rank,
    numbered.salary_level,
    numbered.list_position
from numbered
where numbered.list_position <= 5
order by numbered.list_position;

-- Step 4: does group by find the same highest salary at every club?
with ranked as (
    select
        contract.club_id,
        contract.annual_base_salary,
        rank() over (
            partition by contract.club_id
            order by contract.annual_base_salary desc
        ) as salary_rank
    from vl.v_player_contract as contract
    where contract.annual_base_salary is not null
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
),
highest as (
    select
        contract.club_id,
        max(contract.annual_base_salary) as highest_salary
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
    group by contract.club_id
)
select
    count(distinct ranked.club_id) as clubs_checked,
    count(*) filter (where ranked.salary_rank = 1) as players_ranked_first,
    count(*) filter (
        where ranked.salary_rank = 1
            and ranked.annual_base_salary <> highest.highest_salary
    ) as first_but_not_highest,
    count(*) filter (where ranked.salary_rank <= 2) as rows_in_answer
from ranked
inner join highest
    on highest.club_id = ranked.club_id;

-- Answer: the same ranks, found by counting better-paid colleagues
with squad as (
    select
        contract.club_id,
        contract.club_name,
        contract.player_id,
        contract.player_name,
        contract.position_name,
        contract.annual_base_salary
    from vl.v_player_contract as contract
    where contract.annual_base_salary is not null
        and (
            select calendar.as_of_date
            from vl.named_date as calendar
            where calendar.date_code = 'SETTLEMENT'
        ) between contract.start_date and contract.end_date
),
compared as (
    select
        squad.player_id,
        count(*) filter (
            where colleague.annual_base_salary > squad.annual_base_salary
        ) as better_paid,
        count(*) filter (
            where colleague.annual_base_salary = squad.annual_base_salary
        ) as players_on_salary
    from squad
    inner join squad as colleague
        on colleague.club_id = squad.club_id
    group by squad.player_id
)
select
    squad.club_id,
    squad.club_name,
    compared.better_paid + 1 as salary_rank,
    squad.player_id,
    squad.player_name,
    squad.position_name,
    squad.annual_base_salary,
    compared.players_on_salary
from squad
inner join compared
    on compared.player_id = squad.player_id
where compared.better_paid < 2
order by
    squad.club_id,
    salary_rank,
    squad.player_id;
-- @end


-- =====================================================================
-- @exercise D14-Q04: Compare salaries with the position average
-- @kind: read
-- @order: difference desc, player_id
-- =====================================================================

-- @standard
with compared as (
    select
        club_id,
        player_id,
        player_name,
        position_name,
        annual_base_salary,
        round(
            avg(annual_base_salary) over (partition by position_code),
            2
        ) as position_average,
        count(annual_base_salary) over (
            partition by position_code
        ) as salaries_in_average
    from vl.v_player_contract
    where (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    ) between start_date and end_date
)
select
    player_id,
    player_name,
    position_name,
    annual_base_salary,
    position_average,
    annual_base_salary - position_average as difference,
    salaries_in_average
from compared
where club_id = 104
order by
    difference desc,
    player_id;
-- @end

-- @overkill
-- Step 1: what does group by give for each position, and which salaries are missing?
select
    contract.position_code,
    contract.position_name,
    count(*) as players_on_date,
    count(contract.annual_base_salary) as salaries_in_average,
    round(avg(contract.annual_base_salary), 2) as position_average
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.position_code,
    contract.position_name
order by contract.position_code;

-- Step 2: how different is the average if only this club is compared?
select
    contract.position_code,
    count(*) filter (where contract.club_id = 104) as club_players,
    round(
        avg(contract.annual_base_salary) filter (where contract.club_id = 104),
        2
    ) as club_only_average,
    round(avg(contract.annual_base_salary), 2) as position_average
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by contract.position_code
order by contract.position_code;

-- Step 3: do the window and group by agree on every row, at every club?
with windowed as (
    select
        contract.position_code,
        round(
            avg(contract.annual_base_salary) over (
                partition by contract.position_code
            ),
            2
        ) as window_average
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
),
grouped as (
    select
        contract.position_code,
        round(avg(contract.annual_base_salary), 2) as group_average
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
    group by contract.position_code
)
select
    count(*) as rows_compared,
    count(distinct windowed.position_code) as positions,
    count(*) filter (
        where windowed.window_average <> grouped.group_average
    ) as rows_that_differ
from windowed
inner join grouped
    on grouped.position_code = windowed.position_code;

-- Answer: the same comparison, with the averages in their own step
with squad_on_date as (
    select
        contract.club_id,
        contract.player_id,
        contract.player_name,
        contract.position_code,
        contract.position_name,
        contract.annual_base_salary
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
),
position_salary as (
    select
        squad_on_date.position_code,
        round(avg(squad_on_date.annual_base_salary), 2) as position_average,
        count(squad_on_date.annual_base_salary) as salaries_in_average
    from squad_on_date
    group by squad_on_date.position_code
)
select
    squad_on_date.player_id,
    squad_on_date.player_name,
    squad_on_date.position_name,
    squad_on_date.annual_base_salary,
    position_salary.position_average,
    squad_on_date.annual_base_salary
        - position_salary.position_average as difference,
    position_salary.salaries_in_average
from squad_on_date
inner join position_salary
    on position_salary.position_code = squad_on_date.position_code
where squad_on_date.club_id = 104
order by
    difference desc,
    squad_on_date.player_id;
-- @end


-- =====================================================================
-- @exercise D14-Q05: Track employment costs against income
-- @kind: read
-- @order: club_id, period_id
-- =====================================================================

-- @standard
with payroll_line as (
    select
        contract.club_id,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    union all
    select
        contract.employer_id as club_id,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
),
employment as (
    select
        club_id,
        period_id,
        sum(line_cost) as employment_cost
    from payroll_line
    group by
        club_id,
        period_id
),
revenue as (
    select
        owner_id,
        period_id,
        sum(amount) as external_income
    from vl.v_income_recognised
    where movement_class = 'external'
    group by
        owner_id,
        period_id
)
select
    club.club_id,
    club.club_name,
    calendar.period_id,
    employment.employment_cost,
    round(
        100 * employment.employment_cost
        / avg(employment.employment_cost) over (partition by club.club_id),
        1
    ) as pct_of_average_month,
    coalesce(revenue.external_income, 0.00) as external_income,
    case
        when monthly.return_status <> 'missing' then round(
            100 * employment.employment_cost
            / nullif(revenue.external_income, 0),
            1
        )
    end as cost_pct_of_income,
    case
        when monthly.return_status = 'missing' then 'Income incomplete'
        when coalesce(revenue.external_income, 0) = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from vl.club as club
cross join vl.reporting_period as calendar
inner join vl.club_return as monthly
    on monthly.club_id = club.club_id
    and monthly.period_id = calendar.period_id
left join employment
    on employment.club_id = club.club_id
    and employment.period_id = calendar.period_id
left join revenue
    on revenue.owner_id = club.club_id
    and revenue.period_id = calendar.period_id
where club.club_id in (304, 307, 408)
    and calendar.period_id between 202601 and 202612
order by
    club.club_id,
    calendar.period_id;
-- @end

-- @overkill
-- Step 1: for each club, how many months does each source cover?
select
    club.club_id,
    (
        select count(*)
        from vl.reporting_period as calendar
        where calendar.period_id between 202601 and 202612
    ) as months_in_calendar,
    (
        select count(distinct cost.period_id)
        from vl.v_expense_recognised as cost
        where cost.owner_id = club.club_id
            and cost.category_code in ('player_wages', 'staff_wages')
            and cost.period_id between 202601 and 202612
    ) as months_with_payroll,
    (
        select count(distinct income.period_id)
        from vl.v_income_recognised as income
        where income.owner_id = club.club_id
            and income.movement_class = 'external'
            and income.period_id between 202601 and 202612
    ) as months_with_income,
    (
        select count(*)
        from vl.club_return as monthly
        where monthly.club_id = club.club_id
            and monthly.return_status = 'missing'
            and monthly.period_id between 202601 and 202612
    ) as missing_returns
from vl.club as club
where club.club_id in (304, 307, 408)
order by club.club_id;

-- Step 2: what does group by say the year and the average month should be?
select
    cost.owner_id as club_id,
    sum(cost.amount) as employment_cost_for_year,
    round(sum(cost.amount) / count(distinct cost.period_id), 2) as average_month
from vl.v_expense_recognised as cost
where cost.owner_id in (304, 307, 408)
    and cost.category_code in ('player_wages', 'staff_wages')
    and cost.period_id between 202601 and 202612
group by cost.owner_id
order by cost.owner_id;

-- Step 3: which months have no ratio, and what do we know about them?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    monthly.submitted_on,
    (
        select coalesce(sum(income.amount), 0.00)
        from vl.v_income_recognised as income
        where income.owner_id = monthly.club_id
            and income.period_id = monthly.period_id
            and income.movement_class = 'external'
    ) as income_recorded
from vl.club_return as monthly
where monthly.club_id in (304, 307, 408)
    and monthly.period_id between 202601 and 202612
    and monthly.return_status <> 'submitted'
order by
    monthly.club_id,
    monthly.period_id;

-- Step 4: what changed at Partenopei FC between September and November?
select
    cost.period_id,
    sum(cost.amount) filter (
        where cost.category_code = 'player_wages'
    ) as player_payroll_cost,
    sum(cost.amount) filter (
        where cost.category_code = 'staff_wages'
    ) as staff_payroll_cost,
    sum(cost.amount) as employment_cost
from vl.v_expense_recognised as cost
where cost.owner_id = 304
    and cost.category_code in ('player_wages', 'staff_wages')
    and cost.period_id between 202609 and 202611
group by cost.period_id
order by cost.period_id;

-- Answer: the same months, from the cost view, with the average joined back
with cost_by_month as (
    select
        cost.owner_id,
        cost.period_id,
        sum(cost.amount) as employment_cost
    from vl.v_expense_recognised as cost
    where cost.category_code in ('player_wages', 'staff_wages')
        and cost.period_id between 202601 and 202612
    group by
        cost.owner_id,
        cost.period_id
),
cost_by_club as (
    select
        cost_by_month.owner_id,
        avg(cost_by_month.employment_cost) as average_month
    from cost_by_month
    group by cost_by_month.owner_id
),
income_by_month as (
    select
        income.owner_id,
        income.period_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.movement_class = 'external'
        and income.period_id between 202601 and 202612
    group by
        income.owner_id,
        income.period_id
),
ratio_input as (
    select
        monthly.club_id,
        monthly.period_id,
        monthly.return_status,
        cost_by_month.employment_cost,
        cost_by_club.average_month,
        coalesce(income_by_month.external_income, 0.00) as external_income
    from vl.club_return as monthly
    left join cost_by_month
        on cost_by_month.owner_id = monthly.club_id
        and cost_by_month.period_id = monthly.period_id
    left join cost_by_club
        on cost_by_club.owner_id = monthly.club_id
    left join income_by_month
        on income_by_month.owner_id = monthly.club_id
        and income_by_month.period_id = monthly.period_id
    where monthly.club_id in (304, 307, 408)
        and monthly.period_id between 202601 and 202612
)
select
    club.club_id,
    club.club_name,
    ratio_input.period_id,
    ratio_input.employment_cost,
    round(
        100 * ratio_input.employment_cost / ratio_input.average_month,
        1
    ) as pct_of_average_month,
    ratio_input.external_income,
    case
        when ratio_input.return_status = 'missing' then null
        when ratio_input.external_income = 0 then null
        else round(
            100 * ratio_input.employment_cost / ratio_input.external_income,
            1
        )
    end as cost_pct_of_income,
    case
        when ratio_input.return_status = 'missing' then 'Income incomplete'
        when ratio_input.external_income = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from ratio_input
inner join vl.club as club
    on club.club_id = ratio_input.club_id
order by
    club.club_id,
    ratio_input.period_id;
-- @end
