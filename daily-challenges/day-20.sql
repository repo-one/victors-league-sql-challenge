-- @day: 20
-- @title: Prepare the payments
-- @format: 1

-- =====================================================================
-- Day 20: Prepare the payments
--
-- This is a simulation inside a teaching database. There is no bank and
-- no real money. A "payment" is a row that a function records.
--
-- D20-Q01 and Q02 only read. D20-Q03, Q04 and Q05 write, and every write
-- sits between begin and rollback. Each exercise is complete in itself,
-- and the settlement tables are empty again when it ends.
--
-- Some statements in D20-Q03 fail on purpose. The comment above each one
-- gives the error code to expect. Run D20-Q03 one statement at a time,
-- with SQL Editor > Execute SQL query. If you get stuck after an error,
-- run this on its own: rollback;
-- =====================================================================


-- =====================================================================
-- @exercise D20-Q01: Prepare the payment schedule
-- @kind: read
-- @order: club_id
-- =====================================================================

-- @standard
select
    entitlement.club_id,
    club.club_name as payee,
    ruleset.ruleset_ref,
    cut_off.as_of_date as calculation_date,
    entitlement.gross_amount as calculated_gross,
    round(entitlement.adjustment_amount, 2) as adjustment_amount,
    entitlement.net_amount as calculated_net,
    pool.approved_amount - sum(entitlement.net_amount) over (
        order by entitlement.club_id
    ) as pool_left
from vl.v_club_entitlement as entitlement
inner join vl.club as club
    on club.club_id = entitlement.club_id
inner join vl.prize_ruleset as ruleset
    on ruleset.ruleset_id = entitlement.ruleset_id
inner join vl.prize_pool as pool
    on pool.season_id = entitlement.season_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
order by entitlement.club_id;
-- @end

-- @overkill
-- Step 1: are the rules and the pool approved, and is every match played?
select
    ruleset.ruleset_ref,
    ruleset.status as ruleset_status,
    pool.pool_status,
    pool.approved_amount as pool_limit,
    headroom.funding_headroom,
    (
        select count(*)
        from vl.fixture as fixture
        where fixture.fixture_status = 'scheduled'
    ) as matches_left
from vl.prize_ruleset as ruleset
inner join vl.prize_pool as pool
    on pool.season_id = ruleset.season_id
inner join vl.v_funding_headroom as headroom
    on headroom.season_id = ruleset.season_id;

-- Step 2: does every eligible club appear once, with something to pay?
select
    count(*) as eligible_entries,
    count(entitlement.club_id) as rows_with_entitlement,
    count(distinct entitlement.club_id) as different_payees,
    count(*) filter (where entitlement.net_amount > 0) as amounts_above_zero
from vl.season_entry as entry
left join vl.v_club_entitlement as entitlement
    on entitlement.season_id = entry.season_id
    and entitlement.club_id = entry.club_id
where entry.entry_status = 'eligible';

-- Step 3: which adjustments are in the schedule, and which must wait?
select
    adjustment.adjustment_ref,
    club.club_name,
    adjustment.amount,
    adjustment.status as adjustment_status,
    case
        when adjustment.status = 'approved' then 'in the schedule'
        else 'left out'
    end as treatment
from vl.prize_adjustment as adjustment
inner join vl.club as club
    on club.club_id = adjustment.club_id
order by adjustment.adjustment_ref;

-- Step 4: does the total fit the pool, and is there enough cash?
select
    sum(entitlement.net_amount) as calculated_total,
    pool.approved_amount as pool_limit,
    pool.approved_amount - sum(entitlement.net_amount) as pool_left,
    headroom.funding_headroom,
    headroom.funding_headroom - sum(entitlement.net_amount) as headroom_left
from vl.v_club_entitlement as entitlement
inner join vl.prize_pool as pool
    on pool.season_id = entitlement.season_id
inner join vl.v_funding_headroom as headroom
    on headroom.season_id = entitlement.season_id
group by
    pool.approved_amount,
    headroom.funding_headroom;

