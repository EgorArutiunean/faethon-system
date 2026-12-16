# Entity codes for the Buy Modern rewrite

Use a permanent, searchable code when people need to identify a record.
Keep database relationships on internal IDs. Document numbering is separate.

| Entity | Prefix | Example |
| --- | --- | --- |
| Product | PR | PR000001 |
| Product folder | PF | PF000001 |
| Business partner | BP | BP000001 |
| Business partner folder | BF | BF000001 |
| Supplier product | SP | SP000001 |
| Warehouse | WH | WH000001 |
| Unit of measurement | UM | UM000001 |
| User | US | US000001 |
| File | FL | FL000001 |

Currencies use the ISO 4217 alphabetic code directly, with PRB as the local
code for Рубль ПМР. This serves as the permanent searchable code. See the
[currencies PRD](currencies-prd.md#currency-codes).

## Generation and validation for prefixed codes

- Keep one registry of prefixes and widths in application code. Reserve each
  prefix for one entity type across all modules. Check for duplicate prefixes in tests.
- On creation, take the next value from the prefix's own PostgreSQL sequence,
  starting at 1. Append the number to the two uppercase letters with at least
  six digits. For example, PR999999 is followed by PR1000000. Never truncate.
- Store the result as required, unique text. Use `code` except on `units`,
  where `entity_code` preserves the existing standard unit `code`.
  Supplier codes, product SKUs and barcodes remain separate.
- Validate the prefix against the record type. Users cannot set or change a
  code. Moving or renaming a record leaves its code unchanged. Gaps are fine.
- Code search uses the same access checks as other searches for that entity.
