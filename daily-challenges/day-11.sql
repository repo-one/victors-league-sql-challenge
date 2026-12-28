-- @day: 11
-- @title: Broadcasting distributions
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 11: Broadcasting distributions
--
-- Lesson: daily-challenges/day-11.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D11-Q01: Inspect the broadcast agreements
-- @kind: read
-- @order: contract_ref
-- =====================================================================

-- @standard
select
    contract.contract_ref,
    partner.partner_name as broadcaster,
    rights_owner.entity_name as rights_owner,
    contract.signed_on,
    contract.start_date,
    contract.end_date,
    (
        extract(year from contract.end_date) * 12 + extract(month from contract.end_date)
        - extract(year from contract.start_date) * 12 - extract(month from contract.start_date)
        + 1
    )::integer as term_months,
    contract.total_value as contracted_value
from vl.commercial_contract as contract
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
inner join vl.entity as rights_owner
    on rights_owner.entity_id = contract.owner_id
where contract.category_code = 'broadcast_rights'
    and contract.signed_on <= (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    )
order by contract.contract_ref;
-- @end

-- @overkill
-- Step 1: how many agreements are there, and what are they worth, before any join?
select
    count(*) as agreements,
    sum(contract.total_value) as contracted_value
from vl.commercial_contract as contract
where contract.category_code = 'broadcast_rights';

-- Step 2: do the two joins lose or repeat an agreement?
select
    count(*) as rows_after_joins,
    count(distinct contract.contract_id) as different_agreements,
    count(distinct contract.owner_id) as different_owners,
    sum(contract.total_value) as contracted_value
from vl.commercial_contract as contract
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
inner join vl.entity as rights_owner
    on rights_owner.entity_id = contract.owner_id
where contract.category_code = 'broadcast_rights';

-- Step 3: does every broadcaster have an agreement, and of which kind?
select
    partner.partner_name,
    count(contract.contract_id) as agreements,
    count(*) filter (where contract.category_code = 'broadcast_rights') as broadcast_agreements
from vl.business_partner as partner
left join vl.commercial_contract as contract
    on contract.partner_id = partner.partner_id
where partner.partner_type = 'broadcaster'
group by
    partner.partner_id,
    partner.partner_name
order by partner.partner_id;

-- Answer: the same register, with the months listed and then counted
with agreement_month as (
    select
        contract.contract_id,
        calendar.month_start
    from vl.commercial_contract as contract
    cross join generate_series(contract.start_date, contract.end_date, interval '1 month')
        as calendar (month_start)
    where contract.category_code = 'broadcast_rights'
),
term as (
    select
        agreement_month.contract_id,
        count(*) as term_months
    from agreement_month
    group by agreement_month.contract_id
)
select
    contract.contract_ref,
    partner.partner_name as broadcaster,
    rights_owner.entity_name as rights_owner,
    contract.signed_on,
    contract.start_date,
    contract.end_date,
    term.term_months,
    contract.total_value as contracted_value
from vl.commercial_contract as contract
inner join term
    on term.contract_id = contract.contract_id
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id
inner join vl.entity as rights_owner
    on rights_owner.entity_id = contract.owner_id
where contract.signed_on <= (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'SETTLEMENT'
)
order by contract.contract_ref;
-- @end


-- =====================================================================
-- @exercise D11-Q02: Total broadcast income by agreement
-- @kind: read
-- @order: contract_ref
-- =====================================================================

-- @standard
with recognised as (
    select
        contract_id,
        count(*) as months_recognised,
        sum(amount) as recognised_income
    from vl.v_contract_recognition
    where close_date <= (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    )
    group by contract_id
),
received as (
    select
        instalment.contract_id,
        count(*) as receipt_count,
        sum(receipt.amount) as cash_received
    from vl.receipt as receipt
    inner join vl.contract_instalment as instalment
        on instalment.instalment_id = receipt.instalment_id
    where receipt.received_on <= (
        select as_of_date
        from vl.named_date
        where date_code = 'SETTLEMENT'
    )
    group by instalment.contract_id
)
select
    contract.contract_ref,
    coalesce(recognised.months_recognised, 0) as months_recognised,
    coalesce(recognised.recognised_income, 0.00) as recognised_income,
    coalesce(received.receipt_count, 0) as receipt_count,
    coalesce(received.cash_received, 0.00) as cash_received
