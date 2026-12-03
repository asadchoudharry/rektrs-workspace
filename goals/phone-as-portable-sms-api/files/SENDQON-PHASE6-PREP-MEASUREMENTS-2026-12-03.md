# Sendqon — Phase 6 Prep: On-Box Speech Measurements + Piper Licences + Pipecat Scaffold

**Date:** 2026-12-03 · **Lane:** Phase 6 PREP (everything for the voice front-end that does not need the owner's phone). **No production writes were made** — production was read-only audit (see the B10.2 runbook, `SENDQON-B102-RUNBOOK-2026-12-03.md`); all installs/measurements happened in an isolated host venv at `~/voice-prep/` on offbox-1.
**Purpose:** replace the voice-trio studies' (2026-11-28) *estimates* with *measured facts* on the real box, retire the Piper per-voice licence question, and prove the Pipecat pipeline shape locally before B10.2 unlocks the telephony leg.

## Environment + version pins (all ARM64 wheels, installed cleanly)

| Component | Pin | Why this version |
|---|---|---|
| `pipecat-ai` | **1.17.0** | Current release; the exact version the Pipecat study evaluated (2026-11-22). Pipecat's API churns — pin exact, upgrade deliberately (study condition 3). |
| `faster-whisper` | **1.2.1** | Latest; the study's evaluated version. (ctranslate2 4.9.1, onnxruntime 1.32.0 came with it.) |
| `piper-tts` | **1.8.0** | Latest on the piper1-gpl line; the study's evaluated version. |
| Python | 3.12.3 (host) | Ubuntu 24.04 system Python, isolated venv — nothing installed into any production/DEV container. |

**⚠️ Dependency conflict found (real, reproducible):** `pipecat-ai 1.17.0` pulls **PyAV 19.0.2**, whose `av.open()` dropped the `metadata_errors` kwarg that **faster-whisper 1.2.1's file-path decoding** (`decode_audio`) still passes → any `model.transcribe("file.wav")` call crashes with `TypeError`. **Rule for the Phase 6 companion: always feed faster-whisper numpy arrays, never file paths** (Pipecat's own `WhisperSTTService` feeds buffers, so the pipeline path is unaffected — proven by the scaffold below). Re-check at every pin bump.

## faster-whisper measurements — offbox-1 (2 OCPU Ampere A1, no GPU), int8, cpu_threads=2, beam 5

Method honesty: samples are **Piper-synthesized speech** (lawful, self-generated; reference text known exactly). The box was carrying the **live Sendqon fleet** during measurement (load average 1.8 → 3.8) — these are real co-tenancy numbers, not a quiet-bench best case. Peak RSS is the benchmark process's own high-water mark.

| Model | Sample | Audio | Wall | **RTF** | WER | Peak RSS |
|---|---|---|---|---|---|---|
| small int8 | English, clean (26.1 s) | 26.1 s | 17.8 s | **0.681** | 2.8% | 629 MB |
| small int8 | English, telephony-band 8 kHz (26.1 s) | 26.1 s | 23.2 s | **0.889** | 5.6% | 647 MB |
| small int8 | Urdu, synthetic (15.3 s) | 15.3 s | 24.9 s | **1.631** | 17.7%* | 708 MB |
| base int8 | English, clean | 26.1 s | 4.2 s | **0.162** | 1.4% | 708 MB |
| base int8 | English, telephony-band 8 kHz | 26.1 s | 4.8 s | **0.183** | 1.4% | 708 MB |
| base int8 | Urdu, synthetic | 15.3 s | 6.9 s | **0.452** | 32.3%* | 708 MB |

