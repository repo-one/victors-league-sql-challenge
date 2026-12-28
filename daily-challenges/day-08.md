# Day 08 · Payroll and operating costs

The finance desk of the Victors League wants to know what the clubs paid people in 2026. Players sit in one payroll table and staff in another, and the two were never meant to be joined row by row. Today I add up each table on its own, put the totals side by side, and measure them against income.

[SQL for today](day-08.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can total two detailed tables separately and then join the totals. You can show what goes wrong when you join first. You can also calculate a ratio that gives a clear answer when the income is zero or not fully known.

## One-minute recap

On [Day 07](day-07.md) I worked with commercial revenue. Four ideas from it come back today:

- `left join` keeps a club that has no matching rows, and `coalesce` turns its missing total into 0.00. I do that only where our policy says that no rows means zero.
- Two streams can be compared only at a common grain, which here is one row for each club. If each club has several rows on both sides, joining them first causes a fan-out, and amounts repeat.
- `sum(...) filter (where ...)` adds up only the rows that pass a condition.
- A share needs the right total underneath it. `nullif(total, 0)` avoids a division by zero, and I round once, at the end.

From Day 04, remember that `annual_base_salary` is the rate for a full year. It is not what was paid.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so you can run them as often as you like and there is nothing to reset.

1. In DBeaver, open [day-08.sql](day-08.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.player_payroll
order by player_contract_id, period_id
limit 5;
```

You should see one contract in five different months, January to May 2026. Each row has four amounts, and those four make up the cost:

| Column | Meaning |
| --- | --- |
| `base_pay` | The month's share of the yearly salary |
| `bonus_pay` | Win bonuses earned in the month |
| `one_off_pay` | A single payment, such as a settlement when someone leaves |
| `employer_cost` | What the club pays on top: a flat 15% of the other three, which is a rule of this fictional model |

I use **payroll cost** for all four together. `vl.staff_payroll` has the same four columns. Payroll is one part of the operating costs from Day 05, where a prepared view had already added the four amounts on each row.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. Today Overkill looks at the grain of each source, counts rows before and after a join, and compares the tables with a prepared view.

| Exercise | Jump to an answer |
| --- | --- |
| [D08-Q01 · Calculate annual player payroll](#d08-q01--calculate-annual-player-payroll) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D08-Q02 · Calculate annual staff payroll](#d08-q02--calculate-annual-staff-payroll) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D08-Q03 · Compare player and staff costs](#d08-q03--compare-player-and-staff-costs) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D08-Q04 · Find the highest employment costs](#d08-q04--find-the-highest-employment-costs) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D08-Q05 · Measure payroll against revenue](#d08-q05--measure-payroll-against-revenue) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D08-Q01 · Calculate annual player payroll

### Purpose

**Level:** Intermediate · **You need:** `inner join` from Day 06, and `group by` from D03-Q05

> "What did each club's players cost from January to December 2026? Show the parts as well as the total, because I'll be asked about bonuses." — Head of Player Contracts

The measure is player payroll cost in GBP: base pay, bonuses, one-off payments and employer cost. An analyst shows the parts so that a reader can see which one makes a club expensive.

### Before you start

- **Data:** the clean installed database, with payroll closed for all of 2026.
- **Open:** `vl.player_payroll`, `vl.player_contract` and `vl.club`.
- **One row represents** one player contract in one month in `vl.player_payroll`, and one club in the answer.
- **Columns to expect:** `club_id`, `club_name`, `base_pay`, `bonus_pay`, `one_off_pay`, `employer_cost`, `player_payroll_cost`.

December counts as a full month, although the books closed on the 28th. That is a rule of the [financial model](../FINANCIAL_MODEL.md).

### Your turn

Return one row for each club with the four parts and their total for 2026. Sort by the total, highest first, then by `club_id`.

<details>
<summary>Hint 1</summary>

The payroll table has no club column. Which table knows the club that signed each contract?

</details>

<details>
<summary>Hint 2</summary>

Join payroll to the contract, and the contract to the club. For the total, add the four columns on each row inside one `sum`.

</details>

**Check yourself:** you should have 32 rows. Pick one row and add its four parts by hand. They should come to its total.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as player_payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by player_payroll_cost desc, club.club_id;
```

- `from vl.player_payroll` starts with the money, one row per contract and month.
- The first join finds the contract behind each payment. The second finds the club's name.
- `where` sets the period. The table holds only 2026 today, but the query should still say what it covers.
- The first four sums give one part each. The last one adds the four columns on every row, and then adds the rows.

Eight players moved club on 1 September, and each has two contracts. Each club therefore carries only the months it paid for.

**A common mistake:** adding up `annual_base_salary` from the contracts and calling it the wage bill. It counts a full year for someone who joined in July, and two full years for someone who moved. It also leaves out bonuses and employer cost. To catch it, compare the salaries on the contracts with the base pay of the year, as Step 4 below does. The two totals do not match.

### Overkill solution

```sql
-- Step 1: what is one row, and which months are in the table?
select
    count(*) as payroll_rows,
    count(distinct payroll.player_contract_id) as contracts_paid,
    count(distinct payroll.period_id) as months_covered,
    min(payroll.period_id) as first_month,
    max(payroll.period_id) as last_month
from vl.player_payroll as payroll;

-- Step 2: which player contracts have no payroll at all?
select
    contract.player_contract_id,
    contract.club_id,
    contract.contract_type,
    contract.annual_base_salary
from vl.player_contract as contract
left join vl.player_payroll as payroll
    on payroll.player_contract_id = contract.player_contract_id
where payroll.player_contract_id is null
order by contract.player_contract_id;

-- Step 3: do the two joins change the rows or the money?
select
    (
        select count(*)
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as rows_before_joins,
    count(*) as rows_after_joins,
    (
        select sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        )
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as cost_before_joins,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as cost_after_joins
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
where payroll.period_id between 202601 and 202612;

-- Step 4: how far is the salary on the contracts from the pay of the year?
select
    (
        select sum(contract.annual_base_salary)
        from vl.player_contract as contract
    ) as salaries_on_contracts,
    (
        select sum(payroll.base_pay)
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as base_pay_for_year;

-- Answer: the same totals, added up by contract first and then by club
with player_by_contract as (
    select
        payroll.player_contract_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.player_payroll as payroll
    where payroll.period_id between 202601 and 202612
    group by payroll.player_contract_id
)
select
    club.club_id,
    club.club_name,
    sum(player_by_contract.base_pay) as base_pay,
    sum(player_by_contract.bonus_pay) as bonus_pay,
    sum(player_by_contract.one_off_pay) as one_off_pay,
    sum(player_by_contract.employer_cost) as employer_cost,
    sum(player_by_contract.base_pay)
        + sum(player_by_contract.bonus_pay)
        + sum(player_by_contract.one_off_pay)
        + sum(player_by_contract.employer_cost) as player_payroll_cost
from player_by_contract
inner join vl.player_contract as contract
    on contract.player_contract_id = player_by_contract.player_contract_id
inner join vl.club as club
    on club.club_id = contract.club_id
group by
    club.club_id,
    club.club_name
order by
    player_payroll_cost desc,
    club.club_id;
```

Step 1 describes the table before I use it. It covers 12 months, from 202601 to 202612, and 821 contracts.

<!-- verified-output:D08-Q01:overkill-step-1 -->
| payroll_rows | contracts_paid | months_covered | first_month | last_month |
| ---: | ---: | ---: | ---: | ---: |
| 9564 | 821 | 12 | 202601 | 202612 |

1 row.
<!-- /verified-output -->

Step 2 is the anti-join from Day 06. It lists contracts that never found a payroll row. They are the three `loan_in` contracts from D05-Q03. Their parent clubs pay them, and the salary is not disclosed.

<!-- verified-output:D08-Q01:overkill-step-2 -->
| player_contract_id | club_id | contract_type | annual_base_salary |
| ---: | ---: | --- | --- |
| 364 | 207 | loan_in | [NULL] |
| 372 | 207 | loan_in | [NULL] |
| 649 | 402 | loan_in | [NULL] |

3 rows.
<!-- /verified-output -->

Step 3 checks both joins at once. Both row counts are 9,564, and both costs are £1,646,531,091.67. I compare the money as well, because one lost row and one repeated row would leave the count unchanged.

<!-- verified-output:D08-Q01:overkill-step-3 -->
| rows_before_joins | rows_after_joins | cost_before_joins | cost_after_joins |
| ---: | ---: | ---: | ---: |
| 9564 | 9564 | 1646531091.67 | 1646531091.67 |

1 row.
<!-- /verified-output -->

Step 4 is the check from the last section. The salaries on the contracts are £58,888,333.33 higher than the base pay of the year.

<!-- verified-output:D08-Q01:overkill-step-4 -->
| salaries_on_contracts | base_pay_for_year |
| ---: | ---: |
| 1460068000.00 | 1401179666.67 |

1 row.
<!-- /verified-output -->

The answer adds up in two stages. The CTE `player_by_contract` has one row for each contract, whatever the number of months. The second stage adds the contracts of each club. It also builds the total from the four finished parts, not from the detailed rows.

**What it costs:** four more queries and one extra level. The CTE is worth keeping if somebody will ask which contract is behind a figure.

### Verified results

Both answers return 32 rows and seven columns in the same sequence, sorted by `player_payroll_cost` with the highest first, then by `club_id`. The tables show the first ten.

Standard:

<!-- verified-output:D08-Q01:standard -->
| club_id | club_name | base_pay | bonus_pay | one_off_pay | employer_cost | player_payroll_cost |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 101 | Roten FC | 109580000.00 | 2270000.00 | 0.00 | 16777500.00 | 128627500.00 |
| 102 | Merengues FC | 108130000.00 | 911000.00 | 0.00 | 16356150.00 | 125397150.00 |
| 103 | Rouge-et-Bleu FC | 101975000.00 | 837000.00 | 0.00 | 15421800.00 | 118233800.00 |
| 106 | Citizens FC | 96695000.00 | 734000.00 | 0.00 | 14614350.00 | 112043350.00 |
| 104 | Reds FC | 89550000.00 | 2280000.00 | 0.00 | 13774500.00 | 105604500.00 |
| 105 | Nerazzurri FC | 78785000.00 | 1757500.00 | 0.00 | 12081375.00 | 92623875.00 |
| 107 | Gunners FC | 77760000.00 | 2085000.00 | 0.00 | 11976750.00 | 91821750.00 |
| 108 | Blaugrana FC | 71200000.00 | 2037000.00 | 0.00 | 10985550.00 | 84222550.00 |
| 206 | Red Devils FC | 67950833.34 | 473000.00 | 0.00 | 10263575.00 | 78687408.34 |
| 201 | Schwarzgelben FC | 58585000.00 | 294500.00 | 0.00 | 8831925.00 | 67711425.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D08-Q01:overkill -->
| club_id | club_name | base_pay | bonus_pay | one_off_pay | employer_cost | player_payroll_cost |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 101 | Roten FC | 109580000.00 | 2270000.00 | 0.00 | 16777500.00 | 128627500.00 |
| 102 | Merengues FC | 108130000.00 | 911000.00 | 0.00 | 16356150.00 | 125397150.00 |
| 103 | Rouge-et-Bleu FC | 101975000.00 | 837000.00 | 0.00 | 15421800.00 | 118233800.00 |
| 106 | Citizens FC | 96695000.00 | 734000.00 | 0.00 | 14614350.00 | 112043350.00 |
| 104 | Reds FC | 89550000.00 | 2280000.00 | 0.00 | 13774500.00 | 105604500.00 |
| 105 | Nerazzurri FC | 78785000.00 | 1757500.00 | 0.00 | 12081375.00 | 92623875.00 |
| 107 | Gunners FC | 77760000.00 | 2085000.00 | 0.00 | 11976750.00 | 91821750.00 |
| 108 | Blaugrana FC | 71200000.00 | 2037000.00 | 0.00 | 10985550.00 | 84222550.00 |
| 206 | Red Devils FC | 67950833.34 | 473000.00 | 0.00 | 10263575.00 | 78687408.34 |
| 201 | Schwarzgelben FC | 58585000.00 | 294500.00 | 0.00 | 8831925.00 | 67711425.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Read the first row across. Roten FC (101) paid its players £109,580,000 in salaries and £2,270,000 for wins. It paid £16,777,500 on top as the employer, so its players cost £128,627,500.

The Head of Player Contracts can see that bonuses are a small part of that bill, less than 2%. No player had a one-off payment in 2026, so that column is 0.00 for every club.

The figure covers the players a club paid. Blauw-Zwart FC (207) and Belasí FC (402) also had players on loan, and the cost of those does not appear here. It is not known, so do not describe it as zero.

### Could we simplify or skip this?

**You can skip Step 3 if** every payroll row finds exactly one contract and one club. This database guarantees it:

- The foreign key `player_payroll_player_contract_id_fk` refuses a payment without a contract.
- The foreign key `player_contract_club_id_fk` does the same for the club, and neither column can be NULL.
- `player_contract_id` and `club_id` are primary keys, so nothing is found twice.

**If that were not true,** a payment without a contract would drop out of the total, with no error. A separate rule, `player_payroll_grain_uq`, stops one contract being paid twice for a month. None of these shows that every month was loaded. The check `payroll_rows_complete` in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) compares the number of rows with the months that the contracts cover. Run it after a reload.

### Try one more thing

Change the period to `between 202609 and 202612`, the months of the competition. To verify it, compare `bonus_pay` with your first list. It should not move for any club, because the bonuses are for Victors League wins and the first match was on 1 September. Every total should be lower.

**You can now** turn monthly payroll into a yearly cost, and explain why it differs from the salaries in the contracts.

## D08-Q02 · Calculate annual staff payroll

### Purpose

**Level:** Intermediate · **You need:** the pattern from D08-Q01, and role codes from D04-Q05

> "Now the same for staff at each club, January to December 2026. And settle an argument for me: is the manager in that figure or not?" — People Operations Manager

The measure is staff payroll cost in GBP, with the same four parts. An analyst states who is included, because "staff" means different things to different people.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.staff_payroll`, `vl.staff_contract` and `vl.club`. Overkill also opens `vl.entity`.
- **One row represents** one staff contract in one month in `vl.staff_payroll`, and one club in the answer.
- **Columns to expect:** `club_id`, `club_name`, `base_pay`, `bonus_pay`, `one_off_pay`, `employer_cost`, `staff_payroll_cost`, `of_which_manager`.

**A decision before we start:** in this database a manager is a member of staff, with the role code `manager`. So the answer to the argument is yes. I show the manager's cost in its own column, and it is already inside the total.

### Your turn

Return one row for each club with the four parts, the total and the part of the total that belongs to managers. Sort by the total, highest first, then by `club_id`.

<details>
<summary>Hint 1</summary>

The league's own office has staff too. Does the request ask for them? Look at `employer_id` in `vl.staff_contract`.

</details>

<details>
<summary>Hint 2</summary>

Start from D08-Q01 and change the tables. For the last column, repeat the total and add `filter (where contract.role_code = 'manager')`.

</details>

**Check yourself:** you should have 32 rows, and `of_which_manager` should never be higher than the total beside it.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    sum(payroll.base_pay) as base_pay,
    sum(payroll.bonus_pay) as bonus_pay,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(payroll.employer_cost) as employer_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) filter (where contract.role_code = 'manager') as of_which_manager
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
inner join vl.club as club
    on club.club_id = contract.employer_id
where payroll.period_id between 202601 and 202612
group by
    club.club_id,
    club.club_name
order by staff_payroll_cost desc, club.club_id;
```

- `contract.employer_id` is the club, or the organiser. The organiser has the ID 1.
- `inner join vl.club` adds the name. It also removes the organiser's staff, because the organiser is not a club. Here that is what the request needs.
- `filter (where contract.role_code = 'manager')` limits one sum to managers. The other sums still cover everyone.
- `of_which_manager` says in its name that it is part of the total. Never add it on top.

**A common mistake:** adding `and contract.end_date is null` to keep "current staff". The manager who left Partenopei FC on 14 October was still paid for more than nine months. The row count stays at 32, so the grid gives no warning. To catch it, list the contracts that were paid in 2026 and have an end date, as Step 4 below does.

### Overkill solution

```sql
-- Step 1: how many payroll rows survive each join?
select
    (
        select count(*)
        from vl.staff_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as payroll_rows,
    (
        select count(*)
        from vl.staff_payroll as payroll
        inner join vl.staff_contract as contract
            on contract.staff_contract_id = payroll.staff_contract_id
        where payroll.period_id between 202601 and 202612
    ) as rows_after_contract,
    (
        select count(*)
        from vl.staff_payroll as payroll
        inner join vl.staff_contract as contract
            on contract.staff_contract_id = payroll.staff_contract_id
        inner join vl.club as club
            on club.club_id = contract.employer_id
        where payroll.period_id between 202601 and 202612
    ) as rows_after_club;

-- Step 2: whose rows did the last join remove?
select
    employer.entity_type,
    count(distinct employer.entity_id) as employers,
    count(*) as payroll_rows,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
inner join vl.entity as employer
    on employer.entity_id = contract.employer_id
where payroll.period_id between 202601 and 202612
group by employer.entity_type
order by employer.entity_type;

-- Step 3: which roles are in the clubs' staff payroll, and is manager one?
select
    contract.role_code,
    count(distinct contract.employer_id) as clubs,
    count(distinct contract.staff_contract_id) as contracts,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
inner join vl.club as club
    on club.club_id = contract.employer_id
where payroll.period_id between 202601 and 202612
group by contract.role_code
order by staff_payroll_cost desc, contract.role_code;

-- Step 4: who was paid in 2026 but had left by the end of the year?
select
    contract.staff_contract_id,
    contract.employer_id,
    contract.role_code,
    contract.end_date,
    sum(payroll.one_off_pay) as one_off_pay,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as staff_payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where payroll.period_id between 202601 and 202612
  and contract.end_date is not null
group by
    contract.staff_contract_id,
    contract.employer_id,
    contract.role_code,
    contract.end_date
order by contract.staff_contract_id;

-- Answer: the same totals, added up by club and role first
with staff_by_role as (
    select
        contract.employer_id,
        contract.role_code,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as role_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by
        contract.employer_id,
        contract.role_code
)
select
    club.club_id,
    club.club_name,
    sum(staff_by_role.base_pay) as base_pay,
    sum(staff_by_role.bonus_pay) as bonus_pay,
    sum(staff_by_role.one_off_pay) as one_off_pay,
    sum(staff_by_role.employer_cost) as employer_cost,
    sum(staff_by_role.role_cost) as staff_payroll_cost,
    sum(staff_by_role.role_cost)
        filter (where staff_by_role.role_code = 'manager') as of_which_manager
from staff_by_role
inner join vl.club as club
    on club.club_id = staff_by_role.employer_id
group by
    club.club_id,
    club.club_name
order by
    staff_payroll_cost desc,
    club.club_id;
```

Step 1 counts the rows after each join. The first two numbers match. The third is lower by 480 rows, and I want to know why before I go on.

<!-- verified-output:D08-Q02:overkill-step-1 -->
| payroll_rows | rows_after_contract | rows_after_club |
| ---: | ---: | ---: |
| 5857 | 5857 | 5377 |

1 row.
<!-- /verified-output -->

Step 2 finds the missing rows. `vl.entity`, from D07-Q01, covers the organiser as well as the clubs. The 480 rows belong to the organiser, and the two row counts add up to the 5,857 in Step 1. The organiser's payroll of £9,346,050 is a real cost, but it belongs to the league.

<!-- verified-output:D08-Q02:overkill-step-2 -->
| entity_type | employers | payroll_rows | staff_payroll_cost |
| --- | ---: | ---: | ---: |
| club | 32 | 5377 | 123821075.00 |
| organiser | 1 | 480 | 9346050.00 |

2 rows.
<!-- /verified-output -->

Step 3 settles the argument with evidence. `manager` is one of the 11 roles, at all 32 clubs. There are 33 manager contracts, because one club changed manager. The role below the first ten is `fitness_coach`.

<!-- verified-output:D08-Q02:overkill-step-3 -->
| role_code | clubs | contracts | staff_payroll_cost |
| --- | ---: | ---: | ---: |
| manager | 32 | 33 | 66951275.00 |
| assistant_manager | 32 | 32 | 8965400.00 |
| head_coach | 32 | 32 | 7423825.00 |
| physiotherapist | 32 | 64 | 6353750.00 |
| analyst | 32 | 64 | 5848900.00 |
| doctor | 32 | 32 | 5819000.00 |
| commercial_manager | 32 | 32 | 4794925.00 |
| administrator | 32 | 64 | 4788025.00 |
| finance_officer | 32 | 32 | 4549975.00 |
| goalkeeping_coach | 32 | 32 | 4380350.00 |

First 10 of 11 rows.
<!-- /verified-output -->

Step 4 names the contract that ended. There is only one: the manager who left Partenopei FC (304) on 14 October 2026, with a one-off payment of £6,000,000.

<!-- verified-output:D08-Q02:overkill-step-4 -->
| staff_contract_id | employer_id | role_code | end_date | one_off_pay | staff_payroll_cost |
| ---: | ---: | --- | --- | ---: | ---: |
| 267 | 304 | manager | 2026-10-14 | 6000000.00 | 7573900.00 |

1 row.
<!-- /verified-output -->

The answer adds up by club and role first. If you run the CTE on its own, you can see what each role costs at each employer, the organiser included. The second stage adds the roles together and picks out the manager.

**What it costs:** four more queries and a CTE with two grouping columns. I would keep Steps 1 and 2 at work, because a join that removes rows should always have a reason.

### Verified results

Both answers return 32 rows and eight columns in the same sequence, sorted by `staff_payroll_cost` with the highest first, then by `club_id`. The tables show the first ten.

Standard:

<!-- verified-output:D08-Q02:standard -->
| club_id | club_name | base_pay | bonus_pay | one_off_pay | employer_cost | staff_payroll_cost | of_which_manager |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 304 | Partenopei FC | 1806000.00 | 0.00 | 6000000.00 | 1170900.00 | 8976900.00 | 7801025.00 |
| 102 | Merengues FC | 6842500.00 | 10000.00 | 0.00 | 1027875.00 | 7880375.00 | 4634500.00 |
| 101 | Roten FC | 6741500.00 | 20000.00 | 0.00 | 1014225.00 | 7775725.00 | 4370000.00 |
| 103 | Rouge-et-Bleu FC | 6228000.00 | 10000.00 | 0.00 | 935700.00 | 7173700.00 | 4071000.00 |
| 105 | Nerazzurri FC | 5506000.00 | 25000.00 | 0.00 | 829650.00 | 6360650.00 | 3789250.00 |
| 106 | Citizens FC | 5508000.00 | 10000.00 | 0.00 | 827700.00 | 6345700.00 | 3381000.00 |
| 107 | Gunners FC | 5323000.00 | 30000.00 | 0.00 | 802950.00 | 6155950.00 | 3300500.00 |
| 108 | Blaugrana FC | 4811500.00 | 35000.00 | 0.00 | 726975.00 | 5573475.00 | 3122250.00 |
| 206 | Red Devils FC | 4347000.00 | 10000.00 | 0.00 | 653550.00 | 5010550.00 | 2737000.00 |
| 104 | Reds FC | 4217000.00 | 30000.00 | 0.00 | 637050.00 | 4884050.00 | 2541500.00 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D08-Q02:overkill -->
| club_id | club_name | base_pay | bonus_pay | one_off_pay | employer_cost | staff_payroll_cost | of_which_manager |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 304 | Partenopei FC | 1806000.00 | 0.00 | 6000000.00 | 1170900.00 | 8976900.00 | 7801025.00 |
| 102 | Merengues FC | 6842500.00 | 10000.00 | 0.00 | 1027875.00 | 7880375.00 | 4634500.00 |
| 101 | Roten FC | 6741500.00 | 20000.00 | 0.00 | 1014225.00 | 7775725.00 | 4370000.00 |
| 103 | Rouge-et-Bleu FC | 6228000.00 | 10000.00 | 0.00 | 935700.00 | 7173700.00 | 4071000.00 |
| 105 | Nerazzurri FC | 5506000.00 | 25000.00 | 0.00 | 829650.00 | 6360650.00 | 3789250.00 |
| 106 | Citizens FC | 5508000.00 | 10000.00 | 0.00 | 827700.00 | 6345700.00 | 3381000.00 |
| 107 | Gunners FC | 5323000.00 | 30000.00 | 0.00 | 802950.00 | 6155950.00 | 3300500.00 |
| 108 | Blaugrana FC | 4811500.00 | 35000.00 | 0.00 | 726975.00 | 5573475.00 | 3122250.00 |
| 206 | Red Devils FC | 4347000.00 | 10000.00 | 0.00 | 653550.00 | 5010550.00 | 2737000.00 |
| 104 | Reds FC | 4217000.00 | 30000.00 | 0.00 | 637050.00 | 4884050.00 | 2541500.00 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Partenopei FC (304) is in the first row, with a staff cost of £8,976,900. Of that, £6,000,000 is the one-off payment to the manager who left, and the 15% employer cost adds £900,000 to it. The club's place at the top says more about one decision in October than about the size of its office.

The People Operations Manager should mention that before anyone compares clubs.

The total covers people on a staff contract. It leaves out players, match officials and any outside company that a club pays for a service.

### Could we simplify or skip this?

**You can skip a separate rule for the organiser if** the join to `vl.club` already leaves it out. It does here, because that table holds only the 32 clubs. The check `clubs_and_entries` counts them. The organiser is stored only in `vl.entity`, which has 33 rows.

**If the organiser were ever added to `vl.club`,** its office would appear in the list as a 33rd club. The row count would show it. If you group by `employer_id` without the join, write `employer_id <> 1` yourself.

You can also trust `role_code` without searching job titles. It cannot be NULL, and `staff_contract_role_code_fk` refuses a code that is not on the agreed list.

### Try one more thing

Leave managers out by adding `and contract.role_code <> 'manager'` to the `where` clause. To verify it, take one club and subtract its first `of_which_manager` from its first total. The result should match the new total. The manager column now shows `[NULL]`, because no row is left for it to add.

**You can now** say exactly who is inside a staff cost, and explain where the other rows went.

## D08-Q03 · Compare player and staff costs

### Purpose

**Level:** Intermediate · **You need:** both totals above, and a query in brackets that stands where a table would, as in the Overkill answer to D05-Q02

> "Put player and staff costs next to each other for each club in 2026. I'd like to see where staff take the largest share of the wage bill." — League Finance Manager

The measure is the staff share: staff payroll cost divided by player and staff payroll cost together. An analyst uses a share because the clubs differ so much in size.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.player_payroll`, `vl.player_contract`, `vl.staff_payroll`, `vl.staff_contract` and `vl.club`.
- **One row represents** one club in the answer. In each payroll table, one row is one contract in one month.
- **Columns to expect:** `club_id`, `club_name`, `player_payroll_cost`, `staff_payroll_cost`, `staff_share_pct`.

### Your turn

Return one row for each club with both costs and the staff share as a percentage to one decimal place. Sort by the share, highest first, then by `club_id`.

<details>
<summary>Hint 1</summary>

One club has many player rows and many staff rows. If you match them on the club alone, how many staff rows does one player row find?

</details>

<details>
<summary>Hint 2</summary>

Write each total as its own query with one row per club. Put each one in brackets after `inner join`, give it an alias, and join both to `vl.club`.

</details>

**Check yourself:** you should have 32 rows. The two costs for any club should match D08-Q01 and D08-Q02 to the penny.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    player_total.player_payroll_cost,
    staff_total.staff_payroll_cost,
    round(
        100 * staff_total.staff_payroll_cost
        / (player_total.player_payroll_cost + staff_total.staff_payroll_cost),
        1
    ) as staff_share_pct
from vl.club as club
inner join (
    select
        contract.club_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as player_payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
) as player_total
    on player_total.club_id = club.club_id
inner join (
    select
        contract.employer_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as staff_payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
) as staff_total
    on staff_total.employer_id = club.club_id
order by staff_share_pct desc, club.club_id;
```

- The first query in brackets is D08-Q01 without the names. It gives one row per club, called `player_total`.
- The second does the same for staff. It has one more row, for the organiser, which finds no club and drops out.
- Both joins now match one row with one row, so nothing can repeat.
- `100 *` comes first, so the share is a percentage. `round(..., 1)` runs once, at the end.

**A common mistake:** joining both payroll tables to the club and adding up afterwards. A player row and a staff row can share a club and a month, but nothing pairs one player with one member of staff. So each player row meets every staff row of that club. This is the fan-out from D07-Q03, and here it inflates both sides.

Suppose a club had 10 player rows and 4 staff rows. The join would return 40 rows. Each player cost would be counted 4 times, and each staff cost 10 times. There is no error, and the list still has 32 clubs. To catch it, compare the row count after the join with the rows in each source, as Steps 1 and 2 below do.

`sum(distinct ...)` does not repair it. Two people on the same pay in the same month would be counted once. So would one person on the same pay in two months. Both totals come out too low.

### Overkill solution

```sql
-- Step 1: for one club, how many payroll rows does each source hold?
select
    'player' as payroll_source,
    count(*) as payroll_rows,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as payroll_cost
from vl.player_payroll as payroll
inner join vl.player_contract as contract
    on contract.player_contract_id = payroll.player_contract_id
where contract.club_id = 304
  and payroll.period_id between 202601 and 202612
union all
select
    'staff' as payroll_source,
    count(*) as payroll_rows,
    sum(
        payroll.base_pay + payroll.bonus_pay
        + payroll.one_off_pay + payroll.employer_cost
    ) as payroll_cost
from vl.staff_payroll as payroll
inner join vl.staff_contract as contract
    on contract.staff_contract_id = payroll.staff_contract_id
where contract.employer_id = 304
  and payroll.period_id between 202601 and 202612
order by payroll_source;

-- Step 2: what happens if I join both raw sets to that club at once?
select
    count(*) as rows_after_raw_join,
    count(distinct player_pay.player_payroll_id) as different_player_rows,
    count(distinct staff_pay.staff_payroll_id) as different_staff_rows,
    sum(
        player_pay.base_pay + player_pay.bonus_pay
        + player_pay.one_off_pay + player_pay.employer_cost
    ) as inflated_player_cost,
    sum(
        staff_pay.base_pay + staff_pay.bonus_pay
        + staff_pay.one_off_pay + staff_pay.employer_cost
    ) as inflated_staff_cost
from vl.club as club
inner join vl.player_contract as player_deal
    on player_deal.club_id = club.club_id
inner join vl.player_payroll as player_pay
    on player_pay.player_contract_id = player_deal.player_contract_id
inner join vl.staff_contract as staff_deal
    on staff_deal.employer_id = club.club_id
inner join vl.staff_payroll as staff_pay
    on staff_pay.staff_contract_id = staff_deal.staff_contract_id
where club.club_id = 304
  and player_pay.period_id between 202601 and 202612
  and staff_pay.period_id between 202601 and 202612;

-- Step 3: how many rows does the join have if each side is added up first?
with player_by_club as (
    select
        contract.club_id,
        count(*) as payroll_rows
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        count(*) as payroll_rows
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
)
select
    (select count(*) from player_by_club) as player_side_rows,
    (select count(*) from staff_by_club) as staff_side_rows,
    count(*) as rows_after_join,
    sum(player_by_club.payroll_rows) as player_payroll_rows,
    sum(staff_by_club.payroll_rows) as staff_payroll_rows
from player_by_club
inner join staff_by_club
    on staff_by_club.employer_id = player_by_club.club_id;

-- Answer: the same comparison, with both sources stacked instead of joined
with payroll_line as (
    select
        contract.club_id,
        'player' as payroll_source,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    union all
    select
        contract.employer_id as club_id,
        'staff' as payroll_source,
        payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost as line_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
)
select
    club.club_id,
    club.club_name,
    sum(payroll_line.line_cost)
        filter (where payroll_line.payroll_source = 'player') as player_payroll_cost,
    sum(payroll_line.line_cost)
        filter (where payroll_line.payroll_source = 'staff') as staff_payroll_cost,
    round(
        100 * sum(payroll_line.line_cost)
            filter (where payroll_line.payroll_source = 'staff')
        / sum(payroll_line.line_cost),
        1
    ) as staff_share_pct
from payroll_line
inner join vl.club as club
    on club.club_id = payroll_line.club_id
group by
    club.club_id,
    club.club_name
order by
    staff_share_pct desc,
    club.club_id;
```

Steps 1 and 2 look at one club, Partenopei FC (304), so that the numbers stay readable. Step 1 counts the rows in each source, 300 and 169, and gives the correct costs.

<!-- verified-output:D08-Q03:overkill-step-1 -->
| payroll_source | payroll_rows | payroll_cost |
| --- | ---: | ---: |
| player | 300 | 19885800.00 |
| staff | 169 | 8976900.00 |

2 rows.
<!-- /verified-output -->

Step 2 is the raw join, run on purpose. Check three things:

- `rows_after_raw_join` is the player rows multiplied by the staff rows: 300 × 169 = 50,700.
- `inflated_player_cost` is the correct player cost multiplied by 169, the number of staff rows.
- `inflated_staff_cost` is the correct staff cost multiplied by 300, the number of player rows.

A player bill of £19.9 million has become £3.36 billion.

<!-- verified-output:D08-Q03:overkill-step-2 -->
| rows_after_raw_join | different_player_rows | different_staff_rows | inflated_player_cost | inflated_staff_cost |
| ---: | ---: | ---: | ---: | ---: |
| 50700 | 300 | 169 | 3360700200.00 | 2693070000.00 |

1 row.
<!-- /verified-output -->

Step 3 repeats the join after each side has been added up. The player side has 32 rows. The staff side has 33, because it includes the organiser. After the join there are 32.

The last two columns count the payroll rows behind the totals. They match the rows after the joins in D08-Q01 and D08-Q02.

<!-- verified-output:D08-Q03:overkill-step-3 -->
| player_side_rows | staff_side_rows | rows_after_join | player_payroll_rows | staff_payroll_rows |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 33 | 32 | 9564 | 5377 |

1 row.
<!-- /verified-output -->

The answer avoids the join between the two sources completely. `union all`, from D06-Q05, puts the player lines and the staff lines in one long list, with a label for each. Then `filter` adds up each label in its own column. This is the conditional aggregation from Day 07, over two sources.

**What it costs:** three more queries, one of which is wrong by design. The stacked list is easy to extend with a third source. The Standard answer is easier to check, because each total can be run alone.

### Verified results

Both answers return 32 rows and five columns in the same sequence, sorted by `staff_share_pct` with the highest first, then by `club_id`. Clubs with the same rounded share are in ID order, as Hirnyky FC (308) and Sešívaní FC (401) show at 9.2. The tables show the first ten.

Standard:

<!-- verified-output:D08-Q03:standard -->
| club_id | club_name | player_payroll_cost | staff_payroll_cost | staff_share_pct |
| ---: | --- | ---: | ---: | ---: |
| 304 | Partenopei FC | 19885800.00 | 8976900.00 | 31.1 |
| 408 | Owls FC | 7985600.00 | 1314450.00 | 14.1 |
| 402 | Belasí FC | 12999025.00 | 1644500.00 | 11.2 |
| 405 | Athletiker FC | 13975950.00 | 1697975.00 | 10.8 |
| 407 | Mørkeblå FC | 13547000.00 | 1535250.00 | 10.2 |
| 406 | Sang et Or FC | 16074700.00 | 1752600.00 | 9.8 |
| 404 | Kitrinomavri FC | 19405100.00 | 2011925.00 | 9.4 |
| 308 | Hirnyky FC | 21078350.00 | 2125775.00 | 9.2 |
| 401 | Sešívaní FC | 19619575.00 | 1976850.00 | 9.2 |
| 301 | Trots van Zuid FC | 26914408.33 | 2586350.00 | 8.8 |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D08-Q03:overkill -->
| club_id | club_name | player_payroll_cost | staff_payroll_cost | staff_share_pct |
| ---: | --- | ---: | ---: | ---: |
| 304 | Partenopei FC | 19885800.00 | 8976900.00 | 31.1 |
| 408 | Owls FC | 7985600.00 | 1314450.00 | 14.1 |
| 402 | Belasí FC | 12999025.00 | 1644500.00 | 11.2 |
| 405 | Athletiker FC | 13975950.00 | 1697975.00 | 10.8 |
| 407 | Mørkeblå FC | 13547000.00 | 1535250.00 | 10.2 |
| 406 | Sang et Or FC | 16074700.00 | 1752600.00 | 9.8 |
| 404 | Kitrinomavri FC | 19405100.00 | 2011925.00 | 9.4 |
| 308 | Hirnyky FC | 21078350.00 | 2125775.00 | 9.2 |
| 401 | Sešívaní FC | 19619575.00 | 1976850.00 | 9.2 |
| 301 | Trots van Zuid FC | 26914408.33 | 2586350.00 | 8.8 |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Take the second row. Owls FC (408) has a share of 14.1%, so £14.10 of every £100 it spent on pay went to staff, and £85.90 went to players. The League Finance Manager can use the list to choose which clubs to ask about their staffing.

Be careful with Partenopei FC. Its share of 31.1% includes the £6,000,000 settlement from October, so it does not describe a normal year. A high share at a club with a small wage bill can also be ordinary. Every club here employs a doctor and a finance officer, whatever its size.

### Could we simplify or skip this?

**You can skip adding up before the join if** one side has at most one row per club, and you add up only the other side. A unique constraint on that club column would prove it.

Neither payroll table has that guarantee. `player_payroll_grain_uq` and `staff_payroll_grain_uq` allow one row per contract and month, and a club has many contracts. **If you relied on them,** both costs would be multiplied. A unique constraint protects its own table. It cannot protect you from a second table with many rows.

Totals as wrong as those in Step 2 are easy to notice. With two staff rows for each club, the player cost would only double, and somebody might believe it. So I keep the row counts whenever two detailed sources meet.

### Try one more thing

Remove `+ payroll.one_off_pay` from the staff total and run the query again. To verify it, compare `staff_payroll_cost` with your first list. Only Partenopei FC should change, by exactly £6,000,000, and Owls FC should now be first. The employer cost on that payment is still included.

**You can now** combine two detailed tables safely, and explain why joining them directly multiplies the money.

## D08-Q04 · Find the highest employment costs

### Purpose

**Level:** Intermediate · **You need:** two totals joined at club grain, from D08-Q03

> "Which five clubs spent the most on people in 2026, players and staff together? Show me how each total is made up, so I can check it myself." — Head of Financial Regulation

The measure is **total employment cost** in GBP: player payroll cost plus staff payroll cost. An analyst shows the parts so that the reader can test the total without opening the database.

### Before you start

- **Data:** the clean installed database.
- **Open:** the same five tables as in D08-Q03. Overkill also opens `vl.v_expense_recognised`.
- **One row represents** one club among the five highest.
- **Columns to expect:** `club_id`, `club_name`, `player_payroll_cost`, `staff_payroll_cost`, `base_pay`, `bonus_pay`, `one_off_pay`, `employer_cost`, `total_employment_cost`.

The grid splits the same total in two ways. The first two amounts say **who** was paid. The next four say **what** they were paid for.

### Your turn

Return the five clubs with the highest total employment cost, with both sets of parts. Sort by the total, highest first, then by `club_id`.

<details>
<summary>Hint 1</summary>

Which parts do players and staff have in common? How would you get one `base_pay` figure for the whole club?

</details>

<details>
<summary>Hint 2</summary>

Start from D08-Q03 and return the four parts as well from each query in brackets. Outside the brackets, add the player and staff versions of each part. Finish with `limit 5`.

</details>

**Check yourself:** you should have five rows. On each one, player plus staff should reach the total, and so should the four parts.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    player_total.payroll_cost as player_payroll_cost,
    staff_total.payroll_cost as staff_payroll_cost,
    player_total.base_pay + staff_total.base_pay as base_pay,
    player_total.bonus_pay + staff_total.bonus_pay as bonus_pay,
    player_total.one_off_pay + staff_total.one_off_pay as one_off_pay,
    player_total.employer_cost + staff_total.employer_cost as employer_cost,
    player_total.payroll_cost + staff_total.payroll_cost as total_employment_cost
from vl.club as club
inner join (
    select
        contract.club_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
) as player_total
    on player_total.club_id = club.club_id
inner join (
    select
        contract.employer_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
) as staff_total
    on staff_total.employer_id = club.club_id
order by total_employment_cost desc, club.club_id
limit 5;
```

- Each query in brackets returns five amounts for each club: the four parts and their sum.
- `player_total.base_pay + staff_total.base_pay` adds the same part from both sides. This is safe because each side has one row per club.
- `total_employment_cost` adds the two payroll costs.
- `order by` works on all 32 clubs, and `limit 5` then keeps the first five.

**A common mistake:** adding all six amounts to get the total. The two sets describe the same money, so the result would be twice as large. To catch it, add one set and then the other, and compare. Each should reach the total alone. Step 1 below makes that comparison for every club.

### Overkill solution

```sql
-- Step 1: do the two ways of adding up agree for all the clubs?
with player_by_club as (
    select
        contract.club_id,
        sum(payroll.base_pay + payroll.bonus_pay + payroll.one_off_pay) as gross_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        sum(payroll.base_pay + payroll.bonus_pay + payroll.one_off_pay) as gross_pay,
        sum(payroll.employer_cost) as employer_cost,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
)
select
    count(*) as clubs_checked,
    count(*) filter (
        where player_by_club.payroll_cost + staff_by_club.payroll_cost
            <> player_by_club.gross_pay + staff_by_club.gross_pay
                + player_by_club.employer_cost + staff_by_club.employer_cost
    ) as clubs_that_disagree
from player_by_club
inner join staff_by_club
    on staff_by_club.employer_id = player_by_club.club_id;

-- Step 2: which clubs sit on either side of the cut at five?
select
    cost.owner_id as club_id,
    sum(cost.amount) as total_employment_cost
from vl.v_expense_recognised as cost
where cost.period_id between 202601 and 202612
  and cost.category_code in ('player_wages', 'staff_wages')
  and cost.owner_id <> 1
group by cost.owner_id
order by
    total_employment_cost desc,
    club_id
limit 6;

-- Answer: the same five clubs, with the total built from the pay components
with player_by_club as (
    select
        contract.club_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        sum(payroll.base_pay) as base_pay,
        sum(payroll.bonus_pay) as bonus_pay,
        sum(payroll.one_off_pay) as one_off_pay,
        sum(payroll.employer_cost) as employer_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
),
employment_by_club as (
    select
        player_by_club.club_id,
        player_by_club.base_pay + player_by_club.bonus_pay
            + player_by_club.one_off_pay
            + player_by_club.employer_cost as player_payroll_cost,
        staff_by_club.base_pay + staff_by_club.bonus_pay
            + staff_by_club.one_off_pay
            + staff_by_club.employer_cost as staff_payroll_cost,
        player_by_club.base_pay + staff_by_club.base_pay as base_pay,
        player_by_club.bonus_pay + staff_by_club.bonus_pay as bonus_pay,
        player_by_club.one_off_pay + staff_by_club.one_off_pay as one_off_pay,
        player_by_club.employer_cost + staff_by_club.employer_cost as employer_cost
    from player_by_club
    inner join staff_by_club
        on staff_by_club.employer_id = player_by_club.club_id
)
select
    club.club_id,
    club.club_name,
    employment_by_club.player_payroll_cost,
    employment_by_club.staff_payroll_cost,
    employment_by_club.base_pay,
    employment_by_club.bonus_pay,
    employment_by_club.one_off_pay,
    employment_by_club.employer_cost,
    employment_by_club.base_pay + employment_by_club.bonus_pay
        + employment_by_club.one_off_pay
        + employment_by_club.employer_cost as total_employment_cost
from employment_by_club
inner join vl.club as club
    on club.club_id = employment_by_club.club_id
order by
    total_employment_cost desc,
    club.club_id
limit 5;
```

Step 1 adds up each club in both ways and counts the clubs where they differ. It checks 32 clubs, and none disagree.

<!-- verified-output:D08-Q04:overkill-step-1 -->
| clubs_checked | clubs_that_disagree |
| ---: | ---: |
| 32 | 0 |

1 row.
<!-- /verified-output -->

Step 2 asks for six clubs instead of five, from a different source. `vl.v_expense_recognised` is the cost view from Day 05, with wages already included. The first five match the answer. The sixth, Nerazzurri FC (105), is £11,504,025 behind the fifth. If the two had the same cost, "the top five" would not be a fair cut.

<!-- verified-output:D08-Q04:overkill-step-2 -->
| club_id | total_employment_cost |
| ---: | ---: |
| 101 | 136403225.00 |
| 102 | 133277525.00 |
| 103 | 125407500.00 |
| 106 | 118389050.00 |
| 104 | 110488550.00 |
| 105 | 98984525.00 |

6 rows.
<!-- /verified-output -->

The answer uses three CTEs. The first two have one row per club for players and for staff, and the third puts them together. The final total is built from the four parts, while the Standard answer adds players and staff. Two routes to one figure is the point of the exercise.

**What it costs:** two more queries and a longer answer with three CTEs. For a figure that starts a formal review, I would pay that. For a quick look, I would run Step 2 alone.

### Verified results

Both answers return five rows and nine columns in the same sequence, sorted by `total_employment_cost` with the highest first, then by `club_id`.

Standard:

<!-- verified-output:D08-Q04:standard -->
| club_id | club_name | player_payroll_cost | staff_payroll_cost | base_pay | bonus_pay | one_off_pay | employer_cost | total_employment_cost |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 101 | Roten FC | 128627500.00 | 7775725.00 | 116321500.00 | 2290000.00 | 0.00 | 17791725.00 | 136403225.00 |
| 102 | Merengues FC | 125397150.00 | 7880375.00 | 114972500.00 | 921000.00 | 0.00 | 17384025.00 | 133277525.00 |
| 103 | Rouge-et-Bleu FC | 118233800.00 | 7173700.00 | 108203000.00 | 847000.00 | 0.00 | 16357500.00 | 125407500.00 |
| 106 | Citizens FC | 112043350.00 | 6345700.00 | 102203000.00 | 744000.00 | 0.00 | 15442050.00 | 118389050.00 |
| 104 | Reds FC | 105604500.00 | 4884050.00 | 93767000.00 | 2310000.00 | 0.00 | 14411550.00 | 110488550.00 |

5 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D08-Q04:overkill -->
| club_id | club_name | player_payroll_cost | staff_payroll_cost | base_pay | bonus_pay | one_off_pay | employer_cost | total_employment_cost |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 101 | Roten FC | 128627500.00 | 7775725.00 | 116321500.00 | 2290000.00 | 0.00 | 17791725.00 | 136403225.00 |
| 102 | Merengues FC | 125397150.00 | 7880375.00 | 114972500.00 | 921000.00 | 0.00 | 17384025.00 | 133277525.00 |
| 103 | Rouge-et-Bleu FC | 118233800.00 | 7173700.00 | 108203000.00 | 847000.00 | 0.00 | 16357500.00 | 125407500.00 |
| 106 | Citizens FC | 112043350.00 | 6345700.00 | 102203000.00 | 744000.00 | 0.00 | 15442050.00 | 118389050.00 |
| 104 | Reds FC | 105604500.00 | 4884050.00 | 93767000.00 | 2310000.00 | 0.00 | 14411550.00 | 110488550.00 |

5 rows.
<!-- /verified-output -->

### What it means

Take the first row. Roten FC (101) spent the most on people, £136,403,225. Players account for £128,627,500 of it, and staff for £7,775,725. The same total is £116,321,500 of salary, £2,290,000 of bonuses and £17,791,725 of employer cost.

The Head of Financial Regulation can add up either set, and then decide whose contracts to read first.

A place in this list shows size, not trouble. These clubs may also have the highest income. This grid cannot tell you, so the next exercise adds the income.

### Could we simplify or skip this?

**You can skip the payroll tables, and read `vl.v_expense_recognised` as Step 2 does, if** the view carries every payroll row once. Two checks in the results of [integrity_checks.sql](../database/checks/integrity_checks.sql) support it:

- `proof_1_view_totals_match_sources` compares the total of each source table with the view.
- `proof_2_source_keys_unique` looks for a source row that appears twice.

**If that were not true,** reports that read wages from the view would share the same error. They could still agree with each other, so the error would be easy to miss. The view also has one amount per payment. When a reader needs base pay, bonuses and employer cost apart, you still need the tables.

### Try one more thing

Sort by `staff_payroll_cost desc` instead, and keep `club_id` after it. To verify it, compare the five clubs with the first five in D08-Q02. They should be the same, in the same order, with the same staff cost. Partenopei FC should be first.

**You can now** build one total from two sources, and let a reader check it in two directions.

## D08-Q05 · Measure payroll against revenue

### Purpose

**Level:** Intermediate · **You need:** D08-Q04, and `nullif` from Day 07

> "For each club, how much of its 2026 revenue went on pay? If a club's revenue is zero, or we don't have all of it, tell me that. Don't give me a number I can't use." — Chief Financial Officer

The measure is total employment cost divided by external income, both for January to December 2026. An analyst uses this ratio to compare a large club with a small one.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_expense_recognised`, `vl.v_income_recognised`, `vl.club_return` and `vl.club`. Overkill goes back to the payroll tables.
- **One row represents** one club.
- **Columns to expect:** `club_id`, `club_name`, `total_employment_cost`, `external_income`, `payroll_pct_of_income`, `ratio_status`.

`external_income` is the income from outside the league, as in D05-Q01. It leaves out the league's distributions and the hire of the final's venue.

**The rule, agreed before we start:**

| Situation | Ratio | `ratio_status` |
| --- | --- | --- |
| Any month of the period has a `missing` return | NULL | `Income incomplete` |
| Every return arrived, and the income is zero | NULL | `No income` |
| Every return arrived, and there is income | A percentage | `Measured` |

### Your turn

Return one row for each club with both amounts, the ratio to one decimal place and its status. Sort by the ratio, highest first, with the clubs that have no ratio at the end. Then sort by `club_id`.

<details>
<summary>Hint 1</summary>

A month is missing at one club, but other income was recorded for it. Would the ratio come out too high or too low if you ignored that?

</details>

<details>
<summary>Hint 2</summary>

Make one row per club from each source, in brackets. Use `left join` for the income and for the missing returns. Then test the missing returns first in `case`.

</details>

**Check yourself:** you should have 32 rows. One club should be `Income incomplete`, and its ratio should show `[NULL]` in the last row.

### Standard solution

```sql
select
    club.club_id,
    club.club_name,
    employment.total_employment_cost,
    coalesce(revenue.external_income, 0.00) as external_income,
    case
        when gap.club_id is null then round(
            100 * employment.total_employment_cost
            / nullif(revenue.external_income, 0),
            1
        )
    end as payroll_pct_of_income,
    case
        when gap.club_id is not null then 'Income incomplete'
        when coalesce(revenue.external_income, 0) = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from vl.club as club
inner join (
    select
        cost.owner_id,
        sum(cost.amount) as total_employment_cost
    from vl.v_expense_recognised as cost
    where cost.period_id between 202601 and 202612
      and cost.category_code in ('player_wages', 'staff_wages')
    group by cost.owner_id
) as employment
    on employment.owner_id = club.club_id
left join (
    select
        income.owner_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
      and income.movement_class = 'external'
    group by income.owner_id
) as revenue
    on revenue.owner_id = club.club_id
left join (
    select
        monthly.club_id,
        count(*) as missing_months
    from vl.club_return as monthly
    where monthly.period_id between 202601 and 202612
      and monthly.return_status = 'missing'
    group by monthly.club_id
) as gap
    on gap.club_id = club.club_id
order by payroll_pct_of_income desc nulls last, club.club_id;
```

- `employment` reads both kinds of wages from the cost view. Its total for each club should match the one in D08-Q04.
- `revenue` adds up the external income for the same 12 months. Both sides of a ratio must cover the same period.
- `gap` has a row only for a club with a missing return. After the left join, `gap.club_id is null` means that nothing is missing.
- The first `case` calculates a ratio only for complete clubs. `nullif(..., 0)` turns a zero income into NULL, so the division returns NULL and not an error. A club with no income rows is already NULL after the left join.
- The second `case` says why a ratio is absent. It tests for missing information first.
- `nulls last` puts the empty ratios at the end. PostgreSQL would otherwise place them first in a descending sort.

**A common mistake:** leaving out `vl.club_return`. Kanaryalar FC has a full year of wages, but its income return for August never arrived. The query would still print 62.0 for it, among the others. Any income missing from August makes that ratio too high, and nothing on the page says so. To catch it, look at the return status beside the income, as Step 3 below does.

A second mistake is `coalesce(..., 0)` around the whole ratio. Kanaryalar FC would then show 0, and would look like the most careful club in the league. So would a club with no income.

### Overkill solution

```sql
-- Step 1: does the cost view hold the same club payroll as the two tables?
select
    (
        select sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        )
        from vl.player_payroll as payroll
        where payroll.period_id between 202601 and 202612
    ) as player_table_cost,
    (
        select sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        )
        from vl.staff_payroll as payroll
        inner join vl.staff_contract as contract
            on contract.staff_contract_id = payroll.staff_contract_id
        where payroll.period_id between 202601 and 202612
          and contract.employer_id <> 1
    ) as staff_table_cost,
    (
        select sum(cost.amount)
        from vl.v_expense_recognised as cost
        where cost.period_id between 202601 and 202612
          and cost.category_code in ('player_wages', 'staff_wages')
          and cost.owner_id <> 1
    ) as view_cost;

-- Step 2: how many clubs does each source cover before I join them?
select
    (
        select count(*)
        from vl.club as club
    ) as clubs,
    (
        select count(distinct income.owner_id)
        from vl.v_income_recognised as income
        where income.period_id between 202601 and 202612
          and income.movement_class = 'external'
          and income.owner_id <> 1
    ) as clubs_with_income,
    (
        select count(distinct monthly.club_id)
        from vl.club_return as monthly
        where monthly.period_id between 202601 and 202612
          and monthly.return_status = 'missing'
    ) as clubs_with_missing_return;

-- Step 3: what does the same rule say about single months at two clubs?
with cost_by_month as (
    select
        cost.owner_id,
        cost.period_id,
        sum(cost.amount) as employment_cost
    from vl.v_expense_recognised as cost
    where cost.category_code in ('player_wages', 'staff_wages')
    group by
        cost.owner_id,
        cost.period_id
),
income_by_month as (
    select
        income.owner_id,
        income.period_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.movement_class = 'external'
    group by
        income.owner_id,
        income.period_id
)
select
    monthly.club_id,
    monthly.period_id,
    monthly.return_status,
    cost_by_month.employment_cost,
    coalesce(income_by_month.external_income, 0.00) as external_income,
    case
        when monthly.return_status <> 'missing' then round(
            100 * cost_by_month.employment_cost
            / nullif(income_by_month.external_income, 0),
            1
        )
    end as payroll_pct_of_income,
    case
        when monthly.return_status = 'missing' then 'Income incomplete'
        when coalesce(income_by_month.external_income, 0) = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from vl.club_return as monthly
inner join cost_by_month
    on cost_by_month.owner_id = monthly.club_id
    and cost_by_month.period_id = monthly.period_id
left join income_by_month
    on income_by_month.owner_id = monthly.club_id
    and income_by_month.period_id = monthly.period_id
where monthly.club_id in (307, 408)
  and monthly.period_id between 202606 and 202608
order by
    monthly.club_id,
    monthly.period_id;

-- Answer: the same ratios, built from the payroll tables, one grain at a time
with player_by_club as (
    select
        contract.club_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.player_payroll as payroll
    inner join vl.player_contract as contract
        on contract.player_contract_id = payroll.player_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.club_id
),
staff_by_club as (
    select
        contract.employer_id,
        sum(
            payroll.base_pay + payroll.bonus_pay
            + payroll.one_off_pay + payroll.employer_cost
        ) as payroll_cost
    from vl.staff_payroll as payroll
    inner join vl.staff_contract as contract
        on contract.staff_contract_id = payroll.staff_contract_id
    where payroll.period_id between 202601 and 202612
    group by contract.employer_id
),
income_by_club as (
    select
        income.owner_id,
        sum(income.amount) as external_income
    from vl.v_income_recognised as income
    where income.period_id between 202601 and 202612
      and income.movement_class = 'external'
    group by income.owner_id
),
return_by_club as (
    select
        monthly.club_id,
        count(*) filter (where monthly.return_status = 'missing') as missing_months
    from vl.club_return as monthly
    where monthly.period_id between 202601 and 202612
    group by monthly.club_id
),
ratio_input as (
    select
        club.club_id,
        club.club_name,
        player_by_club.payroll_cost + staff_by_club.payroll_cost as total_employment_cost,
        coalesce(income_by_club.external_income, 0.00) as external_income,
        return_by_club.missing_months
    from vl.club as club
    inner join player_by_club
        on player_by_club.club_id = club.club_id
    inner join staff_by_club
        on staff_by_club.employer_id = club.club_id
    inner join return_by_club
        on return_by_club.club_id = club.club_id
    left join income_by_club
        on income_by_club.owner_id = club.club_id
)
select
    ratio_input.club_id,
    ratio_input.club_name,
    ratio_input.total_employment_cost,
    ratio_input.external_income,
    case
        when ratio_input.missing_months > 0 then null
        when ratio_input.external_income = 0 then null
        else round(
            100 * ratio_input.total_employment_cost / ratio_input.external_income,
            1
        )
    end as payroll_pct_of_income,
    case
        when ratio_input.missing_months > 0 then 'Income incomplete'
        when ratio_input.external_income = 0 then 'No income'
        else 'Measured'
    end as ratio_status
from ratio_input
order by
    payroll_pct_of_income desc nulls last,
    ratio_input.club_id;
```

Step 1 reconciles the view with the tables, as on Day 07. The first two amounts add up to the third, to the penny. The organiser is left out on both sides.

<!-- verified-output:D08-Q05:overkill-step-1 -->
| player_table_cost | staff_table_cost | view_cost |
| ---: | ---: | ---: |
| 1646531091.67 | 123821075.00 | 1770352166.67 |

1 row.
<!-- /verified-output -->

Step 2 counts how many clubs each source covers. All 32 have some income this year, so no club reaches `No income` in the yearly answer. One club has a missing return.

<!-- verified-output:D08-Q05:overkill-step-2 -->
| clubs | clubs_with_income | clubs_with_missing_return |
| ---: | ---: | ---: |
| 32 | 32 | 1 |

1 row.
<!-- /verified-output -->

Step 3 tests the rule where all its branches occur. It applies the same `case` to three single months at two clubs:

- Kanaryalar FC (307) has a `missing` return for August. Sponsorship of £1,307,638.89 is recorded for that month, but the rest is unknown. The status is `Income incomplete`.
- Owls FC (408) has a `nil` return for June. The club confirmed that it earned nothing, so the income is a real zero. The status is `No income`.
- The other four rows are `Measured`. A ratio above 100 means that pay was higher than income in that month.

<!-- verified-output:D08-Q05:overkill-step-3 -->
| club_id | period_id | return_status | employment_cost | external_income | payroll_pct_of_income | ratio_status |
| ---: | ---: | --- | ---: | ---: | ---: | --- |
| 307 | 202606 | submitted | 3609945.81 | 3601401.36 | 100.2 | Measured |
| 307 | 202607 | submitted | 3609945.81 | 3601055.77 | 100.2 | Measured |
| 307 | 202608 | missing | 3609945.88 | 1307638.89 | [NULL] | Income incomplete |
| 408 | 202606 | nil | 766762.52 | 0.00 | [NULL] | No income |
| 408 | 202607 | submitted | 766762.52 | 636764.69 | 120.4 | Measured |
| 408 | 202608 | submitted | 766762.46 | 1199291.28 | 63.9 | Measured |

6 rows.
<!-- /verified-output -->

The answer goes back to the payroll tables and builds one CTE for each source. The first four have one row per club, employer or owner of income. `ratio_input` joins them, still at one row per club. The last part only divides and labels. It writes the zero rule as a `when` line, where the Standard answer uses `nullif`.

**What it costs:** three more queries and five CTEs. The Standard answer is the one to maintain. The long version earns its place once. It shows that the view holds the same payroll as the tables, and that the rule handles all three cases.

### Verified results

Both answers return 32 rows and six columns in the same sequence, sorted by `payroll_pct_of_income` with the highest first and NULL last, then by `club_id`. Clubs with the same rounded ratio are in ID order, as the four at 66.0 show. The tables show the first ten, which are all `Measured`. Kanaryalar FC is in row 32.

Standard:

<!-- verified-output:D08-Q05:standard -->
| club_id | club_name | total_employment_cost | external_income | payroll_pct_of_income | ratio_status |
| ---: | --- | ---: | ---: | ---: | --- |
| 104 | Reds FC | 110488550.00 | 130000000.00 | 85.0 | Measured |
| 202 | Giallorossi FC | 71213175.00 | 95000000.00 | 75.0 | Measured |
| 304 | Partenopei FC | 28862700.00 | 39000000.00 | 74.0 | Measured |
| 204 | Villans FC | 48362100.00 | 66000000.00 | 73.3 | Measured |
| 206 | Red Devils FC | 83697958.34 | 125000000.00 | 67.0 | Measured |
| 103 | Rouge-et-Bleu FC | 125407500.00 | 190000000.00 | 66.0 | Measured |
| 105 | Nerazzurri FC | 98984525.00 | 150000000.00 | 66.0 | Measured |
| 201 | Schwarzgelben FC | 72578800.00 | 110000000.00 | 66.0 | Measured |
| 406 | Sang et Or FC | 17827300.00 | 27000000.00 | 66.0 | Measured |
| 102 | Merengues FC | 133277525.00 | 205000000.00 | 65.0 | Measured |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D08-Q05:overkill -->
| club_id | club_name | total_employment_cost | external_income | payroll_pct_of_income | ratio_status |
| ---: | --- | ---: | ---: | ---: | --- |
| 104 | Reds FC | 110488550.00 | 130000000.00 | 85.0 | Measured |
| 202 | Giallorossi FC | 71213175.00 | 95000000.00 | 75.0 | Measured |
| 304 | Partenopei FC | 28862700.00 | 39000000.00 | 74.0 | Measured |
| 204 | Villans FC | 48362100.00 | 66000000.00 | 73.3 | Measured |
| 206 | Red Devils FC | 83697958.34 | 125000000.00 | 67.0 | Measured |
| 103 | Rouge-et-Bleu FC | 125407500.00 | 190000000.00 | 66.0 | Measured |
| 105 | Nerazzurri FC | 98984525.00 | 150000000.00 | 66.0 | Measured |
| 201 | Schwarzgelben FC | 72578800.00 | 110000000.00 | 66.0 | Measured |
| 406 | Sang et Or FC | 17827300.00 | 27000000.00 | 66.0 | Measured |
| 102 | Merengues FC | 133277525.00 | 205000000.00 | 65.0 | Measured |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Merengues FC (102) has a ratio of 65.0%, so £65 of every £100 it earned went on pay. The remaining £35 has to cover everything else, from travel to the stadium.

The Chief Financial Officer can start with Reds FC (104), at 85.0%. Its wage bill was only the fifth largest in D08-Q04. Roten FC had the largest, and it is not in the first ten here. The largest wage bill and the heaviest one are different questions.

The ratio has limits. It leaves out the league's distributions, so a club may be more comfortable than it looks. One unusual payment can move it, as at Partenopei FC, third at 74.0%. For Kanaryalar FC the honest answer is "not known yet", and the next step is to ask for the August return.

### Could we simplify or skip this?

**You can skip the join to `gap` if** every club has sent every monthly return. `vl.club_return` shows whether that is true, because it records a status for each club and month. The check `returns_complete` confirms that no club month is left out of that table. It does not say that every return arrived.

**If you skipped it today,** Kanaryalar FC would get a firm 62.0, from 11 months of full income and 12 months of wages. It would be easy to miss, because the figure looks ordinary.

Keep `nullif` even in a good year. No constraint promises that a club has income. Standard divides by a sum that is NULL when a club has no income rows, so today `nullif` is a second guard.

If you divided by the 0.00 shown in the grid instead, one club would stop the whole report with a division error. Owls FC would do that in June.

### Try one more thing

Run the Standard answer for June 2026 only: change `between 202601 and 202612` to `between 202606 and 202606` in all three places. To verify it, find Owls FC. It should now show `No income` and `[NULL]`. Kanaryalar FC should be `Measured`, because its June return arrived.

Do not compare clubs on one month. Income is uneven through the year, and Day 14 looks at that movement.

**You can now** calculate a ratio across two sources, and explain the difference between a zero income and an unknown one.

## Reflection

Today, whenever two detailed sources met, I followed one order: add up each source, check the grain, then join. The habit I am keeping is to ask how many rows the other side has for each of mine. If the answer is "many" in both directions, I stop and add up first.

Before you close DBeaver, explain to someone, or write down, why the raw join in D08-Q03 repeats each player cost once for every staff row.

**Optional next action:** change `304` to another club in Steps 1 and 2 of D08-Q03, in every place it appears. The rows after the raw join should still be the two row counts multiplied together.

## Next: Day 09

Next I go back to the pitch and build the [group-stage standings](day-09.md) from the results. The same question returns in a new form: each match has two clubs, so one row has to become two. Nothing needs resetting before you start.
