-- @day: 15
-- @title: Consolidated reporting
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 15: Consolidated reporting
--
-- Lesson: daily-challenges/day-15.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D15-Q01: Combine the income streams
-- @kind: read
-- @order: total_income desc, category_code
-- =====================================================================

-- @standard
with revenue_ledger as (
    select
        'commercial_contract' as source_table,
        owner_id,
        category_code,
        period_id,
        amount
    from vl.v_contract_recognition
    where period_status = 'closed'
    union all
    select
        'club_monthly_income' as source_table,
        club_id as owner_id,
        category_code,
        period_id,
        amount
    from vl.club_monthly_income
    union all
    select
        'ticket_sale' as source_table,
        fixture.ticket_owner_id as owner_id,
        'ticketing' as category_code,
        period.period_id,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    inner join vl.reporting_period as period
        on fixture.match_date between period.period_start and period.period_end
    where fixture.fixture_status = 'completed'
)
select
    source_table,
    category_code,
    count(*) as income_events,
    sum(amount) as total_income
from revenue_ledger
where period_id between 202601 and 202612
group by
    source_table,
    category_code
order by total_income desc, category_code;
-- @end

-- @overkill
-- Step 1: how much would the ledger lose if identical rows were merged?
with revenue_ledger as (
    select
        'commercial_contract' as source_table,
        recognition.owner_id,
        recognition.category_code,
        recognition.period_id,
        recognition.amount
    from vl.v_contract_recognition as recognition
    where recognition.period_id between 202601 and 202612
    union all
    select
        'club_monthly_income' as source_table,
        monthly.club_id as owner_id,
        monthly.category_code,
        monthly.period_id,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.period_id between 202601 and 202612
    union all
    select
        'ticket_sale' as source_table,
        fixture.ticket_owner_id as owner_id,
        'ticketing' as category_code,
        period.period_id,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    inner join vl.reporting_period as period
        on fixture.match_date between period.period_start and period.period_end
    where fixture.fixture_status = 'completed'
        and period.period_id between 202601 and 202612
),
merged_ledger as (
    select distinct
        revenue_ledger.source_table,
        revenue_ledger.owner_id,
        revenue_ledger.category_code,
        revenue_ledger.period_id,
        revenue_ledger.amount
    from revenue_ledger
)
select
    (select count(*) from revenue_ledger) as rows_kept_by_union_all,
    (select count(*) from merged_ledger) as rows_kept_by_union,
    (select sum(revenue_ledger.amount) from revenue_ledger) as total_with_union_all,
    (select sum(merged_ledger.amount) from merged_ledger) as total_with_union;

-- Step 2: which rows look the same once the agreement is left out?
select
    recognition.owner_id,
    recognition.category_code,
    recognition.period_id,
    recognition.amount,
    count(*) as events,
    min(contract.contract_ref) as first_agreement,
    max(contract.contract_ref) as second_agreement
from vl.v_contract_recognition as recognition
inner join vl.commercial_contract as contract
    on contract.contract_id = recognition.contract_id
where recognition.period_id between 202601 and 202612
group by
    recognition.owner_id,
    recognition.category_code,
    recognition.period_id,
    recognition.amount
having count(*) > 1
order by
    recognition.owner_id,
    recognition.period_id;

-- Step 3: is that one agreement entered twice, or two agreements?
select
    contract.contract_ref,
    contract.owner_id,
    partner.partner_name,
    contract.signed_on,
    contract.start_date,
    contract.end_date,
    contract.total_value
from vl.commercial_contract as contract
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
where contract.contract_ref in ('CL203-C-03', 'CL203-C-04')
order by contract.contract_ref;

