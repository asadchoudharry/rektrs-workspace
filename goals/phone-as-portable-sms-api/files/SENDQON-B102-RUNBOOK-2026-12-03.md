# Sendqon — B10.2 Proof-Call Runbook (owner sitting script)

**Date prepared:** 2026-12-03 · **Status:** READY — waiting only on the owner's phone sitting.
**What this is:** the exact, minute-by-minute script for the B10.2 battery — the gating proof for the voice channel (design: `SENDQON-VOICE-CHANNEL-DESIGN-2026-11-28.md` §7 Phase V0) and for Phase 6 of the Automation + 2-Way MCP programme. One sitting, owner's gateway phone in hand, operator (Muse) watching the server side live.
**Expected length:** ~35 minutes (Zong + Ufone) · ~45–60 minutes if a Jazz SIM is also tested.

---

## 1. What this sitting must prove (and what it does not)

Android gives apps **no SIM-call audio path** (B10 research, settled). The only software route to programmable voice on a gateway SIM is the **conference-merge bridge**: the phone holds the customer call on its SIM, dials a second leg to our PBX, and the **carrier merges** them — the PBX then hears both sides (recording, prompts, TTS, IVR). Two facts are the carrier's decision, not ours, and are **unproven for every Pakistani carrier** until this sitting runs:

1. **Merge** — does the carrier allow a 3-way conference merge on this SIM/plan at all?
2. **DTMF pass-through** — when the *customer* presses keys, do the tones reach the other conference participants (the future PBX leg)? If merge works but DTMF does not, Route A degrades to speak-only + voice-recognition menus on that carrier (ESP32 lines keep full DTMF).

**A carrier "no" is not a failed sitting.** It is a recorded, decision-grade answer: that carrier ships **ESP32-only** (B10.3), stated plainly, and the Phase 6 build proceeds for the carriers that passed. The sitting fails only if it produces no verdicts.

**What this sitting does NOT need:** the gateway app has no Bridge Mode yet (no default-dialer/InCallService in v5.5.0 — that is Phase 6 build). The merge proof uses the **stock dialer manually**, because the property being proven is the *carrier's*, not the app's. App automation comes after, and only for carriers that pass.

---

## 2. Readiness audit — verified 2026-12-03 (production, read-only)

