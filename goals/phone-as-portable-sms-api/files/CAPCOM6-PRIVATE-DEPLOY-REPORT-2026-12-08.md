# capcom6 SMSGate — Private-Mode Server Deployment Report

**Date:** 2026-12-08 (01:31–01:36 PKT) · **Host:** offbox-1 (129.146.96.133, Oracle Phoenix, ARM64)
**Basis:** `SMS-GATEWAY-CAPCOM6-EVALUATION-2026-11-28.md` — verdict GO (Private mode) for the phone-as-portable-SMS-API goal.
**Scope kept:** server half only. Sendqon is unchanged — its gateway app, device rows, containers and companion `work/` dirs were not touched (proof in §6). The Android app install + pairing on the owner's phone is the owner's physical step (§7 checklist). **No real SMS was sent.**

> ⚠️ Project identity: this is **sms-gate.app** / `capcom6/android-sms-gateway` + `android-sms-gateway/server` (Apache-2.0). The commercial service at sms-gateway.app is a different company and was not used.

## 1. What is running

| Component | Image (pinned by digest) | Container | Exposure |
|---|---|---|---|
| SMSGate server **v1.54.0** (released 2026-12-01) | `ghcr.io/android-sms-gateway/server@sha256:df118e4e3ee6c67bd1afd1f4131a546b390ece15993baf3501509df2f0167f78` | `smsgate-server` | `127.0.0.1:13000 → 3000` only |
| SMSGate worker (hashing/cleanup tasks) | same image, `/app/app worker` | `smsgate-worker` | no published port |
| MariaDB (12.3.4, from the `mariadb:lts` line) | `mariadb@sha256:627879448e584e4483ca080e2278c504e222324a745185b4e313a4e9a5ae3bba` | `smsgate-db` | no published port; own volume `smsgate-mariadb-data` |

- Deployment dir: `/var/serverkit/apps/smsgate/` (`docker-compose.yml`, `config/config.yml`, `.env`) — isolated Compose project `smsgate`, `restart: unless-stopped`.
- All three containers healthy; DB migrations ran clean to the latest schema on first boot; worker task scheduler running (hashing/cleanup/token tasks logged).

## 2. Private-mode configuration (per the evaluation)

