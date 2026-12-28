-- @day: 12
-- @title: Sponsorship timing
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 12: Sponsorship timing
--
-- Lesson: daily-challenges/day-12.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D12-Q01: List active sponsors on a date
-- @kind: read
-- @order: end_date, contract_ref
-- =====================================================================

-- @standard
with report_date as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    contract.start_date,
    contract.end_date,
    contract.end_date - report_date.as_of_date as days_left
from vl.commercial_contract as contract
cross join report_date
inner join vl.business_partner as sponsor
    on sponsor.partner_id = contract.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = contract.owner_id
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and report_date.as_of_date between contract.start_date and contract.end_date
order by
    contract.end_date,
    contract.contract_ref;
-- @end

-- @overkill
-- Step 1: how much does the rule for the last day change the count?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    count(*) filter (
        where report_date.as_of_date between contract.start_date and contract.end_date
    ) as active_on_date,
    count(*) filter (
        where report_date.as_of_date >= contract.start_date
            and report_date.as_of_date < contract.end_date
    ) as active_if_end_excluded,
    count(*) filter (
        where report_date.as_of_date + 1 between contract.start_date and contract.end_date
    ) as active_next_day
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship');

-- Step 2: which agreement has its last day on the report date?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    contract.start_date,
    contract.end_date,
    contract.end_date + 1 as first_day_without
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and contract.end_date = report_date.as_of_date
order by contract.contract_ref;

-- Step 3: how many different sponsors and recipients are behind the active agreements?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    count(*) as active_agreements,
    count(distinct contract.partner_id) as different_sponsors,
    count(distinct contract.owner_id) as different_recipients
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and report_date.as_of_date between contract.start_date and contract.end_date;

-- Answer: the same list, choosing companies by type and testing each end of the term
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    contract.start_date,
    contract.end_date,
    contract.end_date - report_date.as_of_date as days_left
from vl.commercial_contract as contract
cross join report_date
inner join vl.business_partner as sponsor
    on sponsor.partner_id = contract.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = contract.owner_id
where sponsor.partner_type = 'sponsor'
    and contract.start_date <= report_date.as_of_date
    and contract.end_date >= report_date.as_of_date
order by
    contract.end_date,
    contract.contract_ref;
-- @end


-- =====================================================================
-- @exercise D12-Q02: Separate expired and future agreements
-- @kind: read
-- @order: agreement_status desc, contract_ref
-- =====================================================================

-- @standard
with report_date as (
    select as_of_date
    from vl.named_date
    where date_code = 'NOV_CLOSE'
),
dated_agreement as (
    select
        contract.contract_ref,
        contract.partner_id,
        contract.owner_id,
        contract.signed_on,
        contract.start_date,
        contract.end_date,
        case
            when contract.end_date < report_date.as_of_date then 'expired'
            when contract.start_date > report_date.as_of_date then 'future'
            else 'active'
        end as agreement_status
    from vl.commercial_contract as contract
    cross join report_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
)
select
    dated_agreement.agreement_status,
    dated_agreement.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    dated_agreement.signed_on,
    dated_agreement.start_date,
    dated_agreement.end_date
from dated_agreement
inner join vl.business_partner as sponsor
    on sponsor.partner_id = dated_agreement.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = dated_agreement.owner_id
where dated_agreement.agreement_status <> 'active'
order by
    dated_agreement.agreement_status desc,
    dated_agreement.contract_ref;
-- @end

-- @overkill
-- Step 1: do active, expired and future add up to the whole list?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
status_count as (
    select
        count(*) as all_agreements,
        count(*) filter (
            where report_date.as_of_date between contract.start_date and contract.end_date
        ) as active,
        count(*) filter (where contract.end_date < report_date.as_of_date) as expired,
        count(*) filter (where contract.start_date > report_date.as_of_date) as future
    from vl.commercial_contract as contract
    cross join report_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
)
select
    status_count.all_agreements,
    status_count.active,
    status_count.expired,
    status_count.future,
    status_count.all_agreements
        - status_count.active
        - status_count.expired
        - status_count.future as left_over
from status_count;

-- Step 2: were the future agreements already signed on the report date?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
)
select
    contract.contract_ref,
    contract.signed_on,
    contract.start_date,
    report_date.as_of_date - contract.signed_on as days_since_signing,
    contract.start_date - report_date.as_of_date as days_until_start
from vl.commercial_contract as contract
cross join report_date
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and contract.start_date > report_date.as_of_date
order by contract.contract_ref;

