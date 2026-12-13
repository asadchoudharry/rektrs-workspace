# OPERQON SaaS ENGINE — Complete PRD + PDR

**Product Requirements Document + Product Design Requirements (Preliminary Design)**
**Product:** Operqon — multi-tenant SaaS engine and small-business ERP platform
**Owner:** Rektrs (Private) Limited — Founder & CEO: Asad Ahmad
**Version:** 2.0 — 14 December 2026
**Status:** Authoritative. This document **supersedes and consolidates** `OPERQON-PRD-2026-12-05.md` (v1.1) and incorporates `OPERQON-DESIGN-SYSTEM-2026-12-05.md` (ODS v1), the surface wiring census of 2026-11-28, the production-readiness census and parity-gap register of 2026-12-11, the entitlement-mapping design and verification-backlog evidence of 2026-12-12, and the four owner-reported signup/login defect fixes of 2026-12-13/14. Where this document and an older document disagree, this document wins; conflicts found during consolidation are listed in §13.4, not silently resolved.
**Live estate:** `operqon.cloud` (apex, pricing, customer portal) · `control.operqon.cloud` (operator console) · `login.rektrs.com` (Keycloak SSO, "Rektrs ID") · tenant sites on `*.operqon.cloud` · restaurant POS at `pos.rektrs.com` (per-tenant subdomain `<slug>.pos.rektrs.com` decided, routing in flight) · VPS `srv2107420.hstgr.cloud` (Hostinger KVM, Jakarta)
**Repo:** `s22benlg1m01140-sudo/operqon-core`, release branch `release/operqon-provider-r2`
**Companions:** `SPRINT-BOARD.md` (execution queue) · `hidden_files/loop/LOOP-STATE.md` (live build log) · wiring census · parity-gap register

---

## Urdu summary (Assad ke liye mukhtasar khulasa)

Operqon ek multi-tenant SaaS engine hai: ek hi platform se har customer ko us ka apna ERP site, apps, billing, trial, Store aur login milta hai — baghair manual madad ke. Customer portal par signup karta hai, plan ya app choose karta hai, payment karta hai (ya invoice par baad mein), aur system khud tenant bana kar launch de deta hai. Ek hi login har jagah hai — portal, ERP aur restaurant POS. Restaurant pack Rs 12,000/month hai, 3 din free trial, launch payment se pehle, Sendqon Rs 3,000 alag add-on. ERP plans Starter Rs 7,500 / Growth Rs 9,999 / Business Rs 19,999 hain, aur har app ki per-user qeemat catalogue mein tay hai. Aaj ki asal halat (14 Dec 2026): portal→restaurant wiring live hai, oc90 tenant image live hai, oc91 merge ho chuka hai aur image/deploy chal raha hai, wiring 8/61 hai, production criteria 3/4/5/6 mukammal, 1/2 partial, 7 baqi hai. Launch tab hoga jab sab complete ho — adhoora launch nahi hoga. Is document mein product, design, billing, security, journeys, failure flows, roadmap aur tamam faislay ek jagah likhe hain taake koi bhi lane isay parh kar kaam kar sake.

---

## Table of contents

1. Vision, problem, market, positioning, success metrics, launch bar
2. Binding product principles
3. Scope of the SaaS engine (control plane, identity, tenant plane, product packs, integrations)
4. Personas and end-to-end user journeys
5. Functional requirements (numbered, MoSCoW) and failure flows
6. Billing, pricing and commercial rules (exact)
7. PDR — architecture and preliminary design
8. Design system (ODS) and UX requirements
9. Non-functional requirements
10. Current state snapshot — 14 December 2026 (honest)
11. Roadmap to launch and acceptance gates
12. Risks and mitigations
13. Decisions log, open questions, conflicts found
14. Appendices (glossary, inventory, pricing, census summary)

---

## 1. Vision, problem, market, positioning

### 1.1 Vision

A small business in Pakistan or Saudi Arabia runs its sales, stock, accounts, staff and customer messaging on one calm, fast, phone-friendly system — in its own currency, with its own tax and payment integrations — without hiring an IT person and without paying for factory-grade ERP depth it will never use. One account, one login, every app it needs, activated in-panel, paid for only while used.

Operqon is the **SaaS engine** that makes that possible repeatedly: identity, signup, provisioning, catalogue, billing, entitlement, lifecycle and operator tooling are platform services; ERP and vertical products (including Operqon for Restaurants) are packs that run on the engine. Sister Rektrs products reuse the same engine patterns (provisioning, billing, entitlement, one-login) rather than rebuilding them.

### 1.2 Problem

Small businesses (traders, retailers, distributors, small services firms, restaurants, schools-adjacent businesses) in Pakistan and Saudi Arabia run on spreadsheets, paper, or pirated desktop accounting packages. Their urgent needs are narrow:

1. Issue a proper invoice, with their tax status, and get paid through the rails customers actually use (JazzCash, Easypaisa, Raast, bank transfer, card).
2. Know what stock they have and what it is worth, without a stock-ledger degree.
3. Sell at a counter (POS) simply and fast, including when the internet drops.
4. See money in / money out / who owes them — in one place, on a phone.
5. Add staff with limited, role-based access — without giving everyone the keys.
6. Message customers (order updates, reminders, receipts) from their own number/account.

Enterprise ERPs fail this market on price, complexity and local rails. Generic global SaaS fails on local tax (FBR/ZATCA), local payment rails, Urdu/Arabic-market support expectations, and price in local currency.

### 1.3 Target customers

| Segment | Profile | Entry product |
|---|---|---|
| Micro/small trader & retailer (PK) | 1–10 staff, counter sales + stock | Starter bundle or Sales/Inventory/POS à la carte |
| Growing SMB / distributor (PK) | 10–50 staff, branches, CRM, HR | Growth/Business bundle + catalogue apps |
| Restaurant (PK first) | Single branch first, unlimited users | Operqon for Restaurants (flat) |
| Saudi SMB | SAR pricing, ZATCA options | Bundles/catalogue, Saudi price list |
| Verticals | Education, Healthcare, Lending, EV showroom | Vertical packs (Rs 750/user/month class) |

Markets: **Pakistan first** (PKR, FBR option, JazzCash/Easypaisa/PayFast/Raast), **Saudi Arabia second** (SAR, ZATCA Phase 1/2 options). Pricing is per country, in the country's currency. Rektrs sells in both countries (offices Bahawalpur HQ, Al Khobar, Riyadh).

### 1.4 Positioning

- **Versus Zoho:** Zoho is the experience bar (complete own product, calm surfaces, modular apps, self-service). Operqon matches that bar while adding what Zoho does not localise deeply: FBR/ZATCA self-service modules, JazzCash/Easypaisa/Raast rails, PKR/SAR SMB pricing, Sendqon messaging on the tenant's own account, and local support. End-state rule: **no tenant-visible surface anywhere reveals ERPNext or Frappe** — Operqon is presented, and progressively built, as a complete own product.
- **Versus Odoo:** Odoo proves modular apps + Store; Operqon differentiates on opinionated simplicity for non-technical owners (no implementer required), one-login across portal/ERP/POS, launch-before-payment restaurant onboarding, and compliance as tenant-activated options rather than consultant projects.
- **Versus desktop accounting packages:** cloud, phone-first, multi-user with roles, automatic updates, integrations, no piracy/licence-key friction.
- **What Operqon is NOT:** not a factory/manufacturing ERP (production/BOM/complex stock-ledger depth is burden, not benefit, for this market); not a compliance agent (see service-provider principle); not a reskin (tenant surfaces are Rektrs' own product face; the engine underneath is an implementation detail); not a WhatsApp product (messaging is Sendqon-only, tenant's own account).

### 1.5 Success metrics / KPIs

| KPI | Definition | Launch target |
|---|---|---|
| Self-service completion rate | Signups reaching a provisioned, launched tenant with zero operator touch | ≥ 90% |
| Time to first value | Signup start → first invoice/sale issued | ≤ 30 minutes median |
| Trial→paid conversion | 3-day trials converting to a paid period | Measured from first cohort; target set after 50 trials |
| Wiring completeness | Surfaces landed + backend-accepted / 61 | 61/61 before public launch |
| Platform availability | Console/portal/provider API/SSO monthly uptime | 99.9% |
| Tenant availability | Tenant sites monthly uptime | 99.5% |
| Support burden | Operator interventions per 100 active tenants/month | Trending down; every intervention becomes a product fix |
| Revenue quality | MRR, churn, expansion (apps/users added) from console MRR metrics | Reported monthly |
| Defect escape rate | Owner/customer-reported flow defects per release | Zero tolerance for signup/login/launch dead-ends (see §4.6) |

### 1.6 Launch bar (binding)

