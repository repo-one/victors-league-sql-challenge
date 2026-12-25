-- =====================================================================
-- Victors League - The Business of Football
-- Integrity checks, one block at a time. Every row should say pass.
--
-- The checks themselves are functions in file 07, so there is one copy.
-- =====================================================================

-- 1. Counts, results, bracket, capacity, contracts, reconciliation, awards.
select * from vl.integrity_check();

-- 2. The planted cases that lessons rely on.
select * from vl.scenario_check();

-- 3. Fifteen invalid changes that the database must refuse.
select * from vl.negative_control();

-- 4. A full settlement, its refusals and a retry, all undone afterwards.
select * from vl.settlement_control();
