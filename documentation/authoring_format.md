# Lesson file format

Every day has two files in `daily-challenges/`:

| File | Purpose |
| --- | --- |
| `day-NN.sql` | The runnable code: exactly five exercises, each with a standard and an overkill solution. |
| `day-NN.md` | The lesson: the business request, hints, explanations and results. |

The same `day-NN.sql` is opened by a learner in DBeaver and run by the automated check on GitHub. The markers described here are ordinary SQL comments, so DBeaver ignores them.

## 1. A minimal example

```sql
-- @day: 01
-- @title: Meet the clubs
-- @format: 1

-- =====================================================================
-- @exercise D01-Q01: Show the complete club register
-- @kind: read
-- @order: club_id
-- =====================================================================

-- @standard
select club_id, club_name
from vl.v_club_directory
order by club_id;
-- @end

-- @overkill
-- Step 1: how many clubs should I expect?
select count(*) as clubs_expected
from vl.club;

-- Answer: the same register, with every column qualified
select directory.club_id, directory.club_name
from vl.v_club_directory as directory
order by directory.club_id;
-- @end
```

Repeat the exercise section for `D01-Q02` to `D01-Q05`.

## 2. Rules for the whole file

1. Start with `@day`, `@title` and `@format: 1`. The day must match the file name and always has two digits.
2. Write exactly five exercises, `DNN-Q01` to `DNN-Q05`, in that order.
3. Give each exercise its settings, then one `@standard` block and one `@overkill` block. Finish every block with `-- @end`.
4. Put SQL only inside blocks. Ordinary comments can go anywhere.
5. Finish every statement with a semicolon.
6. Start each marker on its own line with `-- @`. An unknown or misspelt marker is reported as an error.
7. Use the schema name in every table reference, such as `vl.club`. Each block runs in a new connection, so nothing carries over from an earlier block.
8. Avoid client commands such as `\d`, and avoid parameters such as `:club_id`. Both behave differently in DBeaver and `psql`.
9. Write function bodies between `$$` markers. The `begin atomic` form is not supported.
10. Use dates from `vl.named_date`, never `current_date`. Show a kick-off time with `at time zone 'Europe/London'`, because the display otherwise depends on the reader's computer.

## 3. Exercise settings

These lines go between `@exercise` and `@standard`.

| Setting | Values | Default |
| --- | --- | --- |
| `@kind` | `read`, `write` or `control` | Required |
| `@order` | The requested sort, such as `total_income desc, club_id`, or `none` | Required for `read` |
| `@baseline` | `clean`, or the path of a setup script from the repository root | `clean` |
| `@transaction` | `none`, `rollback` or `commit` | `none` |

### Kind

| Kind | Use it when | What must agree between the two solutions |
| --- | --- | --- |
| `read` | The answer is a result grid and nothing changes | The answer grid |
| `write` | The exercise changes data or objects | The state check |
| `control` | The exercise shows a behaviour, such as a query plan or a refused change | The state check |

A `read` exercise runs with changes switched off. It fails if it tries to insert, update, delete or create anything, including a temporary table. Use `write` or `control` instead.

### Order

If the request asks for an order, name it. Both answers must then return the same rows in the same sequence, and each answer must have its own `order by`. Finish the sort with a unique column so ties cannot move.

If no order was requested, write `none`. The same rows must appear the same number of times, in any sequence.

### Baseline

`clean` is the database straight after installation. If an exercise needs something else, name one setup script:

```sql
-- @baseline: database/scenarios/setup_day21.sql
```

Each solution of a `write` or `control` exercise gets its own fresh copy of the baseline. No exercise can depend on an earlier exercise. In the lesson, tell the learner to run the setup script first.

### Transaction

| Value | Meaning |
| --- | --- |
| `none` | No `begin`, `commit` or `rollback`. The data is the same afterwards, so the block removes anything it creates. |
| `rollback` | The block contains a visible `begin;` and finishes its last transaction with `rollback;`. The data is the same afterwards. |
| `commit` | The changes stay. Tell the learner how to reset. |

A `write` exercise must use `rollback` or `commit`. A `read` exercise must use `none`.

## 4. The answer and the steps before it

The answer is the **last statement in the block that returns a grid**. Every earlier grid is an inspection step. Put `-- Step 1:`, `-- Step 2:` and `-- Answer:` comments above them so a learner can follow. Those comments are for people; the check does not read them.

A statement such as `rollback;` returns no grid, so it can follow the answer.

The two answers of a `read` exercise must match exactly:

- the same column names in the same sequence
- the same values, including decimal places: `1.5` and `1.50` do not match
- the same number of rows, including repeated rows

Put debugging columns in an earlier step, not in the answer.

## 5. The state check

A `write` or `control` exercise needs one `@check` block after the two solutions. It holds one or more queries that show the state that matters. Every query starts with `select` or `with`.

