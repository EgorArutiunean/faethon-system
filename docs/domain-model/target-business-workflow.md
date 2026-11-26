# Target Business Workflow & Architecture Decision Log

> **Scope:** Pure business workflow for the redesigned wholesale distribution system (AI, OCR, scanners, and external tooling intentionally excluded).
> **Source Discovery Doc:** [Domain Discovery: Core Business Contours & Edge Cases](https://docs.google.com/document/d/1x8CQ_ZssT7Lwyd8HaBjf-H4yIh3UaV5h/edit)
> **Terminology Reference:** [glossary.md](./glossary.md)
> **Interactive Mind Map (Standalone HTML):** [business-workflow-mindmap.html](./business-workflow-mindmap.html)
> **Last Updated:** 2026-11-25

---

## 1. Core Model: Closed Wholesale Loop (Dual Contours)

The business operates as a single closed loop running on two parallel ledgers:
1. **Quantitative / Goods Contour (*Складской контур*):** Physical product quantities moving from supplier orders → warehouse receiving → weekly Thursday recounts → order picking → route delivery → returns/write-offs.
2. **Financial / Cash Contour (*Финансовый контур*):** Cash rotating from office cash desk → driver purchasing advances → supplier payments & trip expenses → customer route collections → end-of-day reconciliation back to the office cash desk.

### The 6 Workflow Stages
1. **Buying & Trip (*Закупка и рейс*):** `1 supplier = 1 Purchase Order` (local PMR & Chișinău); office issues physical **Cash Advance (*Под отчёт*)** to driver; driver returns goods, supplier slips, trip expenses, and leftover cash (**Trip Settlement / *Авансовый отчёт***).
2. **Warehouse Receiving & Stock (*Поступление и склад*):** Physical receiving against PO; discrepancies recorded; full physical recount every Thursday (*переучёт*).
3. **Pricing & Margin (*Ценообразование*):** Single base selling price per item (no per-client price lists); non-uniform market-driven markups (~5% prestige items vs. high-margin staples); exceptions = client `%` discounts and employee purchases at raw purchase price (*по стоимости закупки*).
4. **Cyclical Calling (*Прозвон клиентов*):** Fixed weekly route cadence (Mon/Thu: Dubăsari + City; Tue/Fri: Slobozia + City; Sat: Tiraspol City). ~50% place orders (creating a Sales Invoice), ~50% decline/callback in 2–7 days.
5. **Picking & Route Delivery (*Сборка и развозка*):** Warehouse picks orders (shortages trigger invoice adjustment or client substitution); drivers deliver on route, deduct breakage/refusals on client paper copy, log net cash & deductions on **Route Sheet (*Путевой бланк*)**.
6. **Cash Desk & Reconciliation (*Касса и сверка*):** End-of-day route handover reconciles route sheet, applies final stock/invoice adjustments, deposits cash into office cash desk, and locks invoice quantities.

---

## 2. Organization Structure & Future Roles/Permissions (7 Staff)

| Occupation | Headcount | Operational Scope | Financial / Price Visibility |
| --- | :---: | --- | --- |
| **CEO / Director** | 1 | Full access; shares daily office tasks; approves write-offs (*списания*) and unlocks closed documents. | Full (cost, price, margin) |
| **Manager** | 1 | Primary owner of supplier orders, pricing, daily client calls, and sales invoices; can cover cash/reconciliation (audit-logged). | Full (cost, price, margin) |
| **Accountant** | 1 | Primary owner of cash advances (*под отчёт*), trip settlement, and end-of-day reconciliation (*сверка*); can cover office calls/orders (audit-logged). | Full (cost, price, margin) |
| **Warehouse** | 2 | Physical receiving (*приёмка*), order picking (*сборка*), reporting picking shortages, Thursday physical recount. | **Quantities only** (no costs or prices) |
| **Drivers** | 2 | Supplier pickup trips, customer route delivery (*развозка*), on-site breakage/refusal logging on route sheet, cash collection. | **Selling price & invoice totals only** (no purchase costs or margins) |

**Office Overlap Rule:** Because CEO, Manager, and Accountant execute the same basic office tasks in a 7-person company, daily operational permissions stay flexible while **every action records who performed it** (*audit trail*). Tighter locks (e.g., CEO-only unlock or Accountant-only shift close) can be enabled later without changing the workflow.

---

## 3. Workflow Decision Log (`G1`–`G8`)

| ID | Area | Status | Agreed Decision |
| --- | --- | :---: | --- |
| **G1** | **Invoice Lock vs. Credit (*Отсрочка*)** | **DECIDED** | Lock **invoice quantities** at end-of-day **Reconciliation (*Сверка*)**. Track payment separately with fixed Payment Statuses: `Unpaid` (*Не оплачена*), `Partially Paid` (*Частично оплачена*), `Paid` (*Оплачена*). |
| **G2** | **Breakage (*Брак*) vs. Client Refusal (*Отказ*)** | **DECIDED** | Split every on-site delivery deduction into two explicit outcomes at reconciliation: **Returned to Stock (*Возврат на склад*)** (undamaged goods back into inventory) vs. **Damaged / Write-Off (*Списание брака*)** (goods lost and booked to expense). |
| **G3** | **Unfulfilled PO Lines (*Незакрытые позиции*)** | **DECIDED** | Use **Plan vs. Fact Purchase Orders**: freeze original `Desired / Plan` qty on the PO for demand & supplier fill-rate statistics, record `Fact / Received` on arrival, Close Short by default, with an optional action to copy missing items to a **Reorder List (*Список к дозаказу*)**. |
| **G4** | **Trip Expenses (*Командировочные*) & Landed Cost (*Себестоимость*)** | **DECIDED** | Model expenses using a true **Category Tree** (*Дерево категорий*, parent → child hierarchy) so selecting any parent category in reports automatically rolls up all subcategories and items underneath it (reused across expenses, products, losses, and routes). Support a per-category / per-expense flag to **Apply to Landed Cost (*Включать в себестоимость*)** while keeping others in pure operating overhead. |
| **G5** | **Mixed Counterparties (*Клиент-поставщик*)** | **DECIDED** | Track Supplier (*AP*) and Client (*AR*) balances separately and support an explicit **Balance Offset (*Взаимозачёт*)** operation to net mutual debts without moving physical cash. |
| **G6** | **Cost-Spike Alert & Margin Floor** | **DECIDED** | **Price Review Queue + Soft Warning** (Employee purchases at raw cost exempt). Dedicated price-review ruleset supporting **two triggers**: (1) **Manual** on-demand review by office, and (2) **Automatic** via scheduled job (cron) and document events (on Goods Receipt cost change and on Sales Invoice create/save). |
| **G7** | **Inventory Loss Reason Codes** | **DECIDED** | Required 1-click **Predefined Reason Code** on every stock write-off/variance (`SUPPLIER_SHORT`, `TRANSIT_BREAKAGE`, `WAREHOUSE_SHORTAGE`, `EXPIRED_SPOILED`, `RECOUNT_ADJUSTMENT`). Each reason has an **immutable system `code`** (never changes, keeping reports/rules stable) and an **editable `title`** (renamable by the business), organized in the same **Category Tree** so reports roll up parent → child automatically. |
| **G8** | **Daily Call-List Statuses & Task Entity** | **DECIDED** | Model each call item as a first-class **Task (*Задача*)** with `title`, `description`, **references/links to related entities & documents** (Sales Invoice, Purchase Order, Counterparty, and chained/related Tasks — task-to-task linking to be detailed later), 4 predefined call statuses with **immutable `code` + editable `title`** (`ORDERED`, `CALLBACK`, `NO_ANSWER`, `DECLINED`), and an automatic **Missed-Cycle Alert** when an active client skips `2+` consecutive cycles. |

---

## 4. Open Operational Questions to Confirm with Manager (Mom)

1. Confirm whether all Chișinău suppliers strictly follow the `1 supplier = 1 PO` structure.
2. Confirm the exact initial folder/subfolder tree of fixed **Trip Expense** (*командировочные*) and **Operating Overhead** categories.
3. Confirm how she currently tracks which clients have already been called during a shift (to validate `G8`).