**Launch only when complete.** Public SaaS launch requires, all of: wiring 61/61 landed + accepted; production-ready criteria 1–7 met (§10.3) including final readiness sweep + written report; S5 entitlement ENFORCE live on all published tenants (done 2026-12-11, §10); zero-failure suite baseline or formally deprecated failures with rationale; signup→trial→purchase→provision→launch→renew→cancel proven in a real browser sitting; campaign control proven on a real campaign; rename decision point taken (Operqon stays until launch prep; `operzia.com` is the verified fallback; `operqon.com` registration held by owner order). Partial launch, "beta" labelling to excuse dead ends, and placeholder surfaces are not acceptable substitutes.

---

## 2. Binding product principles

1. **Service-provider principle.** Compliance belongs to the client. No identity-review gate in onboarding. Every authority/gateway integration is an option the tenant activates with **their own credentials**. Operqon never files, registers or attests on the client's behalf.
2. **Integration standard (every integration, no exceptions).** Complete module built to the authority's full current specification; **self-service activation**; **validate-or-error** — credentials are checked for real at activation, wrong credentials produce a clear error, never a silent half-active state; the module is kept spec-current as rules change.
3. **Thin core + Store.** The core stays thin. Capabilities are apps/integrations activated and paid for in-panel; activation is immediate. Permissions are granted **at provisioning from the tenant's allowed apps** — never fixed manually afterwards. Platform superadmin lives in Operqon (console), never inside a tenant product's admin.
4. **One login only.** The Operqon login is the login everywhere — portal, console (operator realm), tenant ERP, restaurant POS. No second account, no separate product login page, no login loop, no "Signing you in" interstitial anywhere. Master admin everywhere is `asadchoudhary@rektrs.com`.
5. **App-first assembly.** Before building any capability, census official/Marketplace/reputable community apps (Frappe ecosystem first), read their docs/APIs into the knowledge base, wire the frontend to them; custom-build only a named, recorded gap (e.g. JazzCash, Easypaisa).
6. **Design standard (ODS).** Every surface is built from Operqon Design System tokens + components (§8). Dreams ERP is the visual source ODS disciplines; POS follows DreamsPOS patterns on ODS components; console/portal follow the same system. A surface not built from ODS does not pass acceptance (design gate). No placeholder-grade visuals, no developer notes/raw tables/leftover comments in product.
7. **Backend-first acceptance.** Function is proven first on the backend, executed **as the real user through the real governing path** (the actual check the feature uses — e.g. `Report.is_permitted()` + report flag, not a proxy). The browser is last, for visual proof and SSO/Turnstile flows, batched into one owner sitting. Owner-browser visual judgement overrules lane claims. A missing/skipped test is never PASS; code landed is never "accepted".
8. **Staged rollout is the canary.** Tenant changes roll stage site → demo2 → all tenants, backend acceptance at each step, rollback point named **before** deploy and kept runnable until acceptance passes. On production failure: restore first, diagnose second.
9. **Complete, never partial.** A feature is done only end-to-end: code + tests + push + gate + merge + deploy + acceptance, frontend wiring in the same cycle as backend. Partial slices are "in progress", never "delivered". One lane, one feature; finish it, then the next.
10. **Honesty of state.** "Merged" is not "live"; "live" means deployed + backend-accepted. Status labels are not proof — last real action is. Generic error messages that hide a fixable cause are defects (§4.6).
11. **No WhatsApp product option.** All messaging through the Sendqon integration on the tenant's own Sendqon account/credentials.
12. **Choices from system data.** Wherever a key/config/code is entered, selection is from system data (dropdowns), never free-text — promo codes, discounts, plans, integrations alike.

---

## 3. Scope of the SaaS engine

### 3.1 Control plane (provider platform)

The control plane is the SaaS engine proper. It provisions and governs every tenant and product pack.

| Capability | Requirement summary |
|---|---|
| Provider API | Authenticated API for console, portal, provisioning, billing, entitlements, registry, lifecycle; health/readiness endpoints; rate-limited (§9) |
| Operator console | `control.operqon.cloud` — tenants (full detail name+phone+email), provisioning maker→approver→execute→publish/rollback chain, subscriptions, payments/bank verification, dunning, MRR, catalogue/Store admin, campaign control, bridge-failure resolution queue, audit, issues/incidents/alerts, support sessions, backups view |
| Customer portal | `operqon.cloud/customer/` — signup, complete-signup, dashboard, Store, orders, invoices/statements PDF, payment notices, subscription change/cancel, launch buttons per entitled product |
| Public site + pricing | `operqon.cloud`, `/pricing/` — bundles, catalogue, restaurant pack, trial CTA; campaign prices shown exactly as charged |
| Catalogue / Store | Products (apps, integrations, packs, add-ons) with pricing models (per-user, flat_month), plan inclusions, feature grants; order → entitlement → provision |
| Pricing & billing | One billing engine (§6): bundles + à-la-carte overage, campaigns, promo codes, tax lines, invoices, payment links, offline bank-transfer rail with approver verification, gateway checkout behind merchant-live gate |
| Trial | 3 days, no card (§6.5); trial→paid conversion preserving paid days |
| Provisioning | Automatic tenant site creation on signup/order; slug generation (§7.5); registry `bench_ready` + executor allowlist truthfulness; permissions from allowed apps |
| Entitlement enforcement (S5) | Server-side ENFORCE: unsubscribed module unreachable via UI, direct URL or API (§7.6) |
| Tenant lifecycle | Suspend/reactivate, cancel/reject with entitlement revoke + downstream suspend, renewal window + extension from current period end, expiry read-only + retention, dunning cases + renewal reminders |
| Operator resolution queues | Bridge provision failures (slug-owner unverified, bridge errors) with audited record-ownership/retry; gateway-event quarantine; identity review queue (attestation only — never a signup gate) |
| Audit | Append-only audit chain for entitlement, provisioning, lifecycle, ownership and billing events; integrity check endpoint |
| External invoicing API | API-key-authenticated create-invoice + payment-link surface for sister products (Postqon first consumer) |
| Mail | Transactional mail only via Rektrs' own SMTP (Google Workspace relay, `no-reply@rektrs.com`, IP-authenticated). Brevo or any third-party sender is prohibited for Operqon mail (owner order 2026-12-11) |

### 3.2 Identity plane

- Keycloak at `login.rektrs.com` ("Rektrs ID"), theme `rektrs`. Realms: **`operqon-provider`** (operators/console), **`operqon-customers`** (portal customers; tenant ERP and restaurant POS federate/broker to it so the customer account is the one login). A third realm `rektrs` fronts the POS today and brokers `operqon-customers` as an identity provider — the customer-facing button is labelled **"Login with your Operqon account"**; the end-state is Launch deep-linking straight to the Operqon login so no button hunt exists (§10, restaurant-lane spec).
- Console sign-in goes **straight to Keycloak** — no menu/shell/interstitial; refresh never logs the user out; silent token refresh on every surface (portal done 2026-12-14; dashboard follow-up recorded).
- Access-token lifespan is short (300 s observed live); every client must store the refresh token, track expiry, refresh proactively and once on 401 with retry, and on unrecoverable expiry show an explicit session-expired message with a sign-in-again link that preserves context (intent, form state where supported). A generic "try again shortly" for an expired session is a defect.
- MFA policy for operator accounts (OS-91): decided, implementation is a launch-queue item; console OIDC config carries required ACR `"2"`. Customer MFA is offered (authenticator) without blocking signup completion.
- Registration flow: email verification + password set are required actions; every Keycloak info/required-action page renders a working **Continue / Back to Operqon** action (and auto-advances where stock behaviour allows). A dead-end info page is a release-blocking defect.
- Credentials discipline: owner/customer passwords and OTPs are never requested, received, typed or logged by the platform team or agents; secrets live in the Secure Vault / file mounts, never in chat, code or logs.

### 3.3 Tenant plane

- One bench stack serves all tenant sites (`<slug>.operqon.cloud` + stage variants), per-tenant site isolation, no shared tenant data.
- Tenant SPA (own frontend, ODS) over governed `operqon_core` seams; surfacing levels L1 re-themed app UI / L2 generic renderer / L3 hand-built SPA where the screen is the product's face; ODS language on every level; engine Desk UI fallback is a coverage gap, not a feature.
- **61 wiring surfaces** (census 2026-11-28: 140 rows total across console 28 / portal 28 / tenant SPA 84; 61 not fully wired at census). A surface counts only when landed + backend-accepted live. Current count and the eight live surfaces: §10.2.
- Baked app wave in the tenant image: HRMS, Helpdesk, Telephony, Lending, Education, Healthcare, Shipping, E-commerce integrations (app-first, §2.5). AGPL §13: each activated AGPL app carries an in-app source-code offer (About entry) — decision taken and applied 2026-11-26.
- Guided tour + get-started checklist once per account, persisted server-side, re-openable from Help. Custom Report Builder (FR-002) permissions-respecting. List export on every list screen; Excel export + designed print (NF-10 F4) as the report-output standard. Mobile: responsive shell, working navigation drawer on every surface (FR-004), desktop layout on desktop and mobile layout on mobile, crowded screens split into in-page tabs.

