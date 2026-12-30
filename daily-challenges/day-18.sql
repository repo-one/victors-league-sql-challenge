-- @day: 18
-- @title: Financial controls
-- @format: 1

-- =====================================================================
-- Day 18: Financial controls
--
-- Two files have arrived from outside. Their rows wait in vl_staging, a
-- holding area with no foreign keys. I examine them there and correct
-- nothing in place. The checked tables are in the schema vl.
--
-- D18-Q01, Q03 and Q04 only read. D18-Q02 and Q05 also try to write.
-- Every write sits between begin and rollback, so nothing stays.
--
-- Some statements in D18-Q02 and D18-Q05 fail on purpose. The comment
-- above each one gives the error code to expect. Run those two exercises
-- one statement at a time, with SQL Editor > Execute SQL query. If you
-- get stuck after an error, run this on its own: rollback;
-- =====================================================================


-- =====================================================================
-- @exercise D18-Q01: Find repeated cost records
-- @kind: read
-- @order: excess_amount desc, supplier_ref
-- =====================================================================

-- @standard
select
    supplier_ref,
    club_code,
    expense_date,
    amount,
    count(*) as times_received,
    count(*) - 1 as excess_rows,
    (count(*) - 1) * amount as excess_amount,
    min(import_row_id) as first_row_id,
    max(import_row_id) as last_row_id
from vl_staging.expense_import
group by
    supplier_ref,
    club_code,
    expense_date,
    amount
having count(*) > 1
order by excess_amount desc, supplier_ref;
-- @end

-- @overkill
-- Step 1: how many lines arrived, and how many different supplier references?
select
    count(*) as lines_received,
    count(staged.supplier_ref) as lines_with_reference,
    count(distinct staged.supplier_ref) as different_references
from vl_staging.expense_import as staged;

-- Step 2: which costs look alike when the key leaves out the reference and the date?
select
    staged.club_code,
    staged.category_code,
    staged.amount,
    count(*) as lines_received,
    count(distinct staged.supplier_ref) as different_references,
    count(distinct staged.expense_date) as different_dates
from vl_staging.expense_import as staged
group by
    staged.club_code,
    staged.category_code,
    staged.amount
having count(*) > 1
order by
    different_references desc,
    staged.amount desc;

-- Step 3: does a repeated reference always arrive with the same details?
with reference_summary as (
    select
        staged.supplier_ref,
        count(*) as lines_received,
        count(distinct concat(
            staged.club_code, '|',
            staged.category_code, '|',
            staged.fixture_id, '|',
            staged.expense_date, '|',
            staged.amount, '|',
            staged.description
        )) as different_versions
    from vl_staging.expense_import as staged
    group by staged.supplier_ref
)
select
    count(*) as repeated_references,
    count(*) filter (where reference_summary.different_versions = 1) as with_same_details,
    count(*) filter (where reference_summary.different_versions > 1) as with_other_details
from reference_summary
where reference_summary.lines_received > 1;

-- Answer: number the copies of each cost, then report every copy after the first
with numbered as (
    select
        staged.import_row_id,
        staged.supplier_ref,
        staged.club_code,
        staged.expense_date,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
)
select
    numbered.supplier_ref,
    numbered.club_code,
    numbered.expense_date,
    numbered.amount,
    count(*) as times_received,
    count(*) filter (where numbered.copy_no > 1) as excess_rows,
    sum(numbered.amount) filter (where numbered.copy_no > 1) as excess_amount,
    min(numbered.import_row_id) as first_row_id,
    max(numbered.import_row_id) as last_row_id
from numbered
group by
    numbered.supplier_ref,
    numbered.club_code,
    numbered.expense_date,
    numbered.amount
having max(numbered.copy_no) > 1
order by
    excess_amount desc,
    numbered.supplier_ref;
-- @end


-- =====================================================================
-- @exercise D18-Q02: Find costs with an unknown club
-- @kind: control
-- @transaction: rollback
-- =====================================================================

-- @standard
-- Answer: staged costs whose club code is missing or not on the register
select
    staged.import_row_id,
    staged.supplier_ref,
    staged.club_code,
    case
        when staged.club_code is null then 'no club code'
        else 'code not on register'
    end as problem,
    staged.expense_date,
    staged.amount