### Ready ✅
| Item | Evidence (2026-12-03) |
|---|---|
| PBX companion `sendqon-pbx` | Up 13 days, image `sendqon-pbx:1.0.0`; Asterisk **20.6.0** running, AMI connected, `res_timing_timerfd` loaded (B10.0 IVR fix intact), MixMonitor available |
| Telephony adapter | `GET /telephony/status` → `enabled: true`, `server_id: 8`, bootstrapped 2026-11-19, **Reverb connected**, `last_error: null`, 0 active calls |
| Companion config | `telephony` block present (panel URL + service token present — values never printed), `lines: []` |
| Telephony server **id 8** "PBX Telephony" | DB status **healthy**, health timestamp **2026-12-03 05:57:46 UTC** (health loop alive today), version 1.0.0, load 0, tunnel off |
| `phone_bridge` shim plugin | v1.0.1, status **active** |
| Gateway device 2 (owner's phone) | **Live**: last seen 2026-12-03 06:00:14 UTC (minutes before the audit), app **v5.5.0**, battery 36%, not paused |
| SIM 3 — **Zong** +92 318 073 5877 (slot 0) | `is_enabled = 1` |
| SIM 4 — **Ufone** +92 332 877 6333 (slot 1) | `is_enabled = 1` (reads enabled today) |
| Pairing surface | Routes live: `POST channels/phone-bridge/pairings`, admin telephony pages under `admin/service-servers/telephony` |

### Stale / not ready ⚠️ (none of these block the sitting; each is recorded so nobody discovers it live)
1. **Zero paired lines in production** — `channel_connections = 0`, `calls = 0`, companion `lines: []`, no `telephony-state.json`. Nothing has ever paired (by design — this sitting is the first).
2. **No PSTN path into the PBX today** — Asterisk has **no PJSIP endpoints and no trunks**; the GSM modem daemon (telephony server 7, status `pending`, never health-checked) has **no production container** (dev only). There is currently **no number a phone can dial that Asterisk answers**. Consequence: this sitting proves merge + in-conference DTMF with a **stand-in second leg** (§4). The real PBX-leg end-to-end proof belongs to the Phase 6 build, after an enabler is chosen: (a) start the modem-daemon line (production change + modem hardware state unknown), (b) a DID that forwards to the PBX (owner purchase), or (c) ESP32 line (B10.3 hardware). **The carrier verdicts from this sitting are valid regardless of which enabler follows.**
3. **Asterisk 20.6.0 has no `chan_websocket`** (module absent; ConfBridge not loaded in the running config). The Phase 6 Pipecat leg's first-choice path (`chan_websocket` + `pipecat-asterisk`) needs Asterisk **20.16+ / 22.6+** — an image rebuild item for the Phase 6 build lane, **not** a sitting blocker (the carrier merge proof does not use it).
4. **`phone_bridge` plan flag = false on all 7 plans** — owner's pricing decision, expected. The master-admin workspace can still create pairings (admins hold every live feature on their own workspace — B10.1 battery precedent).
5. **No Jazz SIM in the fleet.** The phone carries Zong + Ufone. The design names "Jazz + Zong first" — Zong is covered; a Jazz verdict needs a Jazz SIM physically inserted (owner's choice, §5 step J). Ufone is tested as the second in-phone carrier either way.

---

## 3. Roles + kit

- **Owner** — gateway phone (device 2) in hand; performs every phone tap in §5. No other device, account, or payment is needed.
- **Operator (Muse)** — on the server side throughout: watches `sendqon-pbx` adapter status + Asterisk channels live, timestamps each step, fills the §7 template. Before the sitting, the operator re-runs the §2 spot-checks (adapter status, server 8 health, device 2 last-seen) so the sitting starts from a verified-green board.
- **Test callee** — one ordinary second handset with a reachable number (any network; a family/office phone is fine). Its user must be able to: answer, talk, press DTMF keys on cue, and report what they hear. **This number is agreed before the sitting starts** and written into the §7 template.
- **Stand-in second leg ("PBX stand-in")** — a third handset *or* the test-callee handset doubling roles is **not** acceptable (the stand-in must be a separate conference participant). If no third handset exists, the stand-in leg is dialled to the **Ufone SIM in a second phone** if available — otherwise the sitting runs the two-SIM variant in §5 note B.
- **Owner prep (5 minutes, before the sitting):** charge the phone above 50% (it was 36% at audit); both SIMs carry balance/a bundle — **a merged call burns the SIM's minutes on both legs**; keep the phone on the stock dialer (not the Sendqon app) for the tests; note each SIM's current bundle/balance if visible.

---

## 4. How the merge test works (the shape every carrier test follows)

1. Owner dials the **test callee** from the SIM under test → callee answers → two-way audio confirmed.
2. Owner taps **Add call** → dials the **stand-in number** → stand-in answers. (First call is auto-held by the carrier — note whether the callee hears hold music/silence.)
3. Owner taps **Merge** → conference forms. Note: time from Merge tap to conference active; whether the dialer shows a conference/participant view.
4. **Audio matrix** (each direction, spoken count "1-2-3"): owner→callee, callee→owner, owner→stand-in, stand-in→owner, callee→stand-in, stand-in→callee.
5. **DTMF matrix**: callee presses `5` then `2` → does the **stand-in hear the tones**? Does the **owner hear them**? Then stand-in presses `7` → callee + owner report. (Tones heard in-conference = the carrier carries DTMF as in-conference audio — the property the PBX leg will rely on. If the dialer instead shows the digits as network signals with no audible tone, record that exactly.)
6. **Call-waiting probe**: while the conference is live, the operator (or a fourth phone) calls the SIM under test → record what happens (beep + option to hold/merge, auto-reject, voicemail).
7. Owner ends the conference. Note: does ending drop **all** legs, and can a single leg be dropped first (participant management) if the dialer offers it?
8. Immediately after: owner notes the SIM's balance/bundle delta if the carrier shows it (two-leg minute cost evidence).

**Pass criteria per carrier** (from the voice design):
- **FULL PASS** — merge completes (≤ ~15 s after stand-in answers) + full audio matrix + callee DTMF heard by the stand-in participant. → Route A sells **announce + OTP + click-to-call** on this carrier.
- **PARTIAL (speak-only)** — merge + audio pass, DTMF does not pass. → Route A sells **announce + click-to-call**; OTP/IVR on this carrier = voice-recognition fallback or ESP32.
- **NO** — merge unavailable (button missing/greyed, carrier error, conference never forms after the §6 fallbacks). → Carrier recorded **ESP32-only**; no retry loop in the sitting.

---

## 5. The sitting, minute by minute

**T+0–5 — Board check (operator-led, owner idle).** Operator re-verifies §2 greens live (adapter status, server 8 health, device 2 last-seen fresh). Owner confirms: phone charged, both SIMs' balance/bundle noted, test-callee + stand-in numbers agreed and written into §7.

**T+5–15 — Pairing against server 8 (panel, operator + owner watching).**
1. Operator (master-admin session): **Admin → Service Servers → Telephony** → confirm server 8 "PBX Telephony" shows healthy.
2. Create the phone-bridge line for the owner's phone: **Channels → Phone Bridge → Pairings → New pairing** (route `channels/phone-bridge/pairings`), naming the line for device 2, targeted at server 8. Record the issued **connection id** + the **6-digit device PIN** the flow issues into §7.
3. **Known-unknown, handled honestly:** the current gateway app (v5.5.0) has no Bridge Mode screen to type the PIN into — the app-side claim is Phase 6 build work. If the panel flow completes the line registration server-side, record the connection id as the sitting's pairing deliverable. If the panel insists on an app-side claim to finish, **record the exact screen/message, do not stall** — the merge tests below do not depend on the app, and the claim step becomes a named Phase 6 build input.
4. Owner action in this phase: none beyond having the phone unlocked nearby. (If any step unexpectedly asks for a sign-in or a code, it is the owner's to enter, on his own screen — never relayed.)

**T+15–30 — Zong merge test (SIM 3, +92 318 073 5877).** Run §4 steps 1–8 exactly. Operator timestamps: dial, answer, add-call, merge tap, conference active, each DTMF result, call-waiting result, end. Owner narrates the dialer state at each step (MIUI dialer labels differ — the exact wording of any error is evidence, quote it).

**T+30–40 — Ufone merge test (SIM 4, +92 332 877 6333).** §4 again, unchanged. (Ufone is prepaid-thin historically — if the SIM lacks balance for two legs, record that as the blocker, top-up is the owner's act, and the test reruns in a later sitting; do not substitute another SIM silently.)

**T+40–50 — Jazz variant (ONLY if a Jazz SIM is available to insert).** Power off, insert Jazz SIM in slot 0/1, power on, §4 again. If no Jazz SIM exists, this block is skipped and §7 records: *"Jazz — not tested, no Jazz SIM in fleet; verdict deferred to any future sitting; launch carriers = the ones proven."*

**T+50–55 — Wrap-up.** Operator reads the §7 template back; per-carrier verdicts agreed while the evidence is fresh; the §8 enabler choice for the real PBX leg is noted (not decided under time pressure unless the owner volunteers it).

*Note B (two-handset variant):* if no third handset exists for the stand-in leg, the stand-in leg is dialled to the **other SIM's number in a second phone** if one is available; if truly only two phones exist (gateway + callee), run steps 1–4 and 6–8 (merge of callee + a call to the operator's own number as stand-in, with the operator reporting DTMF audibility from their side). A sitting with merge+audio verdicts but a weaker DTMF observation is still decision-grade — record which variant ran.

---

## 6. If a merge fails — fallback evidence to capture (per carrier, before moving on)

1. **Exact dialer state**: is there an "Add call" button? A "Merge" button — present, greyed, or absent? Screenshot if the owner can take one.
2. **Exact carrier response**: any on-screen error text (quote verbatim), any SMS from the carrier arriving during/after the attempt (conference-calling add-on offers are common — keep the text).
3. **Plan facts**: SIM's current bundle/package name and whether the carrier's own app/USSD shows a "conference call" or "multi-party" add-on for the line. (Prepaid plans frequently ship with 3-way calling OFF; an add-on existing = the carrier answer is "not on this plan", not "never".)
4. **One retry only**, after checking the add-on state — if an add-on can be activated by the owner on the spot (his act, his account), activate and retry once. Otherwise stop: the verdict is recorded as **NO (plan-level)** vs **NO (carrier-level)** — the distinction decides whether Phase 6 re-tests after a plan change.
5. **Supplementary services check** (owner, after the sitting, optional): the carrier's conference-calling status can often be read via the MMI codes for call-waiting/multi-party services — record whatever the phone reports, uninterpreted.

---

## 7. Go / No-Go recording template (fill during the sitting)

```
B10.2 SITTING — date/time (PKT): ____________  Operator: ____________
Test callee number: ____________  Stand-in number: ____________  Variant (3-handset / Note B): ______

PAIRING (server 8)
  Connection id issued: ______  Device PIN issued: yes / no  App-side claim: completed / blocked at: ____________
  Line visible against server 8 in panel: yes / no

CARRIER: Zong (SIM 3, +92 318 073 5877)
  Merge: PASS / FAIL (time to conference: ____ s)   Audio matrix: 6/6 / partial: ______
  Callee DTMF heard by stand-in: YES / NO / NOT OBSERVED   Stand-in DTMF heard by callee: YES / NO
  Call-waiting during conference: ____________________
  Leg-drop control: all-only / per-leg   Balance delta: ____________
  Failure evidence (if FAIL): ____________________________________________
  VERDICT: FULL (announce+OTP+click-to-call) / SPEAK-ONLY / ESP32-ONLY

CARRIER: Ufone (SIM 4, +92 332 877 6333)   [same fields]
  VERDICT: ______

CARRIER: Jazz (SIM: ____________ / NOT TESTED — no Jazz SIM in fleet)
  VERDICT: ______

ENABLER for the real PBX-leg proof (Phase 6): modem-daemon line / DID purchase / ESP32 first — noted: ______
```

---

## 8. What the Phase 6 build does with each outcome

- **≥1 carrier FULL PASS** → Phase 6 proceeds as designed: `voice` plugin V1 (line registry, `POST /api/v1/voice/calls`, webhooks, panel click-to-call) + gateway-app Bridge Mode for the passing carriers + Pipecat companion on the Asterisk leg (after the Asterisk ≥20.16/22.6 image rebuild for `chan_websocket`). Per-carrier capability matrix published in-panel — honest "OTP on Zong, speak-only on Ufone" beats silent failure.
- **Merge PASS, DTMF FAIL on all tested carriers** → V1 ships placement + click-to-call + announce; OTP/IVR waits for Route B (trunk) or ESP32 lines; the B10.5 API-STT voice-menu fallback is evaluated.
- **Merge FAIL on all tested carriers** → Route A software bridge is dead as designed-hoped; Phase 6 re-plans around **B10.3 ESP32 lines first** (hardware purchase is the owner's step: 2× Waveshare ESP32-WROVER-E-N16R8) and Route B trunk work moves up. The MCP programme's other phases are unaffected (all live).
- **Pairing blocked at the app-claim step** → the claim UX joins the Phase 6 app scope explicitly (it is already implied by Bridge Mode); no other change.

*End of runbook. Companion prep evidence (speech measurements, Piper voice licences + prompt renders, Pipecat scaffold) is in `SENDQON-PHASE6-PREP-MEASUREMENTS-2026-12-03.md`.*