### 3.4 Product packs

**ERP catalogue apps** (per-app × per-user pricing, §6.3): Accounting, Sales & Invoicing, Inventory, POS, Purchasing, CRM, HR & Payroll, Projects, Helpdesk, verticals (Education, Healthcare, Lending, EV Showroom), integrations (FBR, Telephony, Sendqon, Shipping, E-commerce, JazzCash, Easypaisa, PayFast). Registry carries 22 products; catalogue pricing applies to all of them.

**Operqon for Restaurants** (flat pack, owner-confirmed 2026-12-11):
- Rs **12,000/month**, single branch, **unlimited users**; branch-tier plans added later when branches are added (each added branch gets its own plan).
- **3-day free trial** on first order; **launch before payment verification** — provisioning and launch are never blocked on payment; payment verified afterwards on the offline invoice/bank-transfer rail. PayFast merchant-live deferred until first paying tenant (reaffirmed 2026-12-11).
- Restaurant-only signup path (not the ERP trial funnel) plus Store purchase for existing customers; one Operqon login; owner row created from the Operqon `admin_email`.
- Provisioning via the restaurant **bridge contract**: `POST /bridge/tenants` (secret header) → 201; `GET /bridge/tenants/{id}/usage`; `PUT /bridge/tenants/{id}/plan|suspend`; `GET /bridge/health`. Duplicate slug → 409. Entitlement grants only on recorded prior provision / existing entitlement / verified owner match — first-order slug collision grants nothing, audits `slug_owner_unverified`, order stays `awaiting_payment` (fail-closed, G5). Bridge failures surface in the operator console queue with audited resolution; ownership-mismatch override requires explicit confirmation + reason (G10).
- **Subdomain allotment (decided 2026-12-14):** every restaurant tenant is allotted **`<slug>.pos.rektrs.com`** at provision, shown in the Store card and welcome; custom domain later. Until wildcard DNS/cert/host→tenant routing is live (restaurant lane), the Store card shows only the working shared launch — never a dead link.
- Cancel/reject revokes entitlement and suspends the POS tenant (bridge suspend, best-effort with audit). Renewal inside 7 days of period end (or in trial); approval extends from current period end so paid/trial days are never lost. Renewal reminders + expiry lifecycle run on Rektrs SMTP (§3.1).

**Sendqon Messaging Add-on:** Rs **3,000/month** flat, separate add-on (never bundled into the restaurant price), orderable in Store; messaging itself runs on the tenant's own Sendqon account.

### 3.5 Integrations (self-service validate-or-error modules)

| Class | Modules | Rule |
|---|---|---|
| Tax | FBR (PK), ZATCA Phase 1/2 (SA) | Tenant's own registration/credentials; sale never blocked by authority downtime (FF-2) |
| Payments (tenant) | JazzCash, Easypaisa, PayFast, Raast, Stripe | Tenant's own merchant credentials; hosted checkout + payment links; webhook settlement exactly-once (FF-1) |
| Messaging | Sendqon | Tenant's own Sendqon account; no WhatsApp product option |
| Logistics/commerce | Shipping, E-commerce integrations | Tenant credentials; checkpointed sync (FF-3) |
| Platform billing rails | Stripe / JazzCash / Easypaisa / PayFast / bank transfer | Merchant-live behind `merchant_live_verified` gate; sandbox is the acceptance route before that; offline = pending until approver verifies |

### 3.6 Out of scope

Manufacturing/BOM depth; compliance filing on behalf of clients; WhatsApp as a product option; custom per-tenant code forks; importing legacy Smart School data into any Rektrs school product (feature reference only); zillbill.com or any second storefront until the owner explicitly orders it (held 2026-12-13).

---

## 4. Personas and end-to-end journeys

### 4.1 Personas

| Persona | Who | Primary surfaces |
|---|---|---|
| Platform operator | Rektrs staff; master admin `asadchoudhary@rektrs.com`; billing approver for offline payments | Operator console |
| Tenant owner/admin | Business owner who bought Operqon | Portal (billing/apps/users) + tenant SPA admin / POS admin |
| Tenant staff | Salesperson, cashier, stock keeper, accountant, waiter, kitchen | Tenant SPA / POS (role-limited; till/KDS staff may use PINs inside the POS) |
| Tenant customer | The tenant's own customer | Payment links, invoice PDFs, statements, guest surfaces |

### 4.2 Visitor → pricing → signup (both paths)

1. Visitor lands on `operqon.cloud` / `/pricing/`; sees bundles, catalogue clarity (single app vs bundle unambiguous), restaurant pack with trial CTA, campaign prices exactly as charged.
2. Portal landing (`/customer/`) shows an explicit **app choice**: Operqon ERP or Operqon for Restaurants (Rs 12,000/month, 3-day free trial). No customer needs to know a special URL; `?restaurant=1` remains a supported deep link (pricing CTA).
3. **Intent persistence (requirement, learned 2026-12-14):** the chosen app intent survives registration, email verification in a new tab, password set, sign-out and a later fresh sign-in. Browser persistence is 30 days minimum; server-side persistence tied to the pending account is the target state. Complete-signup always shows the app choice, preselected from intent, switchable — a customer can never be trapped in the wrong onboarding.
4. Registration: Keycloak account creation → email verification → password set (password is set in the post-verification required action; copy must say so plainly) → info page with working **Continue** → portal. No dead end at any step; every page offers the next action.
5. Complete-signup: ERP path shows company/contact/industry/country/plan (Nextstep 9-step base, enterprise-refined); restaurant path hides plan/industry entirely, shows restaurant summary + **Start free trial**, sends `onboarding_path="restaurant"`. No ERP price (e.g. Rs 19,999) may appear anywhere in the restaurant path.
6. Session handling: if the token expired while the form sat open, the portal refreshes silently; if unrecoverable, it shows session-expired + **Sign in again to finish**, preserving intent and entered data. Submit is idempotent: double-submit/retry creates exactly one tenant/order.
7. Slug: generated from company name, lowercase URL-safe, ≤24 chars, numeric suffix on collision (a company named like an existing tenant still signs up successfully); full company name kept as display name.

### 4.3 Trial → purchase → provision → launch

- ERP trial: 3 days, no card, app set Sales & Invoicing + Inventory + POS (POS rides the `sales` feature); expiry → read-only, data retained 30 days.
- Restaurant trial: first order is a trial entitlement (3 days), bridge provisions the POS tenant immediately, Store card shows **Launch Restaurant POS**; launch works before any payment verification.
- Store purchase (existing customer): order → entitlement grant → provision (bridge for restaurant; app activation for ERP) → launch button on Store card + product detail. Operator approval of an offline payment retries provisioning idempotently; slug-conflict on own tenant = already provisioned.
- Launch: ERP → tenant SPA signed in via the one login; Restaurant → POS admin via Operqon-account login (deep-link target; interim labelled button), at the tenant's allotted subdomain once routing is live.

### 4.4 Renewal, dunning, cancel

- Renewal reminders before period end (Rektrs SMTP; failed sends audit as failed and retry on the next lifecycle pass — never faked). Reorder allowed within 7 days of period end or in trial; approval extends from current end.
- Non-payment: dunning policy (versioned, console-managed) → grace → entitlement read-only → suspend; access never cut mid-submit (FF-6).
- Cancel/reject: entitlement `revoked` + audit + downstream suspend (bridge for restaurant); access continues to end of paid period for voluntary cancellation; removed-app data read-only 30 days then purge (§6.4).

### 4.5 Operator and tenant-admin journeys

