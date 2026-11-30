# Study — Typebot (baptisteArno/typebot.io) as a UX reference for Sendqon's flow/chatbot builder

**Date:** 2026-11-28 · **Studied for:** one question — what does Typebot's builder UX teach Sendqon's flow/chatbot surfaces (core **Flows** + our **ai_flow_builder** plugin already exist)? Block model, variable handling, and how a web-authored form renders on WhatsApp. The licence question (§1) is answered first and precisely, because it fences everything else.
**Sources:** GitHub repo + API (checked live 2026-11-28), repo `LICENSE` verbatim (full text read), repo README, official docs (docs.typebot.io / docs.typebot.com — WhatsApp deployment + limitations, Webhook block, external-messaging-apps guide, self-hosting configuration). READ-ONLY study — nothing was installed or deployed.

## What it is

A **drag-and-drop conversational form/chatbot builder** ("Fair Source", in its own words): visually author a bot from **34+ blocks**, embed it on web/mobile (container, popup, chat bubble, custom domain), run it on **WhatsApp**, and collect results with analytics (drop-off/completion) and CSV export. Blocks fall in four families:

- **Bubbles** (display): text, image/GIF, video, audio, embed.
- **Inputs** (collect): text, email, phone, buttons, picture choice, date, payment (Stripe), file, rating, etc.
- **Logic**: condition branching, **Set variable**, redirect, JavaScript scripting, A/B test.
- **Integrations**: HTTP request / Webhook (a webhook block can *pause the conversation* until an external URL calls back), OpenAI, Google Sheets, analytics pixels, Zapier/Make, Chatwoot.

**Variables are the connective tissue**: every input writes a named variable; a Set-variable block computes/assigns (including **system values** — on WhatsApp, the contact's name and phone number are auto-assignable); variables interpolate into any later bubble, condition, or integration call. One authored bot is then **rendered per channel** — web embed, WhatsApp, or driven headlessly through a **Chat API** (`startChat` / `continueChat` with a persisted `sessionId`), which is how Typebot bots are driven from messaging apps with no native integration (their docs walk through Telegram/LINE/KakaoTalk exactly this way).

## 1. Licence — FSL-1.1, read in full, applied precisely

The repo `LICENSE` is the **Functional Source License, Version 1.1, Apache 2.0 Future License (FSL-1.1-Apache-2.0)** — verified verbatim, 2026-11-28. (GitHub's detector reports NOASSERTION; the README's badge still says "AGPLv3" — a stale badge. Corner discipline exists for exactly this: **the LICENSE file governs**, and it is FSL, not AGPL and not OSI open source.) The operative terms:

- **Permitted Purpose** = *any purpose other than a Competing Use*, and the licence names as specifically permitted: **"using the Software for your internal use and access"**, non-commercial education/research, and professional services provided *to a licensee* using the Software lawfully.
- **Competing Use** = *making the Software available to others in a commercial product or service* that (1) substitutes for the Software, (2) substitutes for any other product or service the licensor offers using the Software that exists at the release date (i.e. **Typebot Cloud**), or (3) **offers the same or substantially similar functionality as the Software**.
- **Grant of Future License:** on the **second anniversary** of each version's release, that version becomes available under **Apache-2.0**, irrevocably.
- No trademark rights beyond identifying origin.

**Applied to Sendqon, case by case:**

| Use | Verdict under FSL-1.1 | Why |
|---|---|---|
| **Tenant-facing builder or bot runtime in Sendqon** (tenants author bots in our panel, or their customers converse with Typebot-powered flows) | **PROHIBITED — Competing Use** | Sendqon would be making the Software available to others (tenants) inside a commercial service offering the same/substantially similar functionality (a conversational builder + runtime). This is the textbook case clause (3) is written against — and clause (2) too, since it substitutes for Typebot Cloud. The brief's "≈NO-GO by construction" is confirmed, not softened |
| **Embedding Typebot invisibly** (our UI on top, Typebot engine underneath, tenants never see the name) | **PROHIBITED** | The test is availability + functionality, not branding; hiding the name changes nothing |
| **Serving our tenants' end-users** (the tenant never touches Typebot; only their customers chat) | **PROHIBITED on any safe reading** | The customers are "others", the service is commercial, and the functionality delivered is the Software's. Do not build on the aggressive reading |
| **Rektrs internal use** — our own staff build bots for Rektrs' own business (e.g. a lead-qualification bot on rektrs.com or on Rektrs' own WhatsApp number) | **PERMITTED** | Squarely "internal use and access". The public talks to *our bot*, not to a builder we are selling; operating our own business with the tool is the Permitted Purpose FSL is designed to allow |
| **Design reference** (this study; reading docs/source to learn UX patterns) | **PERMITTED** | Ideas and patterns are not the Software; nothing is copied or run for others |
| **Pinning a ≥2-year-old release** (Apache-2.0 by the future grant) and embedding *that* | **Legally open, practically poor** | The conversion is real and irrevocable per version — but it means shipping a two-year-old builder (features, security fixes, WhatsApp API drift all two years stale) as a tenant surface. Recorded for completeness; not recommended |

