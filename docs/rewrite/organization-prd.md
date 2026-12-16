# PRD: Organization (Организация)

## Agreed scope

Buy Modern serves one organization. It is automatically the default for all
staff. A single profile is sufficient without a default flag or a selector.
Use `name` inside the application and `print_name` wherever a printed form
identifies our organization.

On incoming purchases (поступления), the supplier is the selected business
partner. A supplier product also references its supplier in the
[partner directory](partners-prd.md#agreed-for-the-first-version).

## Current application

The outgoing invoice uses the source warehouse name for the supplier in both
the [HTML and PDF print service](../../backend/app/services/documents_print_service.py).

## Proposal for review

Keep one organization profile in PostgreSQL, available from application
settings. The application always opens the same profile. A fixed internal key
identifies it. A searchable entity code or an organization selector would add
no value with one profile. Documents and warehouses need no organization field.

```mermaid
erDiagram
    organization {
        smallint id PK "fixed at 1"
        text name "required"
        text print_name "required"
        text address "optional"
    }
```

PK means primary key. The two names can match. Reject blank names.
Confirm any additional fields against a real business
form. The profile is created during setup and stays active for the life of
the installation.

## Permissions

Proposed: give the administrator `organizations.read` and
`organizations.update` for profile maintenance. Existing document permissions
govern the organization details printed on documents. The profile has no
user-facing create, deactivate or delete operation.

## Printing and history

Proposed: on an outgoing invoice show the organization's printable name as supplier and the
dispatch warehouse separately. Preserve the organization details used on a
posted document so later edits do not change its reprint.
