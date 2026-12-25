-- =====================================================================
-- Victors League - The Business of Football
-- Full reset. DELETES the schemas vl, vl_staging, vl_practice and vl_lab
-- with everything in them, including any objects you added.
--
-- Not an install step. Run it only to start again, then run files 01 to
-- 09. It refuses to run in a database not named victors_league.
-- In DBeaver, run the whole script, not one statement.
-- =====================================================================

begin;

do $$
begin
    if current_database() <> 'victors_league' then
        raise exception 'Connected to %, not victors_league. Nothing was deleted.', current_database();
    end if;
    raise notice 'Clearing the Victors League schemas in %', current_database();
    drop schema if exists vl_lab cascade;
    drop schema if exists vl_practice cascade;
    drop schema if exists vl_staging cascade;
    drop schema if exists vl cascade;
end;
$$;

commit;
