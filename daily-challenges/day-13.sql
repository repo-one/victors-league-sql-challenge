-- @day: 13
-- @title: Matchday contribution
-- @format: 1

-- =====================================================================
-- Victors League - The Business of Football
-- Day 13: Matchday contribution
--
-- Lesson: daily-challenges/day-13.md
-- Connect to the victors_league database first. Every query here only
-- reads, so nothing needs a reset. Place the cursor in one query and
-- choose SQL Editor > Execute SQL query.
-- =====================================================================


-- =====================================================================
-- @exercise D13-Q01: Calculate match ticket receipts
-- @kind: read
-- @order: net_receipts desc, fixture_id
-- =====================================================================

-- @standard
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id,
    sum(sale.tickets_sold) as tickets_sold,
    sum(sale.tickets_sold * sale.unit_price) as gross_receipts,
    sum(sale.tickets_refunded * sale.unit_price) as refunds,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as net_receipts
from vl.ticket_sale as sale
inner join vl.fixture as fixture
    on fixture.fixture_id = sale.fixture_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id
order by net_receipts desc, fixture.fixture_id;
-- @end

-- @overkill
-- Step 1: does every match have the same number of ticket rows?
with rows_by_match as (
    select
        sale.fixture_id,
        count(*) as category_rows
    from vl.ticket_sale as sale
    group by sale.fixture_id
)
select
    count(*) as matches,
    sum(rows_by_match.category_rows) as ticket_rows,
    min(rows_by_match.category_rows) as fewest_rows,
    max(rows_by_match.category_rows) as most_rows
from rows_by_match;

-- Step 2: what do the four rows of one match look like?
select
    category.ticket_category_name,
    sale.tickets_sold,
    sale.tickets_refunded,
    sale.tickets_complimentary,
    sale.unit_price,
    sale.tickets_sold * sale.unit_price as gross_receipts,
    sale.tickets_refunded * sale.unit_price as refunds,
    (sale.tickets_sold - sale.tickets_refunded) * sale.unit_price as net_receipts
from vl.ticket_sale as sale
inner join vl.ticket_category as category
    on category.ticket_category_code = sale.ticket_category_code
where sale.fixture_id = 1022
order by category.display_order;

-- Step 3: what if I multiply all the tickets by the average price?
select
    sum(sale.tickets_sold * sale.unit_price) as gross_receipts,
    round(sum(sale.tickets_sold) * avg(sale.unit_price), 2) as tickets_times_average_price
from vl.ticket_sale as sale
where sale.fixture_id = 1022;

-- Step 4: does the season add up to the recorded control total?
with season_total as (
    select
        sum(sale.tickets_sold * sale.unit_price) as gross_receipts,
        sum(sale.tickets_refunded * sale.unit_price) as refunds
    from vl.ticket_sale as sale
)
select
    season_total.gross_receipts,
    season_total.refunds,
    season_total.gross_receipts - season_total.refunds as net_receipts,
    control.expected_value as control_total,
    season_total.gross_receipts - season_total.refunds
        - control.expected_value as difference
from season_total
inner join vl.control_total as control
    on control.control_name = 'ticket_net_receipts_total';