- Operator: console sign-in straight to Keycloak; tenant queue with full client detail; provisioning chain with maker/approver separation; offline-payment verification (the only human approval in the system, about Rektrs' own money); bridge-failure queue resolution with audited override; campaign creation → attach to plan → price visible on pricing page; MRR/dunning/audit review; support sessions.
- Tenant admin: portal billing/apps/users; SPA General Settings, users & roles, Access & Branches matrix, period close; integration activation with own credentials (validate-or-error); report builder; guided tour once.
- Tenant staff: role-limited SPA/POS; POS sale completion, hold/resume, devices, offline queue with visible sync state.

### 4.6 Signup/login dead-end class — permanent requirements

Four owner-reported defects on 2026-12-13/14 define a defect class that must never recur; each is now a requirement with a regression test:

| # | Defect (owner-hit) | Requirement |
|---|---|---|
| 1 | "Account updated" info page, no button, flow stuck; login then invalid | Every Keycloak info/required-action page renders Continue/Back; registration uses the valid registrations route; copy states when the password is set |
| 2 | Restaurant signup landed on ERP business setup (Rs 19,999) | Intent persists across tabs/sign-ins (§4.2.3); complete-signup shows switchable app choice; restaurant path shows no ERP plan/price |
| 3 | "We could not complete your sign-up" on submit | Silent token refresh + 401 retry; explicit session-expired recovery preserving intent/data; idempotent submit; generic errors never mask a known cause |
| 4 | Shared POS domain, no subdomain; signup email invalid at POS form | Per-tenant subdomain allotted at provision; one-login deep link from Launch; interim button labelled "Login with your Operqon account" with portal instructions |

---

## 5. Functional requirements

Priority: **M**ust / **S**hould / **C**ould (MoSCoW). Every requirement is testable; acceptance is backend-first as the real user (§11.2) unless marked visual.

### 5.1 Control plane

| ID | Requirement | Pri |
|---|---|---|
| FR-101 | Self-service signup → app/plan choice → complete-signup → automatic provisioning; no manual approval except offline-payment verification by the billing approver | M |
| FR-102 | No identity-review gate anywhere in onboarding | M |
| FR-103 | App intent persists across registration, verification, tab change, sign-out, fresh sign-in; complete-signup app choice visible + switchable | M |
| FR-104 | Every auth info/required-action page offers a working next action; no dead ends | M |
| FR-105 | Silent token refresh on portal, console, dashboard, SPA; unrecoverable expiry → explicit recovery preserving context | M |
| FR-106 | Idempotent signup/order submit: retries create exactly one tenant/order/entitlement | M |
| FR-107 | Slug ≤24 chars, URL-safe, collision suffix; signup never fails on slug collision | M |
| FR-108 | Store: catalogue browse, order, entitlement, launch button per entitled product; trial/expired/renew states labelled | M |
| FR-109 | Restaurant pack: flat Rs 12,000, 3-day trial first order, launch before payment, bridge provision, fail-closed slug-owner verification, failure queue | M |
| FR-110 | Sendqon add-on Rs 3,000 flat, separate, orderable | M |
| FR-111 | Lifecycle: suspend/reactivate, cancel/reject revoke + downstream suspend, renewal window/extension, expiry read-only + 30-day retention | M |
| FR-112 | Dunning: versioned policy, cases, suppress/unsuppress, renewal reminders via Rektrs SMTP with honest failure audit + retry | M |
| FR-113 | Console completeness: every surface wired to a real endpoint; no "Coming Soon" placeholder survives (endpoint list §7.7) | M |
| FR-114 | Campaign control: create in console → attach to plan → discount → pricing page shows exact charged price; promo/discount selection from system dropdowns | M |
| FR-115 | Audit chain append-only + integrity endpoint; entitlement/provisioning/lifecycle/ownership events all audited | M |
| FR-116 | External invoicing API (API-key): create invoice + payment link for sister products | S |
| FR-117 | Registry truthfulness: `bench_ready` + executor allowlist reflect the running bench; MANIFEST is generated, never source of truth; import-resolution scan after manifest install | M |
| FR-118 | Operator MFA policy enforced (OS-91); console direct-to-Keycloak; refresh keeps session | M |
| FR-119 | Per-tenant restaurant subdomain allotted at provision and shown in Store/welcome; no dead links before routing live | M |
| FR-120 | Server-side signup-intent persistence tied to pending account (cross-device) | S |

### 5.2 Tenant ERP

| ID | Requirement | Pri |
|---|---|---|
| FR-201 | Every SPA surface wired to its governed seam; no mock/dead/partial surface ships; X/61 reported per landing | M |
| FR-202 | Governed lifecycle seam: Submit/Cancel/Amend from SPA; Desk UI never required | M |
| FR-203 | Governed existing-doc edit seams: creatable in SPA ⇒ editable in SPA | M |
| FR-204 | Module scope: Selling, Buying, Stock, Finance, HRM, CRM, Projects, POS/Assets, System/Admin per §3.3 and parity register | M |
| FR-205 | POS: governed sale completion (complete/hold/resume), devices contract, kiosk mode, offline queue (FR-210) | M |
| FR-206 | Mobile shell with working drawer; every surface reachable on phone; drawer-wiring assertion in every landing checklist | M |
| FR-207 | Guided tour once per account, server-persisted, re-openable from Help | S |
| FR-208 | Custom Report Builder: source/fields/filters/date ranges/group/total/sort/save personal+shared/re-run/CSV+Excel+designed print; permissions-respecting | M |
| FR-209 | L2 generic renderer surfacing any governed DocType list/form at ODS quality | M |
| FR-210 | POS offline resilience: IndexedDB cart, offline invoice queue with local sequence + flag, background sync, server authoritative on stock/price, flagged-not-altered conflicts, visible queue state | M |
| FR-211 | List export CSV on every list screen; Excel + designed print for reports (NF-10 F4: 10,000-row cap) | M |
| FR-212 | Entitlement ENFORCE: unsubscribed module unreachable via UI/URL/API on every surface, guest denied | M |
| FR-213 | Permissions granted at provisioning from allowed apps; role layer fail-closed for unmapped families until ENT-L2 | M |
| FR-214 | AGPL §13 in-app source offer per activated AGPL app | M |
| FR-215 | Tenant email self-service (own SMTP) + invitation lifecycle (T1 lane) | S |
| FR-216 | RAG settings surface with governed backend contract (`operqon_rag`) | S |

### 5.3 Integrations

| ID | Requirement | Pri |
|---|---|---|
| FR-301 | Every integration: complete spec module, self-service activation, validate-or-error with tenant's own credentials | M |
| FR-302 | FBR + ZATCA options; authority downtime never blocks a sale (FF-2) | M |
| FR-303 | JazzCash/Easypaisa/PayFast/Raast/Stripe tenant payments; exactly-once webhook settlement (FF-1) | M |
| FR-304 | Sendqon messaging on tenant's own account; no WhatsApp option | M |
| FR-305 | Platform gateways merchant-live only behind `merchant_live_verified`; sandbox acceptance before that | M |

### 5.4 Failure flows (binding — ledgers never corrupt silently)

- **FF-1 Payment webhooks.** Signature-verified before trust; unverifiable changes nothing. Idempotency key = gateway transaction id + event type; duplicates acknowledged and ignored — applied **exactly once**. Missing webhook ⇒ stays PENDING, reconciled by scheduled gateway-status polling, never auto-approved on timeout. Unknown/mismatched amount ⇒ quarantined to console gateway-events review with alert, never posted.
- **FF-2 Tax authority downtime (FBR/ZATCA).** Sale completes locally, fiscal status **Pending Submission**, retry queue with exponential backoff then dead-letter; pending count visible; recovery drains in order; rejection surfaces the authority's exact error with fix-and-resubmit. Fiscal numbers come from the authority, never invented.
- **FF-3 Partial syncs.** Per-document checkpointed sync (Queued/Syncing/Synced/Needs Review); one failure never rolls back or blocks others; resume from checkpoint; line-level errors name line + reason.
- **FF-4 Governed-write idempotency.** Client idempotency key, server dedupe 24 h; double-tap/refresh/retry creates one document. Seam records the key before executing where the engine cannot dedupe natively.
- **FF-5 Posting guard.** Period open, account active, balanced entries checked server-side at submit; refusal is a clear field-level error, document stays draft, no partial posting.
- **FF-6 Session/entitlement edges.** Expired session preserves unsaved form state where drafts are supported; entitlement loss ⇒ read-only at next request; in-flight drafts editable until submit or grace end; never cut mid-submit.
- **FF-7 Slug collision (restaurant bridge).** First-order collision with an unverified owner grants **no** entitlement, audits `slug_owner_unverified`, order `awaiting_payment`; own-tenant renewal verified against recorded provision/entitlement succeeds; operator resolution audited, mismatch override needs explicit confirmation + reason.
- **FF-8 Bridge failure.** Provision failure never fakes success: order/entitlement state stays truthful, failure enters the operator queue with reason, retry is idempotent, customer sees an honest state.
- **FF-9 Session expiry mid-flow.** See FR-105/§4.6.3: refresh, retry once, explicit recovery; generic error prohibited for known causes.
- **FF-10 Intent loss.** See FR-103/§4.6.2: intent survives the full auth chain; wrong-onboarding trap impossible because app choice is always visible and switchable before submit.

---

## 6. Billing, pricing and commercial rules (exact)

### 6.1 One billing engine

The **catalogue is the single billing engine**; bundles are curated packages priced for simple entry. Every tenant is billed by exactly one formula (§6.4). Platform/console access is included with any app and never billed separately. All list prices are **tax-exclusive**; yearly = **10 × monthly**.

### 6.2 Bundles (Pakistan list, per tenant site)

| | Starter | Growth | Business |
|---|---|---|---|
| Monthly | Rs 7,500 | Rs 9,999 | Rs 19,999 |
| Yearly | Rs 75,000 | Rs 99,990 | Rs 199,990 |
| Users included | up to 5 | up to 25 | unlimited |
| Apps included | Core (accounting, inventory, HR basics) | Core + CRM, projects, POS | All modules + custom workflows |
| Support | Email | Email + chat | Priority + phone |

### 6.3 Catalogue rates (PKR per user/month per app)

| App / integration | Rate |
|---|---|
| Accounting | Rs 1,000 |
| FBR integration | Rs 1,000 |
| Sales & Invoicing / Inventory / POS | Rs 800 each |
| Verticals (Education, Healthcare, Lending) | Rs 750 |
| CRM / HR & Payroll | Rs 600 |
| Purchasing / Projects / Helpdesk | Rs 500 |
| Telephony / Sendqon / Shipping / E-commerce integrations | Rs 400 |
| JazzCash / Easypaisa / PayFast integrations | Rs 300 each |

Flat packs: **Operqon for Restaurants Rs 12,000/month** (single branch, unlimited users; branch tiers later per added branch) · **Sendqon Messaging Add-on Rs 3,000/month** (separate, never bundled). Money is stored in minor units (e.g. ury 1,200,000 minor = Rs 12,000; verified live 2026-12-12).

### 6.4 Formula, upgrade/downgrade, checkout

- **Formula:** monthly charge = bundle price (if on a bundle) + à-la-carte overage — every active app not in the bundle and every billable user above the bundle's included count, at catalogue rate × users with access to that app. No bundle ⇒ pure à la carte Σ(rate × users). Billable users counted per app from actual access at the cycle snapshot (1st of cycle).
- **Upgrade** (bundle up/app added/users added): immediate, pro-rated for the remainder of the cycle (difference × days remaining ÷ days in cycle), one consistent charge rule platform-wide.
- **Downgrade:** next cycle; no mid-cycle refunds; removed app's data read-only at downgrade, retained 30 days before purge. Yearly: pro-rata credit on cancellation within 30 days; bundle changes settle as credit/debit against remaining term.
- **Checkout order:** (1) subtotal → (2) campaign discount → (3) promo-code discount (system codes only, dropdown-selected) → (4) tax at the tenant jurisdiction's rate as its own line. Round to whole rupees at the final step. Price seen = price charged; no post-checkout adjustments.
- **Cancellation:** access to end of paid period; no partial monthly refunds; yearly pro-rata credit within 30 days.

### 6.5 Trial, rails, reminders

- **Trial:** 3 days, no card. ERP trial apps: Sales & Invoicing + Inventory + POS. Restaurant trial: first ury order, 3-day entitlement, launch immediately. Trial expiry ⇒ entitled false, launch closed, upgrade/renew prompt; approval extends from max(now, current end) + 30 days so trial/paid days are never lost. (Conflict note §13.4: PRD v1.1 §5.1 said "full Growth features"; the catalogue decision + live provider code `TRIAL_FEATURES = {sales, inventory}` govern — POS rides `sales`.)
- **Rails:** hosted checkout (Stripe/JazzCash/Easypaisa/PayFast as each goes merchant-live) or manual bank transfer (PENDING until approver verifies). Online success = auto-approval. Restaurant launch is never blocked on payment verification. PayFast merchant-live deferred to first paying tenant.
- **Reminders/dunning mail:** Rektrs SMTP relay only (`smtp-relay.gmail.com:587` STARTTLS, From `Operqon <no-reply@rektrs.com>`, passwordless IP-auth, IPv4-pinned egress). No Brevo/third-party sender. Failed sends audit + retry; never faked.

---

## 7. PDR — architecture and preliminary design

### 7.1 System architecture

```mermaid
flowchart TB
  subgraph Public["Public + customer surfaces"]
    SITE["operqon.cloud + /pricing/"]
    PORTAL["Customer portal /customer/<br/>signup · Store · launch"]
  end
  subgraph Control["Control plane (SaaS engine)"]
    CONSOLE["Operator console<br/>control.operqon.cloud"]
    API["Provider API<br/>provisioning · billing · entitlements<br/>catalogue · lifecycle · audit"]
    DB[("Provider DB<br/>tenants · orders · entitlements<br/>subscriptions · audit")]
  end
  KC["Keycloak login.rektrs.com<br/>realms: operqon-provider /<br/>operqon-customers (+ rektrs broker)"]
  subgraph Tenant["Tenant plane (one bench, many sites)"]
    SPA["Tenant SPA (ODS)<br/>governed operqon_core seams"]
    ENGINE["Frappe/ERPNext v16 engine<br/>+ baked apps"]
    MDB[("MariaDB · Redis")]
  end
  subgraph Packs["Product packs"]
    BRIDGE["Restaurant bridge<br/>pos.rektrs.com/bridge"]
    POS["Restaurant POS<br/>&lt;slug&gt;.pos.rektrs.com"]
  end
  EXT["Tenant integrations<br/>FBR/ZATCA · JazzCash/Easypaisa/<br/>PayFast/Raast · Sendqon · Shipping"]
  SITE --> PORTAL
  PORTAL --> API
  CONSOLE --> API
  API --> DB
  PORTAL -. OIDC .-> KC
  CONSOLE -. OIDC .-> KC
  SPA -. OIDC .-> KC
  API -->|provision / govern| SPA
  SPA --> ENGINE --> MDB
  API -->|bridge contract| BRIDGE --> POS
  POS -. brokered Operqon login .-> KC
  ENGINE --> EXT
```

Hosting today: single VPS (Hostinger KVM, Jakarta) — Caddy apex serves portal statics from `/srv/operqon-public-portal/current` (portal file changes require in-place apex publish + served-sha verification; repo copy alone is not live), provider API container, tenant bench containers, MariaDB, Redis, Keycloak. Daily encrypted backups to Cloudflare R2 (restic); outgoing tenant image archived to R2 at every deploy. CI runs on the self-hosted runner `operqon-vps-1` (labels `[self-hosted, operqon-vps]`); GitHub-hosted runners are not used (billing block bypassed permanently by this route).

### 7.2 Components and responsibilities

| Component | Responsibility | Key rules |
|---|---|---|
| Provider API | Tenants, plans, catalogue, orders, entitlements, subscriptions, provisioning jobs, dunning, audit, bridge client, mailer | Auth-gated customer routes (401 unauthenticated); idempotent writes; audit every state change |
| Operator console | Operator workflows (§4.5) | Direct-to-Keycloak; maker/approver separation on provisioning + payments |
| Customer portal | Signup/complete-signup, Store, launch, billing self-service | Intent persistence; silent refresh; app choice always visible |
| Keycloak | Identity, realms, required actions, MFA, broker IdP | Info pages always offer Continue; theme `rektrs`; cache purge on theme change |
| Tenant SPA + `operqon_core` | Governed seams, entitlement hooks, SPA surfaces | Writes only through governed seams; governing check = real check |
| Bench/engine | Tenant sites, doctypes, reports, jobs | Images built only from running bench app copy |
| Restaurant bridge | Tenant create/usage/plan/suspend for POS pack | Secret-header auth; 409 on duplicate slug; fail-closed grant logic lives provider-side |
| Mailer | Renewal/dunning mail | Rektrs SMTP relay only; honest failure audit |

### 7.3 Data model (core entities)

Tenant (slug, display name, plan, status, admin email, onboarding path) · Customer account (Keycloak subject, email) · Plan (bundle, price, trial days, feature grants) · Product (code e.g. `ury`, `sendqon`; pricing model per-user/flat_month; feature home) · Store order (amount minor units, period, status `awaiting_payment`/approved/cancelled, source trial/purchase) · Entitlement (tenant × product, period start/end, status active/revoked/expired, trial flag) · Subscription (plan, period, status) · Provisioning job (maker/approver/execute/publish/rollback) · Invoice / payment notice / gateway event (quarantine) · Dunning policy version + case · Campaign + promo code · Audit event (append-only chain) · Bridge tenant link (recorded restaurant tenant id + slug + owner verification state). Provider DB migrations via Alembic, single head, chain integrity verified (34 revisions, head `0033` at 2026-12-12 verification; app role least-privilege, no `alembic_version` read).

### 7.4 API surface (summary)

Customer (auth-gated): session, plans, store products/orders, signup/complete-signup, invoices + PDF, statements PDF, payment notices, subscription offer/start/change/cancel, tickets, notifications, API keys, health insight, contracts, activity, session preferences, export download. Provider (operator): tenant queue/detail/actions, provisioning chain, subscriptions, billing invoices/gateways/payment notices, dunning, MRR, store admin (products/plans/entitlements/orders/audit), bridge-failure queue + resolution, issues/incidents/alerts, support sessions, backups, settings. External: API-key invoicing. Tenant governed seams: lifecycle, writes, POS sale completion, report builder, list export, settings, devices. Bridge: §3.4 contract. Missing-endpoint build list from the census is §7.7; every console/portal surface must map to a real route (zero phantom calls is the standing check).

### 7.5 Tenancy, isolation, slug, provisioning sequence

- Per-tenant site isolation; tenants never share data; entitlement + role checks server-side on every request; guest denied.
- Slug: lowercase, URL-safe, **max 24 chars** auto-truncated, numeric suffix on collision; display name untruncated; web tier `server_names_hash_bucket_size 128`. Existing long-name tenants remediated under the slug/DNS hardening item. Restaurant subdomain `<slug>.pos.rektrs.com` allotted at provision (routing: wildcard DNS + wildcard cert + host→tenant resolution, restaurant lane).
- Provisioning sequence (ERP): signup → tenant row + plan assignment → site creation job → app install per allowed apps → permissions from allowed apps → entitlement grants published → launch URL live. Restaurant: order → bridge `POST /tenants` → owner row from `admin_email` → entitlement (trial 3d / purchase 30d) → Store launch. Every step idempotent and audited; partial failure leaves truthful state + operator queue entry, never fake success.
- Zero-downtime migrations: per-site snapshot → small batches, concurrency limit → per-site lock in seconds → failed site rolls back alone → low-traffic windows; must hold at 50+ tenants.

### 7.6 Entitlement design (S5 + ENT-L1/L2)

- Mode: **ENFORCE** (decided 2026-12-05, applied live 2026-12-11 staged stage→demo2→all published tenants; subscribed accessible, unsubscribed denied via controller + lifecycle hooks, guest denied, observe would-deny 0; stage DBs remain observe). Rollback: env observe + allowlist empty + API recreate.
- Vocabulary fixed at **8 features** both sides, must match: `sales, purchasing, inventory, finance, manufacturing, projects, hr, analytics`. Provider `compute_features()` intersects with the set; tenant verifier rejects unknown features. Trial features `{sales, inventory}` (POS + CRM ride `sales`).
- `DOCTYPE_FEATURES` today: **26 doctypes / 7 features**; adding a doctype wires both `has_permission` hook and lifecycle `doc_events`. Report supplement `REPORT_REF_DOCTYPE_FEATURES` (30 entries) merges over the main map — supplement wins on overlap, so disagreements are defects.
- **ENT-L1** (designed 2026-12-12, execution queued): map 31 more doctypes into the existing vocabulary (CRM 6 + POS 9 + Projects 6 + Assets 10 → 57 total); POS family → `sales` and fix supplement `POS Invoice → finance`; cross-cutting doctypes (Contact, Address, Communication, File, User, Role, Company, ToDo, Workflow Action, Notification Log) stay unmapped by design; Price List excluded. Rollout observe-first per family, census `plan_feature_grants` before enforce, staged with as-user acceptance.
- **ENT-L2** (separate lane): add `support` + `system` to provider `FEATURES` and tenant verifier in the same release train, decide trial/plan grants, set Helpdesk `feature: "support"`, only then map Issue family → `support`, Workflow/Notification/Assignment Rule + Operqon Document/Compliance → `system`. **SUP-L1 / SYS-WF-L1 / DOC-L1 must not grant roles before ENT-L2 step 1** — role layer is fail-closed today, so the gap is not an open door, but granting roles first would open an unentitled surface.

### 7.7 Console/portal endpoint build list (census-derived)

Console: landing-pages, mail-templates, site-texts, exchange-rates, gateway-events read, manual-invoices list, super-admins, database-servers, provider health-checks, settings sub-APIs (billing/lifecycle/mail/brand), standalone plan-entity API, sign-in-as-owner, refunds/disputes read. Portal: tickets, notifications + preferences, API keys, subscription change/cancel, health insight, contracts library, activity timeline, session preferences, export byte-download, forgot-password reset action. External: API-key invoicing. Tenant seams: lifecycle, edit seams, SO→SI link conversion, Item Price save, Access & Branches, General Settings, Period Close, POS device contract, RAG settings, list export, report builder, EV pack, module screens. (Several have since landed — see §10; the list remains the completeness checklist until each is verified wired live.)

### 7.8 Deployment topology and release engineering

- Images: provider API image (current `restwire9-20261211`), tenant image (oc90 live; oc91 in flight), rollback chain preserved; outgoing image archived to R2 before local removal; only live + named rollback images stay on the VPS. Image budget **under 5 GB** (oc89/oc90 are 6.05 GB — budget not met, accepted under `D-OC88-SUB5-ACCEPT`, smaller-base design lane owed; §13.4).
- Build discipline: tenant images only from running bench app copy; mode-normalise non-executables 0644 / executables 0755 / dirs 0755 (never blanket 0644 — assert `vite.js` +x); build-set scripts +x on VPS; DB grants re-applied for new container IPs after pairing recreate; env/config files preserved and re-verified by content (console `auth/oidc-config.json`, portal `customer/config.js`); MANIFEST generated + import-resolution scan; shared-file landing no-drop marker checks; drawer-wiring assertion every landing.
- CI: self-hosted runner, sequential jobs on the 2-CPU VPS (queue hygiene; cancel obsolete runs). Runtime suite is the operative gate; CI Server baseline-red (`operqon_core.access` debt, T3 access package owed) is not a merge blocker until fixed. Suite gate compares failed-set against current pristine tip; target zero-failure baseline (25 stale frontend assertions at 2026-12-12 verification, fix queued now that tree go-ahead is given).
- Disk is a managed constraint: builds consume gigabytes; check free space before every batch; cleanup preserves live/rollback images (incl. oc85-only-copy), DB volumes, repo clone, runner registration, backup config.

---

## 8. Design system (ODS) and UX requirements

ODS v1 (adopted 2026-12-05) disciplines the Dreams ERP visual source; enterprise clarity (Zoho/Odoo/SAP bar) wins conflicts. POS uses DreamsPOS patterns on ODS components. Console/portal use the platform palette variant of the same tokens.

**Tokens (single source of truth, no ad-hoc values):** primary navy `#092C4C`, accent orange `#FE9F43`; semantic success/warning/danger/info one shade set each; 9-step neutral grey scale. Typography Nunito Sans, scale 12/13/14/16/20/24/32, base 14, line-height 1.5, **tabular figures for all data**, headings semibold/body regular. Spacing 4-pt grid (4/8/12/16/24/32/48; page padding 24, card 16/24, field gap 16, table cell 10/16). Radius 4 inputs/buttons, 6 cards, 8 modals. Three shadow levels only. Comfortable density default, compact for data tables (system setting). Motion 150–200 ms on hover/popover/drawer only; no decorative animation in data surfaces.

**Layout:** app shell (collapsible grouped left nav, top bar with search/tenant context/user menu); page pattern breadcrumb → header (title left, ONE primary action right) → filter bar → content → pagination, no exceptions; forms labels-above, max two columns, grouped sections, inline field errors, never placeholder-as-label; detail pages header summary card + tabs; crowded screens split into in-page tabs.

**Components:** buttons, inputs, checkbox/radio/switch (one aligned style), data table (sort, column visibility, filters, pagination, row/bulk actions, empty + skeleton states), card, KPI tile, tabs, modal, drawer, toast, badge/tag, avatar, pagination, filter bar, breadcrumb, empty/error/loading states, designed print stylesheet. Every component ships all states (default/hover/focus/disabled/loading/empty/error).

**UX rules:** data first (tables, not card walls); one primary action per screen; same task same pattern everywhere; every state designed incl. permission-denied; no dead/decorative elements; predictable nav in business order (Dashboard, Sales, Purchases, Stock, Accounts, HR, CRM, POS, Reports, Settings); contrast ≥ WCAG AA, amounts right-aligned tabular, status always a labelled badge, never colour alone. Mobile view of every screen checked; desktop shows desktop layout, mobile shows mobile layout. Public surfaces may be bolder (hero, big type, motion) with clean URLs (no `.html` in public links); product surfaces stay calm. **Design gate:** a surface not built from ODS tokens + components does not pass acceptance.

---

## 9. Non-functional requirements

| ID | Requirement |
|---|---|
| NFR-1 Availability | Platform (console/portal/provider API/SSO) **99.9%** monthly; tenant sites **99.5%**, measured by external monitoring (Uptime Kuma + Healthchecks). Health endpoint per service; a green monitor on a dead feature is a monitoring defect |
| NFR-2 Performance | Rate limits: 600 requests/min per site, auth endpoints 10/min per account, clear 429 + retry-after; limits are configuration. MariaDB slow-query log at 1 s, weekly review; any >1 s governed-path query is a defect until explained. Redis maxmemory + LRU; Docker log rotation |
| NFR-3 Security | Independent review + Semgrep/Bandit/Gitleaks per lane; no credentials in chat/code/logs; secrets via Secure Vault/file mounts; bridge secret never printed/logged; least-privilege DB roles; audit chain integrity; operator MFA; fail-closed entitlement + role layers |
| NFR-4 Backup/DR | Daily encrypted backups to Cloudflare R2 (restic); outgoing image archived to R2 at deploy; **RPO ≤ 24 h, RTO ≤ 4 h** full-platform restore; per-site pre-migration snapshots; R2 content never deleted; oc85 local image is sole rollback copy until archived — must not be deleted |
| NFR-5 Image/deploy budget | Tenant image hard budget **< 5 GB** verified at build (currently 6.05 GB, accepted exception, smaller-base lane owed); mode-normalisation; staged rollout; rollback named first |
| NFR-6 Observability | Sentry-class error capture with release + tenant context, spike alerts; Prometheus-class host/container metrics, alerts on disk/memory/restarts/queue backlogs; disk headroom checked before build batches |
| NFR-7 Scalability | Phased decoupling of MariaDB, Redis, Keycloak from the single VPS (per-service cutover + rollback, tenant-count/load triggers, executed before the single node bottlenecks); zero-downtime per-site migrations at 50+ tenants; slug/DNS hardening (§7.5) |
| NFR-8 Data retention/deletion | Trial-expired data 30 days; removed-app data read-only 30 days then purge; cancelled tenant data per retention policy; throwaway/test tenants suspended + revoked + cancelled with audit evidence (no hard delete where audit chain binds rows); customer data export available before deletion |
| NFR-9 Accessibility/i18n | WCAG AA contrast; keyboard-operable primary flows; labelled status; PKR/SAR + per-country pricing; Urdu/Arabic market copy where surfaces are customer-facing; dates/amounts tabular and unambiguous |
| NFR-10 Test discipline | Zero-failure suite baseline target; interim living-baseline (lane adds zero failures, failed-set vs pristine tip); harness checks executed, not skipped (`--skip-harness` eliminated once baseline is zero); drawer assertion + no-drop checks in every landing |

---

## 10. Current state snapshot — 14 December 2026 (honest)

### 10.1 Live estate

- **Tenant image oc90 live** on all eight sites (deployed 2026-12-08); rollback oc89 preserved; oc87 and oc85-only-copy preserved. **oc91**: owner go-ahead given 2026-12-14 01:31 PKT, PR #247 (FR-004 drawer + harness refresh) merged, image build/deploy in flight at writing (disk pressure during build noted in loop log; rollback oc90 stays runnable).
- **Provider** `restwire9-20261211` healthy; portal/pricing/control/demo2 HTTP 200; disk the tightest operational constraint (12–13G free before oc91 build, ~99% during build).
- **Portal → Restaurant POS wiring complete + live** since 2026-12-11 (PRs #234–#245): Store pack Rs 12,000, 3-day trial, restaurant-only signup, Sendqon add-on, pricing page, revoke/suspend, renewal/dunning, slug-owner fail-closed, bridge-failure console, signup→Store backend E2E 26/26 twice. Renewal-reminder mailer configured on Rektrs SMTP relay, IPv4-pinned; sends honestly refused 550 until the owner adds the VPS IP to the Google Admin SMTP relay allowlist.
- **Signup/login defect fixes live** 2026-12-13/14: Keycloak info-page Continue, app choice + intent persistence, silent token refresh + session-expired recovery, POS "Login with your Operqon account" button + portal instructions. Owner's restaurant tenant provisioned (trial to 2026-12-16); subdomain routing and Launch deep-link are restaurant-lane work with spec delivered.
- Tenants: Rektrs, demo2 (Business; subscription period ended 2026-12-10, renewal/lapse decision pending — demo2 is the staged-rollout canary), Rams Al Kayan Trading Company, plus stage sites and suspended throwaways.

### 10.2 Wiring: 8/61 (13%)

Counted only when landed + backend-accepted live. The eight: (1) FR-003 Guided Tour, (2) T12/FR-002 Custom Report Builder, (3) T10 List Export (~20 list screens), (4) W-G1 Sales governed writes, (5) W-G7 EV Showroom live data, (6) T7 Admin Settings, (7) T8 POS Devices, (8) T2 POS sale completion (oc90, POS Invoice submitted + Paid, idempotent replay, zero-variance close, SI-mode sale, ownership guard — proven as real users on stage + demo2; real tenants readonly proof). Fleet code exists for many more surfaces (T1, T3 L2, T5, T6, T9 frontend, T10 phase-2, T11, W-G2–W-G8) — landing/acceptance, not code, is the bottleneck. ACC-UI-1 Accounts grouping merged (PR #246), rides oc91.

### 10.3 Production-ready criteria

| # | Criterion | Status 2026-12-14 |
|---|---|---|
| 1 | Module lanes complete + live, parity gaps addressed/N/A | **Partial** — Selling/Buying/Stock/Finance done; parity register 202 gaps: 187 open, 15 N/A, 0 addressed on evidence; HRM/CRM/Projects/POS-Assets/System in wiring programme |
| 2 | Bench→repo app_pack reconciliation | **Partial** — finance piece done; drift remainder open (tree go-ahead now given) |
| 3 | Console/portal polish | **Met** 2026-12-11 (PRs #244/#245) |
| 4 | S5 ENFORCE decided + applied | **Met** 2026-12-11 (PR #243, staged, all published tenants) |
| 5 | AGPL decision + applied | **Met** 2026-11-26 |
| 6 | PayFast live or consciously deferred | **Met by deferral** (2026-12-03, reaffirmed 2026-12-11) |
| 7 | Final readiness sweep + written report | **Designed, not started** — after criteria 1/2 close |

### 10.4 Verification evidence on record

2026-12-12 backlog executed with exit codes: Alembic single head `0033`, chain 34 revisions intact; tenant-binding 49 tests pass + live DB integrity clean (13 tenants, 0 orphans/dupes); subscription/restaurant regression 82 pass; catalogue API auth-gated 401s + live rows correct (ury 1,200,000 minor, sendqon 300,000, plans 7,500/9,999/19,999, trial 3d); SaaS admin surfaces 200, served bundle md5 = apex; full suite **25 failed / 1019 passed / 5 skipped** — all 25 pre-existing console-frontend string/budget assertions, zero in restaurant/store/customer/subscription scope. Stale-assertion fix queued (tree authorised 2026-12-14).

### 10.5 Known gaps and blockers

- **Owner steps:** SMTP relay IP allowlist add (single IP); browser visual sitting (signup→Store→Launch, POS Operqon-login linking proof, batched visual checks); demo2 renewal/lapse; T12 ChatGPT chat access restore (T12-08 open); T4/T13 chat access; Easypaisa merchant verification.
- **Product gaps:** subdomain routing + Launch deep-link (restaurant lane, spec delivered); dashboard silent refresh; server-side intent persistence; ENT-L1/L2 execution; T3 access package (CI Server baseline-red); T9 `operqon_rag` backend; stub-screen dead-session shell routing; OS-91 MFA implementation; registry bench_ready/executor flips; catalogue pricing application to 22 registry products; smaller-base image (<5 GB); POS offline queue; decoupling plan execution triggers.
- **Process:** fleet usage limits and temp-limited chats slow code turns; long code-generation turns still to be proven after usage restoration; 13 superseded PRs recommended for closure (owner/loop call), PR #56 parked by owner order.

---

## 11. Roadmap to launch and acceptance gates

### 11.1 Sequence

1. **oc91 live** — FR-004 + ACC-UI-1 (+ ACC-UI-2/3 if in bundle scope), staged deploy, acceptance. *(In flight 2026-12-14.)*
2. **Stale-test fix** — 25 frontend assertions → zero-failure baseline path; eliminate `--skip-harness`.
3. **F4 (NF-10)** — report Excel export + designed print; then **T10 phase-2**.
4. **ENT-L1** — 31-doctype mapping, observe-first, staged; ENT-L2 vocabulary extension before SUP/SYS/DOC role grants.
5. **Wiring batches to 61/61** — fleet surfaces landed in batches (one image per batch, gate per surface): T1 R-04, T3 L2 renderer + access package, T5, T6, T9 backend + surface, T11-A → W-G2, W-G remainder, T12-08/10, console/portal endpoint list (§7.7), ODS rollout track in parallel (foundation → shell → high-traffic → L2 long tail → console/portal).
6. **Criterion 1/2 closure** — parity register driven to addressed/N/A with evidence; bench→repo reconciliation complete (images no longer derive only from running bench).
7. **Platform-100% remainder** — OS-91 MFA, registry flips, catalogue pricing on 22 products, campaign proven live, slug/DNS remediation, migration strategy, decoupling plan, POS offline.
8. **Final readiness sweep + written report (criterion 7)** — fresh-browser acceptance of portal/console/tenant sign-in + one signed-in flow per module; owner sitting last.
9. **Public launch prep** — rename decision point, pricing/campaign launch, support readiness. Launch only when complete (§1.6).
10. **Engine reuse** — sister products (Restaurant SaaS, School ERP platform services, Postqon invoicing) on Operqon engine patterns.

### 11.2 Acceptance gates (every lane)

Backend-first as the real user through the governing path, executed evidence + exit codes; frontend wiring same cycle; ODS design gate; drawer-wiring assertion; shared-file no-drop marker checks; suite failed-set vs pristine tip (lane adds zero); OCR/manual review + Semgrep/Bandit/Gitleaks; staged rollout stage→demo2→all with rollback named first; served-bundle md5 = tree/apex sha; real tenants readonly probes only; browser visual last, batched; missing/skipped check never PASS; partial never "delivered".

---

## 12. Risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Single-VPS concentration (bench + DB + Redis + Keycloak + CI runner) | Outage/disk-full stops everything; builds compete with tenants | R2 backups, rollback images, disk checks before batches, decoupling plan with triggers, queue hygiene |
| Disk exhaustion during image builds | Deploy failure mid-flight | Pre-build space check, archive outgoing image to R2, prune only rebuildable artefacts, never rollback/oc85 copy |
| Signup/login dead-end recurrence | Self-service promise broken, owner/customer trust loss | §4.6 requirements + regression tests per defect class; browser sitting before launch |
| Entitlement mis-mapping | Tenants denied paid modules or granted unpaid ones | Observe-first per family, grants census, as-user acceptance, ENT-L2 ordering rule |
| Fleet throughput (usage limits, chat access loss) | Wiring stalls | Loop builds loop-owned pieces in-lane; batch landings; supervisor rotation; backend acceptance is the paced bottleneck by design |
| Gateway/authority downtime | Sales/payments blocked | FF-1/FF-2 queues, exactly-once, honest pending states |
| Slug/hostname edge cases | NXDOMAIN, wrong-tenant routing | ≤24-char slug + suffix, hash bucket 128, host→tenant resolution tested per tenant |
| Secret leakage | Account compromise | Vault/file mounts, redaction discipline, Gitleaks, never print bridge/relay secrets |
| Scope creep into factory ERP / compliance agency | Product bloat, liability | §1.4/§3.6 fences; service-provider principle |
| Brand/domain timing | Launch naming risk | Operqon live brand; operzia.com fallback verified; operqon.com held until owner orders |

---

## 13. Decisions, open questions, conflicts

### 13.1 Owner decisions (dated, binding)

- 2026-11-20: Sendqon master admin unrestricted (sister-product rule; Operqon master admin `asadchoudhary@rektrs.com` everywhere).
- 2026-11-26: AGPL §13 in-app source-offer path.
- 2026-12-03: Cursor off Operqon (PR #202 closed); fleet builds, loop integrates. Catalogue pricing decided; PayFast merchant-live deferred to first paying tenant; rename stance Operqon until launch prep, operzia.com fallback; **operqon.com registration held** (".com domain abhi rehny do"). One lane one feature. Chat-tab-only fleet route (corrected 2026-12-08).
- 2026-12-05: S5 ENFORCE before public launch; ODS adopted; acceptance priority T7→T10→T8→W-G1→W-G7→T2.
- 2026-12-08: Self-hosted CI runner on VPS ("VPS par free runner laga do"); Docker access for runner approved.
- 2026-12-11: Portal→restaurant wiring top priority, complete in 1 hour (wave 1 live inside the hour); Rs 12,000 confirm, Sendqon Rs 3,000 separate, launch before payment, 3-day trial, restaurant-only signup, PayFast deferred, single-branch unlimited users. **Rektrs own SMTP only** ("Brave nhi hamara Rektrs Ka SMTP use Kerna hy").
- 2026-12-12: Verification backlog before new features, executed evidence + exit codes, deploy after pass; Accounting UI restructuring; "han proceed" for acc-ui clone.
- 2026-12-13: zillbill.com held — no work until owner explains fully and gives go-ahead.
- 2026-12-14: "oc91 aur VPS tree par proceed karo" — oc91 + VPS tree git operations authorised. Subdomain pattern `<slug>.pos.rektrs.com` (CEO decision recorded same night).

### 13.2 Standing CEO/loop decisions

D-WIRE-1 batch READY surfaces per image, gate per surface · D-WIRE-2 packager nested `.mjs` (PR #227) · D-WIRE-3 loop-owned pieces built in-lane before landing · L2-G06 withdrawn, never applies · R-20 commit + evidence or not a delivery · R-26 complete end-to-end or in progress · merge position: runtime gate operative, Server baseline-red not a blocker · drawer assertion every landing · ENT-L1/L2 design (§7.6) · NF10-D4 F4 single lane · trial features `{sales, inventory}`.

### 13.3 Open questions (genuine owner decisions, with CEO stance)

| Question | CEO stance |
|---|---|
| demo2 renewal or lapse? | Extend one month — it is the staged-rollout canary while wiring lands |
| Close 13 superseded PRs? | Close them; #56 stays parked |
| SMTP relay IP add | Owner Admin step; do it once, reminders then flow with no code change |
| Support/system feature pricing on lower plans (ENT-L2) | Loop-decidable in-lane; publish only with a price decision |
| Branch-tier restaurant pricing | Add per-branch plan when second branch is sold; keep single-branch flat until then |
| Rename at launch prep | Operqon stays; operzia.com fallback; trademark/incumbent check before any switch; buying is owner's act |

### 13.4 Conflicts found during consolidation (not silently picked)

1. **Trial scope:** PRD v1.1 §5.1 "full Growth features" vs catalogue decision + live code `TRIAL_FEATURES={sales,inventory}`. This document follows live code + later decision (§6.5).
2. **Image budget:** PRD hard budget <5 GB vs live oc90 6.05 GB. Recorded as accepted exception `D-OC88-SUB5-ACCEPT` with smaller-base lane owed (§7.8/NFR-5).
3. **Suite baseline:** 24 failures (2026-12-04 record) vs 25 (2026-12-12 executed). Living baseline re-derives per tip; fix queued (§10.4).
4. **Criteria status:** readiness census 2026-12-11 evening scored 2 met/4 partial; S5 + criterion-3 lanes later that night moved it to 3/4/5/6 met (§10.3). Census is superseded on those rows.
5. **SPRINT-BOARD wiring count** (1/61, 2026-12-05) is stale; LOOP-STATE 8/61 governs.
6. **POS Invoice feature home:** report supplement `finance` vs ENT-L1 decision `sales` — supplement fix is part of ENT-L1 (§7.6).

---

## 14. Appendices

### 14.1 Glossary

**SaaS engine / control plane** — provider platform (identity, provisioning, catalogue, billing, entitlement, lifecycle). **Tenant plane** — bench + sites + SPA serving customers. **Governed seam** — `operqon_core` API path enforcing role/entitlement/posting rules. **S5** — entitlement enforcement programme (ENFORCE mode). **Wiring** — a surface landed + backend-accepted live (X/61). **ODS** — Operqon Design System. **ury** — product code for Operqon for Restaurants. **Bridge** — restaurant provisioning API between Operqon and the POS. **Canary** — staged rollout stage→demo2→all. **Dead-end class** — §4.6 signup/login defects.

### 14.2 URL / realm / client inventory (no secrets)

| Surface | Address |
|---|---|
| Apex / pricing | `https://operqon.cloud/` · `https://operqon.cloud/pricing/` |
| Customer portal | `https://operqon.cloud/customer/` |
| Restaurant signup | `https://operqon.cloud/customer/?restaurant=1` |
| Complete-signup | `https://operqon.cloud/customer/complete-signup.html` (`?restaurant=1` honoured) |
| Operator console | `https://control.operqon.cloud/` |
| SSO | `https://login.rektrs.com/` — realms `operqon-provider`, `operqon-customers`, `rektrs` (POS broker); client `operqon-customer-portal` |
| Tenant sites | `https://<slug>.operqon.cloud/` (+ `.stage.` variants) |
| Restaurant POS | `https://pos.rektrs.com/admin/` today; `https://<slug>.pos.rektrs.com/` allotted pattern |
| Repo | `s22benlg1m01140-sudo/operqon-core`, branch `release/operqon-provider-r2` |

### 14.3 Pricing summary

Bundles Starter Rs 7,500 / Growth Rs 9,999 / Business Rs 19,999 monthly, yearly 10×. Catalogue Rs 300–1,000 per user/month per app (§6.3). Restaurant flat Rs 12,000/month single-branch unlimited, 3-day trial, launch before payment. Sendqon add-on Rs 3,000/month. Tax-exclusive; checkout subtotal → campaign → promo → tax.

### 14.4 Census summary (2026-11-28)

140 surfaces: console 28 (14 wired), portal 28 (16 wired), tenant SPA 84 (47 wired); 77 wired / 27 partial / 5 mock / 9 dead / 20 missing-endpoint / 2 in-flight; **61 not fully wired** — the wiring programme denominator. Since census, portal→restaurant, S5, criterion-3, ACC-UI-1 and signup-flow fixes have landed; a fresh census is part of the criterion-7 sweep.

---

*— End of Operqon SaaS Engine PRD + PDR v2.0 (2026-12-14). Prepared on owner order "Operqon k SaaS engine ka complete PRD/PDR bana do". Supersedes PRD v1.1 (2026-12-05); ODS v1 incorporated. State sections dated 2026-12-14; requirements evergreen until superseded.*
