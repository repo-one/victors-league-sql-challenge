-- @day: 07
-- @title: Commercial revenue
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 07: Commercial revenue
--
-- Lesson: daily-challenges/day-07.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D07-Q01: Calculate the organiser's broadcast income
-- @kind: read
-- @order: none
-- =====================================================================

-- @standard
select
    min(period_id) as first_month,
    max(period_id) as last_month,
    sum(amount) as broadcast_income
from vl.v_income_recognised
where owner_id = 1
    and category_code = 'broadcast_rights'
    and period_id between 202601 and 202612;
-- @end

-- @overkill
-- Step 1: who records broadcast money, and as what?
select
    income_owner.entity_type,
    income.category_code,
    income.movement_class,
    count(*) as income_rows,
    sum(income.amount) as total_amount
from vl.v_income_recognised as income
inner join vl.entity as income_owner
    on income_owner.entity_id = income.owner_id
where income.category_code like 'broadcast%'
    and income.period_id between 202601 and 202612
group by
    income_owner.entity_type,
    income.category_code,
    income.movement_class
order by total_amount desc;

-- Step 2: how much of each agreement belongs to 2026?
select
    contract.contract_ref,
    contract.start_date,
    contract.end_date,
    contract.total_value as contracted_value,
    count(*) as months_in_2026,
    sum(recognition.amount) as recognised_in_2026
from vl.commercial_contract as contract
inner join vl.v_contract_recognition as recognition
    on recognition.contract_id = contract.contract_id
    and recognition.period_id between 202601 and 202612
where contract.category_code = 'broadcast_rights'
group by
    contract.contract_id,
    contract.contract_ref,
    contract.start_date,
    contract.end_date,
    contract.total_value
order by contract.contract_ref;

-- Step 3: how far apart are the contracted, recognised and received amounts?
select
    (
        select sum(contract.total_value)
        from vl.commercial_contract as contract
        where contract.category_code = 'broadcast_rights'
    ) as contracted_value,
    (
        select sum(recognition.amount)
        from vl.v_contract_recognition as recognition
        where recognition.category_code = 'broadcast_rights'
            and recognition.period_id between 202601 and 202612
    ) as recognised_in_2026,
    (
        select sum(receipt.amount)
        from vl.receipt as receipt
        inner join vl.contract_instalment as instalment
            on instalment.instalment_id = receipt.instalment_id
        inner join vl.commercial_contract as contract
            on contract.contract_id = instalment.contract_id
        where contract.category_code = 'broadcast_rights'
            and receipt.received_on <= (
                select named_date.as_of_date
                from vl.named_date as named_date
                where named_date.date_code = 'SETTLEMENT'
            )
    ) as cash_received;

-- Answer: the same total, added up from one row per agreement
with contract_total as (
    select
        recognition.contract_id,
        min(recognition.period_id) as first_month,
        max(recognition.period_id) as last_month,
        sum(recognition.amount) as recognised_income
    from vl.v_contract_recognition as recognition
    where recognition.owner_id = 1
        and recognition.category_code = 'broadcast_rights'
        and recognition.period_id between 202601 and 202612
    group by recognition.contract_id
)
select
    min(contract_total.first_month) as first_month,
    max(contract_total.last_month) as last_month,
    sum(contract_total.recognised_income) as broadcast_income
from contract_total;
-- @end


-- =====================================================================
-- @exercise D07-Q02: Total club sponsorship, keeping every club
-- @kind: read
-- @order: sponsorship_income, club_id
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    coalesce(sum(income.amount), 0.00) as sponsorship_income
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code = 'club_sponsorship'
    and income.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by sponsorship_income, club.club_id;
-- @end

-- @overkill
-- Step 1: how many clubs are there before any join?
select count(*) as clubs_before_join
from vl.club as club;

-- Step 2: what does the left join do to the rows and to the clubs?
select
    count(*) as rows_after_join,
    count(distinct club.club_id) as different_clubs,
    count(distinct income.owner_id) as clubs_with_sponsorship
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code = 'club_sponsorship'
    and income.period_id between 202601 and 202612;

-- Step 3: who found nothing, and is there any agreement on file for them?
select
    club.club_id,
    club.club_name,
    (
        select count(*)
        from vl.commercial_contract as contract
        where contract.owner_id = club.club_id
    ) as agreements_on_file
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code = 'club_sponsorship'
    and income.period_id between 202601 and 202612
where income.owner_id is null
order by club.club_id;

-- Answer: the same list, with sponsorship at one row per club before the join
with sponsorship as (
    select
        recognition.owner_id as club_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
)
select
    club.club_id,
    club.club_name,
    coalesce(sponsorship.sponsorship_income, 0.00) as sponsorship_income