-- Answer: the same receipts, with each ticket row priced first and net taken last
with ticket_line as (
    select
        sale.fixture_id,
        sale.tickets_sold,
        sale.tickets_sold * sale.unit_price as gross_line,
        sale.tickets_refunded * sale.unit_price as refund_line
    from vl.ticket_sale as sale
),
ticket_by_match as (
    select
        ticket_line.fixture_id,
        sum(ticket_line.tickets_sold) as tickets_sold,
        sum(ticket_line.gross_line) as gross_receipts,
        sum(ticket_line.refund_line) as refunds
    from ticket_line
    group by ticket_line.fixture_id
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id,
    ticket_by_match.tickets_sold,
    ticket_by_match.gross_receipts,
    ticket_by_match.refunds,
    ticket_by_match.gross_receipts - ticket_by_match.refunds as net_receipts
from ticket_by_match
inner join vl.fixture as fixture
    on fixture.fixture_id = ticket_by_match.fixture_id
order by
    net_receipts desc,
    fixture.fixture_id;
-- @end


-- =====================================================================
-- @exercise D13-Q02: Summarise the costs of each match
-- @kind: read
-- @order: match_costs desc, fixture_id
-- =====================================================================

-- @standard
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    cost.owner_id as cost_owner_id,
    sum(cost.amount) filter (where cost.category_code = 'security') as security,
    sum(cost.amount) filter (where cost.category_code = 'catering') as catering,
    sum(cost.amount) filter (where cost.category_code = 'match_operations') as match_operations,
    sum(cost.amount) filter (where cost.category_code = 'medical') as medical,
    sum(cost.amount) as match_costs
from vl.expense as cost
inner join vl.fixture as fixture
    on fixture.fixture_id = cost.fixture_id
    and fixture.ticket_owner_id = cost.owner_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    cost.owner_id
order by match_costs desc, fixture.fixture_id;
-- @end

-- @overkill
-- Step 1: who owns the costs that are recorded against a match?
select
    case
        when cost.owner_id = fixture.ticket_owner_id then 'ticket owner'
        else 'travelling club'
    end as cost_owner,
    cost.category_code,
    count(*) as cost_rows,
    count(distinct cost.fixture_id) as matches,
    sum(cost.amount) as total_cost
from vl.expense as cost
inner join vl.fixture as fixture
    on fixture.fixture_id = cost.fixture_id
group by
    case
        when cost.owner_id = fixture.ticket_owner_id then 'ticket owner'
        else 'travelling club'
    end,
    cost.category_code
order by
    cost_owner,
    cost.category_code;

-- Step 2: does every match have its four host costs, dated on match day?
with host_cost_by_match as (
    select
        cost.fixture_id,
        count(*) as cost_rows,
        count(distinct cost.category_code) as categories,
        count(*) filter (where cost.expense_date <> fixture.match_date) as rows_on_another_day
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
)
select
    count(*) as matches,
    min(host_cost_by_match.cost_rows) as fewest_rows,
    max(host_cost_by_match.cost_rows) as most_rows,
    min(host_cost_by_match.categories) as fewest_categories,
    sum(host_cost_by_match.rows_on_another_day) as rows_on_another_day
from host_cost_by_match;

-- Step 3: what else did the final cost the organiser?
select
    cost.source_table,
    count(*) as cost_rows,
    sum(cost.amount) as total_cost
from vl.v_expense_recognised as cost
where cost.fixture_id = 5001
    and cost.owner_id = 1
group by cost.source_table
order by cost.source_table;

-- Answer: the same costs, starting from the list of matches
with cost_by_category as (
    select
        cost.fixture_id,
        cost.owner_id,
        cost.category_code,
        sum(cost.amount) as category_cost
    from vl.expense as cost
    where cost.fixture_id is not null
    group by
        cost.fixture_id,
        cost.owner_id,
        cost.category_code
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id as cost_owner_id,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'security') as security,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'catering') as catering,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'match_operations') as match_operations,
    sum(cost_by_category.category_cost)
        filter (where cost_by_category.category_code = 'medical') as medical,
    sum(cost_by_category.category_cost) as match_costs
from vl.fixture as fixture
left join cost_by_category
    on cost_by_category.fixture_id = fixture.fixture_id
    and cost_by_category.owner_id = fixture.ticket_owner_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    fixture.ticket_owner_id
order by
    match_costs desc nulls last,
    fixture.fixture_id;
-- @end


-- =====================================================================
-- @exercise D13-Q03: Calculate matchday contribution
-- @kind: read
-- @order: matchday_contribution desc, fixture_id
-- =====================================================================

-- @standard
with ticket_by_match as (
    select
        fixture_id,
        sum((tickets_sold - tickets_refunded) * unit_price) as net_receipts
    from vl.ticket_sale
    group by fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    ticket_owner.entity_name as ticket_owner,
    ticket_by_match.net_receipts,
    cost_by_match.match_costs,
    ticket_by_match.net_receipts - cost_by_match.match_costs as matchday_contribution
from vl.fixture as fixture
inner join ticket_by_match
    on ticket_by_match.fixture_id = fixture.fixture_id
inner join cost_by_match
    on cost_by_match.fixture_id = fixture.fixture_id
inner join vl.entity as ticket_owner
    on ticket_owner.entity_id = fixture.ticket_owner_id
order by matchday_contribution desc, fixture.fixture_id;
-- @end

-- @overkill
-- Step 1: for one match, how many rows does each source hold?
select
    'tickets' as money_source,
    count(*) as source_rows,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as amount
from vl.ticket_sale as sale
where sale.fixture_id = 1022
union all
select
    'costs' as money_source,
    count(*) as source_rows,
    sum(cost.amount) as amount
from vl.expense as cost
inner join vl.fixture as fixture
    on fixture.fixture_id = cost.fixture_id
    and fixture.ticket_owner_id = cost.owner_id
where cost.fixture_id = 1022
order by money_source desc;

-- Step 2: what happens if I join those rows before adding them up?
select
    count(*) as rows_after_raw_join,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as inflated_receipts,
    sum(cost.amount) as inflated_costs,
    sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price)
        - sum(cost.amount) as inflated_contribution