-- Step 4: does my ledger match the finished income view, event by event?
with revenue_ledger as (
    select
        'commercial_contract' as source_table,
        concat(recognition.contract_id, ':', recognition.period_id) as source_key,
        recognition.amount
    from vl.v_contract_recognition as recognition
    where recognition.period_id between 202601 and 202612
    union all
    select
        'club_monthly_income' as source_table,
        concat(monthly.club_id, ':', monthly.period_id, ':', monthly.category_code) as source_key,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.period_id between 202601 and 202612
    union all
    select
        'ticket_sale' as source_table,
        concat(ticket.fixture_id, ':', ticket.ticket_category_code) as source_key,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
),
finished_view as (
    select
        income.source_table,
        income.source_key,
        income.movement_class,
        income.amount
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
)
select
    coalesce(finished_view.movement_class, 'not in the view') as movement_class,
    count(revenue_ledger.source_key) as events_in_my_ledger,
    count(finished_view.source_key) as events_in_the_view,
    count(*) filter (
        where revenue_ledger.amount <> finished_view.amount
    ) as amounts_that_differ,
    coalesce(sum(revenue_ledger.amount), 0.00) as total_in_my_ledger,
    coalesce(sum(finished_view.amount), 0.00) as total_in_the_view
from revenue_ledger
full join finished_view
    on finished_view.source_table = revenue_ledger.source_table
    and finished_view.source_key = revenue_ledger.source_key
group by coalesce(finished_view.movement_class, 'not in the view')
order by events_in_the_view desc;

-- Answer: the same summary, with the monthly amounts worked out from the agreements
with agreement as (
    select
        contract.contract_id,
        contract.category_code,
        contract.start_date,
        contract.end_date,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
),
agreement_month as (
    select
        agreement.contract_id,
        agreement.category_code,
        agreement.total_value,
        agreement.term_months,
        period.period_id,
        12 * (extract(year from period.period_start) - extract(year from agreement.start_date))
            + extract(month from period.period_start)
            - extract(month from agreement.start_date)
            + 1 as month_no
    from agreement
    inner join vl.reporting_period as period
        on period.period_start between agreement.start_date and agreement.end_date
    where period.period_id between 202601 and 202612
),
revenue_ledger as (
    select
        'commercial_contract' as source_table,
        concat(agreement_month.contract_id, ':', agreement_month.period_id) as source_key,
        agreement_month.category_code,
        round(agreement_month.total_value * agreement_month.month_no / agreement_month.term_months, 2)
            - round(agreement_month.total_value * (agreement_month.month_no - 1) / agreement_month.term_months, 2) as amount
    from agreement_month
    union all
    select
        'club_monthly_income' as source_table,
        concat(monthly.club_id, ':', monthly.period_id, ':', monthly.category_code) as source_key,
        monthly.category_code,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.period_id between 202601 and 202612
    union all
    select
        'ticket_sale' as source_table,
        concat(ticket.fixture_id, ':', ticket.ticket_category_code) as source_key,
        'ticketing' as category_code,
        (ticket.tickets_sold - ticket.tickets_refunded) * ticket.unit_price as amount
    from vl.ticket_sale as ticket
    inner join vl.fixture as fixture
        on fixture.fixture_id = ticket.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
)
select
    revenue_ledger.source_table,
    revenue_ledger.category_code,
    count(distinct revenue_ledger.source_key) as income_events,
    sum(revenue_ledger.amount) as total_income
from revenue_ledger
group by
    revenue_ledger.source_table,
    revenue_ledger.category_code
order by
    total_income desc,
    revenue_ledger.category_code;
-- @end


-- =====================================================================
-- @exercise D15-Q02: Combine the cost sources
-- @kind: read
-- @order: total_cost desc, category_code
-- =====================================================================