from vl.club as club
left join sponsorship
    on sponsorship.club_id = club.club_id
order by
    coalesce(sponsorship.sponsorship_income, 0.00),
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D07-Q03: Compare commercial streams by club
-- @kind: read
-- @order: club_name
-- =====================================================================

-- @standard
select
    club.club_id,
    club.club_name,
    coalesce(
        sum(income.amount) filter (where income.category_code = 'club_sponsorship'), 0.00
    ) as sponsorship_income,
    coalesce(
        sum(income.amount) filter (where income.category_code = 'merchandise'), 0.00
    ) as merchandise_income,
    coalesce(sum(income.amount), 0.00) as commercial_income,
    (
        select count(*)
        from vl.club_return as monthly
        where monthly.club_id = club.club_id
            and monthly.period_id between 202601 and 202612
            and monthly.return_status = 'missing'
    ) as missing_months
from vl.club as club
left join vl.v_income_recognised as income
    on income.owner_id = club.club_id
    and income.category_code in ('club_sponsorship', 'merchandise')
    and income.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by club.club_name;
-- @end

-- @overkill
-- Step 1: which income categories count as commercial, and where do they live?
select
    category.category_code,
    category.is_commercial,
    category.source_table
from vl.finance_category as category
where category.direction = 'income'
order by
    category.is_commercial desc,
    category.category_code;

-- Step 2: for one club, what would happen if I joined the two raw lists?
with sponsorship_row as (
    select
        recognition.owner_id as club_id,
        recognition.amount
    from vl.v_contract_recognition as recognition
    where recognition.owner_id = 101
        and recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
),
merchandise_row as (
    select
        monthly.club_id,
        monthly.amount
    from vl.club_monthly_income as monthly
    where monthly.club_id = 101
        and monthly.category_code = 'merchandise'
        and monthly.period_id between 202601 and 202612
)
select
    (
        select count(*)
        from sponsorship_row
    ) as sponsorship_rows,
    (
        select count(*)
        from merchandise_row
    ) as merchandise_rows,
    (
        select count(*)
        from sponsorship_row
        inner join merchandise_row
            on merchandise_row.club_id = sponsorship_row.club_id
    ) as rows_if_joined;

-- Step 3: once each stream is added up, is there one row per club?
with sponsorship as (
    select
        recognition.owner_id as club_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
),
merchandise as (
    select
        monthly.club_id,
        sum(monthly.amount) as merchandise_income
    from vl.club_monthly_income as monthly
    where monthly.category_code = 'merchandise'
        and monthly.period_id between 202601 and 202612
    group by monthly.club_id
)
select
    count(*) as rows_after_joins,
    count(distinct club.club_id) as different_clubs,
    count(sponsorship.club_id) as clubs_with_sponsorship,
    count(merchandise.club_id) as clubs_with_merchandise
from vl.club as club
left join sponsorship
    on sponsorship.club_id = club.club_id
left join merchandise
    on merchandise.club_id = club.club_id;

-- Step 4: do the two streams add up to the commercial total?
with figure as (
    select
        (
            select sum(recognition.amount)
            from vl.v_contract_recognition as recognition
            where recognition.category_code = 'club_sponsorship'
                and recognition.period_id between 202601 and 202612
        ) as sponsorship_income,
        (
            select sum(monthly.amount)
            from vl.club_monthly_income as monthly
            where monthly.category_code = 'merchandise'
                and monthly.period_id between 202601 and 202612
        ) as merchandise_income,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            inner join vl.finance_category as category
                on category.category_code = income.category_code
            where category.is_commercial
                and income.owner_id <> 1
                and income.period_id between 202601 and 202612
        ) as control_total
)
select
    figure.sponsorship_income,
    figure.merchandise_income,
    figure.control_total,
    figure.sponsorship_income + figure.merchandise_income - figure.control_total as difference
from figure;

-- Answer: the same comparison, joining three lists that each have one row per club
with sponsorship as (
    select
        recognition.owner_id as club_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code = 'club_sponsorship'
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
),
merchandise as (
    select
        monthly.club_id,
        sum(monthly.amount) as merchandise_income
    from vl.club_monthly_income as monthly
    where monthly.category_code = 'merchandise'
        and monthly.period_id between 202601 and 202612
    group by monthly.club_id
),
missing_return as (
    select
        monthly.club_id,
        count(*) as missing_months
    from vl.club_return as monthly
    where monthly.return_status = 'missing'
        and monthly.period_id between 202601 and 202612
    group by monthly.club_id
)
select
    club.club_id,
    club.club_name,
    coalesce(sponsorship.sponsorship_income, 0.00) as sponsorship_income,
    coalesce(merchandise.merchandise_income, 0.00) as merchandise_income,
    coalesce(sponsorship.sponsorship_income, 0.00)
        + coalesce(merchandise.merchandise_income, 0.00) as commercial_income,
    coalesce(missing_return.missing_months, 0) as missing_months
