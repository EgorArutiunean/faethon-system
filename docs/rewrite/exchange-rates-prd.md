# PRD: Exchange rates (Курсы валют)

## Agreed scope

Staff enter exchange rates manually. Each rate is a separate record linked
to a currency in the [currency directory](currencies-prd.md). Rate entries
describe the value of one currency in another from a particular time. Documents and
transactions retain their own history of currency use.

## Current application

The [FastAPI service](../../backend/app/services/currency_service.py) stores
a positive rate to RUB_PMR, its effective date and an optional note. Looking
up a rate for a date returns the most recent entry on or before that date.
The [currency tests](../../backend/tests/test_currencies.py) cover manual entry
and retrieval. The rewrite uses USD as its reporting base.

## Agreed entry rules

- Display the direction explicitly, for example **1 USD = 16.70 PRB**.
  Store a positive decimal number of units of the selected currency per USD.
- Enter the currency and rate. Staff may add a description.
- The system records the time the new entry is saved. It applies immediately
  and stays in effect until another entry for the same currency is saved.
  Several entries can take effect on the same day. Posted documents keep the
  rate they used.

## Permissions

| Role | View (`exchange_rates.read`) | Enter (`exchange_rates.create`) | Edit (`exchange_rates.update`) |
| --- | --- | --- | --- |
| Manager | Yes | No | No |
| Accountant | Yes | Yes | No |
| Director | Yes | No | Yes |
| Administrator | Yes | Yes | Yes |

## History and audit log

Keep every rate entry with its author, effective time, value and optional
description. Log each creation and edit. For an edit, record who made it,
when, and the values before and after so the original entry remains traceable.

## Open decisions

- Confirm who can view the detailed audit history.