-- @standard
with cost_ledger as (
    select
        'expense' as source_table,
        cost.owner_id,
        cost.category_code,
        period.period_id,
        cost.amount
    from vl.expense as cost
    inner join vl.reporting_period as period
        on cost.expense_date between period.period_start and period.period_end
    union all
    select
        'player_payroll' as source_table,
        contract.club_id as owner_id,
        'player_wages' as category_code,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    union all
    select
        'staff_payroll' as source_table,
        contract.employer_id as owner_id,
        'staff_wages' as category_code,
        payroll.period_id,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    union all
    select
        'fixture_official' as source_table,
        1 as owner_id,
        'official_fees' as category_code,
        period.period_id,
        duty.fee_amount as amount
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    inner join vl.reporting_period as period
        on fixture.match_date between period.period_start and period.period_end
    where fixture.fixture_status = 'completed'
)
select
    source_table,
    category_code,
    count(*) as cost_events,
    sum(amount) as total_cost
from cost_ledger
where period_id between 202601 and 202612
group by
    source_table,
    category_code
order by total_cost desc, category_code;
-- @end

-- @overkill
-- Step 1: is any event in the ledger twice?
with cost_event as (
    select
        'expense' as source_table,
        cost.expense_ref as source_key
    from vl.expense as cost
    where cost.expense_date between date '2026-01-01' and date '2026-12-31'
    union all
    select
        'player_payroll' as source_table,
        concat(payroll.player_contract_id, ':', payroll.period_id) as source_key
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'staff_payroll' as source_table,
        concat(payroll.staff_contract_id, ':', payroll.period_id) as source_key
    from vl.staff_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'fixture_official' as source_table,
        concat(duty.fixture_id, ':', duty.official_role) as source_key
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
)
select
    cost_event.source_table,
    count(*) as cost_events,
    count(distinct cost_event.source_key) as different_keys
from cost_event
group by cost_event.source_table
order by cost_event.source_table;

-- Step 2: does the category register name the table I used for each category?
with category_used as (
    select distinct
        'expense' as source_table,
        cost.category_code
    from vl.expense as cost
    union all
    select
        'player_payroll' as source_table,
        'player_wages' as category_code
    union all
    select
        'staff_payroll' as source_table,
        'staff_wages' as category_code
    union all
    select
        'fixture_official' as source_table,
        'official_fees' as category_code
)
select
    count(*) as categories_used,
    count(distinct category_used.category_code) as different_categories,
    count(*) filter (
        where register.source_table = category_used.source_table
    ) as same_table_in_register
from category_used
inner join vl.finance_category as register
    on register.category_code = category_used.category_code;

-- Step 3: where are the matchday costs already?
select
    case
        when cost.fixture_id is null then 'Not linked to a match'
        else 'Linked to a match'
    end as cost_type,
    count(*) as cost_events,
    sum(cost.amount) as total_cost
from vl.expense as cost
where cost.expense_date between date '2026-01-01' and date '2026-12-31'
group by
    case
        when cost.fixture_id is null then 'Not linked to a match'
        else 'Linked to a match'
    end
order by cost_type;

-- Step 4: does my ledger match the finished expense view, event by event?
with cost_ledger as (
    select
        'expense' as source_table,
        cost.expense_ref as source_key,
        cost.amount
    from vl.expense as cost
    where cost.expense_date between date '2026-01-01' and date '2026-12-31'
    union all
    select
        'player_payroll' as source_table,
        concat(payroll.player_contract_id, ':', payroll.period_id) as source_key,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'staff_payroll' as source_table,
        concat(payroll.staff_contract_id, ':', payroll.period_id) as source_key,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.staff_payroll as payroll
    where payroll.period_id between 202601 and 202612
    union all
    select
        'fixture_official' as source_table,
        concat(duty.fixture_id, ':', duty.official_role) as source_key,
        duty.fee_amount as amount
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
),
finished_view as (
    select
        cost.source_table,
        cost.source_key,
        cost.movement_class,
        cost.amount
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
)
select
    coalesce(finished_view.movement_class, 'not in the view') as movement_class,
    count(cost_ledger.source_key) as events_in_my_ledger,
    count(finished_view.source_key) as events_in_the_view,
    count(*) filter (
        where cost_ledger.amount <> finished_view.amount
    ) as amounts_that_differ,
    coalesce(sum(cost_ledger.amount), 0.00) as total_in_my_ledger,
    coalesce(sum(finished_view.amount), 0.00) as total_in_the_view
