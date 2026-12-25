# Day 01 · Meet the clubs

You have just joined the team that runs the Victors League. Thirty-two clubs have entered the 2026 season, and colleagues are already asking who they are, where they play and how to reach them. Today I answer those questions from one list, the club directory, and I check each answer before I pass it on.

[SQL for today](day-01.sql) · [Installation guide](../documentation/installation_guide.md) · [How to run the exercises](../documentation/execution_guide.md) · [Data dictionary](../DATA_DICTIONARY.md)

## Objective

By the end of today you can read a list from a database, choose its columns, sort it, filter it and keep the first few rows. You can also say how you know the list is complete.

## One-minute recap

This is the first lesson, so there is nothing to look back on. Five words are enough to start:

- A **table** stores rows and columns, like one sheet in a workbook.
- A **view** is a saved query that you read like a table. Today's view, `vl.v_club_directory`, combines clubs, countries and stadiums.
- A **schema** is a named folder for tables and views. Ours is called `vl`, so I write `vl.` in front of every name.
- A **query** is a question written in SQL. It ends with a semicolon.
- The **grain** is what one row represents. I say it aloud before I trust any count.

## Set up

**Required state:** the clean installed `victors_league` database, with every row of the [smoke check](../database/checks/smoke_check.sql) showing `pass`. Today's queries only read. You can run any of them, or the whole file, as often as you like, and there is nothing to reset.

1. Follow the [installation guide](../documentation/installation_guide.md) if you have not installed the database yet. The smoke check then returns two results: one line that says you are in the right database, and a list of 12 checks.
2. In DBeaver, open [day-01.sql](day-01.sql) and check that the editor uses your `victors_league` connection.
3. Type the query below into the editor, place the cursor inside it and choose **SQL Editor > Execute SQL query**.

```sql
select current_database();
```

You should see `victors_league`. The result appears in a grid below the editor. If you see another name, switch the editor to the right connection before you go on.

Each exercise has two answers. **Standard** is the one I would keep at work. **Overkill** reaches the same answer with extra checks, so you can see why it holds. You can finish the day with Standard alone.

