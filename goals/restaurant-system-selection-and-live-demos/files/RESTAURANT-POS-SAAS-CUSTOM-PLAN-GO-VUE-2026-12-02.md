# Restaurant POS SaaS — Custom Build Plan
## Stack: Golang + TypeScript + Vue.js · Every feature, in detail
**Prepared:** 2 December 2026 · **For:** Asad Ahmad, Rektrs (Private) Limited
**Supersedes the base-platform choice in:** RESTAURANT-POS-FULL-ADVANCED-PLAN-2026-12-02.md (feature set carries over; platform is now our own custom SaaS build)

---

## 1. Open-source check — is there anything that already matches?

Searched live on 2 Dec 2026 (GitHub/Gitea/web). **No single project matches all four: restaurant POS + SaaS + Go + Vue.** Three come close, each missing a different leg:

### 1.1 BeepBite — closest on domain (Go ✓ · restaurant ✓ · Vue ✗ unconfirmed · SaaS ✗)
- **Stack:** Go API (single binary) + PostgreSQL; web frontend served as a static bundle (framework not stated on its site — repo check needed before claiming Vue).
- **Licence:** MIT or Apache-2.0 — forkable, sellable.
- **Already built (their claims, unusually honest):** till with tabs, seat/item/amount splits, modifiers, courses, manager-PIN voids/comps; **KDS with per-station routing, expo view, fire timers, shared 86 (out-of-stock) list**; stock & purchasing (suppliers, POs, goods receipts, three-way invoice matching, waste, reorder suggestions, ingredient price history); cash-drawer sessions with blind close; gift cards, store credit, house accounts; staff roles, PIN login, time clock, tip pools, payroll *export*; **WhatsApp ordering** on the restaurant's own Meta credentials; delivery zones + driver portal + public tracking page; loyalty/stamp cards/coupons; database row-level security; full audit log; write idempotency; per-location currency/tax/locale (Arabic ships).
- **Not built (they say so themselves):** multi-branch sync (planned), **offline service (scaffolding only)**, online card payments (unfinished), several report screens partial (COGS variance queryable, no screen yet). **Pre-1.0.**
- **Model:** self-host only, single business per install — **it is the opposite of SaaS by design.**
- **Use for us:** the best domain reference in our stack family — order/KDS/stock logic and its table classification are worth studying (and legally forkable). The SaaS tenancy, offline till and admin shell would still be ours to build.

### 1.2 mini-pos-api — closest on SaaS architecture (Go ✓ · SaaS ✓ · restaurant ✗ · Vue ✗)
- **Stack:** Go (Gin, GORM) + PostgreSQL 16, modular monolith; frontend integration guide targets Next.js (React), backend only.
- **Has:** true multi-tenancy, branches, **immutable double-entry inventory ledger**, offline-tolerant sync design, JWT auth (cookie + bearer), purchasing lifecycle, POS registers/shift sessions/drawer movements, split tender, checkout idempotency, object storage.
- **Missing:** everything restaurant — no tables, no KDS, no recipes; retail-shaped.
- **Use for us:** architecture reference for the tenant + ledger + sync core.

### 1.3 gin-vue-admin — the standard Go+Vue foundation (Go ✓ · Vue ✓ · POS ✗)
- **Stack:** Go (Gin, GORM) + Vue 3 + Element Plus; **25.2k GitHub stars, Apache-2.0, actively maintained** (commits weekly).
- **Has:** JWT auth, Casbin RBAC, dynamic menus/routes, code & form generators, upload/download, multi-login controls. TS/JS mixed support.
- **Use for us:** candidate foundation for the SaaS super-admin + tenant admin shell, so we don't hand-roll auth/RBAC/menus. (Alternative: go-admin, Gin+Vue, ~12.8k stars, MIT.)
- *Also noted:* nodedr-restaurant-pos — feature-complete restaurant system (KDS, payroll, accounting, loyalty, offline-LAN) but Node stack; feature reference only. VendEase (Codester, $22) — Go (Fiber) backend but Kotlin app, paid source; not a match.

**Verdict:** the exact product does not exist open-source. We build it custom — with BeepBite as the domain study/fork reference, mini-pos patterns for tenancy/ledger, and (optionally) gin-vue-admin as the admin shell foundation.

---

## 2. Product shape — SaaS first

