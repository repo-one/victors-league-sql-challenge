-- @day: 16
-- @title: Trends and a simple forecast
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 16: Trends and a simple forecast
--
-- Lesson: daily-challenges/day-16.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D16-Q01: Show the monthly revenue trend
-- @kind: read
-- @order: month_start
-- =====================================================================

-- @standard
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    cross join cut_off
    where income.owner_id = 408
        and income.movement_class = 'external'
        and income.recognised_on <= cut_off.as_of_date
    group by income.period_id
),
month_trend as (
    select
        calendar.period_id,
        calendar.period_start as month_start,
        coalesce(month_income.recognised_income, 0.00) as recognised_income
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_income
        on month_income.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_trend.month_start,
    month_trend.recognised_income,
    month_trend.recognised_income
        - lag(month_trend.recognised_income) over (order by month_trend.month_start)
        as change_on_previous_month,
    case
        when monthly.return_status = 'submitted' then 'Return received'
        when monthly.return_status = 'nil' then 'Nil return'
        else 'Return missing'
    end as return_note
from month_trend
left join vl.club_return as monthly
    on monthly.period_id = month_trend.period_id
    and monthly.club_id = 408
order by month_trend.month_start;
-- @end

-- @overkill
-- Step 1: what does the trend look like without the calendar?
with month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    where income.owner_id = 408
        and income.movement_class = 'external'
        and income.period_id between 202601 and 202611
    group by income.period_id
)
select
    month_income.period_id,
    month_income.recognised_income,
    month_income.recognised_income
        - lag(month_income.recognised_income) over (order by month_income.period_id)
        as change_on_previous_row
from month_income
order by month_income.period_id;

-- Step 2: how many months should there be, and what should they add up to?
select
    (
        select count(*)
        from vl.reporting_period as calendar
        where calendar.period_id between 202601 and 202611
    ) as months_in_calendar,
    count(distinct income.period_id) as months_with_income,
    sum(income.amount) as income_to_cut_off
from vl.v_income_recognised as income
where income.owner_id = 408
    and income.movement_class = 'external'
    and income.period_id between 202601 and 202611;

-- Step 3: across all clubs, which monthly returns are nil or missing?
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    (
        select coalesce(sum(income.amount), 0.00)
        from vl.v_income_recognised as income
        where income.owner_id = monthly.club_id
            and income.period_id = monthly.period_id
            and income.movement_class = 'external'
    ) as income_recorded
from vl.club_return as monthly
where monthly.period_id between 202601 and 202611
    and monthly.return_status <> 'submitted'
order by
    monthly.club_id,
    monthly.period_id;

-- Answer: the same trend, joining each month to the month before it
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_start,
        calendar.period_end,
        monthly.return_status,
        coalesce(sum(income.amount), 0.00) as recognised_income
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.club_return as monthly
        on monthly.period_id = calendar.period_id
        and monthly.club_id = 408
    left join vl.v_income_recognised as income
        on income.period_id = calendar.period_id
        and income.owner_id = 408
        and income.movement_class = 'external'
    where calendar.financial_year = 2026
    group by
        calendar.period_start,
        calendar.period_end,
        monthly.return_status
)
select
    this_month.period_start as month_start,
    this_month.recognised_income,
    this_month.recognised_income
        - previous_month.recognised_income as change_on_previous_month,
    case
        when this_month.return_status = 'submitted' then 'Return received'
        when this_month.return_status = 'nil' then 'Nil return'
        else 'Return missing'
    end as return_note
from month_trend as this_month
left join month_trend as previous_month
    on previous_month.period_end = this_month.period_start - 1
order by this_month.period_start;
-- @end


-- =====================================================================
-- @exercise D16-Q02: Show the monthly cost trend
-- @kind: read
-- @order: month_start
-- =====================================================================

