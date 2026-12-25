# Installation guide

This guide starts from nothing and ends with a working `victors_league` database. You do not need any database experience. If you prefer a terminal, go to [install with psql instead](#install-with-psql-instead).

Everything runs on your own computer.

## 1. Install the software

| Software | What it does | Where to get it |
| --- | --- | --- |
| PostgreSQL 16 or later | Stores the data and runs the SQL | [postgresql.org/download](https://www.postgresql.org/download/) |
| DBeaver Community | The window where you write SQL and read results | [dbeaver.io/download](https://dbeaver.io/download/) |

While installing PostgreSQL:

- **Write down the password** you choose for the `postgres` user. You need it in step 3.
- **Keep the port at 5432** unless the installer says it is taken. If it offers another number, write that down.
- You can skip any offer of extra tools at the end.

## 2. Download the course

On the repository page choose **Code**, then **Download ZIP**. Unpack the ZIP before you open anything in it. The files you need are in the `database` folder.

## 3. Connect DBeaver to PostgreSQL

A new server already has a database called `postgres`. You connect to it once, to create the course database.

1. In DBeaver, choose **Database > New Database Connection**.
2. Choose **PostgreSQL** and continue.
3. Fill in these fields:

   | Field | Value |
   | --- | --- |
   | Host | `localhost` |
   | Port | `5432`, or the number you wrote down |
   | Database | `postgres` |
   | Username | `postgres` |
   | Password | The one you chose in step 1 |

4. Select **Test Connection ...**. The first time, DBeaver may ask to download the driver files. Choose **Download**, or accept the prompt, and wait for it to finish.
5. When the test succeeds, select **Finish**.

## 4. Learn the two ways to run SQL

This difference causes more trouble than anything else in the setup.

| Menu action | What it runs | When to use it |
| --- | --- | --- |
| **SQL Editor > Execute SQL script** | Every statement in the file | Install files, checks and resets |
| **SQL Editor > Execute SQL query** | Only the statement at the cursor, or the text you selected | Trying one query |

Both are also in the right-click menu of the editor, under **Execute**. Keyboard shortcuts vary between systems, so this guide uses the menu names. They come from DBeaver 25.0.5. Other versions may differ slightly: **Execute SQL query** is also called **Execute SQL Statement**.

The two actions appear in the **SQL Editor** menu only while an SQL file or editor is open and active.

## 5. Create the database

1. Open `database/00_create_database.sql` in DBeaver. Choose **File > Open File...** and find it in the folder you unpacked.
2. Look at the connection box on the toolbar. Its tooltip is **Active datasource**. It must show the `postgres` connection from step 3. If it is empty or shows something else, click it and choose the right one.
3. Check that the connection is in **Auto-commit** mode, using the transaction mode button on the toolbar. If its menu offers **Switch to auto-commit**, choose that. PostgreSQL cannot create a database inside a transaction.
4. Choose **SQL Editor > Execute SQL script**.

This makes an empty database called `victors_league`.

## 6. Connect to the new database

Make a second connection. It is safer than changing the first one, because you can always see which database you are in.

1. Repeat step 3, but type `victors_league` in the **Database** field.
2. Test it and finish.
3. Give the connection a clear name, such as `Victors League`. To rename it later, use the right-click menu in the **Database Navigator**.

Use this connection for everything from now on.

## 7. Run files 01 to 09

Run them one at a time, in this order:

| Order | File | What it does |
| ---: | --- | --- |
| 1 | `01_create_schema.sql` | Creates three schemas, which are folders for tables |
| 2 | `02_create_tables.sql` | Creates the empty tables |
| 3 | `03_constraints.sql` | Adds the rules that keep the data valid |
| 4 | `04_indexes.sql` | Adds indexes |
| 5 | `05_seed_data.sql` | Loads clubs, people, contracts and rules |
| 6 | `06_competition_fixtures.sql` | Loads the draw, matches, tickets and match costs |
| 7 | `07_views_and_functions.sql` | Creates the views and functions |
| 8 | `08_derived_postings.sql` | Calculates and stores payroll and transfers |
| 9 | `09_staging_and_practice.sql` | Loads the practice data and control totals |

For each file:

1. Open it.
2. Check that **Active datasource** shows your `victors_league` connection. A newly opened file may not be connected to anything.
3. Choose **SQL Editor > Execute SQL script**.
4. Wait for it to finish, and check that no error appears before you open the next file.

If DBeaver warns that a script is large, or asks whether to turn off fetching results, you can accept. The install files do not return results that you need to read.

Each file loads completely or not at all. If one fails, read the message, run `rollback;` as a single statement, fix the cause and run the same file again. Do not go on to the next file.

## 8. Confirm where you are

Open a new SQL editor on the `victors_league` connection. Run this as one statement:

```sql
select current_database() as database_name,
       current_schema() as default_schema,
       current_setting('server_version') as postgresql_version;
```

`database_name` should be `victors_league`. `default_schema` will normally be `public`, and that is fine. The course tables are in the schema `vl`, and every query names it, as in `vl.club`.

To see the new tables, right-click the connection in the **Database Navigator** and choose **Refresh**. Then open the database, **Schemas**, **vl** and **Tables**.

## 9. Read your first result

```sql
select club_id, club_name, country_name
from vl.v_club_directory
order by club_id;
```

The result grid opens below the editor. Each row is one club and each column is one fact about it. A cell showing `[NULL]` has no value, which is different from zero or an empty word. DBeaver fetches long results in parts, so the number of rows on screen is not always the full count.

## 10. Run the smoke check

Open `database/checks/smoke_check.sql` on the `victors_league` connection and run it as a script. It returns two results, each in its own tab:

1. **One row, `right_database`.** It says whether you are connected to `victors_league` and whether the tables are there. If it says `fail`, follow the advice in the `detail` column. The second query then stops with an error, which is expected.
2. **A list of 12 checks**, from `database` to `settlement_not_started`. They cover the PostgreSQL version, the main row counts, two money totals and the accented names.

Every row should say `pass`. The last one changes to `note` once you have started a settlement, which is not a fault. If `accented_names` fails, see [accented names look wrong](#accented-names-look-wrong).

For a full check, run `database/checks/run_all_checks.sql` as a script. It stops with an error if anything fails, and it leaves the course data unchanged.

You are ready. Continue with the [execution guide](execution_guide.md).

## Common problems

| What you see | Likely cause | What to do |
| --- | --- | --- |
| Connection refused | PostgreSQL is not running, or the port is wrong | Start the PostgreSQL service and check the port number |
| Password authentication failed | Wrong password or username | Use the `postgres` user and the password from the installation |
| `CREATE DATABASE cannot run inside a transaction block` | DBeaver is in manual commit mode | Switch to **Auto-commit** on the toolbar and run file 00 again |
| `permission denied to create database` | Your user may not create databases | Connect as `postgres`, or ask whoever manages the server |
| `database "victors_league" already exists` | File 00 has already been run | Go on to step 6. To start again, see [the reset steps](execution_guide.md#start-again-from-the-beginning) |
| `option "locale_provider" not recognized` in file 00, or `postgresql_version` fails the smoke check | PostgreSQL is older than version 16 | Install version 16 or later. You may have two versions on different ports |
| `ICU is not supported in this build` | This copy of PostgreSQL was built without language support | Install PostgreSQL from the official download page |
| `schema "vl" already exists` | File 01 has already been run | Go on to the next file you have not run, or reset |
| `relation "vl.club" does not exist` | Wrong connection, or the install did not finish | Read the first result of the smoke check. It says which |
| `You are connected to the database "postgres", not "victors_league"` | File 01 ran on the first connection. It stopped before creating anything | Run `rollback;`, change the file to the `victors_league` connection and run it again |
| Only one thing happened | You ran one statement, not the script | Choose **Execute SQL script** |
| `current transaction is aborted` | An earlier statement failed | Run `rollback;`, then fix the first error |
| Tables do not appear in the navigator | The navigator is out of date | Refresh the connection |

### Accented names look wrong

Names such as Leões FC should show their accents. If the smoke check reports `accented_names` as `fail`, or names look like `LeÃµes`, the files were read with the wrong text encoding. They are saved as UTF-8.

- **In DBeaver:** choose **Window > Preferences**, open **General > Workspace** and set **Text file encoding** to UTF-8. Close and reopen the files.
- **In `psql`:** set `PGCLIENTENCODING` as shown below.

Then [reset and install again](execution_guide.md#start-again-from-the-beginning).

## Install with `psql` instead

**These commands are for a terminal, not for DBeaver.** `psql` is the command-line client that comes with PostgreSQL. Run the commands from the repository folder. Each one asks for the password. Add `-p` and the number if your port is not 5432.

`ON_ERROR_STOP` makes `psql` stop at the first error. Without it, `psql` carries on and the real cause is easy to miss.

macOS or Linux:

```bash
export PGCLIENTENCODING=UTF8

psql -h localhost -U postgres -d postgres -v ON_ERROR_STOP=1 -f database/00_create_database.sql

for file in database/0[1-9]_*.sql; do
  psql -h localhost -U postgres -d victors_league -v ON_ERROR_STOP=1 -f "$file" || break
done

psql -h localhost -U postgres -d victors_league -v ON_ERROR_STOP=1 -f database/checks/smoke_check.sql
```

Windows PowerShell:

```powershell
$env:PGCLIENTENCODING = 'UTF8'

psql -h localhost -U postgres -d postgres -v ON_ERROR_STOP=1 -f database/00_create_database.sql

foreach ($file in Get-ChildItem database/0[1-9]_*.sql | Sort-Object Name) {
  psql -h localhost -U postgres -d victors_league -v ON_ERROR_STOP=1 -f $file.FullName
  if ($LASTEXITCODE -ne 0) { break }
}

psql -h localhost -U postgres -d victors_league -v ON_ERROR_STOP=1 -f database/checks/smoke_check.sql
```

If Windows cannot find `psql`, open the SQL Shell that PostgreSQL installed, or add the `bin` folder of your PostgreSQL installation to your path.
