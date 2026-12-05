# OPERQON — SPRINT BOARD

The execution queue. Extracted from PRD §9 on 2026-12-05 (PRD v1.1 restructure, owner audit) and extended with the audit's P0 engineering items. The live, append-only build log remains `hidden_files/loop/LOOP-STATE.md`; this board is the ordered queue view. One lane = one item, end-to-end (code + tests + push + gate + merge + deploy + acceptance) before the next item starts.

---

## P0-A — Acceptance priority (owner order 2026-12-05 ~18:02 PKT — in flight, top of the queue)

Diagnosis: the fleet delivered code + CI evidence; the loop-owned backend-first acceptance had not run. Acceptance now runs surface by surface, in this order, AS the real user through the real path:

1. **T7 admin live paths** (PR #223 merged) → 2. **T10 list export** → 3. **T8 POS devices** (incl. loop-owned A10 POS entitlement mapping) → 4. **W-G1 Sales writes** (PR #225 merged) → 5. **W-G7 EV showroom** (PRs #226/#228 merged; REST `filters=` proof on demo2 required) → 6. **T2 POS sale completion**
- In parallel: finish the OC86I gate → oc86 derive/build → staged rollout (stage → demo2 → all tenants; rollback = oc85, named first) → re-prove acceptance live after deploy.
- Every cycle reports: surfaces PASS, **Wiring: X/61 (Y%)**, exact reason + fix for any FAIL/blocked surface.
- Current counted position: **Wiring: 1/61 (2%)** by the supervisor convention; the reconciliation (T10 + FR-002 landed/accepted) is settled in the first acceptance-cycle report.

## P0-B — Production hardening (owner audit 2026-12-05 ~18:33 PKT)

| # | Item | Spec / target | Notes |
|---|---|---|---|
| B1 | **S5 entitlement ENFORCE mode** | Decision TAKEN 2026-12-05: strict Enforce before public SaaS launch — unsubscribed modules unreachable via direct API/URL, not just hidden in UI. Staged rollout (stage → demo2 → all tenants) with observe-mode logging kept for audit during transition. | Resolves charter criterion 4 (decision); application = this item. |
| B2 | **Zero-downtime tenant migrations** | Rolling per-site `bench migrate` strategy rated for 50+ tenants: per-site backup snapshot before migrate → migrate sites in small batches with a concurrency limit → per-site lock measured in seconds, no fleet-wide 502 window → failed site rolls back alone, fleet continues → low-traffic window scheduling. | Required before the tenant count makes today's all-at-once migrate unsafe. |
| B3 | **Tenant slug & DNS hardening** | Provisioning enforces slug = lowercase company name auto-truncated to **max 24 characters** (+ numeric suffix on collision); Nginx `server_names_hash_bucket_size 128` applied + verified. Existing long-name tenants (rektrs-private-limited, rams-al-kayan-trading-company) remediated under this item. | PRD rule: §5.1 P-5A / §4 A-6. Kills the known NXDOMAIN class. |
| B4 | **Docker image slimming** | Multi-stage build; strip `.git`, test suites, caches, unused locales from the tenant image. **Target: 17.4 GB → under 5 GB**, verified by image inspect at build; the number is reported in the deploy report. | Also relieves VPS disk pressure + deploy time. |
| B5 | **Zero-failure test baseline** | Triage all 24 pre-existing suite failures: fix, or formally deprecate with a written rationale per failure. **Gate baseline becomes 0 failures.** On completion, `--skip-harness` builds (D-OC86-BUILD-ROUTE) are eliminated — the harness-refresh lane (21 FAILs + auth:401 crash + 381 unexecuted checks, `sales-validate` first) folds into this item. | Until B5 lands, the living-baseline rule (lane adds 0) stays in force. |
| B6 | **Infrastructure decoupling plan** | Draft the migration plan moving MariaDB, Redis and Keycloak off the single VPS (srv2107420) onto dedicated/managed nodes: phased steps, per-service cutover + rollback, trigger thresholds (tenant count / sustained load), cost view. Plan first; execution gated on the triggers. | PRD §4 A-8 carries the requirement summary. |
| B7 | **POS offline resilience** | Local cart caching + offline invoice queue (IndexedDB / Service Worker) with automatic background sync on reconnect; conflict rule = server wins on stock/price, queued invoices keep their local sequence + offline flag. | PRD §6.2 T-10. Launch requirement for counter environments. |

## P1 — Wiring programme (61 surfaces) + platform-100%

- **Wiring order after P0-A:** T9 (after its loop-owned `operqon_rag` backend) → W-G remainder → T3 L2 renderer (#1 priority alongside wiring) → console/portal fleet features (PRD P-11 list) → the rest. Batched image builds (D-WIRE-1); loop-owned pieces built first in each lane (D-WIRE-3); X/61 reported per landing.
- **Platform-100% queue (owner orders 2026-12-04):** (1) OS-91 MFA-policy gate — decide + implement → (2) registry `bench_ready` flips + executor allowlist → (3) bench→repo app_pack reconciliation remainder → (4) console/portal polish + UI orders executed on ODS (Azure/Oracle clarity, tenant full detail name+phone+email, pricing single-app-vs-bundle clarity with dropdown promo/discounts, admin campaign control, every Coming Soon wired live, finishing-touch alignment) → (5) catalogue pricing application to the 22 registry products (PRD §5.2 formula).
- **ODS rollout track:** foundation lane (tokens + core components) → shell lane → high-traffic surfaces (Dashboard → Sales → POS → Stock → Finance) → long tail via L2 renderer → console/portal pass. Every surface landing from 2026-12-05 lands on ODS components (design gate in acceptance).

## Production-ready criteria (charter) — status

| # | Criterion | Status |
|---|---|---|
| 1 | Phase-2 module lanes complete + live, parity gaps addressed or registered N/A | Selling/Buying/Stock/Finance ✅ · HRM/CRM/Projects/POS-Assets/System — in the wiring programme |
| 2 | Bench→repo app_pack reconciliation complete | Partial — remainder in P1 platform queue |
| 3 | Console/portal polish lane complete | P1 (expanded by the 2026-12-04 UI orders + ODS pass) |
| 4 | S5 entitlement decision taken + applied | ✅ Decision taken 2026-12-05: **ENFORCE** · application = P0-B1 |
| 5 | AGPL decision taken + applied | ✅ Done 2026-11-26 |
| 6 | PayFast live OR consciously deferred | ✅ Deferred with rationale, 2026-12-03 |
| 7 | Final readiness sweep + written report | Outstanding — closes the loop after P0/P1 |

## Owner-only items (reported once, non-blocking)

- Batched visual sitting in his own browser (oc81/oc83/oc85 + FR-002 builder UI + portal checks).
- ChatGPT chat access re-grant for T4 and T13 (owner-side only).
- Easypaisa merchant verification (merchant-live gate).
- **Held by owner order (not owed):** operqon.com registration — ".com domain abhi rehny do" (2026-12-03). Operqon stays the live brand until SaaS launch prep; default fallback operzia.com.

## Roadmap sequence

1. **P0-A acceptance + oc86 live** → 2. **P0-B hardening** (B5/B4 unlock build speed; B1 gates public launch; B3 quick win) → 3. **Wiring to 61/61 + platform 100%** → 4. **Final readiness sweep + report** → 5. **Public SaaS launch prep** (S5 enforce live, campaign control proven on a real campaign, rename decision point) → 6. Operqon platform services reused by sister products (Restaurant SaaS, School ERP).
