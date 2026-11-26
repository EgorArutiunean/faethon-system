# Wholesale Trade & Accounting Glossary (Western ERP ↔ Russian / 1C)

Reference mapping between the business workflow terms used in this project, official US / Western ERP & GAAP terms (Acumatica, NetSuite, Odoo, QuickBooks, DSD wholesale), and Russian / 1C trade accounting equivalents.

## Core Terms

| Term Used in Workflow | Official Western / US Term? | How US / Western Systems Use It | Russian / 1C Equivalent | Meaning in This Business |
| --- | --- | --- | --- | --- |
| **Procurement** | Yes (Official) | Standard term for the full buying cycle (*Procure-to-Pay / P2P*: PO → Receipt → Bill → Payment). | Закупки / Снабжение | Buying stock from local PMR and Chișinău suppliers. |
| **Purchase Order (PO)** | Yes (Official) | Formal order sent to a vendor before goods are bought or delivered. | Заказ поставщику | One separate order document per single supplier (`1 supplier = 1 PO`). |
| **Cash Advance** *(Employee Advance)* | Yes (Official) | Balance-sheet current asset (*Advances to Employees*) tracking cash held by staff. | Выдача под отчёт (счёт 71) | Physical cash handed from the office cash desk to a driver before a purchasing trip (e.g. $2,000). |
| **Trip Settlement** | Informal *(Logistics)* | In US accounting, travel costs use an **Expense Report**. For delivery trucks carrying goods and cash, the official wholesale term is **Route Settlement** *(DSD — Direct Store Delivery)*. | Авансовый отчёт / Закрытие рейса | Driver returns from supplier trip and accounts for the cash advance: supplier slips + trip expenses + leftover cash returned to cash desk. |
| **Trip Expenses** | Yes (*Travel & Operating Expenses*) | Categorized operating expenses (fuel, meals, mobile) submitted on an Expense Report. | Командировочные расходы | Fixed-category expenses incurred during a purchasing trip (fuel, meals, mobile communication). |
| **Goods Receipt** *(Receiving)* | Yes (Official) | Warehouse document confirming physical quantities arrived into inventory. | Поступление товара (приёмка) | Warehouse checks delivered goods against supplier slips and records actual received quantities. |
| **Landed Cost** | Yes (Official) | Purchase price plus direct acquisition costs (freight, fuel, customs) allocated into item cost. | Себестоимость (с доп. расходами) | True unit cost of a product if trip/delivery expenses are added on top of raw purchase price (*стоимость закупки*). |
| **Write-Off / Inventory Shrinkage** | Yes (Official) | Recording lost, damaged, or missing inventory as an operating expense. | Списание / Недостача | Negative receiving discrepancy or transit breakage booked to company expenses. |
| **Physical Inventory Count** | Yes (Official) | Periodic manual count of warehouse stock reconciled against system quantities. | Инвентаризация / Переучёт | Weekly Thursday physical stock count across the warehouse. |
| **Base Selling Price & Markup** | Yes (Official) | Standard catalog unit price plus margin over cost; exceptions handled via invoice discounts. | Базовая цена продажи и наценка | One standard selling price per item (no per-client price lists), with `%` discounts for specific clients and purchase-price sales for employees. |
| **Sales Invoice** | Yes (Official) | Commercial bill of sale listing items, quantities, prices, and total due from a customer. | Расходная накладная | Customer order/delivery document; currently stays editable until route cash is handed over and reconciled. |
| **Order Picking** | Yes (Official) | Warehouse staff collecting items from shelves to fulfill customer invoices. | Сборка заказа / Комплектация | Warehouse assembling goods for the delivery truck; shortages (*пересорт / недостача*) trigger an invoice edit or client substitute. |
| **Route Sheet** | Yes (*DSD Route Manifest / Trip Sheet*) | Driver's daily delivery log tracking each store stop, cash collected, and on-site adjustments. | Путевой / маршрутный бланк | Blank sheet where the driver logs each shop, cash collected, and deductions for breakage or client refusals. |
| **Reconciliation** | Yes (Official) | Matching system documents against physical reality (cash drawer, bank, or inventory). | Сверка | End-of-day check ensuring `adjusted invoice totals = physical cash handed in` (or `cash advance = purchases + expenses + change`), then locking the documents. |
| **Sales Return / Credit Memo** | Yes (Official) | Formal post-delivery adjustment returning undamaged goods to stock or crediting a customer for damage/shortage. | Возврат от покупателя / Корректировка реализации | Structured replacement for silently editing an already-delivered invoice. |
| **Accounts Receivable (AR) / Payable (AP)** | Yes (Official) | Open balances owed *by* customers (AR) or owed *to* suppliers (AP). | Дебиторская / Кредиторская задолженность | Unpaid customer invoices (deferred payment / credit) or unpaid supplier balances. |
| **Balance Offset / Netting** | Yes (Official) | Settling mutual AR and AP balances with a single partner who is both customer and supplier. | Взаимозачёт | Offsetting balances with mixed *Client-Supplier* (*клиент-поставщик*) counterparties instead of exchanging cash both ways. |

## Key Difference Between US Corporate Accounting and Cash-Based Wholesale (DSD)

- In standard **US corporate accounting**, vendors bill on **Net-30 credit** (*Accounts Payable*) and drivers rarely carry large physical cash advances to buy stock on the spot.
- This business runs a classic **cash-based Direct Store Delivery (DSD)** model:
  - **Buying cycle:** *Employee Cash Advance* → *Goods Receipt* → *Expense Report / Advance Settlement* (*Выдача под отчёт → Поступление → Авансовый отчёт*).
  - **Selling cycle:** *Sales Invoice* → *Order Picking* → *Route Delivery & Route Sheet* → *Route Settlement / Cash Reconciliation* (*Расходная накладная → Сборка → Развозка и путевой бланк → Сверка кассы*).