-- Step 3: which expired agreements have no active one between the same two parties?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
sponsorship as (
    select
        contract.contract_ref,
        contract.partner_id,
        contract.owner_id,
        contract.start_date,
        contract.end_date,
        report_date.as_of_date
    from vl.commercial_contract as contract
    cross join report_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
)
select
    expired.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    expired.end_date
from sponsorship as expired
inner join vl.business_partner as sponsor
    on sponsor.partner_id = expired.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = expired.owner_id
left join sponsorship as active
    on active.partner_id = expired.partner_id
    and active.owner_id = expired.owner_id
    and active.as_of_date between active.start_date and active.end_date
where expired.end_date < expired.as_of_date
    and active.contract_ref is null
order by expired.contract_ref;

-- Answer: the same list, built from two separate questions
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
sponsorship as (
    select
        contract.contract_ref,
        sponsor.partner_name as sponsor_name,
        recipient.entity_name as paid_to,
        contract.signed_on,
        contract.start_date,
        contract.end_date
    from vl.commercial_contract as contract
    inner join vl.business_partner as sponsor
        on sponsor.partner_id = contract.partner_id
    inner join vl.entity as recipient
        on recipient.entity_id = contract.owner_id
    where sponsor.partner_type = 'sponsor'
),
not_active as (
    select
        'expired' as agreement_status,
        sponsorship.*
    from sponsorship
    cross join report_date
    where sponsorship.end_date < report_date.as_of_date
    union all
    select
        'future' as agreement_status,
        sponsorship.*
    from sponsorship
    cross join report_date
    where sponsorship.start_date > report_date.as_of_date
)
select
    not_active.agreement_status,
    not_active.contract_ref,
    not_active.sponsor_name,
    not_active.paid_to,
    not_active.signed_on,
    not_active.start_date,
    not_active.end_date
from not_active
order by
    not_active.agreement_status desc,
    not_active.contract_ref;
-- @end


-- =====================================================================
-- @exercise D12-Q03: Show sponsorship income by month
-- @kind: read
-- @order: income_month
-- =====================================================================

-- @standard
select
    date_trunc('month', recognised_on)::date as income_month,
    coalesce(sum(amount) filter (where owner_id = 1), 0.00) as league_income,
    coalesce(sum(amount) filter (where owner_id = 101), 0.00) as roten_income
from vl.v_income_recognised
where owner_id in (1, 101)
    and category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and recognised_on between date '2026-01-01' and date '2026-12-31'
group by date_trunc('month', recognised_on)::date
order by income_month;
-- @end

-- @overkill
-- Step 1: what does date_trunc do to each closing date in 2026?
select
    period.period_id,
    period.period_end,
    period.close_date,
    period.period_end - period.close_date as days_early,
    date_trunc('month', period.close_date)::date as income_month
from vl.reporting_period as period
where period.close_date between date '2026-01-01' and date '2026-12-31'
order by period.close_date desc;

-- Step 2: do the months add up to the year, by a second route?
with by_date as (
    select
        income.owner_id,
        count(distinct date_trunc('month', income.recognised_on)) as months_with_income,
        sum(income.amount) as total_of_months
    from vl.v_income_recognised as income
    where income.owner_id in (1, 101)
        and income.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and income.recognised_on between date '2026-01-01' and date '2026-12-31'
    group by income.owner_id
),
by_agreement as (
    select
        recognition.owner_id,
        sum(recognition.amount) as year_total
    from vl.v_contract_recognition as recognition
    where recognition.owner_id in (1, 101)
        and recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.owner_id
)
select
    recipient.entity_name,
    by_date.months_with_income,
    by_date.total_of_months,
    by_agreement.year_total,
    by_date.total_of_months - by_agreement.year_total as difference
from by_date
inner join by_agreement
    on by_agreement.owner_id = by_date.owner_id
inner join vl.entity as recipient
    on recipient.entity_id = by_date.owner_id
order by by_date.owner_id;

-- Answer: the same months, starting from the calendar
with month_income as (
    select
        recognition.owner_id,
        recognition.period_id,
        sum(recognition.amount) as sponsorship_income
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    group by
        recognition.owner_id,
        recognition.period_id
)
select
    period.period_start as income_month,
    coalesce(league.sponsorship_income, 0.00) as league_income,
    coalesce(roten.sponsorship_income, 0.00) as roten_income
