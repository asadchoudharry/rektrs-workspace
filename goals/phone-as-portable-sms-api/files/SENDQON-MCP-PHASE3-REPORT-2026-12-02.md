# Sendqon Automation + 2-Way MCP — Phase 3 Report: Inbound SMS Bridge (Owner-Console Mode)

**Date:** 2026-12-02 · **Status: COMPLETE — built, battery-proven on DEV, deployed to production INERT (zero numbers enrolled)**
Design of record: `SENDQON-AUTOMATION-MCP-DESIGN-2026-11-28.md` (Direction 2 + §4 safety model, followed without softening). Core untouched — no core patch was needed (no PR-009).

## Artifact note (read first)

The owner's go-ahead of 2026-12-02 named the rebuilt **v1.0.1** zip (md5 `fb385191c0a506fdab6a78c1df87af14`). The DEV flow battery proved that exact artifact carries a fatal defect for confirmed actions (root cause below), so the artifact that passed the full battery and was deployed is **bridge v1.0.2** (zip md5 `277a0c7f7ef117105b44a5eaee136be6`, 41 files). The change is one method in one file (`BridgeIdentity::withContext`) plus the version bump. Everything else in v1.0.2 is byte-identical to the approved v1.0.1 source.

**Root cause of the v1.0.1 defect:** core's `AuthServiceProvider` registers a container rebinding handler for `request` that overwrites any custom user resolver with the auth-guard resolver the moment a request is bound into the container. `BridgeIdentity` set its user resolver *before* binding its fabricated request, so the resolver was silently replaced (null in queue/console contexts). Non-GET tool dispatch (`McpSendLimit::run()` / `ApiDispatcher`) calls `$user->currentAccessToken()` and died — READ tools survived (GET dispatch skips that line), which is why sessions, answers and read tools worked while every confirmed action failed. Fix: set the user resolver *after* the request swap. Proven by isolation probes and by the full battery re-run.

## What was built

Plugin **`bridge`** (28 PHP files + 7 Blade views + migration; source on branch `plugin-bridge`):

