# Contracts v2 — Changelog & Change Protocol
**Date:** 2 December 2026 · **Supersedes:** kit contracts v1 (`schema.sql`, `events.json` in the multi-agent kit)
**Files in this folder:** `schema.sql` · `events.json` · `SENDQON-INTEGRATION-SPEC.md` · this document

---

## Contract change protocol (new — the kit had none)
1. **One owner of contracts:** the orchestrator (ChatGPT pack role, supervised by Muse main). No agent edits `contracts/` inside its own pack — Antigravity, Cursor and Muse packs consume contracts, they never fork them.
2. **Versioned changes only:** every change bumps the version in both files, adds a dated entry to this changelog, and states which packs are affected.
3. **Re-sync before building:** an agent starting work confirms the contract version it read; work built on an older version is rebased before merge, not after.
4. **Additive by default:** new tables/columns/events are fine; renaming or dropping anything a pack already builds against requires a migration note in this file and a QA invariant update in the same change.

## v1 → v2 changes

### Schema — added tables (all were referenced by the agent packs but missing in v1)
- `customers` + `customer_payments` — udhaar ledger, loyalty points, QR/reservation identity (till pack promised "Udhaar ledger lookup"; GL account 1100 AR had no customer master).
- `order_payments` — per-tender rows; v1 had a single `payment_method` text while split tender + proportional split tax were specified.
- `shifts` — drawer sessions with blind close and Z-journal link (close-Z endpoint existed; the session table did not).
- `suppliers`, `purchase_orders`, `po_items`, `goods_receipts`, `grn_items`, `supplier_invoices` — the 3-way PO/GRN/invoice matching in the Muse pack now has tables.
- `production_batches` + `production_inputs` — semi-finished batch production (marination/sauces).
- `branch_transfers` + `transfer_items` — central-kitchen inter-branch transfers with in-transit state.
- `dining_tables` + `reservations` — floor plan persistence; v1 kept `table_no` as free text and had no reservations at all.
- `attendance`, `rosters`, `payroll_runs`, `payroll_lines` — the HR pack had only `users.hourly_rate` to stand on.
- `audit_log` — voids/comps/overrides/impersonation with before/after (promised in the UI packs, unstoreable in v1).
- `tenant_subscriptions` + `usage_counters` — superadmin plan gates, grace-period lock and metering.
- `sequence_allocations` — cloud-side record of offline invoice ranges handed to edge bridges.
- `notifications` + `notification_templates` — the Sendqon dispatch log and tenant templates (see the Sendqon spec).
- `menu_item_prices` (per-branch price books), `branch_stock_settings` (per-branch reorder levels).

### Schema — changed v1 tables
- `users`: added `email`, `password_hash`, `last_login_at` + partial unique index — PIN-only auth cannot serve owner/manager SaaS logins; PIN stays for shared-device staff.
- `orders`: added `customer_id`, `shift_id`, `void_reason`, `voided_by`.
- `order_items`, `gl_journal_lines`: added `tenant_id` + direct RLS — the KDS reads items directly and the trial balance reads lines directly, so parent-only isolation was not enough.
- `stock_ledger`: entry types extended with `PRODUCTION_IN`, `PRODUCTION_OUT`.
- RLS now enabled with a policy on **every** tenant table; child tables reached only via an RLS'd parent (`recipe_bom`, `po_items`, `grn_items`, `production_inputs`, `transfer_items`, `payroll_lines`, `menu_item_prices`, `branch_stock_settings`) are listed in the schema as deliberately policy-free.
- Exactly-once guard: unique partial index `notifications_once_receipt` on `(order_id, kind)` for RECEIPT.

### Events — fixes and additions
- **Fixed:** `PAYMENT_CONFIRMED` method enum now matches the schema — v1 omitted EASYPAISA, UDHAAR and SPLIT.
- **Added events:** `ALL_ITEMS_READY`, `SHIFT_CLOSED`, `STOCK_LOW`, `RESERVATION_CREATED`, `TRANSFER_UPDATED`, `NOTIFICATION_QUEUED`, `NOTIFICATION_STATUS`.
- **Added endpoints:** customers (list/create/ledger/payment), shifts open, tables, reservations, suppliers + purchase orders, production batches, HR clock/rosters/payroll, superadmin (tenants/plan/usage/audit), and the Sendqon module: `connect`, `test`, `status`, `templates` (GET/PUT), `notifications`.

### Sendqon
- Promoted from one line in the Muse pack to a full module spec (`SENDQON-INTEGRATION-SPEC.md`): tenant-owned credentials, validate-or-error activation, 7 event-driven message flows, queue/retry dispatch that never blocks payment, plan gating (ships dark), and QA invariants 6–8.

## What did NOT change
- Stack, tenancy pattern (RLS + `app.current_tenant_id`), ledger disciplines, edge-bridge design, dynamic tax rules, the 5 original QA invariants, and every v1 table's existing columns (v2 only adds).
- The kit's per-agent folder ownership. Muse pack's integrations scope now formally includes the Sendqon module per this spec.
