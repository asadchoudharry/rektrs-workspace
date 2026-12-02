# Sendqon Automation + 2-Way MCP — Phase 5 Report: Tenant-Product Bridge Mode

**Date:** 2026-12-02 · **Status: COMPLETE + LIVE (ships dark)** · Bridge plugin **v1.1.1**
Design of record: `SENDQON-AUTOMATION-MCP-DESIGN-2026-11-28.md` (§2.8 tenant mode, §4 safety). Predecessors: Phase 3 report (bridge v1.0.2, owner-console mode), Phase 4 report (automations v1.0.0 + the queue-container lesson).

## What shipped

The Phase 3 bridge served one workspace — the owner's — in owner-console mode. Phase 5 turns it into a tenant product: **any eligible tenant workspace can switch its bridge to Customer (tenant) mode and enrol its own customers**, each bound to a Contact record of that same workspace, talking over the tenant's own channels, with credits charged to the tenant workspace. Owner-console mode is unchanged in behaviour and was regression-proven.

Bridge plugin **v1.1.1** (zip md5 `93bafa1efdaecfba33cddc3e679d2c58`), installed in production on top of v1.0.2 after a fresh verified backup. Contents:

- **Per-workspace mode** — `bridge_settings.mode`: `owner` (default; Phase 3 behaviour) | `tenant`. Switched by the tenant in its own panel (Bridge → Bridge mode card); readiness pills on the Bridge index show the tenant-feature state honestly.
- **New plan feature key `bridge`** ("SMS Bridge — Customer Mode", group `ai`, requires `api`), registered via PluginMetadata exactly like Phase 4's `automations` key. Tenant-mode gate at the engine: plugin active → MCP live → platform switch → workspace switch → plan `api`+`mcp` → **`bridge` feature**. Failure is audited (`refusal` / `plan_lacks_bridge_feature`) and silent to the customer — no session, no spend, no reply.
- **Customer binding** — in tenant mode a whitelist row must bind `contact_id` → a Contact **of the same workspace** (panel enrolment is a contact picker; phone/name are taken from the contact record; duplicate contact enrolment rejected; a foreign contact id 404s). The engine re-resolves the binding per message; a missing or foreign binding in tenant mode refuses with audit `tenant_binding_missing` and closes any open session. Free-text enrolment exists only in owner mode.
- **TenantBoundary** (new, enforced at the tool layer, never by prompt):
  - Customer-safe tool set only — READ: `search-knowledge`, `get-contact`, `lookup-contact`, `list-conversations`, `get-conversation`, `list-conversation-messages`, `list-messages`, `get-message`; ACTION: `create-contact-note`, `send-sms`, `send-message`, `reply-to-conversation`, `send-wa-message`, `send-waba-message`. Everything else (incl. `get-account`, `create-campaign`, all destructive class) is refused `not_offered` in tenant mode.
  - Argument pinning: `get-contact` / `create-contact-note` are pinned to the bound contact whatever id the LLM supplies; `lookup-contact` is pinned to the customer's own phone (email lookup dropped).
  - Ownership verification: conversation tools verify the conversation belongs to the tenant **and** the bound contact; `get-message` verifies workspace + contact/address ownership; list tools (`list-conversations`, `list-messages`) have their results filtered to the bound contact, failing closed (unlinked rows dropped).
  - Recipient binding: sends by SMS/WhatsApp/WABA may only go to the customer's own number; email only to the contact's own email; Telegram sends refused in customer mode; WhatsApp group sends refused.
  - Boundary is re-verified at execution time for confirmed proposals (`executeNow`), so a proposal confirmed after a boundary change cannot escape it. Proposals store the *pinned* arguments.
