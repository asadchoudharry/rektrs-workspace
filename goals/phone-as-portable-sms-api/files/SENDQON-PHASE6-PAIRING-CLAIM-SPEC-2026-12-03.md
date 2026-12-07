# Sendqon Phase 6 — Gateway-App Pairing-Claim Spec (Bridge Mode claim flow)

**Status:** SPEC — build input for the next gateway-app release (post-v5.5.0).
**Written:** 2026-12-03, Phase 6 Stage 1 verification lane, from code-proven findings of the
B10.2 sitting first pass (2026-12-03) and the running production code.
**Scope:** how the own Android gateway app (`com.rektrs.sendqon`) must claim a phone_bridge
pairing so a SIM line registers against a telephony server (production: server 8 "PBX Telephony").

---

## 1. What is proven (from the running code, 2026-12-03)

1. **Pairings are issued server-side** through `PhoneBridgePairings::issue` — the exact path the
   panel POST uses. A pairing carries: target telephony server (the system's `pairingServer()`
   pick), a **4-digit** code (not 6 — the runbook's "6-digit PIN" wording was an assumption),
   state `waiting`, and a **15-minute TTL**. An unclaimed pairing simply lapses; re-issue takes
   seconds and needs no cleanup.
2. **The claim endpoint accepts only `device_kind ∈ {adapter, windows}`.** A pairing is claimed
   by a Bridge Adapter or the Windows App; the claim is what creates the `ChannelConnection`
   (production count was 0 at audit — no line has ever been claimed).
3. **The Android gateway app v5.5.0 is not a claim client at all** — it has no Bridge Mode
   screen and calls no claim endpoint. This is not a configuration gap; the client capability
   does not exist in the build. (Sitting pairing id 3 was issued and lapsed unclaimed for
   exactly this reason.)
4. The merge/carrier proofs (B10.2) do **not** depend on this claim — they test carrier
   properties through the stock dialer. This spec gates only the *productised* Route A line
   registration used by the `voice` plugin.

## 2. What must be built — server side (core, PR candidate)

The claim contract must learn a third device kind without weakening the existing two:

1. `device_kind = android` accepted by the pairing claim path, bound to an **already-paired
   gateway device row** (the app's existing device pairing — device id 2 in production —
   is the identity anchor; a bridge claim must never create a second, unauthenticated
   identity for the same handset).
2. Claim request authenticates with the gateway app's existing device credentials
   (same channel the app already uses for SIM sync / heartbeat), plus the 4-digit pairing
   code. Code stays single-use, 15-minute TTL, rate-limited per device.
3. On claim, the server creates the `ChannelConnection` for the target telephony server,
   one line per SIM slot (slot 0 / slot 1), each line carrying: SIM phone number, carrier
   (from the SIM sync data), and the per-carrier capability flags the B10.2 verdicts set
   (merge / DTMF / announce / OTP) — defaulting to the most restrictive values until a
   carrier's verdict is recorded.
4. Unclaim/revoke from the panel must tear the connection down and mark the lines
   unavailable to the `voice` plugin immediately.

## 3. What must be built — app side (gateway app, next release)

1. **Bridge Mode screen** (Settings → Bridge Mode): shows claim state per SIM slot
   (unclaimed / waiting / claimed-to-server-name), a code entry field, and Claim /
   Disconnect actions. No claim UI anywhere else.
2. **Claim flow:** user requests a pairing in the panel (or the app requests one through
   its device channel) → enters the 4-digit code → app calls the claim endpoint with its
   device credentials → on success the screen shows the server name + per-SIM line state.
3. **Line state sync:** the claimed lines ride the app's existing periodic sync (the same
   `PUT /device/sims` companion sync), so panel and app never disagree about which SIMs
   are bridge lines. Loss of claim (revoke / expiry of a re-pair) surfaces as a Home
   alert card, same pattern as the low-balance alert.
4. **No new permissions** are needed for the claim itself. (Call-direction features —
   default-dialer / InCallService for automated merge — are a separate Phase 6 item,
   gated on the B10.2 carrier verdicts, and are NOT part of this spec.)

## 4. Acceptance (when built)

- Fresh pairing issued in the panel is claimed from the app in under a minute; the
  `ChannelConnection` appears server-side and the `voice` plugin's line registry lists
  both SIM lines with the recorded capability matrix.
- Wrong code → refused, no connection, attempt logged; expired code → refused with the
  expiry stated; revoked in panel → app shows disconnected on next sync.
- Regression: adapter/windows claims behave byte-identically to today.

## 5. Explicit non-goals

- No change to the B10.2 sitting flow (stock-dialer merge proofs proceed without this).
- No silent auto-claim: a human enters the code, in the app, every time.
- No new credential type: the claim reuses the app's existing device identity.