- **One cloud platform, many restaurants.** Each restaurant business = a **tenant**; a tenant can have multiple **branches**; each branch has tills, kitchen stations, staff.
- **Isolation:** shared PostgreSQL with `tenant_id` on every row **plus Postgres row-level security** (the BeepBite/mini-pos pattern) — a tenant can never read another tenant's data, enforced in the database, not just in code.
- **Super-admin (ours):** tenant provisioning, plans & subscriptions, feature flags per plan, usage (orders/tills/branches), support impersonation with audit, platform announcements.
- **Plans (suggested):** Starter (1 branch, 1 till, POS+KDS), Growth (multi-till, inventory+recipes, QR ordering), Pro (multi-branch, accounting, HR/payroll, API). Per-branch/per-till monthly pricing; trial tenant self-signup.
- **Onboarding:** tenant signs up → wizard creates branch, taxes, first menu (import from Excel), stations, staff PINs → taking orders in under an hour.
- **Offline reality for SaaS:** the cloud is the system of record, but each branch keeps a **local edge mode** (see §5.3) so service never stops when the internet dies.

---

## 3. Tech stack (fixed)

| Layer | Choice | Why |
|---|---|---|
| Backend API | **Go 1.24+ · Gin** (GORM or sqlc) | Single binary, high concurrency for realtime KDS fan-out, tiny hosting footprint per tenant |
| Database | **PostgreSQL 16** (+ row-level security) | Ledger-grade correctness; RLS for tenancy |
| Cache / realtime bus | **Redis** (pub/sub + queues) | KDS live updates, session cache, job queues |
| Realtime | **WebSocket** (orders → KDS → waiter) | Sub-second ticket delivery, station fan-out |
| Frontend (all apps) | **Vue 3 + TypeScript + Vite + Pinia** | One codebase family: POS till, KDS, waiter, admin, owner dashboard |
| Till offline | **PWA + IndexedDB** (service worker, outbox queue) | Billing continues offline; syncs when back |
| Printing | ESC/POS via a small **local print bridge** (Go binary on the branch PC) | Browsers can't print silently to thermal printers; bridge also caches menus offline |
| Auth | JWT (access + rotating refresh), staff **PIN mode** on shared devices; Rektrs ID (Keycloak) SSO for owners | Fast staff switching on tills; owner SSO across Rektrs products |
| Files | S3-compatible object storage (MinIO) | Menu photos, bill PDFs, exports |
| Deploy | Docker; one Go binary + static bundles behind Caddy/Nginx | Same deploy discipline as our other products |

**Apps (all Vue 3 + TS):** ① POS Till (PWA) ② KDS screens ③ Waiter app (phone/tablet PWA) ④ Tenant Admin (back office) ⑤ Owner Dashboard (mobile-first) ⑥ Super-Admin Console ⑦ Guest QR menu/ordering page ⑧ Customer display (second screen)

---

## 4. Every feature, in detail

