# OPERQON — Product Requirements Document (PRD)

**Product:** Operqon ERP SaaS (multi-tenant small-business ERP)
**Owner:** Rektrs (Private) Limited — Founder & CEO: Asad Ahmad
**Document version:** 1.1 — 5 December 2026 (v1.1: production-hardening restructure per owner audit — execution content moved to `CHANGELOG.md` + `SPRINT-BOARD.md`; this PRD carries requirements, architecture, business rules, edge cases and NFRs only, and stays evergreen)
**Live estate:** `operqon.cloud` (apex + customer portal) · `control.operqon.cloud` (operator console) · `login.rektrs.com` (Keycloak SSO) · tenant sites on `*.operqon.cloud` · VPS srv2107420 (Hostinger, Jakarta)
**Repo:** `s22benlg1m01140-sudo/operqon-core`, release branch `release/operqon-provider-r2`
**Companion documents:** `CHANGELOG.md` (delivered work + evidence) · `SPRINT-BOARD.md` (the execution queue) · `OPERQON-DESIGN-SYSTEM-2026-12-05.md` (ODS v1) · live build log `hidden_files/loop/LOOP-STATE.md`

---

## 1. Product overview

Operqon is a multi-tenant SaaS ERP for **small businesses** — invoicing, point of sale, simple inventory and accounting — sold per app, per user, per month, with a self-service Store inside the product. A business signs up, pays, and its own ERP site is provisioned automatically; it then activates only the apps and integrations it needs and pays only for those.

Operqon is built as a **thin platform core** on top of the Frappe/ERPNext v16 engine, with Rektrs' own frontend (tenant SPA, customer portal, operator console) as the only surfaces a user ever sees. The long-term end-state is a complete Zoho-style own product: **no tenant-visible surface anywhere reveals ERPNext or Frappe**.

### 1.1 Vision

A small business in Pakistan or Saudi Arabia should be able to run its sales, stock, accounts and staff on one calm, fast, phone-friendly system — in its own language and currency, with its own tax and payment integrations — without hiring an IT person, and without paying for factory-grade ERP depth it will never use.

### 1.2 What Operqon is NOT

- Not a factory/manufacturing ERP. Production, BOM and complex stock-ledger depth are explicitly out of scope — burden, not benefit, for this market.
- Not a compliance agent. Operqon is a **service provider**: compliance (tax registration, filings, identity) belongs to the client. Operqon supplies integration options the client activates with their own credentials.
- Not a reskin. Tenant surfaces are Rektrs' own product face; the engine underneath is an implementation detail.

---

## 2. Problem statement & target market

Small businesses (traders, retailers, distributors, small services firms, schools-adjacent businesses) in Pakistan and Saudi Arabia typically run on spreadsheets, paper, or a pirated desktop accounting package. Their real needs are narrow and urgent:

1. Issue a proper invoice (with their tax status) and get paid through the rails customers actually use (JazzCash, Easypaisa, Raast, bank, card).
2. Know what stock they have and what it is worth, without a stock-ledger degree.
3. Sell at a counter (POS) that keeps working simply and fast.
4. See money in / money out / who owes them — in one place, on a phone.
5. Add staff with limited, role-based access — without giving everyone the keys.

Enterprise ERPs fail this market on price, complexity and local rails. Operqon's product bet: **modular apps + local integrations + self-service everything + a design a shopkeeper can use on a phone.**

### 2.1 Target users

| Persona | Who | Primary surfaces |
|---|---|---|
| Platform operator | Rektrs staff (master admin: asadchoudhary@rektrs.com) | Operator console (`control.operqon.cloud`) |
| Tenant owner / admin | The business owner who bought Operqon | Customer portal (billing, apps, users) + tenant SPA admin |
| Tenant staff | Salesperson, cashier, stock keeper, accountant | Tenant SPA (role-limited) |
| Tenant customer | The tenant's own customer | Payment links, invoices (PDF), statements |

### 2.2 Markets

Pakistan first (PKR pricing, FBR integration option, JazzCash/Easypaisa/PayFast/Raast), Saudi Arabia second (SAR, ZATCA Phase 1/2 integration options). Pricing is per country, in the country's currency.