from cost_ledger
full join finished_view
    on finished_view.source_table = cost_ledger.source_table
    and finished_view.source_key = cost_ledger.source_key
group by coalesce(finished_view.movement_class, 'not in the view')
order by events_in_the_view desc;

-- Answer: the same summary, adding up each source first and stacking the totals
with expense_total as (
    select
        cost.category_code,
        count(*) as cost_events,
        sum(cost.amount) as total_cost
    from vl.expense as cost
    where cost.expense_date between date '2026-01-01' and date '2026-12-31'
    group by cost.category_code
),
player_total as (
    select
        count(*) as cost_events,
        sum(payroll.base_pay) + sum(payroll.bonus_pay)
            + sum(payroll.one_off_pay) + sum(payroll.employer_cost) as total_cost
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
),
staff_total as (
    select
        count(*) as cost_events,
        sum(payroll.base_pay) + sum(payroll.bonus_pay)
            + sum(payroll.one_off_pay) + sum(payroll.employer_cost) as total_cost
    from vl.staff_payroll as payroll
    where payroll.period_id between 202601 and 202612
),
official_total as (
    select
        count(*) as cost_events,
        sum(duty.fee_amount) as total_cost
    from vl.fixture_official as duty
    inner join vl.fixture as fixture
        on fixture.fixture_id = duty.fixture_id
    where fixture.fixture_status = 'completed'
        and fixture.match_date between date '2026-01-01' and date '2026-12-31'
)
select
    'expense' as source_table,
    expense_total.category_code,
    expense_total.cost_events,
    expense_total.total_cost
from expense_total
union all
select
    'player_payroll' as source_table,
    'player_wages' as category_code,
    player_total.cost_events,
    player_total.total_cost
from player_total
union all
select
    'staff_payroll' as source_table,
    'staff_wages' as category_code,
    staff_total.cost_events,
    staff_total.total_cost
from staff_total
union all
select
    'fixture_official' as source_table,
    'official_fees' as category_code,
    official_total.cost_events,
    official_total.total_cost
from official_total
order by
    total_cost desc,
    category_code;
-- @end


-- =====================================================================
-- @exercise D15-Q03: Compare the months in income and costs
-- @kind: read
-- @order: found_in, period_id
-- =====================================================================

-- @standard
with income_month as (
    select period_id
    from vl.v_income_recognised
    where owner_id = 408
),
cost_month as (
    select period_id
    from vl.v_expense_recognised
    where owner_id = 408
),
costs_only as (
    select period_id
    from cost_month
    except
    select period_id
    from income_month
),
in_both as (
    select period_id
    from income_month
    intersect
    select period_id
    from cost_month
),
income_only as (
    select period_id
    from income_month
    except
    select period_id
    from cost_month
)
select
    'Costs only' as found_in,
    period_id
from costs_only
union all
select
    'In both' as found_in,
    period_id
from in_both
union all
select
    'Income only' as found_in,
    period_id
from income_only
order by found_in, period_id;
-- @end

-- @overkill
-- Step 1: how many rows go into each list, and how many different months?
select
    'Costs' as list_name,
    count(*) as rows_in_view,
    count(distinct cost.period_id) as different_months,
    min(cost.period_id) as first_month,
    max(cost.period_id) as last_month
from vl.v_expense_recognised as cost
where cost.owner_id = 408
union all
select
    'Income' as list_name,
    count(*) as rows_in_view,
    count(distinct income.period_id) as different_months,
    min(income.period_id) as first_month,
    max(income.period_id) as last_month
from vl.v_income_recognised as income
where income.owner_id = 408
order by list_name;