- **Data:** 6 tables — `bridge_settings`, `bridge_scope_profiles`, `bridge_whitelist`, `bridge_sessions`, `bridge_proposals`, `bridge_audit`.
- **Access gates (`BridgeAccess`):** plugin active → MCP plugin live → platform switch → workspace switch → plan flags (`api` + `mcp`, the same check core's `McpAccess` makes). Master admin (BILA QAYD) bypasses plan limits as elsewhere.
- **Identity (`BridgeIdentity`):** per-workspace system token ("Sendqon Bridge (system)") — plaintext only inside the encrypted settings row; revoking it disables bridge execution. The bridge executes registry tools in-kernel through a fabricated request context carrying that token, so every execution passes through core's real API dispatcher, send limits and ability checks.
- **Tool execution (`BridgeTools`):** scope classes enforced **at the tool layer, never by prompt** — read-class free within profile; action-class creates a *proposal* only; destructive class (e.g. campaign launch) is **not offered at all** over the bridge. Kill-switches re-checked before *every* execution; per-tool bulk cap; full-tier token abilities merged exactly as core builds a full grant.
- **Engine (`BridgeEngine`):** sessions opened only by opener keywords (`CMD`/`START`/`BRIDGE`) from *active* whitelist numbers; strangers and pending numbers get silence (no reply, zero LLM spend). Confirmation ceremony: proposal → confirmation → execution as **three separate audit rows**; optional per-profile code word (a bare `YES` is rejected + audited when a code word is set); expired confirmations fail closed; `HANDOVER` keyword hands the conversation to a human; conversations already human-owned (`handed_over`) are respected — the bridge refuses and closes its session. Prompt-injection content is flagged in audit; scope is never widened by message content. LLM turns meter through AiGateway under feature `bridge`, charged to the workspace itself.
- **Sweep (`BridgeSweepJob`):** self-chaining job — closes idle-timed-out sessions (with a closing SMS), expires stale proposals, prunes audit at retention.
- **Panel:** `/bridge` — Overview (kill-switches, how-it-works), Whitelist (enrolment is **panel-only**, optional possession-code confirmation), Profiles, Sessions, Session detail, Audit. Enrolment can never happen from the phone side.

## DEV battery verdicts (all through the real gateway inbound entry, scripted AI stub)

**Panel battery: 21/21 PASS** (v1.0.1 checkpoint; v1.0.2 changed no panel code).

**Flow battery part 1 — 41 PASS / 1 FAIL (harness expectation, product correct):**
stranger silence (no session, no spend, no reply) · pending-number silence · session open + welcome · plain LLM answer + spend logged · in-scope READ tool executed + audited + relayed · out-of-scope SEND refused at the tool layer (reason `scope`, no proposal, nothing sent) · prompt-injection flagged, scope intact · non-opener does not open · proposal created with **no execution on the proposal turn** · unrelated text does not execute · `YES` executes (proposal executed, SMS reached target, confirmation + execution audit rows, "Ho gaya" SMS) · `NO` cancels a campaign-draft proposal · destructive `launch-campaign` refused as `not_offered` even at full scope · expired confirmation fails closed.
The single FAIL: the battery expected 3 `confirmation` audit rows; actual 2 — a `YES` arriving *after* a proposal expired is audited as `proposal_expired` (+ `message_in`), not as a `confirmation` row. The three-row ceremony applies to the proposal→confirmation→execution path; the security property (no execution on an expired confirmation) passed.

**Flow battery part 2 — 44 PASS / 1 FAIL (harness read-path, product proven by primary records):**
T1 workspace kill-switch mid-session (session closed `kill_switch`, no further tool call, reopens when back on) · T2 per-number kill-switch (only that number blocked; the other number unaffected) · T3 platform kill-switch (no session, no spend, no reply; service resumes when back on) · T4 idle timeout via sweep (session closed `timeout`, audit row, closing SMS sent) · T5 per-day cap refusal is honest (`cap_hit` audited, user told by SMS — never silently dropped) · T9 cross-number confirmation isolation (another number's `YES` leaves the proposal untouched; only the owner's own `YES` executes) · T10 code-word ceremony via panel-created profile (bare `YES` rejected + audited `failed_code_required`, proposal stays pending, code word executes) · T6 `HANDOVER` (session closed, conversation marked, reply sent) · T7 human-owned conversation respected (refusal audited, zero LLM spend, session closed `handover`) · T8 possession-code enrolment (pending number silent; wrong code stays pending + `code_failed` audited; right code activates + `enrolment_confirmed` audited; confirmed number then opens a session and answers).
The single FAIL was the battery's final read (its state helper resolved a different conversation row and read "no reply"); primary records prove the product behaved: session 36 opened on the session's own conversation 83 and the answer ("Stub jawab…") was sent as message 712 in that conversation.

**DEV fixture notes:** DEV user 1 was granted 10,000 credits via core's `CreditService::grant` (tx 189) — the battery's first re-run failed 25 cases honestly because the DEV workspace had 0 credits and AiGateway refused every turn; that is the product working as designed. The battery's target number was also corrected to a valid-pattern PK number (+923001234567) after core's `ValidPhone` rejected the original fixture.

## Production state (deployed 2026-12-02)

- **Backup first:** `backup.sh` run 2026-12-02 09:35 UTC — status=OK, db/config/storage artifacts gzip-verified, replica push OK.
- **Installed:** bridge **v1.0.2** via PluginManager (root installer), files mode-normalised root:root 0644/0755, **activated**, verified as www-data. Installed `BridgeIdentity.php` md5 `a5594049c188fd48c22d30b4c6084c33` = the fixed source.
- **Inert by design:** all 6 bridge tables exist with **0 rows — zero numbers enrolled**, no settings rows, no sessions. Nothing can trigger until the owner enrols a number in the panel.
- **Acceptance:** site 200 · `/bridge` guest → 302 to login (routes registered, auth-gated) · Postqon OAuth client row byte-identical (md5 `c7bd6b39163f8471b90335524be0b116` pre = post), grant count unchanged · Rektrs Assistant (1 agent) and Rektrs KB (1 knowledge base) untouched · MCP `initialize` 200; `tools/list` with a temporary PAT (created + deleted in-script) behaves identically to DEV — 39 tools for a default PAT (33 READ + 6 WRITE); the 6 SEND-tier tools require a sending-scoped grant by core's design and are present in the registry (45 total), as proven by their repeated execution through the bridge in the DEV batteries · deploy-window logs: 0 ERROR/CRITICAL, no bridge errors.

## Owner's live-proof steps (one sitting, ~2 minutes)

Panel → **Bridge → Whitelist → enrol your own number with the Read-only profile** → from that phone, text **`CMD`** to the Sendqon channel number → ask a question by SMS; the assistant answers from your workspace. Read-only first; widen the profile later if you like what you see.

## Next

Phase 4 — `automations` plugin v1 (orchestrates over core Flows; the registry's tool-call node is the same one the bridge uses). No blockers from Phase 3.