- **Per-profile tool allowlist** — `bridge_scope_profiles.tools` (JSON). Null = Phase 3 class-only behaviour (owner mode unaffected); a set list is authoritative in both modes. The panel profile editor renders the live registry grouped Read / Action with customer-safe pills in tenant mode. Refusal precedence in tenant mode: allowlist → safe set (`not_offered`) → profile read-only scope (`scope`) → boundary (`boundary`) — the audit names the governing reason.
- **Migration** `2026_12_02_000002_add_tenant_mode.php`: `bridge_settings.mode`, `bridge_whitelist.contact_id` (+ index), `bridge_scope_profiles.tools`. **No core changes** — no new PATCH-REGISTER entry.
- Tenant-mode conversation surface: the system prompt and welcome present the assistant as the *tenant business's* customer assistant, own-records-only; owner-mode prompt/welcome are byte-identical to Phase 3 apart from the keyword fix below.

## Battery-found product bug — fixed in v1.1.1 (also repairs Phase 3 owner mode)

The DEV flow battery caught a defect that Phase 3's battery could not see because it asserted database state after session close instead of later SMS delivery: **the bridge's session-close keyword `END` is one of core's configured SMS opt-out keywords** (`unsubscribe_keywords.stop` = STOP / UNSUB / UNSUBSCRIBE / CANCEL / **END** / QUIT; core's `SmsStopKeywords` + `ApplyStopKeyword` listener). Every `END` therefore (a) closed the bridge session *and* (b) unsubscribed the contact in core, after which core's dispatch layer refuses **every** later outbound to that contact (`contact_unsubscribed`) — bridge welcomes, refusals and answers all silently undeliverable from the second session onward. In production this would have hit the owner's own number on his second bridge session.

