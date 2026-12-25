# Contributing

Corrections and questions are welcome. Please open an issue first if you want to change a lesson result, a competition rule or a financial rule, because later lessons may depend on it.

## Report a problem

Include:

- the exercise ID, such as `D05-Q03`, and whether you ran the standard or the overkill solution
- your PostgreSQL version, from `select version();`
- what you expected and what you saw
- whether you had changed the data since your last reset

## Change a lesson

1. Read the [lesson file format](documentation/authoring_format.md).
2. Edit `daily-challenges/day-NN.sql` and copy the same SQL into `day-NN.md`.
3. Check the format:

   ```
   python tools/ci/lesson_format.py daily-challenges/day-01.sql
   ```

4. Push a branch to your fork. If GitHub Actions is on there, the check installs the database on PostgreSQL 16 and 18, runs every solution, and compares the standard answer with the overkill answer.
5. Open the run on the Actions page, download the output, and copy the result previews from it. Never type a result by hand.

## Run the full check yourself

You need Python 3.10 or later, `psql`, and a PostgreSQL server you can throw away. The check **deletes and recreates** the `victors_league` database.

```
PGHOST=localhost PGUSER=postgres python tools/ci/verify.py --days 5
```

The results are in `ci-output/`; start with `summary.md`.

The tools have their own tests, which need no database:

```
python -m unittest discover -s tools/ci/tests
```

## House style

- Lower-case SQL, one clause per line, meaningful aliases and the schema name on every table.
- UK English, short sentences, amounts in GBP.
- Fixed dates from `vl.named_date`, never today's date.
- Fictional data only. Do not add real people, companies or amounts.
