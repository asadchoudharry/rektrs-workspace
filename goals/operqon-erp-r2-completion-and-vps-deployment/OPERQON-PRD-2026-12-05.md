# OPERQON — Product Requirements Document (PRD)

**Product:** Operqon ERP SaaS (multi-tenant small-business ERP)
**Owner:** Rektrs (Private) Limited — Founder & CEO: Asad Ahmad
**Document version:** 1.0 — 5 December 2026
**Status snapshot:** Live and in active build-out. Platform ~95% complete · Backend ERP ~82% · Overall build ~73% · Everything built + verified is deployed live to all tenants in the same cycle.
**Live estate:** `operqon.cloud` (apex + customer portal) · `control.operqon.cloud` (operator console) · `login.rektrs.com` (Keycloak SSO) · tenant sites on `*.operqon.cloud` · VPS srv2107420 (Hostinger, Jakarta)
**Repo:** `s22benlg1m01140-sudo/operqon-core`, release branch `release/operqon-provider-r2`
**Live image:** tenant image `operqon/erpnext-tenant:v16.53.0-oc85` (oc86 batch merged + gated, deploy in flight)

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
5. **Design standard.** Tenant surfaces ship at **Dreams ERP design quality** (the purchased Dreams ERP theme is the design source; missing screens/patterns are copied/adapted from it). POS alone follows DreamsPOS. Console and portal follow a Cloudflare-dashboard clarity standard, with the 2026-12-04 Azure/Oracle clarity + finishing-touch pass (aligned tabs, forms, checkboxes, buttons, spacing) as part of acceptance. No placeholder-grade visuals deploy.
6. **Surfacing levels.** L1 = re-themed app UI · L2 = generic renderer over governed APIs · L3 = hand-built SPA screens where the screen is the product's face. The DreamsERP design language holds on every level. The own SPA is the product face; falling back to the engine's Desk UI is a coverage gap, not a feature.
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
  Tenant staff ────────▶│ Tenant SPA (own frontend, DreamsERP      │
                        │ design) over governed operqon_core seams │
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
- **A-2** Entitlements: a tenant sees and can use exactly the apps it has paid for; entitlement checks are server-side and enforced through governed seams (`operqon_core`), not by hiding buttons.
- **A-3** Governed writes: the SPA never writes raw to the engine; all writes pass through `operqon_core` governed seams with role/permission checks (the governing check is the real one the feature uses — e.g. report access honours `Report.is_permitted()` + the report flag, not a proxy permission check).
- **A-4** Single sign-on via Keycloak (Rektrs ID): console sign-in goes straight to Keycloak (no interstitial, no "Signing you in" screen anywhere); a refresh must not log the user out; master admin is asadchoudhary@rektrs.com in every app.
- **A-5** Every release deploys complete and live in the same cycle; verified work is never parked.

---

## 5. Functional requirements — Platform (provider side)

### 5.1 Signup, onboarding, provisioning

