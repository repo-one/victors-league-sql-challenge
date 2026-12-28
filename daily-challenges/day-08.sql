-- @day: 08
-- @title: Payroll and operating costs
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 08: Payroll and operating costs
--
-- Lesson: daily-challenges/day-08.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D08-Q01: Calculate annual player payroll
-- @kind: read
-- @order: player_payroll_cost desc, club_id
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
-- @end

-- @overkill
-- Step 1: what is one row, and which months are in the table?
select
    count(*) as payroll_rows,
    count(distinct payroll.player_contract_id) as contracts_paid,
    count(distinct payroll.period_id) as months_covered,
    min(payroll.period_id) as first_month,
    max(payroll.period_id) as last_month
from vl.player_payroll as payroll;

-- Step 2: which player contracts have no payroll at all?
select
    contract.player_contract_id,
    contract.club_id,
    contract.contract_type,
    contract.annual_base_salary
from vl.player_contract as contract
left join vl.player_payroll as payroll
    on payroll.player_contract_id = contract.player_contract_id
where payroll.player_contract_id is null
order by contract.player_contract_id;

-- Step 3: do the two joins change the rows or the money?
select
    (
        select count(*)
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as rows_before_joins,
    count(*) as rows_after_joins,
    (
        select sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        )
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as cost_before_joins,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as cost_after_joins
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612;

-- Step 4: how far is the salary on the contracts from the pay of the year?
select
    (
        select sum(contract.annual_base_salary)
        from vl.player_contract as contract
    ) as salaries_on_contracts,
    (
        select sum(payroll.base_pay)
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as base_pay_for_year;

-- Answer: the same totals, added up by contract first and then by club
with player_by_contract as (
    select
        payroll.player_contract_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
    group by payroll.player_contract_id
)
select
    club.club_id,
    club.club_name,
    sum(player_by_contract.base_pay) as base_pay,
    sum(player_by_contract.bonus_pay) as bonus_pay,
    sum(player_by_contract.one_off_pay) as one_off_pay,
    sum(player_by_contract.employer_cost) as employer_cost,
    sum(player_by_contract.base_pay)
        + sum(player_by_contract.bonus_pay)
        + sum(player_by_contract.one_off_pay)
        + sum(player_by_contract.employer_cost) as player_payroll_cost
from player_by_contract
inner join vl.player_contract as contract
    on contract.player_contract_id = player_by_contract.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
group by
    club.club_id,
    club.club_name
order by
    player_payroll_cost desc,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D08-Q02: Calculate annual staff payroll
-- @kind: read
-- @order: staff_payroll_cost desc, club_id
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) filter (where contract.role_code = 'manager') as of_which_manager
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
inner join vl.club as club
    on club.club_id = contract.employer_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by staff_payroll_cost desc, club.club_id;
-- @end

-- @overkill
-- Step 1: how many payroll rows survive each join?
select
    (
        select count(*)
        from vl.staff_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as payroll_rows,
    (
        select count(*)
        from vl.staff_payroll as payroll
        inner join vl.staff_contract as contract
            on contract.staff_contract_id = payroll.staff_contract_id
        where payroll.period_id between 202601 and 202612
    ) as rows_after_contract,
    (
        select count(*)
        from vl.staff_payroll as payroll
        inner join vl.staff_contract as contract
            on contract.staff_contract_id = payroll.staff_contract_id
        inner join vl.club as club
            on club.club_id = contract.employer_id
        where payroll.period_id between 202601 and 202612
    ) as rows_after_club;

-- Step 2: whose rows did the last join remove?
select
    employer.entity_type,
    count(distinct employer.entity_id) as employers,
    count(*) as payroll_rows,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
inner join vl.entity as employer
    on employer.entity_id = contract.employer_id
where payroll.period_id between 202601 and 202612
group by employer.entity_type
order by employer.entity_type;

-- Step 3: which roles are in the clubs' staff payroll, and is manager one?
select
    contract.role_code,
    count(distinct contract.employer_id) as clubs,
    count(distinct contract.staff_contract_id) as contracts,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
inner join vl.club as club
    on club.club_id = contract.employer_id
where payroll.period_id between 202601 and 202612
group by contract.role_code
order by staff_payroll_cost desc, contract.role_code;

-- Step 4: who was paid in 2026 but had left by the end of the year?
select
    contract.staff_contract_id,
    contract.employer_id,
    contract.role_code,
    contract.end_date,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where payroll.period_id between 202601 and 202612
  and contract.end_date is not null
group by
    contract.staff_contract_id,
    contract.employer_id,
    contract.role_code,
    contract.end_date
order by contract.staff_contract_id;

-- Answer: the same totals, added up by club and role first
with staff_by_role as (
    select
        contract.employer_id,
        contract.role_code,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as role_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by
        contract.employer_id,
        contract.role_code
)
select
    club.club_id,
    club.club_name,
    sum(staff_by_role.base_pay) as base_pay,
    sum(staff_by_role.bonus_pay) as bonus_pay,
    sum(staff_by_role.one_off_pay) as one_off_pay,
    sum(staff_by_role.employer_cost) as employer_cost,
    sum(staff_by_role.role_cost) as staff_payroll_cost,
    sum(staff_by_role.role_cost)
        filter (where staff_by_role.role_code = 'manager') as of_which_manager
from staff_by_role
inner join vl.club as club
    on club.club_id = staff_by_role.employer_id
group by
    club.club_id,
    club.club_name
order by
    staff_payroll_cost desc,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D08-Q03: Compare player and staff costs
-- @kind: read
-- @order: staff_share_pct desc, club_id
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    player_total.player_payroll_cost,
    staff_total.staff_payroll_cost,
    round(
        100 * staff_total.staff_payroll_cost
        / (player_total.player_payroll_cost + staff_total.staff_payroll_cost),
        1
    ) as staff_share_pct
from vl.club as club
inner join (
    select
        contract.club_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
) as player_total
    on player_total.club_id = club.club_id
inner join (
    select
        contract.employer_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as staff_payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
) as staff_total
    on staff_total.employer_id = club.club_id
order by staff_share_pct desc, club.club_id;
-- @end

-- @overkill
-- Step 1: for one club, how many payroll rows does each source hold?
select
    'player' as payroll_source,
    count(*) as payroll_rows,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
where contract.club_id = 304
  and payroll.period_id between 202601 and 202612
union all
select
    'staff' as payroll_source,
    count(*) as payroll_rows,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
  and payroll.period_id between 202601 and 202612
order by payroll_source;

-- Step 2: what happens if I join both raw sets to that club at once?
select
    count(*) as rows_after_raw_join,
    count(distinct player_pay.player_payroll_id) as different_player_rows,
    count(distinct staff_pay.staff_payroll_id) as different_staff_rows,
    sum(
        player_pay.base_pay + player_pay.bonus_pay
        + player_pay.one_off_pay + player_pay.employer_cost
    ) as inflated_player_cost,
    sum(
        staff_pay.base_pay + staff_pay.bonus_pay
        + staff_pay.one_off_pay + staff_pay.employer_cost
    ) as inflated_staff_cost
from vl.club as club
inner join vl.player_contract as player_deal
    on player_deal.club_id = club.club_id
inner join vl.player_payroll as player_pay
    on player_pay.player_contract_id = player_deal.player_contract_id
inner join vl.staff_contract as staff_deal
    on staff_deal.employer_id = club.club_id
inner join vl.staff_payroll as staff_pay
    on staff_pay.staff_contract_id = staff_deal.staff_contract_id
where club.club_id = 304
  and player_pay.period_id between 202601 and 202612
  and staff_pay.period_id between 202601 and 202612;

-- Step 3: how many rows does the join have if each side is added up first?
with player_by_club as (
    select
        contract.club_id,
        count(*) as payroll_rows
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        count(*) as payroll_rows
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
)
select
    (select count(*) from player_by_club) as player_side_rows,
    (select count(*) from staff_by_club) as staff_side_rows,
    count(*) as rows_after_join,
    sum(player_by_club.payroll_rows) as player_payroll_rows,
    sum(staff_by_club.payroll_rows) as staff_payroll_rows
from player_by_club
inner join staff_by_club
    on staff_by_club.employer_id = player_by_club.club_id;

-- Answer: the same comparison, with both sources stacked instead of joined
with payroll_line as (
    select
        contract.club_id,
        'player' as payroll_source,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    union all
    select
        contract.employer_id as club_id,
        'staff' as payroll_source,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
)
select
    club.club_id,
    club.club_name,
    sum(payroll_line.line_cost)
        filter (where payroll_line.payroll_source = 'player') as player_payroll_cost,
    sum(payroll_line.line_cost)
        filter (where payroll_line.payroll_source = 'staff') as staff_payroll_cost,
    round(
        100 * sum(payroll_line.line_cost)
            filter (where payroll_line.payroll_source = 'staff')
        / sum(payroll_line.line_cost),
        1
    ) as staff_share_pct
from payroll_line
inner join vl.club as club
    on club.club_id = payroll_line.club_id
group by
    club.club_id,
    club.club_name
order by
    staff_share_pct desc,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D08-Q04: Find the highest employment costs
-- @kind: read
-- @order: total_employment_cost desc, club_id
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    player_total.payroll_cost as player_payroll_cost,
    staff_total.payroll_cost as staff_payroll_cost,
    player_total.base_pay + staff_total.base_pay as base_pay,
    player_total.bonus_pay + staff_total.bonus_pay as bonus_pay,
    player_total.one_off_pay + staff_total.one_off_pay as one_off_pay,
    player_total.employer_cost + staff_total.employer_cost as employer_cost,
    player_total.payroll_cost + staff_total.payroll_cost as total_employment_cost
from vl.club as club
inner join (
    select
        contract.club_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
) as player_total
    on player_total.club_id = club.club_id
inner join (
    select
        contract.employer_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
) as staff_total
    on staff_total.employer_id = club.club_id
order by total_employment_cost desc, club.club_id
limit 5;
-- @end

-- @overkill
-- Step 1: do the two ways of adding up agree for all the clubs?
with player_by_club as (
    select
        contract.club_id,
        sum(payroll.base_pay + payroll.bonus_pay + payroll.one_off_pay) as gross_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        sum(payroll.base_pay + payroll.bonus_pay + payroll.one_off_pay) as gross_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
)
select
    count(*) as clubs_checked,
    count(*) filter (
        where player_by_club.payroll_cost + staff_by_club.payroll_cost
            <> player_by_club.gross_pay + staff_by_club.gross_pay
                + player_by_club.employer_cost + staff_by_club.employer_cost
    ) as clubs_that_disagree
from player_by_club
inner join staff_by_club
    on staff_by_club.employer_id = player_by_club.club_id;

-- Step 2: which clubs sit on either side of the cut at five?
select
    cost.owner_id as club_id,
    sum(cost.amount) as total_employment_cost
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
  and cost.category_code in ('player_wages', 'staff_wages')
  and cost.owner_id <> 1
group by cost.owner_id
order by
    total_employment_cost desc,
    club_id
limit 6;

-- Answer: the same five clubs, with the total built from the pay components
with player_by_club as (
    select
        contract.club_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
),
employment_by_club as (
    select
        player_by_club.club_id,
        player_by_club.base_pay + player_by_club.bonus_pay
            + player_by_club.one_off_pay
            + player_by_club.employer_cost as player_payroll_cost,
        staff_by_club.base_pay + staff_by_club.bonus_pay
            + staff_by_club.one_off_pay
            + staff_by_club.employer_cost as staff_payroll_cost,
        player_by_club.base_pay + staff_by_club.base_pay as base_pay,
        player_by_club.bonus_pay + staff_by_club.bonus_pay as bonus_pay,
        player_by_club.one_off_pay + staff_by_club.one_off_pay as one_off_pay,
        player_by_club.employer_cost + staff_by_club.employer_cost as employer_cost
    from player_by_club
    inner join staff_by_club
        on staff_by_club.employer_id = player_by_club.club_id
)
select
    club.club_id,
    club.club_name,
    employment_by_club.player_payroll_cost,
    employment_by_club.staff_payroll_cost,
    employment_by_club.base_pay,
    employment_by_club.bonus_pay,
    employment_by_club.one_off_pay,
    employment_by_club.employer_cost,
    employment_by_club.base_pay + employment_by_club.bonus_pay
        + employment_by_club.one_off_pay
        + employment_by_club.employer_cost as total_employment_cost
from employment_by_club
inner join vl.club as club
    on club.club_id = employment_by_club.club_id
order by
    total_employment_cost desc,
    club.club_id
limit 5;
-- @end


-- =====================================================================
-- @exercise D08-Q05: Measure payroll against revenue
-- @kind: read
-- @order: payroll_pct_of_income desc nulls last, club_id
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    employment.total_employment_cost,
    coalesce(revenue.external_income, 0.00) as external_income,
    case
        when gap.club_id is null then round(
            100 * employment.total_employment_cost
            / nullif(revenue.external_income, 0),
            1
        )
    end as payroll_pct_of_income,
    case
        when gap.club_id is not null then 'Income incomplete'
        when coalesce(revenue.external_income, 0) = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from vl.club as club
inner join (
    select
        cost.owner_id,
        sum(cost.amount) as total_employment_cost
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
      and cost.category_code in ('player_wages', 'staff_wages')
    group by cost.owner_id
) as employment
    on employment.owner_id = club.club_id
left join (
    select
        income.owner_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
      and income.movement_class = 'external'
    group by income.owner_id
) as revenue
    on revenue.owner_id = club.club_id
left join (
    select
        monthly.club_id,
        count(*) as missing_months
    from vl.club_return as monthly
    where monthly.period_id between 202601 and 202612
      and monthly.return_status = 'missing'
    group by monthly.club_id
) as gap
    on gap.club_id = club.club_id
order by payroll_pct_of_income desc nulls last, club.club_id;
-- @end

-- @overkill
-- Step 1: does the cost view hold the same club payroll as the two tables?
select
    (
        select sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        )
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as player_table_cost,
    (
        select sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        )
        from vl.staff_payroll as payroll
        inner join vl.staff_contract as contract
            on contract.staff_contract_id = payroll.staff_contract_id
        where payroll.period_id between 202601 and 202612
          and contract.employer_id <> 1
    ) as staff_table_cost,
    (
        select sum(cost.amount)
        from vl.v_expense_recognised as cost
        where cost.period_id between 202601 and 202612
          and cost.category_code in ('player_wages', 'staff_wages')
          and cost.owner_id <> 1
    ) as view_cost;

-- Step 2: how many clubs does each source cover before I join them?
select
    (
        select count(*)
        from vl.club as club
    ) as clubs,
    (
        select count(distinct income.owner_id)
        from vl.v_income_recognised as income
        where income.period_id between 202601 and 202612
          and income.movement_class = 'external'
          and income.owner_id <> 1
    ) as clubs_with_income,
    (
        select count(distinct monthly.club_id)
        from vl.club_return as monthly
        where monthly.period_id between 202601 and 202612
          and monthly.return_status = 'missing'
    ) as clubs_with_missing_return;

-- Step 3: what does the same rule say about single months at two clubs?
with cost_by_month as (
    select
        cost.owner_id,
        cost.period_id,
        sum(cost.amount) as employment_cost
    from vl.v_expense_recognised as cost
    where cost.category_code in ('player_wages', 'staff_wages')
    group by
        cost.owner_id,
        cost.period_id
),
income_by_month as (
    select
        income.owner_id,
        income.period_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.movement_class = 'external'
    group by
        income.owner_id,
        income.period_id
)
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    cost_by_month.employment_cost,
    coalesce(income_by_month.external_income, 0.00) as external_income,
    case
        when monthly.return_status <> 'missing' then round(
            100 * cost_by_month.employment_cost
            / nullif(income_by_month.external_income, 0),
            1
        )
    end as payroll_pct_of_income,
    case
        when monthly.return_status = 'missing' then 'Income incomplete'
        when coalesce(income_by_month.external_income, 0) = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from vl.club_return as monthly
inner join cost_by_month
    on cost_by_month.owner_id = monthly.club_id
    and cost_by_month.period_id = monthly.period_id
left join income_by_month
    on income_by_month.owner_id = monthly.club_id
    and income_by_month.period_id = monthly.period_id
where monthly.club_id in (307, 408)
  and monthly.period_id between 202606 and 202608
order by
    monthly.club_id,
    monthly.period_id;

-- Answer: the same ratios, built from the payroll tables, one grain at a time
with player_by_club as (
    select
        contract.club_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
),
income_by_club as (
    select
        income.owner_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
      and income.movement_class = 'external'
    group by income.owner_id
),
return_by_club as (
    select
        monthly.club_id,
        count(*) filter (where monthly.return_status = 'missing') as missing_months
    from vl.club_return as monthly
    where monthly.period_id between 202601 and 202612
    group by monthly.club_id
),
ratio_input as (
    select
        club.club_id,
        club.club_name,
        player_by_club.payroll_cost + staff_by_club.payroll_cost as total_employment_cost,
        coalesce(income_by_club.external_income, 0.00) as external_income,
        return_by_club.missing_months
    from vl.club as club
    inner join player_by_club
        on player_by_club.club_id = club.club_id
    inner join staff_by_club
        on staff_by_club.employer_id = club.club_id
    inner join return_by_club
        on return_by_club.club_id = club.club_id
    left join income_by_club
        on income_by_club.owner_id = club.club_id
)
select
    ratio_input.club_id,
    ratio_input.club_name,
    ratio_input.total_employment_cost,
    ratio_input.external_income,
    case
        when ratio_input.missing_months > 0 then null
        when ratio_input.external_income = 0 then null
        else round(
            100 * ratio_input.total_employment_cost / ratio_input.external_income,
            1
        )
    end as payroll_pct_of_income,
    case
        when ratio_input.missing_months > 0 then 'Income incomplete'
        when ratio_input.external_income = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from ratio_input
order by
    payroll_pct_of_income desc nulls last,
    ratio_input.club_id;
-- @end
