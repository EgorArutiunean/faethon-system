# PRD: Currencies (Валюты)

Currency codes, starting currencies, reporting currency, access and history
rules are agreed. The database fields below are a proposed design.

## Current application

The [FastAPI service](../../backend/app/services/currency_service.py) supplies
RUB_PMR (base), MDL, USD and EUR. Listing currencies restores these defaults
and returns active currencies. The API allows people with `documents.read`
to list currencies. It exposes rate entry separately from the currency list.
The [tests](../../backend/tests/test_currencies.py) check the four defaults.

## Currency codes

Use the assigned ISO 4217 alphabetic code as the visible currency code wherever
one exists, including USD, MDL and EUR. The official list is maintained by
[SIX](https://www.six-group.com/en/products-services/financial-information/market-reference-data/data-standards.html).

Use PRB as the local code for Рубль ПМР. It has no assigned ISO
4217 code. PRB is used locally, including by [Curs.md](https://www.curs.md/en/valuta/PRB).
Validate standard codes against the official list and handle PRB explicitly.
For example, selecting Рубль ПМР on a purchase of 100 rubles displays
100 PRB. External currency integrations are outside the first release.

## Directory and history

Use USD as the single base for reporting, following
[workflow decision G9](../domain-model/target-business-workflow.md).
Start with USD, PRB and MDL active and EUR inactive. An administrator can
activate EUR later. A purchase entered in PRB keeps its original amount and
currency when reported in USD.

A currency used in business history must be retained, even after deactivation.
For example, a purchase recorded in MDL keeps its MDL reference permanently.
Staff enter dated rates separately in [Exchange rates](exchange-rates-prd.md).

## Proposed database design and migration

When bringing over records, map RUB_PMR to PRB. Existing amounts and rates
expressed against RUB_PMR must retain their original meaning. Converting
historical balances to a USD reporting basis requires a separate decision.

```mermaid
erDiagram
    currencies {
        bigint id PK
        text code UK
        text name
        text symbol "optional"
        boolean is_base
        boolean is_active
        timestamptz created_at
        timestamptz updated_at
    }
    currencies ||--o{ exchange_rates : has
```

PK means internal primary key. UK means unique. Each currency can have zero
or more rate records. Each rate in this proposed relationship has one currency.
Rate fields and quotation direction belong in the exchange rates PRD.

All fields except the symbol are required. Generate the internal ID and both
timestamps. Use the permanent uppercase currency abbreviation as the searchable
code. Trim the name and reject blank names or codes.
Keep exactly one active base currency and fix it at setup. New directory
entries default to active and non-base. Documents, prices and rates refer to
the internal ID. A historical record continues to display its currency after
deactivation. Active choices are used for new entries.

## Permissions

Give all business roles and the administrator `currencies.read`. Give only
the administrator `currencies.create`, `currencies.update` (including
deactivation and reactivation) and `currencies.delete`. The base currency
must stay active and cannot be deleted. Permit permanent deletion only for
an unused currency. Any reference, including a historical price, document
or exchange rate, blocks deletion. Rate entry has its own permissions.
