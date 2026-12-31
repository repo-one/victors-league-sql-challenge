# Victors League — The Business of Football

[![Verify course](https://github.com/repo-one/victors-league-sql-challenge/actions/workflows/verify.yml/badge.svg)](https://github.com/repo-one/victors-league-sql-challenge/actions/workflows/verify.yml)

Thirty-two fictional football clubs enter one tournament, and you are the analyst helping to run it. Matches, tickets, sponsors, wages and prize rules are all in a PostgreSQL database that you install on your own computer. Over 21 lesson-days you go from listing the clubs to showing exactly what each one is owed, what it was paid and why.

The course has 105 follow-along exercises, five a day, each with two runnable solutions. It ends with one final settlement.

## Start here

You need PostgreSQL 16 or later and DBeaver, a free database client. Python is not needed.

1. On this page choose **Code**, then **Download ZIP**, and unpack it. You can also clone the repository with git.
2. Connect to your server's `postgres` database and run `database/00_create_database.sql`.
3. Connect to the new `victors_league` database and run files `01` to `09` in the `database` folder, in order.
4. Run `database/checks/smoke_check.sql`. It returns two results: a one-line check that you are in the right database, then a list of 12 checks. Every row should say `pass`.
5. Open the [execution guide](documentation/execution_guide.md) and start with Day 1.

New to databases? The [installation guide](documentation/installation_guide.md) explains every step, including the common mistakes. If you already use `psql`, it has [the commands](documentation/installation_guide.md#install-with-psql-instead) too.

## Schedule

Lessons are released three per day from 25 to 31 December 2026. A lesson is linked once it is out.

<!-- schedule:start -->
| Day | Lesson | Phase | Published |
| ---: | --- | --- | --- |
| 1 | [Meet the clubs](daily-challenges/day-01.md) | 1. Learn the database | 25 December 2026 |
| 2 | [Filter club finances](daily-challenges/day-02.md) | 1. Learn the database | 25 December 2026 |
| 3 | [Stadiums and attendance](daily-challenges/day-03.md) | 1. Learn the database | 25 December 2026 |
| 4 | [Players and staff](daily-challenges/day-04.md) | 1. Learn the database | 26 December 2026 |
| 5 | [Build the first financial snapshot](daily-challenges/day-05.md) | 1. Learn the database | 26 December 2026 |
| 6 | [Fixtures and match results](daily-challenges/day-06.md) | 2. Work like an analyst | 26 December 2026 |
| 7 | [Commercial revenue](daily-challenges/day-07.md) | 2. Work like an analyst | 28 December 2026 |
| 8 | [Payroll and operating costs](daily-challenges/day-08.md) | 2. Work like an analyst | 28 December 2026 |
| 9 | [Group-stage standings](daily-challenges/day-09.md) | 2. Work like an analyst | 28 December 2026 |
| 10 | [Financial and sporting performance](daily-challenges/day-10.md) | 2. Work like an analyst | 28 December 2026 |
| 11 | [Broadcasting distributions](daily-challenges/day-11.md) | 3. Analyse the whole competition | 28 December 2026 |
| 12 | [Sponsorship timing](daily-challenges/day-12.md) | 3. Analyse the whole competition | 28 December 2026 |
| 13 | [Matchday contribution](daily-challenges/day-13.md) | 3. Analyse the whole competition | 29 December 2026 |
| 14 | [Payroll detail and windows](daily-challenges/day-14.md) | 3. Analyse the whole competition | 29 December 2026 |
| 15 | [Consolidated reporting](daily-challenges/day-15.md) | 3. Analyse the whole competition | 29 December 2026 |
| 16 | [Trends and a simple forecast](daily-challenges/day-16.md) | 3. Analyse the whole competition | 30 December 2026 |
| 17 | [Query performance](daily-challenges/day-17.md) | 4. Performance, controls and settlement | 30 December 2026 |
| 18 | [Financial controls](daily-challenges/day-18.md) | 4. Performance, controls and settlement | 30 December 2026 |
| 19 | [Calculate entitlements](daily-challenges/day-19.md) | 4. Performance, controls and settlement | 31 December 2026 |
| 20 | [Prepare the payments](daily-challenges/day-20.md) | 4. Performance, controls and settlement | 31 December 2026 |
| 21 | [Settle the season](daily-challenges/day-21.md) | 4. Performance, controls and settlement | 31 December 2026 |
<!-- schedule:end -->

The [exercise index](documentation/exercise_index.md) lists all 105 follow-along exercises, with the main SQL idea and the tables behind each one.

## How the season ended

Villans FC won the Victors League. The final against Giallorossi FC finished 1-1, and Villans FC won the shootout 3-1. [Day 21](daily-challenges/day-21.md) reads that result from the recorded match, checks every club's prize against the rules, and pays the approved batch through one controlled function.

After approved adjustments, the 32 clubs earned £92,587,654.33 in prizes, inside a pool limit of £100,000,000.00. Four finished reports show the closed season. Run them after Day 21, because the settlement and the dashboard change when the batch is paid:

| Report | What it shows |
| --- | --- |
| [Final standings](reports/tournament_standings.sql) | The eight group tables, every knockout tie and the final classification of all 32 clubs |
| [Prize distribution](reports/prize_distribution.sql) | What each club earned under the approved rules and adjustments, reconciled to the pool |
| [Final settlement](reports/final_settlement.sql) | What each club was approved, paid and still owed, with the payment list |
| [Competition dashboard](reports/competition_dashboard.sql) | The organiser's position at 28 December 2026, one row for each measure |

## Extra Time · The empty-seat audit

How many of the empty seats could the clubs actually have sold? Take on [six optional SQL challenges](bonus/README.md). Trace tickets from sale to turnstile, compare return fixtures and pick five matches for a sales trial. The pack includes hints, answer checks and a runnable SQL key. You can play through it before or after settlement on the same database.

## The four phases

| Phase | Days | What you can do by the end |
| --- | --- | --- |
| 1. Learn the database | 1–5 | Filter, sort, count and group, then build a first financial snapshot of every club |
| 2. Work like an analyst | 6–10 | Join tables safely, build group standings from results, rank clubs with window functions and calculate growth |
| 3. Analyse the whole competition | 11–16 | Reconcile contracts with cash, calculate running totals and rolling averages, consolidate accounts and make a simple forecast |
| 4. Performance, controls and settlement | 17–21 | Read query plans, find bad records, test controls and settle the season |

## The competition

- 32 clubs are drawn into eight groups of four.
- Each club plays six group matches. The top two in each group go through.
- The Round of 16, quarter-finals and semi-finals are played over two legs. The final is one match at a neutral ground.
- That makes 96 group matches and 29 knockout matches: 125 in all, from 1 September to 19 December 2026.
- The season is settled on 28 December 2026.

The full rules, including tie-breakers and the bracket, are in [COMPETITION_RULES.md](COMPETITION_RULES.md).

## What is in the database

| Area | What it holds |
| --- | --- |
| Competition | Clubs, venues, the draw, fixtures, results, the bracket and officials |
| Matchday | Attendance, and ticket sales in four categories for every match |
| People | Around 800 players, plus staff, with contracts and monthly payroll |
| Commercial | Sponsorship and media agreements, payment schedules and money received |
| Costs and cash | Operating costs, their payments, opening cash and the organiser's budget |
| Prizes | Versioned prize rules, an approved pool, adjustments and the settlement records |
| Controls | Deliberately faulty import rows and a part-paid practice settlement, kept away from the main data |

Every table and column is described in the [data dictionary](DATA_DICTIONARY.md).

## Architecture

Facts are stored once, in the `vl` schema. Standings, income, cash and entitlements are views that calculate from those facts, so there is no second copy to disagree. Payroll and transfers are the exception: the last stage of the install calculates them in SQL and stores them.

```mermaid
erDiagram
    entity ||--o| club : "is an owner"
    stadium ||--o| club : "home ground"
    club ||--o{ season_entry : "enters"
    season_entry ||--o{ fixture : "plays"
    knockout_tie |o--o{ fixture : "has legs"
    fixture ||--o| fixture_result : "ends in"
    fixture ||--o| attendance : "is counted in"
    fixture ||--o{ ticket_sale : "sells"
    club ||--o{ player_contract : "signs"
    player_contract ||--o{ player_payroll : "is paid by"
    entity ||--o{ staff_contract : "employs"
    staff_contract ||--o{ staff_payroll : "is paid by"
    entity ||--o{ commercial_contract : "earns from"
    commercial_contract ||--o{ contract_instalment : "is scheduled in"
    contract_instalment |o--o{ receipt : "is settled by"
    entity ||--o{ expense : "incurs"
    fixture |o--o{ expense : "causes"
    entity ||--o{ internal_transfer : "pays or receives"
    prize_pool ||--o{ settlement_batch : "limits"
    prize_ruleset ||--o{ settlement_batch : "prices"
    settlement_batch ||--o{ settlement_obligation : "owes"
    club ||--o{ settlement_obligation : "is owed"
    settlement_obligation ||--o{ settlement_payment : "is paid by"
```

This shows the core tables only. The [full diagrams](documentation/entity_relationships.md) are split by area, and [database architecture](documentation/database_architecture.md) explains the reasoning.

## Financial measures

| Measure | Definition |
| --- | --- |
| Contracted value | The total of an agreement over its whole term |
| Due | Instalments whose due date has arrived by a stated date |
| Recognised | Income earned or cost incurred in the period, whether or not cash has moved |
| Received or paid | Cash that has moved, on the date it moved |
| Operating result | External income plus operating transfers, less operating costs, before distributions |
| Post-distribution result | Operating result plus distributions, which are broadcast shares and prizes |
| Matchday contribution | The ticket owner's net receipts, less that owner's costs for the same match |
| Occupancy | Turnstile attendance divided by the usable capacity for that match |
| Entitlement | What the prize rules say a club has earned, after approved adjustments |
| Funding headroom | Organiser cash left for prizes after unpaid costs and the reserve |

[FINANCIAL_MODEL.md](FINANCIAL_MODEL.md) gives the exact definitions, the prize rules and the accounting checks.

## How the model handles uncertainty and controls

**Unknown is not zero.** A club that confirmed no income for a month has a return marked `nil`. A club that never replied has one marked `missing`. Annual figures work the same way: NULL means undisclosed, and `0.00` means the club reported nothing. Reports label the gap instead of showing a loss that may not exist.

**Approval is not payment.** An entitlement is only a calculation. A batch must be proposed by one person and approved by another before money can move. Prizes count as income on the approval date and as cash on the payment date, so the reports can show an approved debt that is still unpaid.

**A retry cannot pay twice, and a failure pays nobody.** `settle_batch` locks the prize pool, then checks the approval, amounts, pool limit and cash. If any check fails it raises an error, and the whole transaction rolls back. If the batch is already paid, it returns `already_settled` and adds no payments.

## A sample finding

**Before comparing club costs for 2025, the league has to chase two clubs.** This is the standard solution to D02-Q05, from [Day 2](daily-challenges/day-02.md). It covers the financial year 2025, as filed.

```sql
select
    club_name,
    disclosed_revenue,
    disclosed_operating_expenses,
    audit_status
from vl.v_club_disclosure
where financial_year = 2025
    and (
        disclosed_revenue is null
        or disclosed_operating_expenses is null
    )
order by club_name;
```

| club_name | disclosed_revenue | disclosed_operating_expenses | audit_status |
| --- | ---: | --- | --- |
| Kanaryalar FC | [NULL] | [NULL] | not_filed |
| Red Devils FC | 102573558.90 | [NULL] | unaudited |

Red Devils FC reported £102.6 million of revenue but did not disclose its operating costs. A search for clubs with costs above £30 million leaves it out without any warning, because PostgreSQL cannot say whether an unknown amount is above the limit. The club is missing from that list because its costs are unknown, not because they are low. Kanaryalar FC filed neither figure.

Sang et Or FC reported revenue of exactly `0.00` for the same year. It is correctly absent from this list: zero is an answer, and NULL is not.

## How every query is verified

GitHub Actions runs on every push, on PostgreSQL 16 and on PostgreSQL 18. Each run:

1. installs the database, resets it, installs it again and compares the two copies
2. runs the check suite, which includes invalid changes that the database must refuse
3. runs both solutions of every published exercise and compares their answers
4. once the Day 21 files are published, pays one batch from two sessions at the same time to test the locking, then runs the settlement report and the dashboard on the paid batch

The badge at the top shows the latest result. Click it to see the runs. The database, its checks and the published lessons have been run on PostgreSQL 16.16 and 18.7, and both gave the same answers.

## Where the data and names come from

The data is synthetic. A Python script with a fixed seed wrote the SQL files, so the same script always gives the same data. [data/README.md](data/README.md) explains how.

The club names are adapted from nicknames of the 36 clubs in the 2026/27 UEFA Champions League league phase. Thirty-two take part and four are reserves that never enter the database. [data/nickname-sources.md](data/nickname-sources.md) lists every source.

## Repository guide

| Location | Content |
| --- | --- |
| `database/` | Install files `00` to `09`, checks and reset scripts |
| `daily-challenges/` | The lessons and their SQL, added as they are released |
| `reports/` | Finished reports, added with the lessons that explain them |
| `videos/` | [Notes on the 21 short video scripts](videos/README.md) |
| `documentation/` | Guides, diagrams and the exercise index |
| `tools/` | The automated checks |

Corrections are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## Fictional data

All clubs, people, companies, venues, results and amounts here are fictional. Countries and cities are real places, used only as locations. This is an independent educational project. It is not affiliated with, endorsed by or sponsored by any competition, club, league or governing body.

## Licence

[MIT](LICENSE). Copyright (c) 2026 Tyson Nsimbe.