from vl_staging.expense_import as staged
left join vl.club as club
    on club.club_code = staged.club_code
where club.club_id is null
order by staged.supplier_ref;

begin;

-- Expect error 23503: P2-09 would be club 209, and nobody has that ID
-- @expect-error: 23503
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
select
    (select max(expense_id) + 1 from vl.expense),
    supplier_ref,
    209,
    category_code,
    expense_date,
    amount,
    description
from vl_staging.expense_import
where supplier_ref = 'SUP-7056';

rollback;
-- @end

-- @overkill
-- Step 1: how do the 60 lines split between known and unknown clubs?
select
    count(*) as lines_received,
    count(club.club_id) as club_found,
    count(*) filter (where staged.club_code is null) as no_club_code,
    count(*) filter (
        where staged.club_code is not null
            and club.club_id is null
    ) as code_not_on_register
from vl_staging.expense_import as staged
left join vl.club as club
    on club.club_code = staged.club_code;

-- Step 2: how many unknown clubs would "not in" have found?
select count(*) as found_by_not_in
from vl_staging.expense_import as staged
where staged.club_code not in (
    select club.club_code
    from vl.club as club
);

begin;

savepoint before_refused_row;

-- Expect error 23503: P5-01 would be club 501, and nobody has that ID
-- @expect-error: 23503
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
select
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    staged.supplier_ref,
    501,
    staged.category_code,
    staged.expense_date,
    staged.amount,
    staged.description
from vl_staging.expense_import as staged
where staged.supplier_ref = 'SUP-7055';

rollback to savepoint before_refused_row;

-- Expect error 23502: with no code, the look-up finds no club and returns NULL
-- @expect-error: 23502
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
select
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    staged.supplier_ref,
    (select club.club_id from vl.club as club where club.club_code = staged.club_code),
    staged.category_code,
    staged.expense_date,
    staged.amount,
    staged.description
from vl_staging.expense_import as staged
where staged.supplier_ref = 'SUP-7057';

rollback to savepoint before_refused_row;

-- Step 3: did either refused row reach the books?
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    count(*) filter (
        where expense.expense_ref in ('SUP-7055', 'SUP-7057')
    ) as refused_rows_found
from vl.expense as expense;

rollback;

-- Answer: the same three costs, found by asking whether a club exists
select
    staged.import_row_id,
    staged.supplier_ref,
    staged.club_code,
    case
        when staged.club_code is null then 'no club code'
        else 'code not on register'
    end as problem,
    staged.expense_date,
    staged.amount
from vl_staging.expense_import as staged
where not exists (
    select 1
    from vl.club as club
    where club.club_code = staged.club_code
)
order by staged.supplier_ref;
-- @end

-- @check
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    (select count(*) from vl_staging.expense_import) as staged_rows
from vl.expense;
-- @end


-- =====================================================================
-- @exercise D18-Q03: Classify unmatched receipts
-- @kind: read
-- @order: finding, record_state, receipt_ref
-- =====================================================================

-- @standard
select
    case
        when staged.contract_ref is not null then 'invalid reference'
        when staged.receipt_note is not null then 'optional gap'
        else 'gap without a reason'
    end as finding,
    'staged' as record_state,
    staged.receipt_ref,
    staged.contract_ref as reference_sent,
    staged.payer_name,
    staged.received_on,
    staged.amount
from vl_staging.receipt_import as staged
left join vl.commercial_contract as contract
    on contract.contract_ref = staged.contract_ref
where contract.contract_id is null
union all
select
    'optional gap' as finding,
    'booked' as record_state,
    receipt.receipt_ref,
    null as reference_sent,
    partner.partner_name as payer_name,
    receipt.received_on,
    receipt.amount
from vl.receipt as receipt
inner join vl.business_partner as partner
    on partner.partner_id = receipt.partner_id
where receipt.instalment_id is null
order by finding, record_state, receipt_ref;
-- @end

-- @overkill
-- Step 1: how do the 40 staged receipts split?
select
    count(*) as lines_received,
    count(contract.contract_id) as contract_found,
    count(*) filter (where staged.contract_ref is null) as no_reference,
    count(*) filter (
        where staged.contract_ref is not null
            and contract.contract_id is null
    ) as reference_not_found
