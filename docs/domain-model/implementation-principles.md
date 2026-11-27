# Parallel Product, UX & Workflow Design Principles

> **Purpose:** Captures (1) mandatory software/UX requirements surfaced during business-workflow design, and (2) distilled workflow-design & collaboration rules ("self-improvements") so every subsequent stage session (`Stage 2`–`Stage 6`) stays sharp while [target-business-workflow.md](./target-business-workflow.md) remains strictly focused on pure business contours.
> **Last Updated:** 2026-11-27

---

## 1. Mandatory Product & UX Implementation Requirements (`P1`–`P5`)

| ID | Principle | Status | Requirement & Definition of Done |
| --- | --- | :---: | --- |
| **P1** | **Mandatory Living Visual Help (*Обязательная визуальная справка*)** | **LOCKED** | Every screen and workflow in the redesigned program **must** ship with built-in **visual user help** (interactive visual flow guides, step-by-step diagrams, contextual screen walkthroughs showing *where you are in the workflow* and *what to do next*) so regular and substitute staff can operate without verbal hand-holding. **Maintenance rule:** Visual help is part of the Definition of Done — any feature or workflow change must update its corresponding visual help at the same time so it never goes stale. |
| **P2** | **Contextual Category Picker Help & Examples (*Подсказки по выбору статей расходов и причин*)** | **LOCKED** | Whenever an employee selects an **Expense Item** or **Loss Reason Code**, the UI must display plain-language **"When to Pick This"** examples and warnings right inside the selector (e.g., distinguishing *Purchasing Trip Gasoline* → `LANDED_COST` vs. *Customer Delivery Gasoline* → `OPERATING_EXPENSE`) so a brand-new or substitute employee never guesses which item to choose. |
| **P3** | **Visual Explanation & Bilingual Rule Standard (*Стандарт схем и двуязычных правил*)** | **LOCKED** | Never use ASCII box/tree text sketches. Use **Interactive HTML Cards + Structured Tables** for multi-part/complex flows, and **Mermaid Flowcharts** for simple flows (strictly `<= 3` horizontal blocks; switch to vertical `flowchart TD` whenever exceeding 3 blocks). Inside every Mind Map **`Rule (Правило)`** box, always show the **English explanation first, followed directly by its Russian translation**. |
| **P4** | **Dual Stock View (`Plain List` ↔ `Category Tree`) & Pack-Multiplier Entry Helper (*Два режима остатков и быстрый ввод упаковками*)** | **LOCKED** | **(1) Dual Stock View:** Product `Category` must be optional (`null` allowed), and Live Shelf Stock / Catalog screens must let users toggle in 1 click between a **Plain Product List** (`Product Name → Warehouse Stock`) and the **Hierarchical Category Tree** (with uncategorized items grouped cleanly under `Uncategorized`). **(2) Pack-to-Base Input (`G16`):** Whenever a product defines `Units per Box/Pack`, quantity inputs on POs, Receiving, Picking, and Thursday Recounts must let staff type `boxes + pieces` and display the exact converted Base Unit total inline (enforcing integers on discrete units and decimals `0.001` only on `kg`/`L`). |
| **P5** | **Itemized PO-Batch & Expense Cost Explainability (*Прозрачная расшифровка себестоимости партий по статьям расходов*)** | **LOCKED** | Never present `Landed Cost` as an opaque blended number. Wherever Office/CEO inspects product cost (`Live Shelf Stock` or `Stage 3` Pricing), expanding a product must display its open **`Purchase Order` batches** (`PO #`, date, supplier, remaining qty) and the **exact itemized `LANDED_COST` Expense Categories / Items** (`Raw Purchase Cost` + each `LANDED_COST` expense line = `Final Batch Landed Cost` in `USD`), dynamically driven by the Expense Category Tree's `Cost Behavior` option (`G17`, zero hardcoded expense rules). |

---

## 2. Workflow Design Self-Improvements — Lessons from Stage 1 (`S1`–`S6`)

Future workflow chats (`Stage 2` through `Stage 6`) MUST read and apply these lessons from the start:

1. **`S1` — Same Document, Evolving Stages (Zero Extra Document Clutter):**
   * For a 7-person company, **never** default to corporate ERP proliferation (spawning separate child documents for every minor step). First check whether the same business document can progressively unlock fields/sections across stages while writing separate immutable ledger entries under the hood (as we did with `Purchasing Trip` and `Supplier Order` in `G11`).
2. **`S2` — Two-Column Simplicity Over Intermediate Columns:**
   * Do not invent extra line-level columns (such as an intermediate `Slip Qty` between `Plan Qty` and `Fact Qty`) unless strictly necessary. Keep line items to **`Plan` and `Fact`** (`G12`) and handle cash/payment differences in the document footer.