### 4.1 POS Till
- Register sessions: open with float count, close with **blind count**; every cash movement typed (sale, refund, cash-in, cash-out, closing) with variance report.
- Order entry: menu grid by category with photos, search, barcode for packaged items; **modifiers** (required/optional groups, priced), **courses** (starter/main/dessert with hold & fire), seat numbers per item.
- Tabs stay open across the shift; table-linked or counter tabs; tab transfer between waiters with manager approval.
- **Discounts:** item/bill level, % or amount, promo codes; discounts, voids and comps above a threshold require **manager PIN** and land in the audit log with a name.
- **Split bill:** by item, by seat, by equal shares, by custom amount — each part payable separately, split tender (cash + card + wallet on one bill).
- **Payments:** cash (with change calc), card (recorded against the restaurant's own terminal — we never touch card data), **JazzCash & Easypaisa** (QR + number, with reference capture), bank transfer, gift card, store credit, **house accounts / udhaar** with customer ledger and monthly statement.
- Receipts: thermal print (bill, reprint marked DUPLICATE), digital copy via WhatsApp (Sendqon) or QR on the receipt.
- Day close: X report (mid-shift) and Z report (final) — sales by tender, tax collected, voids/comps, drawer variance.

### 4.2 Floor & tables
- Visual floor plan per branch (rooms/areas), drag-layout editor in admin.
- Live table states: free → occupied → bill requested → billed → cleared; colour-coded, with elapsed-time on occupied tables.
- Table merge, split, and move; reservation book with time slots and table assignment; waitlist.

### 4.3 Kitchen Display System (KDS)
- **Station routing:** every menu item maps to a station (BBQ, Karahi/Wok, Fast Food, Drinks, Desserts…); one order fans out into per-station tickets automatically.
- Ticket states per item: New → Preparing → Ready → Served; bump and recall; **course fire-on-bump** (mains fire when starters bump).
- **Ageing timers** on every ticket with colour escalation (green < 5 min, amber, red) and per-station target times.
- **Expo view:** one screen sees all stations for an order and marks it complete when every station is ready.
- **86 list:** marking an item out-of-stock in the kitchen updates tills, waiter app and QR menu instantly.
- Sound alerts per station; KOT thermal print as fallback per station.
- Station performance report: average prep time, red-ticket count, per day/shift.

### 4.4 Waiter app
- PIN login on any phone/tablet; waiter sees **only their own tables/tabs**.
- Full order entry (same menu, modifiers, courses), fire/hold, bill request, ready-notifications when their items are done.
- Works on the branch LAN even if the cloud link is down (edge mode, §5.3).

### 4.5 Guest QR ordering
- Per-table QR: guest scans → branded menu page (no app, no signup) → orders with modifiers → order lands on POS + KDS as the same order object, flagged with the table.
- Guest can call a waiter, request the bill, and pay by wallet QR; live status ("preparing / ready") on the guest page.
- Anti-abuse: orders from a table QR require the tab to be open by staff (configurable), rate limits, item caps.

### 4.6 Menu management
- Categories, items, variants (size), modifier groups, combos/deals; photos; per-branch price books; time-based menus (breakfast/lunch) and happy-hour pricing.
- Item → station mapping; item → recipe link (§4.7); availability schedule; bulk import (Excel/CSV) and export.

### 4.7 Inventory, recipes & food cost
- **Stock ledger (double-entry style, immutable):** every movement is a posted entry — purchase in, sale out, production in/out, wastage, transfer, adjustment (with reason + approver). Balances are always explainable from entries; no silent edits.
- **Recipes (BOM):** each dish maps to ingredients with quantities and wastage %; **selling a dish deducts its ingredients automatically** at the recipe yield — live food-cost % per dish and per day.
- **Semi-finished production:** batch recipes (marination, dough, sauces) convert raw stock into prepared stock with its own cost.
- Units & conversions (kg ↔ g, dozen ↔ piece), batch & expiry tracking (FIFO), low-stock and expiry alerts.
- **Variance report:** theoretical consumption (from sales × recipes) vs actual (from stock counts) — the leakage/theft lens; periodic stock-count workflow with variance approval.

### 4.8 Purchasing & suppliers
- Suppliers with ledgers; purchase orders (draft → approved → received); goods-receipt against PO with **three-way matching** (PO vs receipt vs invoice) before payment is due.
- Supplier payments, credit tracking, ingredient price history with change alerts.

### 4.9 Accounting (full double-entry)
- Chart of accounts (restaurant template preloaded), journals, **general ledger, trial balance, balance sheet, P&L, cash flow**.
- Automatic postings: daily POS sales (by tender and tax), purchases, payroll, expenses — nothing typed twice.
- Bank/cash accounts with reconciliation; customer & supplier ledgers (shared with §4.1/§4.8).
- Tax: GST/sales-tax rates per item/branch, tax collected report, FBR-ready sales export (and FBR Digital Invoicing integration as a later connector, per our integration rules).
- Period closing with locks; every figure drill-down to its source entry.

### 4.10 HR, attendance & payroll
- Employees with designations (waiter, chef, cashier, manager…), branches, shifts & rosters.
- Time clock (PIN/app) → attendance register; leave requests & approvals; overtime rules.
- **Payroll run:** salary, overtime, service-charge/tip pool distribution (by points or hours), deductions, payslips; payroll posts to accounting automatically.
- Staff performance: waiter-wise sales, chef station stats (from KDS), cashier variance history.

### 4.11 Customers, loyalty & marketing
- Customer profiles with visit/order history, credit limits, house accounts.
- Loyalty points & stamp cards, coupons and promotions (time/item/category rules), gift cards & store credit.
- WhatsApp campaigns and order messages through **Sendqon** (tenant's own Sendqon account/credentials — our standing integration rule); review collection on the restaurant's own page.

### 4.12 Delivery & takeaway
- Order types with separate queues; rider assignment (own riders), delivery zones (polygon or radius) with per-zone charges and minimums; pickup slots.
- Public order-tracking page per delivery order; COD wallet reconciliation per rider per shift.

### 4.13 Reports & owner dashboard
- Live dashboard: today's sales vs yesterday/last week, open tables, kitchen delays, top items — phone-first for the owner.
- Sales reports: by item/category/waiter/branch/hour (heatmap), tender mix, tax, discounts & voids (with names), food-cost & variance, station performance, payroll cost %.
- Every report exportable (Excel/PDF); scheduled email/WhatsApp digest (daily close summary to the owner).

### 4.14 SaaS platform (super-admin)
- Tenant lifecycle: signup, trial, plan assignment, suspension, data export on exit.
- Plan feature-gates enforced in API + UI (e.g. QR ordering only on Growth+).
- Usage metering: orders, tills, branches per tenant; billing hooks for our own invoicing (manual first, gateway later).
- Platform health: per-tenant error rates, sync backlog, version rollout of the till PWA.

### 4.15 Settings & control
- Taxes, currencies (PKR first, multi-currency capable), receipt templates (logo, footer, Urdu/English), printer mapping per station/till.
- Roles & permissions (Casbin-style policies): Admin, Manager, Cashier, Waiter, Chef, Accountant — capability-level, not just screens.
- **Audit log everywhere:** who voided, comped, discounted, adjusted stock, changed a price — with before/after values.
- Backups: automated cloud backups per tenant; branch edge keeps a local copy; restore drill documented.

---

## 5. The three hard engineering problems (named honestly)

### 5.1 Realtime fan-out
One order → many screens (KDS stations, expo, waiter, POS, guest page) in under a second. Solved with WebSocket rooms per branch/station on the Go backend + Redis pub/sub; every event carries an idempotency key so a double-tap never double-charges or double-fires.

### 5.2 Money & stock correctness
Sales, stock and accounting must never disagree. Solved with the immutable-ledger pattern (§4.7/§4.9): all three are projections of posted entries, and the day-close Z report reconciles them — the exact discipline our demo tests proved missing in POSHub.

### 5.3 Offline / edge mode
A cloud SaaS whose till dies with the internet is useless in Pakistan. Design: the branch runs a lightweight **edge node** (the print-bridge PC or any always-on branch machine) holding the menu + open tabs; tills/KDS/waiter work against the edge on LAN; the edge syncs to the cloud when the link is up (operation log with conflict rules: cloud wins on menu/prices, edge wins on its own orders). This mirrors BeepBite's designed-but-unbuilt sync — we build it as a first-class phase, not an afterthought, and it is the single biggest schedule risk in this plan.

---

## 6. Phases & timeline (planning estimates — to be firmed by a spec-lock sprint)

| Phase | Scope | Est. |
|---|---|---|
| 0 | Foundations: tenancy + RLS, auth/RBAC, super-admin shell, tenant onboarding wizard, CI/deploy | ~2 weeks |
| 1 | POS core: menu, tabs/tables, order entry, payments (cash/card/wallet recording), receipts, drawer sessions, Z/X reports | ~3 weeks |
| 2 | KDS + realtime: station routing, expo, timers, 86 list, waiter app | ~2 weeks |
| 3 | Inventory + recipes + sale-time deduction + purchasing | ~2–3 weeks |
| 4 | Accounting (double-entry, auto-posting, statements) + HR/attendance/payroll | ~3 weeks |
| 5 | Pakistan pack: JazzCash/Easypaisa live payments, Urdu pack, QR table ordering, Sendqon WhatsApp | ~2 weeks |
| 6 | Edge/offline mode hardening + owner dashboard + reports pack + loyalty | ~2 weeks |
| 7 | SaaS billing, plan gates, polish, pilot branch hardening | ~1–2 weeks |

**Total: ~16–20 weeks to the full advanced SaaS** with lanes run in parallel where the dependencies allow (frontend apps can trail their APIs by a phase). A **sellable MVP (Phases 0–2 + basic stock) lands around week 7–8.**

*These are planning estimates from the feature scope above, not commitments; the spec-lock sprint at Phase 0 converts them into dated milestones — the same discipline as our other programmes.*

## 7. How this changes earlier decisions
- **AureusERP route (previous plan) is replaced** by this custom build, per the owner's stack directive. AureusERP stays a study reference (its POS plugin behaviour informed §4).
- **SalePro bridge is unchanged:** any hard client date (e.g. 5 Dec) is still served by SalePro at $21; this SaaS is our product track.
- **POSHub:** closed as a base; its gap list (§1 of the earlier evaluation) is fully covered by §4 of this plan.

## 8. First step on approval
Owner says "shuru karo" → Phase 0 spec-lock sprint: data model for tenancy + ledger, API contracts for POS/KDS events, and the BeepBite repo study (frontend stack + fork-worthiness verdict) — reported back before Phase 1 code begins.