from vl.commercial_contract as contract
left join recognised
    on recognised.contract_id = contract.contract_id
left join received
    on received.contract_id = contract.contract_id
where contract.category_code = 'broadcast_rights'
order by contract.contract_ref;
-- @end

-- @overkill
-- Step 1: how many rows does each source hold, and how many would a direct join make?
select
    contract.contract_ref,
    count(distinct recognition.period_id) as recognition_rows,
    count(distinct receipt.receipt_id) as receipt_rows,
    count(*) as rows_if_joined
from vl.commercial_contract as contract
inner join vl.v_contract_recognition as recognition
    on recognition.contract_id = contract.contract_id
    and recognition.close_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
inner join vl.contract_instalment as instalment
    on instalment.contract_id = contract.contract_id
inner join vl.receipt as receipt
    on receipt.instalment_id = instalment.instalment_id
    and receipt.received_on <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
where contract.category_code = 'broadcast_rights'
group by
    contract.contract_id,
    contract.contract_ref
order by contract.contract_ref;

-- Step 2: what totals should the two columns reach, by routes that skip my joins?
select
    (
        select sum(income.amount)
        from vl.v_income_recognised as income
        where income.owner_id = 1
            and income.category_code = 'broadcast_rights'
            and income.recognised_on <= (
                select named_date.as_of_date
                from vl.named_date as named_date
                where named_date.date_code = 'SETTLEMENT'
            )
    ) as recognised_control,
    (
        select sum(receipt.amount)
        from vl.receipt as receipt
        inner join vl.business_partner as partner
            on partner.partner_id = receipt.partner_id
        where partner.partner_type = 'broadcaster'
            and receipt.received_on <= (
                select named_date.as_of_date
                from vl.named_date as named_date
                where named_date.date_code = 'SETTLEMENT'
            )
    ) as received_control;

-- Answer: the same figures, looked up one agreement at a time
select
    contract.contract_ref,
    (
        select count(*)
        from vl.v_contract_recognition as recognition
        where recognition.contract_id = contract.contract_id
            and recognition.close_date <= cut_off.as_of_date
    ) as months_recognised,
    (
        select coalesce(sum(recognition.amount), 0.00)
        from vl.v_contract_recognition as recognition
        where recognition.contract_id = contract.contract_id
            and recognition.close_date <= cut_off.as_of_date
    ) as recognised_income,
    (
        select count(*)
        from vl.receipt as receipt
        inner join vl.contract_instalment as instalment
            on instalment.instalment_id = receipt.instalment_id
        where instalment.contract_id = contract.contract_id
            and receipt.received_on <= cut_off.as_of_date
    ) as receipt_count,
    (
        select coalesce(sum(receipt.amount), 0.00)
        from vl.receipt as receipt
        inner join vl.contract_instalment as instalment
            on instalment.instalment_id = receipt.instalment_id
        where instalment.contract_id = contract.contract_id
            and receipt.received_on <= cut_off.as_of_date
    ) as cash_received
from vl.commercial_contract as contract
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
where contract.category_code = 'broadcast_rights'
order by contract.contract_ref;
-- @end


-- =====================================================================
-- @exercise D11-Q03: Separate late payments from those not yet due
-- @kind: read
-- @order: due_date, invoice_ref
-- =====================================================================

