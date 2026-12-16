# PRD: Product barcodes — NestJS + PostgreSQL rewrite

Status: draft. Companion to [product-units-prd.md](product-units-prd.md).

See the [complete data model and legend](images/product-catalog-barcodes-data-model.png).

## Goal

Allow each product unit to have multiple barcode values. A scanned value can
identify more than one product unit; the operator chooses when there is more
than one match.

**GTIN** means **Global Trade Item Number**. It is a GS1 product identifier
used to identify a trade item, such as a single product or a particular package
size, across businesses. A barcode is a scannable symbol that can contain a
GTIN; the GTIN is the identifier, not the symbol itself.

Website and promotional QR codes are out of scope. This draft covers codes
used to identify product units. Parsing structured GS1 QR codes to extract
identifiers is postponed; it can be added when needed.

## Structure

```mermaid
erDiagram
    products ||--o{ product_units : has
    product_units ||--o{ product_barcodes : has

    product_barcodes {
        bigint id PK
        bigint product_unit_id FK
        text value
        text identifier_type
        text barcode_format "optional"
        timestamptz created_at
        timestamptz updated_at
    }
```

| Field | Type | Null | Notes |
| --- | --- | --- | --- |
| `id` | bigint identity | no | Primary key |
| `product_unit_id` | bigint, FK to `product_units.id` | no | The product unit identified by the barcode |
| `value` | text | no | Scanned value; preserve leading zeros |
| `identifier_type` | text | no | `gtin` or `custom`; describes the meaning of the value |
| `barcode_format` | text | yes | Physical format, such as EAN-13, UPC-A, Code 128, QR Code or Data Matrix; unknown when not supplied |
| `created_at`, `updated_at` | timestamptz | no | |

## Rules

- A product unit may have zero or many different barcode values.
- The same value cannot be added twice to the same product unit: `UNIQUE (product_unit_id, value)`.
- The same value may be assigned to different product units, including units belonging to different products.
- Index `value` for lookup. Do not make it globally unique.
- Barcodes belong to item units; folders do not have product units or barcodes.

## Matching and validation

- The operator identifies each value as a GTIN or a custom code. The value type describes the data; the optional barcode format describes the printed symbol.
- Preserve the entered value as text. Custom codes match the exact text, including leading zeros.
- A GTIN must contain only digits, have a supported length of 8, 12, 13 or 14 digits, and have a valid GS1 check digit. A valid check digit confirms the number's structure, not that it was assigned to this product.
- Compare GTINs using a 14-digit representation padded with leading zeros, while preserving the entered value. Normalize only values identified as GTINs; do not normalize custom codes.
- When adding a GTIN that is already assigned to another product unit, warn the catalog editor and allow the association after confirmation. Continue to prevent the same value from being added twice to the same product unit.
- Search all applicable matches, including both GTIN and custom-code records. If the scan matches more than one product unit, show the selection window; do not silently prefer one type.
- Determine GTIN matching from reliable scan format information or an explicitly selected GTIN interpretation. Do not assume every numeric custom code is a GTIN. When the scan type is unknown, preserve exact custom matches and do not discard other applicable matches.

## Scan flow

- **One match:** select the matching product unit.
- **Multiple matches:** open a selection window. Show the product name, unit and conversion factor so the operator can choose. Do not select a match automatically.
- **No matches:** open a window to create a barcode association, with the scanned value prefilled. If the product and unit are already known from the workflow, preselect them; otherwise the operator selects the product and unit. Save the association only after the operator confirms.

Only users with permission to edit the product catalog may create barcode associations.
Other users may scan codes and select existing matches, but cannot save a new association.
When no match is found, tell those users they need a catalog editor to add it.

These scan interactions describe the intended future workflow; screen design is not part of this draft.

## Permissions

Follow the [permissions standard](permissions-standard.md). Barcode lookup
uses `products.read`; adding, editing, or removing an association uses
`products.update`. All six initial roles can look up barcodes; administrators,
directors, and managers can maintain associations. Product and barcode business
rules still apply.

## Postponed

- Parsing structured GS1 QR codes and extracting product identifiers.