-- Answer: the same schedule, built from the entry list, the awards and the adjustments
with award as (
    select
        component.season_id,
        component.ruleset_id,
        component.club_id,
        sum(component.amount) as gross_amount
    from vl.v_entitlement_component as component
    group by
        component.season_id,
        component.ruleset_id,
        component.club_id
),
adjustment_total as (
    select
        adjustment.season_id,
        adjustment.club_id,
        sum(adjustment.amount) as adjustment_amount
    from vl.prize_adjustment as adjustment
    where adjustment.status = 'approved'
    group by
        adjustment.season_id,
        adjustment.club_id
),
schedule as (
    select
        entry.season_id,
        entry.club_id,
        award.ruleset_id,
        award.gross_amount,
        coalesce(adjustment_total.adjustment_amount, 0.00) as adjustment_amount,
        award.gross_amount + coalesce(adjustment_total.adjustment_amount, 0.00) as net_amount
    from vl.season_entry as entry
    left join award
        on award.season_id = entry.season_id
        and award.club_id = entry.club_id
    left join adjustment_total
        on adjustment_total.season_id = entry.season_id
        and adjustment_total.club_id = entry.club_id
    where entry.entry_status = 'eligible'
)
select
    schedule.club_id,
    club.club_name as payee,
    ruleset.ruleset_ref,
    cut_off.as_of_date as calculation_date,
    schedule.gross_amount as calculated_gross,
    schedule.adjustment_amount,
    schedule.net_amount as calculated_net,
    pool.approved_amount - sum(schedule.net_amount) over (
        order by schedule.club_id
    ) as pool_left
from schedule
inner join vl.club as club
    on club.club_id = schedule.club_id
left join vl.prize_ruleset as ruleset
    on ruleset.ruleset_id = schedule.ruleset_id
inner join vl.prize_pool as pool
    on pool.season_id = schedule.season_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
order by schedule.club_id;
-- @end


-- =====================================================================
-- @exercise D20-Q02: Find outstanding and partial payments
-- @kind: read
-- @order: outstanding_amount desc, club_id
-- =====================================================================

-- @standard
select
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    obligation.net_amount as practice_amount,
    count(payment.payment_ref) as payments_made,
    coalesce(sum(payment.amount), 0.00) as paid_amount,
    case
        when obligation.approved_on is null then 0.00
        else obligation.net_amount - coalesce(sum(payment.amount), 0.00)
    end as outstanding_amount,
    case
        when obligation.approved_on is null then 'not approved'
        when count(payment.payment_ref) = 0 then 'approved, unpaid'
        when sum(payment.amount) < obligation.net_amount then 'part paid'
        else 'paid'
    end as payment_state
from vl_practice.obligation as obligation
inner join vl.club as club
    on club.club_id = obligation.club_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
left join vl_practice.payment as payment
    on payment.obligation_id = obligation.obligation_id
    and payment.paid_on <= cut_off.as_of_date
group by
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    obligation.net_amount
order by outstanding_amount desc, obligation.club_id;
-- @end

-- @overkill
-- Step 1: what was left after each payment, and which payments count at the cut-off?
select
    payment.payment_ref,
    payment.paid_on,
    payment.amount,
    obligation.net_amount - sum(payment.amount) over (
        partition by payment.obligation_id
        order by payment.instalment_no
    ) as balance_after,
    case
        when payment.paid_on <= cut_off.as_of_date then 'counts'
        else 'after the cut-off'
    end as at_cut_off
from vl_practice.payment as payment
inner join vl_practice.obligation as obligation
    on obligation.obligation_id = payment.obligation_id
inner join vl.named_date as cut_off
    on cut_off.date_code = 'SETTLEMENT'
order by payment.payment_ref;

-- Step 2: even with every payment counted, is a club overpaid or paid without approval?
with paid as (
    select
        payment.obligation_id,
        sum(payment.amount) as paid_amount
    from vl_practice.payment as payment
    group by payment.obligation_id
)
select
    count(*) as obligations,
    count(paid.obligation_id) as obligations_with_payment,
    count(*) filter (where paid.paid_amount > obligation.net_amount) as overpaid,
    count(*) filter (
        where paid.paid_amount > 0
            and obligation.approved_on is null
    ) as paid_without_approval
from vl_practice.obligation as obligation
left join paid
    on paid.obligation_id = obligation.obligation_id;

-- Step 3: what should the outstanding column add up to, by a route with no join?
select
    control.not_approved_total,
    control.approved_total,
    control.paid_total,
    control.approved_total - control.paid_total as outstanding_total
from (
    select
        (
            select sum(obligation.net_amount)
            from vl_practice.obligation as obligation
            where obligation.approved_on is null
        ) as not_approved_total,
        (
            select sum(obligation.net_amount)
            from vl_practice.obligation as obligation
            where obligation.approved_on is not null
        ) as approved_total,
        (
            select sum(payment.amount)
            from vl_practice.payment as payment
            where payment.paid_on <= (
                select dates.as_of_date
                from vl.named_date as dates
                where dates.date_code = 'SETTLEMENT'
            )
        ) as paid_total
) as control;

