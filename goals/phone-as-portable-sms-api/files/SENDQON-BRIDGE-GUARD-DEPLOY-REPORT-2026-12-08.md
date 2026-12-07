# Sendqon — Bridge Plugin v1.2.0 (Self-Loop Guard) Production Deploy (2026-12-08)

## What shipped
Bridge plugin **v1.1.1 → v1.2.0** in production: the self-loop guard built and
battery-proven in DEV (25/25) on 2026-12-08. It makes the 2026-12-03 loop incident
(38 turns / 40 SMS from enrolling the channel SIM's own number) impossible by
construction — panel enrolment/re-enable refusal plus an engine-level backstop
(`OwnIdentity`). Artifact: `bridge-1.2.0.zip`, md5
`108f86ad489cb0e7e030759551045444` (verified on the host before install).

Deploy route followed the post-bake standing rule: PluginManager install into the
web container, then a **re-bake** — no hand-copying into queue/scheduler.

## Backup + rollback point
- Fresh backup before any change: `backup.sh` run 2026-12-07T20:21 UTC —
  **status=OK, push=OK** (DB 11,990,749 B · config 54,133,779 B · storage
  128,382,021 B, replica on micro-2).
- Panel `.env` backed up to `.env.bak-20261208-bridge120` before the tag change.
- **Rollback** = set `VERSION=5.0.4-20261208-ownplugins` in
  `/var/serverkit/apps/sendqon/.env` and recreate scheduler → queue → reverb →
  web from the retained image `sendqon:5.0.4-20261208-ownplugins`, plus the
  pre-deploy backup above if data rollback were ever needed. No rollback was
  needed.

## Steps executed
1. **Pre-state probes** (www-data, web + queue) — identical to the image-bake
   report's post-swap state: 53 plugins / 0 broken, bridge 1.1.1 everywhere,
   `failed_jobs` 2,886, whitelist 2 rows (row 1 enabled, row 2 kill-switched
   OFF), Postqon fingerprints at baseline, device 2 online.
2. **PluginManager install** (`installFromZip`, as root) in the web container:
   `before_version=1.1.1 → installed slug=bridge version=1.2.0`, plugin stayed
   active. Installed tree verified **byte-identical to the shipped zip**
   (all 33 files, md5-for-md5) and mode-clean (files 0644 / dirs 0755).
3. **Re-bake**: live web trees diffed against the bake source
   `~/sendqon-image-build/` — zero drift anywhere except exactly the 6 bridge
   files of the v1.2.0 diff (5 modified + new `src/OwnIdentity.php`). Bridge
   tree synced into the bake source; new image built:
   **`sendqon:5.0.4-20261208-bridge120`** (id `acf4c37c0c27`).
4. **Recreate**: `VERSION=5.0.4-20261208-bridge120` in the panel `.env`;
   containers recreated with `--no-deps` in the mandated order
   **scheduler → queue → reverb → web**. DB, storage volume, companions and
   every `work/` directory untouched.

## Production acceptance (all PASS)
| Check | Result |
|---|---|
| Images | All 4 Laravel containers on `sendqon:5.0.4-20261208-bridge120`, Up |
| www-data probe — web | 53 plugins, **0 broken**, bridge DB/manifest/**runtime** version = **1.2.0** |
| www-data probe — queue | 53 plugins, **0 broken**, bridge runtime = **1.2.0** (from the baked image — no copy step) |
| **Guard proof — enrol own number** | Panel `whitelistStore` for the workspace's own SIM-2 number (+923328776333) **REFUSED**: *"This number is one of this workspace's own channel identities (gateway SIM (Ufone)) — the bridge cannot enrol its own line, because its replies would loop back as new messages. Enrol a different handset number."* — no row created |
| **Guard proof — enrol +923180735877** | Refused at the panel (duplicate check fires first: "already enrolled"); no new row; the number's guard is proven via the re-enable path below |
| **Guard proof — re-enable row 2** | Panel `whitelistToggle` on row 2 **REFUSED**: *"…own channel identities (gateway SIM (ZONG)) and cannot be enabled on the bridge — its replies would loop back as new messages."* — row 2 remains `is_enabled=0` |
| Positive control | A normal external test number enrolled successfully via the panel ("Number enrolled and active."), then removed via the panel delete path — no test rows left |
| Whitelist final state | Exactly 2 rows: row 1 +923474162393 **enabled, untouched** · row 2 +923180735877 **disabled** · open bridge sessions = 0 |
| Bridge sweep self-chain | Alive in the new queue: jobs 178483/178484 (avail 20:26:13 UTC) processed and re-linked as 178511/178512 (avail 20:31:14) — 5-minute cycle intact |
| `failed_jobs` | **2,886** — identical pre/post and across the sweep watch (not climbing) |
| Site | https://sendqon.rektrs.com → **200** |
| MCP boundary | `POST /mcp` unauthenticated → **401** |
| Postqon OAuth client row | raw md5 `d42b23d713efaa0e77164cf1d88aff4e`, sorted md5 `b124b1f183faba19177a1ba617ce2bdf`, `updated_at` 2026-11-20 16:33:55 — **identical pre/post** |
| Rektrs Assistant + KB | AI agents = 1, knowledge bases = 1 — untouched |
| Gateway device 2 | Online; heartbeat advancing during acceptance (last_seen 20:20:38 → 20:23:49 UTC) |

## Notes
- The guard proof was exercised through the panel's own controller methods
  (`whitelistStore` / `whitelistToggle` / `whitelistDelete`) invoked with the
  master-admin user, i.e. the exact code path the panel routes dispatch to.
  The positive-control enrolment + removal left the plugin's own audit entries
  (`enrolment` / `enrolment_removed`), as the panel would.
- Whitelist row 2's disabled state is now permanent-by-construction: even a
  deliberate panel re-enable is refused by the guard.
- Probe/install scripts were removed from the containers afterwards.
