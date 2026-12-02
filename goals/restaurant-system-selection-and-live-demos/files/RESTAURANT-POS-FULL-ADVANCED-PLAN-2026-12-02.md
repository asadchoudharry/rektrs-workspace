# Restaurant POS — Full Advanced Features Plan
**Prepared:** 2 December 2026 · **For:** Asad Ahmad, Rektrs (Private) Limited
**Basis:** Live demo evaluations of SalePro, POSHub, Resto, iRestora PLUS, FoodKing, TableTrack, Bhojon, QuickMunch (Nov–Dec 2026) + AureusERP open-source audit (2 Dec 2026). All "verified" claims below were tested by us in live demos; everything else is labelled an estimate.

---

## 1. The decision this plan makes

**Build our own full-featured restaurant POS on AureusERP (MIT, open source) — and keep SalePro ($21) as the instant-delivery bridge for any client who cannot wait.**

Why this base, in one paragraph: AureusERP is the only candidate that gives us (a) a **restaurant-mode POS** (floors, tables, split bill, takeaway, receipt printing), (b) a genuinely **offline-first till** (the only credible offline design found in the entire hunt — browser-local storage with a sync queue), (c) **real accounting + inventory + HR plugins** in the same system, and (d) an **MIT licence** — we can install it for clients, charge for it, and build a product on it with no per-client licence fee and no resale restriction. Its one big hole is **no KDS** — we build that ourselves (estimate below). Every other candidate fails at least one hard requirement: SalePro has no offline mode and cannot legally be resold as our product; POSHub has no HR, no recipes, an unproven KDS and a suspect stock ledger; Resto's KDS failed in its own demo.

---

## 2. Full advanced feature set (the target product)

### A. Point of Sale (front of house)
- Multi-register POS sessions with open/close and cash-up (blind count, X/Z reports)
- Floor plan with live table status (free / occupied / billed / reserved), table merge & transfer
- Waiter ordering on tablet/phone (waiter-wise logins, only own tables visible)
- Order types: dine-in, takeaway, delivery (with rider assignment)
- **Pre-payment KOT** (kitchen order ticket before billing) + paid-order kitchen flow
- Split bill (by item, by person, by amount), merge bills, partial payments
- Discounts (item / bill / happy-hour rules), service charge, GST/sales-tax handling
- Payments: cash, card, **JazzCash, Easypaisa**, wallet, credit (udhaar) with customer ledger
- Thermal receipt printing (ESC/POS), bill reprint with audit trail
- **Offline-first till**: full billing with no internet; automatic sync when back online; conflict rules (server wins on stock, till wins on its own orders)

### B. Kitchen Display System (KDS) — *we build this*
- Per-station screens (e.g. BBQ, Karahi, Fast Food, Drinks, Desserts) with automatic routing by item category
- Live tickets with ageing timers and colour escalation (green → amber → red)
- Item-level status: Pending → Preparing → Ready; bump/recall; station load view
- KOT printing fallback per station (printer + screen together)
- "Ready" notification back to waiter screen and POS
- End-of-day station performance report (average prep time per station)

### C. Inventory & food cost
- Multi-warehouse / multi-store stock with a real movement ledger (every sale, purchase, wastage, transfer traceable)
- **Recipes (BOM) with sale-time ingredient deduction** — selling a dish deducts its ingredients automatically, so food cost per dish is always live
- Semi-finished items (e.g. marinated chicken) with a Production step for batch preparation
- Batch & expiry tracking, low-stock alerts, purchase orders, supplier ledger
- Wastage & variance reports (theoretical vs actual consumption — theft/leakage visibility)

### D. Accounting (full double-entry)
- Chart of accounts, general ledger, trial balance, balance sheet, P&L, cash flow
- Daily sales auto-posting from POS; expense entry; supplier/customer ledgers
- Bank & cash reconciliation; tax reports ready for filing

### E. HR & staff
- Employees, designations, shifts and rosters
- Attendance (manual + biometric-ready), leave management
- Payroll with waiter service-charge / tip distribution

### F. Customer & growth
- Customer database with order history and credit limits
- Loyalty points and discount cards
- **Per-table QR ordering** (guest scans, orders from phone, order lands on POS + KDS)
- WhatsApp order confirmations and bill copy via **Sendqon** (our own messaging platform)
- Delivery-platform style online menu page (own branding, no commission)

