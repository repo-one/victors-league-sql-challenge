-- =====================================================================
-- Victors League - The Business of Football
-- Report: competition expenses
-- Organiser only, 2026, in GBP. One row per operating cost category, then a
-- total. Leaves out the broadcast distribution and prizes: they are shares
-- paid to clubs, not operating costs.
-- =====================================================================

with recognised as (
    select e.category_code, sum(e.amount) as amount
    from vl.v_expense_recognised e
    where e.owner_id = 1 and e.movement_class <> 'distribution'
      and e.period_id between 202601 and 202612
    group by e.category_code
), budget as (
    select b.category_code, b.amount
    from vl.central_budget_line b
    join vl.finance_category c on c.category_code = b.category_code
    where c.direction = 'expense'
)
select coalesce(c.category_name, 'Total') as category,
       sum(coalesce(b.amount, 0)) as budget,
       sum(coalesce(g.amount, 0)) as recognised,
       sum(coalesce(b.amount, 0) - coalesce(g.amount, 0)) as under_or_over_budget
from vl.finance_category c
left join budget b     on b.category_code = c.category_code
left join recognised g on g.category_code = c.category_code
where c.direction = 'expense' and (b.amount is not null or g.amount is not null)
group by rollup (c.category_name)
order by grouping(c.category_name), recognised desc, category;