| Exercise | Jump to an answer |
| --- | --- |
| [D01-Q01 · Show the complete club register](#d01-q01--show-the-complete-club-register) | [Standard](#standard-solution) · [Overkill](#overkill-solution) |
| [D01-Q02 · Make a short contact list](#d01-q02--make-a-short-contact-list) | [Standard](#standard-solution-1) · [Overkill](#overkill-solution-1) |
| [D01-Q03 · Sort the clubs from A to Z](#d01-q03--sort-the-clubs-from-a-to-z) | [Standard](#standard-solution-2) · [Overkill](#overkill-solution-2) |
| [D01-Q04 · Find the clubs from England](#d01-q04--find-the-clubs-from-england) | [Standard](#standard-solution-3) · [Overkill](#overkill-solution-3) |
| [D01-Q05 · Return the first ten clubs](#d01-q05--return-the-first-ten-clubs) | [Standard](#standard-solution-4) · [Overkill](#overkill-solution-4) |

## D01-Q01 · Show the complete club register

### Purpose

**Level:** Beginner · **You need:** a working connection

> "Please send me the full register of clubs in the 2026 season, with whatever we hold on each one." — Head of Competition Operations

The measure is the number of clubs. An analyst uses this register as the reference list: any later report on "all clubs" should have the same number of clubs.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_directory`.
- **One row represents** one club taking part in the 2026 season.
- **Columns to expect:** `club_id`, `club_code`, `club_name`, `country_name`, `city`, `founded_year`, `home_stadium`, `contact_email`.

### Your turn

Return every row and every column of the club directory.

<details>
<summary>Hint 1</summary>

Which object holds the list? It is a view in the `vl` schema, so its full name has two parts joined by a full stop.

</details>

<details>
<summary>Hint 2</summary>

You need two clauses. `select` says which columns, and `*` means all of them. `from` says where to read.

</details>

**Check yourself:** look at the row count under the grid. The league has 32 clubs, so you should have 32 rows.

### Standard solution

```sql
select *
from vl.v_club_directory;
```

- `select *` asks for every column, in the order the view defines them.
- `from vl.v_club_directory` names the schema, then the view.
- The semicolon ends the statement, so DBeaver knows where the next one starts.

I did not ask for an order, so PostgreSQL may return the rows in any sequence. Your rows can be in a different sequence from mine and still be right.

**A common mistake:** running the query on the wrong connection. PostgreSQL then says that the relation `vl.v_club_directory` does not exist. "Relation" is its word for a table or view. Run `select current_database();` again. If it does not return `victors_league`, the query is fine and the connection is wrong.

### Overkill solution

```sql
-- Step 1: count the clubs in the table that stores them
select count(*) as clubs_in_table
from vl.club;

-- Step 2: count the rows in the view I am about to read
select count(*) as rows_in_directory
from vl.v_club_directory;

-- Answer: the same register, with every column named and a fixed order
select
    directory.club_id,
    directory.club_code,
    directory.club_name,
    directory.country_name,
    directory.city,
    directory.founded_year,
    directory.home_stadium,
    directory.contact_email
from vl.v_club_directory as directory
order by directory.club_id;
```

I always count before I trust a list. Step 1 counts the clubs in `vl.club`, the table that stores them. Step 2 counts the rows in the view. Both return 32, as the results below show. The two are separate because a view that combines tables can lose or repeat rows. `count(*)` counts rows, and `as` gives the result a readable heading.

The answer then names every column. `as directory` gives the view a short name, called an **alias**, and `directory.club_id` says exactly where the column comes from. That is called **qualifying** a column. The last line sorts by `club_id`, so I get the same sequence every time.

Step 1:

<!-- verified-output:D01-Q01:overkill-step-1 -->
| clubs_in_table |
| ---: |
| 32 |

1 row.
<!-- /verified-output -->

Step 2:

<!-- verified-output:D01-Q01:overkill-step-2 -->
| rows_in_directory |
| ---: |
| 32 |

1 row.
<!-- /verified-output -->

**What it costs:** two more queries to run, and a column list to update if the view gains a column. In return, a new column cannot slip into my report unnoticed.

### Verified results

Both answers return 32 rows and the same eight columns. No order was requested, so only the content has to match. In this run both started with club 101, but only Overkill promises that sequence. Each preview shows the first ten rows.

Standard:

<!-- verified-output:D01-Q01:standard -->
| club_id | club_code | club_name | country_name | city | founded_year | home_stadium | contact_email |
| ---: | --- | --- | --- | --- | ---: | --- | --- |
| 101 | P1-01 | Roten FC | Germany | Munich | 1902 | Föhrenwald Arena | office@roten.example |
| 102 | P1-02 | Merengues FC | Spain | Madrid | 1899 | Estadio Valdeluna | office@merengues.example |
| 103 | P1-03 | Rouge-et-Bleu FC | France | Paris | 1921 | Stade des Grands Quais | office@rouge-et-bleu.example |
| 104 | P1-04 | Reds FC | England | Liverpool | 1893 | Harbour Reach | office@reds.example |
| 105 | P1-05 | Nerazzurri FC | Italy | Milan | 1909 | Stadio Porta Lunare | office@nerazzurri.example |
| 106 | P1-06 | Citizens FC | England | Manchester | 1886 | Loomgate Stadium | office@citizens.example |
| 107 | P1-07 | Gunners FC | England | London | 1888 | Foundry Lane | office@gunners.example |
| 108 | P1-08 | Blaugrana FC | Spain | Barcelona | 1901 | Estadi Turó Blau | office@blaugrana.example |
| 201 | P2-01 | Schwarzgelben FC | Germany | Dortmund | 1911 | Kohlenring Stadion | office@schwarzgelben.example |
| 202 | P2-02 | Giallorossi FC | Italy | Rome | 1924 | Stadio Sette Archi | office@giallorossi.example |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill, sorted by `club_id`:

<!-- verified-output:D01-Q01:overkill -->
| club_id | club_code | club_name | country_name | city | founded_year | home_stadium | contact_email |
| ---: | --- | --- | --- | --- | ---: | --- | --- |
| 101 | P1-01 | Roten FC | Germany | Munich | 1902 | Föhrenwald Arena | office@roten.example |
| 102 | P1-02 | Merengues FC | Spain | Madrid | 1899 | Estadio Valdeluna | office@merengues.example |
| 103 | P1-03 | Rouge-et-Bleu FC | France | Paris | 1921 | Stade des Grands Quais | office@rouge-et-bleu.example |
| 104 | P1-04 | Reds FC | England | Liverpool | 1893 | Harbour Reach | office@reds.example |
| 105 | P1-05 | Nerazzurri FC | Italy | Milan | 1909 | Stadio Porta Lunare | office@nerazzurri.example |
| 106 | P1-06 | Citizens FC | England | Manchester | 1886 | Loomgate Stadium | office@citizens.example |
| 107 | P1-07 | Gunners FC | England | London | 1888 | Foundry Lane | office@gunners.example |
| 108 | P1-08 | Blaugrana FC | Spain | Barcelona | 1901 | Estadi Turó Blau | office@blaugrana.example |
| 201 | P2-01 | Schwarzgelben FC | Germany | Dortmund | 1911 | Kohlenring Stadion | office@schwarzgelben.example |
| 202 | P2-02 | Giallorossi FC | Italy | Rome | 1924 | Stadio Sette Archi | office@giallorossi.example |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Each row introduces one club. The first says that Roten FC, from Munich in Germany, was founded in 1902, plays at Föhrenwald Arena and is reached at `office@roten.example`. The operations team can compare its own mailing or accreditation list with the count of 32 to see whether any club is missing.

The register says who takes part. It says nothing about results or money. The clubs and their addresses are fictional, and the `.example` addresses cannot receive mail.

### Could we simplify or skip this?

**You can skip the two counts if** every club must have one country and one home stadium. This database guarantees it. `country_id` and `home_stadium_id` are `not null` in `vl.club`, and the foreign keys `club_country_id_fk` and `club_home_stadium_id_fk` make each one point to a row that exists. A **foreign key** is a rule that refuses a reference to a missing row. Each country and each stadium is stored under its own number, once, so no club can appear twice.

**If that were not true,** a club without a stadium would vanish from this view, with no error. Keep the counts whenever you read a view whose rules you have not checked.

### Try one more thing

Replace the view with `vl.stadium` and look at the stadium list. To verify it, count the rows with `select count(*) from vl.stadium;` and compare that with the grid.

**You can now** read a whole table or view, and explain how you know that no row is missing.

## D01-Q02 · Make a short contact list

### Purpose

**Level:** Beginner · **You need:** `select` and `from` from D01-Q01

> "I'm writing to all the clubs about the 2026 season. I only need the club, its country and an email address, with headings I can paste straight into my document." — Club Liaison Officer

The measure is one usable contact for each club. An analyst sends an extract like this so that the reader gets what they need and nothing else.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_directory`.
- **One row represents** one club and its contact address.
- **Columns to expect:** `club`, `country`, `contact_email`.

### Your turn

Return three columns for every club. Show `club_name` under the heading `club`, and `country_name` under the heading `country`.

<details>
<summary>Hint 1</summary>

Which three of the eight columns does the officer need? Look at the headings from D01-Q01 and note their exact names.

</details>

<details>
<summary>Hint 2</summary>

List the columns after `select`, with a comma between them. To change a heading, write `as` and the new name after the column.

</details>

**Check yourself:** you should have three headings and still have 32 rows. Choosing columns never changes the number of rows.

### Standard solution

```sql
select
    club_name as club,
    country_name as country,
    contact_email
from vl.v_club_directory;
```

- The list after `select` picks the columns and sets their sequence from left to right.
- `club_name as club` changes the heading in this result only. The view keeps its own column name.
- `contact_email` is already clear, so I leave it alone.

**A common mistake:** a missing comma. In this query I left out the comma after `country_name`:

```sql
select
    club_name as club,
    country_name
    contact_email
from vl.v_club_directory;
```

There is no error. The word `as` is optional, so PostgreSQL reads `contact_email` as a new heading for the country. To catch it, count the headings: you asked for three and got two. Then read one row across. An email column should contain an `@`.

### Overkill solution

```sql
-- Step 1: does every club have an email address, and are they all different?
select
    count(*) as clubs,
    count(directory.contact_email) as emails_present,
    count(distinct directory.contact_email) as different_emails
from vl.v_club_directory as directory;

-- Answer: the same list, with every column qualified and a deliberate sort
select
    directory.club_name as club,
    directory.country_name as country,
    directory.contact_email
from vl.v_club_directory as directory
order by directory.club_name;
```

Step 1 asks whether the list is fit to use before I send it. It returns three counts:

- `count(*)` counts every row.
- `count(directory.contact_email)` counts only the rows where an email is present.
- `count(distinct directory.contact_email)` counts each different address once.

If all three numbers match, every club has an address and no two clubs share one. Here all three are 32.

<!-- verified-output:D01-Q02:overkill-step-1 -->
| clubs | emails_present | different_emails |
| ---: | ---: | ---: |
| 32 | 32 | 32 |

1 row.
<!-- /verified-output -->

The answer qualifies each column and sorts by club name. Nobody asked for a sort, but a contact list is easier to use with one. D01-Q03 explains how it works.

**What it costs:** one more query, and a sort the officer did not request. On 32 rows that is nothing. On a very large table, both steps would take time.

### Verified results

Both answers return 32 rows and three columns. No order was requested, so only the content has to match. The previews show different clubs because each one is the first ten rows of its own sequence.

Standard:

<!-- verified-output:D01-Q02:standard -->
| club | country | contact_email |
| --- | --- | --- |
| Roten FC | Germany | office@roten.example |
| Merengues FC | Spain | office@merengues.example |
| Rouge-et-Bleu FC | France | office@rouge-et-bleu.example |
| Reds FC | England | office@reds.example |
| Nerazzurri FC | Italy | office@nerazzurri.example |
| Citizens FC | England | office@citizens.example |
| Gunners FC | England | office@gunners.example |
| Blaugrana FC | Spain | office@blaugrana.example |
| Schwarzgelben FC | Germany | office@schwarzgelben.example |
| Giallorossi FC | Italy | office@giallorossi.example |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill, sorted by club name:

<!-- verified-output:D01-Q02:overkill -->
| club | country | contact_email |
| --- | --- | --- |
| Athletiker FC | Austria | office@athletiker.example |
| Belasí FC | Slovakia | office@belasi.example |
| Blaugrana FC | Spain | office@blaugrana.example |
| Blauw-Zwart FC | Belgium | office@blauw-zwart.example |
| Citizens FC | England | office@citizens.example |
| Dogues FC | France | office@dogues.example |
| Dragões FC | Portugal | office@dragoes.example |
| Giallorossi FC | Italy | office@giallorossi.example |
| Gule Horde FC | Norway | office@gule-horde.example |
| Gunners FC | England | office@gunners.example |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

Take Gunners FC. Its row says that the club is in England and that messages go to `office@gunners.example`. The officer can now decide whether one message is enough or whether some countries need a separate version.

The address is a club office, not a named person. The list cannot tell you whether anyone reads it.

### Could we simplify or skip this?

**You can skip the email check if** the database refuses missing and repeated addresses. This one does. `contact_email` is `not null`, and the unique constraint `club_contact_email_uq` refuses a second club with the same address. A **constraint** is a rule that PostgreSQL applies to every row it stores.

**If that were not true,** one club might never hear from us, or two clubs might share an inbox without anyone noticing. The constraint does not prove that an address works, so keep a bounce check for a real mailing.

### Try one more thing

Add `founded_year` under the heading `founded`. To verify it, check that you have four headings and still have 32 rows.

**You can now** give a colleague only the columns they need, under headings they understand.

## D01-Q03 · Sort the clubs from A to Z

### Purpose

**Level:** Beginner · **You need:** choosing columns, from D01-Q02

> "Clubs ring me all day about the 2026 season. Can I have the club names from A to Z, with the country beside each one, so I can find them quickly?" — League Reception

The measure is the club name in alphabetical order. An analyst sorts a list so that people can find a row, and so that two copies can be compared line by line.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_directory`.
- **One row represents** one club.
- **Columns to expect:** `club_name`, `country_name`.

### Your turn

Return each club's name and country, sorted by club name from A to Z.

<details>
<summary>Hint 1</summary>

Which column would you run your finger down to find a club? That is the column to sort by.

</details>

<details>
<summary>Hint 2</summary>

Add `order by` and the column name as the last clause, after `from`.

</details>

**Check yourself:** you should still have 32 rows. Find a club whose name contains an accent and decide whether it is where you would look for it.

### Standard solution

```sql
select
    club_name,
    country_name
from vl.v_club_directory
order by club_name;
```

- `select` returns the two columns reception needs.
- `order by club_name` sorts the finished rows. A to Z is the default, so I do not need to say so.

Some names contain accents, such as Belasí FC and Dragões FC. PostgreSQL places them using a **collation**, which is a set of sorting rules for text. Our database is created with UK English rules, so an accented letter sorts beside its plain version instead of after Z.

**A common mistake:** sorting by the wrong column. `order by club_id` also gives a tidy list, and PostgreSQL does not object, because you may sort by a column you do not show. The list then starts with Roten FC. To catch it, ask for the lowest and highest names:

```sql
select
    min(directory.club_name) as first_club,
    max(directory.club_name) as last_club
from vl.v_club_directory as directory;
```

`min` and `max` work on text as well as numbers. Your first row should match `first_club`, and your last row should match `last_club`. If they do not, look at your `order by`.

### Overkill solution

```sql
-- Step 1: which names should be first and last?
select
    min(directory.club_name) as first_club,
    max(directory.club_name) as last_club
from vl.v_club_directory as directory;

-- Step 2: where does this database put an accented letter?
select sample.word
from (values ('Zebra'), ('Éclair'), ('Apple')) as sample (word)
order by sample.word;

-- Answer: the same sorted list, with every column qualified
select
    directory.club_name,
    directory.country_name
from vl.v_club_directory as directory
order by directory.club_name asc;
```

Step 1 is the check from the last section. The list should start with Athletiker FC and end with Villans FC:

<!-- verified-output:D01-Q03:overkill-step-1 -->
| first_club | last_club |
| --- | --- |
| Athletiker FC | Villans FC |

1 row.
<!-- /verified-output -->

Step 2 tests the sorting rules on three words I can judge by eye. `values` builds a tiny list inside the query, so nothing is stored. With UK English rules, Éclair belongs between Apple and Zebra, and that is where it appears. Under a plain character-code sort, it would come after Zebra.

<!-- verified-output:D01-Q03:overkill-step-2 -->
| word |
| --- |
| Apple |
| Éclair |
| Zebra |

3 rows.
<!-- /verified-output -->

The answer qualifies the columns and writes `asc`, short for ascending, to make the direction visible.

**What it costs:** two more queries. The small word test is only worth repeating when you meet a new database.

### Verified results

Both answers return 32 rows in the same sequence, sorted by `club_name` from A to Z. The previews show the first ten, from Athletiker FC to Gunners FC. No two clubs share a name, so there are no ties to settle.

Standard:

<!-- verified-output:D01-Q03:standard -->
| club_name | country_name |
| --- | --- |
| Athletiker FC | Austria |
| Belasí FC | Slovakia |
| Blaugrana FC | Spain |
| Blauw-Zwart FC | Belgium |
| Citizens FC | England |
| Dogues FC | France |
| Dragões FC | Portugal |
| Giallorossi FC | Italy |
| Gule Horde FC | Norway |
| Gunners FC | England |

First 10 of 32 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D01-Q03:overkill -->
| club_name | country_name |
| --- | --- |
| Athletiker FC | Austria |
| Belasí FC | Slovakia |
| Blaugrana FC | Spain |
| Blauw-Zwart FC | Belgium |
| Citizens FC | England |
| Dogues FC | France |
| Dragões FC | Portugal |
| Giallorossi FC | Italy |
| Gule Horde FC | Norway |
| Gunners FC | England |

First 10 of 32 rows.
<!-- /verified-output -->

### What it means

When Dragões FC rings, reception can go straight to D and read Portugal beside the name. If you agree this order with colleagues, everyone's printed list has the same club on the same line.

The position in the list means nothing else. Athletiker FC is first because of its spelling, not because it is the best, the richest or the first to enter.

### Could we simplify or skip this?

**You can skip the word test if** the database was created with [00_create_database.sql](../database/00_create_database.sql). That script sets the collation to `en-GB` and uses the ICU sorting library, so Windows, macOS and Linux follow the same rules. Running the word test once after installation shows that accented letters sort beside their plain versions.

**If you created the database another way,** its sorting rules may differ, and nobody would notice at first. Today's 32 names come out in the same sequence even under a plain character-code sort. If a club called Éclair FC joined, that sort would put it last, after Villans FC. Two people could then send out different "A to Z" lists from the same data.

### Try one more thing

Sort by country, then by club within each country: `order by country_name, club_name`. To verify it, check that you still have 32 rows and that each country's clubs sit together.

**You can now** put a list in a dependable order, and explain what decides where an accented name goes.

## D01-Q04 · Find the clubs from England

### Purpose

**Level:** Beginner · **You need:** sorting, from D01-Q03

> "I'm planning site visits in England for the 2026 season. Which clubs are there, and which city and stadium do I travel to?" — Travel and Operations Coordinator

The measure is the list of clubs in one country. An analyst uses a filter like this to pass on only the rows a colleague can act on.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_directory`.
- **One row represents** one club from England.
- **Columns to expect:** `club_name`, `country_name`, `city`, `home_stadium`.

### Your turn

Return the name, country, city and home stadium of each club from England, sorted by club name.

<details>
<summary>Hint 1</summary>

Which column tells you the country, and how exactly is England written in it? Your answer to D01-Q03 shows you.

</details>

<details>
<summary>Hint 2</summary>

Add a `where` clause between `from` and `order by`. Compare the column with the text, and put the text in single quotes.

</details>

**Check yourself:** every row should show England. Expect more than one row, and far fewer than 32.

### Standard solution

```sql
select
    club_name,
    country_name,
    city,
    home_stadium
from vl.v_club_directory
where country_name = 'England'
order by club_name;
```

- `where country_name = 'England'` keeps a row only when the country is equal to that text. This is an **equality filter**, and `=` is the operator that does the comparing.
- Single quotes mark a piece of text. Double quotes mean the name of a column or table, so `"England"` gives an error.
- `order by` comes after `where`, because PostgreSQL sorts the rows that are left.

I show `country_name` even though every row says the same thing. It lets the reader see that the filter worked.

**A common mistake:** writing `'england'`. PostgreSQL treats upper-case and lower-case letters as different here, so the query returns no rows and no error. An empty grid can look like a real answer. To catch it, list the spellings that exist before you believe a zero:

```sql
select
    directory.country_name,
    count(*) as clubs
from vl.v_club_directory as directory
group by directory.country_name
order by clubs desc, directory.country_name;
```

If your text is not in that list exactly as you typed it, the filter is wrong. The data is not empty.

### Overkill solution

```sql
-- Step 1: how is each country spelt, and how many clubs does it have?
select
    directory.country_name,
    count(*) as clubs
from vl.v_club_directory as directory
group by directory.country_name
order by clubs desc, directory.country_name;

-- Answer: the same clubs, with every column qualified
select
    directory.club_name,
    directory.country_name,
    directory.city,
    directory.home_stadium
from vl.v_club_directory as directory
where directory.country_name = 'England'
order by directory.club_name;
```

Step 1 is the check from the last section. `group by` makes one row for each country, and `count(*)` counts the clubs in it. The grain has changed: one row now represents one country. `desc` puts the largest count first. Day 03 teaches `group by` properly, so just read the result for now.

<!-- verified-output:D01-Q04:overkill-step-1 -->
| country_name | clubs |
| --- | ---: |
| England | 5 |
| Germany | 4 |
| Spain | 4 |
| France | 3 |
| Italy | 3 |
| Norway | 2 |
| Portugal | 2 |
| Austria | 1 |
| Azerbaijan | 1 |
| Belgium | 1 |

First 10 of 16 rows.
<!-- /verified-output -->

England is the first row, with 5 clubs. The answer below should therefore have five rows, and it does. I like this check because it reaches the number without using my filter.

**What it costs:** one more query, and a clause you have not studied yet. It earns its place whenever a filter returns fewer rows than you expected.

### Verified results

Both answers return the same five rows in the same sequence, sorted by `club_name` from A to Z.

Standard:

<!-- verified-output:D01-Q04:standard -->
| club_name | country_name | city | home_stadium |
| --- | --- | --- | --- |
| Citizens FC | England | Manchester | Loomgate Stadium |
| Gunners FC | England | London | Foundry Lane |
| Red Devils FC | England | Manchester | Brindle Moor |
| Reds FC | England | Liverpool | Harbour Reach |
| Villans FC | England | Birmingham | Tanner's Hill |

5 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D01-Q04:overkill -->
| club_name | country_name | city | home_stadium |
| --- | --- | --- | --- |
| Citizens FC | England | Manchester | Loomgate Stadium |
| Gunners FC | England | London | Foundry Lane |
| Red Devils FC | England | Manchester | Brindle Moor |
| Reds FC | England | Liverpool | Harbour Reach |
| Villans FC | England | Birmingham | Tanner's Hill |

5 rows.
<!-- /verified-output -->

### What it means

Each row is one possible visit, with its city and stadium. Citizens FC and Red Devils FC are both in Manchester, at Loomgate Stadium and Brindle Moor. The coordinator could see both in one trip, so five clubs need visits to only four cities.

This is where each club is based, not where every match is played. Clubs also play away, and a stadium on this list can host a match between two other clubs. The list does not replace the fixture schedule.

### Could we simplify or skip this?

**You can skip the spelling check if** each country name is stored once and clubs only point to it. That is how this database works. The unique constraint `country_country_name_uq` refuses a second country spelt `England`, and every club refers to a country by `country_id`. All five clubs therefore read the same stored name, and there is no need for extra code to tidy up spaces or capitals.

**If people typed the country for each club,** "England", "england" and "ENG" could all appear, and this filter would miss clubs without warning. The database rule protects the stored names. It does not protect what you type in the filter, so read the grid before you send it.

### Try one more thing

Change the filter to Spain. To verify it, compare your row count with Spain's count of 4 in Overkill Step 1.

**You can now** filter a list to one exact value, and tell an empty result from a misspelt one.

## D01-Q05 · Return the first ten clubs

### Purpose

**Level:** Beginner · **You need:** sorting, from D01-Q03

> "The welcome pack for the 2026 season prints ten clubs to a page. Please send me the first page, in A to Z order, with each club's country." — League Publications Editor

The measure is the first ten clubs by name. An analyst often shares part of a long list, and has to be able to say why those rows were chosen.

### Before you start

- **Data:** the clean installed database.
- **Open:** `vl.v_club_directory`.
- **One row represents** one club on the first page.
- **Columns to expect:** `club_name`, `country_name`.

### Your turn

Return the name and country of the first ten clubs in A to Z order.

<details>
<summary>Hint 1</summary>

First by what? Decide which column puts the clubs in order before you cut the list.

</details>

<details>
<summary>Hint 2</summary>

Start from your answer to D01-Q03. Add `limit` and a number as the last clause.

</details>

**Check yourself:** you should have ten rows, and they should match the first ten rows of D01-Q03.

### Standard solution

```sql
select
    club_name,
    country_name
from vl.v_club_directory
order by club_name
limit 10;
```

- `order by club_name` puts all 32 clubs in order.
- `limit 10` then keeps the first ten rows and drops the rest.

The sort gives the word "first" its meaning. Without it, PostgreSQL may return any ten clubs, and a different ten next time.

**A common mistake:** leaving out `order by`. You still get ten rows, so the row count looks right. To catch it, ask for the lowest name on its own:

```sql
select min(club_name) as first_club
from vl.v_club_directory;
```

If your first row shows a different club, your list was cut before it was sorted by name. A match on the first row alone is not proof, so also compare your ten rows with the top of D01-Q03.

### Overkill solution

```sql
-- Step 1: look either side of the cut, at the 10th and 11th names
select directory.club_name
from vl.v_club_directory as directory
order by directory.club_name
limit 2 offset 9;

-- Answer: the same ten clubs, using the standard SQL spelling of limit
select
    directory.club_name,
    directory.country_name
from vl.v_club_directory as directory
order by directory.club_name
fetch first 10 rows only;
```

Step 1 looks at the place where the list is cut. `offset 9` skips nine rows and `limit 2` keeps the next two, so I see the 10th and 11th names. If they were the same, the choice between them would be a coin toss.

<!-- verified-output:D01-Q05:overkill-step-1 -->
| club_name |
| --- |
| Gunners FC |
| Hirnyky FC |

2 rows.
<!-- /verified-output -->

The names differ, so the cut is clean. Gunners FC should be the last row of the answer, and Hirnyky FC should not appear in it.

The answer uses `fetch first 10 rows only`. It does the same job as `limit 10` and is the spelling in the SQL standard, so you may see it in other databases.

**What it costs:** one more query and a longer last line. For daily work I would write `limit`, and look at the cut only when tied values are possible.

### Verified results

Both answers return ten rows in the same sequence, sorted by `club_name` from A to Z. The last row is Gunners FC, as Step 1 predicted.

Standard:

<!-- verified-output:D01-Q05:standard -->
| club_name | country_name |
| --- | --- |
| Athletiker FC | Austria |
| Belasí FC | Slovakia |
| Blaugrana FC | Spain |
| Blauw-Zwart FC | Belgium |
| Citizens FC | England |
| Dogues FC | France |
| Dragões FC | Portugal |
| Giallorossi FC | Italy |
| Gule Horde FC | Norway |
| Gunners FC | England |

10 rows.
<!-- /verified-output -->

Overkill:

<!-- verified-output:D01-Q05:overkill -->
| club_name | country_name |
| --- | --- |
| Athletiker FC | Austria |
| Belasí FC | Slovakia |
| Blaugrana FC | Spain |
| Blauw-Zwart FC | Belgium |
| Citizens FC | England |
| Dogues FC | France |
| Dragões FC | Portugal |
| Giallorossi FC | Italy |
| Gule Horde FC | Norway |
| Gunners FC | England |

10 rows.
<!-- /verified-output -->

### What it means

Page one opens with Athletiker FC and closes with Gunners FC. The other 22 clubs go on later pages, starting with Hirnyky FC. The editor can print the page knowing that the same request will give the same ten clubs again, unless the club data changes.

"First ten" here means alphabetical. It is not a top ten by results, income or size, so say so in the page heading.

### Could we simplify or skip this?

**You can skip the look at the cut if** no two rows can share the value you sort by. Club names are protected by the unique index `club_name_normalised_uq`, which also ignores capitals and repeated spaces. So the 10th and 11th names can never be the same.

**If you sort by a value that can repeat,** such as `country_name`, that protection is gone. A tie at the cut could swap clubs between two runs. Add a unique column to the end of the sort, for example `order by country_name, club_name`.

### Try one more thing

Change ten to five. To verify it, check that your five rows match the first five rows of the ten.

**You can now** return part of a list, and explain exactly why those rows were chosen.

## Reflection

Today I used five clauses: `select`, `from`, `where`, `order by` and `limit`. The habit I am keeping is smaller than any of them. I say what one row represents, decide how many rows to expect, and only then read the grid.

Before you close DBeaver, explain to someone, or write down, why "the first ten clubs" needs an `order by`.

**Optional next action:** rebuild the contact list from D01-Q02 for one country of your choice, sorted by club name. It uses four of today's five clauses.

## Next: Day 02

Next I filter [club finances](day-02.md): who disclosed revenue above £50 million for 2025, and who left a figure blank. It uses the same `where` clause you met in D01-Q04, this time with amounts. Nothing needs resetting before you start.
