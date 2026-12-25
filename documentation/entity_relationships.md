# Entity relationships

These diagrams cover every table, split by area so that each stays readable. They were generated from the keys in `database/02_create_tables.sql` and `03_constraints.sql`. The [data dictionary](../DATA_DICTIONARY.md) describes the columns.

## How to read them

| Mark | Meaning |
| --- | --- |
| `\|\|` on the parent side | Every child row has a parent |
| `\|o` on the parent side | The link is optional |
| `o{` on the child side | A parent can have any number of child rows |
| `o\|` on the child side | A parent has at most one child row |
| `PK`, `FK`, `UK` | Primary key, foreign key, unique on its own |

The label on a line is the linking column. Boxes list key columns only. A box with no columns belongs to another diagram or to the reference tables below.

## Reference tables

Several areas share these five tables: `country`, `season`, `reporting_period`, `named_date` and `entity`. None of them has a parent. Every club must have a matching `entity` row. Nothing links to `named_date`, because lessons look its dates up by code.

## Sporting

The draw, fixtures, results, attendance, tickets and officials.

```mermaid
erDiagram
    country ||--o{ stadium : "country_id"
    entity ||--o| club : "club_id"
    country ||--o{ club : "country_id"
    stadium ||--o| club : "home_stadium_id"
    season ||--o{ competition_group : "season_id"
    season ||--o{ season_entry : "season_id"
    club ||--o{ season_entry : "club_id"
    competition_group ||--o{ season_entry : "group_code"
    season ||--o{ knockout_tie : "season_id"
    stage ||--o{ knockout_tie : "stage_code"
    season_entry ||--o{ knockout_tie : "side_1_club_id"
    season_entry ||--o{ knockout_tie : "side_2_club_id"
    season ||--o{ fixture : "season_id"
    stage ||--o{ fixture : "stage_code"
    knockout_tie |o--o{ fixture : "tie_id"
    stadium ||--o{ fixture : "stadium_id"
    entity ||--o{ fixture : "ticket_owner_id"
    season_entry ||--o{ fixture : "home_club_id"
    season_entry ||--o{ fixture : "away_club_id"
    fixture ||--o| fixture_result : "fixture_id"
    fixture ||--o| attendance : "fixture_id"
    fixture ||--o{ ticket_sale : "fixture_id"
    ticket_category ||--o{ ticket_sale : "ticket_category_code"
    country ||--o{ official : "country_id"
    fixture ||--o{ fixture_official : "fixture_id"
    official ||--o{ fixture_official : "official_id"
    stadium {
        integer stadium_id PK
        text stadium_name UK
        smallint country_id FK
    }
    club {
        integer club_id PK, FK
        text club_code UK
        text short_name UK
        smallint country_id FK
        integer home_stadium_id FK, UK
        text contact_email UK
    }
    competition_group {
        smallint season_id PK, FK
        char group_code PK
    }
    season_entry {
        integer entry_id PK
        smallint season_id FK
        integer club_id FK
        char group_code FK
    }
    stage {
        text stage_code PK
        text stage_name UK
        smallint stage_order UK
    }
    knockout_tie {
        integer tie_id PK
        smallint season_id FK
        text stage_code FK
        integer side_1_club_id FK
        integer side_2_club_id FK
    }
    fixture {
        integer fixture_id PK
        smallint season_id FK
        text stage_code FK
        char group_code FK
        integer tie_id FK
        integer home_club_id FK
        integer away_club_id FK
        integer stadium_id FK
        integer ticket_owner_id FK
    }
    fixture_result {
        integer fixture_id PK, FK
    }
    attendance {
        integer fixture_id PK, FK
    }
    ticket_category {
        text ticket_category_code PK
        text ticket_category_name UK
        smallint display_order UK
    }
    ticket_sale {
        integer fixture_id PK, FK
        text ticket_category_code PK, FK
    }
    official {
        integer official_id PK
        smallint country_id FK
    }
    fixture_official {
        integer fixture_id PK, FK
        text official_role PK
        integer official_id FK
    }
```

- A fixture reaches its clubs through `season_entry`, so only clubs that entered the season can play.
- `home_club_id` and `away_club_id` each have two foreign keys. One checks the season entry. The other also checks the group letter, and applies only to group matches. The diagram shows the first.
- `fixture` to `fixture_result` and `fixture` to `attendance` are one to one at most. `ticket_sale` and `fixture_official` have many rows per match, so add them up before joining them to each other.
- `ticket_owner_id` can differ from the home club. At the final it is the organiser.

