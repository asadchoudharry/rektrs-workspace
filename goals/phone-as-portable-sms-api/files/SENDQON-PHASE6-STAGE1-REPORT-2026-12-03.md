# Sendqon Phase 6 — Stage 1 Report (Voice build, DEV)

**Date:** 2026-12-03 · **Lane:** Stage 1 verification + completion lane (the original Stage 1
coordinator ended ~13:48 PKT without a report; this lane established ground truth from the
machines, completed the missing pieces, and re-ran the batteries).
**Scope honoured:** DEV only — **no production deploy, no production writes.** Production is
exactly as it was (registry 48, MCP plugin v1.0.4, PBX image `sendqon-pbx:1.0.0`).
**Companion docs:** `SENDQON-VOICE-CHANNEL-DESIGN-2026-11-28.md` ·
`SENDQON-B102-RUNBOOK-2026-12-03.md` · `SENDQON-PHASE6-PREP-MEASUREMENTS-2026-12-03.md` ·
`SENDQON-PHASE6-PAIRING-CLAIM-SPEC-2026-12-03.md` (component 5, written by this lane).

---

## Verdict summary

| # | Component | Verdict |
|---|---|---|
| 1 | PBX image v2 (Asterisk 22 + chan_websocket) | **BUILT + PROVEN** (scratch) |
| 2 | `voice` plugin V1 (Route A) in DEV | **BUILT** — surfaces proven; call-lifecycle chain **UNPROVEN** (DEV telephony fixture has no live phone leg — the same gate as production pre-B10.2) |
| 3 | Pipecat companion loop | **BUILT + PROVEN** — the one gap left by the earlier lane (TTS return on the live Asterisk leg) was **COMPLETED BY THIS LANE** |
| 4 | Voice registry tools (DEV 52) | **COMPLETED BY THIS LANE** — two real defects in the new tool files fixed; execution proven over real HTTP |
| 5 | App-side pairing-claim spec | **COMPLETED BY THIS LANE** — spec written (was missing) |

---

## 1. PBX image v2 — BUILT + PROVEN

- Image **`sendqon-pbx:2.0.0-dev`** exists; build source preserved at
  `/var/serverkit/apps/sendqon/servers/pbx-src-v2/` (Dockerfile + full Asterisk config set:
  `chan_websocket.conf`, `confbridge.conf`, `websocket_client.conf`, `pjsip.conf`, …).
- Scratch container `sendqon-pbx-v2-scratch` runs **Asterisk 22.12.0** (built 2026-12-03
  08:27 UTC). Verified live by this lane: `chan_websocket.so` **Running**,
  `app_confbridge.so` **Running**, `res_timing_timerfd.so` **Running** — and the B10.0 fix
  is baked into the image config (`modules.conf` line 7: `load = res_timing_timerfd.so`),
  not just runtime-loaded.
- AMI: `pbxdaemon` connected from 127.0.0.1.
- Websocket media leg connects and carries audio both ways — proven twice: the echo test
  server (`ws-media-test`, 764 frames each way, MEDIA_START slin16) and the real Pipecat
  leg (§3). Production `sendqon-pbx` (v1.0.0) untouched.

## 2. `voice` plugin V1 — BUILT; surfaces proven; lifecycle chain fixture-blocked

