# Study — Fonoster (fonoster/fonoster) as an application layer above Sendqon's Asterisk voice stack

**Date:** 2026-11-28 · **Studied for:** one question — our voice stack is already decided (Asterisk underneath; pipeline Asterisk → Pipecat + faster-whisper → AiGateway/Gemini + MCP tools → Piper; see `../SENDQON-VOICE-CHANNEL-DESIGN-2026-11-28.md` and the corner's PIPECAT / FASTER-WHISPER / PIPER studies). Where, if anywhere, does Fonoster fit as the **application layer** above Asterisk for the `voice` plugin's call-flow/agent layer — and what would it replace or duplicate?
**Sources:** GitHub repo + API + releases page (checked live 2026-11-28), repo `LICENSE` verbatim, repo README, repo docs (`docs/session-protocol.md`, `docs/try-the-new-platform.md`), official docs (docs.fonoster.com — Introduction, How Fonoster works, Self-hosting; updated 2026-11-08). READ-ONLY study — nothing was installed or deployed.

## What it is

An open-source **programmable voice platform** — "the AI that answers the phone": build, test and run voice agents on real phone lines, self-hosted or on Fonoster Cloud. Two application shapes share one phone layer:

- **Autopilot** — a YAML-defined AI agent Fonoster runs for you: pick a catalogued STT product (e.g. `stt.deepgram`), a TTS voice, an LLM (e.g. OpenAI `gpt-4o`), write the prompt; tools, a knowledge base and call transfers are supported. No server of yours runs.
- **Streams (Voice Applications)** — your own code on your own WebSocket server. For every call, Fonoster's **AppBridge** opens one signed WebSocket **session** to your app (protocol `fonoster.session.v1`); the TS (`@fonoster/voice`) and Python (`fonoster-voice`) SDKs wrap it in verbs: `say` (incl. streaming model tokens), `gather` (speech or keypresses), `play` / `playDtmf`, `transfer` (cold / warm / SIP REFER), `hold` / `resume`, `handoff`, `hangup`, plus a raw `audio` track for your own speech stack. A second stream protocol, **`twilio`**, accepts Twilio Media Streams bots unchanged — the docs name **Pipecat bots** explicitly as the intended passenger.

Every call leaves a **signed call record** (participants, transcript, recording) with webhooks (`call.started` / `call.ended` / `call.failed` / `call_record.sealed`). Multitenancy is native: a **workspace** holds numbers, trunks, domains, applications, webhooks, secrets and vendor keys; API keys see only their own workspace. RBAC + OAuth2/JWT auth are listed features.

## 1. Licence

The repo `LICENSE` file is the **stock MIT License** (read verbatim, 2026-11-28; © Fonoster Inc) — the brief's "MIT" is **confirmed**. MIT permits commercial SaaS use, modification and tenant-facing embedding with only a notice duty. No activation, no usage notice, no brand conditions (contrast Evolution API in this corner). *Verification limit, stated honestly:* the root LICENSE is MIT; an exhaustive sweep for per-component licence files inside the monorepo could not be completed at study time (GitHub API rate limits), so sub-package exceptions are **not exhaustively excluded** — a pre-adoption lane would re-check the tree. Nothing in the README or docs signals any exception.

## 2. What it adds that we don't have

Against the decided stack (Asterisk = call control/merge/recording/billing; Pipecat = conversation pipeline; `voice` plugin V1 = line registry + `POST /api/v1/voice/calls` + webhooks + metering):

| Fonoster piece | Do we have it? | Delta |
|---|---|---|
| **A finished call-application layer** — session protocol + SDKs with say/gather/transfer/hold verbs, signed connections, fallback apps | **No.** Our design has the voice plugin placing calls and a Pipecat leg for conversation; nothing yet gives a *developer* (us, or later a tenant) a verb-level API for scripted call flows | Real — this is the layer our Phase 6 design leaves thinnest |
| **Autopilot** — prompt-defined agent with catalogued cloud STT/TTS/LLM, tools, KB, transfers | Partially — Pipecat + AiGateway gives the same *capability*, assembled by us | Fonoster's is pre-assembled, but only with **its** catalog (Deepgram / ElevenLabs / OpenAI / Groq per the rebuild's catalog seed) — no local faster-whisper/Piper, no Gemini-behind-AiGateway as a first-class entry that we could verify |
| **Signed, sealed call records** as a product feature | Partially — Asterisk records + our CDRs exist; cryptographic sealing does not | Minor; a product nicety, not a gap |
| **Workspace multitenancy for voice** (numbers/trunks/apps per workspace) | Partially — the voice plugin's line registry is ours to build per-tenant anyway | Fonoster's is built, but adopting it means tenants live in *Fonoster's* tenancy, not Sendqon's |
| **Pipecat hosting over the `twilio` stream protocol** | No — our Pipecat plan reaches Asterisk via `chan_websocket` / SIPTransport | A genuine alternative joint (see §4) — with a hard functional cut (below) |

## 3. Stack fit — the decisive section: who terminates the call?

**Fonoster terminates on its own media stack; it does not drive an external Asterisk.** The rebuilt platform's own try-out doc draws the stack and states it flatly — "No Asterisk":

```
softphone ──SIP──▶ Routr ──▶ Roomr node ──media-control (NATS)──▶ AppBridge ──WebSocket──▶ app
            RTP ──▶ RTPEngine ──▶ Roomr node ◀──RTP──▶ AppBridge        └─▶ call record ─▶ MinIO
```

