# Day 04 · Players and staff

Colleagues across the Victors League want lists of people. Who was in a squad on opening night? Who are the goalkeepers, and who earns more than a set salary? People move clubs and change jobs, so today I fix a date before I answer. I also learn when to trust a code and when to be careful with a typed title.

[SQL for today](day-04.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can list who was under contract on a given date. You can filter by a code, and search text for a pattern. You can also say who your filter left out, and why.

## One-minute recap

On [Day 03](day-03.md) I turned many rows into one figure. Three ideas from it come back today:

- `count(*)` counts rows. I put that count beside a figure, and today I use it to see who a list leaves out.
- A subquery is a query in brackets inside another query. Today it looks up a date.
- `group by` makes one row for each group.

From Day 02, remember that `between` keeps both ends of a range, and that a comparison with NULL never passes a filter. From Day 01, remember that text must match exactly, capitals included.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-04.sql](day-04.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.v_player_contract
order by player_contract_id
limit 5;
```

You should see five contracts, one on each row. Find `start_date` and `end_date`, because four of today's exercises depend on them.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. You can finish the day with Standard alone.

| Exercise | Jump to an answer |
| --- | --- |
| [D04-Q01 · Show one squad on a fixed date](#d04-q01--show-one-squad-on-a-fixed-date) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D04-Q02 · List the goalkeepers](#d04-q02--list-the-goalkeepers) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D04-Q03 · Find players above a salary limit](#d04-q03--find-players-above-a-salary-limit) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D04-Q04 · List the positions in use](#d04-q04--list-the-positions-in-use) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D04-Q05 · Search staff job titles](#d04-q05--search-staff-job-titles) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D04-Q01 · Show one squad on a fixed date

### Purpose

**Level:** Beginner · **You need:** `between` from Day 02, and a subquery from D03-Q02

> "Who was in the Gunners FC squad on 1 September 2026, the league's opening night? Some players moved clubs that day, so please don't send me today's squad." — Player Registration Officer

The measure is the list of players whose contract covers that date. An analyst uses a dated squad list to settle who belonged to a club on the day something happened.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_player_contract`, and `vl.named_date` for the date.
- **One row represents** one contract between a player and a club. In the answer, one row is one player in the squad.
- **Columns to expect:** `player_id`, `player_name`, `position_name`, `start_date`, `end_date`.

**A decision before we start:** the course keeps its dates in `vl.named_date`, and each has a code. The code for 1 September 2026 is `OPENING_NIGHT`. An **as-of date** is the day a list describes. It can be different from the day you run the query.

### Your turn

Return the Gunners FC players whose contract covers opening night, with their position and contract dates. Sort by player name, then by player ID.

<details>
<summary>Hint 1</summary>

Look at one contract. What must be true of its first day and its last day for the player to be in the squad on 1 September?

</details>

<details>
<summary>Hint 2</summary>

Put a subquery in brackets that returns `as_of_date` for the code `'OPENING_NIGHT'`. Then test that it is `between start_date and end_date`.

</details>

**Check yourself:** every squad in this league has 25 players, so you should have 25 rows. No start date should be later than 1 September 2026, and no end date earlier.

### Standard solution

```sql
select
    player_id,
    player_name,
    position_name,
    start_date,
    end_date
from vl.v_player_contract
where club_name = 'Gunners FC'
  and (
      select as_of_date
      from vl.named_date
      where date_code = 'OPENING_NIGHT'
  ) between start_date and end_date
order by player_name, player_id;
```

- `club_name = 'Gunners FC'` keeps the contracts of one club.
- The query in brackets looks up the date that belongs to the code.
- `between start_date and end_date` keeps a contract if the date falls inside it. Both ends count, because `end_date` is the last day covered.
- `player_id` is there because two people can share a name. It also settles the sort if they do.

On Day 02, `between` had a column on the left and two fixed amounts on the right. Here the fixed value is on the left, and each row brings its own range.

PostgreSQL also has `current_date`, which means the day the query runs. I avoid it here. The answer would then depend on when somebody ran it. From 1 July 2027, for example, Callum Ashworth would drop out, because that contract ends on 30 June.

**A common mistake:** leaving out the date. The view keeps contracts that have ended, so you get 26 rows instead of 25. The extra one is a player who has left. There is no error, and one extra name in a long list is easy to miss. To catch it, count the contracts without a date:

```sql
select
    count(*) as contracts,
    count(distinct contract.player_id) as different_players
from vl.v_player_contract as contract
where contract.club_name = 'Gunners FC';
```

This gives 26. If your list has 26 rows too, the date is missing from your filter.

### Overkill solution

```sql
-- Step 1: which day does each date code stand for?
select
    calendar.date_code,
    calendar.as_of_date,
    calendar.description
from vl.named_date as calendar
order by calendar.as_of_date;

-- Step 2: how many contracts does the club have if I ignore the date?
select
    count(*) as contracts,
    count(distinct contract.player_id) as different_players
from vl.v_player_contract as contract
where contract.club_name = 'Gunners FC';

-- Step 3: which contracts ended the day before, or started on the day?
select
    contract.player_id,
    contract.player_name,
    contract.start_date,
    contract.end_date
from vl.v_player_contract as contract
where contract.club_name = 'Gunners FC'
  and (
      contract.end_date = (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'PRE_TRANSFER'
      )
      or contract.start_date = (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'OPENING_NIGHT'
      )
  )
order by contract.start_date, contract.player_id;

-- Answer: the same squad, with the two ends of the contract tested separately
select
    contract.player_id,
    contract.player_name,
    contract.position_name,
    contract.start_date,
    contract.end_date
from vl.v_player_contract as contract
where contract.club_name = 'Gunners FC'
  and contract.start_date <= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'OPENING_NIGHT'
  )
  and contract.end_date >= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'OPENING_NIGHT'
  )
order by contract.player_name, contract.player_id;
```

Step 1 shows every code and the day it stands for. I check it because a misspelt code finds no date. The subquery then returns NULL, no contract passes, and I get an empty grid without an error.

<!-- verified-output:D04-Q01:overkill-step-1 -->
| date_code | as_of_date | description |
| --- | --- | --- |
| PRE_TRANSFER | 2026-08-31 | Squads the day before the 1 September transfers |
| OPENING_NIGHT | 2026-09-01 | Groups A to D have played once, groups E to H have not |
| AFTER_MD3 | 2026-09-30 | Halfway through the group stage |
| GROUP_END | 2026-10-28 | Final group tables |
| NOV_CLOSE | 2026-11-30 | Sponsor report date and forecast cut-off |
| SETTLEMENT | 2026-12-28 | Year close, cash cut-off and prize settlement |

6 rows.
<!-- /verified-output -->

Step 2 is the check from the last section. It counts all the contracts the view holds for the club, whatever their dates. There are 26, for 26 different players, so one of them was not in the squad of 25.

<!-- verified-output:D04-Q01:overkill-step-2 -->
| contracts | different_players |
| ---: | ---: |
| 26 | 26 |

1 row.
<!-- /verified-output -->

Step 3 looks at the two days around the transfers. It lists contracts that ended on 31 August or started on 1 September. There is one of each: Gastón Larrosa left, and Henrik Dahl arrived.

<!-- verified-output:D04-Q01:overkill-step-3 -->
| player_id | player_name | start_date | end_date |
| ---: | --- | --- | --- |
| 167 | Gastón Larrosa | 2023-07-01 | 2026-08-31 |
| 517 | Henrik Dahl | 2026-09-01 | 2030-06-30 |

2 rows.
<!-- /verified-output -->

Henrik Dahl should be in the answer. Gastón Larrosa should not, because their last day was the day before.

The answer replaces `between` with two comparisons. `start_date <=` the date means the contract has begun. `end_date >=` the date means it has not finished.

**What it costs:** three more queries, and the date is looked up twice in the answer. A change of date has to be made in both places, so I would keep `between` at work.

### Verified results

Both answers return the same 25 rows in the same sequence, sorted by `player_name`, then `player_id`. The tables show the first ten.

Standard:

<!-- verified-output:D04-Q01:standard -->
| player_id | player_name | position_name | start_date | end_date |
| ---: | --- | --- | --- | --- |
| 152 | Bilal Alaoui | Goalkeeper | 2026-01-01 | 2028-06-30 |
| 151 | Callum Ashworth | Goalkeeper | 2024-07-01 | 2027-06-30 |
| 173 | Cheikh Badji | Right winger | 2024-07-01 | 2030-06-30 |
| 164 | Emily Langstaff | Central midfielder | 2026-01-01 | 2030-06-30 |
| 170 | Freddie Birtles | Left winger | 2023-07-01 | 2027-06-30 |
| 165 | Freddie Garside | Central midfielder | 2025-07-01 | 2029-06-30 |
| 174 | Freddie Kershaw | Striker | 2026-01-01 | 2030-06-30 |
| 162 | Grace Ellershaw | Defensive midfielder | 2025-07-01 | 2030-06-30 |
| 158 | Hamed Sangaré | Left-back | 2023-07-01 | 2028-06-30 |
| 517 | Henrik Dahl | Attacking midfielder | 2026-09-01 | 2030-06-30 |

First 10 of 25 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D04-Q01:overkill -->
| player_id | player_name | position_name | start_date | end_date |
| ---: | --- | --- | --- | --- |
| 152 | Bilal Alaoui | Goalkeeper | 2026-01-01 | 2028-06-30 |
| 151 | Callum Ashworth | Goalkeeper | 2024-07-01 | 2027-06-30 |
| 173 | Cheikh Badji | Right winger | 2024-07-01 | 2030-06-30 |
| 164 | Emily Langstaff | Central midfielder | 2026-01-01 | 2030-06-30 |
| 170 | Freddie Birtles | Left winger | 2023-07-01 | 2027-06-30 |
| 165 | Freddie Garside | Central midfielder | 2025-07-01 | 2029-06-30 |
| 174 | Freddie Kershaw | Striker | 2026-01-01 | 2030-06-30 |
| 162 | Grace Ellershaw | Defensive midfielder | 2025-07-01 | 2030-06-30 |
| 158 | Hamed Sangaré | Left-back | 2023-07-01 | 2028-06-30 |
| 517 | Henrik Dahl | Attacking midfielder | 2026-09-01 | 2030-06-30 |

First 10 of 25 rows.
<!-- /verified-output -->

### What it means

Each row is a player who had a contract with Gunners FC on that day. Henrik Dahl, the tenth row, is in the squad although the contract only started on 1 September. Gastón Larrosa is not in it. The registration officer can use the list to confirm who belonged to the club at the start of the competition.

A contract says that a player belonged to the club. It does not say that they were fit, selected or on the pitch.

### Could we simplify or skip this?

**You can skip a check for repeated players if** no player ever has two contracts on the same day. The check `player_contracts_do_not_overlap` in `vl.integrity_check()` looks for exactly that. You can run it from [integrity_checks.sql](../database/checks/integrity_checks.sql). The unique constraint `player_contract_start_uq` helps, but it only refuses two contracts that start on the same day.

**If that were not true,** one player could appear twice in a squad, or in two squads at once. The database would accept the overlapping row, and nobody would be told until a check ran. Run the check again whenever contracts are added.

You still need the date test itself, because the view holds past contracts as well as present ones.

### Try one more thing

Change the code to `'PRE_TRANSFER'`, which stands for the day before. To verify it, check that you still have 25 rows. Henrik Dahl should have gone, and Gastón Larrosa should be there instead.

**You can now** list who belonged to a club on any date, and explain why that date is not the day you ran the query.

## D04-Q02 · List the goalkeepers

### Purpose

**Level:** Beginner · **You need:** the date test from D04-Q01

> "I'm planning a goalkeeping workshop. Please send me every goalkeeper under contract on 28 December 2026, with their club. Use the agreed position code, and show its full name too." — Head of Football Development

The measure is the list of players with one position on one date. An analyst filters on the code and shows the label, so the rule is exact and the page is easy to read.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_player_contract`, and `vl.player_position`, which lists the allowed positions.
- **One row represents** one goalkeeper under contract on that date.
- **Columns to expect:** `club_name`, `player_id`, `player_name`, `position_code`, `position_name`.

The code for 28 December 2026 in `vl.named_date` is `SETTLEMENT`. For the rest of today, a "current" player or staff member means someone whose contract covers that date.

### Your turn

Return every current goalkeeper with their club, position code and position name. Sort by club name, then player name, then player ID.

<details>
<summary>Hint 1</summary>

Open `vl.player_position`. Which short code stands for goalkeeper?

</details>

<details>
<summary>Hint 2</summary>

Filter `position_code` with the `=` operator. Then add the date test from D04-Q01 with the code `'SETTLEMENT'`.

</details>

**Check yourself:** every row should show the same code and the same label. Scroll down the clubs: all 32 should appear, with three goalkeepers each.

### Standard solution

```sql
select
    club_name,
    player_id,
    player_name,
    position_code,
    position_name
from vl.v_player_contract
where position_code = 'GK'
  and (
      select as_of_date
      from vl.named_date
      where date_code = 'SETTLEMENT'
  ) between start_date and end_date
order by club_name, player_name, player_id;
```

- `position_code = 'GK'` picks the position by its **code**, a short value that is agreed once and is not meant to be reworded.
- `position_name` is the **label**, the version meant for reading. I show it, but I do not filter on it.
- The date test is the same as before, with a different date code.
- The sort puts each club's goalkeepers together.

**A common mistake:** mixing up the two columns and writing `position_code = 'Goalkeeper'`. PostgreSQL returns no rows and no error, because no code is spelt that way. To catch it, look the position up before you filter:

```sql
select
    lookup.position_code,
    lookup.position_name,
    lookup.position_line
from vl.player_position as lookup
where lookup.position_line = 'Goalkeeper';
```

The value in the first column is the one to use with `position_code`.

### Overkill solution

```sql
-- Step 1: which codes belong to the goalkeeper line?
select
    lookup.position_code,
    lookup.position_name,
    lookup.position_line
from vl.player_position as lookup
where lookup.position_line = 'Goalkeeper';

-- Step 2: how many current players does each position have?
select
    contract.position_code,
    contract.position_name,
    count(*) as current_players
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.position_code,
    contract.position_name
order by contract.position_code;

-- Answer: the same goalkeepers, with the code taken from the lookup table
select
    contract.club_name,
    contract.player_id,
    contract.player_name,
    contract.position_code,
    contract.position_name
from vl.v_player_contract as contract
where contract.position_code in (
    select lookup.position_code
    from vl.player_position as lookup
    where lookup.position_line = 'Goalkeeper'
)
  and (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  ) between contract.start_date and contract.end_date
order by contract.club_name, contract.player_name, contract.player_id;
```

Step 1 is the check from the last section. It also tells me how many codes belong to goalkeepers. There is one. If there were two, a filter on `'GK'` alone could miss some players.

<!-- verified-output:D04-Q02:overkill-step-1 -->
| position_code | position_name | position_line |
| --- | --- | --- |
| GK | Goalkeeper | Goalkeeper |

1 row.
<!-- /verified-output -->

Step 2 counts current players in every position, without using my filter. Find `GK` in that list. Its count, 96, matches the number of rows in the answer.

<!-- verified-output:D04-Q02:overkill-step-2 -->
| position_code | position_name | current_players |
| --- | --- | ---: |
| AM | Attacking midfielder | 96 |
| CB | Centre-back | 128 |
| CM | Central midfielder | 96 |
| DM | Defensive midfielder | 64 |
| GK | Goalkeeper | 96 |
| LB | Left-back | 64 |
| LW | Left winger | 64 |
| RB | Right-back | 64 |
| RW | Right winger | 64 |
| ST | Striker | 64 |

10 rows.
<!-- /verified-output -->

The answer does not contain the code at all. It asks the lookup table for every code on the goalkeeper line, and `in` keeps the players who have one. A **lookup table** is a short list of allowed values with their labels.

**What it costs:** two more queries, and a second subquery to read. The longer answer earns its place if one line has several codes. Defenders have four.

### Verified results

Both answers return the same 96 rows in the same sequence, sorted by `club_name`, `player_name` and `player_id`. The tables show the first ten.

Standard:

<!-- verified-output:D04-Q02:standard -->
| club_name | player_id | player_name | position_code | position_name |
| --- | ---: | --- | --- | --- |
| Athletiker FC | 702 | Elias Schwaiger | GK | Goalkeeper |
| Athletiker FC | 701 | Joseph Danso | GK | Goalkeeper |
| Athletiker FC | 703 | Stefan Neubauer | GK | Goalkeeper |
| Belasí FC | 627 | Marek Gajdoš | GK | Goalkeeper |
| Belasí FC | 628 | Raúl Espinoza | GK | Goalkeeper |
| Belasí FC | 626 | Zakaria Boukhalfa | GK | Goalkeeper |
| Blaugrana FC | 176 | Marcos Olmedo | GK | Goalkeeper |
| Blaugrana FC | 178 | Mitchell Paterson | GK | Goalkeeper |
| Blaugrana FC | 177 | Rubén Quintana | GK | Goalkeeper |
| Blauw-Zwart FC | 353 | Dries Claessens | GK | Goalkeeper |

First 10 of 96 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D04-Q02:overkill -->
| club_name | player_id | player_name | position_code | position_name |
| --- | ---: | --- | --- | --- |
| Athletiker FC | 702 | Elias Schwaiger | GK | Goalkeeper |
| Athletiker FC | 701 | Joseph Danso | GK | Goalkeeper |
| Athletiker FC | 703 | Stefan Neubauer | GK | Goalkeeper |
| Belasí FC | 627 | Marek Gajdoš | GK | Goalkeeper |
| Belasí FC | 628 | Raúl Espinoza | GK | Goalkeeper |
| Belasí FC | 626 | Zakaria Boukhalfa | GK | Goalkeeper |
| Blaugrana FC | 176 | Marcos Olmedo | GK | Goalkeeper |
| Blaugrana FC | 178 | Mitchell Paterson | GK | Goalkeeper |
| Blaugrana FC | 177 | Rubén Quintana | GK | Goalkeeper |
| Blauw-Zwart FC | 353 | Dries Claessens | GK | Goalkeeper |

First 10 of 96 rows.
<!-- /verified-output -->

### What it means

Each row is one person to consider for the workshop, with the club to contact. The first is Elias Schwaiger, one of three at Athletiker FC. The head of development should plan for 96 places if everyone comes.

The list shows each player's registered position. It cannot tell you who is the first choice at a club, or who is free to travel.

### Could we simplify or skip this?

**You can skip searching the label for spellings such as "keeper" or "goalie" if** every player must have a code from an agreed list. This database guarantees it. `position_code` is `not null` in `vl.player`, and the foreign key `player_position_code_fk` refuses a code that is not in `vl.player_position`. The unique constraint `player_position_position_name_uq` keeps each label to one code.

**If that were not true,** players typed as "Keeper" or "gk" could drop out of the list with no warning. The key cannot tell you whether a player was given the right code, so let someone who knows the squads read the list once.

### Try one more thing

Change the code to `'ST'` to list the strikers. To verify it, compare your row count with the count for `ST` in Overkill Step 2, which is 64.

**You can now** filter by an agreed code, and explain why the label is for reading.

## D04-Q03 · Find players above a salary limit

### Purpose

**Level:** Beginner · **You need:** `>` and NULL from Day 02, and the date test from D04-Q01

> "Which players have an annual base salary of more than £5 million, as of 28 December 2026? Highest first, please. I'm reviewing the largest contracts." — Head of Financial Regulation

The measure is `annual_base_salary`, the yearly amount in GBP written into the contract. An analyst states what that figure leaves out before sharing it.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_player_contract`.
- **One row represents** one current player whose base salary is above the limit.
- **Columns to expect:** `player_id`, `player_name`, `club_name`, `annual_base_salary`.

**What the salary leaves out:** win bonuses, one-off payments and employer costs. It is the rate for a full year. If a player joined a club part-way through 2026, that club paid only part of it this year.

### Your turn

Return the current players with a base salary of more than £5 million. Sort by salary, highest first, then by player ID.

<details>
<summary>Hint 1</summary>

Should a player on exactly £5 million be in the list? Read the request again before you choose an operator.

</details>

<details>
<summary>Hint 2</summary>

Write the amount as `5000000`, with no commas and no pound sign. Compare it with `annual_base_salary`, and keep the date test.

</details>

**Check yourself:** look at the last row. Its salary should be above £5,000,000.00, even if only by a little.

### Standard solution

```sql
select
    player_id,
    player_name,
    club_name,
    annual_base_salary
from vl.v_player_contract
where annual_base_salary > 5000000
  and (
      select as_of_date
      from vl.named_date
      where date_code = 'SETTLEMENT'
  ) between start_date and end_date
order by annual_base_salary desc, player_id;
```

- `annual_base_salary > 5000000` is a strict comparison. A salary of exactly £5 million does not pass.
- The date test keeps one contract for each player. Without it, the list has 66 rows, because three contracts that had ended come back. Gastón Larrosa then appears twice, once for each club and salary.
- `desc` puts the highest salary first, and `player_id` settles players on the same amount.

**A common mistake:** telling the reader that everyone else earns £5 million or less. Three salaries are NULL, so this data cannot say which side of the limit they are on. The query leaves those players out without a message. To catch it, count every player in one of three groups:

```sql
select
    count(*) as current_players,
    count(*) filter (where contract.annual_base_salary > 5000000) as above_limit,
    count(*) filter (where contract.annual_base_salary <= 5000000) as at_or_below_limit,
    count(*) filter (where contract.annual_base_salary is null) as not_disclosed
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date;
```

If `not_disclosed` is above zero, say so when you send the list.

### Overkill solution

```sql
-- Step 1: where does every current player fall: above, not above or unknown?
select
    count(*) as current_players,
    count(*) filter (where contract.annual_base_salary > 5000000) as above_limit,
    count(*) filter (where contract.annual_base_salary <= 5000000) as at_or_below_limit,
    count(*) filter (where contract.annual_base_salary is null) as not_disclosed
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date;

-- Step 2: who is exactly on the limit, and who has no salary recorded?
select
    contract.player_id,
    contract.player_name,
    contract.club_name,
    contract.contract_type,
    contract.annual_base_salary
from vl.v_player_contract as contract
where (
    contract.annual_base_salary = 5000000
    or contract.annual_base_salary is null
)
  and (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  ) between contract.start_date and contract.end_date
order by contract.player_id;

-- Answer: the same players, with every column qualified
select
    contract.player_id,
    contract.player_name,
    contract.club_name,
    contract.annual_base_salary
from vl.v_player_contract as contract
where contract.annual_base_salary > 5000000
  and (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  ) between contract.start_date and contract.end_date
order by contract.annual_base_salary desc, contract.player_id;
```

Step 1 is the check from the last section. You met `filter (where ...)` on Day 02: each count looks only at the rows that pass its own test. No salary can pass two of the three tests. So if the last three numbers add up to the first, every current player is in exactly one group. They do: 63 + 734 + 3 = 800.

<!-- verified-output:D04-Q03:overkill-step-1 -->
| current_players | above_limit | at_or_below_limit | not_disclosed |
| ---: | ---: | ---: | ---: |
| 800 | 63 | 734 | 3 |

1 row.
<!-- /verified-output -->

Step 2 names the players who need care. Tomás Bettencourt of Reds FC is exactly on the limit. Three have no salary recorded, and their contract type is `loan_in`.

<!-- verified-output:D04-Q03:overkill-step-2 -->
| player_id | player_name | club_name | contract_type | annual_base_salary |
| ---: | --- | --- | --- | ---: |
| 79 | Tomás Bettencourt | Reds FC | permanent | 5000000.00 |
| 364 | Igor Guimarães | Blauw-Zwart FC | loan_in | [NULL] |
| 372 | Gergő Papp | Blauw-Zwart FC | loan_in | [NULL] |
| 649 | Franco Cabrera | Belasí FC | loan_in | [NULL] |

4 rows.
<!-- /verified-output -->

A `loan_in` player still belongs to another club, called the parent club, which pays the salary. In these three cases that club has not disclosed the amount.

The answer is the Standard query with every column qualified. Its 63 rows match `above_limit`.

**What it costs:** two more queries. I would always run Step 1 before sharing a list based on a limit, because it shows what the list cannot say.

### Verified results

Both answers return the same 63 rows in the same sequence, sorted by `annual_base_salary` from high to low, then `player_id`. The tables show the first ten.

Standard:

<!-- verified-output:D04-Q03:standard -->
| player_id | player_name | club_name | annual_base_salary |
| ---: | --- | --- | ---: |
| 50 | Rubén Hinojosa | Merengues FC | 14000000.00 |
| 75 | Manon Quesnel | Rouge-et-Bleu FC | 14000000.00 |
| 47 | Jaime Peñalver | Merengues FC | 13500000.00 |
| 148 | Chidi Eze | Citizens FC | 11990000.00 |
| 145 | Håkon Myhre | Citizens FC | 11900000.00 |
| 39 | Hannah Fairclough | Merengues FC | 11670000.00 |
| 36 | Camilo Arango | Merengues FC | 11430000.00 |
| 99 | Harry Duckworth | Reds FC | 11400000.00 |
| 66 | Julien Bonnefoy | Rouge-et-Bleu FC | 10810000.00 |
| 21 | Jeroen Hendrickx | Roten FC | 10470000.00 |

First 10 of 63 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D04-Q03:overkill -->
| player_id | player_name | club_name | annual_base_salary |
| ---: | --- | --- | ---: |
| 50 | Rubén Hinojosa | Merengues FC | 14000000.00 |
| 75 | Manon Quesnel | Rouge-et-Bleu FC | 14000000.00 |
| 47 | Jaime Peñalver | Merengues FC | 13500000.00 |
| 148 | Chidi Eze | Citizens FC | 11990000.00 |
| 145 | Håkon Myhre | Citizens FC | 11900000.00 |
| 39 | Hannah Fairclough | Merengues FC | 11670000.00 |
| 36 | Camilo Arango | Merengues FC | 11430000.00 |
| 99 | Harry Duckworth | Reds FC | 11400000.00 |
| 66 | Julien Bonnefoy | Rouge-et-Bleu FC | 10810000.00 |
| 21 | Jeroen Hendrickx | Roten FC | 10470000.00 |

First 10 of 63 rows.
<!-- /verified-output -->

### What it means

Each row is a contract that costs its club more than £5 million a year in base salary alone. Rubén Hinojosa of Merengues FC and Manon Quesnel of Rouge-et-Bleu FC share the top salary, £14,000,000.00. Four of the first ten are at Merengues FC, so the head of regulation could start the review there.

The true cost to the club is higher, because employer costs and any bonuses come on top. For the three loan players in Step 2, the honest answer is "not known". It is not "below the limit".

### Could we simplify or skip this?

**You can skip the check for missing salaries if** the list covers only permanent contracts. The check constraint `player_contract_salary_ok` proves it. A permanent contract must have a salary above zero, and a `loan_in` contract must have none.

**If that rule were not there,** a permanent contract could be saved without a salary. The player would then drop out of this list, and the reader could think the salary was low. Keep Step 1 for any list that includes loans.

### Try one more thing

Change `>` to `>=`. To verify it, check that you have 64 rows, one more than before. The new one is last: Tomás Bettencourt, on £5,000,000.00.

**You can now** apply a salary limit, and explain who is missing from the list and what the figure leaves out.

## D04-Q04 · List the positions in use

### Purpose

**Level:** Beginner · **You need:** the date test from D04-Q01, and `group by` from D03-Q05

> "Which positions do our players actually fill, as of 28 December 2026? I need one line for each position, for the key on a squad chart." — Data Visualisation Designer

The measure is the set of different positions among current players. An analyst uses a list like this to see which values really occur, before drawing a chart or building a filter.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_player_contract`, and `vl.player_position` to compare.
- **One row represents** one position held by at least one current player.
- **Columns to expect:** `position_code`, `position_name`.

### Your turn

Return each position held by a current player once, with its code and name. Sort by position code.

<details>
<summary>Hint 1</summary>

If you list the position of every current player, how often does "Goalkeeper" appear? How often do you want it?

</details>

<details>
<summary>Hint 2</summary>

Write `select distinct` in place of `select`. It keeps one copy of each repeated row.

</details>

**Check yourself:** no code should appear twice. Count your rows, then count the rows of `vl.player_position`. The two numbers should differ by one.

### Standard solution

```sql
select distinct
    position_code,
    position_name
from vl.v_player_contract
where (
    select as_of_date
    from vl.named_date
    where date_code = 'SETTLEMENT'
) between start_date and end_date
order by position_code;
```

- `distinct` removes repeated rows from the result. D02-Q01 mentioned it and did not need it, but this list does. It looks at the whole row, so here it compares the code and the name together.
- `from` and `where` are the same as before: current contracts only.
- `order by` runs after the repeats have gone.

**A common mistake:** adding another column, such as `club_name`, to a `distinct` list. The rows are now different combinations of club and position, so each position comes back once for every club: 320 rows, for ten positions at 32 clubs. To catch it, count the allowed positions with `select count(*) from vl.player_position;`. A list of positions can never have more rows than that.

### Overkill solution

```sql
-- Step 1: how many positions are allowed?
select count(*) as allowed_positions
from vl.player_position;

-- Step 2: which allowed positions have no current player?
select
    lookup.position_code,
    lookup.position_name
from vl.player_position as lookup
where lookup.position_code not in (
    select contract.position_code
    from vl.v_player_contract as contract
    where (
        select calendar.as_of_date
        from vl.named_date as calendar
        where calendar.date_code = 'SETTLEMENT'
    ) between contract.start_date and contract.end_date
)
order by lookup.position_code;

-- Answer: the same positions, with one group for each instead of distinct
select
    contract.position_code,
    contract.position_name
from vl.v_player_contract as contract
where (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
) between contract.start_date and contract.end_date
group by
    contract.position_code,
    contract.position_name
order by contract.position_code;
```

Step 1 counts the positions the league allows. There are 11.

<!-- verified-output:D04-Q04:overkill-step-1 -->
| allowed_positions |
| ---: |
| 11 |

1 row.
<!-- /verified-output -->

Step 2 turns the question round: which allowed position does nobody hold? `not in`, from the end of D02-Q04, keeps the lookup rows whose code is missing from the list in brackets. There is one, with the code `SW`.

<!-- verified-output:D04-Q04:overkill-step-2 -->
| position_code | position_name |
| --- | --- |
| SW | Sweeper |

1 row.
<!-- /verified-output -->

Be careful with `not in`. If the list in brackets contains a NULL, it returns no rows at all. That cannot happen here, because every player must have a position code.

The answer uses `group by` in place of `distinct`. Each group becomes one row, so the repeats disappear in the same way. The ten rows in the answer plus the one row in Step 2 add up to the 11 in Step 1.

**What it costs:** two more queries and a longer answer. I would use `distinct` for a plain list, and `group by` if I also wanted a count beside each position.

### Verified results

Both answers return the same ten rows in the same sequence, sorted by `position_code`.

Standard:

<!-- verified-output:D04-Q04:standard -->
| position_code | position_name |
| --- | --- |
| AM | Attacking midfielder |
| CB | Centre-back |
| CM | Central midfielder |
| DM | Defensive midfielder |
| GK | Goalkeeper |
| LB | Left-back |
| LW | Left winger |
| RB | Right-back |
| RW | Right winger |
| ST | Striker |

10 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D04-Q04:overkill -->
| position_code | position_name |
| --- | --- |
| AM | Attacking midfielder |
| CB | Centre-back |
| CM | Central midfielder |
| DM | Defensive midfielder |
| GK | Goalkeeper |
| LB | Left-back |
| LW | Left winger |
| RB | Right-back |
| RW | Right winger |
| ST | Striker |

10 rows.
<!-- /verified-output -->

### What it means

The chart needs these ten entries in its key, from `AM` to `ST`. An eleventh, `SW` for sweeper, would point to nothing.

A registration form needs a different list. "Which positions are in use?" is a question about players, so I read the contracts. "Which positions are allowed?" is a question about the rules, so I read `vl.player_position`. If I built the form from today's players, nobody could register a sweeper.

### Could we simplify or skip this?

**You can skip `distinct`, and read `vl.player_position` directly, if** you need the allowed values. Its primary key is `position_code`, so each code is there once. The unique constraint `player_position_position_name_uq` does the same for the names.

**You cannot skip it for the positions in use.** No rule says that every allowed position must have a player. Sweeper has none. If you assumed it anyway, the chart's key would show a position with no players, and somebody might ask where they are.

### Try one more thing

Add `count(*) as current_players` to the Overkill answer. To verify it, add up the counts yourself. The total should be 800, the same as `current_players` in D04-Q03, Overkill Step 1.

**You can now** list the values in use, and explain when to read the full lookup table instead.

## D04-Q05 · Search staff job titles

### Purpose

**Level:** Beginner · **You need:** exact text filters from D01-Q04, and `or` with brackets from Day 02

> "Which current staff have 'physio' anywhere in their job title, as of 28 December 2026? Capitals shouldn't matter. I want to see how the titles were typed before we print a staff directory." — People Operations Manager

The measure is the list of staff whose typed title contains those letters. An analyst uses a search like this to explore untidy text, and then compares it with an agreed code.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_staff_contract`, and `vl.staff_role`, which lists the agreed role codes.
- **One row represents** one current staff contract whose title matches the search.
- **Columns to expect:** `employer_name`, `staff_id`, `staff_name`, `job_title`, `role_code`.

Two columns describe a person's work. `job_title` is free text, typed by hand. `role_code` comes from an agreed list. In this view, an `end_date` of NULL means that the contract has no end date.

### Your turn

Return the current staff whose job title contains "physio", in capitals or not. Show the role code beside the title. Sort by employer name, then staff ID.

<details>
<summary>Hint 1</summary>

Look at a few titles first. Could "physio" be at the start, in the middle or at the end? Which staff have no `end_date`?

</details>

<details>
<summary>Hint 2</summary>

Use `job_title ilike '%physio%'`. For the dates, `start_date` must not be after the as-of date. Then `end_date` must either be NULL or not be before it.

</details>

**Check yourself:** read down `job_title`. Every row should contain the letters "physio". Then read down `role_code` and look for a row that does not belong with the others.

### Standard solution

```sql
select
    employer_name,
    staff_id,
    staff_name,
    job_title,
    role_code
from vl.v_staff_contract
where job_title ilike '%physio%'
  and start_date <= (
      select as_of_date
      from vl.named_date
      where date_code = 'SETTLEMENT'
  )
  and (
      end_date is null
      or end_date >= (
          select as_of_date
          from vl.named_date
          where date_code = 'SETTLEMENT'
      )
  )
order by employer_name, staff_id;
```

- `ilike` compares text with a **pattern** and ignores capitals. In a pattern, `%` stands for any number of characters, including none. So `'%physio%'` finds the letters anywhere in the title.
- `start_date <=` the as-of date means that the contract has begun.
- `end_date is null or end_date >=` the date means that it has not finished. The brackets keep the two halves of the `or` together.
- `role_code` is not part of the filter. I show it so the reader can compare.

I could not reuse `between` from D04-Q01. All but one of the 489 staff contracts have no end date, and a comparison with NULL never passes. Here `between` would return an empty grid without an error.

**A common mistake:** writing `like` instead of `ilike`. `like` treats capitals as different, so `'%physio%'` misses every title that starts with a capital P. You get one row, Hugo Urrutia of Blaugrana FC, and no error. To catch it, look at how the titles have been typed:

```sql
select
    contract.role_code,
    contract.job_title,
    count(*) as staff
from vl.v_staff_contract as contract
where (
    contract.job_title ilike '%physio%'
    or contract.role_code = 'physiotherapist'
)
  and contract.start_date <= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  )
  and (
      contract.end_date is null
      or contract.end_date >= (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'SETTLEMENT'
      )
  )
group by
    contract.role_code,
    contract.job_title
order by contract.role_code, contract.job_title;
```

If a title in that list contains the letters but is missing from your answer, the pattern is too strict.

### Overkill solution

```sql
-- Step 1: how do the title search and the agreed role code compare?
select
    count(*) filter (where contract.job_title ilike '%physio%') as found_by_title,
    count(*) filter (where contract.role_code = 'physiotherapist') as found_by_role,
    count(*) filter (
        where contract.job_title ilike '%physio%'
          and contract.role_code = 'physiotherapist'
    ) as found_by_both
from vl.v_staff_contract as contract
where contract.start_date <= (
    select calendar.as_of_date
    from vl.named_date as calendar
    where calendar.date_code = 'SETTLEMENT'
)
  and (
      contract.end_date is null
      or contract.end_date >= (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'SETTLEMENT'
      )
  );

-- Step 2: how has each title been typed, and which role does it carry?
select
    contract.role_code,
    contract.job_title,
    count(*) as staff
from vl.v_staff_contract as contract
where (
    contract.job_title ilike '%physio%'
    or contract.role_code = 'physiotherapist'
)
  and contract.start_date <= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  )
  and (
      contract.end_date is null
      or contract.end_date >= (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'SETTLEMENT'
      )
  )
group by
    contract.role_code,
    contract.job_title
order by contract.role_code, contract.job_title;

-- Answer: the same search, with the title turned into lower case first
select
    contract.employer_name,
    contract.staff_id,
    contract.staff_name,
    contract.job_title,
    contract.role_code
from vl.v_staff_contract as contract
where lower(contract.job_title) like '%physio%'
  and contract.start_date <= (
      select calendar.as_of_date
      from vl.named_date as calendar
      where calendar.date_code = 'SETTLEMENT'
  )
  and (
      contract.end_date is null
      or contract.end_date >= (
          select calendar.as_of_date
          from vl.named_date as calendar
          where calendar.date_code = 'SETTLEMENT'
      )
  )
order by contract.employer_name, contract.staff_id;
```

Step 1 counts the same staff in two ways, then counts those found by both. `found_by_title`, 63, matches the number of rows in the answer.

<!-- verified-output:D04-Q05:overkill-step-1 -->
| found_by_title | found_by_role | found_by_both |
| ---: | ---: | ---: |
| 63 | 64 | 62 |

1 row.
<!-- /verified-output -->

Two differences matter:

- `found_by_title` minus `found_by_both` is the number of **false hits**: people whose title matches but whose role is something else. Here 63 − 62 = 1.
- `found_by_role` minus `found_by_both` is the number of **misses**: physiotherapists the search did not find. Here 64 − 62 = 2.

Step 2 shows where they come from. The false hit is a "Physiotherapy Bookings Administrator". The two misses are a "Rehabilitation Therapist" and someone with no title at all.

<!-- verified-output:D04-Q05:overkill-step-2 -->
| role_code | job_title | staff |
| --- | --- | ---: |
| administrator | Physiotherapy Bookings Administrator | 1 |
| physiotherapist | physio | 1 |
| physiotherapist | Physio - First Team | 1 |
| physiotherapist | Physiotherapist | 60 |
| physiotherapist | Rehabilitation Therapist | 1 |
| physiotherapist | [NULL] | 1 |

6 rows.
<!-- /verified-output -->

The answer turns each title into lower case with `lower`, then uses plain `like`. The result is the same. `ilike` is not part of standard SQL, and some databases do not have it. `lower` with `like` works in many more of them.

**What it costs:** two more queries, with the date test repeated in each. For a one-off look at typed text, the Standard search is enough.

### Verified results

Both answers return the same 63 rows in the same sequence, sorted by `employer_name`, then `staff_id`. The tables show the first ten.

Standard:

<!-- verified-output:D04-Q05:standard -->
| employer_name | staff_id | staff_name | job_title | role_code |
| --- | ---: | --- | --- | --- |
| Athletiker FC | 399 | Alexander Eder | Physiotherapist | physiotherapist |
| Belasí FC | 357 | Tomáš Polák | Physiotherapist | physiotherapist |
| Belasí FC | 358 | Tomáš Lukáč | Physiotherapist | physiotherapist |
| Blaugrana FC | 105 | Hugo Urrutia | physio | physiotherapist |
| Blaugrana FC | 106 | Adrián Izquierdo | Physiotherapist | physiotherapist |
| Blauw-Zwart FC | 203 | Louis Pauwels | Physiotherapist | physiotherapist |
| Blauw-Zwart FC | 204 | Arthur Pauwels | Physiotherapist | physiotherapist |
| Citizens FC | 77 | Emily Jessop | Physiotherapist | physiotherapist |
| Citizens FC | 78 | Ryan Eastham | Physiotherapist | physiotherapist |
| Dogues FC | 246 | Quentin Crépin | Physiotherapist | physiotherapist |

First 10 of 63 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D04-Q05:overkill -->
| employer_name | staff_id | staff_name | job_title | role_code |
| --- | ---: | --- | --- | --- |
| Athletiker FC | 399 | Alexander Eder | Physiotherapist | physiotherapist |
| Belasí FC | 357 | Tomáš Polák | Physiotherapist | physiotherapist |
| Belasí FC | 358 | Tomáš Lukáč | Physiotherapist | physiotherapist |
| Blaugrana FC | 105 | Hugo Urrutia | physio | physiotherapist |
| Blaugrana FC | 106 | Adrián Izquierdo | Physiotherapist | physiotherapist |
| Blauw-Zwart FC | 203 | Louis Pauwels | Physiotherapist | physiotherapist |
| Blauw-Zwart FC | 204 | Arthur Pauwels | Physiotherapist | physiotherapist |
| Citizens FC | 77 | Emily Jessop | Physiotherapist | physiotherapist |
| Citizens FC | 78 | Ryan Eastham | Physiotherapist | physiotherapist |
| Dogues FC | 246 | Quentin Crépin | Physiotherapist | physiotherapist |

First 10 of 63 rows.
<!-- /verified-output -->

### What it means

The list shows how the titles were typed, which is what the manager asked for. Hugo Urrutia of Blaugrana FC is down as "physio", while the other nine in the table are "Physiotherapist". The manager can now decide which titles to tidy before the directory is printed.

It is not a list of physiotherapists. If you used it to invite people to medical training, you would invite an administrator and forget two physiotherapists. A missing title matters most, because no pattern can match it, however well it is written.

### Could we simplify or skip this?

**You can skip the title search if** the question is about the job a person does. Use `role_code = 'physiotherapist'` instead. `role_code` is `not null` in `vl.staff_contract`, and the foreign key `staff_contract_role_code_fk` refuses a code that is not in `vl.staff_role`.

**If there were no agreed code,** you would have to keep a list of every spelling. It would grow whenever someone typed a new one. If it missed somebody, there would be no warning.

The key proves that a code is on the agreed list. It does not prove that the right one was chosen, so comparing titles with codes now and then is still worth doing.

### Try one more thing

Change the pattern to `'physio%'`, without the first `%`. It now finds only titles that begin with those letters. To verify it, compare the row count with the Standard answer. Every matching title here begins that way, so both should have 63 rows.

**You can now** search text for a pattern, and explain why an agreed code is safer for a recurring list.

## Reflection

Today I filtered by date, code, amount and pattern. The habit I am keeping is to ask who the filter left out. Some rows fail the test, and others cannot be tested because a value is missing.

Before you close DBeaver, explain to someone, or write down, why "who is in the squad?" has no answer until you add a date.

**Optional next action:** repeat D04-Q01 for another club, on the date with the code `SETTLEMENT`. You should have 25 rows again.

## Next: Day 05

Next I build [the first financial snapshot](day-05.md): income, costs and average salary for each club. The players without a recorded salary come back there, because they change what an average is divided by. Nothing needs resetting before you start.
