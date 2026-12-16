# Permissions standard for rewrite PRDs

Status: draft. The first iteration uses roles and permissions defined in code,
with user role assignments stored in the database. Start with the simple
boundaries below and add finer permissions when a real workflow needs them.
The role list, grants, and open points below still need decisions. This document
describes the NestJS rewrite, not a change to the running application.

## Standard

A permission allows an action. A role groups permissions assigned to users.
Use lowercase plural resource names and an action, separated by a dot:

| Action | Meaning |
| --- | --- |
| `<resource>.read` | List and view records, subject to access restrictions. |
| `<resource>.create` | Create a record. |
| `<resource>.update` | Change a record. Deactivation is included unless a PRD specifies otherwise. |
| `<resource>.delete` | Request permanent deletion, subject to business rules. |

Define permissions for supported operations only. Add an action such as `post`,
`cancel`, or `link` when a workflow needs separate control. Permissions do not
imply one another: a role that needs to read and update needs both grants.
Permissions do not override record state, reference constraints, or other
business rules. Roles and their grants must be explicit; deny access by default.

## Activation convention

When an entity can be activated and deactivated, store that choice in a
boolean column named `is_active`. True means active and false means inactive.
Each entity PRD defines its default and the effect of deactivation. Use
`status` for workflows with distinct stages, such as draft, posted and
cancelled. Entities without an activation workflow do not need an activity flag.

## Implementation principles

- Check permission codes in application code, rather than role names. For
  example, check `products.update`, not whether the user is a manager. This
  allows role grants to change without changing product code.
- A user may have multiple roles. Their effective permissions are the combined
  grants from those roles. A role that needs read and update gets both explicitly.
- A permission grants an action only within any applicable record restrictions.
  For example, file access depends on the visibility rules below.
  Business rules are checked separately after authorization.
- Use clear labels in a future administration interface, such as “Edit
  products” for `products.update`. The interface and role grants are not yet
  specified.
- Define the available roles, permission codes, and default role grants together
  in application code. Store each user's role assignments in the database.
  The first iteration does not offer custom roles or grant editing in the UI.

