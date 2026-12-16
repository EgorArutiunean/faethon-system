# PRD: Audit log (Журнал действий)

The log screen and access to its business and technical views are agreed.
Warehouse actions and exchange-rate entries and edits require logging under
their respective PRDs.

## Current application

The [audit writer](../../backend/app/services/audit_writer.py) records the user
ID when available, the affected record type and ID, the action and optional
text details. The [audit screen](../../frontend/src/pages/Audit.tsx) filters by
type, record ID and action. The [tests](../../backend/tests/test_audit.py)
cover access, listing and filtering.
The [request logging middleware](../../backend/app/core/observability.py)
also tracks requests by ID, separately from the audit screen.

## Log screen

Use one list with combinable filters for entry type, source module and affected
record (type and optional ID). A module can log an event before a record exists.
Show the time, type, module and short summary in the list. Opening an entry
shows its description. Business changes also show the relevant field changes.

Entry types include action (a business change), notification (an informational
message), alert (a condition needing attention) and error (an operation failed).
For example, a refused posting due to insufficient stock could be an alert;
an unexpected exception while saving it would be an error.

For an application exception, show a short summary and a technical preview of
up to the first five lines of diagnostic text. Keep the full available call
stack (the chain of function calls leading to the error) in the expanded
technical details. Derive the preview from the same sanitized text. Restrict
both views of diagnostic text to administrators. Keep the summary and
business description readable without exposing raw diagnostic text.
Keep passwords, tokens and raw request bodies out of both views. An error
entry must survive rollback of the failed operation.

## Proposed scope

Record successful changes to business data, including creation, edits,
deactivation, reactivation, posting, cancellation and deletion. Save the change
and its audit entry together so they either both succeed or both roll back.
Log only relevant business fields. Exclude credentials and tokens. A confirmed
registration writes one notification that names the new account and includes
no password. Also record password changes and resets, confirmed email changes,
Google links and unlinks, role changes, account blocks and unblocks, and sessions
ended by an administrator. Successful and failed sign-ins and sessions ended by
the account owner are outside the first version. Audit log retention periods
remain open. The settings PRD defers
settings change history.

```mermaid
erDiagram
    users |o--o{ audit_entries : performs
    users {
        bigint id PK
    }
    audit_entries {
        bigint id PK
        timestamptz created_at
        bigint actor_user_id FK "optional for system actions"
        text entry_type
        text module
        text summary
        text description "optional"
        text diagnostic_text "optional full diagnostic including stack"
        text record_type "optional"
        bigint record_id "optional"
        text action "required for business actions"
        jsonb changes "optional before and after values"
    }
```

PK means primary key. FK links the entry to its user. Each entry has one
actor for staff actions, or none for an automated action. A user can have
many entries. All fields are required except where marked. For a related record, store the record
type and permanent internal ID so history survives deletion of the business
record. Audit entries use internal IDs. Changes store only the affected
fields. For example, editing a rate records both its old and new value.

## Permissions

- Directors and administrators have `audit_entries.read` for the company-wide
  summaries and business descriptions. Only administrators also have
  `audit_entries.read_diagnostics`. Require both permissions before returning
  diagnostic text from the server, including previews and full call stacks.
  Apply the same rule when filtering, searching or opening an individual entry.
  Staff cannot create, edit or delete audit entries manually.
- Show managers and accountants the history of rates under
  `exchange_rates.read`, limited to rate entries. Keep price and other
  business-data restrictions in force in history views.
- Keep entries when a business record is deactivated or deleted.