-- @standard
with cut_off as (
    select as_of_date
    from vl.named_date
    where date_code = 'SETTLEMENT'
),
received as (
    select
        receipt.instalment_id,
        sum(receipt.amount) as received_to_date
    from vl.receipt as receipt
    cross join cut_off
    where receipt.received_on <= cut_off.as_of_date
    group by receipt.instalment_id
)
select
    instalment.invoice_ref,
    instalment.issued_on,
    instalment.due_date,
    instalment.amount as instalment_amount,
    coalesce(received.received_to_date, 0.00) as received_to_date,
    instalment.amount - coalesce(received.received_to_date, 0.00) as outstanding,
    case
        when instalment.due_date <= cut_off.as_of_date then 'overdue'
        else 'open'
    end as payment_status
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
cross join cut_off
left join received
    on received.instalment_id = instalment.instalment_id
where contract.category_code = 'broadcast_rights'
    and instalment.amount > coalesce(received.received_to_date, 0.00)
order by instalment.due_date, instalment.invoice_ref;
-- @end

-- @overkill
-- Step 1: how many receipts does each instalment have?
with receipt_count as (
    select
        instalment.instalment_id,
        (
            select count(*)
            from vl.receipt as receipt
            where receipt.instalment_id = instalment.instalment_id
                and receipt.received_on <= cut_off.as_of_date
        ) as receipts
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    inner join vl.named_date as cut_off
        on cut_off.date_code = 'SETTLEMENT'
    where contract.category_code = 'broadcast_rights'
)
select
    receipt_count.receipts,
    count(*) as instalments
from receipt_count
group by receipt_count.receipts
order by receipt_count.receipts;

-- Step 2: does the whole schedule split into received, overdue and open?
with balance as (
    select
        instalment.due_date,
        instalment.amount as instalment_amount,
        cut_off.as_of_date,
        (
            select coalesce(sum(receipt.amount), 0.00)
            from vl.receipt as receipt
            where receipt.instalment_id = instalment.instalment_id
                and receipt.received_on <= cut_off.as_of_date
        ) as received_to_date
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    inner join vl.named_date as cut_off
        on cut_off.date_code = 'SETTLEMENT'
    where contract.category_code = 'broadcast_rights'
)
select
    sum(balance.instalment_amount) as scheduled,
    sum(balance.received_to_date) as received,
    sum(balance.instalment_amount - balance.received_to_date) filter (
        where balance.due_date <= balance.as_of_date
    ) as overdue,
    sum(balance.instalment_amount - balance.received_to_date) filter (
        where balance.due_date > balance.as_of_date
    ) as open_balance
from balance;