from vl_staging.receipt_import as staged
left join vl.commercial_contract as contract
    on contract.contract_ref = staged.contract_ref;

-- Step 2: is every gap explained, in the file and in the books?
select
    'booked' as record_state,
    count(*) as receipts,
    count(*) filter (where receipt.instalment_id is null) as gaps,
    count(*) filter (
        where receipt.instalment_id is null
            and receipt.receipt_note is null
    ) as gaps_without_a_reason
from vl.receipt as receipt
union all
select
    'staged' as record_state,
    count(*) as receipts,
    count(*) filter (where staged.contract_ref is null) as gaps,
    count(*) filter (
        where staged.contract_ref is null
            and staged.receipt_note is null
    ) as gaps_without_a_reason
from vl_staging.receipt_import as staged
order by record_state;

-- Step 3: where the contract was found, is the payer the partner who signed it?
select
    count(*) as contracts_found,
    count(*) filter (where partner.partner_name = staged.payer_name) as payer_is_partner
from vl_staging.receipt_import as staged
inner join vl.commercial_contract as contract
    on contract.contract_ref = staged.contract_ref
inner join vl.business_partner as partner
    on partner.partner_id = contract.partner_id;

-- Answer: stack both sources first, then write the rule once
with receipt_link as (
    select
        'staged' as record_state,
        staged.receipt_ref,
        staged.contract_ref as reference_sent,
        exists (
            select 1
            from vl.commercial_contract as contract
            where contract.contract_ref = staged.contract_ref
        ) as link_found,
        staged.payer_name,
        staged.received_on,
        staged.amount,
        staged.receipt_note
    from vl_staging.receipt_import as staged
    union all
    select
        'booked' as record_state,
        receipt.receipt_ref,
        null as reference_sent,
        receipt.instalment_id is not null as link_found,
        partner.partner_name as payer_name,
        receipt.received_on,
        receipt.amount,
        receipt.receipt_note
    from vl.receipt as receipt
    inner join vl.business_partner as partner
        on partner.partner_id = receipt.partner_id
)
select
    case
        when receipt_link.reference_sent is not null then 'invalid reference'
        when receipt_link.receipt_note is not null then 'optional gap'
        else 'gap without a reason'
    end as finding,
    receipt_link.record_state,
    receipt_link.receipt_ref,
    receipt_link.reference_sent,
    receipt_link.payer_name,
    receipt_link.received_on,
    receipt_link.amount
from receipt_link
where not receipt_link.link_found
order by
    finding,
    receipt_link.record_state,
    receipt_link.receipt_ref;
-- @end


-- =====================================================================
-- @exercise D18-Q04: Reconcile a file with its control total
-- @kind: read
-- @order: amount_over desc, import_row_id
-- =====================================================================