One more boundary worth stating: the professional-services clause covers services provided *to a licensee who is themselves using the Software lawfully* — it is not a route to operate Typebot *for* tenants as our service.

## 2. What it adds that we don't have — the UX lessons, honestly graded

Our baseline: core Flows (conversational flows inside channels) + ai_flow_builder (NL → generated flow, battery-proven). Typebot is a *form-first* builder where ours is *conversation-first*; the transferable lessons are about authoring ergonomics and channel rendering, not features:

| Typebot UX idea | Do we have it? | Worth borrowing (as design)? |
|---|---|---|
| **Block taxonomy as the authoring language** — four families (show / ask / logic / integrate) with 34+ small, single-purpose blocks; a flow is readable as a stack of blocks, not a graph of nodes | Partially — core Flows has its own step model; ai_flow_builder generates into it | **Yes, as vocabulary.** The four-family split is a clean mental model for any future flow-builder UI work and for how ai_flow_builder *explains* a generated flow to a non-technical tenant ("this block asks, this block decides") |
| **Variables as first-class, named, and inspectable** — every input names its variable up front; Set-variable is an explicit block; system values (contact name/phone) are offered in the same picker | Partially — flow engines always have variables; the lesson is the *surfacing* (name-at-authoring-time, picker of existing variables instead of free-typing `{{…}}`) | **Yes.** Cheapest possible insurance against the classic flow-authoring failure (typo'd variable names failing silently) |
| **One bot, per-channel rendering — with the degradation rules written down** | **No, and this is the study's real payload** | **Yes — see the WhatsApp column below** |
| **Results/analytics as a builder surface** (per-block drop-off, completion) | Not for flows in this shape | Watchlist-grade — a Phase-4/flows analytics question, not a builder-UX one |
| **Webhook block that pauses the conversation** until an external callback resumes it | Different shape — our automations design has a human-approval step and Wait For (Dittofeed study) | Convergent validation of the same pattern from a third product; no new action |

### The WhatsApp rendering column (from Typebot's own docs, verbatim substance)

Typebot runs on WhatsApp via the **official Cloud API with a bring-your-own Meta application** (Typebot provides no numbers). Its documented conversion + limitation rules are the most concrete public account we have of what "the same form, on WhatsApp" actually costs:

- **Choice inputs → interactive messages**: single choice becomes **buttons, max 3 per message** — overflow is paged with "…" messages; multiple choice degrades to a **numbered text list**; picture choice becomes image + button; cards become image header + buttons.
- **Button text truncates at 20 characters.** GIF/SVG unsupported; video mp4 only.
- **Incompatible blocks are skipped silently** on WhatsApp — the web bot and the WhatsApp bot are *not* the same bot unless the author designs for the intersection.
- **Session model**: inactivity timeout **0–48 h (default 4 h)**; a **start condition** can gate whether the bot triggers at all; contact name/number land in variables automatically.
- Media uploads to WhatsApp are cached by media ID to avoid re-upload (an operational detail our own bridge already knows well).

For Sendqon the lesson cuts *for* our architecture: our Flows already live natively inside each channel (WhatsApp flows are WhatsApp-shaped from birth), so we do not pay Typebot's web→WhatsApp degradation tax. What we should steal is the **discipline**: if a flow is ever authored once for multiple channels, the per-channel capability matrix and the overflow patterns (3-button paging, numbered-list fallback, 20-char discipline) must be designed in, not discovered. Typebot's docs are the reference table for that matrix on WhatsApp.

## 3. Stack fit

As software: a Next.js/TypeScript monorepo (builder + viewer), Postgres, optional Redis, S3-compatible storage — self-hostable in Docker, but it would be a third builder stack beside core Flows and our plugins, bought at the price of §1's prohibition for the only use that would justify it. As a reference: perfect fit, zero footprint.

## 4. Integration route

**Reference-only.** No embed, no companion, no API link in any tenant-facing surface. Internal Rektrs use (our own bots on our own properties) is licence-permitted if the owner ever wants it — it is recorded here as *allowed*, not recommended: our own WhatsApp agent (ai_agents + KB) already covers Rektrs' own conversational needs on our own stack.

## 5. Effort

- This study: the whole cost.
- The borrowable items (block-family vocabulary, variable surfacing, the WhatsApp capability-matrix discipline) are **design inputs to future flow-builder work** — no lanes of their own.

## 6. Risk

- **Licence risk is the whole story, and it is asymmetric:** FSL violations are not a grey area a small SaaS can negotiate after the fact — a tenant-facing conversational builder is the licensor's own product category, offered by the licensor as a cloud service. Any future proposal that smells like "Typebot under our panel" should be stopped by this file.
- **Stale-signal risk (minor, worth the line):** the repo's own README badge still advertises AGPLv3 while the LICENSE is FSL-1.1 — anyone evaluating from badges alone would misjudge this project in *either* direction. Verify from LICENSE, always (the corner's standing rule, reconfirmed).
- No technical/operational risk attaches to reference-only use.