from vl.reporting_period as period
left join month_income as league
    on league.period_id = period.period_id
    and league.owner_id = 1
left join month_income as roten
    on roten.period_id = period.period_id
    and roten.owner_id = 101
where period.financial_year = 2026
order by period.period_start;
-- @end


-- =====================================================================
-- @exercise D12-Q04: Find the highest-value sponsors
-- @kind: read
-- @order: recognised_in_2026 desc, sponsor_name
-- =====================================================================

-- @standard
with income_in_year as (
    select
        contract_id,
        sum(amount) as recognised_in_2026
    from vl.v_contract_recognition
    where category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and period_id between 202601 and 202612
    group by contract_id
),
agreement as (
    select
        contract.contract_id,
        contract.partner_id,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
)
select
    sponsor.partner_name as sponsor_name,
    count(*) as agreements,
    sum(agreement.total_value) as contracted_value,
    round(sum(agreement.total_value * 12 / agreement.term_months), 2) as annual_value,
    sum(income_in_year.recognised_in_2026) as recognised_in_2026
from income_in_year
inner join agreement
    on agreement.contract_id = income_in_year.contract_id
inner join vl.business_partner as sponsor
    on sponsor.partner_id = agreement.partner_id
group by
    sponsor.partner_id,
    sponsor.partner_name
order by
    recognised_in_2026 desc,
    sponsor_name
limit 10;
-- @end

-- @overkill
-- Step 1: what are the three values of each agreement under the shared framework?
with agreement as (
    select
        contract.contract_id,
        contract.contract_ref,
        contract.partner_id,
        contract.owner_id,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
    where contract.framework_ref = 'FW-2025-01'
)
select
    agreement.contract_ref,
    sponsor.partner_name as sponsor_name,
    recipient.entity_name as paid_to,
    agreement.term_months,
    agreement.total_value as contracted_value,
    round(agreement.total_value * 12 / agreement.term_months, 2) as annual_value,
    (
        select sum(recognition.amount)
        from vl.v_contract_recognition as recognition
        where recognition.contract_id = agreement.contract_id
            and recognition.period_id between 202601 and 202612
    ) as recognised_in_2026
from agreement
inner join vl.business_partner as sponsor
    on sponsor.partner_id = agreement.partner_id
inner join vl.entity as recipient
    on recipient.entity_id = agreement.owner_id
order by agreement.contract_ref;

-- Step 2: how does the ranking change with the definition of value?
with income_in_year as (
    select
        recognition.contract_id,
        sum(recognition.amount) as recognised_in_2026
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.contract_id
),
agreement as (
    select
        contract.contract_id,
        contract.partner_id,
        contract.framework_ref,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
),
sponsor_value as (
    select
        agreement.partner_id,
        count(agreement.framework_ref) as framework_agreements,
        sum(agreement.total_value) as contracted_value,
        sum(agreement.total_value * 12 / agreement.term_months) as annual_value,
        sum(income_in_year.recognised_in_2026) as recognised_in_2026
    from income_in_year
    inner join agreement
        on agreement.contract_id = income_in_year.contract_id
    group by agreement.partner_id
),
ranked as (
    select
        sponsor_value.partner_id,
        sponsor_value.framework_agreements,
        rank() over (order by sponsor_value.contracted_value desc) as contracted_rank,
        rank() over (order by round(sponsor_value.annual_value, 2) desc) as annual_rank,
        rank() over (order by sponsor_value.recognised_in_2026 desc) as recognised_rank
    from sponsor_value
)
select
    sponsor.partner_name as sponsor_name,
    ranked.contracted_rank,
    ranked.annual_rank,
    ranked.recognised_rank
from ranked
inner join vl.business_partner as sponsor
    on sponsor.partner_id = ranked.partner_id
where ranked.contracted_rank <= 3
    or ranked.annual_rank <= 3
    or ranked.recognised_rank <= 3
    or ranked.framework_agreements > 0
order by
    ranked.recognised_rank,
    sponsor.partner_name;

-- Step 3: does the income of all sponsors add up to the reporting view?
with sponsor_income as (
    select
        recognition.partner_id,
        sum(recognition.amount) as recognised_in_2026
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.partner_id
),
figure as (
    select
        count(*) as sponsors,
        sum(sponsor_income.recognised_in_2026) as total_of_sponsors,
        (
            select sum(income.amount)
            from vl.v_income_recognised as income
            where income.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
                and income.period_id between 202601 and 202612
        ) as control_total
    from sponsor_income
)
select
    figure.sponsors,
    figure.total_of_sponsors,
    figure.control_total,
    figure.total_of_sponsors - figure.control_total as difference