## People and payroll

Players, staff, their contracts and monthly pay.

```mermaid
erDiagram
    country ||--o{ player : "country_id"
    player_position ||--o{ player : "position_code"
    player ||--o{ player_contract : "player_id"
    club ||--o{ player_contract : "club_id"
    player_contract ||--o{ player_payroll : "player_contract_id"
    reporting_period ||--o{ player_payroll : "period_id"
    staff_member ||--o{ staff_contract : "staff_id"
    entity ||--o{ staff_contract : "employer_id"
    staff_role ||--o{ staff_contract : "role_code"
    staff_contract ||--o{ staff_payroll : "staff_contract_id"
    reporting_period ||--o{ staff_payroll : "period_id"
    player_position {
        text position_code PK
        text position_name UK
        smallint display_order UK
    }
    player {
        integer player_id PK
        smallint country_id FK
        text position_code FK
    }
    player_contract {
        integer player_contract_id PK
        integer player_id FK
        integer club_id FK
    }
    player_payroll {
        integer player_payroll_id PK
        integer player_contract_id FK
        integer period_id FK
    }
    staff_role {
        text role_code PK
        text role_name UK
    }
    staff_member {
        integer staff_id PK
    }
    staff_contract {
        integer staff_contract_id PK
        integer staff_id FK
        integer employer_id FK
        text role_code FK
    }
    staff_payroll {
        integer staff_payroll_id PK
        integer staff_contract_id FK
        integer period_id FK
    }
```

- Pay belongs to a contract, not to a person. A player who moved has two contracts and so two sets of payroll rows.
- A player contract points to `club`. A staff contract points to `entity`, because the organiser employs staff too.
- Players and staff meet only at the club. Add each side up by club before joining them.

## Commercial and cash

Agreements, schedules, receipts, club income, costs, the central budget and transfers.

```mermaid
erDiagram
    entity ||--o{ commercial_contract : "owner_id"
    business_partner ||--o{ commercial_contract : "partner_id"
    finance_category ||--o{ commercial_contract : "category_code"
    commercial_contract ||--o{ contract_instalment : "contract_id"
    entity ||--o{ receipt : "receiver_id"
    business_partner ||--o{ receipt : "partner_id"
    contract_instalment |o--o{ receipt : "instalment_id"
    club ||--o{ club_monthly_income : "club_id"
    reporting_period ||--o{ club_monthly_income : "period_id"
    finance_category ||--o{ club_monthly_income : "category_code"
    club ||--o{ club_return : "club_id"
    reporting_period ||--o{ club_return : "period_id"
    club ||--o{ club_annual_disclosure : "club_id"
    entity ||--o{ expense : "owner_id"
    finance_category ||--o{ expense : "category_code"
    business_partner |o--o{ expense : "partner_id"
    fixture |o--o{ expense : "fixture_id"
    expense ||--o{ expense_payment : "expense_id"
    entity ||--o| opening_cash : "entity_id"
    season ||--o{ central_budget_line : "season_id"
    finance_category ||--o{ central_budget_line : "category_code"
    season ||--o{ funding_assumption : "season_id"
    season ||--o| broadcast_policy : "season_id"
    finance_category ||--o{ transfer_type : "income_category_code"
    finance_category ||--o{ transfer_type : "expense_category_code"
    transfer_type ||--o{ internal_transfer : "transfer_type"
    entity ||--o{ internal_transfer : "payer_id"
    entity ||--o{ internal_transfer : "receiver_id"
    fixture |o--o{ internal_transfer : "fixture_id"
    business_partner {
        integer partner_id PK
        text partner_name UK
    }
    finance_category {
        text category_code PK
        text category_name UK
    }
    commercial_contract {
        integer contract_id PK
        text contract_ref UK
        integer owner_id FK
        integer partner_id FK
        text category_code FK
    }
    contract_instalment {
        integer instalment_id PK
        integer contract_id FK
        text invoice_ref UK
    }
    receipt {
        integer receipt_id PK
        text receipt_ref UK
        integer receiver_id FK
        integer partner_id FK
        integer instalment_id FK
    }
    club_monthly_income {
        integer club_id PK, FK
        integer period_id PK, FK
        text category_code PK, FK
    }
    club_return {
        integer club_id PK, FK
        integer period_id PK, FK
    }
    club_annual_disclosure {
        integer club_id PK, FK
        smallint financial_year PK
    }
    expense {
        integer expense_id PK
        text expense_ref UK
        integer owner_id FK
        text category_code FK
        integer partner_id FK
        integer fixture_id FK
    }
    expense_payment {
        integer expense_payment_id PK
        text payment_ref UK
        integer expense_id FK
    }
    opening_cash {
        integer entity_id PK, FK
    }
    central_budget_line {
        smallint season_id PK, FK
        text category_code PK, FK
    }
    funding_assumption {
        smallint season_id PK, FK
        text assumption_code PK
    }
    broadcast_policy {
        smallint season_id PK, FK
    }
    transfer_type {
        text transfer_type PK
        text income_category_code FK
        text expense_category_code FK
    }
    internal_transfer {
        integer transfer_id PK
        text transfer_ref UK
        text transfer_type FK
        integer payer_id FK
        integer receiver_id FK
        integer fixture_id FK
    }
```

