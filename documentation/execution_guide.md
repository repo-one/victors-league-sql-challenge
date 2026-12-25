# Execution guide

This guide explains how to work through a lesson-day, how to undo changes and what to do when a result does not match. Finish the [installation guide](installation_guide.md) first.

## Work through a day

Each released day has two files in `daily-challenges`:

| File | Use it to |
| --- | --- |
| `day-NN.md` | Read the lesson: the request, hints, explanations and results |
| `day-NN.sql` | Run the solutions |

1. Open the lesson in your browser and the SQL file in DBeaver.
2. Check that the connection box on the DBeaver toolbar, **Active datasource**, shows your `victors_league` connection.
3. Read the request and the notes on what one row should represent.
4. Open a new SQL editor and try it yourself. Use the hints if you are stuck.
5. Run the standard solution, then compare it with your answer.
6. Run the overkill solution. It reaches the same answer in smaller, more visible steps.

You do not need to finish one day before opening another. Each exercise starts from the installed database, or from a setup script that the lesson names.

## Run one solution

Every solution sits between two marker lines:

```sql
-- @standard
select club_id, club_name
from vl.v_club_directory
order by club_id;
-- @end
```

1. Select everything from `-- @standard` or `-- @overkill` down to its `-- @end`.
2. Choose **SQL Editor > Execute SQL script**. DBeaver runs the selected text.

If the block has several queries, you get several result tabs. The comments above each query say which one is the answer. It is the last one that returns a grid.

To run a single query from a block, place the cursor in it and choose **SQL Editor > Execute SQL query**.

The menu names come from DBeaver 25.0.5. In other versions **Execute SQL query** may be called **Execute SQL Statement**.

**Do not run the whole day file.** It is safe on most days, but you would get all ten solutions at once. On days that change data it could leave the database in a different state.

The `-- @check` blocks are for the automated tests. You can run them, but you do not have to.

## Exercises that change data

Lessons say clearly when an exercise writes. Most use this pattern:

```sql
begin;
-- the change
-- a query that shows the change
rollback;
```

`begin` opens a transaction. `rollback` undoes everything since then.

- Select the whole block, including `begin;` and `rollback;`, and run it as a script.
- No transaction runs across two exercises. Each one is complete in itself.
- Some exercises show an error on purpose. The lesson tells you which. After an error PostgreSQL refuses everything else until you roll back, so run `rollback;` as a single statement. If you see `current transaction is aborted`, the answer is the same.
- If you are not sure whether a transaction is still open, run `rollback;`. If nothing is open, PostgreSQL gives a harmless warning.
- Use **Auto-commit** mode in DBeaver. The scripts control their own transactions.

A rollback does not give back the numbers used by automatic ID columns, so those numbers can skip. Lessons use references such as `VL2026-FINAL` instead.

## Day 17: the disposable lab

`database/scenarios/day17_lab.sql` is released with Day 17. It creates a schema called `vl_lab` with one large table, and the last step removes it. Run it one step at a time. If you stop halfway, run this to clean up:

```sql
drop schema if exists vl_lab cascade;
```

## Day 21: the setup script

`database/scenarios/setup_day21.sql` is released with Day 21. Run the whole script before you start the day. It:

1. empties the settlement tables
2. proposes the batch `VL2026-FINAL`
3. approves it as a different person

You then have an approved batch that nobody has been paid from. D21-Q04 pays it. You do not need to have done Day 20, and you can run the script again whenever you want a fresh start.

## Reset scripts

Both are in `database/maintenance`. Run them as whole scripts.

| Script | What it clears | What it keeps |
| --- | --- | --- |
| `reset_settlement.sql` | All rows in `settlement_payment`, `settlement_event`, `settlement_obligation_component`, `settlement_obligation` and `settlement_batch`. It also restarts their numbering | Everything else, including results, prize rules, the pool and adjustments |
| `reset_database.sql` | The schemas `vl`, `vl_staging`, `vl_practice` and `vl_lab`, with **everything in them, including anything you added** | The empty `victors_league` database, and any other schema such as `public` |

`reset_database.sql` refuses to run in a database with another name. `reset_settlement.sql` cannot be undone, but you can rebuild its contents with the Day 21 setup.

### Start again from the beginning

1. Run `database/maintenance/reset_database.sql`.
2. Run files `01` to `09` again, in order. Do **not** run file `00`, because the database still exists.
3. Run `database/checks/smoke_check.sql`.
4. Right-click the connection in the **Database Navigator** and choose **Refresh**.

## Checks

These are in `database/checks`.

| Script | Use it when |
| --- | --- |
| `smoke_check.sql` | You want a quick look at whether you are in the right database and the install finished. It returns two results |
| `run_all_checks.sql` | You want every check in one list. It stops with an error if any fail |
| `integrity_checks.sql` | You want to run the check groups one at a time |
| `control_totals.sql` | You have a fresh install and want to compare it with totals calculated outside PostgreSQL |

If a settlement exists, `run_all_checks.sql` marks the settlement test as `skip` and `control_totals.sql` fails. Neither is a fault in the data. Run `reset_settlement.sql` first.

## When a result differs

Work through these in order:

1. **Row count.** Fewer or more rows than the lesson usually means a filter or a join is different.
2. **The whole block.** Check that you ran every line, and that you are looking at the last result tab.
3. **The connection.** Run `select current_database();`. It should return `victors_league`.
4. **The order.** If the request does not ask for an order, the same rows in another sequence are still correct.
5. **The settlement state.** Prizes count as income once a batch is approved, so a settlement left over from Day 20 or 21 changes the finance reports. Run `reset_settlement.sql`.
6. **An open transaction.** Run `rollback;` and try again.
7. **Accented names in another order.** The database must be created by file `00`, which fixes the sort rules.
8. **Changed data.** Run `run_all_checks.sql`. If something fails, reset and install again.

Query plans, costs and timings on Day 17 will differ from the lesson. The rows returned should not.

If it still differs on a fresh install, please report it. [CONTRIBUTING.md](../CONTRIBUTING.md) says what to include.
