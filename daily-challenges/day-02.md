# Day 02 · Filter club finances

The league's finance team has opened the annual figures that clubs file. Colleagues want short lists from them: who is above a line, who needs a call, who has left something blank. Today I build those lists with one clause, `where`, and I look closely at the clubs that only just make it or only just miss.

[SQL for today](day-02.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can filter amounts, combine conditions, keep a range, match a list of values and find missing figures. You can also say what happens to a club that sits exactly on the line.

## One-minute recap

On [Day 01](day-01.md) I read, chose, sorted and filtered one list. Five ideas from it come back today:

- `select` chooses columns, `from` names the view, and `where` keeps only the rows that pass a test.
- `order by` comes after `where`, and `desc` puts the largest first. I finish on a unique column, such as the club name, so ties cannot move.
- Text goes in single quotes and must match exactly, capitals included.
- The grain is what one row represents. I say it before I trust a count.
- An empty grid can be a real answer or a mistake, so I check which one it is.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read, so there is nothing to reset.

1. In DBeaver, open [day-02.sql](day-02.sql) and check that the editor uses your `victors_league` connection.
2. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select *
from vl.v_club_disclosure
order by club_name, financial_year;
```

Read the first few rows before you filter anything. You should see 63 rows: every club twice, once for 2024 and once for 2025, except Sang et Or FC. That club was founded in 2025, so it has only one row. The 2026 year is still open, so nobody has filed it yet.

Three facts about this view matter all day:

- **One row represents** one club in one financial year, not one club.
- **Amounts are in pounds.** Fifty million is written `50000000`, with no pound sign and no commas. DBeaver may show commas in the grid, but you do not type them.
- **A blank amount means "not disclosed".** SQL calls a missing value **NULL**. DBeaver shows it as `[NULL]`. D02-Q05 is about those rows.

As before, **Standard** is the answer I would keep at work, and **Overkill** reaches the same answer with extra checks. You can finish the day with Standard alone.

| Exercise | Jump to an answer |
| --- | --- |
| [D02-Q01 · Find clubs with revenue above £50 million](#d02-q01--find-clubs-with-revenue-above-50-million) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D02-Q02 · Find high-cost clubs that need a follow-up](#d02-q02--find-high-cost-clubs-that-need-a-follow-up) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D02-Q03 · Find clubs inside a revenue band](#d02-q03--find-clubs-inside-a-revenue-band) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D02-Q04 · Shortlist clubs from selected countries](#d02-q04--shortlist-clubs-from-selected-countries) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D02-Q05 · List incomplete annual disclosures](#d02-q05--list-incomplete-annual-disclosures) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D02-Q01 · Find clubs with revenue above £50 million

### Purpose

**Level:** Beginner · **You need:** `where` and `order by` from Day 01

> "Which clubs disclosed revenue of more than £50 million for the 2025 financial year? Largest first, please. A club on exactly £50 million is not on this list." — Head of Club Finance

The measure is disclosed revenue in pounds, as each club filed it for 2025. An analyst uses a cut like this to decide which clubs a rule or an invitation applies to.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_disclosure`.
- **One row represents** one club in the 2025 financial year.
- **Columns to expect:** `club_name`, `country_name`, `disclosed_revenue`.

### Your turn

Return the name, country and disclosed revenue of each club above £50 million in 2025, largest revenue first. Use the club name to settle ties.

<details>
<summary>Hint 1</summary>

The view holds two financial years. Which column tells them apart, and which year does the request name?

</details>

<details>
<summary>Hint 2</summary>

Write one condition after `where`, then `and`, then the second condition. For "more than", use `>`. The request says that a club on the line is out.

</details>

**Check yourself:** no club name should appear twice. Read the smallest revenue in your grid and count its digits. It should be above fifty million, even if only just.

### Standard solution

```sql
select
    club_name,
    country_name,
    disclosed_revenue
from vl.v_club_disclosure
where financial_year = 2025
    and disclosed_revenue > 50000000
order by disclosed_revenue desc, club_name;
```

- `financial_year = 2025` keeps one year. The year is a number here, so it has no quotes.
- `and` means both conditions must be true for a row to stay.
- `disclosed_revenue > 50000000` is a **strict comparison**: it keeps amounts above the line and drops an amount exactly on it. To include the line, you would write `>=`.
- `desc` puts the largest revenue first. `club_name` settles any tie.

A club with no disclosed revenue is not in the list either. PostgreSQL cannot say whether a missing number is above the line, so the row does not pass.

**A common mistake:** leaving out the year. The query still runs, and a club above the line in both years appears twice. It is easy to miss because every amount shown is correct. To catch it, count the clubs in each year separately, as Step 1 below does. Your row count should match `above_line` for 2025, which is 16. Without the year you get 31 rows, the two years added together.

### Overkill solution

```sql
-- Step 1: which years are here, and where does each club fall?
select
    disclosure.financial_year,
    count(*) as clubs,
    count(*) filter (where disclosure.disclosed_revenue > 50000000) as above_line,
    count(*) filter (where disclosure.disclosed_revenue <= 50000000) as on_or_below_line,
    count(*) filter (where disclosure.disclosed_revenue is null) as not_disclosed
from vl.v_club_disclosure as disclosure
group by disclosure.financial_year
order by disclosure.financial_year;

-- Step 2: which clubs are within one pound of the line?
select
    disclosure.club_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.disclosed_revenue >= 49999999
    and disclosure.disclosed_revenue <= 50000001
order by disclosure.disclosed_revenue, disclosure.club_name;

-- Answer: the same clubs, with every column qualified
select
    disclosure.club_name,
    disclosure.country_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (disclosure.disclosed_revenue > 50000000)
order by disclosure.disclosed_revenue desc, disclosure.club_name;
```

Step 1 puts every club-year in one of three places: above the line, on or below it, or not disclosed. `group by` gives one row for each year, as it did for each country in D01-Q04. `filter (where …)` makes a count include only the rows that pass its own test. Day 03 teaches counting and grouping, so just read the result for now.

<!-- verified-output:D02-Q01:overkill-step-1 -->
| financial_year | clubs | above_line | on_or_below_line | not_disclosed |
| ---: | ---: | ---: | ---: | ---: |
| 2024 | 31 | 15 | 16 | 0 |
| 2025 | 32 | 16 | 15 | 1 |

2 rows.
<!-- /verified-output -->

Read the 2025 row. The last three numbers, 16, 15 and 1, add up to the 32 clubs, and `above_line` matches the 16 rows in the answer. The 2024 row has 31 clubs, because Sang et Or FC did not exist yet.

Step 2 looks within one pound of the line. Here `>=` means "at least" and `<=` means "at most". Two clubs are there, one penny apart: Dragões FC on exactly £50,000,000.00 and Villans FC on £50,000,000.01.

<!-- verified-output:D02-Q01:overkill-step-2 -->
| club_name | disclosed_revenue |
| --- | ---: |
| Dragões FC | 50000000.00 |
| Villans FC | 50000000.01 |

2 rows.
<!-- /verified-output -->

The answer then qualifies each column and puts each condition in parentheses, which are round brackets. They change nothing here, but they will matter in D02-Q02.

**What it costs:** two more queries, and a counting clause you have not studied yet. The look at the line is quick, and it earns its place whenever money or access depends on which side a club falls.

### Verified results

Both answers return the same 16 rows in the same sequence, sorted by `disclosed_revenue` from largest to smallest, then by `club_name`. The previews show the first ten. Villans FC is row 16, so scroll to the end of your own grid to see it.

Standard:

<!-- verified-output:D02-Q01:standard -->
| club_name | country_name | disclosed_revenue |
| --- | --- | ---: |
| Roten FC | Germany | 177075044.63 |
| Merengues FC | Spain | 165245496.35 |
| Rouge-et-Bleu FC | France | 157355270.06 |
| Citizens FC | England | 152932949.75 |
| Nerazzurri FC | Italy | 123675880.04 |
| Gunners FC | England | 121477400.82 |
| Blaugrana FC | Spain | 103811466.90 |
| Red Devils FC | England | 102573558.90 |
| Reds FC | England | 102336052.36 |
| Schwarzgelben FC | Germany | 85811332.17 |

First 10 of 16 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D02-Q01:overkill -->
| club_name | country_name | disclosed_revenue |
| --- | --- | ---: |
| Roten FC | Germany | 177075044.63 |
| Merengues FC | Spain | 165245496.35 |
| Rouge-et-Bleu FC | France | 157355270.06 |
| Citizens FC | England | 152932949.75 |
| Nerazzurri FC | Italy | 123675880.04 |
| Gunners FC | England | 121477400.82 |
| Blaugrana FC | Spain | 103811466.90 |
| Red Devils FC | England | 102573558.90 |
| Reds FC | England | 102336052.36 |
| Schwarzgelben FC | Germany | 85811332.17 |

First 10 of 16 rows.
<!-- /verified-output -->

### What it means

Roten FC leads the list with £177,075,044.63, far above the line. The edge needs more care. In Step 2, Villans FC is in by a penny, and Dragões FC, on exactly £50,000,000.00, is out by the same penny.

In business terms those two revenues are the same. Before the finance head applies a rule to this list, I would point out that pair. Does the rule really say "more than", or does it mean "at least"?

These are figures the clubs disclosed. Some are unaudited, as D02-Q02 will show, and revenue is not profit or cash.

### Could we simplify or skip this?

**You can skip any protection against repeated clubs, such as `distinct`, if** a club can have only one row for each year. `distinct` is a word that removes repeated rows. The primary key of `vl.club_annual_disclosure` proves it is not needed: it covers `club_id` and `financial_year` together. A **primary key** is the column, or set of columns, that identifies one row and can never repeat.

**If that were not true,** a club that filed twice would appear twice, and nobody would get an error. The key protects you only while the year filter is there. Keep the Step 1 count if someone else will reuse the query for another year.

### Try one more thing

Change `>` to `>=`. To verify it, compare the row counts: you should have 17 rows instead of 16. The new last row is Dragões FC, the club that Step 2 found exactly on the line.

**You can now** filter by year and amount, and say exactly what happens to a club on the line.

## D02-Q02 · Find high-cost clubs that need a follow-up

### Purpose

**Level:** Beginner · **You need:** `and` with a strict comparison, from D02-Q01

> "For 2025, show me the clubs with operating expenses above £30 million that are either unaudited or spent more than their revenue. Highest costs first. I'll ask each one for an explanation." — Financial Monitoring Manager

The measure is disclosed operating expenses in pounds for the 2025 financial year. An analyst uses two or three plain conditions like these to turn a long register into a short call list.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_disclosure`.
- **One row represents** one club in the 2025 financial year that needs a follow-up.
- **Columns to expect:** `club_name`, `disclosed_revenue`, `disclosed_operating_expenses`, `audit_status`.

### Your turn

Return the clubs that pass the cost test and at least one of the two follow-up reasons, highest operating expenses first. Use the club name to settle ties.

<details>
<summary>Hint 1</summary>

Say the request aloud and listen for the word "either". Which conditions must always be true, and which two are alternatives?

</details>

<details>
<summary>Hint 2</summary>

Join the two alternatives with `or` and put that pair inside parentheses. You can compare one column with another, just as you compare a column with a number.

</details>

**Check yourself:** take any row and name its reason. It should say `unaudited`, or its expenses should be higher than its revenue. Every row should also be above £30 million in costs.

### Standard solution

```sql
select
    club_name,
    disclosed_revenue,
    disclosed_operating_expenses,
    audit_status
from vl.v_club_disclosure
where financial_year = 2025
    and disclosed_operating_expenses > 30000000
    and (
        audit_status = 'unaudited'
        or disclosed_operating_expenses > disclosed_revenue
    )
order by disclosed_operating_expenses desc, club_name;
```

- The first two conditions always apply: the year is 2025 and the costs are above £30 million.
- `or` means at least one of its two conditions must be true.
- The parentheses make the two reasons a single test. A club must pass the year, the cost limit and that test.
- `disclosed_operating_expenses > disclosed_revenue` compares two columns in the same row.

I show revenue and audit status so that the manager can see why each club is listed.

**A common mistake:** leaving out the parentheses. PostgreSQL handles `and` before `or`, much as arithmetic handles multiplication before addition. The query then keeps any row where costs are above revenue, whatever its year or size. You get 18 rows instead of 7. It is easy to miss because there is no error and the extra rows look like real clubs. To catch it, work out the expected count from Step 1 below: `unaudited` plus `costs_above_revenue`, minus `both_reasons`. If your grid has more rows, the `or` has escaped.

### Overkill solution

```sql
-- Step 1: among the high-cost clubs, how many meet each reason?
select
    count(*) as high_cost_clubs,
    count(*) filter (
        where disclosure.audit_status = 'unaudited'
    ) as unaudited,
    count(*) filter (
        where disclosure.disclosed_operating_expenses > disclosure.disclosed_revenue
    ) as costs_above_revenue,
    count(*) filter (
        where disclosure.audit_status = 'unaudited'
            and disclosure.disclosed_operating_expenses > disclosure.disclosed_revenue
    ) as both_reasons
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.disclosed_operating_expenses > 30000000;

-- Step 2: does any club sit exactly on the £30 million limit?
select
    disclosure.club_name,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.disclosed_operating_expenses = 30000000
order by disclosure.club_name;

-- Answer: the same follow-up list, with each condition in its own parentheses
select
    disclosure.club_name,
    disclosure.disclosed_revenue,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (disclosure.disclosed_operating_expenses > 30000000)
    and (
        (disclosure.audit_status = 'unaudited')
        or (disclosure.disclosed_operating_expenses > disclosure.disclosed_revenue)
    )
order by disclosure.disclosed_operating_expenses desc, disclosure.club_name;
```

Step 1 keeps the high-cost clubs and counts each reason on its own. A club with both reasons would be counted in both columns, so `both_reasons` lets me take the repeat away.

<!-- verified-output:D02-Q02:overkill-step-1 -->
| high_cost_clubs | unaudited | costs_above_revenue | both_reasons |
| ---: | ---: | ---: | ---: |
| 20 | 4 | 3 | 0 |

1 row.
<!-- /verified-output -->

Add `unaudited` and `costs_above_revenue`, then subtract `both_reasons`: 4 + 3 − 0 = 7. That matches the 7 rows in the answer. The other 13 high-cost clubs do not meet either reason.

Step 2 looks for a club exactly on the limit. There is one: Trots van Zuid FC, unaudited, with costs of exactly £30,000,000.00. It has a follow-up reason, but "above £30 million" leaves it out.

<!-- verified-output:D02-Q02:overkill-step-2 -->
| club_name | disclosed_operating_expenses | audit_status |
| --- | ---: | --- |
| Trots van Zuid FC | 30000000.00 | unaudited |

1 row.
<!-- /verified-output -->

The answer gives every condition its own parentheses. Only the outer pair around `or` changes the meaning. The others are there for the reader.

**What it costs:** two more queries and more brackets to match. I would keep the pair around `or` every time and drop the rest in daily work.

### Verified results

Both answers return the same seven rows in the same sequence, sorted by `disclosed_operating_expenses` from largest to smallest, then by `club_name`.

Standard:

<!-- verified-output:D02-Q02:standard -->
| club_name | disclosed_revenue | disclosed_operating_expenses | audit_status |
| --- | ---: | ---: | --- |
| Reds FC | 102336052.36 | 110239583.85 | audited |
| Blaugrana FC | 103811466.90 | 95759044.62 | unaudited |
| Giallorossi FC | 68952366.87 | 70722176.45 | audited |
| Leões FC | 67494697.29 | 61003558.04 | unaudited |
| Schwaben FC | 53583543.89 | 47363037.05 | unaudited |
| Roten Bullen FC | 44807732.17 | 40610928.92 | unaudited |
| Dogues FC | 30000000.00 | 32359429.47 | audited |

7 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D02-Q02:overkill -->
| club_name | disclosed_revenue | disclosed_operating_expenses | audit_status |
| --- | ---: | ---: | --- |
| Reds FC | 102336052.36 | 110239583.85 | audited |
| Blaugrana FC | 103811466.90 | 95759044.62 | unaudited |
| Giallorossi FC | 68952366.87 | 70722176.45 | audited |
| Leões FC | 67494697.29 | 61003558.04 | unaudited |
| Schwaben FC | 53583543.89 | 47363037.05 | unaudited |
| Roten Bullen FC | 44807732.17 | 40610928.92 | unaudited |
| Dogues FC | 30000000.00 | 32359429.47 | audited |

7 rows.
<!-- /verified-output -->

### What it means

Reds FC is the first row, and it is marked `audited`. It can only be here for the other reason: it disclosed costs of £110,239,583.85 against revenue of £102,336,052.36. The manager can ask how the club covered that gap of about £7.9 million.

Giallorossi FC and Dogues FC are here for the same reason. The other four clubs are unaudited, so the question for them is when the audit will finish.

The list is a reason to ask, not a finding of a problem. It also has a blind spot: a club that did not disclose its costs cannot pass the £30 million test. D02-Q05 finds those clubs.

### Could we simplify or skip this?

**You can skip checking the spelling of the audit status if** the database accepts only a fixed set of words. The check constraint `club_annual_disclosure_audit_ok` proves it: the status must be `audited`, `unaudited` or `not_filed`. A **check constraint** is a rule that tests each row before PostgreSQL stores it.

**If that were not true,** a row marked "Unaudited" or "not audited" could drop off the call list and nobody would notice. The rule protects the stored word, not the one you type in the query. Glance at the `audit_status` column when a list looks short.

### Try one more thing

Change `or` to `and` to find clubs with both reasons. To verify it, compare your row count with `both_reasons` in Step 1. That count is zero, so an empty grid is the right answer.

**You can now** combine conditions with `and` and `or`, and use parentheses to say which belong together.

## D02-Q03 · Find clubs inside a revenue band

### Purpose

**Level:** Beginner · **You need:** strict comparisons and parentheses, from D02-Q01 and D02-Q02

> "I'm building a group of mid-sized clubs to compare with each other. Please list the clubs with 2025 revenue from £30 million to £50 million, including both ends, smallest first." — Benchmarking Lead

The measure is disclosed revenue in pounds for the 2025 financial year. An analyst uses a band like this so that clubs are compared with others of a similar size.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_disclosure`.
- **One row represents** one club in the 2025 financial year, inside the band.
- **Columns to expect:** `club_name`, `country_name`, `disclosed_revenue`.

### Your turn

Return each club with 2025 revenue from £30 million to £50 million inclusive, smallest revenue first. Use the club name to settle ties.

<details>
<summary>Hint 1</summary>

The request says "including both ends". What should happen to a club on exactly £30 million, and to one on exactly £50 million?

</details>

<details>
<summary>Hint 2</summary>

Use `between`, then the lower amount, then `and`, then the higher amount. Keep the year condition as well.

</details>

**Check yourself:** look at the first and last rows. The league has a club on each end of this band, so those two amounts should be round numbers.

### Standard solution

```sql
select
    club_name,
    country_name,
    disclosed_revenue
from vl.v_club_disclosure
where financial_year = 2025
    and disclosed_revenue between 30000000 and 50000000
order by disclosed_revenue, club_name;
```

- `between 30000000 and 50000000` keeps the lower end, the higher end and everything in the middle.
- The two `and` words do different jobs. The first joins two conditions, and the second belongs to `between`.
- `order by disclosed_revenue` runs from smallest to largest, because ascending is the default.

If two `and` words so close together are hard to read, put parentheses around the whole `between` condition. The result stays the same.

**A common mistake:** writing `>` and `<` instead. "Between" often means "strictly inside" in conversation, so the query looks reasonable. It drops both clubs on the ends, and returns five rows instead of seven. It is easy to miss because all the remaining rows are right. To catch it, list the clubs beside each end, as Step 1 below does, and look for them in your grid.

Order matters too. `between 50000000 and 30000000` returns no rows and no error, because no amount is at least 50 million and at most 30 million.

### Overkill solution

```sql
-- Step 1: which clubs are within one pound of either end?
select
    disclosure.club_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and (
        (disclosure.disclosed_revenue >= 29999999 and disclosure.disclosed_revenue <= 30000001)
        or (disclosure.disclosed_revenue >= 49999999 and disclosure.disclosed_revenue <= 50000001)
    )
order by disclosure.disclosed_revenue, disclosure.club_name;

-- Step 2: does every club fall in exactly one place?
select
    count(*) as clubs,
    count(*) filter (where disclosure.disclosed_revenue < 30000000) as below_band,
    count(*) filter (where disclosure.disclosed_revenue between 30000000 and 50000000) as inside_band,
    count(*) filter (where disclosure.disclosed_revenue > 50000000) as above_band,
    count(*) filter (where disclosure.disclosed_revenue is null) as not_disclosed
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025;

-- Answer: the same band, with both ends written out
select
    disclosure.club_name,
    disclosure.country_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (
        disclosure.disclosed_revenue >= 30000000
        and disclosure.disclosed_revenue <= 50000000
    )
order by disclosure.disclosed_revenue, disclosure.club_name;
```

Step 1 looks within one pound of each end. Read its parentheses from the inside out: near the lower end, or near the higher end, and in 2025 either way. Four clubs are there:

| Club | Disclosed revenue | In the band? |
| --- | ---: | --- |
| Partenopei FC | £29,999,999.99 | No, a penny below |
| Dogues FC | £30,000,000.00 | Yes, on the lower end |
| Dragões FC | £50,000,000.00 | Yes, on the higher end |
| Villans FC | £50,000,000.01 | No, a penny above |

<!-- verified-output:D02-Q03:overkill-step-1 -->
| club_name | disclosed_revenue |
| --- | ---: |
| Partenopei FC | 29999999.99 |
| Dogues FC | 30000000.00 |
| Dragões FC | 50000000.00 |
| Villans FC | 50000000.01 |

4 rows.
<!-- /verified-output -->

Step 2 checks that every club falls in exactly one place.

<!-- verified-output:D02-Q03:overkill-step-2 -->
| clubs | below_band | inside_band | above_band | not_disclosed |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 8 | 7 | 16 | 1 |

1 row.
<!-- /verified-output -->

The last four counts, 8, 7, 16 and 1, add up to the 32 clubs. `inside_band` matches the 7 rows in the answer.

The answer spells out what `between` does: at least the lower end and at most the higher end. The parentheses hold the pair together as one band.

**What it costs:** two more queries, and a longer condition that names the column twice. I would write `between` for daily work and check the ends once.

### Verified results

Both answers return the same seven rows in the same sequence, sorted by `disclosed_revenue` from smallest to largest, then by `club_name`.

Standard:

<!-- verified-output:D02-Q03:standard -->
| club_name | country_name | disclosed_revenue |
| --- | --- | ---: |
| Dogues FC | France | 30000000.00 |
| Hirnyky FC | Ukraine | 32405714.76 |
| Submarino FC | Spain | 38833262.70 |
| Trots van Zuid FC | Netherlands | 40908716.96 |
| Roten Bullen FC | Germany | 44807732.17 |
| Blauw-Zwart FC | Belgium | 49052772.30 |
| Dragões FC | Portugal | 50000000.00 |

7 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D02-Q03:overkill -->
| club_name | country_name | disclosed_revenue |
| --- | --- | ---: |
| Dogues FC | France | 30000000.00 |
| Hirnyky FC | Ukraine | 32405714.76 |
| Submarino FC | Spain | 38833262.70 |
| Trots van Zuid FC | Netherlands | 40908716.96 |
| Roten Bullen FC | Germany | 44807732.17 |
| Blauw-Zwart FC | Belgium | 49052772.30 |
| Dragões FC | Portugal | 50000000.00 |

7 rows.
<!-- /verified-output -->

### What it means

Dragões FC is the last row, on exactly £50,000,000.00. It belongs to this group, although it missed the "more than £50 million" list in D02-Q01. The two requests fit together: a club on exactly £50 million is in this one and not in the other. The benchmarking lead can use both lists without counting any club twice.

The band is still wide. Dragões FC has two-thirds more revenue than Dogues FC, the first row, on £30,000,000.00. The band also says nothing about costs, squads or prospects.

### Could we simplify or skip this?

**You can skip any allowance for rounding if** amounts are stored exactly, to the penny. The column type proves it: `disclosed_revenue` is `numeric(14,2)`, which keeps two decimal places exactly. So £29,999,999.99 and £30,000,000.00 are different values, and `between` treats them that way.

**If that were not true,** a club just outside the band could move in without warning. That would happen if someone loaded the figures in rounded millions. Look at the values near each end whenever the figures come from a spreadsheet or another system.

### Try one more thing

Write `not between` in place of `between` to see the clubs outside the band. To verify it, compare your row count with `below_band` plus `above_band` in Step 2: 8 + 16 = 24. The one club with no disclosed revenue is in neither list.

**You can now** keep a range of amounts, and explain which ends are included.

## D02-Q04 · Shortlist clubs from selected countries

### Purpose

**Level:** Beginner · **You need:** exact text matches from Day 01, and `and` with `or` from D02-Q02

> "I'm planning partner meetings in Germany, Italy and Spain. Which clubs there had 2025 revenue above £50 million? Group them by country, with the largest first." — Partnerships Manager

The measure is disclosed revenue in pounds for the 2025 financial year, for clubs in three countries. An analyst combines a list of places with an amount to turn a wide question into a travel plan.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_disclosure`.
- **One row represents** one club in the 2025 financial year, from one of the three countries.
- **Columns to expect:** `country_name`, `club_name`, `disclosed_revenue`.

### Your turn

Return the country, club and disclosed revenue of each club that meets the request. Sort by country, then by revenue from largest to smallest, then by club name.

<details>
<summary>Hint 1</summary>

How many separate tests does the request contain? One is about the year, one is about the place and one is about the amount.

</details>

<details>
<summary>Hint 2</summary>

Use `in` followed by a list in parentheses. Give each country its own single quotes, and put commas between them.

</details>

**Check yourself:** you should see all three countries and no others. Each of them also has at least one club at or below the line, so some clubs should be missing.

### Standard solution

```sql
select
    country_name,
    club_name,
    disclosed_revenue
from vl.v_club_disclosure
where financial_year = 2025
    and country_name in ('Germany', 'Italy', 'Spain')
    and disclosed_revenue > 50000000
order by country_name, disclosed_revenue desc, club_name;
```

- `in ('Germany', 'Italy', 'Spain')` keeps a row when its country matches any value in the list. It is a shorter way to write three conditions joined by `or`.
- The list counts as one condition, so `and` joins it safely to the year and the amount. The £50 million line applies to all three countries.
- `order by country_name, disclosed_revenue desc, club_name` sorts by country first. `desc` applies only to the column just before it.

**A common mistake:** misspelling one country, for example `'Itally'`. The query runs, and the other two countries still appear, so the list looks finished. With `'Itally'` you get six rows instead of eight. It is easy to miss because nothing tells you that a value matched no rows. To catch it, count the clubs for each country before you apply the amount, as Step 1 below does. Three countries in the list should give three rows.

### Overkill solution

```sql
-- Step 1: does each country match, and how many of its clubs pass?
select
    disclosure.country_name,
    count(*) as clubs,
    count(*) filter (where disclosure.disclosed_revenue > 50000000) as above_line
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and disclosure.country_name in ('Germany', 'Italy', 'Spain')
group by disclosure.country_name
order by disclosure.country_name;

-- Answer: the same shortlist, with the country list written out in parentheses
select
    disclosure.country_name,
    disclosure.club_name,
    disclosure.disclosed_revenue
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (
        disclosure.country_name = 'Germany'
        or disclosure.country_name = 'Italy'
        or disclosure.country_name = 'Spain'
    )
    and (disclosure.disclosed_revenue > 50000000)
order by disclosure.country_name, disclosure.disclosed_revenue desc, disclosure.club_name;
```

Step 1 returns one row for each country that matched. `clubs` counts every club there in 2025, and `above_line` counts those over £50 million.

<!-- verified-output:D02-Q04:overkill-step-1 -->
| country_name | clubs | above_line |
| --- | ---: | ---: |
| Germany | 4 | 3 |
| Italy | 3 | 2 |
| Spain | 4 | 3 |

3 rows.
<!-- /verified-output -->

Look for three rows first: every country matched. Then add up `above_line`: 3 + 2 + 3 = 8, which matches the 8 rows in the answer.

This check also separates two cases that look the same in the answer: a country with no clubs above the line, and a country I spelt wrongly. The first would show a zero here, and the second would have no row.

The answer writes the list the long way, with `or`. It needs the parentheses for the same reason as D02-Q02. Without them, the year would apply only to Germany and the amount only to Spain.

**What it costs:** one more query, and a condition that grows by a line for each country. The long form shows what `in` means. I would not keep it for a real list.

### Verified results

Both answers return the same eight rows in the same sequence, sorted by `country_name`, then by `disclosed_revenue` from largest to smallest, then by `club_name`.

Standard:

<!-- verified-output:D02-Q04:standard -->
| country_name | club_name | disclosed_revenue |
| --- | --- | ---: |
| Germany | Roten FC | 177075044.63 |
| Germany | Schwarzgelben FC | 85811332.17 |
| Germany | Schwaben FC | 53583543.89 |
| Italy | Nerazzurri FC | 123675880.04 |
| Italy | Giallorossi FC | 68952366.87 |
| Spain | Merengues FC | 165245496.35 |
| Spain | Blaugrana FC | 103811466.90 |
| Spain | Verdiblancos FC | 57595419.98 |

8 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D02-Q04:overkill -->
| country_name | club_name | disclosed_revenue |
| --- | --- | ---: |
| Germany | Roten FC | 177075044.63 |
| Germany | Schwarzgelben FC | 85811332.17 |
| Germany | Schwaben FC | 53583543.89 |
| Italy | Nerazzurri FC | 123675880.04 |
| Italy | Giallorossi FC | 68952366.87 |
| Spain | Merengues FC | 165245496.35 |
| Spain | Blaugrana FC | 103811466.90 |
| Spain | Verdiblancos FC | 57595419.98 |

8 rows.
<!-- /verified-output -->

### What it means

Each row is one possible meeting, and each country is one possible trip: three clubs in Germany, two in Italy and three in Spain. The first club under each country has the highest disclosed revenue there. The manager can start with Roten FC (£177,075,044.63), Nerazzurri FC (£123,675,880.04) and Merengues FC (£165,245,496.35).

Revenue shows size, not interest. The list cannot say whether a club wants a new partner or already has one in the same line of business.

### Could we simplify or skip this?

**You can skip the count for each country if** you reuse a country list that has already been checked against this database. The unique constraint `country_country_name_uq` stores each country name only once. A value that matched before will match again, as long as the stored names stay the same.

**If that were not true,** one renamed country would drop out of the shortlist and the grid would still look tidy. Run Step 1 again whenever someone edits the list by hand.

### Try one more thing

Write `not in` in place of `in` to see the clubs above the line in every other country. To verify it, add this row count to the first one. The total should match D02-Q01: 8 + 8 = 16.

**You can now** match a list of values with `in`, and combine it with other conditions without losing one.

## D02-Q05 · List incomplete annual disclosures

### Purpose

**Level:** Beginner · **You need:** `or` inside parentheses, from D02-Q02

> "Which clubs still owe us a revenue or operating expenses figure for 2025? I'll write to them this week, so please don't include a club that told us its figure was zero." — Club Licensing Manager

The measure is a missing amount: disclosed revenue, disclosed operating expenses, or both, for the 2025 financial year. An analyst checks for gaps like these before anyone adds up or compares the figures.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_disclosure`.
- **One row represents** one club whose 2025 disclosure is missing at least one amount.
- **Columns to expect:** `club_name`, `disclosed_revenue`, `disclosed_operating_expenses`, `audit_status`.

### Your turn

Return each club with a missing revenue or operating expenses figure for 2025, sorted by club name.

<details>
<summary>Hint 1</summary>

What does the grid show when a club has not given a figure? Is that the same as showing `0.00`?

</details>

<details>
<summary>Hint 2</summary>

Test for a missing value with `is null`. You need the test twice, once for each amount, joined by `or` inside parentheses.

</details>

**Check yourself:** every row should show `[NULL]` in at least one amount column. No row should be there only because it shows `0.00`.

### Standard solution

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

- `is null` is true when no value is stored. It is the test for "we do not know".
- `or` keeps a club that is missing either amount, or both.
- The parentheses keep the year condition in force for both tests.

NULL and zero are different answers. Zero means the club told us it had no revenue. NULL means the club has not told us, and the real figure could be anything.

**A common mistake:** writing `= null`. PostgreSQL accepts it and returns no rows, because a comparison with an unknown value is never true. It is easy to miss because an empty follow-up list looks like good news. To catch it, count the missing figures another way, as Step 1 below does. There, `revenue_missing` is 1 and `costs_missing` is 2, so an empty list cannot be right.

### Overkill solution

```sql
-- Step 1: how many figures are present, and how many are missing?
select
    count(*) as clubs,
    count(disclosure.disclosed_revenue) as revenue_present,
    count(*) - count(disclosure.disclosed_revenue) as revenue_missing,
    count(disclosure.disclosed_operating_expenses) as costs_present,
    count(*) - count(disclosure.disclosed_operating_expenses) as costs_missing
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025;

-- Step 2: which clubs reported a true zero?
select
    disclosure.club_name,
    disclosure.disclosed_revenue,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where disclosure.financial_year = 2025
    and (
        disclosure.disclosed_revenue = 0
        or disclosure.disclosed_operating_expenses = 0
    )
order by disclosure.club_name;

-- Answer: the same follow-up list, with every column qualified
select
    disclosure.club_name,
    disclosure.disclosed_revenue,
    disclosure.disclosed_operating_expenses,
    disclosure.audit_status
from vl.v_club_disclosure as disclosure
where (disclosure.financial_year = 2025)
    and (
        (disclosure.disclosed_revenue is null)
        or (disclosure.disclosed_operating_expenses is null)
    )
order by disclosure.club_name;
```

Step 1 uses the two counts from D01-Q02: `count(*)` counts every row, while `count(column)` counts only the rows where a value is present. The difference is the number missing. It reaches that number without using `is null`.

<!-- verified-output:D02-Q05:overkill-step-1 -->
| clubs | revenue_present | revenue_missing | costs_present | costs_missing |
| ---: | ---: | ---: | ---: | ---: |
| 32 | 31 | 1 | 30 | 2 |

1 row.
<!-- /verified-output -->

`clubs` is 32, so every club has a row for 2025. Do not add the two missing counts together to check the answer: 1 + 2 = 3, but the list has two rows. Kanaryalar FC is missing both amounts, so it is counted in each.

Step 2 finds the clubs that reported a true zero. There is one: Sang et Or FC, with revenue of £0.00. The club was founded in 2025 and reported no revenue for its first year.

<!-- verified-output:D02-Q05:overkill-step-2 -->
| club_name | disclosed_revenue | disclosed_operating_expenses | audit_status |
| --- | ---: | ---: | --- |
| Sang et Or FC | 0.00 | 845300.00 | unaudited |

1 row.
<!-- /verified-output -->

That club must not appear in the follow-up list. It has already answered the question.

**What it costs:** two more queries. They are worth running before you write to anyone, because chasing a club that has already replied wastes its time and yours.

### Verified results

Both answers return the same two rows in the same sequence, sorted by `club_name` from A to Z.

Standard:

<!-- verified-output:D02-Q05:standard -->
| club_name | disclosed_revenue | disclosed_operating_expenses | audit_status |
| --- | ---: | --- | --- |
| Kanaryalar FC | [NULL] | [NULL] | not_filed |
| Red Devils FC | 102573558.90 | [NULL] | unaudited |

2 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D02-Q05:overkill -->
| club_name | disclosed_revenue | disclosed_operating_expenses | audit_status |
| --- | ---: | --- | --- |
| Kanaryalar FC | [NULL] | [NULL] | not_filed |
| Red Devils FC | 102573558.90 | [NULL] | unaudited |

2 rows.
<!-- /verified-output -->

### What it means

The two clubs need different letters. Kanaryalar FC is marked `not_filed` and owes both figures. Red Devils FC disclosed revenue of £102,573,558.90 but not its operating expenses, so it owes one.

This also explains a gap in the earlier lists. Red Devils FC is unaudited, but it could not appear in D02-Q02, because an unknown cost never passes a test for "above £30 million". When I send that list, I should send this one with it.

The query finds blank figures. It does not judge whether the figures that are present are right.

### Could we simplify or skip this?

**You can skip the separate look at zeros if** everyone agrees that zero always means "none" and a blank always means "not disclosed". The database records that agreement in the comment on `disclosed_revenue` in `vl.club_annual_disclosure`, and the data dictionary repeats it. A comment is a promise between people. PostgreSQL does not enforce it.

**If that were not true,** and someone typed zero for "not known yet", a club that owes a figure would vanish from the list. Any total would look complete when it was not. Keep the look at zeros whenever the figures come from a source you do not control.

You might also hope to filter on `audit_status = 'not_filed'` and skip both tests. That is not safe here, because it finds only Kanaryalar FC. Red Devils FC filed, and still left a figure out.

### Try one more thing

Change the year to 2024 in the answer and in Step 1. To verify it, look at the two missing counts. Both are zero for 2024, so an empty list is the right answer. Then look at `clubs`: it is 31, one short of 32, because Sang et Or FC did not exist in 2024. `is null` finds a blank in a row, but it cannot find a row that is not there.

**You can now** list missing figures, and explain why a missing figure is not a zero.

## Reflection

Today I used one clause in five ways: a comparison, `and` with `or`, `between`, `in` and `is null`. The habit I am keeping is to look at the edge. Before I trust a filter, I ask who sits exactly on the line and whose figure is missing.

Before you close DBeaver, explain to someone, or write down, why Kanaryalar FC appears in only one of today's five lists.

**Optional next action:** list the clubs from England with 2025 revenue inside the £30 million to £50 million band. Decide whether the result is a real answer or a mistake, and say how you know.

## Next: Day 03

Next I move from money to [stadiums and attendance](day-03.md): how many venues we have, which is the largest, and how many people came to the group-stage matches. You have already read a few counts in today's checks. Day 03 shows you how to write them. Nothing needs resetting before you start.
