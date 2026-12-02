# Sendqon Automation + 2-Way MCP — Phase 7 (polish) Report

**Date:** 2026-12-02 · **Status: COMPLETE + LIVE.** All four Phase 7 work items built, batteried on DEV, and deployed to production as **MCP plugin v1.0.3**. The registry grows **45 → 48 tools (READ 33→35, WRITE 6→7, SEND 6)**. No core patch was needed (no PR-009); no production plan flag changed; the bridge (v1.1.1) and automations (v1.0.0) plugins are untouched and production remains exactly as inert/active as before on every other surface.

Phase 7 ran out of order, ahead of Phase 6, because Phase 6 is gated solely on B10.2 (the owner's phone pairing) — the loop does not stall.

---

## 1. Per-item outcomes

### Item 1 — `run-automation` registry tool: BUILT + LIVE
- New DirectTool executor (`Mcp\Tools\Direct\RunAutomation`) in the MCP plugin, registered as a **WRITE** tool gated on the existing core ability **`flows.run`** (which core's `AbilityPermissions` maps to `flows.update`, and which `ChannelPlugins::liveAbility` activates exactly when the automations feature is live for the workspace — the same derivation the panel uses).
- Behaviour: resolves the automation **inside the caller's tenant** (a foreign-tenant id returns the standard `not_found` envelope and is never executed); verifies an optional `contact_id` belongs to the same tenant; refuses with `403 feature_not_in_plan` (details.feature = `automations`) when the workspace's plan lacks the feature; otherwise calls the automations plugin's own run entry (`AutomationRunner::intake`) with payload `{manual: true, via: 'mcp', by_user_id: <actor>}` merged under caller-supplied payload keys, and returns `201 {run_id, automation_id, status, trigger_type}`. A closed gate (kill-switch, inactive plugin) surfaces as `403 automations_unavailable`; a missing/inactive automations plugin as the standard 404 envelope.
- Audit: the call is recorded in **both** trails — the registry boundary's `mcp.tools.call` audit row and the automations run history (trigger payload carries `via: 'mcp'`).
- Bridge interplay (no bridge code changed): the bridge classifies the tool **action**-class from its WRITE tier, so a whitelisted owner number reaches it only through the Phase 3 confirmation ceremony; in Phase 5 **tenant mode it is refused `not_offered`** — it is deliberately absent from `TenantBoundary`'s customer-safe set (fail-closed, verified in the battery).

### Item 2 — `create-campaign` inputSchema fix: BUILT + LIVE
- The schema was rebuilt from the **live API contract** (core `CampaignValidation` rules + `ApiCampaignStoreRequest`, read from the running code, not from memory). The registry previously required only `name`; it now declares:
  - **required:** `name`, `channel`, `body`, `source_type`, `source_id` — matching the API's unconditional + sms-path requirements (the battery proves the fully-valid shape creates a draft, and a missing `channel` is refused by the API's own `validation_failed` envelope naming the field).
  - **enums exactly as the API validates:** channel `[sms, rcs, waba, wa, telegram]`; source_type `[device, server, network, phone_bridge, gsm_modem]`; per-channel conditional fields declared (`wa_account_id`, `waba_phone_id`, template/media fields).
  - **audience:** an `anyOf` of the five recipient alternatives (paste list / contact groups / tags / segments / rules + all-contacts flags) expressing the API's "at least one audience" cross-field rule.
- The fix is schema-only: saved automations that call `create-campaign` through `tool_call` steps are unaffected (the engine validates the tool name at save time; arguments are validated by the API at run time, as before).

### Item 3 — Annotations pass: BUILT + LIVE
- Every tool on `tools/list` now carries protocol annotations stamped from its registry tier: **READ** → `readOnlyHint: true, destructiveHint: false, idempotentHint: true, openWorldHint: false`; **WRITE** → all false except the hints below; **SEND** → `openWorldHint: true`, rest false.
- Per-tool overrides where the tier default would lie: `lookup-number` is `openWorldHint: true` (it calls an external HLR provider); `assign-conversation`, `resolve-conversation`, `reopen-conversation` are `idempotentHint: true` (state-setting operations); `upload-whatsapp-media` is `openWorldHint: false` (it writes into the workspace's own media library, not the open world).
- The `tools/list` surface stays byte-honest: the only count change is items 1 + 4 (**45 → 48**). Note for client implementers: on the public HTTPS transport the list **paginates at 15 tools per page** (cursor in `nextCursor`) — a sending-enabled full-access connection receives all 48 across 3 pages; a connection without sending enabled sees 42 (the SEND tier + `upload-whatsapp-media` stay hidden, the Phase 1 design).

### Item 4 — Batch-2 READ candidates: BOTH BUILT + LIVE
- **`search-messages`** (READ, abilities `sms.read`/`waba.read`/`wa.read`/`messenger.view` — the same set as `list-messages`): full-text-style body search over the tenant's **own** channel-message history. It is a DirectTool, not an API ride, for one concrete reason: the messages API index exposes no body-search parameter. The executor mirrors `MessageController@index` exactly — same history query (channel messages excluding call kinds), same tenant data-scope (`DataScope::constrainActor(..., 'message_logs')`), same accessible-channel and per-channel plan-feature gates, same address filter semantics — and adds a literal body `LIKE` match with `%`, `_` and `\` escaped (a search string can never widen into a pattern). Results render through core's `MessageResource` with the plugin's cursor pagination.
- **`get-conversation-context`** (READ, ability `messenger.view`): one-call conversation context for an external LLM — the conversation (core `ConversationResource`), its contact `{id, name, phone}`, the most recent messages (1–50, default 10, `MessageResource` shape) and the total `message_count`. Resolution rides `ConversationService::queryForOwner`, so foreign or out-of-scope conversations return `not_found`, byte-identical in spirit to the sibling `get-conversation`.
- Tenant isolation is proven both directions in the battery (a shared marker string exists in two tenants' histories; each sees only its own rows).

### Observation recorded, deliberately NOT fixed (out of scope)
The pre-existing registry entry for `list-messages` declares a `direction` enum of `['inbound', 'outbound']`, but the messages API validates `['in', 'out']`. A client that follows the schema literally will be refused by the API's validator. Found during this phase's parity work; left untouched because this phase's charter was the four items above — recommended as a one-line registry tidy-up in a future polish pass.

---

## 2. DEV battery (container `sendqon-dev`, real HTTP to `/mcp` + in-kernel)

- **HTTP battery: 35/35 PASS.** tools/list = 48 (35 for a read-only-tier connection, `run-automation` absent there, search tools present); all annotation assertions; campaign schema (required set, channel enum, audience `anyOf`); `run-automation` happy path (run created, `201`), foreign-tenant automation → `not_found`, read-only refusal byte-equal in shape to the sibling write tool (`-32602` invalid params at the list/call boundary); `create-campaign` fully-valid shape → **201, draft campaign created**, missing channel → the API's own `validation_failed`; `search-messages` isolation both directions + honest empty page + `missing_ability` refusal envelope matching `list-messages` (code + message); `get-conversation-context` composition (conversation + contact + 3 recent + count 3), foreign conversation → `not_found`, `missing_ability` parity with `get-conversation`; regressions: `get-account`, OAuth discovery + CIMD advertisement, PRM document.
- **In-kernel verification: 12/12 PASS.** The MCP-started run **executed to completion** (its `tool_call` step ran `get-account` through the registry in-kernel); trigger payload carries `via: 'mcp'`; `audit_logs` holds `mcp.tools.call` rows for all three new tools; tenant 42's automation gained **zero** MCP runs from tenant 1's foreign call; the plan gate fires in-kernel (tenant without the feature → `feature_not_in_plan` on its own automation; foreign id → `not_found`, scoping first); bridge classification (`run-automation` = action, both search tools = read, all three fail-closed in tenant mode); the automations builder catalogue carries all 48 tools.
- **Regression extras: 3/3 PASS.** ToolCatalog completeness (all 48 tools have label + description for the help surface); OAuth DCR register → 201 with a client id; token endpoint refuses a bogus code with a clean `invalid_grant` (no 500).
- Two earlier battery runs failed 13 and then 2 checks; every failure was traced to the battery harness itself (the `McpOutput` envelope unwrap, JSON-RPC id reuse tripping the dispatcher's idempotency guard, and one parity check designed against the wrong token) — each was proven a harness artefact against the raw responses before the fix, and the final runs are fully green. No product defect was found by the battery.

## 3. Production deploy + acceptance

- **Backup first:** `backup.sh` → status OK, push OK; today's db/config/storage artifacts gzip-verified.
- **Install:** MCP plugin zip (md5 `15efe932e81263774e146f2cf79db2e7`) via PluginManager as root, config-preserving — plugin config md5 `94257ff3f272305eb14e7cdaff7ea9ad` identical before and after; v1.0.2 → **v1.0.3 active**.
- **Queue/scheduler rule applied:** the v1.0.3 MCP tree was synced (root:root, files 0644 / dirs 0755) into `sendqon-queue` and `sendqon-scheduler`, both restarted; in-kernel probes **as www-data** in both containers read registry = 48 (35/7/6), and `failed_jobs` did not grow (2,886 before and after — the pre-existing debris, untouched).
- **Acceptance over the public HTTPS endpoint: 12/12 PASS** (temporary PAT for the master admin, created and deleted inside the acceptance script; token count 3 before and after). Server version 1.0.3; sending-enabled connection sees the full 48-tool surface across the paginated list; annotations verified live (`get-account` readOnly, `send-sms` openWorld, `run-automation` write shape, `search-messages` readOnly); `create-campaign` schema carries the fixed required set (schema only — **no production campaign was created and no production send of any kind was made**); `get-account` executes for the master admin; `search-messages` answers an honest empty page; unknown conversation → `not_found`; site answers 200.
- **Regression state, byte-compared pre/post:** Postqon OAuth client row md5 `c7bd6b39163f8471b90335524be0b116` — unchanged; OAuth grants 2 — unchanged; Rektrs Assistant (1 agent) and Rektrs KB (1 knowledge base, 25 chunks) — untouched; bridge v1.1.1 with all bridge tables still **0 rows** (fully inert, no number enrolled); automations v1.0.0 with **0 automations / 0 runs** (ships dark, as before). **No production plan flag was changed** — `automations` and `bridge` remain on 0 plans; the owner's commercial switch is still his.
- All probe scripts and staged artifacts were removed from every container and the host afterwards.

## 4. Pushes (fresh-temp-clone route)

- MCP plugin source v1.0.3 → Sendqon branch **`plugin-mcp` `7075f66`** (appended to v1.0.2's `797df34`; verified by ls-remote + tree listing).
- This report → Sendqon branch `rebuild-tree` (planning/) and rektrs-workspace `main` (goals/phone-as-portable-sms-api/files/).
- Automations and bridge sources unchanged in this phase — no pushes owed for them. Phase 3's owed `plugin-bridge` push remains exactly as it was (untouched by this lane; its flagged temp clone was not approached).

## 5. What remains

- **Phase 6 (voice front-end) is the only remaining build phase**, gated solely on **B10.2** — pairing the owner's gateway phone against the production telephony server and proving conference-merge on his Jazz + Zong SIMs with the phone in his hand, plus the Piper Urdu listening A/B. The pipeline (Asterisk → Pipecat + faster-whisper → AiGateway/MCP tools → Piper) and its GO verdicts are already studied and recorded; the voice registry tools (`place-call`, `get-call`, `list-calls`, `get-call-recording`) are Phase 6 work.
- Owner-side, unchanged by this phase: the Phase 3 live proof (enrol his number in Panel → Bridge → Whitelist and text `CMD`), the plan-flag commercial switches (`bridge`, `automations`, AI flags), and the Phase 3 pushes' fresh go-ahead.