-- @standard
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_cost as (
    select
        cost.period_id,
        sum(cost.amount) filter (
            where cost.category_code in ('player_wages', 'staff_wages')
        ) as employment_cost,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    cross join cut_off
    where cost.owner_id = 408
        and cost.movement_class <> 'distribution'
        and cost.recognised_on <= cut_off.as_of_date
    group by cost.period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_cost.employment_cost, 0.00) as employment_cost,
        coalesce(month_cost.operating_costs, 0.00) as operating_costs
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_cost
        on month_cost.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_start,
    employment_cost,
    operating_costs - employment_cost as other_costs,
    operating_costs,
    operating_costs
        - lag(operating_costs) over (order by month_start)
        as change_on_previous_month
from month_trend
order by month_start;
-- @end

-- @overkill
-- Step 1: how far apart are the cost of a month and the cash paid in it?
with recognised as (
    select
        cost.period_id,
        sum(cost.amount) as cost_recognised
    from vl.v_expense_recognised as cost
    where cost.owner_id = 408
        and cost.source_table = 'expense'
    group by cost.period_id
),
paid as (
    select
        calendar.period_id,
        sum(payment.amount) as cash_paid
    from vl.expense_payment as payment
    inner join vl.expense as expense
        on expense.expense_id = payment.expense_id
    inner join vl.reporting_period as calendar
        on payment.paid_on between calendar.period_start and calendar.period_end
    where expense.owner_id = 408
    group by calendar.period_id
)
select
    calendar.period_id,
    coalesce(recognised.cost_recognised, 0.00) as cost_recognised,
    coalesce(paid.cash_paid, 0.00) as cash_paid,
    coalesce(recognised.cost_recognised, 0.00)
        - coalesce(paid.cash_paid, 0.00) as difference
from vl.reporting_period as calendar
left join recognised
    on recognised.period_id = calendar.period_id
left join paid
    on paid.period_id = calendar.period_id
where calendar.period_id between 202601 and 202611
order by calendar.period_id;

-- Step 2: what does each source contribute, and does every month have a cost?
select
    cost.source_table,
    cost.movement_class,
    count(*) as cost_rows,
    count(distinct cost.period_id) as months_with_cost,
    sum(cost.amount) as cost_to_cut_off
from vl.v_expense_recognised as cost
where cost.owner_id = 408
    and cost.period_id between 202601 and 202611
group by
    cost.source_table,
    cost.movement_class
order by cost.source_table;

-- Answer: the same trend, built from the three source tables
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
calendar_month as (
    select
        calendar.period_id,
        calendar.period_start,
        calendar.period_end
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
),
cost_line as (
    select
        payroll.period_id,
        'employment' as cost_type,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where contract.club_id = 408
    union all
    select
        payroll.period_id,
        'employment' as cost_type,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as amount
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where contract.employer_id = 408
    union all
    select
        calendar_month.period_id,
        'other' as cost_type,
        expense.amount
    from vl.expense as expense
    inner join calendar_month
        on expense.expense_date between calendar_month.period_start and calendar_month.period_end
    where expense.owner_id = 408
),
month_total as (
    select
        calendar_month.period_start as month_start,
        coalesce(
            sum(cost_line.amount) filter (where cost_line.cost_type = 'employment'),
            0.00
        ) as employment_cost,
        coalesce(
            sum(cost_line.amount) filter (where cost_line.cost_type = 'other'),
            0.00
        ) as other_costs
    from calendar_month
    left join cost_line
        on cost_line.period_id = calendar_month.period_id
    group by calendar_month.period_start
)
select
    month_total.month_start,
    month_total.employment_cost,
    month_total.other_costs,
    month_total.employment_cost + month_total.other_costs as operating_costs,
    month_total.employment_cost + month_total.other_costs
        - lag(month_total.employment_cost + month_total.other_costs) over (
            order by month_total.month_start
        ) as change_on_previous_month
from month_total
order by month_total.month_start;
-- @end


-- =====================================================================
-- @exercise D16-Q03: Calculate cumulative revenue
-- @kind: read
-- @order: month_start
-- =====================================================================

