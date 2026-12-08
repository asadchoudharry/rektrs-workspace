# listmonk Deploy Report — Rektrs' Own Marketing Tool (verdict (a))

**Date:** 2026-12-08 · **Lane:** listmonk deploy, study verdict (a) GO (`LISTMONK-STUDY-2026-11-28.md`)
**Scope:** Rektrs' OWN marketing instance only. The tenant-offering verdict (b) was **not** in scope and nothing tenant-facing was built.
**Result:** ✅ Deployed, unmodified, pinned, and acceptance-proven on offbox-1 — healthy on its local port. Public HTTPS + sending await two owner-side steps (DNS + Resend), named exactly below. **No real mail was sent.**

---

## What runs where

| Piece | Value |
|---|---|
| Host | offbox-1 (129.146.96.133), isolated Docker stack — no `sendqon-*` container touched (all 30 verified still running) |
| Stack dir | `/var/serverkit/apps/listmonk/` (`docker-compose.yml`, `config.toml`, `.env`) |
| App container | `listmonk` — `listmonk/listmonk` pinned **by digest** (below), bound to **127.0.0.1:9000** only |
| DB container | `listmonk-db` — `postgres:17-alpine`, own Postgres, named volume `listmonk_listmonk-db-data` |
| Media volume | `listmonk_listmonk-uploads` → `/listmonk/uploads` |
| Restart policy | `unless-stopped` on both services |
| Binary self-report | `v6.2.0 (ef0a7587 2026-06-26T10:21:29Z, linux/arm64)` |

## Pin + unmodified proof (AGPL posture: run the release as-is, §(a1) of the study)

- Image pulled **by digest**, not by tag: `listmonk/listmonk@sha256:f535d59e14991337a9f2d570273685378ae86b0d7698c3e00da444e3bc205286`
- That digest was first read from Docker Hub's registry API as the official `v6.2.0` manifest-list digest; after the pull, `docker image inspect` shows the local image ID **identical** to it. The running binary is the official v6.2.0 release, bit-for-bit. No code, template or binary modification was made — all customisation so far is configuration and data, per the study's low-risk posture. v7 beta was **not** used.

## Admin account (master-admin rule)

- Super Admin user `asadchoudhary`, e-mail set to **asadchoudhary@rektrs.com**, display name "Asad Ahmad", role **Super Admin** (created by listmonk's own `--install` from on-box generated credentials).
- **Credentials:** generated on the box, never printed anywhere. They live only in the root-only file **`/var/serverkit/apps/listmonk/.env`** (`root:root`, mode `600`) — the same file feeds the stack (Postgres password + listmonk admin user/password). Retrieve them with `sudo cat` on that path when needed.

## Acceptance (all server-side, 2026-12-08 ~01:31–01:35 PKT)

1. **Admin login proven:** `POST /admin/login` with the generated credentials → 302 + session; the session then read `/api/users` and `/api/users/1` successfully. (Note: v6.2's API does **not** accept the login password as BasicAuth — dashboard session is the proof path; per-user API tokens can be minted in the UI later if automation needs one.)
2. **Test list created:** `Rektrs Test List (deploy acceptance)` — id 3, private, single opt-in, zero subscribers.
3. **Test campaign DRAFT created:** id 2, `Deploy acceptance draft — DO NOT SEND`, status `draft`, targeted at the test list. **Nothing was sent** — no SMTP server is configured (below), so sending is not even possible yet.
4. **Persistence/restart proof:** the app container was restarted and all of the above (admin e-mail, test list, draft campaign) survived.

### ⚠️ Incident found and fixed during acceptance — read before operating

listmonk's `--install --yes` **wipes and re-creates the database on every run** — it does not detect an existing install. The first restart test proved this the hard way: the acceptance artefacts were wiped and re-seeded (no production data existed; the artefacts were simply re-created). The stack's start command is now guarded: install runs **only if the marker file `/listmonk/uploads/.installed` is absent** (the marker lives on the persistent uploads volume); every later boot runs `--upgrade` (idempotent) and starts. The post-fix restart showed **0 install runs** and full data survival.

- Ops consequence: for a deliberate fresh install, delete the marker **and** the DB volume together.
- Upgrade path (when v7 is ever adopted deliberately): change the pinned digest, recreate; `--upgrade` runs at boot. Take a DB backup first, per the study.

## Sending setup — configured up to the credential/DNS boundary (owner steps)

Per the study: campaigns must go out from a **dedicated subdomain via an external SMTP** — Rektrs' existing transactional route is **Resend** (send.rektrs.com), so the target wiring is `news.rektrs.com` via Resend SMTP. Two facts stop the last mile from the box, and both are owner-side:

1. **No DNS tooling exists on offbox-1** (no Cloudflare token/CLI found), and `news.rektrs.com` has no record — so the subdomain cannot be wired from here.
2. **Raw Resend SMTP credentials do not exist yet for this** — Resend SMTP (`smtp.resend.com`, username `resend`, password = a Resend API key) needs an API key, and the sending domain must first be verified in Resend. No mailbox or key was invented or created.

**Exact owner steps to finish sending + public access:**
1. In **Resend**: add domain `news.rektrs.com`, and publish the DKIM/SPF records Resend shows for it at the DNS provider. Create (or reuse) a Resend **API key** for SMTP.
2. In **DNS**: add `news.rektrs.com  A  129.146.96.133`.
3. Then Muse (or the owner) finishes in minutes: append the ready Caddy block (staged at **`/etc/caddy/listmonk-news.caddy.ready`** on the box — the live Caddyfile was deliberately **not** modified and still validates clean), `systemctl reload caddy`, set listmonk **Settings → SMTP** to `smtp.resend.com` (port 587 STARTTLS or 465 SSL, username `resend`, password = the API key), set **Settings → root URL** to `https://news.rektrs.com`, and set the From identity to the `news.rektrs.com` domain.

**Deliverability caveat carried from the study:** Resend is **not** in listmonk's core bounce-webhook list — automated bounce hygiene via Resend into listmonk is not documented; SES is the lowest-surprise provider if that matters from day one. listmonk itself ships with only its stock placeholder SMTP entry (inert, vendor sample values) — no real server is configured.

## Footprint

| Resource | Value |
|---|---|
| listmonk container RAM | ~28 MiB (idle, of 11.65 GiB) |
| listmonk-db container RAM | ~46 MiB (idle) |
| Images | listmonk 52 MB · postgres:17-alpine 416 MB |
| Volumes | DB ~49 MB (fresh schema + seed) · uploads ~8 KB |
| Host disk | 56 GB free of 96 GB — no pressure |

## State left behind

- Stack running and healthy on `127.0.0.1:9000` (reachable over SSH tunnel until DNS lands).
- Seeded vendor defaults untouched (Default list id 1, Opt-in list id 2, sample "Test campaign" draft id 1) plus the acceptance artefacts above.
- Report author note: credential values were never printed in any tool output, log or this report — only the storage path is recorded.