## 7. Maintenance health (live-checked 2026-11-28)

**10,656 stars, 3,250 forks, 21 open issues**, created 2021-11-19; last push 2026-11-07; commits through Oct–Nov 2026 (an AI-block update landed the day of the last push); release line at **v3.19.x** (v3.19.1 prepared 2026-10). Active and shipping. Concentration note: it is visibly a founder-centred project (Baptiste Arno; the README's cloud pitch is written in the first person and cloud revenue is the stated maintenance funding) — healthy today, single-point-of-failure shaped, which matters only if you depend on it (we will not).

## 8. Verdict — **REFERENCE-ONLY** (tenant-facing use: **NO-GO by licence construction**; internal Rektrs use: permitted, not needed)

Typebot is the best-regarded open conversational builder in its class, and under AGPL it would have been an embedding conversation. Under **FSL-1.1** it is not: a tenant-facing builder/bot runtime in Sendqon is a Competing Use in the licence's own words, full stop — and the two-year Apache conversion only offers a permanently two-year-stale escape hatch. What remains is genuinely valuable and entirely free: a block taxonomy and variable discipline to design our flow surfaces against, and the best documented WhatsApp degradation matrix in the wild — which, read carefully, validates our channel-native Flows over the author-once-render-anywhere model for a messaging-first platform.

*Re-open triggers: Typebot relicensing future versions under an OSI licence (watch the LICENSE file, not the badge); or the owner wanting a Rektrs-internal bot that ai_agents does not cover (permitted use, small lane). Nothing else reopens this file.*
