# OPERQON — CHANGELOG

Delivered + live work, with evidence. Extracted from PRD §8 on 2026-12-05 (PRD v1.1 restructure, owner audit) so the PRD stays evergreen. New deliveries are appended here as they land; the live build log remains `hidden_files/loop/LOOP-STATE.md`.

---

## Platform & provider side

| # | Task | Evidence |
|---|---|---|
| 1 | R2 provider platform: provider API, provisioning, billing, entitlements live | Tenants ACTIVE: Rektrs, demo2, Rams Al Kayan Trading Company (live 2026-11-11) |
| 2 | Operator console (Aureus) OS-78…OS-89 series: structure, auth, registry, executor | Console live at `control.operqon.cloud` |
| 3 | OS-91 console sign-in hardening (direct-to-Keycloak, refresh persistence) — checks H01–H10 PASS | 2026-12-03 (MFA-policy gate: SPRINT-BOARD platform queue) |
| 4 | Keycloak login host flip to `login.rektrs.com` on both realms + `rektrs` theme live | 2026-11-26; sessions invalidated platform-wide |
| 5 | Portal vhost lane: `portal.operqon.cloud` → 301 → apex; RESERVED-subdomain guard live (12 entries) | PR #215 merged (`d22c0822`), 2026-12-03 ~22:50 PKT; health 5/5 |
| 6 | AGPL-class decision taken + applied (in-app source offer per activated AGPL app) | Decision 2026-11-26 |
| 7 | PayFast merchant-live consciously DEFERRED to first paying tenant; sandbox = acceptance route | CEO decision 2026-12-03 |
| 8 | Pricing decisions: plan ladder approved 2026-11-06; catalogue per-app pricing decided 2026-12-03; **models reconciled into one billing engine 2026-12-05 (PRD v1.1 §5.2)** | `files/pricing-draft-for-assad.md` |
| 9 | Master-admin rule applied (asadchoudhary@rektrs.com = master admin in every app) | 2026-11-16 |
| 10 | Daily encrypted backups to Cloudflare R2 + image-archive-at-deploy policy | Standing since 2026-11; snapshots oc77–oc84 archived + verified |
| 11 | Surface→API wiring census (140 surfaces) + Frappe app knowledge base (49 apps) + WorkDo full map (recommendation: build in, don't buy) | `files/SURFACE-API-WIRING-CENSUS-2026-11-28.md`; `files/FRAPPE-APP-KNOWLEDGE-BASE-2026-11-28.md` |
| 12 | Operqon Design System (ODS) v1 adopted as the standing design standard + design gate added to acceptance | Owner directive 2026-12-05 ~18:30 PKT; `files/OPERQON-DESIGN-SYSTEM-2026-12-05.md` |
| 13 | PRD v1.1 production-hardening restructure: execution content extracted to CHANGELOG + SPRINT-BOARD; pricing reconciled; failure flows + observability/SLA NFRs added; 7 P0 engineering items queued | Owner audit 2026-12-05 ~18:33 PKT |

## Tenant ERP — module lanes

| # | Task | Evidence |
|---|---|---|
| 14 | E4 Selling lane — complete | Live (Phase-2 lane series) |
| 15 | E5 Buying lane — complete | Live |
| 16 | E6 Stock lane — complete | Live (incl. Stock Balance governing-check fix, 2026-11-27/28) |
| 17 | E7 Finance lanes 1–8 — complete (incl. lane 4 Chart of Accounts oc63, lane 5 Reports depth oc64) | PRs #163/#164/#165 + lane series, Nov 2026 |
| 18 | E7 lane 9 — Bank reconciliation — complete + LIVE | PR #218 merged (`8a193c96`) + PR #219 T10 restore; **oc83 LIVE 2026-12-04 15:41 PKT**, full acceptance chain PASS |

## Tenant waves & features (image train)

| # | Task | Live on | Evidence |
|---|---|---|---|
| 19 | W0 Payments wave | oc72 | — |
| 20 | W1 wave (incl. Insights/BI install wave) | oc73 | — |
| 21 | W1b About / AGPL source-offer surface | oc74 | PR #203 |
| 22 | FR-004 mobile navigation drawer | oc75 (re-proven on oc81 by NF-9 recon, 2026-12-04) | PR #204 (`cf86683a`); drawer.js served md5-verified |
| 23 | Layer-3 lane: Custom DocPerm report-flag rows (union-only) | oc78 | PRs #205–#208 merged (tip `b62633f`) |
| 24 | FR-003 guided tour: every close persists server-side, never repeats | oc79 | PRs #209/#210 merged (tip `573011ef`); backend acceptance PASS + owner fresh-browser visual PASS 2026-12-03 |
| 25 | W2 app wave: 7 apps baked into the tenant image (Telephony, Helpdesk, Lending, Education, Healthcare, Shipping, E-commerce Integrations) — pin-verified per app | oc80 | PR #211 merged (`e1eb6ba`); image sha `4656ff18`; health 5/5 |
| 26 | T1.7 tenant outgoing email + W-T7 list CSV exports + prettier format | oc81 LIVE 2026-12-04 ~04:20 PKT | PRs #213, #216, #217 merged (tip `4a6b4a21`) |
| 27 | T10 list-CSV export restored after the oc82 drop (systemic no-drop landing check adopted) | oc83 | PR #219; stage + demo2 acceptance 17/17 |
| 28 | **FR-002 / T12 Custom Report Builder — LIVE**: tenant users create reports, read/write their own, read shared reports | **oc85 LIVE 2026-12-05 ~11:25 PKT** | PR #220 (builder) + PR #221 (webcss fix) + PR #222 (ACL fix — `report_access` returns True, not None); live ACL test **8/8 PASS** (was 1 fail + 4 errors on oc84); served proof PASS; all 8 sites live |
| 29 | oc82 failure handled per doctrine: T10 drop caught at stage acceptance → rollback to oc81 verified → fixed forward in oc83 (restore first, diagnose second) | 2026-12-04 | Deploy + recovery logs on VPS |

## oc86 batch — merged + gated (acceptance + deploy in flight under the 2026-12-05 acceptance-priority order)

| # | Task | Evidence |
|---|---|---|
| 30 | T7 (W-T4) admin live paths — General Settings / Period Close / Access matrix | PR #223 merged (`loop/oc86-t7-admin-paths @13d433f6`); ADMIN-LIVE tests 19/19 PASS (GH Actions #47183593147) |
| 31 | FR-003 tour hotfix rider | PR #224 merged (`loop/oc86-fr003-tour @0ffc861b`) |
| 32 | W-G1 Sales governed writes (Quotation / Delivery Note draft fences) | PR #225 merged (`loop/oc86-wg1-sales-writes @d8a5debb`), 2026-12-05 14:54 PKT |
| 33 | W-G7 EV showroom cherry-pick (route + packager nested-module inclusion, D-WIRE-2) | PR #226 merged, 2026-12-05 15:40 PKT |
| 34 | Harness fix: missing `callBankrec` export (E7 lane 9) + `.mjs` packaging filter | PR #227 merged (`loop/oc86-harness-callbankrec`), 2026-12-05 16:20 PKT |
| 35 | EV-1 showroom mapped to the live Item source (Item group "EV Bikes", demo2 data: 115 items, 224 price rows) | PR #228 merged (`47a3f902`), 2026-12-05; REST `filters=` end-to-end proof is a staged-acceptance item before the showroom is claimed live |

*All oc86 gates (OC86R/W/G/H) verified GATE-DONE with failed sets byte-identical to the living baseline (24, md5 `d95f40e0…`, lane adds 0).*

## Fleet-built surfaces — code complete, tests passing, awaiting loop landing + acceptance

| Surface | Evidence |
|---|---|
| T2 (W-T1) POS sale completion | 8/8 Node tests PASS, GH Actions 47328192654 SUCCESS, evidence `81414c0c` — READY for loop |
| T8 (W-T5) POS Devices | 10th check-run 47457800471 SUCCESS, 4/4 PASS, evidence `0d70011a` — READY_FOR_BUILD_LOOP_REVIEW (A10 entitlement mapping loop-owned) |
| T10 Inventory Export (phase 2) | CI run 47475357356 SUCCESS, evidence `b12a2fda` — READY_FOR_BUILD_LOOP |
| T1 email follow-ons | Offline gate 50/50 PASS, evidence `869befa2` |
| T5 (W-T2) governed lifecycle patch bundle | 18/18 backend bundle verified offline; loop applies the patch bundle (not merged as source) |
| T6 SO→SI | 18/18 reported; workflow execution flag open for loop reconciliation |
| T9 RAG Settings | 10/10 PASS, GH Actions 47218564681, evidence `e680d54f` — blocked on loop-owned `operqon_rag` backend contract |
| W-G2…W-G6, W-G8, T11, T14 | Code pushed with executed test evidence per lane records (LANE-STATE.md); landing proceeds one feature at a time under the feature-lane discipline |
