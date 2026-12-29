-- =====================================================================
-- Victors League - The Business of Football
-- Report: competition revenue
-- Organiser only, 2026, in GBP. One row per income category, then a total.
-- Recognised income is earned; received is cash banked by 28 December.
-- =====================================================================

with recognised as (
    select i.category_code, sum(i.amount) as amount
    from vl.v_income_recognised i
    where i.owner_id = 1 and i.period_id between 202601 and 202612
    group by i.category_code
), received as (
    select x.category_code, sum(x.amount) as amount
    from (select c.category_code, r.amount
          from vl.receipt r
          join vl.contract_instalment n on n.instalment_id = r.instalment_id
          join vl.commercial_contract c on c.contract_id = n.contract_id
          where r.receiver_id = 1 and r.received_on between date '2026-01-01' and date '2026-12-28'
          union all
          select i.category_code, i.amount
          from vl.v_income_recognised i
          where i.owner_id = 1 and i.source_table = 'ticket_sale') x
    group by x.category_code
), budget as (
    select b.category_code, b.amount
    from vl.central_budget_line b
    join vl.finance_category c on c.category_code = b.category_code
    where c.direction = 'income'
)
select coalesce(c.category_name, 'Total') as category,
       sum(coalesce(b.amount, 0)) as budget,
       sum(coalesce(g.amount, 0)) as recognised,
       sum(coalesce(g.amount, 0) - coalesce(b.amount, 0)) as over_or_under_budget,
       sum(coalesce(r.amount, 0)) as received,
       sum(coalesce(g.amount, 0) - coalesce(r.amount, 0)) as recognised_not_received
from vl.finance_category c
left join budget b     on b.category_code = c.category_code
left join recognised g on g.category_code = c.category_code
left join received r   on r.category_code = c.category_code
where c.direction = 'income' and (b.amount is not null or g.amount is not null)
group by rollup (c.category_name)
order by grouping(c.category_name), recognised desc, category;