-- Answer: stack what is owed and what is paid, then add up each club once
with movement as (
    select
        obligation.obligation_id,
        obligation.net_amount as owed,
        0.00 as paid,
        0 as payment_rows
    from vl_practice.obligation as obligation
    union all
    select
        payment.obligation_id,
        0.00 as owed,
        payment.amount as paid,
        1 as payment_rows
    from vl_practice.payment as payment
    where payment.paid_on <= (
        select dates.as_of_date
        from vl.named_date as dates
        where dates.date_code = 'SETTLEMENT'
    )
),
balance as (
    select
        movement.obligation_id,
        sum(movement.owed) as practice_amount,
        sum(movement.payment_rows) as payments_made,
        sum(movement.paid) as paid_amount
    from movement
    group by movement.obligation_id
)
select
    obligation.club_id,
    club.club_name,
    obligation.approved_on,
    balance.practice_amount,
    balance.payments_made,
    balance.paid_amount,
    case
        when obligation.approved_on is null then 0.00
        else balance.practice_amount - balance.paid_amount
    end as outstanding_amount,
    case
        when obligation.approved_on is null then 'not approved'
        when balance.payments_made = 0 then 'approved, unpaid'
        when balance.paid_amount < balance.practice_amount then 'part paid'
        else 'paid'
    end as payment_state
from balance
inner join vl_practice.obligation as obligation
    on obligation.obligation_id = balance.obligation_id
inner join vl.club as club
    on club.club_id = obligation.club_id
order by
    outstanding_amount desc,
    obligation.club_id;
-- @end


-- =====================================================================
-- @exercise D20-Q03: Test the payment controls
-- @kind: control
-- @transaction: rollback
-- =====================================================================

-- @standard
begin;

-- Step 1: propose a practice batch
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

-- Step 2: a repeat of the same proposal changes nothing
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

savepoint batch_proposed;

-- Missing approval. Expect error VL100: a proposed batch cannot be paid
-- @expect-error: VL100
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer');

rollback to savepoint batch_proposed;

-- Altered amount: someone adds one pound to club 101 after the proposal
update vl.settlement_obligation
set gross_amount = gross_amount + 1.00,
    net_amount = net_amount + 1.00
where club_id = 101;

-- Expect error VL101: the frozen amount no longer matches the calculation
-- @expect-error: VL101
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

rollback to savepoint batch_proposed;

-- Over the limit: make the pool one penny smaller than the batch
update vl.prize_pool
set approved_amount = (select sum(net_amount) from vl.settlement_obligation) - 0.01
where pool_id = 1;

-- Expect error VL102: the batch is over the approved pool
-- @expect-error: VL102
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

rollback to savepoint batch_proposed;

-- Step 3: with the changes undone, a second person can approve
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

-- Step 4: pay club 101 a first instalment
select outcome, payee_count, total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer');

-- Step 5: a repeat of the same instalment pays nothing
select outcome, payee_count, total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer');

-- Answer: what the refusals and repeats left in the batch
select
    batch_status,
    (select count(*) from vl.settlement_obligation) as obligations,
    (select sum(net_amount) from vl.settlement_obligation) as approved_amount,
    (select count(*) from vl.settlement_payment) as payments,
    (select sum(amount) from vl.settlement_payment) as paid_amount,
    (select count(*) from vl.settlement_event) as events
from vl.settlement_batch
where batch_ref = 'VL2026-PRACTICE';

rollback;
-- @end

-- @overkill
begin;

-- Step 1: propose a practice batch
select proposal.outcome, proposal.payee_count, proposal.total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as proposal;

savepoint batch_proposed;

-- Expect error VL105: the person who proposed the batch cannot approve it
-- @expect-error: VL105
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as approval;

rollback to savepoint batch_proposed;

-- Too little cash: take ten million pounds out of the organiser's opening cash
update vl.opening_cash
set amount = amount - 10000000.00
where entity_id = 1;

-- Expect error VL103: the batch is over the available cash
-- @expect-error: VL103
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

rollback to savepoint batch_proposed;

-- Step 2: with the cash back, a second person can approve
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

savepoint batch_approved;

-- Expect error VL105: the payment date is one day before the approval
-- @expect-error: VL105
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-27', 'Payments Officer') as settlement;

rollback to savepoint batch_approved;