-- @standard
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    cross join cut_off
    where income.owner_id = 101
        and income.movement_class = 'external'
        and income.recognised_on <= cut_off.as_of_date
    group by income.period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_income.recognised_income, 0.00) as recognised_income
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_income
        on month_income.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_start,
    recognised_income,
    sum(recognised_income) over (
        order by month_start
        rows between unbounded preceding and current row
    ) as cumulative_income
from month_trend
order by month_start;
-- @end

-- @overkill
-- Step 1: what should the last cumulative figure be, and is any return missing?
select
    sum(income.amount) as income_to_cut_off,
    count(distinct income.period_id) as months_with_income,
    (
        select count(*)
        from vl.club_return as monthly
        where monthly.club_id = 101
            and monthly.period_id between 202601 and 202611
            and monthly.return_status = 'missing'
    ) as missing_returns
from vl.v_income_recognised as income
where income.owner_id = 101
    and income.movement_class = 'external'
    and income.period_id between 202601 and 202611;

-- Step 2: what happens if I leave out the frame and the dates repeat?
select
    income.recognised_on,
    income.category_code,
    income.amount,
    sum(income.amount) over (
        order by income.recognised_on
    ) as total_without_frame,
    sum(income.amount) over (
        order by
            income.recognised_on,
            income.category_code,
            income.source_key
        rows between unbounded preceding and current row
    ) as total_with_frame
from vl.v_income_recognised as income
where income.owner_id = 101
    and income.movement_class = 'external'
    and income.period_id = 202601
order by
    income.recognised_on,
    income.category_code,
    income.source_key;

-- Answer: the same running total, with group by and no window
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_start,
        coalesce(sum(income.amount), 0.00) as recognised_income
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.v_income_recognised as income
        on income.period_id = calendar.period_id
        and income.owner_id = 101
        and income.movement_class = 'external'
    where calendar.financial_year = 2026
    group by calendar.period_start
)
select
    this_month.period_start as month_start,
    this_month.recognised_income,
    sum(month_so_far.recognised_income) as cumulative_income
from month_trend as this_month
inner join month_trend as month_so_far
    on month_so_far.period_start <= this_month.period_start
group by
    this_month.period_start,
    this_month.recognised_income
order by this_month.period_start;
-- @end


-- =====================================================================
-- @exercise D16-Q04: Calculate a rolling cost average
-- @kind: read
-- @order: month_start
-- =====================================================================

-- @standard
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_cost as (
    select
        cost.period_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    cross join cut_off
    where cost.owner_id = 101
        and cost.movement_class <> 'distribution'
        and cost.recognised_on <= cut_off.as_of_date
    group by cost.period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_cost.operating_costs, 0.00) as operating_costs
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_cost
        on month_cost.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
),
rolling as (
    select
        month_start,
        operating_costs,
        count(*) over (
            order by month_start
            rows between 2 preceding and current row
        ) as months_in_window,
        avg(operating_costs) over (
            order by month_start
            rows between 2 preceding and current row
        ) as average_cost
    from month_trend
)
select
    month_start,
    operating_costs,
    months_in_window,
    round(average_cost, 2) as rolling_average,
    case
        when months_in_window < 3 then 'Short window'
        else 'Three months'
    end as window_note
from rolling
order by month_start;
-- @end

-- @overkill
-- Step 1: what do the first three months average, with no window at all?
select
    count(distinct cost.period_id) as months,
    sum(cost.amount) as three_month_cost,
    round(sum(cost.amount) / 3, 2) as average_by_hand
from vl.v_expense_recognised as cost
where cost.owner_id = 101
    and cost.movement_class <> 'distribution'
    and cost.period_id between 202601 and 202603;