from vl.club as club
left join sponsorship
    on sponsorship.club_id = club.club_id
left join merchandise
    on merchandise.club_id = club.club_id
left join missing_return
    on missing_return.club_id = club.club_id
order by club.club_name;
-- @end


-- =====================================================================
-- @exercise D07-Q04: Find the leading commercial earners
-- @kind: read
-- @order: commercial_income desc, club_id
-- =====================================================================

-- @standard
with club_total as (
    select
        owner_id as club_id,
        sum(amount) as commercial_income
    from vl.v_income_recognised
    where category_code in ('club_sponsorship', 'merchandise')
        and period_id between 202601 and 202612
    group by owner_id
)
select
    club_total.club_id,
    club.club_name,
    club_total.commercial_income,
    (
        select max(every_club.commercial_income)
        from club_total as every_club
    ) - club_total.commercial_income as behind_leader
from club_total
inner join vl.club as club
    on club.club_id = club_total.club_id
order by club_total.commercial_income desc, club_total.club_id
limit 10;
-- @end

-- @overkill
-- Step 1: do any two clubs have the same total?
with club_total as (
    select
        income.owner_id as club_id,
        sum(income.amount) as commercial_income
    from vl.v_income_recognised as income
    where income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202601 and 202612
    group by income.owner_id
)
select
    count(*) as clubs,
    count(distinct club_total.commercial_income) as different_totals
from club_total;

-- Step 2: what is on either side of the cut, in 10th and 11th place?
select
    income.owner_id as club_id,
    sum(income.amount) as commercial_income
from vl.v_income_recognised as income
where income.category_code in ('club_sponsorship', 'merchandise')
    and income.period_id between 202601 and 202612
group by income.owner_id
order by commercial_income desc, club_id
limit 2 offset 9;

-- Step 3: is first place clear of second by the 15% rule?
with club_total as (
    select
        income.owner_id as club_id,
        sum(income.amount) as commercial_income
    from vl.v_income_recognised as income
    where income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202601 and 202612
    group by income.owner_id
),
top_two as (
    select club_total.commercial_income
    from club_total
    order by club_total.commercial_income desc, club_total.club_id
    limit 2
)
select
    max(top_two.commercial_income) as first_place,
    min(top_two.commercial_income) as second_place,
    round(max(top_two.commercial_income) * 0.85, 2) as clear_line,
    case
        when min(top_two.commercial_income) <= max(top_two.commercial_income) * 0.85
            then 'clear lead'
        else 'close'
    end as verdict
from top_two;

-- Step 4: could a missing return change the list?
select
    club.club_id,
    club.club_name,
    count(*) as missing_months,
    (
        select sum(income.amount)
        from vl.v_income_recognised as income
        where income.owner_id = club.club_id
            and income.category_code in ('club_sponsorship', 'merchandise')
            and income.period_id between 202601 and 202612
    ) as recorded_so_far
from vl.club_return as monthly
inner join vl.club as club
    on club.club_id = monthly.club_id
where monthly.return_status = 'missing'
    and monthly.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by club.club_id;

-- Answer: the same ten, choosing the streams by their commercial flag
with club_stream as (
    select
        income.owner_id as club_id,
        income.category_code,
        sum(income.amount) as stream_income
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where category.is_commercial
        and income.owner_id <> 1
        and income.period_id between 202601 and 202612
    group by
        income.owner_id,
        income.category_code
),
club_total as (
    select
        club_stream.club_id,
        sum(club_stream.stream_income) as commercial_income
    from club_stream
    group by club_stream.club_id
),
leader as (
    select max(club_total.commercial_income) as leader_income
    from club_total
)
select
    club_total.club_id,
    club.club_name,
    club_total.commercial_income,
    leader.leader_income - club_total.commercial_income as behind_leader
from club_total
cross join leader
inner join vl.club as club
    on club.club_id = club_total.club_id
order by
    club_total.commercial_income desc,
    club_total.club_id
limit 10;
-- @end


-- =====================================================================
-- @exercise D07-Q05: Show each stream as a share of the total
-- @kind: read
-- @order: sponsorship_pct nulls first, club_id
-- =====================================================================