Routr (their SIP proxy, now v3) + RTPEngine (media) + a Go "Roomr" node + AppBridge + Postgres + NATS + MinIO, deployed as a Docker Compose fleet — a **second PBX-class stack** beside `sendqon-pbx`, on the same 2 OCPU / 12 GB ARM64 box that already carries the whole Sendqon fleet. (ARM64 image availability for every component is **unverified** — a pre-adoption check, not a detail.)

The only way Fonoster and our Asterisk meet is **SIP trunking**: Fonoster connects to carriers over trunks, and our Asterisk could be configured as one of those trunk endpoints. That inverts our design: Fonoster would own the number, the application and the call record, and our PBX — the component that owns the conference-merge, the SIM lines, the recording and the per-minute billing (the things B10.0/B10.1 proved and B10.2 will prove) — would be demoted to a dumb trunk behind it. Route A's whole value (real SIM caller ID, merge leg, ~Rs 0.25/min bundle economics) lives exactly in the layer Fonoster would take over.

And the Pipecat meeting point cuts the wrong way too: a `twilio`-protocol stream gets **raw audio but no call control** (docs, verbatim substance: "`twilio` streams receive keypresses but have no call control: no transfers, hold or sending keypad tones"), while the `fonoster`-protocol stream that *does* get call control makes **Fonoster do the speech** with its catalogued cloud providers — displacing faster-whisper/Piper and our local-first cost story. Either way, one of our decided pieces is amputated.

## 4. Integration route

**Reference-only today; one named watchlist shape.** No companion, no plugin, no trunk link in the current design. The single shape worth keeping on record: *if* a future tenant-facing "voice apps" product ever needs a verb-level developer API faster than we can build it into the `voice` plugin, Fonoster-as-companion **in front of trunk lines only** (Route B/C territory — never in front of the SIM merge leg) is the candidate, re-studied at that time against whatever version line it has stabilised on. For the decided Phase 6, the call-flow/agent layer is Pipecat (already GO) plus the voice plugin's own verbs — Fonoster would be a third orchestrator competing with Pipecat for the same seat.

## 5. Effort

- This study: the whole cost today.
- Hypothetical companion adoption (for scale honesty): standing up the Compose fleet + trunk wiring + workspace/tenant mapping + a Sendqon-side bridge ≈ **3–4 lanes**, *plus* re-proving call control/recording/billing semantics that Asterisk already gives us — i.e. paying lanes to arrive behind where we already are. Not recommended at any phase of the current programme.

## 6. Risk

- **Maturity — judged strictly, as briefed.** The README's own banner (verbatim): *"Major upgrades underway. We're moving fast, so expect breaking changes and some instability for a while. We're pausing contributions for now."* The version line is **v0.66.0 (2026-11-19)** — still pre-1.0 — with a release cadence of **multiple releases per day** (v0.59 → v0.66 inside five days, including swapping the SIP core to Routr 3 and the media node mid-flight). The platform in the repo is literally mid-rebuild (`ops/rebuild/` is the new stack; the legacy stack still coexists on offset ports). Building a tenant product on this today means building on a moving floor.
- **Maintainer concentration:** the release notes for the entire current line are authored by one person (psanders, the founder). Bus-factor 1 on the components that would carry our calls.
- **Design-inversion risk:** the only integration shape makes Fonoster the call owner and Asterisk a trunk — adopting it casually would silently re-decide the voice architecture this programme already settled (and would strand the B10.2 merge proof, which is a property of *our* PBX leg).
- **Speech-catalog lock:** Autopilot/`fonoster`-stream speech is Fonoster's provider catalog (cloud, per-minute vendor cost, vendor keys per workspace) — our local STT/TTS economics and the Gemini brain do not ride along.
- No licence risk (§1). No ban-risk dimension (it is a platform, not an unofficial client).

## 7. Maintenance health (live-checked 2026-11-28)

**8,178 stars, 567 forks**, created 2018-02-04, last push 2026-11-27 (the day before this study) — the project is *very* active. 7 open issues (a low absolute number; read alongside the contributions pause — plausibly triage discipline, possibly a young issue queue on the rebuilt line; **not independently verifiable** either way). Releases: v0.66.0 on 2026-11-19, several per week through the 0.6x line. Company-backed (Fonoster Inc, cloud offering). Health verdict in one line: *alive and sprinting — which at pre-1.0, mid-rebuild, is precisely the problem for a dependency.*

## 8. Verdict — **WATCHLIST** (as software: NO-GO for the current voice build; as a design reference: adopted in part)

Fonoster is a well-conceived platform and its session-protocol/SDK shape is the best open reference we have seen for what a verb-level voice-app API should feel like — the `voice` plugin's own future verbs should be designed with its session model open on the desk (ideas are free; MIT would even permit more, but there is nothing here we need to copy as code). As a running layer it fails our fit on three independent grounds, any one of which is sufficient: (1) it **terminates on its own stack** and cannot sit *above* our Asterisk — the only meeting shape inverts the decided architecture and strands B10.2; (2) its Pipecat path strips call control, and its full-control path strips our local speech stack; (3) it is **pre-1.0, mid-rebuild, single-maintainer, and says so itself** — the wrong foundation for a tenant-facing channel this year.

*Re-open triggers: Fonoster ships a stable 1.x line with a settled session protocol AND a documented mode for driving/ceding to an external media server (or our Route B trunk business grows to where a separate voice-app platform earns its own host); or a paying tenant contract names a Twilio-style voice-app API as a requirement. Until one fires, the seat stays Pipecat's.*