- `entity` is the owner of every amount. A club has the same number in `entity` and in `club`.
- One agreement has many instalments, and one instalment can have several receipts. Joining all three repeats the agreement value.
- `receipt.instalment_id` can be empty. That is a payment on account.
- `expense.fixture_id` is empty for a cost that does not belong to one match.
- One `internal_transfer` row supplies both the payer's cost and the receiver's income.

## Prizes and settlement

Prize rules, the approved pool, adjustments and the settlement records.

```mermaid
erDiagram
    season ||--o{ prize_ruleset : "season_id"
    prize_ruleset ||--o{ prize_rule : "ruleset_id"
    season ||--o| prize_pool : "season_id"
    season_entry ||--o{ prize_adjustment : "club_id"
    prize_pool ||--o{ settlement_batch : "pool_id"
    prize_ruleset ||--o{ settlement_batch : "ruleset_id"
    settlement_batch ||--o{ settlement_obligation : "batch_id"
    club ||--o{ settlement_obligation : "club_id"
    settlement_obligation ||--o{ settlement_obligation_component : "obligation_id"
    fixture |o--o{ settlement_obligation_component : "fixture_id"
    settlement_obligation ||--o{ settlement_payment : "obligation_id"
    settlement_batch ||--o{ settlement_event : "batch_id"
    prize_ruleset {
        integer ruleset_id PK
        text ruleset_ref UK
        smallint season_id FK
    }
    prize_rule {
        integer ruleset_id PK, FK
        text trigger_event PK
    }
    prize_pool {
        integer pool_id PK
        smallint season_id FK, UK
    }
    prize_adjustment {
        integer adjustment_id PK
        text adjustment_ref UK
        smallint season_id FK
        integer club_id FK
    }
    settlement_batch {
        integer batch_id PK
        text batch_ref UK
        integer pool_id FK
        integer ruleset_id FK
    }
    settlement_obligation {
        integer obligation_id PK
        integer batch_id FK
        integer club_id FK
    }
    settlement_obligation_component {
        integer obligation_id PK, FK
        text trigger_event PK
        text trigger_key PK
        integer fixture_id FK
    }
    settlement_payment {
        integer settlement_payment_id PK
        text payment_ref UK
        integer obligation_id FK
    }
    settlement_event {
        bigint event_id PK
        integer batch_id FK
    }
```

- A batch uses one pool and one ruleset. It has one obligation per club.
- The components are the awards frozen when the batch was proposed. They have no foreign key to `prize_rule`. `assert_settlement_valid` compares them with the rules instead.
- An obligation can have several payments, each with its own instalment number.

## Staging, practice and control

These tables stand apart from the main model. Names in the diagram use an underscore, because Mermaid does not accept the dot: `staging_expense_import` is `vl_staging.expense_import`.

```mermaid
erDiagram
    club ||--o| practice_obligation : "club_id"
    practice_obligation ||--o{ practice_payment : "obligation_id"
    control_total {
        text control_name PK
    }
    staging_import_control {
        text import_file PK
    }
    staging_expense_import {
        integer import_row_id PK
    }
    staging_receipt_import {
        integer import_row_id PK
    }
    practice_obligation {
        integer obligation_id PK
        integer club_id FK, UK
    }
    practice_payment {
        text payment_ref PK
        integer obligation_id FK
    }
```

- The staging tables have no foreign keys on purpose, so they can hold records that point at nothing. They share the column `import_file`, but no rule enforces it.
- `control_total` is compared with the view `v_control_total` by name.