These principles are informed by Drupal's roles, permissions, and entity access
checks. The rewrite uses its own simpler naming and storage design; it does not
implement Drupal's full access system. See the [Drupal 11 Entity API](https://api.drupal.org/api/drupal/core%21lib%21Drupal%21Core%21Entity%21entity.api.php/group/entity_api/11.x)
and [route access requirements](https://www.drupal.org/docs/drupal-apis/routing-system/structure-of-routes).

## First-iteration storage and access flow

```mermaid
erDiagram
    users ||--o{ user_roles : has
    users {
        bigint id PK
        text email UK
    }
    user_roles {
        bigint user_id PK,FK
        text role_code PK
    }
```

This is a conceptual schema. `user_roles` holds a unique user and role pair;
`user_id` references the user. Validate `role_code` against the roles in code
when assigning it: a database foreign key cannot validate a code defined only
in application code. The final user fields and migration remain to be designed.

## Initial roles and first administrator

Every signed-in user automatically has the `authenticated` base role. It grants
personal account access only, with no business-data access. New registrations
receive no business role automatically. The own-account actions and open design
questions are recorded in the [users PRD](users-prd.md).
Users can edit their own personal settings. Administrators manage global
application settings and can edit any user's personal settings; see the
[settings PRD](settings-prd.md) for the boundaries and open permission details.

The initial business roles come from the [workflow mind map](../domain-model/business-workflow-mindmap.html):
`director`, `manager`, `accountant`, `warehouse`, and `driver`. Add a separate
`administrator` role for system administration. The administrator receives all
defined permissions, including access to restricted business areas, through the
normal permission checks. One user may have multiple roles. Business-role grants
remain to be decided except where confirmed below.

The first release uses one shared `warehouse` role. Its permitted actions
apply across all warehouses. See the [warehouses PRD](warehouses-prd.md).

Following Drupal's first-account idea, the proposed installation flow creates a
first administrator account with user ID 1 and assigns it `administrator`.
Reserve ID 1 for this account and create it before ordinary users; never reuse
that ID. Bootstrap must be an explicit, controlled, one-time operation that
fails safely if an account already occupies ID 1. Credentials must be supplied
securely for the environment, not hardcoded or taken from demo data.

Drupal's user 1 normally has a special all-permissions policy independent of
roles, which can be disabled; its installer also assigns existing administrator
roles. In this rewrite, user 1 has no independent permission bypass: access is
granted through assigned roles and checked in the same way as for every other
user. Removing the administrator role removes its grants unless another assigned
role grants them. Authentication, account status, audit logging, record
restrictions, and accounting business rules still apply. Define protection and
recovery for the first account before implementation. Use named individual
administrator accounts for routine work. Use a separate server-side utility
module for the one-time setup command and a separate recovery command; its
proposed name is `admin-tools`. Limit execution to authorized server operators,
record the action, and define the exact recovery behavior before implementation.

Sources: [Drupal user 1](https://www.drupal.org/docs/user_guide/en/user-admin-account.html),
[installer role assignment](https://www.drupal.org/node/3443437), and
[superuser policy](https://www.drupal.org/docs/administering-a-drupal-site/security-in-drupal/securing-the-admin-super-user-1).

For a request, load the user's assigned roles, combine their grants from the
code-defined role mapping, and check the required permission. Apply relevant
record restrictions and business rules before performing the operation. For
example, changing a barcode checks `products.update` and the applicable product
rules. A missing permission denies the request.

Adding a permission such as `documents.post` requires code for the permission,
its role grants, and the action's access check. Changing role grants requires
a code change and deployment. When custom roles or editable grants are needed,
design database storage and migrate existing assignments; do not silently
overwrite administrator changes. The running Python application's seeding
behavior is separate from this proposed rewrite design.

Use a business resource as the permission boundary, not a database table by
default. Give a related entity its own permissions when users need to manage it
independently. Record the reason and operation mapping in the PRD.

## Starting boundaries for current drafts

| Entity | Proposed permission boundary | Reason and open points |
| --- | --- | --- |
| `partners` (folders and partners) | `partners` | [Partner permissions](partners-prd.md#permissions) cover create, read, update and delete. |
| `products` (folders and items) | `products` | Both are managed in the catalog. Deletion rules are still open in the products PRD. |
| `product_units` | `products` | A unit assignment belongs to one product. Creating the base assignment as part of product creation uses `products.create`; later changes use `products.update`. Reference and conversion rules still apply. |
| `product_barcodes` | `products` | A barcode association belongs to a product unit. Later add, edit, or remove operations use `products.update`; lookup uses `products.read`. This follows the barcode PRD's catalog-editor rule. |
| `units` | `units` | The shared directory affects many products and can be maintained independently. Assigning an existing unit to a product uses product access; the workflow must also allow reading the unit directory. |
| `supplier_products` | `products` | Matched and unmatched supplier products share catalog permissions. No separate `supplier_products.*` grants. |
| `files` | `files` | Shared uploads have their own lifecycle. Upload uses `files.create`; metadata and content access use `files.read`, subject to the file visibility rules below. File deletion is unavailable in the first version. |
| `file_links` | Target record's update permission plus `files.read` | Linking and unlinking use the same permissions. For example, linking a visible file to a product needs `products.update` and `files.read`. Add a separate link permission later only if needed. |

For product-unit and barcode changes, removing a child is an update to the
product, not a grant of `products.delete`. A child operation must also meet its
own business rules. No separate `product_units` or `product_barcodes` grants are
proposed initially. Product creation must not require a separate update grant
just to create its mandatory base unit.

Viewing supplier mappings requires `products.read`. Adding, editing, deactivating,
reactivating or permanently deleting a supplier product requires `products.update`.
Block deletion if any record still references it, including historical records.
Any additional supplier access checks
and the incoming-order workflow remain open.
File access must still respect the visibility policy; `files.read`
alone does not settle which files a user can see.

## Initial role grants

Directors and administrators receive `audit_entries.read` for the company-wide
log summaries and business descriptions. Only administrators also receive
`audit_entries.read_diagnostics` for diagnostic previews and full technical
details. See the [audit log permissions](audit-log-prd.md#permissions).

All business roles and the administrator receive `currencies.read`. Only
the administrator receives `currencies.create`, `currencies.update` and
`currencies.delete`. The [currency history rules](currencies-prd.md#directory-and-history)
apply. For exchange rates, managers can view, accountants can view and enter,
directors can view and edit, and administrators can do all three. See the
[exchange rate permissions](exchange-rates-prd.md#permissions).

All business roles can read the warehouse directory. Administrators,
directors and managers can create, edit, close and reopen warehouses.
Only administrators can permanently delete an unused warehouse.
See the [warehouse permissions and reference rules](warehouses-prd.md#permissions).

Confirmed decisions: the administrator has all defined permissions, maintains
the shared units directory, and may permanently delete products when business
rules permit it. Accountants may upload files. File deletion is not supported
in the first version. Administrator permissions do not bypass business rules.

The following are the agreed initial grants for these resources:

| Role | Products, product units, barcodes and supplier mappings | Shared units | Files | Partners and folders |
| --- | --- | --- | --- | --- |
| `administrator` | Read, create, update, eligible delete | Read, create, update, eligible delete | Read, upload, update metadata | Read, create, update, eligible delete |
| `director` | Read, create, update | Read | Read, upload | Read, create, update |
| `manager` | Read, create, update | Read | Read, upload | Read, create, update |
| `accountant` | Read | Read | Read, upload | Read, create, update |
| `warehouse` | Read | Read | Read | Read |
| `driver` | Read | Read | Read | Read |

File read is subject to the file visibility policy below. Linking or
unlinking also requires update permission on the target record. The mind map
requires warehouse staff to see no prices or costs and drivers to see selling
prices but not costs or margins. Director and manager can see cost and margin;
accountant can see cost and selling price but not margin initially. Price and cost belong
to a future pricing module, and restrictions must also apply to API responses,
reports and downloads. Multiple roles combine their grants.

### File visibility

A user with `files.read` may access a file linked to at least one record they
can read, even if other linked records are inaccessible. This applies to images
and other file types, in lists, previews, and downloads. Do not reveal
inaccessible records or their link metadata. Attaching a confidential file to a
record makes it available to users who can read that record and have
`files.read`.

An unlinked file is visible to its uploader and administrators, subject to
`files.read`. Store the uploader's user ID. Once the file has a link, apply the
linked-record rule. This also applies when the last link is removed.

## PRD permission section

Each new PRD should include a **Permissions** section with:

1. The business resources and their permission boundaries, including any child
   records covered by a parent resource.
2. The supported operations, exact permission codes, and any extra actions.
3. Which role gets each permission, or a clearly marked open decision. Do not
   assume all roles or all actions are appropriate for every entity.
4. Record-level restrictions and related-resource checks, including what users
   can see in lists, details, searches, and downloads where applicable.
5. Business restrictions that still apply after authorization, such as preventing
   deletion of referenced records. State whether deactivate and delete differ.
6. Any unresolved access decisions and examples of allowed and denied actions.

The server enforces permissions and record-level restrictions for every
operation. The interface may hide unavailable actions but is not the security
boundary. Add authorization tests for allowed and denied operations, including
relevant record restrictions. For existing databases, plan permission and role
grant changes as part of the migration, not only the fresh-install seed.