-- Step 2: what does the frame do when a month is not in the list?
with month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    where income.owner_id = 408
        and income.movement_class = 'external'
        and income.period_id between 202601 and 202611
    group by income.period_id
),
without_calendar as (
    select
        month_income.period_id,
        min(month_income.period_id) over (
            order by month_income.period_id
            rows between 2 preceding and current row
        ) as first_month_in_frame,
        avg(month_income.recognised_income) over (
            order by month_income.period_id
            rows between 2 preceding and current row
        ) as average_of_rows
    from month_income
),
with_calendar as (
    select
        calendar.period_id,
        avg(coalesce(month_income.recognised_income, 0.00)) over (
            order by calendar.period_id
            rows between 2 preceding and current row
        ) as average_of_months
    from vl.reporting_period as calendar
    left join month_income
        on month_income.period_id = calendar.period_id
    where calendar.period_id between 202601 and 202611
)
select
    with_calendar.period_id,
    without_calendar.first_month_in_frame,
    round(without_calendar.average_of_rows, 2) as average_of_rows,
    round(with_calendar.average_of_months, 2) as average_of_months
from with_calendar
left join without_calendar
    on without_calendar.period_id = with_calendar.period_id
where with_calendar.period_id between 202605 and 202609
order by with_calendar.period_id;

-- Answer: the same average, finding each window by date
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_start,
        coalesce(sum(cost.amount), 0.00) as operating_costs
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.v_expense_recognised as cost
        on cost.period_id = calendar.period_id
        and cost.owner_id = 101
        and cost.movement_class <> 'distribution'
    where calendar.financial_year = 2026
    group by calendar.period_start
)
select
    this_month.period_start as month_start,
    this_month.operating_costs,
    count(*) as months_in_window,
    round(sum(window_month.operating_costs) / count(*), 2) as rolling_average,
    case
        when count(*) < 3 then 'Short window'
        else 'Three months'
    end as window_note
from month_trend as this_month
inner join month_trend as window_month
    on window_month.period_start <= this_month.period_start
    and window_month.period_start >= this_month.period_start - interval '2 months'
group by
    this_month.period_start,
    this_month.operating_costs
order by this_month.period_start;
-- @end


-- =====================================================================
-- @exercise D16-Q05: Deliver the financial pack and a forecast
-- @kind: read
-- @order: income_stream
-- =====================================================================

-- @standard
-- Step 1: the pack, for all 32 clubs, up to the cut-off
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
month_income as (
    select
        income.period_id,
        sum(income.amount) as recognised_income
    from vl.v_income_recognised as income
    cross join cut_off
    where income.owner_id <> 1
        and income.movement_class = 'external'
        and income.recognised_on <= cut_off.as_of_date
    group by income.period_id
),
month_cost as (
    select
        cost.period_id,
        sum(cost.amount) as operating_costs
    from vl.v_expense_recognised as cost
    cross join cut_off
    where cost.owner_id <> 1
        and cost.movement_class <> 'distribution'
        and cost.recognised_on <= cut_off.as_of_date
    group by cost.period_id
),
month_return as (
    select
        period_id,
        count(*) filter (where return_status = 'missing') as missing_returns
    from vl.club_return
    group by period_id
),
month_trend as (
    select
        calendar.period_start as month_start,
        coalesce(month_income.recognised_income, 0.00) as recognised_income,
        coalesce(month_cost.operating_costs, 0.00) as operating_costs,
        month_return.missing_returns
    from vl.reporting_period as calendar
    cross join cut_off
    left join month_income
        on month_income.period_id = calendar.period_id
    left join month_cost
        on month_cost.period_id = calendar.period_id
    left join month_return
        on month_return.period_id = calendar.period_id
    where calendar.financial_year = 2026
        and calendar.close_date <= cut_off.as_of_date
)
select
    month_start,
    recognised_income,
    operating_costs,
    case
        when missing_returns = 0 then recognised_income - operating_costs
    end as operating_result,
    sum(recognised_income) over (
        order by month_start
        rows between unbounded preceding and current row
    ) as cumulative_income,
    missing_returns
from month_trend
order by month_start;