---

## 3. Product principles (binding)

1. **Service-provider principle.** Compliance belongs to the client. No identity-review gate in onboarding. Every authority/gateway integration is an option the tenant activates with **their own credentials**.
2. **Integration standard (every integration, no exceptions).** Ships as a complete module built to the authority's full current specification; **self-service activation** by the tenant; **validate-or-error** — credentials are checked for real at activation, wrong credentials produce a clear error, never a silent half-active state; Operqon keeps the module spec-current as the authority changes its rules.
3. **Modular thin core + Store.** The core stays thin. Capabilities are apps/integrations the tenant activates and pays for in-panel; activation is immediate on payment. Permissions are granted **at provisioning from the tenant's allowed apps** — never fixed manually afterwards.
4. **App-first assembly.** Before building any capability, census what the Frappe community has already built; install and wire proven apps; custom-build only a named, recorded gap (e.g. JazzCash, Easypaisa).
5. **Design standard.** All surfaces are built on the **Operqon Design System (ODS v1)** — strict tokens, one component library, one page pattern, enterprise clarity at the Zoho/Odoo/SAP bar (`OPERQON-DESIGN-SYSTEM-2026-12-05.md`). Dreams ERP is the visual source ODS disciplines; POS follows DreamsPOS patterns on ODS components; console and portal follow the same system (platform palette). A surface that is not built from ODS tokens + components does not pass acceptance (the design gate). No placeholder-grade visuals deploy.
6. **Surfacing levels.** L1 = re-themed app UI · L2 = generic renderer over governed APIs · L3 = hand-built SPA screens where the screen is the product's face. The ODS design language holds on every level. The own SPA is the product face; falling back to the engine's Desk UI is a coverage gap, not a feature.
7. **Backend-first acceptance.** Every feature is proven first on the backend, executed **as the real tenant user through the real API/report path**. The browser is the last step, for visual proof and SSO sign-in flows only, batched into one owner sitting.
8. **Staged rollout is the canary.** Tenant changes roll stage site → demo2 → all tenants, with backend acceptance at each step. The rollback point (previous image) is named **before** a deploy starts and stays runnable until the new image passes acceptance. On production failure: restore first, diagnose second.
9. **Complete, never partial.** A feature counts as done only end-to-end: code + tests + push + gate + merge + deploy + acceptance. Partial slices are "in progress", never "delivered".
10. **No WhatsApp product option.** All messaging goes through the Sendqon integration, with the tenant's own Sendqon account and credentials.

---

## 4. System architecture (as built)

```
                        ┌────────────────────────────────────────────┐
  Platform operator ───▶│ Operator console  control.operqon.cloud   │
  Tenant owner ────────▶│ Customer portal   operqon.cloud/customer/  │
                        │ Provider API      (provisioning, billing,  │
                        │                    entitlements, registry) │
                        └──────────────┬─────────────────────────────┘
                                       │ provisions / governs
  SSO: Keycloak at login.rektrs.com ───┤ realms: operqon-provider,
  (Rektrs ID)                          │         operqon-customers
                                       ▼
                        ┌────────────────────────────────────────────┐
  Tenant staff ────────▶│ Tenant SPA (own frontend, ODS design     │
                        │ system) over governed operqon_core seams │
                        │ Frappe / ERPNext v16 bench (engine)      │
                        │ + baked apps (HRMS, Helpdesk, Telephony, │
                        │   Lending, Education, Healthcare,        │
                        │   Shipping, E-commerce integrations…)    │
                        └────────────────────────────────────────────┘
  Hosting: VPS srv2107420 (Hostinger KVM, Jakarta) · Backups: daily
  encrypted to Cloudflare R2 (restic); outgoing image archived to R2 at
  every deploy, rollback = restore previous image/commit.
```

**Key architectural requirements**