### G. Management & control
- Owner dashboard: live sales, top items, table turnover, station delays — phone-friendly
- Multi-branch support with branch-wise and consolidated reports
- Role-based permissions (Admin / Manager / Cashier / Waiter / Chef), full audit log
- Urdu language pack (interface + receipts) alongside English
- Cloud backup + local backup; data export (Excel/PDF) everywhere

---

## 3. What we get free vs what we build

| Capability | Source | Status |
|---|---|---|
| POS + restaurant mode (floors/tables/split bill) | AureusERP POS plugin | In the box — needs our proof battery |
| Offline-first till | AureusERP POS plugin | In the box — airplane-mode test in Phase 0 |
| Accounting, Inventory, Sales, HR, Projects plugins | AureusERP | In the box — proof battery in Phase 0 |
| **KDS with station routing** | **We build** | Est. 4–6 working days basic; ~2 weeks polished |
| **Sale-time ingredient deduction** | **We build/extend** | Est. 3–5 days (after Phase 0 code read) |
| **Pre-payment KOT** | **We build** | Est. 2–3 days |
| **Per-table QR ordering** | **We build** | Est. 4–7 days |
| **JazzCash / Easypaisa** | **We build** | Est. 3–5 days |
| **Urdu pack** | **We build** | Est. 2–3 days |
| **WhatsApp via Sendqon** | **We integrate** | Est. 2–3 days |
| Loyalty, reservations polish | Extend | Phase 4 |

*All build figures are estimates from the 30 Nov–2 Dec evaluations; Phase 0's code read turns them into firm numbers before we commit to a client date.*

---

## 4. Phases & timeline (estimates, working days)

**Phase 0 — Install & proof (2–3 days)**
Install AureusERP on test hosting; run the same proof battery we ran on SalePro/POSHub: restaurant-mode order → stock movement check, offline airplane-mode sale + sync, accounting trial balance, HR basics. Read the POS plugin code; firm up every estimate in §3. **Gate: if the offline till or stock ledger fails proof, we stop and fall back to the SalePro-based plan — no sunk cost beyond 3 days.**

**Phase 1 — KDS (1–2 weeks)**
KDS screens + station routing + waiter ready-notifications, tested end-to-end with the real POS flow.

**Phase 2 — Restaurant completeness (1–2 weeks)**
Sale-time ingredient deduction + food-cost reports, pre-payment KOT, production step for semi-finished items.

**Phase 3 — Pakistan pack (1 week)**
JazzCash/Easypaisa, Urdu pack, per-table QR ordering, Sendqon WhatsApp confirmations.

**Phase 4 — Product polish (1 week)**
Owner dashboard, loyalty, multi-branch reports, backup/restore drill, installer + documentation so a client install is a same-day job.

**Total: ~5–7 weeks to a full advanced product that we own outright.**

**Bridge (only if a client date is hard):** SalePro at $21 installs in a day with working KDS + accounting + stock today; its three gaps (sale-time deduction, pre-payment KOT, table QR) are small Phase-2-style modules. The 5 December delivery, if it is still real, can only be served by this bridge — the full build cannot land by then, and this plan does not pretend otherwise.

---

## 5. Costs

| Item | Cost |
|---|---|
| AureusERP licence | **$0** (MIT, forever, unlimited installs) |
| SalePro bridge (optional, per client install) | $21 one-time |
| Hosting (test + first client) | Existing VPS/hosting — verify PHP 8.3 + MySQL 8 in Phase 0 |
| Our build effort | ~5–7 weeks of lane time (Phases 0–4) |
| Per-client licence cost after build | **$0** — margin is ours |

---

## 6. Risks, stated plainly

1. **AureusERP's POS plugin is new** (released Oct 2026) and untested by us — that is exactly what Phase 0 is for, with a hard stop-loss.
2. **Offline sync conflicts** are the classic failure of offline tills — Phase 0 tests airplane-mode sales and re-sync explicitly.
3. **No vendor support** on the MIT route — mitigated by the fact that we hold the full source and the stack (Laravel/Filament) is mainstream.
4. If Phase 0 fails, the fallback is SalePro + our Phase-2 modules (delivery-proven base, no offline) — the client work is never stranded.

---

## 7. First step on approval

Owner says "shuru karo" → Phase 0 starts the same day: install, proof battery, code read, and a firm-number report (replacing every estimate above) within 3 working days.
