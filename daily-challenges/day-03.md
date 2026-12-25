# Day 03 · Stadiums and attendance

The planning meeting for the Victors League is this week, and people keep asking me for one number. How many venues are there? How big is the biggest? How many people came? Today I turn many rows into a single figure, and I check what went into each figure before I share it.

[SQL for today](day-03.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can count, add up and average the rows in a table, and find the smallest and largest values. You can also say which rows went into each figure, and which were left out.

## One-minute recap

On [Day 02](day-02.md) I filtered club finances with `where`. Three ideas from it come back today:

- `where` keeps the rows that pass its condition. `>` leaves out the limit itself, and `>=` keeps it.
- NULL means that nothing is recorded, which is different from zero. `is null` finds it.
- The Overkill steps already used `count(*)`, `count(column)` and `group by`. Today I write them myself.

From Day 01, keep the grain in mind: what one row represents. Today the grain changes in almost every query.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-03.sql](day-03.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.stadium
order by stadium_id
limit 5;
```

You should see five venues, one on each row. Find `nominal_capacity` and `opened_year`, because the first three exercises use them.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. You can finish the day with Standard alone.

| Exercise | Jump to an answer |
| --- | --- |
| [D03-Q01 · Count the registered venues](#d03-q01--count-the-registered-venues) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D03-Q02 · Find the largest venue, including ties](#d03-q02--find-the-largest-venue-including-ties) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D03-Q03 · Work out average capacity and its range](#d03-q03--work-out-average-capacity-and-its-range) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D03-Q04 · Add up group-stage attendance](#d03-q04--add-up-group-stage-attendance) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D03-Q05 · Find the highest average home attendance](#d03-q05--find-the-highest-average-home-attendance) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D03-Q01 · Count the registered venues

### Purpose

**Level:** Beginner · **You need:** `select` and `from` from Day 01, and NULL from Day 02

> "How many club venues are registered for the 2026 season? And for how many of them do we know the opening year? I'm writing a short history of the grounds." — Venue Operations Manager

The measure is the number of venues, with the number of recorded opening years beside it. An analyst reports both, so that the reader can see how complete the information is.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.stadium`.
- **One row represents** one club venue in the table. In the answer, one row represents the whole table.
- **Columns to expect:** `registered_venues`, `opening_years_recorded`.

### Your turn

Return the number of venues and the number of venues with a recorded opening year, side by side in one row.

<details>
<summary>Hint 1</summary>

Look at the `opened_year` column. Does every row have a value in it?

</details>

<details>
<summary>Hint 2</summary>

`count(*)` counts rows. Put a column name inside the brackets instead, and it counts only the rows where that column has a value.

</details>

**Check yourself:** the league has 32 clubs and each has its own ground, so the first number should be 32. The second should be a little smaller.

### Standard solution

```sql
select
    count(*) as registered_venues,
    count(opened_year) as opening_years_recorded
from vl.stadium;
```

- `count(*)` counts every row of `vl.stadium`. One row is one venue, so this is the number of venues.
- `count(opened_year)` counts the rows where `opened_year` is not NULL, like the email count in D01-Q02.
- `as` gives each count a heading that says what it counts.

`count` is an **aggregate**: a function that takes many rows and returns one value. That is why 32 rows go in and a single row comes out.

**A common mistake:** using `count(opened_year)` as the number of venues. It gives no error, and the number looks believable because only three years are missing. To catch it, put `count(*)` beside it, as this answer does. If the two differ, the column has gaps.

### Overkill solution

```sql
-- Step 1: how many clubs are there, and how many different home grounds?
select
    count(*) as clubs,
    count(distinct club.home_stadium_id) as different_home_grounds
from vl.club as club;

-- Step 2: which venues have no opening year?
select
    venue.stadium_id,
    venue.stadium_name,
    venue.opened_year
from vl.stadium as venue
where venue.opened_year is null
order by venue.stadium_id;

-- Answer: the same two counts, with the column qualified
select
    count(*) as registered_venues,
    count(venue.opened_year) as opening_years_recorded
from vl.stadium as venue;
```

Step 1 comes at the number from another table. It counts the clubs, then uses `count(distinct ...)`, also from D01-Q02, to count each different home ground once. Both numbers are 32, the same as the venue count. So no two clubs share a ground, and no spare venue is on the list.

<!-- verified-output:D03-Q01:overkill-step-1 -->
| clubs | different_home_grounds |
| ---: | ---: |
| 32 | 32 |

1 row.
<!-- /verified-output -->

Step 2 lists the rows that explain the gap between the two counts. Three rows here, plus the 29 in `opening_years_recorded`, make the 32 in `registered_venues`.

<!-- verified-output:D03-Q01:overkill-step-2 -->
| stadium_id | stadium_name | opened_year |
| ---: | --- | --- |
| 208 | Estadio Naranjal Viejo | [NULL] |
| 308 | Kopalnya Arena | [NULL] |
| 404 | Stadio Chryso Alsos | [NULL] |

3 rows.
<!-- /verified-output -->

**What it costs:** two more queries. Step 2 is the useful one at work, because it tells a colleague exactly which years to look for.

### Verified results

Both answers return one row and two columns. No order was requested, and one row needs none.

Standard:

<!-- verified-output:D03-Q01:standard -->
| registered_venues | opening_years_recorded |
| ---: | ---: |
| 32 | 29 |

1 row.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D03-Q01:overkill -->
| registered_venues | opening_years_recorded |
| ---: | ---: |
| 32 | 29 |

1 row.
<!-- /verified-output -->

### What it means

The league has 32 grounds to plan for, and an opening year for 29 of them. The other three still need research: Estadio Naranjal Viejo, Kopalnya Arena and Stadio Chryso Alsos. The manager can decide whether to publish the history now or wait for those three years.

A missing year means that nobody has recorded it. It does not mean that the ground is new. These are club venues in a fictional league, not every stadium in each country.

### Could we simplify or skip this?

**You can skip the check for shared grounds if** every club must have its own venue. This database guarantees it. The unique constraint `club_home_stadium_id_uq` refuses a second club at the same ground, and the foreign key `club_home_stadium_id_fk` refuses a ground that does not exist.

**If that were not true,** two clubs could share a ground, and the number of clubs would no longer tell you the number of venues. One gap remains: no constraint stops someone from adding a venue that no club uses. The count would then rise without an error, so keep Step 1 whenever the venue list changes.

### Try one more thing

Count the different cities that have a venue with `count(distinct city)`. Expect 31, one fewer than the number of venues, because two clubs share a city. To verify it, list `city` and `stadium_name` sorted by `city`, and look for the one city that appears twice.

**You can now** count rows and recorded values, and explain why the two numbers can differ.

## D03-Q02 · Find the largest venue, including ties

### Purpose

**Level:** Beginner · **You need:** `where` from Day 01, and counting from D03-Q01

> "I'm looking at grounds for next season's opening event. Which club venue holds the most people in the 2026 register? If more than one shares the top spot, I want to see them all." — Head of Events

The measure is `nominal_capacity`, the number of seats in the ground. An analyst returns every venue that shares the top value, so that nobody makes the choice by accident.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.stadium`.
- **One row represents** one venue with the largest capacity.
- **Columns to expect:** `stadium_name`, `city`, `nominal_capacity`.

### Your turn

Return the name, city and capacity of every venue with the largest capacity, sorted by stadium name.

<details>
<summary>Hint 1</summary>

There are two questions here. What is the largest capacity? Which venues have it?

</details>

<details>
<summary>Hint 2</summary>

`max(nominal_capacity)` answers the first question. Put that whole query in brackets after `where nominal_capacity =`.

</details>

**Check yourself:** every row should show the same capacity. Sort the full list by capacity, largest first, and check that you have not missed a venue with the same number.

### Standard solution

```sql
select
    stadium_name,
    city,
    nominal_capacity
from vl.stadium
where nominal_capacity = (
    select max(nominal_capacity)
    from vl.stadium
)
order by stadium_name;
```

- The query in brackets runs on its own and returns one value: the largest capacity. A query inside another query is called a **subquery**.
- `where nominal_capacity = (...)` keeps every venue whose capacity matches that value.
- `order by stadium_name` puts tied venues in a fixed sequence.

I need the subquery because `where` looks at one row at a time, and `max` needs all of them. PostgreSQL refuses `where nominal_capacity = max(nominal_capacity)` with an error.

**A common mistake:** sorting by capacity and keeping one row.

```sql
select
    stadium_name,
    city,
    nominal_capacity
from vl.stadium
order by nominal_capacity desc
limit 1;
```

You asked for one row, so you get one row, even though two venues tie here. Nothing tells you that the other was cut, and PostgreSQL does not promise which of the two you see. To catch it, change `limit 1` to `limit 5` and look for a repeated number at the top.

### Overkill solution

```sql
-- Step 1: what is the largest capacity?
select max(venue.nominal_capacity) as largest_capacity
from vl.stadium as venue;

-- Step 2: which venues are at the top of the list?
select
    venue.stadium_name,
    venue.nominal_capacity
from vl.stadium as venue
order by venue.nominal_capacity desc, venue.stadium_name
limit 5;

-- Answer: every venue at the largest capacity, with every column qualified
select
    venue.stadium_name,
    venue.city,
    venue.nominal_capacity
from vl.stadium as venue
where venue.nominal_capacity = (
    select max(any_venue.nominal_capacity)
    from vl.stadium as any_venue
)
order by venue.stadium_name;
```

Step 1 runs the inner question alone, so I know which value the filter will use.

<!-- verified-output:D03-Q02:overkill-step-1 -->
| largest_capacity |
| ---: |
| 78000 |

1 row.
<!-- /verified-output -->

Step 2 shows the top five, largest first. I count how many of them match the value from Step 1. Two do, and the third venue is 4,000 seats smaller, so the answer should have two rows.

<!-- verified-output:D03-Q02:overkill-step-2 -->
| stadium_name | nominal_capacity |
| --- | ---: |
| Estadio Valdeluna | 78000 |
| Stade des Grands Quais | 78000 |
| Kohlenring Stadion | 74000 |
| Föhrenwald Arena | 72000 |
| Brindle Moor | 71500 |

5 rows.
<!-- /verified-output -->

The answer reads the same table twice, so each copy gets its own alias. `venue` is the row I may keep, and `any_venue` stands for the whole list that `max` looks through.

**What it costs:** two more queries and a second alias. Step 2 is a check by eye, so it only works while the tie is shorter than the list I print.

### Verified results

Both answers return the same two rows in the same sequence, sorted by `stadium_name` from A to Z.

Standard:

<!-- verified-output:D03-Q02:standard -->
| stadium_name | city | nominal_capacity |
| --- | --- | ---: |
| Estadio Valdeluna | Madrid | 78000 |
| Stade des Grands Quais | Paris | 78000 |

2 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D03-Q02:overkill -->
| stadium_name | city | nominal_capacity |
| --- | --- | ---: |
| Estadio Valdeluna | Madrid | 78000 |
| Stade des Grands Quais | Paris | 78000 |

2 rows.
<!-- /verified-output -->

### What it means

Estadio Valdeluna in Madrid and Stade des Grands Quais in Paris share the top spot, with 78,000 seats each. Capacity alone cannot settle the choice between them. The Head of Events needs a second reason, such as travel, cost or date.

Nominal capacity counts the seats in the ground. The number on sale for a match can be lower, because some seats are held back.

### Could we simplify or skip this?

**You can skip the subquery, and use `limit 1`, if** two venues can never have the same capacity. Nothing in this database promises that. `stadium_stadium_name_uq` keeps the names different, and `stadium_capacity_ok` only keeps capacity between 5,000 and 100,000.

**If you assumed it anyway,** either Madrid or Paris would disappear from the answer, and the reader would never know it was an option. So here the longer query is the right one. Keep `limit 1` for values that a unique constraint protects.

### Try one more thing

Find the smallest venue by changing `max` to `min`. Expect one row this time, because nothing ties at the bottom. To verify it, sort all the venues by `nominal_capacity` with the smallest first, and compare the top of that list with your answer.

**You can now** find the rows that hold the largest value, and explain why `limit 1` can hide one of them.

## D03-Q03 · Work out average capacity and its range

### Purpose

**Level:** Beginner · **You need:** `count` and `max`, from D03-Q01 and D03-Q02

> "For the 2026 season review, what is the average size of our club venues? Please add the smallest and the largest, so the average doesn't mislead anyone." — Head of Strategy

The measure is the average number of seats for each venue. An analyst shows the range beside it, because an average alone hides how different the grounds are.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.stadium`.
- **One row represents** one venue in the table, and all the venues together in the answer.
- **Columns to expect:** `venues`, `average_capacity`, `smallest_capacity`, `largest_capacity`, `capacity_range`.

### Your turn

Return one row with the number of venues and the average capacity to the nearest whole seat. Add the smallest capacity, the largest, and the difference between them.

<details>
<summary>Hint 1</summary>

An average is a total divided by a count. What should you divide by here: venues, clubs or matches?

</details>

<details>
<summary>Hint 2</summary>

Use `avg`, `min` and `max` on the same column. Wrap the average in `round(..., 0)` and subtract one aggregate from another for the range.

</details>

**Check yourself:** the average must fall between the smallest and the largest. The number of venues should match D03-Q01.

### Standard solution

```sql
select
    count(*) as venues,
    round(avg(nominal_capacity), 0) as average_capacity,
    min(nominal_capacity) as smallest_capacity,
    max(nominal_capacity) as largest_capacity,
    max(nominal_capacity) - min(nominal_capacity) as capacity_range
from vl.stadium;
```

- `avg(nominal_capacity)` adds the capacities and divides by the number of capacities. The number you divide by is the **denominator**. Here it is the number of venues.
- `round(..., 0)` shows the average with no decimal places.
- `min` and `max` give the two ends, and the last line subtracts one from the other. That is the **range**.
- `count(*) as venues` shows the denominator, so the reader can see how many grounds the average covers.

Rounding is a choice about presentation. The stored capacities do not change, and nobody can sit in part of a seat. I round once, at the end, because rounding in the middle of a calculation can move the final figure.

**A common mistake:** writing the average as `sum(nominal_capacity) / count(*)`. Both parts are whole numbers, so PostgreSQL gives a whole number and drops everything after the decimal point. Here the result is one seat too low, which is almost impossible to notice. To catch it, put it beside `avg`:

```sql
select
    avg(venue.nominal_capacity) as exact_average,
    round(avg(venue.nominal_capacity), 0) as rounded_average,
    sum(venue.nominal_capacity) / count(*) as whole_number_division
from vl.stadium as venue;
```

If `whole_number_division` and `rounded_average` differ, as they do here, the part that was dropped would have rounded the figure up.

### Overkill solution

```sql
-- Step 1: what goes into the average?
select
    count(*) as venues,
    count(venue.nominal_capacity) as capacities_present,
    sum(venue.nominal_capacity) as total_seats
from vl.stadium as venue;

-- Step 2: what happens to the part after the decimal point?
select
    avg(venue.nominal_capacity) as exact_average,
    round(avg(venue.nominal_capacity), 0) as rounded_average,
    sum(venue.nominal_capacity) / count(*) as whole_number_division
from vl.stadium as venue;

-- Answer: the same summary, with the average written as a division
select
    count(*) as venues,
    round(sum(venue.nominal_capacity)::numeric / count(*), 0) as average_capacity,
    min(venue.nominal_capacity) as smallest_capacity,
    max(venue.nominal_capacity) as largest_capacity,
    max(venue.nominal_capacity) - min(venue.nominal_capacity) as capacity_range
from vl.stadium as venue;
```

Step 1 shows the two parts of the average. `venues` and `capacities_present` are both 32, so no venue is missing from the calculation. That matters because `avg` skips NULL without telling you.

<!-- verified-output:D03-Q03:overkill-step-1 -->
| venues | capacities_present | total_seats |
| ---: | ---: | ---: |
| 32 | 32 | 1516500 |

1 row.
<!-- /verified-output -->

Step 2 is the check from the last section. It shows the exact average, the rounded one and the whole-number division side by side. The exact average ends in .625, so it rounds up to 47,391. The whole-number division drops the .625 and stops at 47,390.

<!-- verified-output:D03-Q03:overkill-step-2 -->
| exact_average | rounded_average | whole_number_division |
| ---: | ---: | ---: |
| 47390.625000000000 | 47391 | 47390 |

1 row.
<!-- /verified-output -->

The answer writes the average as a division. `::numeric` turns the total into a number that can hold decimals, so PostgreSQL keeps the fraction until `round` deals with it. Changing a value's type like this is called a **cast**.

**What it costs:** two more queries and a longer average that is easier to get wrong. I would use `avg` at work, and write the division once to be sure what it does.

### Verified results

Both answers return one row and five columns. No order was requested, and one row needs none.

Standard:

<!-- verified-output:D03-Q03:standard -->
| venues | average_capacity | smallest_capacity | largest_capacity | capacity_range |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 47391 | 18500 | 78000 | 59500 |

1 row.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D03-Q03:overkill -->
| venues | average_capacity | smallest_capacity | largest_capacity | capacity_range |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 47391 | 18500 | 78000 | 59500 |

1 row.
<!-- /verified-output -->

### What it means

If all the seats were shared out evenly, each of the 32 grounds would have about 47,391. The real grounds run from 18,500 seats to 78,000, a range of 59,500. That range is wider than the average itself, so the Head of Strategy may decide to plan small and large venues separately.

Each venue counts once, however many matches it hosts. So this is the average size of a ground. It is not the average number of seats at a match, and it says nothing about how many people came.

### Could we simplify or skip this?

**You can skip the check for missing capacities if** every venue must have one. Here it must: `nominal_capacity` is `not null` in `vl.stadium`. The check constraint `stadium_capacity_ok` also refuses anything below 5,000 or above 100,000, so a stray zero cannot drag the average down.

**If that were not true,** `avg` would leave out the venues with no capacity and divide by a smaller number. The heading would still say "average", and nobody would notice. Keep the count of venues in the report either way, because it costs one line.

### Try one more thing

Work out the same summary for venues with at least 50,000 seats, by adding `where nominal_capacity >= 50000`. To verify it, check that `venues` has gone down from 32 to 15. `smallest_capacity` should be exactly 50,000, because `>=` keeps a venue that sits on the limit.

**You can now** calculate an average, and explain what it was divided by.

## D03-Q04 · Add up group-stage attendance

### Purpose

**Level:** Beginner · **You need:** `where`, and `count` from D03-Q01

> "How many people came through the gates in the 2026 group stage? Completed matches only, and please tell me how many matches that covers." — Head of Matchday Operations

The measure is turnstile attendance: the people counted into the ground, not the tickets sold. An analyst uses a total like this to compare one part of the season with another, or with next year.

### Before you start

- **Data:** the clean installed database, with the 2026 season completed.
- **Open:** `vl.v_match_attendance`. The table `vl.stage` lists the stage codes.
- **One row represents** one completed match in the view, and the whole group stage in the answer.
- **Columns to expect:** `matches_counted`, `total_attendance`.

### Your turn

Return the number of group-stage matches and their total turnstile attendance, in one row.

<details>
<summary>Hint 1</summary>

Find one match in the view first. Which column says how many people came, and which one says what stage the match belongs to?

</details>

<details>
<summary>Hint 2</summary>

Keep the rows where `stage_code` is `'GROUP'`. Then use `sum` on the attendance column, with `count(*)` beside it.

</details>

**Check yourself:** there are eight groups, and each group plays 12 matches. Your match count should be 96.

### Standard solution

```sql
select
    count(*) as matches_counted,
    sum(turnstile_attendance) as total_attendance
from vl.v_match_attendance
where stage_code = 'GROUP';
```

- `where` runs first and keeps the group-stage matches.
- `sum(turnstile_attendance)` adds up the crowds of the matches that are left.
- `count(*)` counts those same matches, so the total carries its own scope.

The view already has one row for each completed match, so each crowd is added once. It combines the attendance, the fixture, the stadium and the club for you. You will build combinations like that yourself from Day 06.

**A common mistake:** leaving out the `where` clause. You get a larger total for the whole season, and a large number with no label looks just as convincing. To catch it, read `matches_counted`. It would show 125, the number of matches in the season, instead of 96.

### Overkill solution

```sql
-- Step 1: what does one row look like before I add anything up?
select
    crowd.fixture_id,
    crowd.stage_code,
    crowd.host_club_name,
    crowd.stadium_name,
    crowd.turnstile_attendance
from vl.v_match_attendance as crowd
where crowd.stage_code = 'GROUP'
order by crowd.fixture_id
limit 5;

-- Step 2: does each match appear only once?
select
    count(*) as rows_in_slice,
    count(distinct crowd.fixture_id) as different_matches
from vl.v_match_attendance as crowd
where crowd.stage_code = 'GROUP';

-- Step 3: how many completed group matches does the fixture list hold?
select count(*) as completed_group_matches
from vl.fixture as fixture
where fixture.stage_code = 'GROUP'
  and fixture.fixture_status = 'completed';

-- Answer: the same total, with every column qualified
select
    count(*) as matches_counted,
    sum(crowd.turnstile_attendance) as total_attendance
from vl.v_match_attendance as crowd
where crowd.stage_code = 'GROUP';
```

Step 1 looks at five rows before I add anything up. I read one across and say what it means: match 1001, at Fjordgata Stadion, with 18,185 people through the gates.

<!-- verified-output:D03-Q04:overkill-step-1 -->
| fixture_id | stage_code | host_club_name | stadium_name | turnstile_attendance |
| ---: | --- | --- | --- | ---: |
| 1001 | GROUP | Mørkeblå FC | Fjordgata Stadion | 18185 |
| 1002 | GROUP | Nerazzurri FC | Stadio Porta Lunare | 54317 |
| 1003 | GROUP | Roten Bullen FC | Lindenbogen Arena | 31290 |
| 1004 | GROUP | Giallorossi FC | Stadio Sette Archi | 48438 |
| 1005 | GROUP | Verdiblancos FC | Estadio Naranjal Viejo | 41060 |

5 rows.
<!-- /verified-output -->

Step 2 counts the rows, then counts each different `fixture_id` once. Both numbers are 96, so no match appears twice and no crowd is added twice.

<!-- verified-output:D03-Q04:overkill-step-2 -->
| rows_in_slice | different_matches |
| ---: | ---: |
| 96 | 96 |

1 row.
<!-- /verified-output -->

Step 3 asks the fixture list how many completed group matches there should be. It reads a different object, so it can find a match that never got an attendance figure.

<!-- verified-output:D03-Q04:overkill-step-3 -->
| completed_group_matches |
| ---: |
| 96 |

1 row.
<!-- /verified-output -->

The counts in Steps 2 and 3 are all 96, and they match `matches_counted` in the answer.

**What it costs:** three more queries for one total. They earn their place the first time you use a view, and again when a total looks wrong.

### Verified results

Both answers return one row and two columns. No order was requested, and one row needs none.

Standard:

<!-- verified-output:D03-Q04:standard -->
| matches_counted | total_attendance |
| ---: | ---: |
| 96 | 3699230 |

1 row.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D03-Q04:overkill -->
| matches_counted | total_attendance |
| ---: | ---: |
| 96 | 3699230 |

1 row.
<!-- /verified-output -->

### What it means

The gates counted 3,699,230 entries across 96 group-stage matches, or about 38,534 a match. The operations team can use the total to decide how many stewards and gate staff to plan for next season's group stage.

It counts entries, not different people. Someone who went to three matches is counted three times. It also leaves out ticket holders who did not turn up, so it cannot tell you how many tickets were sold.

### Could we simplify or skip this?

**You can skip the duplicate check if** each match can have only one attendance figure. This database guarantees it. `fixture_id` is the primary key of `vl.attendance`, so it is never missing and never repeats. The view adds one fixture, one stadium and one club to each figure, so it cannot repeat a match either.

**If that were not true,** a repeated row would add the same crowd twice, with no error. `sum(distinct turnstile_attendance)` is not a repair: it would drop a match that happened to have the same crowd as another. No two group matches do today, so it gives the right total here, but only by luck.

The key says nothing about a match with no figure at all. The check `every_match_has_result_and_attendance` covers that. To run it, open [integrity_checks.sql](../database/checks/integrity_checks.sql), run the first query and look for its name in the results. Keep Step 3 if you report while a season is still being played.

### Try one more thing

Change the stage code to `'R16'` for the Round of 16. To verify it, work out the match count first: eight pairs of clubs meet twice, so expect 16.

**You can now** add up a chosen set of rows, and prove which rows are in the total.

## D03-Q05 · Find the highest average home attendance

### Purpose

**Level:** Beginner · **You need:** `avg` from D03-Q03, and the attendance view from D03-Q04

> "Which club drew the highest average crowd at home in the 2026 season? Send me the whole list, best first, with the number of matches behind each average." — Commercial Partnerships Manager

The measure is average turnstile attendance for each home match. An analyst uses an average here because clubs hosted different numbers of matches, so totals would favour the clubs that played more.

### Before you start

- **Data:** the clean installed database, with the 2026 season completed.
- **Open:** `vl.v_match_attendance`. Look at `is_neutral`, `host_club_name` and `turnstile_attendance`.
- **One row represents** one completed match in the view, and one host club in the answer.
- **Columns to expect:** `host_club_name`, `home_matches`, `average_attendance`.

**A decision before we start:** the final does not count as a home match for anyone. It is played at a neutral ground, and neither finalist hosts it. I leave it out of the averages, and I say so whenever I share the list.

### Your turn

Return each host club with its number of home matches and its average attendance to the nearest whole person. Leave out the neutral final. Sort by average, highest first, then by club name.

<details>
<summary>Hint 1</summary>

One row in the view is one match, but you want one row for each club. Which column tells you which matches belong together?

</details>

<details>
<summary>Hint 2</summary>

Filter with `where is_neutral = false`. Then add `group by host_club_name` before `order by`, and use `count(*)` and `avg` as you did today.

</details>

**Check yourself:** you should have 32 rows. Every club plays three home matches in its group, so no club should show fewer than three. A club that went further can show up to six.

### Standard solution

```sql
select
    host_club_name,
    count(*) as home_matches,
    round(avg(turnstile_attendance), 0) as average_attendance
from vl.v_match_attendance
where is_neutral = false
group by host_club_name
order by avg(turnstile_attendance) desc, host_club_name;
```

- `where is_neutral = false` removes the final before anything is counted. `is_neutral` holds only true or false, so it needs no quotes.
- `group by host_club_name` puts each club's matches together and returns one row for each club.
- `count(*)` and `avg` now work inside each group. The denominator is that club's own number of home matches.
- `order by` uses the average before rounding, so two clubs that round to the same number still sort correctly. The club name settles an exact tie.

You saw `group by` in the Overkill steps of D01-Q04. The rule to remember is short: a column after `select` is either in `group by` or inside an aggregate. If you add `stadium_name` to the list and do nothing else, PostgreSQL refuses with an error.

**A common mistake:** forgetting the neutral final. The view gives it no host club, so it does not join any club's average. Instead it becomes a group of its own, with an empty club name and one match. The other averages stay right, so the extra line is easy to miss. It sits fifth in the list, among the real clubs. To catch it, count your rows: 33 instead of 32. Then look at the match behind it:

```sql
select
    crowd.fixture_id,
    crowd.stage_code,
    crowd.stadium_name,
    crowd.host_club_name,
    crowd.turnstile_attendance
from vl.v_match_attendance as crowd
where crowd.host_club_id is null;
```

### Overkill solution

```sql
-- Step 1: how many matches are there, and how many have a host club?
select
    count(*) as rows_in_view,
    count(distinct crowd.fixture_id) as different_matches,
    count(crowd.host_club_id) as matches_with_host,
    count(distinct crowd.host_club_id) as host_clubs
from vl.v_match_attendance as crowd;

-- Step 2: which match am I leaving out?
select
    crowd.fixture_id,
    crowd.stage_code,
    crowd.stadium_name,
    crowd.host_club_name,
    crowd.turnstile_attendance
from vl.v_match_attendance as crowd
where crowd.host_club_id is null;

-- Answer: the same list, with the average written as a division
select
    crowd.host_club_name,
    count(*) as home_matches,
    round(sum(crowd.turnstile_attendance)::numeric / count(*), 0) as average_attendance
from vl.v_match_attendance as crowd
where crowd.host_club_id is not null
group by
    crowd.host_club_id,
    crowd.host_club_name
order by
    sum(crowd.turnstile_attendance)::numeric / count(*) desc,
    crowd.host_club_name;
```

Step 1 counts the view in four ways. `rows_in_view` and `different_matches` are both 125, so no match appears twice. `matches_with_host` is one lower, because only the final has no host. `host_clubs` is 32, the number of rows to expect in the answer.

<!-- verified-output:D03-Q05:overkill-step-1 -->
| rows_in_view | different_matches | matches_with_host | host_clubs |
| ---: | ---: | ---: | ---: |
| 125 | 125 | 124 | 32 |

1 row.
<!-- /verified-output -->

Step 2 shows the match I am leaving out, so the decision is visible. There is one row, and its stage is `FINAL`.

<!-- verified-output:D03-Q05:overkill-step-2 -->
| fixture_id | stage_code | stadium_name | host_club_name | turnstile_attendance |
| ---: | --- | --- | --- | ---: |
| 5001 | FINAL | Loomgate Stadium | [NULL] | 61207 |

1 row.
<!-- /verified-output -->

The answer finds the same matches in another way: `host_club_id is not null` instead of `is_neutral = false`. It also writes the average as a total divided by a count, with the cast from D03-Q03. If you add up its `home_matches` column, you get 124, the same as `matches_with_host`.

It groups by the club's ID as well as its name. The ID is what identifies a club, and the name is what people read.

**What it costs:** two more queries, and the division appears twice, so a change has to be made in both places. The Standard answer is easier to maintain.

### Verified results

Both answers return 32 rows in the same sequence. They are sorted by the average before rounding, highest first, then by `host_club_name`. The tables below show the first ten.

Standard:

<!-- verified-output:D03-Q05:standard -->
| host_club_name | home_matches | average_attendance |
| --- | ---: | ---: |
| Rouge-et-Bleu FC | 3 | 73590 |
| Merengues FC | 4 | 65562 |
| Schwarzgelben FC | 3 | 63804 |
| Roten FC | 4 | 63295 |
| Red Devils FC | 3 | 59640 |
| Citizens FC | 3 | 56731 |
| Nerazzurri FC | 4 | 56348 |
| Reds FC | 5 | 54368 |
| Gunners FC | 6 | 53213 |
| Blaugrana FC | 6 | 49505 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D03-Q05:overkill -->
| host_club_name | home_matches | average_attendance |
| --- | ---: | ---: |
| Rouge-et-Bleu FC | 3 | 73590 |
| Merengues FC | 4 | 65562 |
| Schwarzgelben FC | 3 | 63804 |
| Roten FC | 4 | 63295 |
| Red Devils FC | 3 | 59640 |
| Citizens FC | 3 | 56731 |
| Nerazzurri FC | 4 | 56348 |
| Reds FC | 5 | 54368 |
| Gunners FC | 6 | 53213 |
| Blaugrana FC | 6 | 49505 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

The top row answers the question: Rouge-et-Bleu FC drew the highest average home crowd, 73,590 over three matches. Merengues FC came next with 65,562, about 8,000 fewer, so the lead is clear. The partnerships manager can use the list to choose where a sponsor's stand would be seen by most people.

An average of three matches moves a lot if one crowd is unusual, so read `home_matches` before you lean on a figure. Gunners FC's 53,213 has six matches behind it, twice as many as the leader's average. A large average also needs a large ground. This list cannot tell you which club fills its seats best.

### Could we simplify or skip this?

**You can skip the neutral filter if** the report covers only the group stage, where every match has a host. The check constraint `fixture_final_shape` proves it, because it allows a neutral match only in the final. That would be a different report, though: it leaves out the knockout home matches.

**If the final were counted at its stadium,** one club's ground would gain a match that the club did not play in. Grouping by `stadium_name` without the filter does exactly that to Loomgate Stadium, the home of Citizens FC. It would show four matches instead of three and a higher average, and nobody would see why. Keep the filter for any full-season list.

You can also group by the name alone, as the Standard answer does. The unique index `club_name_normalised_uq` means that two clubs can never share a name.

### Try one more thing

Add `sum(turnstile_attendance) as total_attendance` to the list and sort by `sum(turnstile_attendance) desc, host_club_name` instead. Does the same club lead? To verify it, take one club, multiply its average by its matches and compare that with its total. The two can differ slightly, because the average is rounded.

**You can now** turn a list of matches into one row for each club, and explain what each average was divided by.

## Reflection

Today I used five aggregates: `count`, `sum`, `avg`, `min` and `max`. The habit I am keeping is to put the count beside the figure. A total or an average means little until I know how many rows are behind it.

Before you close DBeaver, explain to someone, or write down, why the final is not in the home averages.

**Optional next action:** repeat D03-Q05 for the group stage only, by changing the filter to `stage_code = 'GROUP'`. Every club should then show three home matches.

## Next: Day 04

Next I look at the players and staff: who was in a squad on a given date, who the goalkeepers are, and who earns more than a set salary. Those exercises go back to filters, this time with dates and codes. Nothing needs resetting before you start.