```sql
-- =====================================================================
-- @exercise D18-Q05: Watch a rollback protect the expense table
-- @kind: write
-- @transaction: rollback
-- =====================================================================

-- @standard
begin;

insert into vl.expense (...) values (...);

-- Answer: the new row is visible inside the transaction
select expense_ref, amount
from vl.expense
where expense_ref = 'TEST-D18';

rollback;
-- @end

-- @overkill
...
-- @end

-- @check
select count(*) as expense_rows, sum(amount) as expense_total
from vl.expense;
-- @end
```

The automated check runs these queries for you:

| Transaction | When the check runs | What must be true |
| --- | --- | --- |
| `none` | Before and after the block | Nothing changed |
| `rollback` | Before the block, just before the last `rollback;`, and after the block | Inside the transaction, both solutions show the same state. Afterwards, everything is back as it was. |
| `commit` | Before and after the block | Both solutions leave the same state. |

For a `write` exercise the check must also notice the change. If it shows the same state before and during the change, it is looking at the wrong thing and the exercise fails.

The check also runs before the block, so it must not name a table that the block creates. Ask the catalogue instead, for example `select to_regclass('vl_lab.ticket_scan') is not null as table_exists;`.

Leave out values that differ on every run, such as identity numbers and recorded times. Use business references instead.

For a query plan exercise, set the kind to `control` and let the check return the rows of the query being explained. Plans and timings are saved but never compared.

## 6. A statement that is meant to fail

Put the expected PostgreSQL error code on the line above the statement:

```sql
begin;

savepoint before_bad_row;

-- @expect-error: 23503
insert into vl.expense (...) values (...);

rollback to savepoint before_bad_row;

rollback;
```

The exercise fails if the statement succeeds or gives another error. Common codes:

| Code | Meaning |
| --- | --- |
| `23503` | The referenced row does not exist |
| `23505` | The value must be unique |
| `23514` | A check rule refused the value |
| `23502` | A required value is missing |
| `P0001` | A `raise exception` without its own code |
| `VL100` to `VL105` | A settlement function refused the request; the function's source names the reason |

After an error, PostgreSQL refuses every statement until you roll back. Use a savepoint if you want to continue inside the transaction. Without one, the automated check cannot look inside the transaction and says so in its summary; it still proves that nothing was left behind.

In DBeaver the error appears on screen. Tell the learner to expect it and to run the rollback next.

## 7. Optional session block

If all five exercises need the same connection setting, add one block above the first exercise. It runs before every solution.

```sql
-- @session
set work_mem = '4MB';
-- @end
```

## 8. The companion `day-NN.md`

Start with the day title, one paragraph on the situation, and links to the SQL file and the installation guide. Then write one `## DNN-QNN · Title` section for each exercise, with these headings in this order:

| Heading | Content |
| --- | --- |
| `### Purpose` | Level, prior knowledge, the business request with its period, owner and measure, and how the answer is used |
| `### Before you start` | Baseline, tables to open, what one row represents, and the columns to expect. For a change, what will change and how to reset it |
| `### Your turn` | The task, two hints that build on each other, and a self-check that does not give the answer away |
| `### Standard solution` | The SQL, an explanation of each part, and a common mistake with a check that finds it |
| `### Overkill solution` | The SQL, why the extra steps exist, and what they cost |
| `### Verified results` | The result previews, the full row count and the order |
| `### What it means` | The result in plain business language, a decision it informs, and its limits |
| `### Could we simplify or skip this?` | The guarantee that would remove work, what proves it, and what breaks without it |
| `### Try one more thing` | One small extension, how to verify it, and what the reader can now explain |

The SQL shown in the lesson must be the same as the SQL in `day-NN.sql`.

### Where the results come from

Never type a result by hand. Copy it from the output of a passing run:

| File in `ci-output/` | Content |
| --- | --- |
| `summary.md` | One line for every step and exercise: pass or fail, and why |
| `day-NN/DNN-QNN.standard.md` | Preview of the standard answer: first 10 rows and the total row count |
| `day-NN/DNN-QNN.overkill.md` | Preview of the overkill answer |
| `day-NN/DNN-QNN.standard.csv` | The complete answer |
| `day-NN/DNN-QNN.standard.step-1.md` | Preview of inspection step 1 |
| `day-NN/DNN-QNN.standard.check-inside.md` | State check inside the transaction; `check-before` and `check-after` show the other two moments |

Paste the preview into `### Verified results` as it is. In a wide preview you may delete columns; name the ones you left out. A missing value appears as `[NULL]`, as it does in DBeaver.

Copy previews from the PostgreSQL 16 output. The course is also tested on PostgreSQL 18, and the combined summary lists any answer that differs between the two.

## 9. Reports

Files in `reports/` hold ordinary queries that end with semicolons. They run with changes switched off, and each must return at least one grid. If a report needs a setup script, put `-- @baseline: database/scenarios/setup_day21.sql` near the top.

## 10. Check a file before you submit it

This finds format mistakes without a database:

```
python tools/ci/lesson_format.py daily-challenges/day-01.sql
```

To limit an automated run, put a line such as `[days: 5]`, `[days: 1-3,7]` or `[days: none]` in the commit message. A limited run always installs and checks the database, then runs only those days. Add `reports` to the list to include the reports, as in `[days: 21,reports]`.
