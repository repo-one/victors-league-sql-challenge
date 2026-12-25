# Data

This folder explains where the data comes from. The data itself is in the SQL install files, so there is nothing to import.

| File | Content |
| --- | --- |
| [nickname-sources.md](nickname-sources.md) | The 36 real nicknames behind the club names, with sources, the selection rule and the four reserves |

## What is real and what is invented

Countries and cities are real places. The club names are adapted from real nicknames. Everything else is invented: people, companies, stadiums, associations, histories, results and amounts. Contact addresses use the reserved `.example` domain and cannot receive mail.

## How the seed is made

`tools/generate_seed.py` writes four files into `database/`:

| File | Content |
| --- | --- |
| `05_seed_data.sql` | Reference data, people, contracts, monthly income, general costs, budget and prize rules |
| `06_competition_fixtures.sql` | The draw, fixtures, results, tickets, attendance, officials, match costs and prize adjustments |
| `09_staging_and_practice.sql` | Faulty import rows, practice payments and the independent control totals |
| `checks/control_totals.sql` | The same totals, with queries that work them out again in PostgreSQL |

The generator uses seed `20261228` and seed version `1.0.0`. Both are printed at the top of each file it writes. It does not read the clock or your language settings, so the same version of the script is designed to write the same bytes every time.

Python writes facts only. PostgreSQL works out the standings, payroll, broadcast shares, income and prizes. The generator also calculates some of these privately, to produce the control totals. The checks compare those totals with PostgreSQL's own.

Some cases are planted on purpose, such as a tie, a missing return or a value exactly on a limit. Lessons rely on them, and `vl.scenario_check()` confirms that they are there.

## Regenerate the seed

You do not need this to follow the course. It needs Python 3.10 or later and no extra packages.

1. Open a terminal in the repository folder.
2. Write to a separate folder first, so you can compare before replacing anything:

   ```
   python tools/generate_seed.py --output seed-test
   ```

3. Compare the files in `seed-test` with those in `database`. With an unchanged script they should be identical.
4. To replace the files in `database`, run the script without `--output`.
5. Reset and reinstall the database, then run the checks. The [execution guide](../documentation/execution_guide.md#start-again-from-the-beginning) has the steps.

Change the generator, not the files it writes. If you change the seed or a rule, results in the lessons will no longer match yours. The script stops with an error if a change breaks a case that the lessons need.