-- Step 2: across all 33 owners, who has costs in a month with no income?
with costs_only as (
    select
        cost.owner_id,
        cost.period_id
    from vl.v_expense_recognised as cost
    except
    select
        income.owner_id,
        income.period_id
    from vl.v_income_recognised as income
)
select
    cost_owner.entity_name,
    count(*) as months,
    min(costs_only.period_id) as first_month,
    max(costs_only.period_id) as last_month
from costs_only
inner join vl.entity as cost_owner
    on cost_owner.entity_id = costs_only.owner_id
group by
    cost_owner.entity_id,
    cost_owner.entity_name
order by cost_owner.entity_id;

-- Step 3: can a month be in both lists and still be incomplete?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    (
        select count(*)
        from vl.v_income_recognised as income
        where income.owner_id = monthly.club_id
            and income.period_id = monthly.period_id
    ) as income_rows,
    (
        select count(*)
        from vl.v_expense_recognised as cost
        where cost.owner_id = monthly.club_id
            and cost.period_id = monthly.period_id
    ) as cost_rows
from vl.club_return as monthly
where monthly.period_id between 202601 and 202612
    and monthly.return_status <> 'submitted'
order by monthly.club_id;

-- Answer: the same list, starting from the calendar instead of the two views
with income_month as (
    select distinct income.period_id
    from vl.v_income_recognised as income
    where income.owner_id = 408
),
cost_month as (
    select distinct cost.period_id
    from vl.v_expense_recognised as cost
    where cost.owner_id = 408
)
select
    case
        when income_month.period_id is null then 'Costs only'
        when cost_month.period_id is null then 'Income only'
        else 'In both'
    end as found_in,
    period.period_id
from vl.reporting_period as period
left join income_month
    on income_month.period_id = period.period_id
left join cost_month
    on cost_month.period_id = period.period_id
where income_month.period_id is not null
    or cost_month.period_id is not null
order by
    found_in,
    period.period_id;
-- @end


-- =====================================================================
-- @exercise D15-Q04: Build the consolidated club report
-- @kind: read
-- @order: status_2025 desc, nil_months_2026 desc, club_id
-- =====================================================================

-- @standard
with income_total as (
    select
        owner_id,
        sum(amount) filter (where period_id between 202501 and 202512) as income_2025,
        sum(amount) filter (where period_id between 202601 and 202612) as income_2026
    from vl.v_income_recognised
    where movement_class <> 'distribution'
    group by owner_id
),
cost_total as (
    select
        owner_id,
        sum(amount) as costs_2026
    from vl.v_expense_recognised
    where movement_class <> 'distribution'
        and period_id between 202601 and 202612
    group by owner_id
),
return_total as (
    select
        club_id,
        count(*) filter (
            where return_status <> 'missing'
                and period_id between 202501 and 202512
        ) as known_months_2025,
        count(*) filter (
            where return_status <> 'missing'
                and period_id between 202601 and 202612
        ) as known_months_2026,
        count(*) filter (
            where return_status = 'nil'
                and period_id between 202601 and 202612
        ) as nil_months_2026
    from vl.club_return
    group by club_id
)
select
    club.club_id,
    club.club_name,
    case
        when return_total.known_months_2025 = 12
            then coalesce(income_total.income_2025, 0.00)
    end as income_2025,
    case
        when return_total.known_months_2025 = 12
            and coalesce(income_total.income_2025, 0.00) = 0 then 'Zero'
        when return_total.known_months_2025 = 12 then 'Activity'
        else 'Unknown'
    end as status_2025,
    case
        when return_total.known_months_2026 = 12
            then coalesce(income_total.income_2026, 0.00)
    end as income_2026,
    case
        when return_total.known_months_2026 = 12
            and coalesce(income_total.income_2026, 0.00) = 0 then 'Zero'
        when return_total.known_months_2026 = 12 then 'Activity'
        else 'Unknown'
    end as status_2026,
    return_total.nil_months_2026,
    cost_total.costs_2026,
    case
        when return_total.known_months_2026 = 12
            then coalesce(income_total.income_2026, 0.00) - cost_total.costs_2026
    end as operating_result_2026