-- Expect error VL102: one penny more than club 101 is owed
-- @expect-error: VL102
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 3100000.01, date '2026-12-28', 'Payments Officer') as instalment;

rollback to savepoint batch_approved;

-- Step 3: pay club 101 a first instalment
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer') as instalment;

savepoint instalment_paid;

-- Expect error VL104: the same instalment number with another amount
-- @expect-error: VL104
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 200000.00, date '2026-12-28', 'Payments Officer') as instalment;

rollback to savepoint instalment_paid;

-- Step 4: which actions did the audit trail keep?
select
    event.event_type,
    event.event_on,
    event.actor,
    event.detail
from vl.settlement_event as event
order by event.event_id;

-- Answer: what the refusals left in the batch
select
    batch.batch_status,
    (select count(*) from vl.settlement_obligation as obligation) as obligations,
    (select sum(obligation.net_amount) from vl.settlement_obligation as obligation) as approved_amount,
    (select count(*) from vl.settlement_payment as payment) as payments,
    (select sum(payment.amount) from vl.settlement_payment as payment) as paid_amount,
    (select count(*) from vl.settlement_event as event) as events
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-PRACTICE';

rollback;
-- @end

-- @check
select
    (select count(*) from vl.settlement_batch) as batches,
    (select count(*) from vl.settlement_obligation) as obligations,
    (select count(*) from vl.settlement_payment) as payments,
    (select coalesce(sum(amount), 0.00) from vl.settlement_payment) as paid_amount,
    (select count(*) from vl.settlement_event) as events,
    (select approved_amount from vl.prize_pool) as pool_limit,
    (select amount from vl.opening_cash where entity_id = 1) as organiser_opening_cash;
-- @end


-- =====================================================================
-- @exercise D20-Q04: Make the practice payments
-- @kind: write
-- @transaction: rollback
-- =====================================================================

-- @standard
begin;

-- Step 1: propose. The calculated amounts are frozen into a batch
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

-- Step 2: approve, as a second person
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

-- Step 3: pay every outstanding balance in the batch
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer');

-- Answer: the payment register, while the transaction is open
select
    payment.payment_ref,
    club.club_name,
    payment.instalment_no,
    payment.paid_on,
    obligation.net_amount as approved_amount,
    payment.amount as paid_amount,
    obligation.obligation_status
from vl.settlement_payment as payment
inner join vl.settlement_obligation as obligation
    on obligation.obligation_id = payment.obligation_id
inner join vl.club as club
    on club.club_id = obligation.club_id
order by payment.payment_ref;

rollback;
-- @end

-- @overkill
-- Step 1: is there a batch or a payment before I start?
select
    (select count(*) from vl.settlement_batch as batch) as batches,
    (select count(*) from vl.settlement_payment as payment) as payments;

begin;

-- Step 2: propose
select proposal.outcome, proposal.payee_count, proposal.total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as proposal;

-- Step 3: approve, as a second person
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

-- Step 4: pay every outstanding balance in the batch
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 5: what happens if someone runs the payment again?
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 6: do the statuses and the audit trail tell the same story?
select
    batch.batch_status,
    batch.proposed_by,
    batch.approved_by,
    (
        select count(*)
        from vl.settlement_obligation as obligation
        where obligation.batch_id = batch.batch_id
            and obligation.obligation_status = 'paid'
    ) as obligations_paid,
    (
        select count(*)
        from vl.settlement_event as event
        where event.batch_id = batch.batch_id
            and event.event_type = 'paid'
    ) as paid_events
from vl.settlement_batch as batch
where batch.batch_ref = 'VL2026-PRACTICE';

-- Answer: start from who should be paid, then look for each expected reference
with expected as (
    select
        entitlement.club_id,
        concat('VL2026-PRACTICE-', entitlement.club_id, '-01') as payment_ref
    from vl.v_club_entitlement as entitlement
)
select
    expected.payment_ref,
    club.club_name,
    payment.instalment_no,
    payment.paid_on,
    obligation.net_amount as approved_amount,
    payment.amount as paid_amount,
    obligation.obligation_status
from expected
inner join vl.club as club
    on club.club_id = expected.club_id
left join vl.settlement_obligation as obligation
    on obligation.club_id = expected.club_id
left join vl.settlement_payment as payment
    on payment.payment_ref = expected.payment_ref
order by expected.payment_ref;

rollback;
-- @end