from vl.fixture as fixture
inner join vl.ticket_sale as sale
    on sale.fixture_id = fixture.fixture_id
inner join vl.expense as cost
    on cost.fixture_id = fixture.fixture_id
    and cost.owner_id = fixture.ticket_owner_id
where fixture.fixture_id = 1022;

-- Step 3: with one row per match on each side, does every match agree with the view?
with ticket_by_match as (
    select
        sale.fixture_id,
        sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as net_receipts
    from vl.ticket_sale as sale
    group by sale.fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
)
select
    (select count(*) from ticket_by_match) as ticket_side_rows,
    (select count(*) from cost_by_match) as cost_side_rows,
    count(*) as rows_after_join,
    count(*) filter (
        where ticket_by_match.net_receipts - cost_by_match.match_costs
            <> prepared.contribution
    ) as matches_that_differ,
    sum(ticket_by_match.net_receipts - cost_by_match.match_costs) as total_contribution
from ticket_by_match
inner join cost_by_match
    on cost_by_match.fixture_id = ticket_by_match.fixture_id
inner join vl.v_matchday_contribution as prepared
    on prepared.fixture_id = ticket_by_match.fixture_id;

-- Answer: the same contribution, with money in and money out in one signed list
with match_line as (
    select
        sale.fixture_id,
        'ticket' as line_type,
        (sale.tickets_sold - sale.tickets_refunded) * sale.unit_price as signed_amount
    from vl.ticket_sale as sale
    union all
    select
        cost.fixture_id,
        'cost' as line_type,
        -cost.amount as signed_amount
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
)
select
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    ticket_owner.entity_name as ticket_owner,
    sum(match_line.signed_amount)
        filter (where match_line.line_type = 'ticket') as net_receipts,
    -sum(match_line.signed_amount)
        filter (where match_line.line_type = 'cost') as match_costs,
    sum(match_line.signed_amount) as matchday_contribution
from match_line
inner join vl.fixture as fixture
    on fixture.fixture_id = match_line.fixture_id
inner join vl.entity as ticket_owner
    on ticket_owner.entity_id = fixture.ticket_owner_id
group by
    fixture.fixture_id,
    fixture.match_date,
    fixture.stage_code,
    ticket_owner.entity_name
order by
    matchday_contribution desc,
    fixture.fixture_id;
-- @end


-- =====================================================================
-- @exercise D13-Q04: Rank the stadiums
-- @kind: read
-- @order: total_contribution desc, stadium_name
-- =====================================================================