3. **`S3` — Extensible Option Lists Over Rigid Boolean Flags:**
   * Whenever a business setting looks like a `true/false` checkbox (e.g., *"affects landed cost?"*), model it instead as an **extensible option list** (`immutable code` + `editable title`, e.g., `LANDED_COST` | `OPERATING_EXPENSE` | `NON_OPERATING`) so future behaviors (`PREPAID_MULTI_MONTH`, `ROUTE_SELLING_COST`) plug in without schema rewrites (`G13`).
4. **`S4` — Plain Business English Over Jargon Acronyms + Upfront Numerical Examples:**
   * Avoid awkward finance shorthand in UI/diagram labels — write **`Currency Exchange`**, not `FX`. Whenever introducing Western accounting terms (`Operating Expense / OPEX`, `Non-Operating`, `Prepaid`, `Landed Cost`, `AR/AP`), proactively explain them in plain language using **one consistent numerical example** from this wholesale business before asking for a decision.
5. **`S5` — Pre-Seed Real Default Items With New-Hire Onboarding Hints:**
   * Do not leave category trees as empty abstract shells. Propose concrete default folders and items matching daily PMR/Moldova reality (electricity, warehouse rent, buying-trip gasoline vs. customer-delivery gasoline, lunches, mobile, internet) paired with explicit **"When to Pick This"** instructions for new/substitute staff.
6. **`S6` — One Stage Per Chat, Persisted Continuously to Repo:**
   * Review one workflow stage deeply per chat session. Lock each agreed decision (`G#`) immediately into `target-business-workflow.md`, `glossary.md`, `implementation-principles.md`, and `business-workflow-mindmap.html` (plus inline chat mind map previews) so the next stage's chat starts from clean, self-contained repository state.

---

## 3. Workflow Design Self-Improvements — Lessons from Stage 2 (`S7`–`S12`)

Future workflow chats (`Stage 3` through `Stage 6`) MUST apply these corrections surfaced during Stage 2:

1. **`S7` — Quarantine Exceptions on the Same Document Without Blocking the 95% Happy Path:**
   * When occasional physical exceptions occur (e.g., a supplier sends the wrong SKU on a truck), never freeze the entire shipment. Let matched lines go live immediately while isolating unexpected lines as `ON_HOLD` right on the **same document** (`G14`).
2. **`S8` — Separate Clean Inner Master Data From Flat External Counterparty Catalogs:**
   * Never pollute internal catalogs with vendor-specific or foreign-language names, and never force flat vendor price lists into internal category trees. Keep a **Flat External Supplier Catalog** mapped `N → 1` to the clean **Inner Product Catalog** (`G19`).
3. **`S9` — Visual Guided Operations Over Corporate "Blind" Friction for Small Teams:**
   * *Correction learned:* Don't default to corporate anti-fraud "blind counts" in a 7-person hands-on company where hiding `Book Qty` forces walking back to recount a shelf twice. Show `Plan Qty` during receiving (`G14`) and `Book Qty` during visual Thursday recounts (`G18`) while keeping money sums hidden from Warehouse, and resolve shortages, surpluses, found items, and flavor swaps (*пересорт*) inside **one simple document**.
4. **`S10` — Never Force Mandatory Hierarchies; Always Offer a Plain Flat List Alongside Trees:**
   * *Correction learned:* Don't assume every screen must force items into a `Category Tree`. Treat folders/trees as an **optional grouping & roll-up view** paired with a zero-friction **Plain Flat List (`Entity → Value`, category optional)** so daily lookups and new-item entry stay effortless (`G16`).
5. **`S11` — Traceable Per-Source Layers (*Себестоимость по партиям*) Over Opaque Blended Averages:**
   * *Correction learned:* Don't recommend blended Moving Averages over per-PO batch costing just because textbooks call averages "simpler." Wholesale owners want to see **exact cost per Purchase Order batch** and **which exact `LANDED_COST` Expense Categories built that cost** (`G17`) — while automating `FIFO` deduction behind the scenes so warehouse staff still have zero extra clicks.
6. **`S12` — One Crisp Domain Concept Per Question (Never Bundle "Kitchen-Sink Helpers"):**
   * *Correction learned:* Bundling 2–3 loosely related field ideas (*Romanian names*, *rack zones*, *default folders*) under a vague umbrella title like *"Catalog Helpers"* makes the question unclear. Propose **one distinct domain concept per decision**, strip speculative extras (like rack bin codes in a small warehouse) unless real pain demands them, and model clean domain structures rather than ad-hoc helper fields.