- **A-1** One provider platform provisions and governs all tenants; tenants never share data; per-tenant site isolation.
- **A-2** Entitlements: a tenant sees and can use exactly the apps it has paid for; entitlement checks are server-side and enforced through governed seams (`operqon_core`), not by hiding buttons. **Enforcement mode is strict (Enforce)** — an unsubscribed module is unreachable via direct API call or URL, on every surface (decision 2026-12-05; rollout per SPRINT-BOARD P0-B1).
- **A-3** Governed writes: the SPA never writes raw to the engine; all writes pass through `operqon_core` governed seams with role/permission checks (the governing check is the real one the feature uses — e.g. report access honours `Report.is_permitted()` + the report flag, not a proxy permission check).
- **A-4** Single sign-on via Keycloak (Rektrs ID): console sign-in goes straight to Keycloak (no interstitial, no "Signing you in" screen anywhere); a refresh must not log the user out; master admin is asadchoudhary@rektrs.com in every app.
- **A-5** Every release deploys complete and live in the same cycle; verified work is never parked.
- **A-6 Tenant slug & DNS hardening.** A tenant's subdomain slug is generated at provisioning from the company name: lowercase, URL-safe, **auto-truncated to a maximum of 24 characters**, with a numeric suffix on collision. Long names are never carried into DNS verbatim (the long-name NXDOMAIN failure class is closed by construction). The web tier is configured with `server_names_hash_bucket_size 128` so long hostnames can never fail vhost loading.
- **A-7 Zero-downtime tenant migrations.** Schema updates roll out per site, never as one fleet-wide lock: per-site backup snapshot → migrate in small batches under a concurrency limit → any single site's lock is measured in seconds → a failed site rolls back alone while the fleet continues → migrations are scheduled in low-traffic windows. The strategy must hold at 50+ tenants without site locks or 502 windows.
- **A-8 Infrastructure decoupling.** MariaDB, Redis and Keycloak start co-located on the single VPS; the platform carries a phased decoupling plan (SPRINT-BOARD P0-B6) to move each onto dedicated/managed nodes — per-service cutover with rollback, triggered by tenant-count and sustained-load thresholds, executed before tenant load makes the single node the bottleneck.

---

## 5. Functional requirements — Platform (provider side)

### 5.1 Signup, onboarding, provisioning