-- @standard
with file_difference as (
    select
        control.import_file,
        count(*) - control.expected_rows as rows_over,
        sum(staged.amount) - control.expected_amount as amount_over
    from vl_staging.import_control as control
    inner join vl_staging.expense_import as staged
        on staged.import_file = control.import_file
    group by
        control.import_file,
        control.expected_rows,
        control.expected_amount
),
numbered as (
    select
        import_file,
        import_row_id,
        supplier_ref,
        amount,
        row_number() over (
            partition by supplier_ref, club_code, expense_date, amount
            order by import_row_id
        ) as copy_no
    from vl_staging.expense_import
),
finding as (
    select
        import_file,
        import_row_id,
        supplier_ref,
        'repeated line' as reason,
        1 as rows_over,
        amount as amount_over
    from numbered
    where copy_no > 1
    union all
    select
        import_file,
        import_row_id,
        supplier_ref,
        'mistyped amount' as reason,
        0 as rows_over,
        amount - 1450.00 as amount_over
    from vl_staging.expense_import
    where supplier_ref = 'SUP-7004'
)
select
    finding.import_row_id,
    finding.supplier_ref,
    finding.reason,
    finding.rows_over,
    finding.amount_over,
    file_difference.rows_over - sum(finding.rows_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as rows_left,
    file_difference.amount_over - sum(finding.amount_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as amount_left
from finding
inner join file_difference
    on file_difference.import_file = finding.import_file
order by finding.amount_over desc, finding.import_row_id;
-- @end

-- @overkill
-- Step 1: does each file agree with the count and total its sender gave?
with received as (
    select
        staged.import_file,
        staged.amount
    from vl_staging.expense_import as staged
    union all
    select
        staged.import_file,
        staged.amount
    from vl_staging.receipt_import as staged
)
select
    control.import_file,
    control.expected_rows,
    count(received.import_file) as rows_received,
    count(received.import_file) - control.expected_rows as rows_over,
    control.expected_amount,
    sum(received.amount) as amount_received,
    sum(received.amount) - control.expected_amount as amount_over
from vl_staging.import_control as control
left join received
    on received.import_file = control.import_file
group by
    control.import_file,
    control.expected_rows,
    control.expected_amount
order by control.import_file;

-- Step 2: how much is left once the repeated lines are taken out?
with numbered as (
    select
        staged.import_file,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
)
select
    count(*) as rows_without_repeats,
    count(*) - control.expected_rows as rows_left,
    sum(numbered.amount) as amount_without_repeats,
    sum(numbered.amount) - control.expected_amount as amount_left
from numbered
inner join vl_staging.import_control as control
    on control.import_file = numbered.import_file
where numbered.copy_no = 1
group by
    control.expected_rows,
    control.expected_amount;

-- Step 3: which amounts would fall by exactly 90.00 if two neighbouring digits were swapped?
select
    staged.import_row_id,
    staged.supplier_ref,
    staged.amount,
    staged.amount - 90.00 as amount_if_swapped
from vl_staging.expense_import as staged
where floor(staged.amount / 100) % 10 - floor(staged.amount / 10) % 10 = 1
order by staged.supplier_ref;

-- Step 4: do the corrected lines rebuild the sender's count and total?
with numbered as (
    select
        staged.import_file,
        staged.supplier_ref,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
),
corrected as (
    select
        numbered.import_file,
        case
            when numbered.supplier_ref = 'SUP-7004' then 1450.00
            else numbered.amount
        end as amount
    from numbered
    where numbered.copy_no = 1
)
select
    count(*) as corrected_rows,
    control.expected_rows,
    sum(corrected.amount) as corrected_amount,
    control.expected_amount
from corrected
inner join vl_staging.import_control as control
    on control.import_file = corrected.import_file
group by
    control.expected_rows,
    control.expected_amount;

-- Answer: compare every line with what it should have been, and keep the ones that differ
with numbered as (
    select
        staged.import_file,
        staged.import_row_id,
        staged.supplier_ref,
        staged.amount,
        row_number() over (
            partition by
                staged.supplier_ref,
                staged.club_code,
                staged.expense_date,
                staged.amount
            order by staged.import_row_id
        ) as copy_no
    from vl_staging.expense_import as staged
),
line_check as (
    select
        numbered.import_file,
        numbered.import_row_id,
        numbered.supplier_ref,
        case
            when numbered.copy_no > 1 then 'repeated line'
            when numbered.supplier_ref = 'SUP-7004' then 'mistyped amount'
        end as reason,
        case
            when numbered.copy_no > 1 then 0
            else 1
        end as rows_expected,
        numbered.amount as amount_received,
        case
            when numbered.copy_no > 1 then 0.00
            when numbered.supplier_ref = 'SUP-7004' then 1450.00
            else numbered.amount
        end as amount_expected
    from numbered
),
file_difference as (
    select
        control.import_file,
        count(*) - control.expected_rows as rows_over,
        sum(line_check.amount_received) - control.expected_amount as amount_over
    from line_check
    inner join vl_staging.import_control as control
        on control.import_file = line_check.import_file
    group by
        control.import_file,
        control.expected_rows,
        control.expected_amount
),
finding as (
    select
        line_check.import_file,
        line_check.import_row_id,
        line_check.supplier_ref,
        line_check.reason,
        1 - line_check.rows_expected as rows_over,
        line_check.amount_received - line_check.amount_expected as amount_over
    from line_check
    where line_check.rows_expected = 0
        or line_check.amount_received <> line_check.amount_expected
)
select
    finding.import_row_id,
    finding.supplier_ref,
    finding.reason,
    finding.rows_over,
    finding.amount_over,
    file_difference.rows_over - sum(finding.rows_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as rows_left,
    file_difference.amount_over - sum(finding.amount_over) over (
        order by finding.amount_over desc, finding.import_row_id
    ) as amount_left
from finding
inner join file_difference
    on file_difference.import_file = finding.import_file
order by
    finding.amount_over desc,
    finding.import_row_id;
-- @end


-- =====================================================================
-- @exercise D18-Q05: Prove that a rollback protects the data
-- @kind: write
-- @transaction: rollback
-- =====================================================================

-- @standard
-- Step 1: the books before I touch them
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    count(*) filter (where expense_ref = 'TEST-D18') as test_rows
from vl.expense;

begin;

-- A good row: PostgreSQL accepts it
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense_id) + 1 from vl.expense),
    'TEST-D18',
    101,
    'equipment',
    (select as_of_date from vl.named_date where date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

-- Step 2: inside the transaction, the good row is there
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    count(*) filter (where expense_ref = 'TEST-D18') as test_rows
from vl.expense;

-- A bad row. Expect error 23505: the reference TEST-D18 is already used
-- @expect-error: 23505
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense_id) + 1 from vl.expense),
    'TEST-D18',
    101,
    'equipment',
    (select as_of_date from vl.named_date where date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

-- Expect error 25P02: after a failure, even a simple count is refused
-- @expect-error: 25P02
select count(*) as expense_rows
from vl.expense;

rollback;

-- Answer: the books after the rollback, the same as in Step 1
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    count(*) filter (where expense_ref = 'TEST-D18') as test_rows
from vl.expense;
-- @end

-- @overkill
-- Step 1: do the books agree with the total worked out before installation?
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    (
        select control.expected_value
        from vl.control_total as control
        where control.control_name = 'expense_total'
    ) as installed_total
from vl.expense as expense;

begin;

-- A good row: PostgreSQL accepts it
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

savepoint good_row_in;

-- Expect error 23505: the reference TEST-D18 is already used
-- @expect-error: 23505
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

rollback to savepoint good_row_in;

-- Expect error 23514: an amount must be above zero
-- @expect-error: 23514
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18-B',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    0.00,
    'Day 18 practice cost'
);

