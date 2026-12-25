-- =====================================================================
-- Victors League - The Business of Football
-- Run every check and stop with an error if any of them fails.
--
-- Leaves the training data unchanged. The results stay in the temporary
-- table check_result until you disconnect.
-- =====================================================================

drop table if exists pg_temp.check_result;

create temporary table check_result as
select 'integrity' as suite, c.* from vl.integrity_check() c
union all
select 'scenario', c.* from vl.scenario_check() c
union all
select 'negative control', c.* from vl.negative_control() c
union all
select 'settlement control', c.* from vl.settlement_control() c;

select check_name, status, detail
from check_result
order by case status when 'fail' then 1 when 'skip' then 2 else 3 end, suite, check_name;

do $$
declare
    l_failed text;
    l_count  integer;
    l_total  integer;
begin
    select count(*) filter (where status = 'fail'), count(*),
           string_agg(check_name || ' (' || coalesce(detail, 'no detail') || ')', E'\n  ' order by suite, check_name)
               filter (where status = 'fail')
      into l_count, l_total, l_failed
      from check_result;
    if l_count > 0 then
        raise exception E'% of % checks failed:\n  %', l_count, l_total, l_failed;
    end if;
    raise notice '% checks run, none failed', l_total;
end;
$$;