- `GATEWAY__MODE=private` — device registration is protected by a generated **private token** (the app's Sign Up flow requires it; existing-account Sign In does not).
- **No vendor-cloud dependence:** in private mode the server's only designed external call is the optional FCM wake-up relay through the vendor upstream (which carries only the device's FCM token — never message content). For this deployment `GATEWAY__UPSTREAM_URL` is deliberately set to a local blackhole (`http://127.0.0.1:9/upstream/v1`), so the server makes **zero** calls to the vendor cloud. Devices will be reached over the app's **SSE** connection to this server instead (the evaluation's no-push option). To re-enable the vendor wake-up relay later, restore `https://api.sms-gate.app/upstream/v1` in `.env` and recreate the backend/worker — a one-line change.
- JWT auth enabled (generated signing secret; issuer `smsgate.rektrs.com`); OpenAPI/Swagger **disabled**; trusted-proxy set to `127.0.0.1` (the Caddy hop).
- One API account was bootstrapped directly in the DB (bcrypt hash, the product's own scheme): username **`rektrs`**. This is the account the owner's phone will **Sign In** with (so the phone's device and API callers share one account) and the account API consumers use.

## 3. Credentials — location only

All generated secrets live in **`/var/serverkit/apps/smsgate/.env`** on offbox-1 — owner `root:root`, mode **600**. It holds (names only): `DB_PASSWORD`, `DB_ROOT_PASSWORD`, `PRIVATE_TOKEN`, `JWT_SECRET`, `API_USERNAME` / `API_PASSWORD` (the `rektrs` account), `CADDY_BASIC_USER` / `CADDY_BASIC_PASSWORD` (the localhost Caddy gate), `UPSTREAM_URL`. No value is printed in this report or was printed in any tool output during the deploy.

## 4. Exposure — exactly what is (and is not) reachable

- **Public internet: nothing.** The backend port and the Caddy gate both bind `127.0.0.1` only (verified in `ss` output). No DNS name, no public Caddy vhost, no firewall opening was created for SMSGate.
- **Localhost admin path (Caddy, with authentication):** `http://127.0.0.1:18083` → HTTP Basic gate (credentials in the `.env` above) → reverse-proxy to the backend on `127.0.0.1:13000`. The API's own auth (Basic/JWT per account) still applies behind the gate — the gate is an outer layer, not a substitute. Added as a new block at the end of `/etc/caddy/Caddyfile`; the pre-change file is backed up at `/etc/caddy/Caddyfile.bak-2026-12-08-presmsgate`; `caddy validate` passed and the reload left the existing sites (panel, sendqon) serving normally.
- **Not exposed:** the app-facing port is never published on a public interface, per the evaluation's warning; MariaDB has no host port at all.
- **Deliberate future step (not done):** the phone can only pair once the server has a public HTTPS endpoint — the app requires HTTPS. That step is: DNS `smsgate.rektrs.com` → offbox-1 + a public Caddy vhost with a valid certificate proxying to `127.0.0.1:13000`. It is intentionally left for the pairing sitting, so the server sits dark until then.

## 5. Acceptance evidence (2026-12-08, all from localhost on offbox-1)

| # | Check | Result |
|---|---|---|
| 1 | `GET /health` and `GET /health/ready` | **200**, `{"status":"pass","version":"1.54.0", db ping pass}` |
| 2 | `POST /api/3rdparty/v1/messages` with **no auth** | **401** `{"message":"Unauthorized"}` |
| 3 | `GET /api/3rdparty/v1/devices` with **no auth** | **401** |
| 4 | Authenticated (Basic, account `rektrs`) `GET /api/3rdparty/v1/health` | **200**, status pass |
| 5 | Authenticated `GET /api/3rdparty/v1/devices` | **200**, `[]` (no devices paired — correct) |
| 6 | JWT: `POST /api/3rdparty/v1/auth/token` (Basic + scopes body) → Bearer reads | token pair issued (201); Bearer `GET devices` **200**, `GET health` **200** |
| 7 | `POST /api/3rdparty/v1/messages` to a **non-existent** `deviceId` (21-char bogus id, test recipient +1 999-999-9999) | **400** `failed to select device: record not found` — refused at queue time |
| 8 | Same POST **without** `deviceId` (account owns zero devices) | **400**, same honest refusal |
| 9 | Post-test DB state | `messages=0, devices=0, users=1` — nothing queued, nothing sent, nothing left behind that could fire later |
| 10 | Via Caddy gate: no auth → **401**; gate auth → `/health` **200**; gate auth but no API auth on `/api/3rdparty/v1/devices` → **401** (both layers enforce) | pass |
| 11 | Existing public site after Caddy reload: `https://sendqon.rektrs.com` | **200** (unaffected) |

Note on the API path: on a self-hosted server the third-party API lives under **`/api/3rdparty/v1/…`** (the vendor cloud strips the `/api` prefix; a private server does not). The task brief's `POST /3rdparty/v1/messages` shape is the same endpoint — on this deployment it is `POST /api/3rdparty/v1/messages`.

## 6. Sendqon untouched — proof

`smsgate-*` is a separate Compose project; no `sendqon-*` container was restarted or modified. Start times after the deploy: `sendqon` 2026-12-07T20:23:01Z, `sendqon-queue` 20:22:49Z, `sendqon-scheduler` 20:22:48Z, `sendqon-reverb` 20:23:00Z — all **before** this lane's first action (~20:31Z); `sendqon-db` unchanged since 2026-11-16. No companion `work/` directory was read or written.

## 7. Owner's phone-side checklist (for the pairing sitting — nothing here is done yet)

**Pre-step (server side, Muse can do it on the owner's word):** add the public HTTPS endpoint — DNS `smsgate.rektrs.com` + Caddy vhost with a valid cert → `127.0.0.1:13000`. The app will not talk to a private server over plain HTTP or a bare IP.

1. **Install the official SMSGate app** (capcom6) — the **release** APK from the project's GitHub releases (app v1.79.5, 2026-12-03) — **never the "insecure" build**. It coexists with the Sendqon gateway app (different package); do not uninstall anything. On Android 15+, Play Protect may block the sideload — use the project's documented fallback and switch Play Protect back on afterwards.
2. In the app: **Settings → Cloud Server** → API URL `https://smsgate.rektrs.com/api/mobile/v1` (the `/api/mobile/v1` suffix is required).
3. **Home tab → enable "Cloud server" → Start Service.** In the registration dialog choose **Sign In** and enter the `rektrs` account credentials from `/var/serverkit/apps/smsgate/.env` (so the phone and the API share one account). (Alternative: Sign Up with the **Private Token** from the same file creates a fresh account instead — Sign In is the recommended route.)
4. **Grant permissions:** `SEND_SMS` (required), `READ_PHONE_STATE` (required to choose a SIM per message), `RECEIVE_SMS` (for inbound-message webhooks). On Android 15+ the SMS permission may need the manual route in the project's guide.
5. **Exempt SMSGate from battery optimisation** (the app offers this in Settings) so the service/SSE connection survives.
6. **Connection mode:** keep the app on its SSE-based connection (no vendor push) — the server's vendor upstream relay is disabled by design (§2).
7. **Carrier-tolerance settings (per the evaluation):** turn on the in-app per-period send limits and random delay between messages; this channel is for transactional traffic (OTP, alerts, notifications) — the project itself warns against batch sending. Per-message SIM choice uses `simNumber` (1 = Zong, 2 = Ufone on the owner's phone). The project also recommends disabling RCS in Google Messages.
8. **First live test (together):** one API send to the owner's other number, confirm `Pending → Sent → Delivered` via `GET /api/3rdparty/v1/messages/{id}`, then register the `sms:received` / `sms:delivered` / `sms:failed` webhooks for inbound routing.

## 8. Operations notes

- Restart/recreate: `cd /var/serverkit/apps/smsgate && sudo docker compose up -d` (config changes to `.env` need a recreate of backend+worker).
- Rollback/removal: `sudo docker compose down` in the same dir (add `-v` only if the DB volume `smsgate-mariadb-data` should also be deleted — it should not, without a decision).
- **Backup gap to note:** the `smsgate-mariadb-data` volume is not yet in any backup set (the Sendqon backup script covers Sendqon only). Until the phone pairs, the DB holds only the bootstrap account, so the exposure is minimal; add it to a backup route before real traffic.
- Upgrade path: pull the next server release tag from GHCR, update the digest pin in `docker-compose.yml`, recreate backend → worker; migrations run automatically at boot.