rollback to savepoint good_row_in;

-- The same cost under another reference: PostgreSQL accepts this one
insert into vl.expense (
    expense_id,
    expense_ref,
    owner_id,
    category_code,
    expense_date,
    amount,
    description
)
values (
    (select max(expense.expense_id) + 1 from vl.expense as expense),
    'TEST-D18-B',
    101,
    'equipment',
    (select dates.as_of_date from vl.named_date as dates where dates.date_code = 'SETTLEMENT'),
    1250.00,
    'Day 18 practice cost'
);

-- Step 2: which practice rows are in the table now?
select
    expense.expense_ref,
    expense.owner_id,
    expense.category_code,
    expense.expense_date,
    expense.amount
from vl.expense as expense
where expense.expense_ref in ('TEST-D18', 'TEST-D18-B')
order by expense.expense_ref;

rollback to savepoint good_row_in;

-- Step 3: back at the savepoint, what is left inside the transaction?
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    count(*) filter (where expense.expense_ref = 'TEST-D18') as test_rows
from vl.expense as expense;

rollback;

-- Step 4: does the cost view agree with the installed total?
select
    count(*) as rows_in_view,
    sum(recognised.amount) as total_in_view,
    sum(recognised.amount) - (
        select control.expected_value
        from vl.control_total as control
        where control.control_name = 'expense_total'
    ) as difference
from vl.v_expense_recognised as recognised
where recognised.source_table = 'expense';

-- Answer: the books after the rollback
select
    count(*) as expense_rows,
    sum(expense.amount) as expense_total,
    count(*) filter (where expense.expense_ref = 'TEST-D18') as test_rows
from vl.expense as expense;
-- @end

-- @check
select
    count(*) as expense_rows,
    sum(amount) as expense_total,
    count(*) filter (where expense_ref = 'TEST-D18') as test_rows
from vl.expense;
-- @end
