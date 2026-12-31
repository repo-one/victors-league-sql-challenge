-- Victors League | Extra Time | The empty-seat audit
-- Try the six questions in bonus/README.md first.
-- Each answer runs on its own and only reads the course database.

-- A. Count the tickets. A refund cancels a paid ticket. A complimentary
-- ticket admits one person even though it brings in no money.
with tickets as (
    select
        sale.fixture_id,
        count(*) as category_rows,
        sum(sale.tickets_available) as available,
        sum(sale.tickets_sold - sale.tickets_refunded + sale.tickets_complimentary) as valid_tickets
    from vl.ticket_sale as sale
    group by sale.fixture_id
)
select
    sum(tickets.category_rows) as sale_rows,
    count(*) as fixtures,
    min(tickets.category_rows) as fewest_categories,
    max(tickets.category_rows) as most_categories,
    sum(tickets.available) as available,
    sum(tickets.valid_tickets) as valid_tickets
from tickets;

-- B. Explain every empty seat. Compare against the independent turnstile
-- count at each match before adding up. Opposite errors could cancel out.
with tickets as (
    select
        sale.fixture_id,
        sum(sale.tickets_available) as available,
        sum(sale.tickets_sold - sale.tickets_refunded + sale.tickets_complimentary) as valid_tickets
    from vl.ticket_sale as sale
    group by sale.fixture_id
),
audit as (
    select
        gate.stage_code,
        gate.nominal_capacity - gate.turnstile_attendance as empty_seats,
        gate.nominal_capacity - gate.usable_capacity as held_back,
        tickets.available - tickets.valid_tickets as unissued,
        crowd.no_shows,
        tickets.available is distinct from gate.usable_capacity as capacity_error
    from vl.v_match_attendance as gate
    inner join vl.attendance as crowd
        on crowd.fixture_id = gate.fixture_id
    left join tickets
        on tickets.fixture_id = gate.fixture_id
)
select
    coalesce(audit.stage_code, 'ALL') as stage,
    count(*) as fixtures,
    sum(audit.empty_seats) as empty_seats,
    sum(audit.held_back) as held_back,
    sum(audit.unissued) as unissued,
    sum(audit.no_shows) as no_shows,
    count(*) filter (
        where audit.capacity_error
           or audit.empty_seats is distinct from audit.held_back + audit.unissued + audit.no_shows
    ) as exceptions
from audit
group by rollup (audit.stage_code)
order by grouping(audit.stage_code), audit.stage_code;

-- C. Who loses the largest share of ticket holders at the gate?
-- After the audit, entries plus no-shows gives us the valid ticket count.
with hosts as (
    select
        gate.host_club_id,
        gate.host_club_name,
        sum(crowd.no_shows) as no_shows,
        sum(gate.turnstile_attendance + crowd.no_shows) as valid_tickets
    from vl.v_match_attendance as gate
    inner join vl.attendance as crowd
        on crowd.fixture_id = gate.fixture_id
    where gate.stage_code = 'GROUP'
    group by gate.host_club_id, gate.host_club_name
),
rates as (
    select
        hosts.*,
        100.0 * hosts.no_shows / nullif(hosts.valid_tickets, 0) as rate
    from hosts
)
select
    rates.host_club_id,
    rates.host_club_name,
    rates.no_shows,
    rates.valid_tickets,
    round(rates.rate, 2) as no_show_pct
from rates
order by rates.rate desc nulls last, rates.host_club_id
limit 5;

-- D. Swap grounds. Restrict both sides to the group stage. The smaller
-- fixture ID goes on the left so the same pair cannot appear twice.
with games as (
    select
        fixture.fixture_id,
        fixture.home_club_id,
        fixture.away_club_id,
        gate.host_club_name,
        100.0 * gate.turnstile_attendance / nullif(gate.usable_capacity, 0) as occupancy
    from vl.fixture as fixture
    inner join vl.v_match_attendance as gate
        on gate.fixture_id = fixture.fixture_id
    where fixture.stage_code = 'GROUP'
),
pairs as (
    select
        a.fixture_id as fixture_a,
        b.fixture_id as fixture_b,
        a.host_club_name as host_a,
        b.host_club_name as host_b,
        a.occupancy as occupancy_a,
        b.occupancy as occupancy_b,
        abs(a.occupancy - b.occupancy) as gap
    from games as a
    inner join games as b
        on b.home_club_id = a.away_club_id
       and b.away_club_id = a.home_club_id
       and b.fixture_id > a.fixture_id
)
select
    pairs.fixture_a,
    pairs.fixture_b,
    pairs.host_a,
    pairs.host_b,
    round(pairs.occupancy_a, 2) as occupancy_a_pct,
    round(pairs.occupancy_b, 2) as occupancy_b_pct,
    round(pairs.gap, 2) as gap_points,
    count(*) over () as total_pairs
from pairs
order by pairs.gap desc nulls last, pairs.fixture_a
limit 5;

-- E. What if one in ten unissued places sold at the listed price?
-- Round down within each allocation. Fractions cannot move between games
-- or ticket categories. No-shows already held valid tickets.
with stock as (
    select
        sale.ticket_category_code,
        sale.tickets_available - sale.tickets_sold
            + sale.tickets_refunded - sale.tickets_complimentary as unissued,
        sale.unit_price
    from vl.ticket_sale as sale
)
select
    coalesce(stock.ticket_category_code, 'ALL') as category,
    sum(stock.unissued) as unissued,
    sum(floor(stock.unissued * 0.10)) as extra_tickets,
    sum(floor(stock.unissued * 0.10) * stock.unit_price) as extra_gross_gbp
from stock
group by rollup (stock.ticket_category_code)
order by grouping(stock.ticket_category_code), stock.ticket_category_code;

-- F. Choose five matches at five different hosts. Rank inside each host
-- before applying the five-match limit. Only then total the shortlist.
with matches as (
    select
        gate.host_club_id,
        gate.host_club_name,
        sale.fixture_id,
        sum(floor(0.10 * (sale.tickets_available - sale.tickets_sold
            + sale.tickets_refunded - sale.tickets_complimentary)) * sale.unit_price) as extra_gross_gbp
    from vl.ticket_sale as sale
    inner join vl.v_match_attendance as gate
        on gate.fixture_id = sale.fixture_id
    where gate.stage_code = 'GROUP'
    group by gate.host_club_id, gate.host_club_name, sale.fixture_id
),
ranked as (
    select
        matches.*,
        row_number() over (
            partition by matches.host_club_id
            order by matches.extra_gross_gbp desc, matches.fixture_id
        ) as host_choice
    from matches
),
shortlist as (
    select
        ranked.fixture_id,
        ranked.host_club_name,
        ranked.extra_gross_gbp
    from ranked
    where ranked.host_choice = 1
    order by ranked.extra_gross_gbp desc, ranked.fixture_id
    limit 5
)
select
    shortlist.fixture_id,
    shortlist.host_club_name,
    shortlist.extra_gross_gbp,
    sum(shortlist.extra_gross_gbp) over () as shortlist_gbp
from shortlist
order by shortlist.extra_gross_gbp desc, shortlist.fixture_id;
