# PRD: Warehouses (Склады)

## Directory

The first release uses a flat list. Each entry represents one warehouse.

| Field | Type | Rule |
| --- | --- | --- |
| `id` | bigint identity | Permanent internal key used by related records. |
| `code` | text | Required. Generated under the [entity code standard](entity-codes-standard.md), for example `WH000001`. |
| `name` | text | Required and unique across the warehouse directory. On creation and rename, ignore capitalization and surrounding spaces when checking for duplicates. |
| `address` | text | Optional. Staff may leave it empty or add it later. |
| `is_active` | boolean | Required, initially true. Controls availability on new documents. |
| `created_at`, `updated_at` | timestamptz | Required. Record creation and last update time. |

Staff can mark a closed warehouse inactive. Only active warehouses can be
selected on new documents, including as either end of a transfer. Existing
documents keep their warehouse reference, so past receipts and transfers
still show the warehouse.

Before deactivation, check the warehouse balance for each product. Every
product must have zero stock. If any balance is nonzero, keep the warehouse active.
Unfinished work also blocks deactivation, even when stock is zero. Check draft
documents and open warehouse tasks, including transfers where the warehouse
is the source or destination.

An inactive warehouse keeps its name reserved. Reactivation reopens the same
record with its name, code and history. Permanent deletion is available only
for an unused entry. Block it if any document (including either end of a
transfer), stock record or warehouse task references it, including history.
Log creation, edits, deactivation, reactivation and deletion with the user
and time. Keep the deletion event after the directory entry is removed.

## Permissions

Agreed for the first release: assign the existing `warehouse` role to a user
once. Its permitted actions apply at every warehouse, including warehouses
added later. This uses the existing user role assignment in the
[permissions standard](permissions-standard.md). Per-warehouse assignments
and separate roles for individual warehouses are postponed.

For example, if the role allows picking an order, a worker with that role
can pick orders at either «Основной склад» or «Склад магазина».

| Warehouse directory permission | Roles |
| --- | --- |
| `warehouses.read` | Administrator, director, manager, accountant, warehouse, driver |
| `warehouses.create`, `warehouses.update` (includes close and reopen) | Administrator, director, manager |
| `warehouses.delete` (unused entries only) | Administrator |

## Relationships

```mermaid
erDiagram
    warehouses {
        bigint id PK
        text code UK
        text name UK
        text address "optional"
        boolean is_active
        timestamptz created_at
        timestamptz updated_at
    }
    warehouses |o--o{ documents : "main warehouse"
    warehouses |o--o{ documents : "transfer destination"
    warehouses ||--o{ stock_balances : holds
    warehouses ||--o{ stock_movements : records
    warehouses ||--o{ warehouse_tasks : hosts
```

PK means primary key. UK means unique. The circles mark optional relationships,
the single bars mean one, and the fork means many. Both document links are shown
so a transfer can refer to two different warehouses.
