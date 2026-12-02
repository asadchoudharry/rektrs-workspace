# Sendqon Automation + 2-Way MCP — Phase 4 Report: the `automations` plugin v1

**Date:** 2026-12-02 · **Status:** COMPLETE — built, DEV battery fully green, deployed to production (inert), live-verified.
**Plugin:** `automations` v1.0.0 (zip md5 `58967c269f3d440fda801ee95c3dc5ae`, 41+ files) · **Core touched:** NO (no PR-009 needed).

## What shipped

A new sellable plugin that orchestrates OVER core Flows (core untouched): tenants build
event-driven automations — **triggers → conditions/decisions → actions** — where one action
class calls any tool from the MCP ToolRegistry in-kernel, under the workspace owner's own
authority, through the same ability checks and audit shape as the external MCP and the
bridge (Phase 3 pattern, including the resolver-after-bind identity fix).

- **Triggers (8):** inbound_message (channels, keyword contains/equals/starts_with/regex,
  sender filter, segment entry gate, digest window, critical bypass) · schedule (cron /
  one-shot) · webhook_in (public POST, sha256-hashed token, optional HMAC) ·
  campaign_event (started/launched/paused/resumed/cancelled) · call_event (missed) ·
  contact_date (per-contact date fields ± offset days) · device_event (SIM low balance /
  device offline, tick-polled, per-episode dedupe) · manual.
- **Steps (12):** tool_call (any of the 45 registry tools) · send_message (channel-mapped
  onto the registry SEND tools) · llm (AiGateway, optional knowledge-base grounding,
  idempotency-keyed) · condition (sync branch) · decision (async wait: reply or
  condition-until-true, deadline, then/else) · delay · approval (panel queue) ·
  webhook_out (HMAC-signed) · start_flow (core FlowDispatcher) · segment_send (capped
  broadcast) · set · stop. Simple steps support step-level `retries` (0–3) and
  `continue_on_error`.
- **Engine:** definitions are versioned documents — every save snapshots an immutable
  revision; runs pin their revision; restore writes a NEW version. The walker is an
  explicit frame stack persisted per run, so runs survive worker restarts and can park
  for days (delay/decision/approval) and resume exactly where they stopped. Named step
  results (`result`) are addressable as `{{results.<name>.*}}`; interpolation covers
  `{{trigger.*}}`, `{{contact.*}}`, `{{results.*}}`, `{{vars.*}}`, `{{run.*}}`; a lone
  token resolves to its raw typed value. A 60-second self-chaining tick (atomic
  single-flight) fires schedules, closes digests, resumes delays, polls condition
  decisions, expires approvals/decisions, polls device events, janitors stalled runs
  (>15 min in `running` → failed `stalled`), and prunes per workspace retention.
- **Safety (design §4 carried over):** plan gate = the plugin's own `automations`
  feature key (registered via PluginMetadata; master admin bypasses per BILA QAYD);
  workspace kill-switch + platform kill-switch, re-checked before every step (a flip
  mid-run cancels the run with reason `kill_switch`); workspace daily run cap (default
  2000) + optional per-automation cap — cap hits and re-entry skips are VISIBLE
  `skipped` runs, never silent; closed gates are silence (no run row); dependency
  problems at intake produce a FAILED run naming the problem. No proposal ceremony
  (the panel-authored definition IS the confirmation); the registry's own restraint
  still applies (create-campaign is draft-only in core's dispatcher; no destructive
  tool exists in the registry). Full audit: trigger payload → per-step input/output →
  outcome, in the panel run view.
- **Panel:** list, builder (step editor with then/else branches, tool catalogue picker,
  trigger picker), show + version history + restore, runs list, run detail (per-step
  keys, payloads, errors), approvals queue, template gallery (5 starter templates),
  settings card (kill-switch, daily cap, retention). Tenant isolation everywhere;
  mutations restricted to platform admin or the workspace owner.

## Candidate decisions (Deep Study Corner flags — none silently dropped)