-- Step 3: of the instalments not yet due, how many has the league invoiced?
select
    case
        when instalment.issued_on is null then 'not yet invoiced'
        else 'invoiced'
    end as invoice_status,
    count(*) as instalments,
    min(instalment.due_date) as first_due,
    max(instalment.due_date) as last_due,
    sum(instalment.amount) as scheduled_amount
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
where contract.category_code = 'broadcast_rights'
    and instalment.due_date > (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
group by invoice_status
order by first_due;

-- Answer: the same list, from one balance for every instalment
with balance as (
    select
        instalment.invoice_ref,
        instalment.issued_on,
        instalment.due_date,
        instalment.amount as instalment_amount,
        cut_off.as_of_date,
        (
            select coalesce(sum(receipt.amount), 0.00)
            from vl.receipt as receipt
            where receipt.instalment_id = instalment.instalment_id
                and receipt.received_on <= cut_off.as_of_date
        ) as received_to_date
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    inner join vl.named_date as cut_off
        on cut_off.date_code = 'SETTLEMENT'
    where contract.category_code = 'broadcast_rights'
)
select
    balance.invoice_ref,
    balance.issued_on,
    balance.due_date,
    balance.instalment_amount,
    balance.received_to_date,
    balance.instalment_amount - balance.received_to_date as outstanding,
    case
        when balance.due_date <= balance.as_of_date then 'overdue'
        else 'open'
    end as payment_status
from balance
where balance.instalment_amount - balance.received_to_date > 0
order by
    balance.due_date,
    balance.invoice_ref;
-- @end


-- =====================================================================
-- @exercise D11-Q04: Share out the broadcast distribution
-- @kind: read
-- @order: allocated_amount desc, club_id
-- =====================================================================

-- @standard
with pool as (
    select
        policy.pool_amount,
        policy.pool_amount * policy.equal_share_pct / 100 as equal_pot,
        policy.pool_amount * policy.merit_share_pct / 100 as merit_pot,
        count(*) as clubs,
        sum(standing.points) as all_points
    from vl.broadcast_policy as policy
    inner join vl.v_group_standing as standing
        on standing.season_id = policy.season_id
    group by
        policy.pool_amount,
        policy.equal_share_pct,
        policy.merit_share_pct
),
exact as (
    select
        standing.club_id,
        standing.points,
        pool.equal_pot / pool.clubs
            + pool.merit_pot * standing.points / pool.all_points as exact_share
    from vl.v_group_standing as standing
    cross join pool
),
cut_down as (
    select
        club_id,
        points,
        trunc(exact_share, 2) as whole_pence,
        row_number() over (
            order by
                exact_share - trunc(exact_share, 2) desc,
                club_id
        ) as penny_order
    from exact
),
spare as (
    select (pool.pool_amount - sum(cut_down.whole_pence)) * 100 as spare_pennies
    from cut_down
    cross join pool
    group by pool.pool_amount
),
allocated as (
    select
        cut_down.club_id,
        cut_down.points,
        cut_down.whole_pence
            + case when cut_down.penny_order <= spare.spare_pennies then 0.01 else 0.00 end
            as allocated_amount
    from cut_down
    cross join spare
),
posted as (
    select
        receiver_id as club_id,
        sum(amount) as posted_amount
    from vl.internal_transfer
    where transfer_type = 'broadcast_distribution'
    group by receiver_id
)
select
    club.club_id,
    club.club_name,
    allocated.points,
    allocated.allocated_amount,
    coalesce(posted.posted_amount, 0.00) as posted_amount,
    allocated.allocated_amount - coalesce(posted.posted_amount, 0.00) as difference
from allocated
inner join vl.club as club
    on club.club_id = allocated.club_id
left join posted
    on posted.club_id = allocated.club_id
order by allocated.allocated_amount desc, club.club_id;
-- @end

-- @overkill
-- Step 1: what is being shared, and what is one point worth?
select
    policy.pool_amount,
    round(policy.pool_amount * policy.equal_share_pct / 100, 2) as equal_pot,
    round(policy.pool_amount * policy.merit_share_pct / 100, 2) as merit_pot,
    count(*) as clubs,
    sum(standing.points) as all_points,
    round(policy.pool_amount * policy.merit_share_pct / 100 / sum(standing.points), 6)
        as value_of_a_point
from vl.broadcast_policy as policy
inner join vl.v_group_standing as standing
    on standing.season_id = policy.season_id
group by
    policy.pool_amount,
    policy.equal_share_pct,
    policy.merit_share_pct;

-- Step 2: what does the prepared view give for each points total, and who gets a spare penny?
select
    allocation.points,
    count(*) as clubs,
    allocation.equal_share_unrounded + allocation.merit_share_unrounded as exact_share,
    count(*) filter (where allocation.received_residual_penny) as clubs_with_spare_penny,
    min(allocation.allocated_amount) as lowest_allocation,
    max(allocation.allocated_amount) as highest_allocation
from vl.v_broadcast_allocation as allocation
group by
    allocation.points,
    allocation.equal_share_unrounded,
    allocation.merit_share_unrounded
order by allocation.points desc;

-- Step 3: which way of rounding adds up to the pool?
select
    policy.pool_amount,
    sum(round(allocation.equal_share_unrounded + allocation.merit_share_unrounded, 2))
        as each_rounded,
    sum(trunc(allocation.equal_share_unrounded + allocation.merit_share_unrounded, 2))
        as each_cut_down,
    sum(allocation.allocated_amount) as with_spare_pennies
from vl.v_broadcast_allocation as allocation
inner join vl.broadcast_policy as policy
    on policy.season_id = allocation.season_id
group by policy.pool_amount;

-- Step 4: what was posted, when, and to how many clubs?
select
    transfer.recognised_on,
    transfer.paid_on,
    count(*) as transfers,
    count(distinct transfer.receiver_id) as different_clubs,
    sum(transfer.amount) as posted_amount
from vl.internal_transfer as transfer
where transfer.transfer_type = 'broadcast_distribution'
group by
    transfer.recognised_on,
    transfer.paid_on
order by transfer.recognised_on;

-- Answer: the same shares, worked out in whole pennies
with pool as (
    select
        cast(policy.pool_amount * 100 as bigint) as pool_pence,
        cast(policy.pool_amount * policy.equal_share_pct as bigint) as equal_pence,
        cast(policy.pool_amount * policy.merit_share_pct as bigint) as merit_pence,
        count(*) as clubs,
        sum(standing.points) as all_points
    from vl.broadcast_policy as policy
    inner join vl.v_group_standing as standing
        on standing.season_id = policy.season_id
    group by
        policy.pool_amount,
        policy.equal_share_pct,
        policy.merit_share_pct
),
fraction as (
    select
        standing.club_id,
        standing.points,
        pool.equal_pence * pool.all_points
            + pool.merit_pence * standing.points * pool.clubs as top_number,
        pool.clubs * pool.all_points as bottom_number
    from vl.v_group_standing as standing
    cross join pool
),
divided as (
    select
        fraction.club_id,
        fraction.points,
        fraction.top_number / fraction.bottom_number as whole_pennies,
        fraction.top_number % fraction.bottom_number as left_over
    from fraction
),
queue as (
    select
        divided.club_id,
        divided.points,
        divided.whole_pennies,
        row_number() over (
            order by
                divided.left_over desc,
                divided.club_id
        ) as penny_order
    from divided
),
allocated as (
    select
        queue.club_id,
        queue.points,
        queue.whole_pennies
            + case
                when queue.penny_order <= pool.pool_pence - (
                    select sum(divided.whole_pennies)
                    from divided
                ) then 1
                else 0
            end as pennies
    from queue
    cross join pool
)
select
    club.club_id,
    club.club_name,
    allocated.points,
    round(allocated.pennies / 100.0, 2) as allocated_amount,
    coalesce(transfer.amount, 0.00) as posted_amount,
    round(allocated.pennies / 100.0, 2) - coalesce(transfer.amount, 0.00) as difference
from allocated
inner join vl.club as club
    on club.club_id = allocated.club_id
left join vl.internal_transfer as transfer
    on transfer.receiver_id = allocated.club_id
    and transfer.transfer_type = 'broadcast_distribution'
order by
    allocated_amount desc,
    club.club_id;
-- @end


-- =====================================================================
-- @exercise D11-Q05: Reconcile contracted, due, recognised and received
-- @kind: read
-- @order: agreement, with the total line last
-- =====================================================================

-- @standard
with contracted as (
    select
        contract_id,
        contract_ref,
        total_value as contracted_value
    from vl.commercial_contract
    where category_code = 'broadcast_rights'
        and signed_on <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
),
recognised as (
    select
        contract_id,
        sum(amount) as recognised_to_date
    from vl.v_contract_recognition
    where category_code = 'broadcast_rights'
        and close_date <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
    group by contract_id
),
due as (
    select
        instalment.contract_id,
        sum(instalment.amount) as due_to_date
    from vl.contract_instalment as instalment
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    where contract.category_code = 'broadcast_rights'
        and instalment.due_date <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
    group by instalment.contract_id
),
received as (
    select
        instalment.contract_id,
        sum(receipt.amount) as received_to_date
    from vl.receipt as receipt
    inner join vl.contract_instalment as instalment
        on instalment.instalment_id = receipt.instalment_id
    inner join vl.commercial_contract as contract
        on contract.contract_id = instalment.contract_id
    where contract.category_code = 'broadcast_rights'
        and receipt.received_on <= (
            select as_of_date
            from vl.named_date
            where date_code = 'SETTLEMENT'
        )
    group by instalment.contract_id
),
combined as (
    select
        contracted.contract_ref,
        contracted.contracted_value,
        coalesce(recognised.recognised_to_date, 0.00) as recognised_to_date,
        coalesce(due.due_to_date, 0.00) as due_to_date,
        coalesce(received.received_to_date, 0.00) as received_to_date
    from contracted
    left join recognised
        on recognised.contract_id = contracted.contract_id
    left join due
        on due.contract_id = contracted.contract_id
    left join received
        on received.contract_id = contracted.contract_id
),
report_line as (
    select
        1 as line_order,
        contract_ref as agreement,
        contracted_value,
        recognised_to_date,
        due_to_date,
        received_to_date
    from combined
    union all
    select
        2 as line_order,
        'All agreements' as agreement,
        sum(contracted_value) as contracted_value,
        sum(recognised_to_date) as recognised_to_date,
        sum(due_to_date) as due_to_date,
        sum(received_to_date) as received_to_date
    from combined
)
select
    agreement,
    contracted_value,
    recognised_to_date,
    due_to_date,
    received_to_date,
    contracted_value - recognised_to_date as contracted_less_recognised,
    recognised_to_date - due_to_date as recognised_less_due,
    due_to_date - received_to_date as due_less_received
from report_line
order by line_order, agreement;
-- @end

-- @overkill
-- Step 1: contracted less recognised - which agreements have months still to come?
with recognised as (
    select
        recognition.contract_id,
        count(*) as months_recognised,
        sum(recognition.amount) as recognised_to_date
    from vl.v_contract_recognition as recognition
    where recognition.close_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by recognition.contract_id
),
term as (
    select
        contract.contract_id,
        contract.contract_ref,
        contract.total_value,
        (
            extract(year from contract.end_date) * 12 + extract(month from contract.end_date)
            - extract(year from contract.start_date) * 12 - extract(month from contract.start_date)
            + 1
        )::integer as term_months
    from vl.commercial_contract as contract
    where contract.category_code = 'broadcast_rights'
)
select
    term.contract_ref,
    term.term_months,
    recognised.months_recognised,
    term.term_months - recognised.months_recognised as months_to_come,
    term.total_value - recognised.recognised_to_date as contracted_less_recognised
from term
inner join recognised
    on recognised.contract_id = term.contract_id
where term.total_value > recognised.recognised_to_date
order by term.contract_ref;

-- Step 2: recognised less due - which agreements differ, and what is still to fall due?
with recognised as (
    select
        recognition.contract_id,
        sum(recognition.amount) as recognised_to_date
    from vl.v_contract_recognition as recognition
    where recognition.close_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by recognition.contract_id
),
due as (
    select
        instalment.contract_id,
        sum(instalment.amount) as due_to_date
    from vl.contract_instalment as instalment
    where instalment.due_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by instalment.contract_id
)
select
    contract.contract_ref,
    contract.end_date,
    recognised.recognised_to_date - due.due_to_date as recognised_less_due,
    instalment.invoice_ref,
    instalment.due_date,
    instalment.amount as instalment_amount
from vl.commercial_contract as contract
inner join recognised
    on recognised.contract_id = contract.contract_id
inner join due
    on due.contract_id = contract.contract_id
inner join vl.contract_instalment as instalment
    on instalment.contract_id = contract.contract_id
where contract.category_code = 'broadcast_rights'
    and recognised.recognised_to_date <> due.due_to_date
    and instalment.due_date > (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
order by
    instalment.due_date,
    instalment.invoice_ref;

-- Step 3: due less received - which instalments have fallen due and are short?
with received as (
    select
        receipt.instalment_id,
        sum(receipt.amount) as received_to_date
    from vl.receipt as receipt
    where receipt.received_on <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    group by receipt.instalment_id
)
select
    instalment.invoice_ref,
    instalment.due_date,
    instalment.amount as instalment_amount,
    coalesce(received.received_to_date, 0.00) as received_to_date,
    instalment.amount - coalesce(received.received_to_date, 0.00) as due_less_received
from vl.contract_instalment as instalment
inner join vl.commercial_contract as contract
    on contract.contract_id = instalment.contract_id
left join received
    on received.instalment_id = instalment.instalment_id
where contract.category_code = 'broadcast_rights'
    and instalment.due_date <= (
        select named_date.as_of_date
        from vl.named_date as named_date
        where named_date.date_code = 'SETTLEMENT'
    )
    and instalment.amount > coalesce(received.received_to_date, 0.00)
order by
    instalment.due_date,
    instalment.invoice_ref;

-- Answer: the same report, stacking the four sources instead of joining them
with cut_off as (
    select named_date.as_of_date
    from vl.named_date as named_date
    where named_date.date_code = 'SETTLEMENT'
),
source_row as (
    select
        'contracted' as measure,
        contract.contract_id,
        contract.total_value as amount
    from vl.commercial_contract as contract
    cross join cut_off
    where contract.signed_on <= cut_off.as_of_date
    union all
    select
        'recognised' as measure,
        recognition.contract_id,
        recognition.amount
    from vl.v_contract_recognition as recognition
    cross join cut_off
    where recognition.close_date <= cut_off.as_of_date
    union all
    select
        'due' as measure,
        instalment.contract_id,
        instalment.amount
    from vl.contract_instalment as instalment
    cross join cut_off
    where instalment.due_date <= cut_off.as_of_date
    union all
    select
        'received' as measure,
        instalment.contract_id,
        receipt.amount
    from vl.receipt as receipt
    inner join vl.contract_instalment as instalment
        on instalment.instalment_id = receipt.instalment_id
    cross join cut_off
    where receipt.received_on <= cut_off.as_of_date
),
agreement_total as (
    select
        contract.contract_ref,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'contracted'), 0.00
        ) as contracted_value,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'recognised'), 0.00
        ) as recognised_to_date,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'due'), 0.00
        ) as due_to_date,
        coalesce(
            sum(source_row.amount) filter (where source_row.measure = 'received'), 0.00
        ) as received_to_date
    from source_row
    inner join vl.commercial_contract as contract
        on contract.contract_id = source_row.contract_id
    where contract.category_code = 'broadcast_rights'
    group by contract.contract_ref
),
report_line as (
    select
        1 as line_order,
        agreement_total.contract_ref as agreement,
        agreement_total.contracted_value,
        agreement_total.recognised_to_date,
        agreement_total.due_to_date,
        agreement_total.received_to_date
    from agreement_total
    union all
    select
        2 as line_order,
        'All agreements' as agreement,
        sum(agreement_total.contracted_value) as contracted_value,
        sum(agreement_total.recognised_to_date) as recognised_to_date,
        sum(agreement_total.due_to_date) as due_to_date,
        sum(agreement_total.received_to_date) as received_to_date
    from agreement_total
)
select
    report_line.agreement,
    report_line.contracted_value,
    report_line.recognised_to_date,
    report_line.due_to_date,
    report_line.received_to_date,
    report_line.contracted_value - report_line.recognised_to_date as contracted_less_recognised,
    report_line.recognised_to_date - report_line.due_to_date as recognised_less_due,
    report_line.due_to_date - report_line.received_to_date as due_less_received
from report_line
order by
    report_line.line_order,
    report_line.agreement;
-- @end