-- Step 2: the forecast for December, fixed before any December figure is read
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
base_month as (
    select calendar.period_id
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.close_date <= cut_off.as_of_date
    order by calendar.period_id desc
    limit 3
)
select
    income.category_code as income_stream,
    round(sum(income.amount) / 3, 2) as forecast_income,
    min(income.period_id) as first_base_month,
    max(income.period_id) as last_base_month,
    'Average of the last three closed months' as method
from vl.v_income_recognised as income
inner join base_month
    on base_month.period_id = income.period_id
where income.owner_id <> 1
    and income.movement_class = 'external'
group by income.category_code
order by income.category_code;

-- Answer: the same forecast beside the December actual that was held back
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
base_month as (
    select calendar.period_id
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.close_date <= cut_off.as_of_date
    order by calendar.period_id desc
    limit 3
),
forecast as (
    select
        income.category_code as income_stream,
        round(sum(income.amount) / 3, 2) as forecast_income
    from vl.v_income_recognised as income
    inner join base_month
        on base_month.period_id = income.period_id
    where income.owner_id <> 1
        and income.movement_class = 'external'
    group by income.category_code
),
held_out as (
    select
        category_code as income_stream,
        sum(amount) as actual_income
    from vl.v_income_recognised
    where owner_id <> 1
        and movement_class = 'external'
        and period_id = 202612
    group by category_code
),
stream_line as (
    select
        forecast.income_stream,
        forecast.forecast_income,
        coalesce(held_out.actual_income, 0.00) as actual_income
    from forecast
    left join held_out
        on held_out.income_stream = forecast.income_stream
),
report_line as (
    select
        income_stream,
        forecast_income,
        actual_income
    from stream_line
    union all
    select
        'total' as income_stream,
        sum(forecast_income) as forecast_income,
        sum(actual_income) as actual_income
    from stream_line
)
select
    report_line.income_stream,
    cut_off.as_of_date as forecast_cut_off,
    'Average of the last three closed months' as method,
    report_line.forecast_income,
    report_line.actual_income,
    report_line.actual_income - report_line.forecast_income as variance,
    round(
        100 * (report_line.actual_income - report_line.forecast_income)
        / nullif(report_line.forecast_income, 0),
        1
    ) as variance_pct,
    case
        when report_line.actual_income > report_line.forecast_income then 'Above forecast'
        when report_line.actual_income < report_line.forecast_income then 'Below forecast'
        else 'On forecast'
    end as variance_label
from report_line
cross join cut_off
order by report_line.income_stream;
-- @end

-- @overkill
-- Step 1: what is the forecast built on, and is any of it unknown or from December?
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
base_month as (
    select calendar.period_id
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.close_date <= cut_off.as_of_date
    order by calendar.period_id desc
    limit 3
)
select
    base_month.period_id,
    (
        select max(income.recognised_on)
        from vl.v_income_recognised as income
        where income.period_id = base_month.period_id
            and income.owner_id <> 1
            and income.movement_class = 'external'
    ) as latest_income_date,
    count(*) as club_returns,
    count(*) filter (where monthly.return_status = 'missing') as missing_returns,
    max(monthly.submitted_on) as last_return_arrived
from base_month
inner join vl.club_return as monthly
    on monthly.period_id = base_month.period_id
group by base_month.period_id
order by base_month.period_id;

-- Step 2: how would the same method have done in the months before the cut-off?
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
month_trend as (
    select
        calendar.period_id,
        coalesce(sum(income.amount), 0.00) as actual_income
    from vl.reporting_period as calendar
    inner join cut_off
        on cut_off.as_of_date >= calendar.close_date
    left join vl.v_income_recognised as income
        on income.period_id = calendar.period_id
        and income.owner_id <> 1
        and income.movement_class = 'external'
    where calendar.financial_year = 2026
    group by calendar.period_id
),
back_test as (
    select
        month_trend.period_id,
        month_trend.actual_income,
        count(*) over (
            order by month_trend.period_id
            rows between 3 preceding and 1 preceding
        ) as months_in_base,
        avg(month_trend.actual_income) over (
            order by month_trend.period_id
            rows between 3 preceding and 1 preceding
        ) as average_before
    from month_trend
)
select
    back_test.period_id,
    round(back_test.average_before, 2) as forecast_income,
    back_test.actual_income,
    round(
        100 * (back_test.actual_income - back_test.average_before)
        / nullif(back_test.average_before, 0),
        1
    ) as variance_pct
