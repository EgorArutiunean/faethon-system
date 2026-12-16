# PRD: Business partners (Контрагенты)

Status: draft.

## Agreed for the first version

- The Business Partners directory follows the [product folder model](products-prd.md#4-entity-products).
  One `partners` table holds folders, subfolders and individual partners.
  Each row explicitly sets `is_folder`. A nullable `parent_id` points to a
  folder in the same table. A null value places the row at the top level.
- Only folders can have children. Reject moves that create a cycle and
  prevent converting a folder with children into a partner.
  Only individual partners can be selected as suppliers or customers.
- Supplier products have no folders or subfolders of their own.
- Purchase documents reference the supplier directly in `partners`.
- Each supplier product requires a `supplier_id` referencing `partners.id`.
  The partner must have `is_supplier = true` and cannot be a folder.
  The optional `product_id` references `products.id` and stays NULL until matched.
  Several supplier products can point to the same catalog item.
  See the [Products PRD, section 7.3](products-prd.md#73-supplier_products-item-only-many1).
- Supplier contracts are out of scope. The business does not use them today.
  There is no contract table, contract selection or contract permission.

## Fields shared by partners and folders

| Field | Type | Rule |
| --- | --- | --- |
| `id` | bigint identity | Internal primary key |
| `code` | text | Generated BP for partners and BF for folders under the [entity code standard](entity-codes-standard.md) |
| `parent_id` | bigint | Optional reference to a folder in `partners` |
| `is_folder` | boolean | Required on creation |
| `name` | text | Required display name |
| `description` | text | Optional |
| `is_active` | boolean | Defaults to true |
| `created_at`, `updated_at` | timestamptz | System timestamps |
| `created_by`, `updated_by` | bigint | User IDs recorded by the system |

## Partner-only fields

| Fields | Type | Rule |
| --- | --- | --- |
| `is_supplier`, `is_customer` | boolean | Set both flags explicitly. Both can be true. |
| `legal_name`, `tax_id`, `registration_number` | text | Optional registration details |
| `country`, `city`, `address`, `legal_address` | text | Optional location and legal address |
| `contact_person`, `phone`, `email`, `website` | text | Optional, one contact per partner |

Folders carry no partner-only details or business roles. Keep one record for
a company that both buys and supplies goods. When migrating, map customer,
supplier and both to the corresponding flags. Keep bank accounts, credit
limits, payment terms, default currency and discounts out of the first version.

## Partner and folder deactivation

A partner is available only when its own `is_active` flag and those of every
parent folder up to the root are true. Deactivating a folder therefore affects
all partners in its nested subfolders.

An unavailable supplier cannot be selected for new purchases. The same applies
to all its supplier products. Check availability without changing the stored
flags on nested folders, partners or supplier products. Reactivating a folder
or supplier restores availability only where all applicable flags are active.
Historical documents remain unchanged.

## Permissions

Apply the [permissions standard](permissions-standard.md) on the server.
Partners and folders share one set of independent permissions.

| Permission | Allowed operations |
| --- | --- |
| `partners.create` | Create a partner or folder. |
| `partners.read` | List, search, view and select visible partners and folders, including lookup by code. |
| `partners.update` | Edit, move, deactivate or reactivate a partner or folder. |
| `partners.delete` | Permanently delete an eligible partner or empty folder. |

A user with read alone can find a supplier but cannot edit it. Deactivation
keeps the record. Block deletion of nonempty folders and partners referenced
by documents, payments or supplier products, even for administrators.
Supplier product mappings remain under `products.read` and `products.update`.
Partner editing alone does not grant access to change mappings.

The authenticated base role grants no partner permissions.

| Role | Partners and folders |
| --- | --- |
| `administrator` | Read, create, update, eligible delete |
| `director` | Read, create, update |
| `manager` | Read, create, update |
| `accountant` | Read, create, update |
| `warehouse` | Read |
| `driver` | Read |

## Postponed

Supplier price lists and their import workflow will be discussed later.

## Open questions

- Can a partner start with both role flags false?
- How should existing partner codes be preserved when assigning BP codes?
- When does mapping a supplier product also require partner access?