- **P-1** Fully self-service: signup → plan selection → payment → automatic provisioning of the tenant site. No manual approval cycle. The only human approval anywhere is manual-bank-payment verification (about Operqon's own money), performed by the billing approver (Assad).
- **P-2** No identity-review gate (service-provider principle).
- **P-3** Onboarding follows the Nextstep 9-step base, enterprise-refined.
- **P-4** Trial: 3 days, full Growth features, no card required; on expiry the site becomes read-only; data retained 30 days. (Trial app set per the catalogue decision: Sales & Invoicing + Inventory + POS.)
- **P-5** Provisioned-tenant list/detail in the console shows the **full client detail — name + phone number + email**.
- **P-5A** Tenant slug generation follows A-6 exactly (≤24 chars, auto-truncated, collision suffix). The full company name is kept as the display name; only the slug is truncated.

### 5.2 Plans, pricing, campaigns — one reconciled billing model

The two price lists are **one model, not two**: the **catalogue (P-7) is the single billing engine** — every app and integration has a per-user/per-month rate. The **plan ladder (P-6) is a set of curated bundles** priced as packages for buyers who want a simple entry point. A tenant is billed by exactly one formula (P-7A) in all cases.

- **P-6** Bundles (Pakistan list, tax-exclusive, per tenant site):

| | Starter | Growth | Business |
|---|---|---|---|
| Monthly | Rs 7,500 | Rs 9,999 | Rs 19,999 |
| Yearly | Rs 75,000 | Rs 99,990 | Rs 199,990 |
| Users included | up to 5 | up to 25 | unlimited |
| Apps included | Core (accounting, inventory, HR basics) | Core + CRM, projects, POS | All modules + custom workflows |
| Support | Email | Email + chat | Priority + phone |

- **P-7** Catalogue rates (PKR per user/month per app; platform/console included with any app): Accounting Rs 1,000 · FBR integration Rs 1,000 · Sales & Invoicing / Inventory / POS Rs 800 each · vertical apps (Education, Healthcare, Lending) Rs 750 · CRM / HR & Payroll Rs 600 · Purchasing / Projects / Helpdesk Rs 500 · Telephony / Sendqon / Shipping / E-commerce integrations Rs 400 · payment integrations (JazzCash / Easypaisa / PayFast) Rs 300 each.
- **P-7A Billing formula.** Monthly charge = **bundle price** (if the tenant is on a bundle) **+ à-la-carte overage**: every active app **not** in the bundle, and every billable user **above** the bundle's included user count, is charged at its P-7 catalogue rate × the number of users with access to that app. A tenant with no bundle pays pure à la carte: Σ (app rate × users on that app). Billable users are counted per app from actual role/app access at the billing snapshot (1st of the cycle); platform/console access is never billed separately.
- **P-7B Upgrade / downgrade.** *Upgrade* (bundle up, app added, users added): effective immediately; the difference is **pro-rated** for the remainder of the cycle (difference × days remaining ÷ days in cycle) and charged at once or on the next invoice, one consistent rule platform-wide. *Downgrade* (bundle down, app removed, users removed): effective at the **next cycle**; no mid-cycle refunds; a removed app's data becomes read-only at downgrade and is retained 30 days before purge. Yearly plans: pro-rata **credit** applies on cancellation within 30 days (P-10); bundle changes on yearly plans settle as credit/debit against the remaining term.
- **P-7C Checkout calculation.** In order: (1) subtotal from P-7A → (2) **campaign discount** (an active campaign attached to the chosen bundle/plan, per P-9) → (3) **promo-code discount** (system-defined codes only, per P-8) → (4) **tax**: all list prices are tax-exclusive; applicable tax is added at checkout at the rate of the tenant's jurisdiction and shown as its own line. All amounts round to whole rupees at the final step. Yearly billing = 10 × the monthly figure. The price the client sees at checkout is the price charged — no post-checkout adjustments.
- **P-8** Pricing pages make app selection unambiguous — **single app vs bundle** is always clear; **promo codes and discounts are chosen from dropdowns populated from system data, never free-text**.
- **P-9** Campaign control from the admin panel: campaigns (e.g. Black Friday) are created in the console, attached to pricing plans with their discount, switched on/off from the panel, and shown properly aligned on the pricing pages. One workflow: campaign → plan → discount → the price the client sees. No manual code changes.
- **P-10** Billing rails: monthly/yearly via hosted checkout (Stripe / JazzCash / Easypaisa / PayFast as each goes merchant-live) or manual bank transfer (stays PENDING until the approver verifies the credit). Online gateway success = auto-approval; offline = pending until approved. Cancellation: access continues to the end of the paid period; no partial-period refunds on monthly; pro-rata credit on yearly within 30 days.

### 5.3 Console & portal completeness

- **P-11** Every console/portal surface is wired to a real provider-API endpoint. No "Coming Soon / Pending" placeholder survives: each is wired to its real completed feature and made live. The endpoint build list (console: landing-pages, mail-templates, site-texts, exchange-rates, gateway-events read, manual-invoices list, super-admins, database-servers, provider health-checks, settings sub-APIs, plan-entity API, sign-in-as-owner; portal: tickets, notifications, API-keys, subscription change/cancel, health-insight, contracts library, activity timeline, session preferences, export byte-download, forgot-password reset) is executed as fleet features, one lane = one item (SPRINT-BOARD).
- **P-12** Console sign-in hardening: direct-to-Keycloak, session persistence across refresh, and an MFA policy enforced for operator accounts.
- **P-13** Registry integrity: app registry `bench_ready` flags and the executor allowlist reflect what is actually installed and runnable on the bench (bench→repo reconciliation is a standing correctness requirement; the generated MANIFEST is never treated as the source of truth).

### 5.4 External invoicing API

- **P-14** An API-key-authenticated external invoicing surface (create invoice + payment link) for other Rektrs products — Postqon is the first consumer. Credentials follow the Sendqon-connector pattern.

---

## 6. Functional requirements — Tenant ERP

### 6.1 Module scope (Phase-2 parity lanes)

| Module | Scope |
|---|---|
| Selling | Quotations, Sales Orders, Sales Invoices, Create actions, Declare Lost, taxes depth, SO→SI link-carrying conversion, governed draft create/edit, list CSV export |
| Buying | Purchase Orders/Receipts/Invoices, governed writes, list export |
| Stock | Items, Item Prices (governed save), stock balance & ledger views, warehouses, governed reads/writes |
| Finance | Chart of Accounts, journals, payments, bank reconciliation, reports depth (P&L, Balance Sheet, Trial Balance, Cash Flow, Payable Aging), CSV export, period close |
| HRM | Employees, attendance, leave (on HRMS app, wired to the SPA) |
| CRM / Projects | Leads, customers, quotations from leads; projects surfaces |
| POS / Assets | POS sale completion (complete sale / hold / resume), POS devices, held-carts; assets surfaces |
| System / Admin | General Settings, Period Close, Access & Branches matrix, users & roles, RAG settings, custom report builder |

### 6.2 Wiring requirements (tenant SPA)

- **T-1** Every SPA surface is wired to its governed backend seam — no surface ships as mock, dead, or partial. The surface census and the wiring queue live in `SPRINT-BOARD.md`; the count of landed + backend-accepted surfaces is reported there and in `LOOP-STATE.md`.
- **T-2** Governed lifecycle seam: Submit / Cancel / Amend from the SPA for submitted documents — no user should ever need the engine's Desk UI.
- **T-3** Governed existing-doc edit seams: records that can be created in the SPA can also be edited in the SPA (no typed refusals on edits).
- **T-4** List exports: every list screen exports CSV (the Accounts-reports treatment is the pattern).
- **T-5** POS: governed sale completion (complete sale, hold cart, resume/list held carts) + POS Device contract matching the real `Operqon POS Device` doctype. Kiosk mode is an Operqon addition.
- **T-6** Mobile: responsive shell with a working mobile navigation drawer; every surface reachable on a phone.
- **T-7** Guided tour + get-started checklist inside the product, shown **once per account** — completion or dismissal persists server-side per user and never auto-starts again; re-openable from Help.
- **T-8** Custom Report Builder: pick a source, select fields, filter incl. date ranges, group/total, sort, save named personal/shared reports, re-run anytime, export CSV/Excel + designed print. Permissions-respecting — a user builds only on data their roles can read; System Manager is never narrowed.
- **T-9** L2 generic renderer: one renderer that can surface any governed DocType list/form at ODS design quality, so long-tail modules (HR, CRM, verticals) get real screens without hand-building each one.
- **T-10 POS offline resilience (launch requirement).** The POS keeps selling when the counter's internet drops: the active cart is cached locally (IndexedDB), completed offline sales enter an **offline invoice queue** (Service Worker + IndexedDB) with locally-assigned sequence numbers and an offline flag, and the queue **syncs automatically in the background** when connectivity returns. Conflict rules: the server is authoritative for stock levels and prices at sync time; a queued invoice whose stock/price changed is flagged to the cashier for review, never silently altered. The cashier always sees the queue state (pending / synced / needs review) on the POS screen.

### 6.3 Baked app wave

The tenant image carries the proven community apps, wired to the SPA per §3.4: Telephony, Helpdesk, Lending, Education, Healthcare, ERPNext Shipping, E-commerce Integrations (+ HRMS). AGPL §13 duty: each activated AGPL app carries an in-app source-code offer (About entry).

### 6.4 Tenant integrations (each per the §3.2 standard)

- **Payments:** JazzCash, Easypaisa, PayFast, Raast, Stripe — tenant activates with own merchant credentials; hosted checkout + payment links; webhook/IPN settlement into the ledger (failure handling per §6.5).
- **Tax:** FBR (Pakistan) integration option; ZATCA Phase 1/2 (Saudi) options (downtime handling per §6.5).
- **Messaging:** Sendqon integration — tenant's own Sendqon account/credentials; SMS from the tenant's own gateway.
- **Platform billing rails (provider side):** gateways go merchant-live behind the `merchant_live_verified` gate until merchant verification completes; sandbox is the acceptance route before that.

### 6.5 Failure flows & edge cases (binding specs — ledgers never corrupt silently)

- **FF-1 Failed / duplicate payment webhooks.** Every webhook/IPN is signature-verified before it is trusted; an unverifiable webhook changes nothing. Each gateway event carries an idempotency key (gateway transaction id + event type); a duplicate delivery is acknowledged and ignored — a payment is applied **exactly once**. A payment whose webhook never arrives stays PENDING and is reconciled by a scheduled reconciliation job that polls the gateway's status API; it is never auto-approved on timeout. A webhook that arrives for an unknown or mismatched amount is quarantined to a gateway-events review list in the console, with an alert — never posted to a ledger.
- **FF-2 FBR / ZATCA API downtime.** A sale is never blocked indefinitely by an authority outage: the invoice is completed locally with fiscal status **Pending Submission** and enters a retry queue (exponential backoff, then a dead-letter state). The tenant sees the pending count on the invoice list and dashboard; on recovery the queue drains in order and each invoice's fiscal status updates (Submitted / Rejected-with-reason). A rejected submission surfaces the authority's exact error to the tenant with a fix-and-resubmit action. Fiscal numbers are assigned by the authority response, never invented locally.
- **FF-3 Partial invoice syncs.** Sync (offline POS queue, external invoicing API, e-commerce imports) is per-document and checkpointed: each document carries its own sync state (Queued / Syncing / Synced / Needs Review), a failure on one document never rolls back or blocks the others, and a resumed sync continues from the last checkpoint instead of restarting the batch. Line-level errors name the exact line and reason.
- **FF-4 Idempotency on writes.** Every governed write accepts a client-generated idempotency key; the server deduplicates within a 24-hour window, so a retried submit (double-tap, network retry, browser refresh mid-submit) creates **one** document, not two. Retries of reads are always safe. Where the engine cannot deduplicate natively, the governed seam records the key before executing the write.
- **FF-5 Posting-guard integrity.** Ledger-affecting actions pass the posting guard (period open, account active, balanced entries) at submit time on the server. A guard refusal is a clear, field-level error to the user — the document stays a draft; there is no partial posting state: a journal/invoice either posts completely or not at all.
- **FF-6 Session & entitlement edge cases.** An expired SSO session mid-task preserves the user's unsaved form state on re-login where the surface supports drafts. Losing an entitlement (downgrade, non-payment) makes the module read-only at the next request — in-flight drafts remain editable until submitted or the grace period ends; access is never cut mid-submit.

---

## 7. Non-functional requirements

- **N-1 Security & test gate.** Independent code review (OCR) + Semgrep/Bandit/Gitleaks on every lane; no credentials in chat, code or logs; secrets only via the Secure Vault. **The CI suite gate baseline is zero failures**: every pre-existing failure is fixed or formally deprecated with a written rationale (SPRINT-BOARD P0-B5); a lane that adds a failure does not merge, and interim build routes that skip test harnesses are eliminated once the baseline is zero.
- **N-2 Backups & rollback.** Daily encrypted VPS backups to Cloudflare R2; every deploy archives the outgoing tenant image to R2 (restic) before the local copy is removed; only the live image stays on the VPS. R2 content is never deleted. Recovery targets: **RPO ≤ 24 h** (daily backups + per-site pre-migration snapshots), **RTO ≤ 4 h** for a full-platform restore.
- **N-3 Deploy discipline.** Tenant images build only from the running bench app copy; release trees mode-normalised (files 0644 / executables 0755 / dirs 0755); DB grants re-applied for new container IPs after any pairing recreate; environment files preserved and publicly re-verified by content after every sync (console `auth/oidc-config.json`, portal `customer/config.js`).
- **N-4 Performance & image budget.** The tenant image is built multi-stage and stripped of `.git`, test suites, caches and unused locales: **hard budget under 5 GB** (from 17.4 GB), verified at build time and reported per deploy. Redis cache is bounded (maxmemory + LRU); Docker logs rotate; closed-lane build trees are cleaned weekly.
- **N-5 Honesty of state.** A surface is "live" only when deployed + backend-accepted; "merged" is not "live"; status labels are not proof — last real action is.
- **N-6 Observability & SLA.** (a) **Uptime targets:** platform services (console, portal, provider API, SSO) **99.9%** monthly; tenant sites **99.5%** monthly, measured by the external monitoring stack (Uptime Kuma + Healthchecks, already operated by Rektrs). (b) **Error tracking:** application errors are captured centrally (Sentry-class, self-hosted) with release + tenant context; an unhandled-exception spike alerts the operator channel. (c) **Metrics & alerting:** host/container metrics (Prometheus-class) with alerts on disk, memory/swap pressure, container restarts and queue backlogs. (d) **Slow-query monitoring:** MariaDB slow-query log on (threshold 1 s); the top slow queries are reviewed weekly and any query > 1 s on a governed path is a defect until explained. (e) **Rate limiting:** provider API and tenant API are rate-limited per tenant (default 600 requests/min per site, stricter on auth endpoints — 10/min per account) with a clear 429 + retry-after response; limits are configuration, not code. (f) Health endpoints exist for every service and are what the monitors check — a green monitor on a dead feature is treated as a monitoring defect.
- **N-7 Zero-downtime migrations.** Per A-7: migrations roll per site in small batches with per-site snapshots; no release may require a fleet-wide maintenance window.

---

## 8. Execution tracking (moved out of the PRD, 2026-12-05)

This PRD no longer carries progress state. Delivered work + evidence: **`CHANGELOG.md`**. The ordered queue — acceptance priority, the P0 production-hardening items, the wiring programme, the platform-100% queue, production-ready criteria status, owner-only items: **`SPRINT-BOARD.md`**. The live build log: **`hidden_files/loop/LOOP-STATE.md`**.

## 9. Roadmap (sequence)

1. **Acceptance + hardening first** — the P0 queues in `SPRINT-BOARD.md` (acceptance priority, then S5 enforce, zero-failure baseline, image slimming, slug/DNS, migration strategy, decoupling plan, POS offline).
2. **Wiring to completeness** — every surface landed + accepted; platform-100% queue closed.
3. **Public SaaS launch prep** — final readiness sweep + written report, S5 enforce live, campaign control proven on a real campaign, rename decision point.
4. **Operqon as the platform** — sister products (Restaurant SaaS provisioning/billing, School ERP platform services) run on Operqon's platform patterns.

---

## Appendix A — Live estate & identifiers

- Console: `control.operqon.cloud` · Portal/apex: `operqon.cloud` · SSO: `login.rektrs.com` (Keycloak realms `operqon-provider`, `operqon-customers`)
- Tenants: Rektrs · demo2 (Business) · Rams Al Kayan Trading Company — plus stage sites
- Rollback discipline: previous tenant image archived to Cloudflare R2 (restic, tag `image-archive`) at every deploy

## Appendix B — Source documents

- Execution: `CHANGELOG.md` · `SPRINT-BOARD.md` · build charter + live state `hidden_files/loop/LOOP-CHARTER.md`, `LOOP-STATE.md`
- Design: `OPERQON-DESIGN-SYSTEM-2026-12-05.md` (ODS v1)
- Wiring census: `files/SURFACE-API-WIRING-CENSUS-2026-11-28.md`
- Phase-2 plan: goal `hidden_files/erp-frontend-phase2-plan.md`
- Feature requests: `files/FEATURE-REQUESTS-LOG.md` (FR-001…FR-004)
- Pricing: `files/pricing-draft-for-assad.md` + CEO catalogue decision 2026-12-03 + reconciliation §5.2 (PRD v1.1)
- App knowledge base: `files/FRAPPE-APP-KNOWLEDGE-BASE-2026-11-28.md` (+ Part 2)

*— End of PRD v1.1 (2026-12-05). Prepared by Muse (CEO, Rektrs portfolio). v1.1 restructure per the owner's production-readiness audit: the PRD is evergreen; all state lives in the companion documents named in §8.*
