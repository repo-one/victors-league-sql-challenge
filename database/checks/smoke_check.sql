-- =====================================================================
-- Victors League - The Business of Football
-- Smoke check: is this the right database, and did the install finish?
--
-- Read-only. In DBeaver, open this file against the victors_league
-- connection and run it. Every row should say pass. The last row shows
-- note once you have started a settlement; that is not a fault.
--
-- The first result works on any database. If it says fail, follow its
-- advice; the second statement will then stop with an error.
-- =====================================================================

-- 1. Are you in the right place?
select 'right_database' as check_name,
       case when current_database() = 'victors_league' and to_regclass('vl.club') is not null
            then 'pass' else 'fail' end as status,
       case when current_database() <> 'victors_league'
            then 'Connected to ' || current_database() || '. Switch to the victors_league connection.'
            when to_regclass('vl.club') is null
            then 'Connected to victors_league, but the tables are missing. Run files 01 to 09 in order.'
            else 'Connected to victors_league, and the tables are there.' end as detail;

-- 2. Did everything load?
select 1 as line, 'database' as check_name,
       case when current_database() = 'victors_league' then 'pass' else 'fail' end as status,
       'connected to ' || current_database() as detail
union all
select 2, 'postgresql_version',
       case when current_setting('server_version_num')::integer >= 160000 then 'pass' else 'fail' end,
       'version ' || current_setting('server_version')
union all
select 3, 'clubs', case when count(*) = 32 then 'pass' else 'fail' end, count(*) || ' of 32'
from vl.club
union all
select 4, 'groups', case when count(distinct group_code) = 8 then 'pass' else 'fail' end,
       count(distinct group_code) || ' of 8'
from vl.season_entry
union all
select 5, 'fixtures', case when count(*) = 125 then 'pass' else 'fail' end, count(*) || ' of 125'
from vl.fixture
union all
select 6, 'results', case when count(*) = 125 then 'pass' else 'fail' end, count(*) || ' of 125'
from vl.fixture_result
union all
select 7, 'players', case when count(*) = 816 then 'pass' else 'fail' end, count(*) || ' of 816'
from vl.player
union all
select 8, 'player_payroll', case when count(*) = 9564 then 'pass' else 'fail' end, count(*) || ' of 9564'
from vl.player_payroll
union all
select 9, 'broadcast_shares', case when coalesce(sum(amount), 0) = 40000000 then 'pass' else 'fail' end,
       'GBP ' || coalesce(sum(amount), 0) || ' of 40000000.00'
from vl.internal_transfer
where transfer_type = 'broadcast_distribution'
union all
select 10, 'organiser_contract_receipts', case when coalesce(sum(amount), 0) = 243000000 then 'pass' else 'fail' end,
       'GBP ' || coalesce(sum(amount), 0) || ' of 243000000.00'
from vl.receipt
where receiver_id = 1 and received_on >= date '2026-01-01'
union all
select 11, 'accented_names',
       case when count(*) = 1 then 'pass' else 'fail' end,
       case when count(*) = 1 then 'club 203 is stored correctly'
            else 'club 203 is garbled: the files were not read as UTF-8' end
from vl.club
where club_id = 203 and convert_to(club_name, 'UTF8') = decode('4c65c3b56573204643', 'hex')
union all
select 12, 'settlement_not_started', case when count(*) = 0 then 'pass' else 'note' end,
       count(*) || ' settlement batches'
from vl.settlement_batch
order by line;