from vl.club as club
left join income_total
    on income_total.owner_id = club.club_id
left join cost_total
    on cost_total.owner_id = club.club_id
left join return_total
    on return_total.club_id = club.club_id
order by status_2025 desc, nil_months_2026 desc, club.club_id;
-- @end

-- @overkill
-- Step 1: which clubs did not send twelve normal returns in a year?
select
    monthly.club_id,
    period.financial_year,
    count(*) filter (where monthly.return_status = 'submitted') as submitted_months,
    count(*) filter (where monthly.return_status = 'nil') as nil_months,
    count(*) filter (where monthly.return_status = 'missing') as missing_months
from vl.club_return as monthly
inner join vl.reporting_period as period
    on period.period_id = monthly.period_id
group by
    monthly.club_id,
    period.financial_year
having count(*) filter (where monthly.return_status = 'submitted') < 12
order by
    monthly.club_id,
    period.financial_year;

-- Step 2: what does the income view alone say about those three clubs?
select
    club.club_id,
    club.club_name,
    count(income.source_key) filter (
        where income.period_id between 202501 and 202512
    ) as rows_2025,
    coalesce(sum(income.amount) filter (
        where income.period_id between 202501 and 202512
    ), 0.00) as recorded_2025,
    count(income.source_key) filter (
        where income.period_id between 202601 and 202612
    ) as rows_2026,
    coalesce(sum(income.amount) filter (
        where income.period_id between 202601 and 202612
    ), 0.00) as recorded_2026
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.movement_class <> 'distribution'
where club.club_id in (307, 406, 408)
group by
    club.club_id,
    club.club_name
order by club.club_id;

-- Step 3: do the 2026 totals match the yearly club view?
with club_total as (
    select
        club.club_id,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            where income.owner_id = club.club_id
                and income.movement_class <> 'distribution'
                and income.period_id between 202601 and 202612
        ) as income_2026,
        (
            select sum(cost.amount)
            from vl.v_expense_recognised as cost
            where cost.owner_id = club.club_id
                and cost.movement_class <> 'distribution'
                and cost.period_id between 202601 and 202612
        ) as costs_2026
    from vl.club as club
)
select
    count(*) as clubs_compared,
    count(*) filter (
        where club_total.income_2026 = summary.external_income + summary.transfer_income
    ) as income_agrees,
    count(*) filter (
        where club_total.costs_2026 = summary.operating_costs
    ) as costs_agree,
    count(*) filter (where summary.missing_months > 0) as clubs_with_missing_months
from club_total
inner join vl.v_club_financial_year as summary
    on summary.club_id = club_total.club_id
    and summary.financial_year = 2026;