-- @check
select
    (select count(*) from vl.settlement_batch where batch_status = 'paid') as batches_paid,
    (select count(*) from vl.settlement_obligation where obligation_status = 'paid') as obligations_paid,
    (select count(*) from vl.settlement_payment) as payments,
    (select coalesce(sum(amount), 0.00) from vl.settlement_payment) as paid_amount,
    (select count(*) from vl.settlement_event) as events;
-- @end


-- =====================================================================
-- @exercise D20-Q05: Reconcile proposed, approved and paid
-- @kind: write
-- @transaction: rollback
-- =====================================================================

-- @standard
begin;

-- Step 1: propose
select outcome, payee_count, total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst');

-- Step 2: approve, as a second person
select outcome, payee_count, total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director');

-- Step 3: pay every outstanding balance in the batch
select outcome, payee_count, total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer');

-- Step 4: the pool, the amount in each state, and what is left over
with total as (
    select
        (select approved_amount from vl.prize_pool) as pool_limit,
        (select sum(net_amount) from vl.v_club_entitlement) as calculated_amount,
        (select sum(net_amount) from vl.settlement_obligation) as proposed_amount,
        (
            select sum(net_amount)
            from vl.settlement_obligation
            where obligation_status in ('approved', 'partially_paid', 'paid')
        ) as approved_amount,
        (select sum(amount) from vl.settlement_payment) as paid_amount
)
select
    pool_limit,
    calculated_amount,
    proposed_amount,
    approved_amount,
    paid_amount,
    pool_limit - approved_amount as left_over
from total;

-- Answer: four comparisons that should each end on 0.00
with total as (
    select
        (select sum(net_amount) from vl.v_club_entitlement) as calculated_amount,
        (select sum(amount) from vl.settlement_obligation_component) as frozen_awards,
        (select sum(amount) from vl.prize_adjustment where status = 'approved') as adjustments,
        (select sum(net_amount) from vl.settlement_obligation) as proposed_amount,
        (
            select coalesce(sum(net_amount), 0.00)
            from vl.settlement_obligation
            where obligation_status in ('approved', 'partially_paid', 'paid')
        ) as approved_amount,
        (select coalesce(sum(amount), 0.00) from vl.settlement_payment) as paid_amount
)
select
    1 as check_no,
    'calculated against proposed' as comparison,
    calculated_amount as first_amount,
    proposed_amount as second_amount,
    calculated_amount - proposed_amount as difference
from total
union all
select
    2 as check_no,
    'awards plus adjustments against proposed' as comparison,
    frozen_awards + adjustments as first_amount,
    proposed_amount as second_amount,
    frozen_awards + adjustments - proposed_amount as difference
from total
union all
select
    3 as check_no,
    'proposed against approved' as comparison,
    proposed_amount as first_amount,
    approved_amount as second_amount,
    proposed_amount - approved_amount as difference
from total
union all
select
    4 as check_no,
    'approved against paid' as comparison,
    approved_amount as first_amount,
    paid_amount as second_amount,
    approved_amount - paid_amount as difference
from total
order by check_no;

rollback;
-- @end

-- @overkill
begin;

-- Step 1: propose
select proposal.outcome, proposal.payee_count, proposal.total_amount
from vl.propose_settlement('VL2026-PRACTICE', date '2026-12-28', 'Settlement Analyst') as proposal;

-- Step 2: approve, as a second person
select approval.outcome, approval.payee_count, approval.total_amount
from vl.approve_settlement('VL2026-PRACTICE', date '2026-12-28', 'Finance Director') as approval;

-- Step 3: pay one instalment only, to stop halfway
select instalment.outcome, instalment.payee_count, instalment.total_amount
from vl.pay_obligation('VL2026-PRACTICE', 101, 1, 100000.50, date '2026-12-28', 'Payments Officer') as instalment;

-- Step 4: halfway, do the open balances explain the gap between approved and paid?
with club_balance as (
    select
        obligation.club_id,
        obligation.net_amount as approved_amount,
        coalesce(sum(payment.amount), 0.00) as paid_amount
    from vl.settlement_obligation as obligation
    left join vl.settlement_payment as payment
        on payment.obligation_id = obligation.obligation_id
    group by
        obligation.club_id,
        obligation.net_amount
)
select
    sum(club_balance.approved_amount) as approved_amount,
    sum(club_balance.paid_amount) as paid_amount,
    sum(club_balance.approved_amount) - sum(club_balance.paid_amount) as gap,
    count(*) filter (
        where club_balance.approved_amount > club_balance.paid_amount
    ) as clubs_with_balance,
    sum(club_balance.approved_amount - club_balance.paid_amount) filter (
        where club_balance.approved_amount > club_balance.paid_amount
    ) as balances_total