Fix (plugin-side only, core untouched):
- Session closers are now **`BAND`** (or `CLOSE`) in both modes; all user-facing texts and system prompts updated.
- A core opt-out keyword arriving mid-session closes the session **silently** (audit `session_close` / `opted_out`, no outbound attempted — it would be refused anyway, and the sender's intent is unambiguous), and never opens a session. The keyword list is read from core's own config at runtime, so it cannot drift into a new collision.
- `START` remains an opener — it is also core's resubscribe keyword, so a customer who once opted out restores delivery by texting START (proven end-to-end in the battery).

## Battery verdicts (DEV, sendqon-dev, scripted AI stub)

- **Panel battery 27/27** (v1.1.0) + **panel smoke 7/7** after the v1.1.1 reinstall: mode switch persists; tenant feature pill allowed/not-on-plan per plan; contact-picker enrolment binds the contact; foreign-contact enrolment 404; cross-tenant whitelist toggle 404; no cross-tenant data on any list page; allowlist editor persists exactly the chosen tools; admin (owner-mode) pages unchanged.
- **Flow battery 55/56, with the single failure proven a harness artefact** (the state probe's output window truncated the relayed JSON at 160 chars at the moment that one check ran; the check's own audit record contains the pinned result — cust1's phone present, cust2's absent — and the identical cust3 check passed after the window was widened). Proven in tenant mode, two tenants + owner-mode regression tenant on separate gateway devices:
  - Stranger: silence, zero sessions, zero AI spend, refusal audited.
  - Session open audit carries `mode: tenant` + `contact_id`; credits/AI usage land on the tenant workspace only.
  - `get-account` and `create-campaign` refused `not_offered`; `list-conversations` results filtered (the other customer's conversation never appears); other customer's conversation refused `boundary`; `get-contact` pinned to the caller's own record; send to another number refused `boundary` with **no proposal created**; send to own number → proposal → YES → executed with the 3-row ceremony (proposal/confirmation/execution audits); note pinned onto the caller's own contact only.
  - Profile allowlist enforced at the tool layer (`scope` refusal for a non-listed tool; listed tools work); read-only profile action attempt refused `scope`.
  - Per-customer daily cap: `cap_hit` audit + honest limit SMS, other customers unaffected.
  - Kill-switches: workspace off closes the session (`kill_switch`) with zero spend; per-number off blocks that customer only; platform off = no session, no spend for tenants.
  - Tenant without the `bridge` feature (tenant mode set in its panel): complete silence — no session, no spend — refusal audited `plan_lacks_bridge_feature`.
  - **Cross-tenant same-number case:** the same phone number enrolled as tenant A's customer and tenant B's staff stays in its own workspace on each device; B's owner-mode regression (CMD → get-account executes → SENDTEST ceremony → executed) passes unchanged.
  - Opt-out regression cases: `END` closes as `opted_out` with no outbound attempted; `START` resubscribes and the welcome is delivered; `BAND` closes and the next session's welcome is delivered.
- Two earlier battery runs failed on harness fixtures, not product code (device `X-App-Version` header / integer `client_message_id` / missing SIM rows — the Phase 3 harness's device shape). One transient stub-call failure in an intermediate run passed on re-run; the boundary class it touched was additionally proven by direct in-container isolation.

## Production state

- Fresh backup before the write: **2026-12-02, status OK, replica push OK** (`/var/backups/sendqon/`).
- Bridge **v1.1.1 active**; migration applied (all three columns verified as www-data); registry still **45 tools** (33 READ / 6 WRITE / 6 SEND); site 200; guest `/bridge` → 302.
- **Zero enrolments created by this lane** — all six bridge tables were 0 rows before and are 0 rows after. Owner-console mode (Phase 3) is exactly as deployed; its live proof (owner enrols his number + texts CMD) is still the owner's pending step, unchanged.
- **Ships dark:** the `bridge` feature is registered but **no production plan carries it** (verified: 0 plans). No production plan flags were changed by this lane.
- Postqon OAuth client row byte-identical (md5 `c7bd6b39163f8471b90335524be0b116`); Rektrs Assistant (1 agent) + Knowledge Base (1 KB / 5 sources) untouched; `failed_jobs` unchanged at 2,886 (pre-existing debris).
- **Queue/scheduler sync (Phase 4 lesson applied):** the v1.1.1 bridge tree was copied into `sendqon-queue` and `sendqon-scheduler` (root:root, files 0644 / dirs 0755), both containers restarted, and probed — TenantBoundary/BridgeEngine load and the plugin reads active in both; the bridge sweep self-chain is queued and `failed_jobs` did not grow.

## Plan-flag recommendation (owner's commercial switch)

When the owner decides to sell it: put the `bridge` feature on **Pro, Enterprise, Pro Managed, Enterprise Managed** — the same four plans that carry `mcp` — and leave Free / Starter / Starter Managed off. Tenant mode additionally requires `api` + `mcp`, which those plans already have. One panel edit per plan (Admin → Plans → features) or a single settings change; nothing else is needed — enrolment, caps and audit are already per-tenant.

## Voice tools — NOT built (gated, unchanged)

`place-call`, `get-call`, `list-calls`, `get-call-recording` (abilities `voice.view` / `voice.call`, separate `allow_calling` consent) remain **gated on the `voice` plugin V1 + B10.2** (the owner's gateway phone in hand for the carrier conference-merge proof calls) — a Phase 6 matter, exactly as the design records. Nothing about them changed in this phase.

## Pushes

- Bridge plugin source v1.1.1 → Sendqon repo, **new branch `plugin-bridge-tenant`**, commit `b4bae14e1616547b639cfab9055fc2dbcd287919` (verified by ls-remote + tree listing: `plugins/bridge/`, 32 files). This lane deliberately does **not** push to `plugin-bridge`: that branch is Phase 3's owed push, still pending the owner's separate go-ahead after the earlier execution-risk block (the flagged `/tmp/sq-bridge-push` clone and its commit were not touched). Once Phase 3's push is approved, `plugin-bridge-tenant` folds into it — the tenant branch is a strict superset of the v1.0.2 source plus Phase 5.
- This report → Sendqon `rebuild-tree` (`planning/`) and rektrs-workspace `main` (`goals/phone-as-portable-sms-api/files/`), fresh-temp-clone route; hashes in the lane's closing summary.

## Phase 6 blockers (unchanged from the programme plan)

1. **B10.2** — pair the owner's gateway phone against production telephony server 8 and prove conference-merge on Jazz + Zong; the owner must have the phone in hand for the proof calls (he will be told once, clearly, when that lane starts).
2. The `voice` plugin V1 build itself (Asterisk leg + Pipecat companion per the voice-channel design), with the Piper Urdu listening A/B before local Urdu TTS serves tenants.
3. Commercial switch for tenant bridge mode (above) is independent of Phase 6 and can be flipped any time.