| Candidate | Decision | Reason |
|---|---|---|
| Novu digest | **ADOPTED** (trigger layer) | `digest_minutes` collects payloads into one run (`collecting` → merged trigger with `count` + `items[]`); battery-proven. |
| Novu critical bypass | **ADOPTED** | `trigger_config.critical=true` skips digest collection for urgent runs. |
| Novu recipient preferences | Deferred v1.1 | Needs a per-contact preference store; core send path already honours unsubscribe. Schema unaffected. |
| Dittofeed segment ×3 uses | **ADOPTED** | One core `ContactSegment` serves as trigger entry gate, `segment` condition kind, and `segment_send` audience (cap 200 default, 500 hard). |
| Dittofeed Wait For | **ADOPTED** as decision mode `condition` | Tick-polled condition-until-true with deadline; subsumed by the Decision machinery. |
| Dittofeed Performed / Random Bucket | **ADOPTED** as condition kinds | `performed` counts inbound messages for the contact in a window; `random` is a deterministic crc32 bucket per run/step. |
| Dittofeed journey pause | **ADOPTED-lite** | Pause stops new trigger runs; waiting runs continue; manual run while paused is allowed (deliberate act); waiting runs are cancellable in the panel. |
| Mautic Decision vs Condition | **ADOPTED as the core taxonomy** | `condition` = synchronous branch on held data; `decision` = async wait for future behaviour with deadline + then/else exits. Expiry defaults adopted (decision 3 days per RapidPro; approval 72 h). |
| Mautic lead scoring | Deferred v2 | Its own subsystem (score store + decay + triggers); deliberately no run-engine schema impact. |
| Mautic segment join/leave triggers | Deferred v1.1 | Core segments are rule-computed with no stored membership; needs snapshot-diffing infrastructure. |
| Mautic re-entry policy | **ADOPTED** | `reentry_policy`: `allow` \| `skip_if_running` per automation+contact; skips are visible runs. |
| RapidPro versioned documents | **ADOPTED** | Immutable revisions table; runs pin a revision; restore = new version. |
| RapidPro localization table | Deferred v1.1 | Authoring-layer feature; the engine is unaffected. |
| RapidPro per-contact date-field triggers | **ADOPTED** | `contact_date` trigger (date-typed ContactField, offset_days, at_time, once/day scan state). |
| RapidPro save-time dependency inspection | **ADOPTED** | Save validates structure + dependencies; activation requires both clean; the engine re-checks at intake and fails the run honestly. |
| Glific Open Ticket | Deferred (with reason) | Core's `Ticket` model is the platform support desk (tenant→platform), the wrong direction for tenant-internal escalation. v1 escalation = approval step + tool_call assign-conversation. |
| Campaign `completed` event | Not supported in v1 (with reason) | Core emits `campaign.completed` only as an outbound webhook; no in-kernel domain event exists. v1 subscribes to the 5 real events; the gallery's campaign template uses `started`. |
| `run-automation` MCP tool | Deferred to Phase 7 | Registry changes belong to the MCP plugin's own release discipline; the engine's intake/run entry point is exactly what the tool will wrap (panel "Run now" proves it in v1). |
| ai_flow_builder NL→automation | Deferred v1.1 | Separate plugin, separate battery; the definition schema shipped here is its target contract. |

## DEV battery — all green (DEV has no queue worker by design; batteries ran their own daemon)

- **Panel battery 21/21:** two real login sessions (owner + a second tenant); all pages
  200; kill-switch card + settings markers; builder renders with the 45-tool catalogue;
  automation created through the REAL form POST (save & activate); edit POST bumped it
  to v2 (versioning proven live); tenant B gets 404 on tenant A's automation, list does
  not leak it, and sees the plan-flag OFF notice.
- **End-to-end 15/15:** two REAL inbound SMS through the gateway route → runs completed.
  SEND-body run: tool_call get-account ✓, condition true → then-branch send_message ✓,
  tool_call create-campaign ✓ (drafts created). Hello run: condition false → else-branch
  llm step ✓ (stub reply stored at `results.answer`) + send_message ✓.
- **Engine battery (all cases green across the final runs):** failure honesty (dead
  webhook → run failed, error names the step, step row failed) · continue_on_error
  (failed step recorded, later steps ran, run completed) · retries=2 → 3 recorded
  attempts · kill-switch (intake refused while OFF; mid-run flip cancels with
  `kill_switch`) · plan gates (Starter plan refuses; fixture plan runs end-to-end) ·
  authority (system token minted with 20 abilities; SEND step with a read-only token
  fails with the registry's `missing_ability`; same automation completes with the full
  token) · unknown tool (`launch-campaign`) fails honestly · start_flow created a real
  flow run · segment condition took THEN · segment_send delivered to segment members.
- **Waits battery 12/12:** decision run parks `waiting`; approval run parks + creates a
  pending approval row; tick fires a due schedule, the run completes, `next_run_at`
  advances; two digest payloads merge into ONE collecting run, tick closes it,
  `{{trigger.count}}` = 2 reaches the steps.
- **Resume battery 12/12:** a REAL inbound SMS wakes the parked decision run (THEN
  branch, reply stored in context) and does NOT also fire the keyword automation
  (suppression proven by run counts); panel approval POST completes the approval run;
  webhook-in: wrong token 404, right token 202 + run completes with payload visible;
  pause semantics via the real inbound path — message while paused creates NO run,
  message after activation creates exactly one.