from club_balance;

-- Step 5: pay every balance that is still open
select settlement.outcome, settlement.payee_count, settlement.total_amount
from vl.settle_batch('VL2026-PRACTICE', date '2026-12-28', 'Payments Officer') as settlement;

-- Step 6: does every club agree on its own, not only the totals?
with paid as (
    select
        payment.obligation_id,
        count(*) as payments,
        sum(payment.amount) as paid_amount
    from vl.settlement_payment as payment
    group by payment.obligation_id
)
select
    count(*) as clubs_checked,
    sum(paid.payments) as payments,
    count(*) filter (where paid.payments > 1) as clubs_with_two_payments,
    count(*) filter (
        where paid.paid_amount is distinct from obligation.net_amount
    ) as clubs_that_differ
from vl.settlement_obligation as obligation
left join paid
    on paid.obligation_id = obligation.obligation_id;

-- Answer: the same four comparisons, with every amount brought to one row per club first
with award as (
    select
        obligation.club_id,
        sum(component.amount) as frozen_awards
    from vl.settlement_obligation as obligation
    inner join vl.settlement_obligation_component as component
        on component.obligation_id = obligation.obligation_id
    group by obligation.club_id
),
adjustment_total as (
    select
        adjustment.club_id,
        sum(adjustment.amount) as adjustments
    from vl.prize_adjustment as adjustment
    where adjustment.status = 'approved'
    group by adjustment.club_id
),
paid as (
    select
        obligation.club_id,
        sum(payment.amount) as paid_amount
    from vl.settlement_payment as payment
    inner join vl.settlement_obligation as obligation
        on obligation.obligation_id = payment.obligation_id
    group by obligation.club_id
),
club_amount as (
    select
        entitlement.net_amount as calculated_amount,
        coalesce(award.frozen_awards, 0.00)
            + coalesce(adjustment_total.adjustments, 0.00) as rebuilt_amount,
        coalesce(obligation.net_amount, 0.00) as proposed_amount,
        case
            when obligation.obligation_status in ('approved', 'partially_paid', 'paid')
                then obligation.net_amount
            else 0.00
        end as approved_amount,
        coalesce(paid.paid_amount, 0.00) as paid_amount
    from vl.v_club_entitlement as entitlement
    left join vl.settlement_obligation as obligation
        on obligation.club_id = entitlement.club_id
    left join award
        on award.club_id = entitlement.club_id
    left join adjustment_total
        on adjustment_total.club_id = entitlement.club_id
    left join paid
        on paid.club_id = entitlement.club_id
),
comparison_line as (
    select
        1 as check_no,
        'calculated against proposed' as comparison,
        club_amount.calculated_amount as first_amount,
        club_amount.proposed_amount as second_amount
    from club_amount
    union all
    select
        2 as check_no,
        'awards plus adjustments against proposed' as comparison,
        club_amount.rebuilt_amount as first_amount,
        club_amount.proposed_amount as second_amount
    from club_amount
    union all
    select
        3 as check_no,
        'proposed against approved' as comparison,
        club_amount.proposed_amount as first_amount,
        club_amount.approved_amount as second_amount
    from club_amount
    union all
    select
        4 as check_no,
        'approved against paid' as comparison,
        club_amount.approved_amount as first_amount,
        club_amount.paid_amount as second_amount
    from club_amount
)
select
    comparison_line.check_no,
    comparison_line.comparison,
    sum(comparison_line.first_amount) as first_amount,
    sum(comparison_line.second_amount) as second_amount,
    sum(comparison_line.first_amount) - sum(comparison_line.second_amount) as difference
from comparison_line
group by
    comparison_line.check_no,
    comparison_line.comparison
order by comparison_line.check_no;

rollback;
-- @end

-- Standard makes 32 payments and Overkill makes 33, because Overkill stops
-- halfway. So the check compares amounts and paid clubs, not payment rows.
-- @check
select
    (select count(*) from vl.settlement_batch where batch_status = 'paid') as batches_paid,
    (select count(*) from vl.settlement_obligation where obligation_status = 'paid') as obligations_paid,
    (select coalesce(sum(net_amount), 0.00) from vl.settlement_obligation) as approved_amount,
    (select coalesce(sum(amount), 0.00) from vl.settlement_payment) as paid_amount;
-- @end