-- Answer: the same report, with a label on every club and month before adding up
with monthly_income as (
    select
        income.owner_id,
        income.period_id,
        sum(income.amount) as amount
    from vl.v_income_recognised as income
    where income.movement_class <> 'distribution'
    group by
        income.owner_id,
        income.period_id
),
monthly_cost as (
    select
        cost.owner_id,
        cost.period_id,
        sum(cost.amount) as amount
    from vl.v_expense_recognised as cost
    where cost.movement_class <> 'distribution'
    group by
        cost.owner_id,
        cost.period_id
),
club_month as (
    select
        club.club_id,
        club.club_name,
        period.financial_year,
        monthly.return_status,
        case
            when monthly.return_status is null
                or monthly.return_status = 'missing' then 'Unknown'
            when coalesce(monthly_income.amount, 0.00) = 0 then 'Zero'
            else 'Activity'
        end as month_status,
        coalesce(monthly_income.amount, 0.00) as income_amount,
        monthly_cost.amount as cost_amount
    from vl.club as club
    cross join vl.reporting_period as period
    left join vl.club_return as monthly
        on monthly.club_id = club.club_id
        and monthly.period_id = period.period_id
    left join monthly_income
        on monthly_income.owner_id = club.club_id
        and monthly_income.period_id = period.period_id
    left join monthly_cost
        on monthly_cost.owner_id = club.club_id
        and monthly_cost.period_id = period.period_id
    where period.period_status = 'closed'
),
club_year as (
    select
        club_month.club_id,
        club_month.club_name,
        club_month.financial_year,
        case
            when count(*) filter (where club_month.month_status = 'Unknown') > 0 then 'Unknown'
            when count(*) filter (where club_month.month_status = 'Activity') = 0 then 'Zero'
            else 'Activity'
        end as year_status,
        count(*) filter (where club_month.return_status = 'nil') as nil_months,
        sum(club_month.income_amount) as income_amount,
        sum(club_month.cost_amount) as cost_amount
    from club_month
    group by
        club_month.club_id,
        club_month.club_name,
        club_month.financial_year
)
select
    this_year.club_id,
    this_year.club_name,
    case
        when last_year.year_status <> 'Unknown' then last_year.income_amount
    end as income_2025,
    last_year.year_status as status_2025,
    case
        when this_year.year_status <> 'Unknown' then this_year.income_amount
    end as income_2026,
    this_year.year_status as status_2026,
    this_year.nil_months as nil_months_2026,
    this_year.cost_amount as costs_2026,
    case
        when this_year.year_status <> 'Unknown'
            then this_year.income_amount - this_year.cost_amount
    end as operating_result_2026
from club_year as this_year
inner join club_year as last_year
    on last_year.club_id = this_year.club_id
    and last_year.financial_year = 2025
where this_year.financial_year = 2026
order by
    status_2025 desc,
    nil_months_2026 desc,
    this_year.club_id;
-- @end


-- =====================================================================
-- @exercise D15-Q05: Build the organiser's income and cost report
-- @kind: read
-- @order: line_no
-- =====================================================================

-- @standard
with movement_line as (
    select
        case
            when movement_class = 'external' and direction = 'income' then 1
            when movement_class = 'external' and direction = 'expense' then 2
            when movement_class = 'operating_transfer' then 3
            when movement_class = 'distribution' then 5
        end as line_no,
        owner_id,
        signed_amount
    from vl.v_finance_movement
    where period_id between 202601 and 202612
),
statement_line as (
    select
        line_no,
        sum(signed_amount) filter (where owner_id = 1) as organiser,
        sum(signed_amount) filter (where owner_id <> 1) as clubs,
        sum(signed_amount) as whole_competition
    from movement_line
    group by line_no
    union all
    select
        4 as line_no,
        sum(signed_amount) filter (where owner_id = 1) as organiser,
        sum(signed_amount) filter (where owner_id <> 1) as clubs,
        sum(signed_amount) as whole_competition
    from movement_line
    where line_no <= 3
    union all
    select
        6 as line_no,
        sum(signed_amount) filter (where owner_id = 1) as organiser,
        sum(signed_amount) filter (where owner_id <> 1) as clubs,
        sum(signed_amount) as whole_competition
    from movement_line
)
select
    line_no,
    case
        when line_no = 1 then 'External income'
        when line_no = 2 then 'External operating costs'
        when line_no = 3 then 'Operating transfers'
        when line_no = 4 then 'Operating result'
        when line_no = 5 then 'Distributions'
        when line_no = 6 then 'Post-distribution result'
    end as line_name,
    organiser,
    clubs,
    whole_competition
from statement_line
order by line_no;
-- @end

-- @overkill
-- Step 1: does every transfer have two sides that cancel?
with transfer_pair as (
    select
        movement.source_key,
        movement.movement_class,
        count(*) as sides,
        sum(movement.signed_amount) filter (where movement.direction = 'expense') as paid_side,
        sum(movement.signed_amount) filter (where movement.direction = 'income') as received_side
    from vl.v_finance_movement as movement
    where movement.movement_class <> 'external'
        and movement.period_id between 202601 and 202612
    group by
        movement.source_key,
        movement.movement_class
)
select
    transfer_pair.movement_class,
    count(*) as transfers,
    count(*) filter (
        where transfer_pair.sides = 2
            and transfer_pair.paid_side + transfer_pair.received_side = 0
    ) as transfers_that_cancel,
    sum(transfer_pair.paid_side) as paid,
    sum(transfer_pair.received_side) as received,
    sum(transfer_pair.paid_side) + sum(transfer_pair.received_side) as left_over
