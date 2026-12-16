# PRD: Product units — NestJS + PostgreSQL rewrite

Status: draft. Companion to [products-prd.md](products-prd.md). Scope: structure and database only (no UI).

See the [product catalog data model diagram](images/product-catalog-barcodes-data-model.png) for the entities, fields, relationships, and symbol legend. The [earlier units-only diagram](images/product-units-data-model.png) is also available.
Barcode associations and scan behavior are described in the [product barcodes PRD](product-barcodes-prd.md).

## 1. Goal

Let one item be counted, bought and sold in several units (piece, box, pallet) while stock is always stored in one base unit.

## 2. Two levels

| Table | Level | Holds |
| --- | --- | --- |
| `units` | Global directory shared by all products | What a unit is: piece, kg, litre, box, pallet |
| `product_units` | Per product | How one item uses a unit: conversion_factor, base flag, dimensions |

```mermaid
erDiagram
    products ||--o{ product_units : has
    units ||--o{ product_units : "used by"
    product_units ||--o{ product_barcodes : has
    products o|--o{ products : "parent of"

    products {
        bigint id PK
        text code UK
        bigint parent_id FK "optional"
        boolean is_folder
        text sku UK "optional"
        text name
        text description "optional"
        boolean is_active
        timestamptz created_at
        timestamptz updated_at
    }

    product_units {
        bigint id PK
        bigint product_id FK
        bigint unit_id FK
        numeric_14_6 conversion_factor
        boolean is_base
        numeric_12_4 weight_kg "optional"
        numeric_10_1 length_mm "optional"
        numeric_10_1 width_mm "optional"
        numeric_10_1 height_mm "optional"
        numeric_14_9 volume_m3 "optional"
        timestamptz created_at
        timestamptz updated_at
    }

    units {
        bigint id PK
        text code UK
        text name UK
        text short_name UK
        timestamptz created_at
        timestamptz updated_at
    }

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

`PK` identifies a row, `FK` points to another row, and `UK` marks a unique value.
The diagram permits zero product units because folders have none; every item has exactly
one base unit and may have additional units. Numeric types use underscores in the diagram:
for example, `numeric_14_6` means `numeric(14,6)`.

## 3. Decisions made

| # | Decision |
| --- | --- |
| U1 | `units` is a seeded table, not a hardcoded enum. New units need no deploy. |
| U2 | `units` gets a `code` column from UN/CEFACT Recommendation 20 (`C62` piece, `KGM` kilogram, `LTR` litre, `MTR` metre, `BX` box, `PF` pallet) next to the existing `name` and `short_name`. |
| U3 | Every item has exactly one base unit. It is the smallest unit stocked and counted. |
| U4 | Packaging units have a numeric `conversion_factor`: how many base units are in one of this unit. |
| U5 | A `conversion_factor` always points to the base unit, never to another packaging unit. No conversion chains. |
| U6 | Stock is stored only in the base unit. Documents may enter quantities in any packaging unit and the service converts. |
| U7 | Dimensions (weight, volume, length, width, height) belong to the `product_units` row. |
| U8 | The foreign key goes `product_units.product_id` to `products.id`. `products` has no column pointing to `product_units`. |
| U9 | The base unit is the `product_units` row with `is_base = true`. It is derived, not stored on `products`. |
| U10 | A `product_units` row belongs to one product. Sharing happens in `units`: many products use the same `units` row, each with its own `product_units` row. |
| U11 | Creating an item creates its base row in the same transaction. Folders have no `product_units`. |
| U12 | The base unit is a free choice: any row in `units` can be the base of any product. No `can_be_base` restriction. |
| U13 | No default purchase or sale unit for now. A document line must always name its unit explicitly (mandatory field). Defaults may be introduced later. |
| U14 | `volume` is stored and optional. If it is empty and length, width and height are all set, the service computes it. An explicitly entered volume is kept (irregular goods, liquids). |
| U15 | Fixed measurement units, written into column names (no per-row unit): weight in kilograms, length, width and height in millimetres, volume in cubic metres. |
| U16 | A document line references `product_unit_id` (one foreign key to `product_units`). The line also stores snapshots: `quantity` as entered, `conversion_factor` at that moment, and `base_quantity` (quantity × conversion_factor). |
| U17 | A `conversion_factor` cannot be edited once any document line uses its `product_units` row. A mistake is fixed by adding a new row. |
| U18 | The conversion field is named `conversion_factor` (direction: base units per one of this unit). |
| U19 | `conversion_factor` is `numeric(14,6)`. A document line is rejected when `base_quantity` is not exact at 3 decimals (the stock scale). No silent rounding; the user enters the quantity in the base unit instead. |

## 4. Entity: `units`

| Field | Type | Null | Notes |
| --- | --- | --- | --- |
| `id` | bigint identity | no | PK |
| `entity_code` | text | no | Generated UM code under the [entity code standard](entity-codes-standard.md) |
| `code` | text | no | unique, UN/CEFACT Rec. 20 code |
| `name` | text | no | unique |
| `short_name` | text | no | unique |
| `created_at`, `updated_at` | timestamptz | no | |

## 5. Entity: `product_units`

| Field | Type | Null | Notes |
| --- | --- | --- | --- |
| `id` | bigint identity | no | PK |
| `product_id` | bigint, FK to `products.id` | no | item only |
| `unit_id` | bigint, FK to `units.id` | no | |
| `conversion_factor` | numeric(14,6) | no | greater than 0; number of base units in one of this unit; fractions allowed (0.5 kg pack) |
| `is_base` | boolean | no | |
| `weight_kg` | numeric(12,4) | yes | not negative |
| `length_mm`, `width_mm`, `height_mm` | numeric(10,1) | yes | not negative |
| `volume_m3` | numeric(14,9) | yes | not negative; computed as `length_mm * width_mm * height_mm / 1e9` when empty and all three dimensions are set |
| `created_at`, `updated_at` | timestamptz | no | |

### Constraints

- `UNIQUE (product_id, unit_id)`.
- One base row per item: `CREATE UNIQUE INDEX one_base_unit_per_product ON product_units (product_id) WHERE is_base;`
- `CHECK (NOT is_base OR conversion_factor = 1)`.
- `CHECK (conversion_factor > 0)`.
- `product_id` must reference a row with `is_folder = false` (service or trigger).
- Optional: a deferred constraint trigger rejects an item without a base row at commit.

## 6. Example

Units directory: piece, box.

| Product | `product_units` row | Points to `units` |
| --- | --- | --- |
| Water | piece, conversion_factor 1, base | piece |
| Water | box, conversion_factor 12 | box |
| Juice | piece, conversion_factor 1, base | piece (shared) |
| Juice | box, conversion_factor 6 | box (shared) |
| Flour | kg, conversion_factor 1, base | kg |

Receiving 5 boxes of water stores 5 × 12 = 60 pieces. Converting back: 60 ÷ 12 = 5 boxes.

## 7. Rules

- Quantity in base units = quantity entered × `conversion_factor`.
- The base unit does not change after the first stock movement for the item.
- A `product_units` row cannot be deleted once documents or stock reference it.
- Stock quantities have 3 decimals (`numeric(14,3)`). A line whose `base_quantity` is not exact at 3 decimals is rejected.
- Amounts and quantities are decimals, never JavaScript `number`.

## Permissions

Follow the [permissions standard](permissions-standard.md). All six initial
roles can read the shared `units` directory; only administrators can create,
update, or delete units, subject to business rules. Product-unit assignments
follow product access: creating the required base unit with a product uses
`products.create`; later changes use `products.update`. Directors, managers,
and administrators can make those changes. Conversion and reference rules
continue to apply.

## 8. Supplier products

`supplier_products.product_unit_id` can reference an existing unit of the
matched product. For example, a supplier selling water by the box uses
the water box row above. That row alone stores the factor of 12.
If the product changes, clear the old unit or select one for the new product.

## 9. Postponed

- `allows_fraction` boolean on `units` (false for piece, box, pallet; true for metre, kg, litre) so documents refuse 0.5 pieces. Revisit later.
- Default purchase and sale unit flags (see U13).