- **P-1** Fully self-service: signup → plan selection → payment → automatic provisioning of the tenant site. No manual approval cycle. The only human approval anywhere is manual-bank-payment verification (about Operqon's own money), performed by the billing approver (Assad).
- **P-2** No identity-review gate (service-provider principle).
- **P-3** Onboarding follows the Nextstep 9-step base, enterprise-refined.
- **P-4** Trial: 3 days, full Growth features, no card required; on expiry the site becomes read-only; data retained 30 days. (Trial app set per the catalogue decision: Sales & Invoicing + Inventory + POS.)
- **P-5** Provisioned-tenant list/detail in the console shows the **full client detail — name + phone number + email**.

### 5.2 Plans, pricing, campaigns

- **P-6** Approved plan ladder (Pakistan list, tax-exclusive, per tenant site):

| | Starter | Growth | Business |
|---|---|---|---|
| Monthly | Rs 7,500 | Rs 9,999 | Rs 19,999 |
| Yearly | Rs 75,000 | Rs 99,990 | Rs 199,990 |
| Users | up to 5 | up to 25 | unlimited |
| Modules | Core (accounting, inventory, HR basics) | Core + CRM, projects, POS | All modules + custom workflows |
| Support | Email | Email + chat | Priority + phone |

- **P-7** Catalogue pricing (decided 2026-12-03, PKR per user/month per app; platform/console included with any app): Accounting Rs 1,000 · FBR integration Rs 1,000 · Sales & Invoicing / Inventory / POS Rs 800 each · vertical apps (Education, Healthcare, Lending) Rs 750 · CRM / HR & Payroll Rs 600 · Purchasing / Projects / Helpdesk Rs 500 · Telephony / Sendqon / Shipping / E-commerce integrations Rs 400 · payment integrations (JazzCash / Easypaisa / PayFast) Rs 300 each. *Application of this table to the 22 registry products is in the platform-100% queue (§9).*
- **P-8** Pricing pages make app selection unambiguous — **single app vs bundle** is always clear; **promo codes and discounts are chosen from dropdowns populated from system data, never free-text**.
- **P-9** Campaign control from the admin panel: campaigns (e.g. Black Friday) are created in the console, attached to pricing plans with their discount, switched on/off from the panel, and shown properly aligned on the pricing pages. One workflow: campaign → plan → discount → the price the client sees. No manual code changes.
- **P-10** Billing: monthly/yearly via hosted checkout (Stripe / JazzCash / Easypaisa / PayFast as each goes merchant-live) or manual bank transfer (stays PENDING until the approver verifies the credit). Online gateway success = auto-approval; offline = pending until approved. Cancellation: access continues to the end of the paid period; no partial-period refunds on monthly; pro-rata credit on yearly within 30 days.

### 5.3 Console & portal completeness

- **P-11** Every console/portal surface is wired to a real provider-API endpoint. No "Coming Soon / Pending" placeholder survives: each is wired to its real completed feature and made live. (Census baseline 2026-11-28: console 28 surfaces — 14 wired, 3 partial, 9 missing-endpoint, 2 shell extras; portal 28 surfaces — 16 wired, 3 partial, 4 mock, 2 dead, 3 missing-endpoint. The missing-endpoint build list — landing-pages, mail-templates, site-texts, exchange-rates, gateway-events read, manual-invoices list, super-admins, database-servers, provider health-checks, settings sub-APIs, plan-entity API, sign-in-as-owner, portal tickets/notifications/API-keys, subscription change/cancel, health-insight, contracts library, activity timeline, session preferences, export byte-download, forgot-password reset — is assigned as fleet features, one lane = one item.)
- **P-12** OS-91: console sign-in hardening — direct-to-Keycloak, session persistence across refresh, MFA policy gate (decision + implementation in the platform-100% queue; hardening checks H01–H10 already PASS).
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

- **T-1** Every SPA surface is wired to its governed backend seam — the 2026-11-28 census found 84 tenant-SPA rows: 47 wired, 21 partial, 1 mock, 7 dead, 8 missing-endpoint; **61 surfaces not fully wired** is the programme's master build list (loop queue W-T1…W-T8 + W-G1…W-G8 groups + T-lanes).
- **T-2** Governed lifecycle seam: Submit / Cancel / Amend from the SPA for submitted documents (today Desk-only) — no user should ever need the engine's Desk UI.
- **T-3** Governed existing-doc edit seams: records that can be created in the SPA can also be edited in the SPA (no typed refusals on edits).
- **T-4** List exports: every list screen exports CSV (the Accounts-reports treatment is the pattern).
- **T-5** POS: governed sale completion (complete sale, hold cart, resume/list held carts) + POS Device contract matching the real `Operqon POS Device` doctype. Kiosk mode is an Operqon addition.
- **T-6** Mobile: responsive shell with a working mobile navigation drawer; every surface reachable on a phone (FR-004).
- **T-7** Guided tour + get-started checklist inside the product (FR-001), shown **once per account** — completion or dismissal persists server-side per user and never auto-starts again; re-openable from Help (FR-003).
- **T-8** Custom Report Builder (FR-002): pick a source, select fields, filter incl. date ranges, group/total, sort, save named personal/shared reports, re-run anytime, export CSV/Excel + designed print. Permissions-respecting — a user builds only on data their roles can read; System Manager is never narrowed.
- **T-9** L2 generic renderer: one renderer that can surface any governed DocType list/form at DreamsERP design quality, so long-tail modules (HR, CRM, verticals) get real screens without hand-building each one.

### 6.3 Baked app wave (W2)

The tenant image carries the proven community apps, wired to the SPA per §3.4: Telephony, Helpdesk, Lending, Education, Healthcare, ERPNext Shipping, E-commerce Integrations (+ HRMS). AGPL §13 duty: each activated AGPL app carries an in-app source-code offer (About entry) — decision taken and applied 2026-11-26.

### 6.4 Tenant integrations (each per the §3.2 standard)

- **Payments:** JazzCash, Easypaisa, PayFast, Raast, Stripe — tenant activates with own merchant credentials; hosted checkout + payment links; webhook/IPN settlement into the ledger.
- **Tax:** FBR (Pakistan) integration option; ZATCA Phase 1/2 (Saudi) options.
- **Messaging:** Sendqon integration — tenant's own Sendqon account/credentials; SMS from the tenant's own gateway.
- **Platform billing rails (provider side):** Stripe/JazzCash live paths exist; Easypaisa/PayFast webhook shapes exist behind the merchant-live gate (`merchant_live_verified`) until merchant verification completes.

---

## 7. Non-functional requirements

- **N-1 Security.** Suite gate on every change (failed set must be byte-identical to the living baseline — currently 24 known pre-existing failures, lane adds 0); independent code review (OCR) + Semgrep/Bandit/Gitleaks on every lane; no credentials in chat, code or logs; secrets only via the Secure Vault.
- **N-2 Backups & rollback.** Daily encrypted VPS backups to Cloudflare R2; every deploy archives the outgoing tenant image to R2 (restic) before the local copy is removed; only the live image stays on the VPS. R2 content is never deleted.
- **N-3 Deploy discipline.** Tenant images build only from the running bench app copy; release trees mode-normalised (files 0644 / executables 0755 / dirs 0755); DB grants re-applied for new container IPs after any pairing recreate; environment files preserved and publicly re-verified by content after every sync (console `auth/oidc-config.json`, portal `customer/config.js`).
- **N-4 Performance/ops hygiene.** Weekly auto-cleanup of closed-lane build trees and scratch; Redis cache bounded (maxmemory + LRU); Docker log rotation; tenant-image slimming (strip dev/test payload) as a standing build goal (17.4 GB per image today; 2–5 GB saving identified).
- **N-5 Honesty of state.** A surface is "live" only when deployed + backend-accepted; "merged" is not "live"; status labels are not proof — last real action is.

---

## 8. ✅ Completed tasks (delivered + live, with evidence)

### 8.1 Platform & provider side

| # | Task | Evidence |
|---|---|---|
| 1 | R2 provider platform: provider API, provisioning, billing, entitlements live | Tenants ACTIVE: Rektrs, demo2, Rams Al Kayan Trading Company (live 2026-11-11) |
| 2 | Operator console (Aureus) OS-78…OS-89 series: structure, auth, registry, executor | Console live at `control.operqon.cloud` |
| 3 | OS-91 console sign-in hardening (direct-to-Keycloak, refresh persistence) — checks H01–H10 PASS | 2026-12-03 (MFA-policy decision + implementation queued, §9) |
| 4 | Keycloak login host flip to `login.rektrs.com` on both realms + `rektrs` theme live | 2026-11-26; sessions invalidated platform-wide |
| 5 | Portal vhost lane: `portal.operqon.cloud` → 301 → apex; RESERVED-subdomain guard live (12 entries) | PR #215 merged (`d22c0822`), 2026-12-03 ~22:50 PKT; health 5/5 |
| 6 | AGPL-class decision taken + applied (in-app source offer per activated AGPL app) | Decision 2026-11-26 (charter criterion 5) |
| 7 | PayFast merchant-live consciously DEFERRED to first paying tenant; sandbox = acceptance route | CEO decision 2026-12-03 (charter criterion 6 via deferral branch) |
| 8 | Pricing decisions: plan ladder approved 2026-11-06; catalogue per-app pricing decided 2026-12-03 | `files/pricing-draft-for-assad.md`; §5.2 P-7 |
| 9 | Master-admin rule applied (asadchoudhary@rektrs.com = master admin in every app) | 2026-11-16 |
| 10 | Daily encrypted backups to Cloudflare R2 + image-archive-at-deploy policy | Standing since 2026-11; snapshots oc77–oc84 archived + verified |
| 11 | Surface→API wiring census (140 surfaces) + Frappe app knowledge base (49 apps) + WorkDo full map (recommendation: build in, don't buy) | `files/SURFACE-API-WIRING-CENSUS-2026-11-28.md`; `files/FRAPPE-APP-KNOWLEDGE-BASE-2026-11-28.md` |

### 8.2 Tenant ERP — module lanes

| # | Task | Evidence |
|---|---|---|
| 12 | E4 Selling lane — complete | Live (Phase-2 lane series) |
| 13 | E5 Buying lane — complete | Live |
| 14 | E6 Stock lane — complete | Live (incl. Stock Balance governing-check fix, 2026-11-27/28) |
| 15 | E7 Finance lanes 1–8 — complete (incl. lane 4 Chart of Accounts oc63, lane 5 Reports depth oc64) | PRs #163/#164/#165 + lane series, Nov 2026 |
| 16 | E7 lane 9 — Bank reconciliation — complete + LIVE | PR #218 merged (`8a193c96`) + PR #219 T10 restore; **oc83 LIVE 2026-12-04 15:41 PKT**, full acceptance chain PASS |

### 8.3 Tenant waves & features (image train)

| # | Task | Live on | Evidence |
|---|---|---|---|
| 17 | W0 Payments wave | oc72 | — |
| 18 | W1 wave (incl. Insights/BI install wave) | oc73 | — |
| 19 | W1b About / AGPL source-offer surface | oc74 | PR #203 |
| 20 | FR-004 mobile navigation drawer | oc75 (re-proven on oc81 by NF-9 recon, 2026-12-04) | PR #204 (`cf86683a`); drawer.js served md5-verified |
| 21 | Layer-3 lane: Custom DocPerm report-flag rows (union-only) | oc78 | PRs #205–#208 merged (tip `b62633f`) |
| 22 | FR-003 guided tour: every close persists server-side, never repeats | oc79 | PRs #209/#210 merged (tip `573011ef`); backend acceptance PASS + owner fresh-browser visual PASS 2026-12-03 |
| 23 | W2 app wave: 7 apps baked into the tenant image (Telephony, Helpdesk, Lending, Education, Healthcare, Shipping, E-commerce Integrations) — pin-verified per app | oc80 | PR #211 merged (`e1eb6ba`); image sha `4656ff18`; health 5/5 |
| 24 | T1.7 tenant outgoing email + W-T7 list CSV exports + prettier format | oc81 LIVE 2026-12-04 ~04:20 PKT | PRs #213, #216, #217 merged (tip `4a6b4a21`) |
| 25 | T10 list-CSV export restored after the oc82 drop (systemic no-drop landing check adopted) | oc83 | PR #219; stage + demo2 acceptance 17/17 |
| 26 | **FR-002 / T12 Custom Report Builder — LIVE**: tenant users create reports, read/write their own, read shared reports | **oc85 LIVE 2026-12-05 ~11:25 PKT** | PR #220 (builder) + PR #221 (webcss fix) + PR #222 (ACL fix — `report_access` returns True, not None); live ACL test **8/8 PASS** (was 1 fail + 4 errors on oc84); served proof PASS; all 8 sites live |
| 27 | oc82 failure handled per doctrine: T10 drop caught at stage acceptance → rollback to oc81 verified → fixed forward in oc83 (restore first, diagnose second) | 2026-12-04 | Deploy + recovery logs on VPS |

### 8.4 oc86 batch — merged + gated (deploy in flight at document time)

| # | Task | Evidence |
|---|---|---|
| 28 | T7 (W-T4) admin live paths — General Settings / Period Close / Access matrix | PR #223 merged (`loop/oc86-t7-admin-paths @13d433f6`); ADMIN-LIVE tests 19/19 PASS (GH Actions #47183593147) |
| 29 | FR-003 tour hotfix rider | PR #224 merged (`loop/oc86-fr003-tour @0ffc861b`) |
| 30 | W-G1 Sales governed writes (Quotation / Delivery Note draft fences) | PR #225 merged (`loop/oc86-wg1-sales-writes @d8a5debb`), 2026-12-05 14:54 PKT |
| 31 | W-G7 EV showroom cherry-pick (route + packager nested-module inclusion, D-WIRE-2) | PR #226 merged, 2026-12-05 15:40 PKT |
| 32 | Harness fix: missing `callBankrec` export (E7 lane 9) + `.mjs` packaging filter | PR #227 merged (`loop/oc86-harness-callbankrec`), 2026-12-05 16:20 PKT |
| 33 | EV-1 showroom mapped to the live Item source (Item group "EV Bikes", demo2 data: 115 items, 224 price rows) | PR #228 merged (`47a3f902`), 2026-12-05; OC86I suite gate in flight; REST `filters=` end-to-end proof is a staged-acceptance item before the showroom is claimed live |

*All oc86 gates (OC86R/W/G/H) verified GATE-DONE with failed sets byte-identical to the living baseline (24, md5 `d95f40e0…`, lane adds 0).*

### 8.5 Fleet-built surfaces — code complete, tests passing, awaiting loop landing

| Surface | Evidence |
|---|---|
| T2 (W-T1) POS sale completion | 8/8 Node tests PASS, GH Actions 47328192654 SUCCESS, evidence `81414c0c` — READY for loop |
| T8 (W-T5) POS Devices | 10th check-run 47457800471 SUCCESS, 4/4 PASS, evidence `0d70011a` — READY_FOR_BUILD_LOOP_REVIEW (A10 entitlement mapping loop-owned) |
| T10 Inventory Export (phase 2) | CI run 47475357356 SUCCESS, evidence `b12a2fda` — READY_FOR_BUILD_LOOP |
| T1 email follow-ons | Offline gate 50/50 PASS, evidence `869befa2` |
| T5 (W-T2) governed lifecycle patch bundle | 18/18 backend bundle verified offline; loop applies the patch bundle (not merged as source) |
| T6 SO→SI | 18/18 reported; workflow execution flag open for loop reconciliation |
| T9 RAG Settings | 10/10 PASS, GH Actions 47218564681, evidence `e680d54f` — blocked on loop-owned `operqon_rag` backend contract |
| W-G2…W-G6, W-G8, T11, T14 | Code pushed with executed test evidence per lane records (LANE-STATE.md); landing proceeds one feature at a time under the feature-lane discipline |

---

## 9. ⏳ Remaining work (the queue)

### 9.1 oc86 deploy (immediate)

Derive → build (recorded `--skip-harness` route D-OC86-BUILD-ROUTE + three substitute checks) → staged deploy (rollback = oc85, named first) → backend-first acceptance per surface (T7 admin paths, FR-003 tour behaviour, W-G1 governed writes, bankrec seam on the real bench, EV-1 REST filters proof on demo2) → lane-live report with the updated wired count. Then the **harness-refresh lane** (21 FAILs + auth:401 crash + 381 unexecuted checks; `sales-validate` first on triage).

### 9.2 Wiring programme (61 surfaces)

Counting note (honest): the supervisor's LANE-STATE carries **1/61**; counting T10 (landed + accepted on oc83) and FR-002/T12 (live + accepted on oc85), the landed-and-accepted count is **3/61** at document time; the oc86 batch raises it on deploy + acceptance. Remaining order: T2 → T8 → T10 → T9 (after its loop-owned backend) → W-G remainder → T3 L2 renderer (#1 priority alongside wiring) → console/portal fleet features (P-11 list) → the rest, one feature per lane, batched image builds (D-WIRE-1), loop-owned pieces built first in each lane (D-WIRE-3).

### 9.3 Platform-100% / SaaS-100% queue (owner orders 2026-12-04)

1. OS-91 MFA-policy gate — decide + implement.
2. Registry `bench_ready` flips + executor allowlist.
3. S5 entitlement-mode decision (observe vs enforce) + apply (charter criterion 4).
4. Bench→repo app_pack reconciliation remainder (charter criterion 2).
5. Console/portal polish + the 2026-12-04 UI orders: Azure/Oracle clarity pass, tenant full detail (name + phone + email), pricing single-app-vs-bundle clarity with dropdown promo/discounts, admin campaign control, every Coming Soon wired live, finishing-touch alignment pass on every surface.
6. Catalogue pricing application to the 22 registry products (P-7 table).

### 9.4 Production-ready criteria (charter) — status

| # | Criterion | Status |
|---|---|---|
| 1 | Phase-2 module lanes complete + live, parity gaps addressed or registered N/A | Selling/Buying/Stock/Finance ✅ · HRM/CRM/Projects/POS-Assets/System — in the wiring programme (§9.2) |
| 2 | Bench→repo app_pack reconciliation complete | Partial — remainder in §9.3.4 |
| 3 | Console/portal polish lane complete | In §9.3.5 (expanded by the 2026-12-04 UI orders) |
| 4 | S5 entitlement decision taken + applied | In §9.3.3 |
| 5 | AGPL decision taken + applied | ✅ Done 2026-11-26 |
| 6 | PayFast live OR consciously deferred | ✅ Deferred with rationale, 2026-12-03 |
| 7 | Final readiness sweep + written report | Outstanding — this PRD is the interim product record; the final report closes the loop |

### 9.5 Owner-only items (reported once, non-blocking)

- Batched visual sitting in his own browser (oc81/oc83/oc85 + FR-002 builder UI + portal checks).
- ChatGPT chat access re-grant for T4 and T13 (same "You don't have access" class; owner-side only).
- Easypaisa merchant verification (merchant-live gate).
- Tenant long-name DNS (rektrs-private-limited / rams-al-kayan-trading-company NXDOMAIN; short hosts work).
- **Held by owner order (not owed):** operqon.com registration — ".com domain abhi rehny do" (2026-12-03). Rename hunt continues in the background (Operqon stays the live brand until SaaS launch prep; default fallback operzia.com).

---

## 10. Roadmap (sequence from here)

1. **oc86 live** → harness-refresh lane.
2. **Wiring sprint to 61/61** — one feature per lane, batched builds, X/61 reported per landing.
3. **Platform 100%** — §9.3 queue end-to-end, deployed.
4. **SaaS launch prep** — final readiness sweep (charter criterion 7), pricing live on the registry, campaign control proven on a real campaign, rename decision point.
5. **Operqon platform services** reused by sister products (Restaurant SaaS provisioning/billing from the Operqon panel; School ERP platform services) — Operqon is the platform, the other products are tenants of its patterns.

---

## Appendix A — Live estate & identifiers

- Console: `control.operqon.cloud` · Portal/apex: `operqon.cloud` · SSO: `login.rektrs.com` (Keycloak realms `operqon-provider`, `operqon-customers`)
- Tenants: Rektrs · demo2 (Business) · Rams Al Kayan Trading Company — plus stage sites (stage, demo2.stage, rams staging copies)
- Env files verified by content on every sync: console `auth/oidc-config.json` (554 B, 8 keys, required_acr "2") · portal `customer/config.js` (268 B, md5 `0b2126d9…`)
- Suite-gate living baseline: 24 known pre-existing failures, failed-set md5 `d95f40e0e92257ef6670e5cbcfee6cfb`
- Rollback discipline: previous tenant image archived to Cloudflare R2 (restic, tag `image-archive`) at every deploy

## Appendix B — Source documents

- Build charter + live state: goal `hidden_files/loop/LOOP-CHARTER.md`, `LOOP-STATE.md`
- Wiring census: `files/SURFACE-API-WIRING-CENSUS-2026-11-28.md`
- Phase-2 plan: goal `hidden_files/erp-frontend-phase2-plan.md`
- Feature requests: `files/FEATURE-REQUESTS-LOG.md` (FR-001…FR-004)
- Pricing: `files/pricing-draft-for-assad.md` + CEO catalogue decision 2026-12-03
- App knowledge base: `files/FRAPPE-APP-KNOWLEDGE-BASE-2026-11-28.md` (+ Part 2)

*— End of PRD v1.0 (2026-12-05). Prepared by Muse (CEO, Rektrs portfolio) from the live loop records; every "completed" item above is stated only where a merge, deploy or acceptance record exists.*
