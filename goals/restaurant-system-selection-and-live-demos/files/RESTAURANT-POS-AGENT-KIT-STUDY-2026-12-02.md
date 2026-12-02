# Multi-Agent Kit — Study & Opinion
**Studied:** 2 December 2026 · **Files:** rektrs-pos-multi-agent-kit_0..4 (owner-uploaded)
**Kit shape:** Master bundle + 4 agent packs — Antigravity (Go core backend + edge bridge), Cursor (Vue 3 frontend monorepo), Muse (ERP/inventory/accounting/HR/integrations), ChatGPT (orchestrator, Docker, QA invariants). Shared contracts `schema.sql` + `events.json` are byte-identical in every zip.

## Verdict
**Adopt the kit as the build kit — but do not start the four agents on the contracts as-is.** First a contracts-v2 pass (below), then phased starts. The kit's architecture is right; its schema is incomplete in ways that four parallel agents would each paper over differently.

## What the kit gets right
- Our exact stack: Go (Gin, pgx, go-redis, gorilla/websocket) + Vue 3/TS/Pinia/Tailwind + PostgreSQL 16 with **RLS tenancy** (`SET LOCAL app.current_tenant_id` per transaction).
- **Immutable stock ledger** + recipe BOM explosion on payment with wastage % — our §4.7 discipline, correctly specified.
- **Double-entry GL** with balanced-journal enforcement in code (`SUM(debit)==SUM(credit)` before commit) + auto-seeded restaurant COA.
- **Edge bridge design is the best-specified part:** standalone Go binary, SQLite WAL, **pre-allocated invoice sequence ranges** (solves offline invoice numbering), ESC/POS print queue with Expo failover, cloud↔edge sync endpoints (`pull-snapshot`, `push-outbox`, `allocate-sequence`).
- **Dynamic tax engine** — cash 16% vs card/Raast/wallet 8%, proportional tax on split tender; FBR POS + PRA eIMS fiscal adapter with Redis retry queue. A real Pakistan-specific insight our plan had only in outline.
- **QA as executable invariants** (ChatGPT pack): RLS isolation, dynamic tax, ledger+stock balance, offline sync without duplicates, KDS fan-out < 200 ms — exactly our backend-first acceptance rule.
- Strict per-agent folder ownership + self-verification loops (`go test ./...`, `pnpm -r build`).

## Gaps that must be fixed before agents start (contracts v2)
**Schema — tables referenced by the packs but missing from `schema.sql`:**
1. `customers` — udhaar lookup, GL 1100 AR and loyalty all presuppose it; no customer master exists.
2. `order_payments` — orders carry one `payment_method` TEXT, yet split tender + proportional split tax are specified; per-tender rows are required.
3. `shifts` / drawer sessions — close-Z and Z-report journals exist; the session table does not.
4. `suppliers`, `purchase_orders`, `grn` — 3-way matching is in Muse's scope and the endpoints exist; the tables do not.
5. `tables` / floors / reservations — `table_no` is free text; floor state is event-only; reservations absent entirely.
6. HR tables — attendance, rosters, payroll runs (only `users.hourly_rate` exists).
7. `audit_log` — voids/comps/discounts with approver are promised in the UI packs; no audit table (orders have no void reason / approved_by either).
8. Tenant billing — plan gates and grace-period lock are in the superadmin scope; no subscription/usage tables.
9. Owner-grade auth — `users` has only `pin_hash`; the `/auth/login` endpoint has no credential columns to check. Owners/managers need password + 2FA or Rektrs ID SSO; PIN is for shared-device staff only.
10. Child tables (`order_items`, `recipe_bom`, `gl_journal_lines`) have no RLS — acceptable only if access is always via RLS'd parents; state it in the contract.

**Contract inconsistency:** `events.json` PAYMENT_CONFIRMED methods (RAAST|JAZZCASH|CARD|CASH) omit EASYPAISA, UDHAAR and SPLIT, which the schema's `payment_method` allows.

**Process:**
- `schema.sql` is declared "LOCKED" but must change (above) — the kit names no contract owner or change protocol. Rule to add: contracts change only via the orchestrator, versioned, all agents re-sync before building on a new version.
- All four agents starting simultaneously on an incomplete contract is the kit's biggest risk; phase the starts (core + ERP contracts → frontend against stubs → QA invariants from day one).
- Production deployment is out of scope of the kit (local docker-compose only) — our Dokploy/VPS discipline applies on top.

## Sendqon integration — owner's addition (2026-12-02), currently only half-present
Present today: `tenants.sendqon_config JSONB` + one line in Muse's pack ("Sendqon WhatsApp receipt & 21-day win-back campaign dispatcher"). **Absent:** any Sendqon event, endpoint, template, or activation flow in `events.json`.
**Required spec (goes into Muse's integrations scope, contracts v2):**
- **Self-service connect (our standing integration rule):** tenant enters their OWN Sendqon base URL + API key in admin → validate-or-error test call → stored in `sendqon_config`; no Rektrs credentials ever used for a tenant.
- **Message flows (event-driven):** ① receipt/bill on WhatsApp on PAYMENT_CONFIRMED ② order-ready message to guest (QR/takeaway) when all items READY ③ reservation reminder ④ daily Z-report digest to owner ⑤ low-stock alert to manager (from reorder levels) ⑥ 21-day win-back campaign (already named) ⑦ udhaar payment reminder to customer.
- **Contract additions:** events `RECEIPT_DISPATCHED`, `GUEST_NOTIFIED` (or a generic `NOTIFICATION_QUEUED` with channel=sendqon), endpoints `POST /api/v1/integrations/sendqon/connect`, `POST /api/v1/integrations/sendqon/test`, template CRUD under `/api/v1/integrations/sendqon/templates`; delivery status written back to an `notifications` log table (also missing — add in v2).
- Sends go through the tenant's Sendqon only; failures queue + retry like the fiscal adapter, never block a payment.

## Recommendation
1. Contracts-v2 sprint first (schema additions above + events fixes + Sendqon module spec) — this is Phase 0 spec-lock from the SaaS plan, now with a concrete input.
2. Then start agents in phases, QA invariants running from the first merge.
3. Keep SalePro bridge unchanged for any hard client date.