Installed in DEV via PluginManager from zip (the lane's route), **v1.0.0, active**.
This lane's probe (as **www-data**) confirms: `installEnabled` yes, `platformEnabled` yes,
all 4 tables present (`voice_settings`, `voice_lines`, `voice_calls`,
`voice_webhook_deliveries`), plan gate passes for the DEV admin tenant, **2 lines synced**
from the DEV bridge connections (SIP Line 1001 / 1002, capability matrix per line),
panel + API routes registered.

**Batteries (this lane's runs):**
- **Panel battery v2: 7/7 PASS** (in-kernel HTTP dispatch as the real DEV admin: lines page
  renders with the SIP lines, calls page, settings page, settings POST persists, per-call
  deliveries page answers, click-to-call behaves honestly — see below). The lane's v1
  panel battery failed 0/7 for two harness reasons, both artefacts: its cookie-transport
  session is rejected by the web context, and it tested `/voice/deliveries`, a route that
  does not exist by design (deliveries are per-call: `/voice/calls/{id}/deliveries`).
- **API battery: 9 PASS / 18 FAIL** (after this lane fixed the battery's own crash —
  its T5f query used `ref_type`/`ref_id`; the live schema is
  `reference_type`/`reference_id`, the R10-class unvalidated-test-fake trap).
  - All 7 negative/refusal checks that ran **PASS** (OTP refused `otp_not_in_v1`, bad
    number 422, capability-not-proven, flow-required, bogus-flow refused by core,
    read-only token `missing_ability`, tenant-without-feature 403, recording endpoint).
  - **T8f "foreign tenant show" FAIL is a battery cascade artefact, disproven by this
    lane:** T2's failure left `$callId` null, so the "foreign show" actually hit the list
    route (200). Re-tested with a real foreign call id: show **and** recording return
    **404 `not_found`** — tenant isolation is correct.
  - The remaining failures (T2–T6, T7's 201 expectation) all trace to **one root: DEV has
    no live phone leg.** Core's readiness for a phone_bridge line requires
    `config.phone.hfp === 'connected'` (`PhoneBridgeVoiceChannel::readiness`); the DEV PBX
    companion reports `hfp = "none"` for SIP Line 1001 (and its device-online snapshot
    flaps — one attempt refused `device_offline`, the rest `phone_disconnected`). Core
    refuses honestly and the plugin surfaces it faithfully: a failed `voice_calls` row is
    recorded, **no phantom success, and no credits are charged for a failed hand-off**
    (wallet 9,730 → 9,730 across every attempt). The lifecycle chain that therefore
    remains **UNPROVEN anywhere**: sync-to-answered → hangup → duration → per-minute
    metering/credit debit → webhook delivery (HMAC) → idempotent replay of a *successful*
    placement. (Idempotent replay of a *failed* attempt behaves sanely: first 422 with the
    row, replay 200 with the same row.)
  - One settings nuance, checked and cleared: a settings POST without the `enabled`
    field turns the workspace switch off — that is correct checkbox semantics (the real
    form's toggle is a checkbox), not a defect. This lane restored the DEV workspace
    switch to ON after its own battery had flipped it.

## 3. Pipecat companion — BUILT + PROVEN (last gap closed by this lane)

- **File pipeline, real LLM: PASS** (earlier lane's run 3): recorded speech → Silero VAD →
  faster-whisper **base int8** → **real Gemini** (`gemini-3.5-flash-lite`, OpenAI-compat)
  → Piper → 9.17 s output wav. LLM accounting across all runs: 8 attempts, 4 successful
  generations (the 400s were the DEV stub key, unbilled). Note: DEV's DB holds only a stub
  AI provider; the real Gemini key was read from the production app config read-only —
  no production state was modified. Timings from run 3: STT transcript ≈ +10.2 s on a
  3.6 s stream (batch-style, not yet real-time-tuned), LLM first text +0.79 s after
  response start, TTS first audio +4.89 s after first text (CPU Piper).
- **pipecat-asterisk v0.1.4 vs Pipecat 1.17.0: COMPATIBLE-WITH-SHIMS** (full verdict in
  `~/voice-prep/logs/ast-verdict.md`): serializer battery PASS (the one FAIL is a test
  artefact — MEDIA_START with format=None), simulated-Asterisk e2e PASS, transport
  constructs clean. Three named shims for adoption; #1 matters: the serializer's
  `__init__` never calls `super().__init__()` — any error/logging path that stringifies
  it will crash; the live path does not hit it.
- **Live Asterisk leg — COMPLETED BY THIS LANE.** The earlier lane proved: leg connects,
  MEDIA_START (slin16), inbound audio transcribed through the real leg
  ("SenCon is a messaging platform…"). But Piper never synthesized in the transport
  composition (MixMonitor recording stayed 44 bytes). **Root cause found and fixed by
  this lane:** a bare `TextFrame` opens no TTS context in Pipecat 1.17; wrapping the
  stub reply in `LLMFullResponseStartFrame → TextFrame → LLMFullResponseEndFrame` (the
  sequence the real LLM aggregator emits) made Piper synthesize into the leg —
  "Generating TTS [You said: SenCon is …]" → "Finished TTS", and the MixMonitor
  recording is **98,348 bytes** (evidence: `~/voice-prep/pipecat-leg-tts-return.wav`;
  fix: `~/voice-prep/ast_server2.py`; note: `~/voice-prep/logs/ast-leg-tts-fix.md`).
  **Build rule for Stage 2:** the Asterisk pipeline must use the real LLM context
  aggregator pair (which emits these frames natively) or an equivalent
  context-opening shim before the TTS service.
- Whisper brand-name note: base int8 hears "Sendqon" as "SenCon/Sen Khan" on these
  samples — transcript-grade caveat already known from the prep measurements.

## 4. Voice registry tools — COMPLETED BY THIS LANE (2 defects fixed), proven

Registry definitions = **52** (48 + 4 voice). Tiers correct: `place-call` WRITE
(bridge action class — confirmation ceremony applies), `get-call` / `list-calls` /
`get-call-recording` READ. But as left by the earlier lane, **every voice tool execution
failed**. Two defects, both in the four new files under
`Mcp/src/Tools/Direct/` (ListCalls, PlaceCall, GetCall, GetCallRecording), both fixed by
this lane in DEV:

1. **Bogus import:** `use App\Plugins\AiIntegrations\Mcp\Tools\DirectExecutor;` (missing
   the `\Direct` segment) shadowed the same-namespace interface → every call returned
   `Interface "DirectExecutor" not found`. Fixed by removing the line (the working
   sibling tools carry no such import).
2. **Invented contract:** the same files resolved the plugin manager via
   `App\Contracts\Plugins\PluginManager`, which does not exist →
   `BindingResolutionException` on every call. Fixed to `App\Services\PluginManager`
   (the Phase 7 RunAutomation pattern).

**Post-fix proof (real HTTP against DEV `/mcp` with a PAT):** `list-calls` executes and
returns the recorded calls; `get-call` answers the honest `not_found` envelope;
`place-call` creates the call row and surfaces `phone_disconnected` identically to the
REST API. `tools/list` paginates by cursor (15/page) and filters by the token's
plan/features — a `*` PAT in DEV sees 46 unique tools across 4 pages; **all 4 voice
tools are present with correct annotations** (place-call `readOnlyHint=false`,
`openWorldHint=true`; the three reads `readOnlyHint=true`). The lane battery's R4–R7
failed only because it read a single page and expected no filtering — the server
behaves per its established design (cf. Phase 7's pagination finding).

⚠️ **Stage 2 warning:** both fixes currently exist **only in the DEV container's MCP
plugin tree**. The production MCP plugin (v1.0.4) does not contain the voice tool files
at all. The fixed files + the voice plugin tree are preserved at
`hidden_files/phase6-stage1/` (`mcp-voice-tools-fixed.tar`, `voice-plugin-tree.tar`) —
Stage 2 must build from those trees, never from the pre-fix sources.

## 5. Pairing-claim spec — COMPLETED BY THIS LANE

Was missing; now written: **`files/SENDQON-PHASE6-PAIRING-CLAIM-SPEC-2026-12-03.md`**,
from the sitting's code-proven findings: pairings issue server-side via
`PhoneBridgePairings::issue` (4-digit code, 15-min TTL, state `waiting`); the claim path
accepts only `device_kind ∈ {adapter, windows}`; the Android app v5.5.0 has no claim
client at all. The spec defines the server change (a third, device-anchored claim kind),
the app's Bridge Mode screen + claim flow, and acceptance criteria. No code was built
for this component in Stage 1 (spec only, as briefed).

---

## Stage 2 remainder (in order)

1. **B10.2 sitting verdicts (owner's phone, unchanged gate)** — decides Route A's
   per-carrier capability matrix; everything production-side waits on it.
2. **Ship to production from the FIXED trees** (`hidden_files/phase6-stage1/`): voice
   plugin v1.0.0 zip + MCP plugin update carrying the 4 voice tools with both fixes;
   production registry 48 → 52; full DEV→production battery re-run per programme
   discipline (backup, mode-normalise, www-data probes, queue/scheduler tree sync).
3. **Prove the call-lifecycle chain end-to-end** (placement → answered → hangup →
   metering/credit debit → webhook delivery → idempotent replay): needs one live phone
   leg — either bring the DEV companion's line-1001 phone state to `hfp=connected`
   (companion fixture work), or run the chain in production right after the B10.2
   pairing. Until then T2–T6-class claims stay unproven.
4. **Pipecat production wiring:** real LLM aggregator pair in the Asterisk pipeline
   (frame-sequence rule, §3); apply pipecat-asterisk shims #1/#2 in our fork; STT
   latency tuning (VAD stop_secs/padding) before any tenant-facing use.
5. **PBX v2 → production swap** (`sendqon-pbx:1.0.0` stays as the rollback image) once
   the sitting verdicts land.
6. **Gateway app Bridge Mode claim** per the component-5 spec (next app release).
7. Piper Urdu listening A/B with the owner (unchanged, can ride the sitting).

*Verification artefacts left by this lane: `voice-panel-battery2.php` (DEV app root),
probe scripts in the DEV container `/tmp`, `~/voice-prep/ast_server2.py` (now the server
running in `pipecat-companion-srv`), evidence wav + fix note under `~/voice-prep/`.*