from transfer_pair
group by transfer_pair.movement_class
order by transfer_pair.movement_class;

-- Step 2: which categories make up the organiser's own operating result?
select
    movement.direction,
    category.category_name,
    sum(movement.signed_amount) as signed_amount
from vl.v_finance_movement as movement
inner join vl.finance_category as category
    on category.category_code = movement.category_code
where movement.owner_id = 1
    and movement.movement_class <> 'distribution'
    and movement.period_id between 202601 and 202612
group by
    movement.direction,
    category.category_name
order by
    movement.direction desc,
    abs(sum(movement.signed_amount)) desc,
    category.category_name;

-- Step 3: how much is counted twice if every income row is added up?
select
    sum(income.amount) as every_income_row,
    sum(income.amount) filter (where income.movement_class = 'external') as external_income,
    sum(income.amount) filter (where income.movement_class <> 'external') as counted_twice
from vl.v_income_recognised as income
where income.period_id between 202601 and 202612;

-- Answer: the same statement, from one standalone report for each of the 33 owners
with entity_movement as (
    select
        income.owner_id,
        income.movement_class,
        'income' as direction,
        income.amount as signed_amount
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
    union all
    select
        cost.owner_id,
        cost.movement_class,
        'expense' as direction,
        -cost.amount as signed_amount
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
),
entity_report as (
    select
        report_owner.entity_id,
        report_owner.entity_type,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'external'
                and entity_movement.direction = 'income'
        ), 0.00) as external_income,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'external'
                and entity_movement.direction = 'expense'
        ), 0.00) as external_costs,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'operating_transfer'
        ), 0.00) as operating_transfers,
        coalesce(sum(entity_movement.signed_amount) filter (
            where entity_movement.movement_class = 'distribution'
        ), 0.00) as distributions
    from vl.entity as report_owner
    left join entity_movement
        on entity_movement.owner_id = report_owner.entity_id
    group by
        report_owner.entity_id,
        report_owner.entity_type
),
report_line as (
    select
        1 as line_no,
        'External income' as line_name,
        entity_report.entity_type,
        entity_report.external_income as amount
    from entity_report
    union all
    select
        2 as line_no,
        'External operating costs' as line_name,
        entity_report.entity_type,
        entity_report.external_costs as amount
    from entity_report
    union all
    select
        3 as line_no,
        'Operating transfers' as line_name,
        entity_report.entity_type,
        entity_report.operating_transfers as amount
    from entity_report
    union all
    select
        4 as line_no,
        'Operating result' as line_name,
        entity_report.entity_type,
        entity_report.external_income + entity_report.external_costs
            + entity_report.operating_transfers as amount
    from entity_report
    union all
    select
        5 as line_no,
        'Distributions' as line_name,
        entity_report.entity_type,
        entity_report.distributions as amount
    from entity_report
    union all
    select
        6 as line_no,
        'Post-distribution result' as line_name,
        entity_report.entity_type,
        entity_report.external_income + entity_report.external_costs
            + entity_report.operating_transfers + entity_report.distributions as amount
    from entity_report
)
select
    report_line.line_no,
    report_line.line_name,
    sum(report_line.amount) filter (where report_line.entity_type = 'organiser') as organiser,
    sum(report_line.amount) filter (where report_line.entity_type = 'club') as clubs,
    sum(report_line.amount) as whole_competition
from report_line
group by
    report_line.line_no,
    report_line.line_name
order by report_line.line_no;
-- @end
