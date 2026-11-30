# Study — Dittofeed (dittofeed/dittofeed) as design mining for Sendqon's `automations` plugin

**Date:** 2026-11-28 · **Studied for:** one question — how much of Dittofeed's journey/segment design is worth mining for our `automations` plugin (Phase 4 of `../SENDQON-AUTOMATION-MCP-DESIGN-2026-11-28.md`, already approved and building; the Novu study in this corner already flagged three candidates: digest node, per-automation preference model, `critical` semantics). This study does **not** re-open the Phase 4 design; anything below is a **flagged candidate**, not an adoption.
**Sources:** GitHub repo + repo page + commits (checked live 2026-11-28), repo `LICENSE` + README verbatim, official docs (docs.dittofeed.com — Introduction, Journeys, Segments), repo `docker-compose.yaml`. READ-ONLY study — nothing was installed or deployed.

## What it is

An open-source **customer engagement platform** (Customer.io / OneSignal alternative): ingest user data + events (Segment, Reverse ETL, or its API), define **segments**, and message users through **broadcasts** (one-off sends to a segment) or **journeys** (automated, event-triggered flows) across email, SMS, mobile push, WhatsApp and Slack, delivered through third-party ESPs/providers (SendGrid/SES class). Repo stats at study date: **3,092 stars, 440 forks, 1,761 commits, created 2022-10-01** (GitHub, 2026-11-28).

### The model, in the terms our design uses

- **Segments are a composable node tree**, computed continuously from the event stream: **Trait** (user property = value), **Performed** (user did event X, with count/recency-style conditions), **Keyed Performed** (performed, keyed for event-entry journeys), **Includes** (array trait contains value), **And / Or** combinators, **Subscription Group** membership, **Manual** (CSV upload), and **Random Bucket** (a fixed % of users — the A/B primitive). One segment definition is then reused in **three places**: journey entry gate, in-journey **Segment Split** condition, and broadcast audience.
- **Journeys are a small, closed node set**: **Entry** (segment-entry or event-entry) → **Message**, **Delay** (fixed wait), **Wait For** (pause until the user *enters a segment* — an event-condition wait, not a timer), **Segment Split** (branch on segment membership), **Exit**. Journey lifecycle: Not Started → Running ↔ Paused, with a defined pause semantics (in-flight users progress but messages are skipped and the user exits early).
- **Broadcasts are a separate resource from journeys** — a one-off send to a segment, not a degenerate journey. The split is structural in the product, not a UI shortcut.
- Execution rides **Temporal** workflows; the fleet is Node/TypeScript + Postgres + **ClickHouse** (event/segment computation) + Redpanda/Kafka + Temporal — a heavy, analytics-grade stack (see §3).

## 1. Licence — the split that decides everything

The repo `LICENSE` is the **stock MIT License** (read verbatim, 2026-11-28; © Idea Market Inc.) and the README closes with "MIT licensed, and free forever" — **for the open-source codebase**. The same README carries the decisive footnote, verbatim: *"Email support to learn more about our licensed closed-source codebase, which includes features like **multi-tenancy, embedding, and white-labeling**."* The repo root even ships a `docker-compose.ee.yaml` — the enterprise shape exists, but the code behind multi-tenancy/embedding/white-label is **closed and separately licensed**. The brief's caveat is therefore **verified from the repo itself**:

- **Design mining:** unaffected — ideas are never licensed; MIT would permit code reuse too, but see §6 for why we mine models, not code.
- **Internal use** (Rektrs messaging its own customers from a single-tenant install): permitted by MIT as far as the open codebase goes.
- **Tenant-facing use: stops exactly where the brief said.** A SaaS needs multi-tenancy and white-label by definition; both are the vendor's paid closed source. Running the MIT core per-tenant to dodge that would be an ops absurdity (§3), not a loophole worth taking.

## 2. What it adds that we don't have — the minable model ideas, honestly graded

Our Phase 4 baseline: triggers (inbound message, schedule, webhook-in, campaign/flow events, MCP-invoked), actions (channel sends via the MCP registry, tool call, LLM step, KB query, webhook-out, delay, condition/branch, human-approval), run viewer, template gallery; Novu already contributed digest/preferences/`critical` as flagged candidates. Against that baseline:

| Dittofeed idea | Do we have it? | Worth flagging for Phase 4? |
|---|---|---|
| **One segment definition, three uses** — the same composable audience object serves as automation entry gate, in-flow branch condition, and broadcast/campaign audience | **Partially.** Sendqon core has contact segments (`list-segments` is already an MCP tool), and campaigns target them — but the Phase 4 design's branch node conditions on *step output*, not on a reusable segment object | **Yes — the strongest candidate in this study.** Making the branch node able to test "is this contact in segment S" (and letting an automation's entry gate *be* a segment) unifies three surfaces we already own, at near-zero model cost: segments stay core's, the plugin just references them |
| **Wait For node** — pause a run until a *condition becomes true* (user enters a segment / performs an event), with timeout — distinct from Delay | **No.** Our catalogue has delay (time) and branch (immediate test), nothing that *waits on the world* | **Yes.** It is the node that turns "send → wait 2 days → check" polling patterns into one declarative step ("wait until the customer replies / pays / enters segment, up to 3 days, then branch"). Pairs naturally with our inbound-message trigger machinery. Cost honesty: it needs the run engine to park and re-wake runs on segment/event changes — a real engine feature, cheaper to design in now than retrofit |
| **Segment node vocabulary: Performed (event + count/recency) and Random Bucket** | Partially — core segments exist; whether they support performed-event conditions with count/recency windows was **not verified** in this study (a Phase 4 spec-time check against core, not a Dittofeed question) | **Yes, as vocabulary.** "Performed: received ≥2 SMS and clicked none in 14 days" is the shape engagement automations actually need; Random Bucket is the honest A/B primitive for automation variants. Flag both as segment-model requirements to check/extend in core, not as plugin features |
| **Broadcast ≠ journey as separate resources** | Already our shape — campaigns (core) are the broadcast resource; automations are the journey resource | **No action — validation.** Dittofeed independently arriving at the same split supports keeping campaigns and automations as separate first-class objects rather than making automations subsume campaigns |
| **Pause semantics for live journeys** (pause stops new entries; in-flight users advance but their messages are skipped, exiting them early) | Not specified in our design | **Yes, as a spec footnote.** One paragraph in the Phase 4 run-engine spec; Dittofeed's semantics are a sane default to copy as *behaviour* |
| **Git-based resources / testing SDK with simulated time** (their roadmap items) | No | **No.** Developer-product features; our tenants are panel users, and ai_flow_builder is our generation surface. Recorded so it is not re-proposed |
| **Embedded builders** (their headline differentiator) | — | **No, and licence-barred anyway** (§1): embedding is in the closed-source tier |

**What Dittofeed does *not* give us, even as ideas:** anything channel-shaped. Its messages leave through ESP/provider integrations; like Novu, a Dittofeed step can never natively send through a tenant's SIM gateway or our WhatsApp bridge. And its segment engine presumes an event-firehose product (Segment/Reverse-ETL ingestion, ClickHouse computation) — our tenants' "events" are messaging events inside Sendqon itself, a far smaller and already-owned stream.

## 3. Stack fit (as a hypothetical companion)

Poor, and heavier than Novu's. The compose fleet is **Temporal + Postgres + ClickHouse + Redpanda** plus the app services — an analytics-grade event platform that would dwarf the rest of offbox-1 (2 OCPU / 12 GB) combined, to compute segments over events Sendqon already holds in MySQL. Even the vendor's own "lite" compose exists because the full stack is a lot. Internal single-tenant use is the only shape that is even discussable, and Rektrs' own engagement needs are already covered by Sendqon itself (it is, after all, our own messaging platform) plus the listmonk verdict for newsletter-shaped work. There is no gap left for a Dittofeed install to fill.

## 4. Integration route

**Reference-only.** No plugin, no companion, no API link, no licence purchase. The borrowable items in §2 are specifications to consider while the `automations` plugin's node catalogue and segment references are being written.

## 5. Effort

- This study: the whole cost of the ideas.
- If the owner accepts the flagged candidates: segment-referencing branch/entry + Wait For are **spec decisions inside Phase 4's existing 4–5 lanes** *if* made before the run-engine schema freezes (the Wait For wake-up mechanism is the one item with real engine weight — decided late, it becomes its own follow-up lane). The pause-semantics footnote is free.

## 6. Risk

- **Design-creep risk (the standing one for reference studies):** Dittofeed is a segmentation *platform*; mining it must not pull Phase 4 toward building an event-analytics segment engine. The flagged list is deliberately closed: segment references, Wait For, performed/random-bucket vocabulary, pause semantics. Segments themselves remain core's object, extended in core if the spec-time check finds gaps.
- **Licence risk if anyone later proposes running it tenant-facing:** multi-tenancy/white-label are closed-source licensed code — that conversation is a purchase negotiation with the vendor, not an open-source adoption. Recorded here so the boundary is never re-discovered the hard way.
- **Maintenance signal (below)** counsels against any dependency even for internal use.
- No risk attaches to reference-only use.

## 7. Maintenance health (live-checked 2026-11-28)

3,092 stars / 440 forks / 1,761 commits; created 2022-10-01. **Cadence has slowed markedly: the last commit on `main` is 2026-10-12** — roughly seven weeks of silence at study date, and the five most recent commits reach back to March 2026, i.e. a thin year. The README roadmap still shows Q3 2025 items (LLM integration, Stripe, git-based resources) unchecked. The repo page reports 715 "releases" — automated version tags, not curated releases; they should not be read as activity. Small company-backed project (Idea Market Inc.) whose commercial energy visibly sits in the closed-source tier and cloud. Verdict on health: *not dead, but no longer sprinting — another reason it is a reference, not a dependency.*

## 8. Verdict — **REFERENCE-ONLY** (as software for Sendqon: NO-GO tenant-facing by licence construction; internal use unnecessary)

Dittofeed's licence split is the cleanest possible illustration of this corner's recurring lesson: the MIT core is real, and everything a SaaS actually needs from it — multi-tenancy, white-label — is the paid closed source. So it was never a candidate to run for tenants, and for internal use it solves problems Sendqon itself already solves. Its durable value to us is its **model discipline**: one composable segment object reused as entry gate, branch condition and audience; a Wait For node that waits on the world instead of the clock; and the broadcast/journey split we already share. Those three are flagged above as Phase 4 spec candidates — flagged, not adopted; the design's owner decides before the schema freezes.

*Re-open triggers: none for the software. The flagged candidates live or die inside Phase 4's spec, on the owner's word.*
