# Sendqon Integration — Module Spec (Contracts v2)
**Owner of implementation:** Muse pack, `backend/internal/integrations/` · **Date:** 2 December 2026
**Status:** Approved by owner 2026-12-02 ("is main hamara sendqon integration bhi dalni hy")

---

## 1. Standing rules (non-negotiable, from the Rektrs service-provider principle)
1. **The tenant connects their OWN Sendqon account.** Rektrs platform credentials are never used to send a tenant's messages, and no tenant message ever routes through another tenant's Sendqon.
2. **Self-service, validate-or-error.** The tenant enters their Sendqon base URL + API key in the POS admin; activation performs a live test call against their Sendqon. If validation fails, the module stays inactive and shows the exact error — no silent half-connected state.
3. **Messaging never blocks food or money.** A Sendqon outage, timeout or empty balance must never delay or fail an order, a payment, or a Z-close. All sends are asynchronous, queued, and retried.
4. **Credentials are secrets.** The API key is stored encrypted at rest (`tenants.sendqon_config.api_key_enc`), is never returned by any API (only `status` and a masked hint), and is never written to logs.

## 2. Connection (config lives in `tenants.sendqon_config`)
```json
{
  "base_url": "https://sendqon.rektrs.com",
  "api_key_enc": "<encrypted>",
  "default_sender_id": null,
  "status": "unverified | verified | error",
  "verified_at": "iso8601",
  "last_error": null
}
```
**Connect flow:** admin enters base URL + API key → `POST /integrations/sendqon/connect` stores them (encrypted) → backend makes a test call to the tenant's Sendqon (account/balance read) → success sets `status=verified`; failure sets `status=error` with the provider's message shown verbatim in the admin. `POST /integrations/sendqon/test` sends one test WhatsApp message to a number the tenant enters. `GET /integrations/sendqon/status` returns status + masked key hint only.

## 3. Message flows (all event-driven; each writes a `notifications` row first, then sends)
| # | Kind | Trigger | Recipient | Default template (EN) |
|---|---|---|---|---|
| 1 | RECEIPT | `PAYMENT_CONFIRMED` | Customer phone on the order (if any) | "Thank you for dining at {restaurant}. Invoice {invoice_no} — total Rs {total}. View your bill: {link}" |
| 2 | ORDER_READY | `ALL_ITEMS_READY` (takeaway / QR guest orders) | Guest/customer phone | "Good news, {name} — your order {invoice_no} at {restaurant} is ready." |
| 3 | RESERVATION_REMINDER | Reservation time − 2h (scheduler) | Guest phone | "Reminder: your table for {party_size} at {restaurant} is booked for {time}. Reply to confirm." |
| 4 | Z_DIGEST | `SHIFT_CLOSED` | Owner/manager numbers (tenant setting) | "Z-Report {branch}: Sales Rs {total} · Cash {cash} · Card/Wallet {card} · Orders {count} · Voids {voids}" |
| 5 | LOW_STOCK | `STOCK_LOW` event | Manager numbers | "Low stock at {branch}: {item} is at {balance} {unit} (reorder level {reorder_level})." |
| 6 | WINBACK | Scheduler: customer inactive 21 days | Customer | "{name}, we miss you at {restaurant}! Show this message for {offer} on your next visit." |
| 7 | UDHAAR_REMINDER | Manual send from customer ledger + optional weekly scheduler | Customer with open udhaar | "Assalam-o-Alaikum {name}, your balance at {restaurant} is Rs {balance}. Please clear at your convenience." |

- Templates are tenant-editable per kind and language (`notification_templates`, en + ur) with placeholders `{restaurant} {invoice_no} {total} {table} {name} {link} {branch} {item} {balance} {unit} {time} {party_size} {offer} {cash} {card} {count} {voids}`. Defaults above ship with the module; a tenant who edits nothing still gets working messages.
- Channel is WhatsApp first (`SENDQON_WHATSAPP`); SMS (`SENDQON_SMS`) is the fallback channel where the tenant's Sendqon plan has no WhatsApp.

## 4. Dispatch mechanics
- **Write-then-send:** the business transaction only writes the `notifications` row (status QUEUED) and emits `NOTIFICATION_QUEUED`. A dispatcher worker (same Redis queue family as the fiscal adapter) performs the actual Sendqon API call.
- **Retry:** exponential backoff, max 5 attempts; then status FAILED with `last_error`, visible in admin (`GET /integrations/sendqon/notifications`). Provider message id stored on success (`provider_msg_id`); delivery callbacks update status to DELIVERED and emit `NOTIFICATION_STATUS`.
- **Exactly-once where it matters:** the unique index on `(order_id, kind)` for RECEIPT (schema v2) plus the order's `idempotency_key` mean a retried payment can never double-send a receipt. Campaign/digest kinds are idempotent per schedule window.
- **Usage:** each SENT message increments `usage_counters` metric `whatsapp_messages` for the tenant's period (plan gating + billing visibility).

## 5. Plan gating (recommendation)
Module ships **dark**: no plan carries it until the owner flips the commercial switch. Recommended gate: **Growth and Pro** (receipt + ready messages), Pro adds campaigns (WINBACK) and scheduled UDHAAR reminders. Gate enforced at the API (connect returns plan error) and hidden in admin UI for lower plans.

## 6. Acceptance tests (add to the QA invariants suite)
- **Invariant 6 — Payment survives Sendqon outage:** with the tenant's Sendqon endpoint returning errors, paying an order still completes, the journal still posts balanced, and the receipt row sits QUEUED/FAILED — never blocking.
- **Invariant 7 — Receipt exactly once:** paying the same order twice (idempotent retry) produces exactly one RECEIPT notification and one provider send.
- **Invariant 8 — Credential isolation:** Tenant A's Sendqon credentials are never used for Tenant B's dispatch (dispatcher resolves config strictly from the notification's `tenant_id`), and no API response ever contains `api_key_enc`.

## 7. What this spec deliberately does NOT do
- No sending from Rektrs' own Sendqon on a tenant's behalf (rule 1).
- No marketing sends without a template + an opt-out line in the template body (tenant's responsibility, surfaced in the template editor as a fixed footer hint).
- No dependency on Sendqon for login OTPs in v1 — POS auth stays PIN/password/Rektrs ID.