from back_test
where back_test.months_in_base = 3
order by back_test.period_id;

-- Step 3: now that the forecast is fixed, what does the match calendar say?
with hosted_match as (
    select
        calendar.period_id,
        count(*) as matches_hosted_by_clubs
    from vl.fixture as fixture
    inner join vl.reporting_period as calendar
        on fixture.match_date between calendar.period_start and calendar.period_end
    where fixture.ticket_owner_id <> 1
    group by calendar.period_id
),
ticket_income as (
    select
        income.period_id,
        sum(income.amount) as club_ticket_income
    from vl.v_income_recognised as income
    where income.owner_id <> 1
        and income.category_code = 'ticketing'
    group by income.period_id
)
select
    hosted_match.period_id,
    hosted_match.matches_hosted_by_clubs,
    ticket_income.club_ticket_income
from hosted_match
left join ticket_income
    on ticket_income.period_id = hosted_match.period_id
order by hosted_match.period_id;

-- Answer: the same comparison, from one grid of streams and months
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
numbered_month as (
    select
        calendar.period_id,
        calendar.close_date <= cut_off.as_of_date as is_before_cut_off,
        row_number() over (
            partition by calendar.close_date <= cut_off.as_of_date
            order by calendar.period_id desc
        ) as months_back
    from vl.reporting_period as calendar
    cross join cut_off
    where calendar.financial_year = 2026
),
stream as (
    select category.category_code
    from vl.finance_category as category
    where category.category_code in (
        'club_sponsorship', 'domestic_operations', 'merchandise', 'ticketing'
    )
),
month_grid as (
    select
        stream.category_code,
        numbered_month.period_id,
        numbered_month.is_before_cut_off,
        coalesce(sum(income.amount), 0.00) as month_income
    from stream
    cross join numbered_month
    left join vl.v_income_recognised as income
        on income.category_code = stream.category_code
        and income.period_id = numbered_month.period_id
        and income.owner_id <> 1
        and income.movement_class = 'external'
    where numbered_month.months_back <= 3
    group by
        stream.category_code,
        numbered_month.period_id,
        numbered_month.is_before_cut_off
),
stream_line as (
    select
        month_grid.category_code,
        round(
            avg(month_grid.month_income) filter (where month_grid.is_before_cut_off),
            2
        ) as forecast_income,
        sum(month_grid.month_income) filter (
            where not month_grid.is_before_cut_off
        ) as actual_income
    from month_grid
    group by month_grid.category_code
),
report_line as (
    select
        1 as line_order,
        stream_line.category_code as income_stream,
        stream_line.forecast_income,
        stream_line.actual_income
    from stream_line
    union all
    select
        2 as line_order,
        'total' as income_stream,
        sum(stream_line.forecast_income) as forecast_income,
        sum(stream_line.actual_income) as actual_income
    from stream_line
)
select
    report_line.income_stream,
    cut_off.as_of_date as forecast_cut_off,
    'Average of the last three closed months' as method,
    report_line.forecast_income,
    report_line.actual_income,
    report_line.actual_income - report_line.forecast_income as variance,
    round(
        100 * (report_line.actual_income - report_line.forecast_income)
        / nullif(report_line.forecast_income, 0),
        1
    ) as variance_pct,
    case
        when report_line.actual_income > report_line.forecast_income then 'Above forecast'
        when report_line.actual_income < report_line.forecast_income then 'Below forecast'
        else 'On forecast'
    end as variance_label
from report_line
cross join cut_off
order by
    report_line.line_order,
    report_line.income_stream;
-- @end