from figure;

-- Answer: the same ten, from two lists with one row per sponsor
with agreement as (
    select
        contract.partner_id,
        contract.total_value,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and contract.start_date <= date '2026-12-31'
        and contract.end_date >= date '2026-01-01'
),
sponsor_value as (
    select
        agreement.partner_id,
        count(*) as agreements,
        sum(agreement.total_value) as contracted_value,
        round(sum(agreement.total_value * 12 / agreement.term_months), 2) as annual_value
    from agreement
    group by agreement.partner_id
),
sponsor_income as (
    select
        recognition.partner_id,
        sum(recognition.amount) as recognised_in_2026
    from vl.v_contract_recognition as recognition
    where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
        and recognition.period_id between 202601 and 202612
    group by recognition.partner_id
)
select
    sponsor.partner_name as sponsor_name,
    sponsor_value.agreements,
    sponsor_value.contracted_value,
    sponsor_value.annual_value,
    sponsor_income.recognised_in_2026
from sponsor_value
inner join sponsor_income
    on sponsor_income.partner_id = sponsor_value.partner_id
inner join vl.business_partner as sponsor
    on sponsor.partner_id = sponsor_value.partner_id
order by
    sponsor_income.recognised_in_2026 desc,
    sponsor.partner_name
limit 10;
-- @end


-- =====================================================================
-- @exercise D12-Q05: Estimate next quarter's sponsorship
-- @kind: read
-- @order: income_month, recipient_type
-- =====================================================================

-- @standard
with signed_agreement as (
    select
        contract.contract_id,
        recipient.entity_type as recipient_type,
        report_date.as_of_date as signed_by
    from vl.commercial_contract as contract
    inner join vl.entity as recipient
        on recipient.entity_id = contract.owner_id
    inner join vl.named_date as report_date
        on report_date.date_code = 'NOV_CLOSE'
        and contract.signed_on <= report_date.as_of_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
),
month_income as (
    select
        recognition.period_id,
        signed_agreement.recipient_type,
        signed_agreement.signed_by,
        count(*) as agreements,
        sum(recognition.amount) as expected_income
    from signed_agreement
    inner join vl.v_contract_recognition as recognition
        on recognition.contract_id = signed_agreement.contract_id
    where recognition.period_id between 202701 and 202703
    group by
        recognition.period_id,
        signed_agreement.recipient_type,
        signed_agreement.signed_by
),
month_due as (
    select
        date_trunc('month', instalment.due_date)::date as due_month,
        signed_agreement.recipient_type,
        sum(instalment.amount) as amount_due
    from signed_agreement
    inner join vl.contract_instalment as instalment
        on instalment.contract_id = signed_agreement.contract_id
    where instalment.due_date between date '2027-01-01' and date '2027-03-31'
    group by
        date_trunc('month', instalment.due_date)::date,
        signed_agreement.recipient_type
)
select
    period.period_start as income_month,
    period.period_status,
    month_income.recipient_type,
    month_income.agreements,
    month_income.expected_income,
    coalesce(month_due.amount_due, 0.00) as amount_due,
    month_income.signed_by,
    'No renewals or early endings' as assumption
from month_income
inner join vl.reporting_period as period
    on period.period_id = month_income.period_id
left join month_due
    on month_due.due_month = period.period_start
    and month_due.recipient_type = month_income.recipient_type
order by
    period.period_start,
    month_income.recipient_type;
-- @end

-- @overkill
-- Step 1: how does next quarter compare with this one?
select
    date_trunc('quarter', period.period_start)::date as quarter_start,
    period.period_status,
    count(distinct recognition.contract_id) as agreements,
    sum(recognition.amount) as sponsorship_income
from vl.v_contract_recognition as recognition
inner join vl.reporting_period as period
    on period.period_id = recognition.period_id
where recognition.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and period.period_start between date '2026-10-01' and date '2027-03-31'
group by
    date_trunc('quarter', period.period_start)::date,
    period.period_status
order by quarter_start;

-- Step 2: which payments due next quarter belong to an agreement that has ended?
select
    contract.contract_ref,
    contract.end_date,
    instalment.invoice_ref,
    instalment.due_date,
    instalment.amount
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and instalment.due_date between date '2027-01-01' and date '2027-03-31'
    and contract.end_date < date '2027-01-01'
