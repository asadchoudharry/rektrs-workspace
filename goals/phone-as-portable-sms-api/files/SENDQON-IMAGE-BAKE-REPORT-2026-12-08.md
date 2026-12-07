# Sendqon — Own-Plugins Image Bake + Production Swap (2026-12-08)

## Why
Since the 2026-11-19 rebuild, every own-plugin install/update had to be hand-copied into the
bare-image `sendqon-queue` + `sendqon-scheduler` containers (only storage is shared), with a
www-data probe to prove the copies landed. That copy step was the standing workaround for the
queue/scheduler containers running the bare vendor image. This lane retires it: own plugins are
baked into the image itself.

## Build (build lane, 2026-12-08)
- Image: **`sendqon:5.0.4-20261208-ownplugins`** (id `d04a2a242064`), built from the context
  preserved at `~/sendqon-image-build/` on offbox-1.
- Tree parity vs the production web container: **1,976 files, 0 diffs**.
- Scratch verification: a scratch queue ran `BridgeSweepJob` + `AutomationTickJob` with **no
  manual copy step**; plugin probe **53 plugins, 0 LOAD-FAIL**.
- The bake also exposed LIVE drift in production (probe-measured at swap time, below): the
  running queue/scheduler image was stale vs web by ~35 files.

## Pre-swap state (measured, www-data probes, 2026-12-07 ~20:13 UTC)
| Check | Web (`sendqon`) | Queue (`sendqon-queue`) |
|---|---|---|
| Image | `sendqon:5.0.4-20261119` | `sendqon:5.0.4-20261119` |
| Plugins discovered | 53 | **52** |
| Plugins broken | 0 | **1 — `phone_bridge: missing`** |
| `McpCimd` | LOAD-OK | **LOAD-FAIL** |

Drift list the swap fixed (queue/scheduler context): the entire `phone_bridge` plugin tree
missing; PR-009/PR-010 core files (`McpCimd` + OAuth controller) absent, so the ChatGPT CIMD
token path could not even load in the queue context; ~35 files total stale vs web.

DB baselines: `failed_jobs` = **2,886** · bridge whitelist = 2 rows (id 1 enabled, **id 2
kill-switched OFF**) · gateway device 2 online · AI agents = 1 (Rektrs Assistant), KB = 1 ·
Postqon OAuth client row fingerprints (three formulas, for change detection):
raw-attrs md5 `d42b23d713efaa0e77164cf1d88aff4e`, sorted-attrs md5
`b124b1f183faba19177a1ba617ce2bdf`, Passport `toJson` md5 `a1661ff68b5f1dd56cc147fd119d988e`,
`updated_at` 2026-11-20 16:33:55 · site 200 · `POST /mcp` unauthenticated → 401 (GET is 405
by design, identical pre/post).

## Backup + rollback readiness
- Fresh backup before any change: `backup.sh` run 2026-12-07T20:12:47 UTC —
  **status=OK, push=OK** (DB 11,983,936 B · config 54,133,772 B · storage 128,381,371 B,
  replica on micro-2).
- Rollback image `sendqon:5.0.4-20261119` confirmed present (plus `sendqon:pre-rebuild-20261119`).
- Panel `.env` backed up to `.env.bak-20261208-imageswap` before the tag change.

## Swap (2026-12-07 ~20:14–20:16 UTC)
The four Laravel services resolve their image from `VERSION` in
`/var/serverkit/apps/sendqon/.env` (compose default in `docker-compose.yml`); `VERSION` was set
to `5.0.4-20261208-ownplugins` and the containers recreated with `--no-deps` in the mandated
order: **scheduler → queue → reverb → web (app) LAST**. Storage volume, DB and env otherwise
untouched. `sendqon-db` and all companion containers (whatsapp, telegram, email, pbx, jasmin,
smpp) were not touched; no companion `work/` directory was touched.

## Post-swap step (named): AI Flow Builder fix preservation
A parallel lane deployed a real-Gemini fix to the `ai_flow_builder` plugin **after** the image
was baked, so the baked image carried the old files. Handled explicitly, not silently reverted:
1. Before the web container was recreated, the two FIXED files were extracted from the live web
   container to `/home/ubuntu/aifb-fixed-20261208/` on offbox-1 and md5-verified:
   `FlowPrompt.php` = `762bc119d9203432bf7c20ff49e92ff8…`,
   `CanvasFactory.php` = `fd3de240b7f0eac2727cac6ce41ff9fc…`
   (the lane's own backup at `/home/ubuntu/aifb-backup-20261208/` holds the OLD files and was
   NOT used).
2. Post-swap, all four new containers carried the old md5s (`a0b444c4…` / `f9aaaa08…`); the
   fixed files were copied into **web + queue + scheduler + reverb** (root:root 0644,
   `php -l` clean in each). OPcache runs with `validate_timestamps=On` (revalidate 2 s), so no
   restart was needed for the copies to take effect.
3. The bake source tree `~/sendqon-image-build/` was verified to carry **both** fixed files at
   the fixed md5s, so the next bake from that tree keeps the fix.

**Final production state carries BOTH the new image AND the AI Flow Builder fix** — md5
evidence for both files in web + queue (+ scheduler + reverb) recorded in the acceptance table
below.

## Post-swap acceptance (all PASS)
| Check | Result |
|---|---|
| Images | All 4 Laravel containers on `sendqon:5.0.4-20261208-ownplugins`, Up |
| www-data probe — web | 53 discovered, **0 broken**, `phone_bridge` present, McpCimd LOAD-OK |
| www-data probe — queue | 53 discovered (was 52), **0 broken** (was 1), `phone_bridge` present, **McpCimd LOAD-OK (was LOAD-FAIL)** |
| AIFB files — web | FlowPrompt `762bc119…` · CanvasFactory `fd3de240…` |
| AIFB files — queue | FlowPrompt `762bc119…` · CanvasFactory `fd3de240…` |
| AIFB files — scheduler / reverb | FlowPrompt `762bc119…` · CanvasFactory `fd3de240…` |
| Queue self-chains | `BridgeSweepJob` DONE ×2, `AutomationTickJob` DONE ×3 since queue start; 3 chain jobs pending in `jobs` (next links queued) |
| Scheduler | Schedule running (ussd/telegram tasks DONE) |
| Reverb | Up, listening on 8080 |
| `failed_jobs` | **2,886** — identical at +0 min and +4 min (not climbing) |
| Site | https://sendqon.rektrs.com → **200** |
| MCP boundary | `POST /mcp` unauthenticated → **401** |
| Postqon OAuth client row | All three md5 fingerprints + `updated_at` **identical pre/post** — unchanged |
| Rektrs Assistant + KB | AI agents = 1, KB = 1 — untouched |
| Bridge whitelist | Still 2 rows; **row 2 remains kill-switched OFF** (`is_enabled=0`) |
| Gateway device 2 | Online; heartbeat advancing (last_seen 20:16:04 → 20:18:21 UTC during the watch) |

No rollback was needed. Probe scripts were removed from all containers afterwards.

## Standing rule (new, from this lane)
**The hand-copy step is RETIRED.** Future plugin installs/updates go live by re-baking a fresh
image tag from `~/sendqon-image-build/` on offbox-1 and recreating the four Laravel containers
(scheduler → queue → reverb → web) — never by copying plugin trees into running
queue/scheduler containers. The bake source tree must be kept in step with production file
fixes (as was verified for the AI Flow Builder fix above) so a bake never silently reverts a
live fix.