-- @standard
with ticket_by_match as (
    select
        fixture_id,
        sum((tickets_sold - tickets_refunded) * unit_price) as net_receipts
    from vl.ticket_sale
    group by fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
),
stadium_total as (
    select
        fixture.stadium_id,
        count(*) as hosted_matches,
        sum(ticket_by_match.net_receipts - cost_by_match.match_costs) as total_contribution
    from vl.fixture as fixture
    inner join ticket_by_match
        on ticket_by_match.fixture_id = fixture.fixture_id
    inner join cost_by_match
        on cost_by_match.fixture_id = fixture.fixture_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_total.hosted_matches,
    stadium_total.total_contribution,
    rank() over (order by stadium_total.total_contribution desc) as total_rank,
    round(stadium_total.total_contribution / stadium_total.hosted_matches, 2) as contribution_per_match,
    rank() over (
        order by stadium_total.total_contribution / stadium_total.hosted_matches desc
    ) as per_match_rank
from stadium_total
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_total.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by stadium_total.total_contribution desc, stadium.stadium_name;
-- @end

-- @overkill
-- Step 1: how uneven is the number of hosted matches?
with hosted as (
    select
        fixture.stadium_id,
        count(*) as hosted_matches
    from vl.fixture as fixture
    where fixture.is_neutral = false
    group by fixture.stadium_id
)
select
    hosted.hosted_matches,
    count(*) as stadiums,
    sum(hosted.hosted_matches) as matches
from hosted
group by hosted.hosted_matches
order by hosted.hosted_matches;

-- Step 2: at the stadium that staged the final, who owns each contribution?
select
    stadium.stadium_name,
    ticket_owner.entity_name as ticket_owner,
    count(*) as matches,
    sum(prepared.contribution) as contribution
from vl.v_matchday_contribution as prepared
inner join vl.stadium as stadium
    on stadium.stadium_id = prepared.stadium_id
inner join vl.entity as ticket_owner
    on ticket_owner.entity_id = prepared.ticket_owner_id
where prepared.stadium_id = (
    select final_match.stadium_id
    from vl.fixture as final_match
    where final_match.is_neutral = true
)
group by
    stadium.stadium_name,
    ticket_owner.entity_name
order by ticket_owner.entity_name;

-- Step 3: do the home grounds and the final add up to all the matches?
select
    count(*) as all_matches,
    count(*) filter (where prepared.is_neutral = false) as home_matches,
    sum(prepared.contribution) filter (where prepared.is_neutral = false) as home_grounds,
    sum(prepared.contribution) filter (where prepared.is_neutral = true) as final_match,
    sum(prepared.contribution) as all_contribution
from vl.v_matchday_contribution as prepared;

-- Answer: the same ranking, with receipts and costs each added up by stadium
with receipt_by_stadium as (
    select
        fixture.stadium_id,
        count(distinct fixture.fixture_id) as hosted_matches,
        sum((sale.tickets_sold - sale.tickets_refunded) * sale.unit_price) as net_receipts
    from vl.ticket_sale as sale
    inner join vl.fixture as fixture
        on fixture.fixture_id = sale.fixture_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
),
cost_by_stadium as (
    select
        fixture.stadium_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
),
stadium_total as (
    select
        receipt_by_stadium.stadium_id,
        receipt_by_stadium.hosted_matches,
        receipt_by_stadium.net_receipts - cost_by_stadium.match_costs as total_contribution
    from receipt_by_stadium
    inner join cost_by_stadium
        on cost_by_stadium.stadium_id = receipt_by_stadium.stadium_id
),
stadium_average as (
    select
        stadium_total.stadium_id,
        stadium_total.hosted_matches,
        stadium_total.total_contribution,
        stadium_total.total_contribution / stadium_total.hosted_matches as contribution_per_match
    from stadium_total
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_average.hosted_matches,
    stadium_average.total_contribution,
    rank() over (order by stadium_average.total_contribution desc) as total_rank,
    round(stadium_average.contribution_per_match, 2) as contribution_per_match,
    rank() over (order by stadium_average.contribution_per_match desc) as per_match_rank
from stadium_average
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_average.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by
    stadium_average.total_contribution desc,
    stadium.stadium_name;
-- @end


-- =====================================================================
-- @exercise D13-Q05: Compare full grounds with profitable ones
-- @kind: read
-- @order: occupancy_rank, stadium_name
-- =====================================================================

-- @standard
with ticket_by_match as (
    select
        fixture_id,
        sum((tickets_sold - tickets_refunded) * unit_price) as net_receipts
    from vl.ticket_sale
    group by fixture_id
),
cost_by_match as (
    select
        cost.fixture_id,
        sum(cost.amount) as match_costs
    from vl.expense as cost
    inner join vl.fixture as fixture
        on fixture.fixture_id = cost.fixture_id
        and fixture.ticket_owner_id = cost.owner_id
    group by cost.fixture_id
),
stadium_total as (
    select
        fixture.stadium_id,
        count(*) as hosted_matches,
        sum(crowd.turnstile_attendance) as spectators,
        sum(fixture.usable_capacity) as usable_seats,
        sum(ticket_by_match.net_receipts - cost_by_match.match_costs) as total_contribution
    from vl.fixture as fixture
    inner join vl.attendance as crowd
        on crowd.fixture_id = fixture.fixture_id
    inner join ticket_by_match
        on ticket_by_match.fixture_id = fixture.fixture_id
    inner join cost_by_match
        on cost_by_match.fixture_id = fixture.fixture_id
    where fixture.is_neutral = false
    group by fixture.stadium_id
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_total.hosted_matches,
    round(100.0 * stadium_total.spectators / stadium_total.usable_seats, 1) as occupancy_pct,
    rank() over (
        order by 100.0 * stadium_total.spectators / stadium_total.usable_seats desc
    ) as occupancy_rank,
    round(stadium_total.total_contribution / stadium_total.hosted_matches, 2) as contribution_per_match,
    rank() over (
        order by stadium_total.total_contribution / stadium_total.hosted_matches desc
    ) as per_match_rank,
    round(stadium_total.total_contribution / stadium_total.spectators, 2) as contribution_per_spectator
from stadium_total
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_total.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by occupancy_rank, stadium.stadium_name;
-- @end

-- @overkill
-- Step 1: how far does the choice of capacity move the two grounds?
select
    stadium.stadium_name,
    count(*) as hosted_matches,
    sum(crowd.turnstile_attendance) as spectators,
    sum(fixture.usable_capacity) as usable_seats,
    sum(stadium.nominal_capacity) as nominal_seats,
    round(100.0 * sum(crowd.turnstile_attendance) / sum(fixture.usable_capacity), 1) as pct_of_usable,
    round(100.0 * sum(crowd.turnstile_attendance) / sum(stadium.nominal_capacity), 1) as pct_of_nominal
from vl.fixture as fixture
inner join vl.attendance as crowd
    on crowd.fixture_id = fixture.fixture_id
inner join vl.stadium as stadium
    on stadium.stadium_id = fixture.stadium_id
where fixture.is_neutral = false
    and fixture.stadium_id in (103, 407)
group by
    stadium.stadium_id,
    stadium.stadium_name
order by stadium.stadium_name;

-- Step 2: do the two grounds sell a different mix, or at different prices?
with kept_ticket as (
    select
        fixture.stadium_id,
        sale.ticket_category_code,
        min(sale.unit_price) as lowest_price,
        max(sale.unit_price) as highest_price,
        sum(sale.tickets_sold - sale.tickets_refunded) as tickets_kept
    from vl.ticket_sale as sale
    inner join vl.fixture as fixture
        on fixture.fixture_id = sale.fixture_id
    where fixture.is_neutral = false
        and fixture.stadium_id in (103, 407)
    group by
        fixture.stadium_id,
        sale.ticket_category_code
),
kept_by_stadium as (
    select
        kept_ticket.stadium_id,
        sum(kept_ticket.tickets_kept) as all_tickets_kept
    from kept_ticket
    group by kept_ticket.stadium_id
)
select
    category.ticket_category_name,
    stadium.stadium_name,
    round(100.0 * kept_ticket.tickets_kept / kept_by_stadium.all_tickets_kept, 1) as share_of_tickets_pct,
    kept_ticket.lowest_price,
    kept_ticket.highest_price
from kept_ticket
inner join kept_by_stadium
    on kept_by_stadium.stadium_id = kept_ticket.stadium_id
inner join vl.ticket_category as category
    on category.ticket_category_code = kept_ticket.ticket_category_code
inner join vl.stadium as stadium
    on stadium.stadium_id = kept_ticket.stadium_id
order by
    category.display_order,
    stadium.stadium_name;

-- Step 3: how do crowd, refunds and costs compare at the two grounds?
select
    stadium.stadium_name,
    round(avg(prepared.turnstile_attendance), 0) as average_crowd,
    round(100 * sum(prepared.refunds) / sum(prepared.gross_receipts), 1) as refunds_pct_of_gross,
    round(sum(prepared.net_receipts) / sum(prepared.turnstile_attendance), 2) as receipts_per_spectator,
    round(sum(prepared.match_costs) / sum(prepared.turnstile_attendance), 2) as costs_per_spectator,
    round(sum(prepared.contribution) / sum(prepared.turnstile_attendance), 2) as contribution_per_spectator
from vl.v_matchday_contribution as prepared
inner join vl.stadium as stadium
    on stadium.stadium_id = prepared.stadium_id
where prepared.is_neutral = false
    and prepared.stadium_id in (103, 407)
group by
    stadium.stadium_id,
    stadium.stadium_name
order by stadium.stadium_name;

-- Answer: the same comparison, read from the prepared view
with stadium_total as (
    select
        prepared.stadium_id,
        count(*) as hosted_matches,
        sum(prepared.turnstile_attendance) as spectators,
        sum(prepared.usable_capacity) as usable_seats,
        sum(prepared.contribution) as total_contribution
    from vl.v_matchday_contribution as prepared
    where prepared.is_neutral = false
    group by prepared.stadium_id
),
stadium_measure as (
    select
        stadium_total.stadium_id,
        stadium_total.hosted_matches,
        100.0 * stadium_total.spectators / stadium_total.usable_seats as occupancy_pct,
        stadium_total.total_contribution / stadium_total.hosted_matches as contribution_per_match,
        stadium_total.total_contribution / stadium_total.spectators as contribution_per_spectator
    from stadium_total
)
select
    stadium.stadium_name,
    club.club_name as home_club,
    stadium_measure.hosted_matches,
    round(stadium_measure.occupancy_pct, 1) as occupancy_pct,
    rank() over (order by stadium_measure.occupancy_pct desc) as occupancy_rank,
    round(stadium_measure.contribution_per_match, 2) as contribution_per_match,
    rank() over (order by stadium_measure.contribution_per_match desc) as per_match_rank,
    round(stadium_measure.contribution_per_spectator, 2) as contribution_per_spectator
from stadium_measure
inner join vl.stadium as stadium
    on stadium.stadium_id = stadium_measure.stadium_id
inner join vl.club as club
    on club.home_stadium_id = stadium.stadium_id
order by
    occupancy_rank,
    stadium.stadium_name;
-- @end