order by
    instalment.due_date,
    instalment.invoice_ref;

-- Step 3: how punctual were the payments due in 2026, as known on the report date?
with report_date as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'NOV_CLOSE'
),
banked as (
    select
        receipt.instalment_id,
        sum(receipt.amount) as amount_received,
        max(receipt.received_on) as last_received_on
    from vl.receipt as receipt
    cross join report_date
    where receipt.received_on <= report_date.as_of_date
    group by receipt.instalment_id
)
select
    count(*) as instalments_due,
    count(*) filter (
        where banked.amount_received = instalment.amount
            and banked.last_received_on <= instalment.due_date
    ) as paid_by_due_date,
    count(*) filter (
        where banked.amount_received = instalment.amount
            and banked.last_received_on > instalment.due_date
    ) as paid_late,
    count(*) filter (
        where coalesce(banked.amount_received, 0.00) < instalment.amount
    ) as not_fully_paid,
    sum(instalment.amount - coalesce(banked.amount_received, 0.00)) as amount_overdue,
    round(
        avg(banked.last_received_on - instalment.due_date) filter (
            where banked.amount_received = instalment.amount
                and banked.last_received_on > instalment.due_date
        ), 1
    ) as average_days_late
from vl.contract_instalment as instalment
cross join report_date
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
left join banked
    on banked.instalment_id = instalment.instalment_id
where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
    and instalment.due_date between date '2026-01-01' and report_date.as_of_date;

-- Answer: the same forecast, working out each month from the signed terms
with signed_agreement as (
    select
        contract.contract_id,
        contract.start_date,
        contract.end_date,
        contract.total_value,
        recipient.entity_type as recipient_type,
        report_date.as_of_date as signed_by,
        12 * (extract(year from contract.end_date) - extract(year from contract.start_date))
            + extract(month from contract.end_date)
            - extract(month from contract.start_date)
            + 1 as term_months
    from vl.commercial_contract as contract
    inner join vl.entity as recipient
        on recipient.entity_id = contract.owner_id
    inner join vl.named_date as report_date
        on report_date.date_code = 'NOV_CLOSE'
        and contract.signed_on <= report_date.as_of_date
    where contract.category_code in ('title_sponsorship', 'commercial_partnership', 'club_sponsorship')
),
agreement_month as (
    select
        period.period_start,
        signed_agreement.recipient_type,
        signed_agreement.signed_by,
        signed_agreement.total_value,
        signed_agreement.term_months,
        12 * (extract(year from period.period_start) - extract(year from signed_agreement.start_date))
            + extract(month from period.period_start)
            - extract(month from signed_agreement.start_date)
            + 1 as month_no
    from signed_agreement
    inner join vl.reporting_period as period
        on period.period_start between signed_agreement.start_date and signed_agreement.end_date
    where period.period_start between date '2027-01-01' and date '2027-03-31'
),
forecast_line as (
    select
        agreement_month.period_start,
        agreement_month.recipient_type,
        agreement_month.signed_by,
        'income' as line_type,
        round(agreement_month.total_value * agreement_month.month_no / agreement_month.term_months, 2)
            - round(agreement_month.total_value * (agreement_month.month_no - 1) / agreement_month.term_months, 2) as amount
    from agreement_month
    union all
    select
        date_trunc('month', instalment.due_date)::date as period_start,
        signed_agreement.recipient_type,
        signed_agreement.signed_by,
        'due' as line_type,
        instalment.amount
    from signed_agreement
    inner join vl.contract_instalment as instalment
        on instalment.contract_id = signed_agreement.contract_id
    where instalment.due_date between date '2027-01-01' and date '2027-03-31'
)
select
    forecast_line.period_start as income_month,
    period.period_status,
    forecast_line.recipient_type,
    count(*) filter (where forecast_line.line_type = 'income') as agreements,
    sum(forecast_line.amount) filter (where forecast_line.line_type = 'income') as expected_income,
    coalesce(sum(forecast_line.amount) filter (where forecast_line.line_type = 'due'), 0.00) as amount_due,
    forecast_line.signed_by,
    'No renewals or early endings' as assumption
from forecast_line
inner join vl.reporting_period as period
    on period.period_start = forecast_line.period_start
group by
    forecast_line.period_start,
    period.period_status,
    forecast_line.recipient_type,
    forecast_line.signed_by
order by
    forecast_line.period_start,
    forecast_line.recipient_type;
-- @end