\* Urdu WER is measured against **synthetic** speech with a known-perfect reference — **indicative only**. Real telephonic Urdu will be far worse (B10's peer-reviewed large-model figure is ≈46.6% WER); nothing here reopens that. Both models returned Urdu in the **correct Arabic script** on this sample (no Devanagari trap observed); the `language="ur"` pin + script check stays mandatory regardless.

### What the numbers change (vs the study's estimates)
- The study estimated small int8 at RTF 0.4–0.8. Measured: **0.68 clean / 0.89 telephony English** (top of band / above it), and **1.63 for Urdu — small is NOT real-time for Urdu on this box.** The study's "small = live leg" default does not survive measurement for Urdu.
- **base int8 is the live-leg engine**: 4–5× faster than small, RTF 0.16–0.18 on English (equal-or-better WER than small on these samples — single-sample evidence, stated as such), 0.45 on Urdu. At RTF ~0.17, a 4-second VAD segment transcribes in ~0.7 s — the pipeline's reply-latency budget (~1.5–3 s) becomes credible for English; two concurrent Route A calls have CPU headroom for segments.
- **small int8 becomes the post-call transcript engine** (best Urdu accuracy of the two, no real-time constraint). Medium int8 was not measured (out of this lane's asks); the study's "medium = batch only" estimate stands unmeasured.
- **Urdu live conversation remains assist-grade** — unchanged conclusion, now with numbers: base gives speed without accuracy (32.3%*), small gives accuracy without speed (RTF 1.63). Verbatim Urdu stays the B10.5 API-STT A/B question (owner BYOK accounts), exactly as the study held.

## Piper Urdu voices — per-voice licences RECORDED (from each voice's own MODEL_CARD, fetched 2026-12-03)

| Voice | Card licence | Facts |
|---|---|---|
| `ur_PK-aegis_female-medium` | **MIT** (front-matter `license: mit` + a "## License — MIT" section) | Female, single speaker, medium, 63.5 MB, espeak `ur` phonemizer, 22050 Hz |
| `ur_PK-fasih-medium` | **MIT** (front-matter `license: mit`) | Male, single speaker, medium, 64.8 MB, v2 (Oct 2026), 22050 Hz |

Both voices are therefore **cleared licence-wise for tenant use** (MIT, per the voice authors' own cards — the card is the grant of record; if a card ever changes, this row must be re-checked). The study's remaining condition is now the only one left: **quality proof** — the owner's listening A/B (renders ready, below). The English reference voice used for prep renders, `en_US-amy-medium`, has a card stating "License: See URL" — used here for internal test material only; no tenant-facing claim is made on it.

### Prompt renders — ready for the owner's listening A/B (one short sitting)
Fixed prompt set from the voice design (greeting / OTP digits / order-status), rendered 2026-12-03 and kept in the goal workspace at `hidden_files/voice-prep/prompts/`:

- `greeting-en_amy.wav`, `otp-en_amy.wav`, `order-en_amy.wav` (en_US-amy-medium)
- `greeting-ur_fasih.wav`, `otp-ur_fasih.wav`, `order-ur_fasih.wav` (ur_PK-fasih-medium)
- `greeting-ur_aegis.wav`, `otp-ur_aegis.wav`, `order-ur_aegis.wav` (ur_PK-aegis_female-medium)

Samples used for STT measurement live alongside in `hidden_files/voice-prep/samples/` (`en_clean.wav`, `en_tel.wav` = telephony-band derivative, `ur_synth.wav` — synthetic, labelled). **A/B scope note:** the Phase 6 battery's A/B compares the two local Urdu voices against each other and against the recorded-prompt baseline; a *cloud* (Azure ur-PK) comparison render requires the B10.5 BYOK account, which does not exist yet — that leg of the A/B waits for the owner's account step and is not a prep gap.

## Pipecat companion scaffold — PROVEN locally (no PSTN, no Asterisk, zero LLM spend)

**Shape:** `samples/en_clean16.wav` → `WavSource` → Silero VAD (`VADProcessor`) → `WhisperSTTService` (small int8, in-process) → **stub LLM echo** (a local frame processor — deliberately NOT the real LLM: no Gemini calls, no credits; the seam is what was being proven) → `PiperTTSService` (stock service, local amy voice) → `WavSink` → `scaffold_out.wav`.

**Verdict: PASS.** The 26 s sample segmented into 4 utterances; each was transcribed, echoed ("You said: …"), and synthesized; output = **1,014,272 bytes ≈ 23 s of 22050 Hz audio**. End-to-end pipeline elapsed ~25 s for the full file on the live-loaded box. Scaffold code + log + output are in `hidden_files/voice-prep/` (`scaffold.py`, `logs/scaffold.log`, `scaffold_out.wav`); the live copy stays at `~/voice-prep/` on offbox-1.

**Integration notes for the Phase 6 lane:**
1. **1.17.0 API specifics**: `VADProcessor(vad_analyzer=...)` (not `analyzer=`); `WhisperSTTService(model="small", device="cpu", compute_type="int8", language=Language.EN)`; `PiperTTSService(voice_id="en_US-amy-medium", download_dir=Path("voices"))` **resolves pre-downloaded voice files from `download_dir`** — no re-download, no HF dependency at runtime if voices are baked in.
2. **Segment-tail accuracy**: the batch transcription of the same audio scored 2.8% WER, but the VAD-segmented run garbled the final short segment ("Our goal is simple: the right message…" → "What is simple, the wait message…"). Segment boundaries cost accuracy on short tails — Phase 6 tuning item (`stop_secs`, segment padding, or a minimum segment length), not a blocker.
3. **The Asterisk joint**: community package **`pipecat-asterisk` is at v0.1.4** (PyPI; repo `NikolayShakin/pipecat-asterisk`, 25★, last pushed 2026-11-15 — alive). It provides `AsteriskWebsocketTransport` + `AsteriskFrameSerializer` (the latter is documented on Pipecat's own docs site). **Its docs state "tested with Pipecat v1.1.0" — our pin is 1.17.0**, so serializer/transport compatibility with 1.17.0 is a named Phase 6 battery item, with the fork-and-own fallback the study already budgeted. Pre-1.0, single-maintainer — as the study priced it.
4. **Asterisk version gate (from the B10.2 audit)**: production's Asterisk is **20.6.0 — no `chan_websocket`** (needs 20.16+/21.11+/22.6+/23). Phase 6 build must first rebuild the PBX image on a chan_websocket-capable Asterisk (B10.0's original source-build plan) or take the `SIPTransport` (baresip) second path. This is a build-lane item, not a B10.2 sitting blocker.
5. **Process placement**: the scaffold ran as a host venv process; the Phase 6 companion should ship as its own container beside `sendqon-pbx` with CPU limits (the bench peaked ~700 MB RSS with one model loaded; budget ~1 GB + per-model headroom).

## Bottom line for Phase 6

Everything that could be retired without the owner's phone has been: the carrier question is isolated into one scripted sitting (runbook), the STT engine choice is measured (**base int8 live / small int8 batch**), both Urdu voices are **MIT-cleared** with A/B renders waiting, and the conversation pipeline is **proven end-to-end locally**. What remains is exactly what was always gated: the B10.2 sitting itself, the Asterisk image rebuild, and the Phase 6 build proper.