- **Panel extras:** run detail page shows per-step keys + trigger payload; template
  gallery copies a draft into the builder; post-reinstall smoke run completed.
- **Chain health:** after the single-flight fix, exactly 1 tick job is pending at any
  time (see bug 4).

## Bugs the battery found and fixed (all in the shipped zip)

1. **Conditions ignored their `source`** — field conditions looked up the bare path
   instead of `trigger.*`, so they always saw null and took the wrong branch.
2. **retries / continue_on_error read from step config** — both are STEP-level keys;
   reading them from config silently disabled both features.
3. **Schedule crash** — `Automation::refreshNextRunAt()` called `->utc()` on the plain
   `DateTime` returned by CronExpression (would have 500'd every schedule automation
   save). Wrapped in Carbon.
4. **Tick fork bomb** — the chain seeder read a timestamp only handle() writes; with no
   worker running, every web request dispatched another tick (1,017 accumulated).
   Fixed with an atomic cache claim + successor single-flight.
5. **Builder Blade traps** — `@json(... ?? new stdClass)` broke compilation; a literal
   `{{trigger.from}}` inside a JS string was eaten by Blade. Both fixed.

## Platform-layer caveats recorded

- **Worker token snapshot:** the core/MCP dispatch layer resolves the access-token
  model once per queue-worker process; mutating a token's abilities mid-flight does
  not reach a long-lived worker until it restarts. In normal operation the automations
  system token's abilities are fixed at creation and never mutated, so the risk window
  is token rotation under a long-lived worker (restart workers after rotating). The
  bridge shares the identity pattern but never mutates its token.
- **Registry schema observation (Phase 7 polish):** `create-campaign`'s inputSchema
  under-declares — the campaigns API also requires channel/body/recipients/source.
  The schema should mark them required; MCP-plugin change, out of Phase 4 scope.
- **DEV environment:** DEV runs no queue worker at all (supervisord = nginx + php-fpm
  only); production executes via the dedicated `sendqon-queue` container.

## Production state

- Fresh verified backup before install (2026-12-02 10:24 UTC, status OK, replica pushed).
- Plugin installed via PluginManager zip route and activated; all 6 tables created;
  **fully inert: 0 automations, 0 runs, no tenant touched.** Feature key `automations`
  registered; no production plan carries it yet, so the feature ships dark (master
  admin excepted per BILA QAYD). Recommendation: enable on Pro and above when the
  owner sets the commercial switch.
- Verified as www-data: plugin active, tables visible, tool catalogue = 45.
- Site 200; guest `/automations` → 302 login; `/bridge` unchanged (302).
- **Untouched, byte-identical:** Postqon OAuth client row md5
  `c7bd6b39163f8471b90335524be0b116` pre = post; Rektrs Assistant agent row md5
  unchanged; knowledge base untouched; bridge tables at 0 rows (as Phase 3 left them).
- **Production finding (Phase 3 latent gap, found + fixed by this lane):** the
  dedicated `sendqon-queue` container (and `sendqon-scheduler`) run the bare
  2026-11-19 image — plugins installed into the web container never reached them
  (only the storage volume is shared). Bridge sweep jobs had therefore been failing
  on unserialize since the Phase 3 deploy (2,707 rows in failed_jobs by the time of
  this lane; the bridge is inert, so impact was noise + the sweep's housekeeping,
  and the dispatch→fail loop self-seeded at web-request rate). This lane copied the
  Bridge + Automations plugin trees into both containers (mode-normalised
  root:root 0644/0755, the B9 rule) and restarted them: failures stopped dead
  (count frozen, last at the restart minute), the bridge sweep chain and the
  automations tick chain now cycle normally (1–2 pending each), and a manually
  dispatched production tick job executed successfully. **Durable route:** the next
  `sendqon:5.0.4-*` image build should bake Bridge + Automations in, like every
  earlier own plugin; until then, any plugin reinstall must repeat this copy step.
  The 2,886 accumulated failed_jobs rows are pre-existing debris (2,710 of them
  predate this lane's production work); left in place for the record.

## Phase 5 blockers / notes

- Bridge tenant-product mode is voice-independent and unblocked.
- Voice tools (`place-call` etc.) remain gated on the `voice` plugin V1 + B10.2
  (owner's phone in hand for the conference-merge proof) — unchanged.
- Phase 7 should pick up: the `run-automation` registry tool (deferred above) and
  the `create-campaign` inputSchema required-fields fix.