-- @standard
with club_year as (
    select
        club.club_id,
        club.club_name,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'club_sponsorship'), 0.00
        ) as sponsorship_income,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'merchandise'), 0.00
        ) as merchandise_income,
        case
            when (
                select count(*)
                from vl.club_return as monthly
                where monthly.club_id = club.club_id
                    and monthly.period_id between 202501 and 202512
                    and monthly.return_status = 'missing'
            ) = 0 then coalesce(sum(income.amount), 0.00)
        end as commercial_income
    from vl.club as club
    left join vl.v_income_recognised as income
        on income.owner_id = club.club_id
        and income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202501 and 202512
    group by
        club.club_id,
        club.club_name
)
select
    club_id,
    club_name,
    commercial_income,
    round(100 * sponsorship_income / nullif(commercial_income, 0), 1) as sponsorship_pct,
    round(100 * merchandise_income / nullif(commercial_income, 0), 1) as merchandise_pct,
    case
        when commercial_income is null then 'Return missing'
        when commercial_income = 0 then 'No commercial income'
        else 'Complete'
    end as share_status
from club_year
order by sponsorship_pct nulls first, club_id;
-- @end

-- @overkill
-- Step 1: does the type of number change a division?
select
    1 / 3 as whole_number_division,
    round(1.0 / 3, 4) as decimal_division;

-- Step 2: which clubs did not send a normal return, and for how many months?
select
    club.club_id,
    club.club_name,
    monthly.return_status,
    count(*) as months
from vl.club_return as monthly
inner join vl.club as club
    on club.club_id = monthly.club_id
where monthly.period_id between 202501 and 202512
    and monthly.return_status <> 'submitted'
group by
    club.club_id,
    club.club_name,
    monthly.return_status
order by club.club_id;

-- Step 3: do the two shares add up to 100, before and after rounding?
with club_stream as (
    select
        income.owner_id as club_id,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'club_sponsorship'), 0.00
        ) as sponsorship_income,
        coalesce(
            sum(income.amount) filter (where income.category_code = 'merchandise'), 0.00
        ) as merchandise_income,
        sum(income.amount) as commercial_income
    from vl.v_income_recognised as income
    where income.category_code in ('club_sponsorship', 'merchandise')
        and income.period_id between 202501 and 202512
    group by income.owner_id
),
club_share as (
    select
        club_stream.club_id,
        100 * club_stream.sponsorship_income
            / nullif(club_stream.commercial_income, 0) as sponsorship_share,
        100 * club_stream.merchandise_income
            / nullif(club_stream.commercial_income, 0) as merchandise_share
    from club_stream
)
select
    count(*) as clubs_with_shares,
    round(min(club_share.sponsorship_share + club_share.merchandise_share), 6) as lowest_sum,
    round(max(club_share.sponsorship_share + club_share.merchandise_share), 6) as highest_sum,
    count(*) filter (
        where round(club_share.sponsorship_share, 1)
            + round(club_share.merchandise_share, 1) <> 100
    ) as clubs_off_after_rounding
from club_share;

-- Answer: the same shares, from one row per club and stream
with club_stream as (
    select
        income.owner_id as club_id,
        income.category_code,
        sum(income.amount) as stream_income
    from vl.v_income_recognised as income
    inner join vl.finance_category as category
        on category.category_code = income.category_code
    where category.is_commercial
        and income.owner_id <> 1
        and income.period_id between 202501 and 202512
    group by
        income.owner_id,
        income.category_code
),
missing_return as (
    select
        monthly.club_id,
        count(*) as missing_months
    from vl.club_return as monthly
    where monthly.return_status = 'missing'
        and monthly.period_id between 202501 and 202512
    group by monthly.club_id
),
club_year as (
    select
        club.club_id,
        club.club_name,
        coalesce(sponsorship.stream_income, 0.00) as sponsorship_income,
        coalesce(merchandise.stream_income, 0.00) as merchandise_income,
        case
            when missing_return.club_id is null
                then coalesce(sponsorship.stream_income, 0.00)
                    + coalesce(merchandise.stream_income, 0.00)
        end as commercial_income
    from vl.club as club
    left join club_stream as sponsorship
        on sponsorship.club_id = club.club_id
        and sponsorship.category_code = 'club_sponsorship'
    left join club_stream as merchandise
        on merchandise.club_id = club.club_id
        and merchandise.category_code = 'merchandise'
    left join missing_return
        on missing_return.club_id = club.club_id
)
select
    club_year.club_id,
    club_year.club_name,
    club_year.commercial_income,
    round(
        100 * club_year.sponsorship_income / nullif(club_year.commercial_income, 0), 1
    ) as sponsorship_pct,
    round(
        100 * club_year.merchandise_income / nullif(club_year.commercial_income, 0), 1
    ) as merchandise_pct,
    case
        when club_year.commercial_income is null then 'Return missing'
        when club_year.commercial_income = 0 then 'No commercial income'
        else 'Complete'
    end as share_status
from club_year
order by
    sponsorship_pct nulls first,
    club_year.club_id;
-- @end
