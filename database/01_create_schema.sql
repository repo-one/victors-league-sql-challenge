-- =====================================================================
-- Victors League - The Business of Football
-- File 01: create the schemas
--
-- Connect to victors_league first. Fails, changing nothing, if the
-- schemas exist. To start again use maintenance/reset_database.sql.
-- =====================================================================

begin;

-- Stop if this is the wrong connection. Nothing has been created yet.
do $$
begin
    if current_database() <> 'victors_league' then
        raise exception 'You are connected to the database "%", not "victors_league". Nothing was installed. Run 00_create_database.sql if you have not done so, connect to victors_league, then run this file again.',
            current_database();
    end if;
end;
$$;

create schema vl;
create schema vl_staging;
create schema vl_practice;

comment on schema vl is 'Victors League canonical training data. Valid rows only.';
comment on schema vl_staging is 'Unvalidated import rows for the Day 18 controls. No foreign keys, on purpose.';
comment on schema vl_practice is 'Isolated part-paid settlement snapshot for Day 20. Never read by the vl reports.';

commit;
