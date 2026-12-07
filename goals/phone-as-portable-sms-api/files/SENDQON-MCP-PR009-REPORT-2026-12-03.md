# SENDQON MCP PR-009 REPORT — CIMD private_key_jwt (ChatGPT Connect Fix)

**Date:** 2026-12-03 (work window ~11:41–12:05 PKT / 06:41–07:05 UTC)
**Lane:** Automation + 2-Way MCP programme — fix lane for the owner's ChatGPT connection (ordered 2026-12-03).
**Verdict: COMPLETE + LIVE.** ChatGPT's authorize step now reaches our sign-in/consent surface instead of `invalid_client`; full client-assertion verification shipped (no weakened variant). DEV battery **46/46 PASS**; production acceptance all green. The owner can complete the connect in ChatGPT (sign-in + consent are his steps).

---

## 1. Root cause — exact code points (DEV reproduction, not assumed)

The live attempt's authorize request (`client_id=https://chatgpt.com/oauth/client.json`, scope `mcp:read mcp:write`) was reproduced in DEV at both service and HTTP level. The DEV HTTP response was byte-identical to production's: `{"error":"invalid_client","error_description":""}`.

ChatGPT's real metadata document declares `token_endpoint_auth_method: "private_key_jwt"`, `token_endpoint_auth_signing_alg: "RS256"`, `jwks_uri: https://chatgpt.com/oauth/jwks.json`, and `grant_types: ["authorization_code", "refresh_token", "urn:ietf:params:oauth:grant-type:jwt-bearer"]`. PR-008's `McpCimd::fetchDocument()` rejects it at **two** points:

1. **`McpCimd.php` (PR-008 line 128):** `($document['token_endpoint_auth_method'] ?? 'none') !== 'none'` → return null. ChatGPT declares `private_key_jwt` → rejected. (The brief's working hypothesis — confirmed as the primary point.)
2. **Grant-types subset check (same method):** `array_diff($grants, ['authorization_code', 'refresh_token']) !== []` → ChatGPT's extra `urn:ietf:params:oauth:grant-type:jwt-bearer` grant → rejected. This second point would have kept ChatGPT blocked even with only the first fixed.

Either failure makes `fetchDocument()` return null → `resolve()` null → `rewriteClientId()` false → `invalid_client`. ChatGPT locks its connector registration to CIMD for our server (our metadata advertises `client_id_metadata_document_supported: true`; DCR is disabled in its UI), so there was no client-side fallback — the fix had to be ours.

## 2. The fix — PR-009 (registered in `PATCH-REGISTER.md`)

- **`McpCimd::fetchDocument()`** — accepts `token_endpoint_auth_method` ∈ {`none`, `private_key_jwt`}. For `private_key_jwt`: `token_endpoint_auth_signing_alg` must be absent or `RS256`, and verifiable key material is mandatory — a new `resolveJwks()` accepts the document's inline `jwks` or fetches its `jwks_uri` under the same SSRF discipline as the document itself (https-only, https-only redirects, 6 s timeout, 64 KB cap, private/loopback/reserved hosts refused). Only usable RSA signing keys are kept. Grant types: every entry must be a string and `authorization_code` must be present; additional declared grant types are tolerated (the materialised client only ever receives the grants we support — recorded design decision, mirroring how real AS implementations treat CIMD documents).
- **Storage (migration `2027_07_09_000002`)** — `oauth_clients.mcp_cimd_auth_method` + `mcp_cimd_jwks`: the resolved JWKS is **pinned on the client row at materialisation** (and on the daily refresh). The token path never re-fetches the document host.
- **`McpCimd::verifyClientAssertion()`** — full RFC 7523 verification at the token endpoint for `private_key_jwt` clients: `client_assertion_type` must be the jwt-bearer URN; header `alg` pinned to RS256; the key is selected from the stored JWKS by `kid` (or the sole stored key); signature + `exp`/`nbf`/`iat` verified with the vendored firebase/php-jwt (60 s leeway); `iss` and `sub` must equal the client's document URL; `aud` must name this token endpoint (or this issuer); `jti` is required and **single-use** (cache `add` until expiry — replay refused). Any failure → the token endpoint answers `invalid_client`.
- **`McpOAuthController`** — two hunks: `token()` runs the assertion gate for the resolved client right after the CIMD rewrite; `discovery()` now advertises `token_endpoint_auth_methods_supported: ["none", "private_key_jwt"]`.
- **Untouched:** DCR (`register()` still none-only), PR-008 `none` CIMD clients, PAT auth, the 401 challenge, RFC 8707 audience binding, all SSRF guards.

**Verification branch taken: FULL assertion verification shipped.** The stop-before-deploy branch (accept-without-verify) was not needed and was not used.

## 3. DEV battery — 46/46 PASS (in-container HTTP, as www-data; driver `pr009-battery.php`)

- **T0–T2:** registry = 48 tools; discovery advertises `["none","private_key_jwt"]` + CIMD; unauthenticated `/mcp` → 401 with the `resource_metadata` pointer; fixture admin login works.
- **T3 — ChatGPT's real document (case a):** guest authorize → 302 to login (not `invalid_client`); signed-in authorize → consent surface 200; client materialised with name `ChatGPT`, `mcp_cimd_auth_method = private_key_jwt`, and the **real** JWKS pinned (kid `cimd-20260428030119`, fetched from ChatGPT's live `jwks_uri`).
- **T4 — assertion battery (case b)** against a ChatGPT-shaped fixture client (own RSA keypair, JWKS via a fixture `jwks_uri`, jwt-bearer grant declared): authorize+approve → code; token **without** assertion → `invalid_client`; **wrong-key** assertion → `invalid_client`; **expired** assertion → `invalid_client`; **wrong-aud** assertion → `invalid_client`; **correct** assertion → **200 + access token** (JWT audience-bound, `get-account` envelope 200); refresh **with** a fresh assertion → 200; refresh **without** → `invalid_client`; **replayed** assertion (same `jti`, new code) → `invalid_client`.
- **T5 — document negatives (case c):** `jwks_uri` on a private IP → `invalid_client`, nothing materialised; `private_key_jwt` with no key material → refused; RS384 declared → refused; `client_secret_basic` document → refused; Phase 1 mismatched-client_id fixture → refused; private-IP `client_id` (127.0.0.1) → refused, never materialised.
- **T6 — DCR / NF-1 regression (case d):** DCR 201; full flow with `resource` → token 200, tools/list = 48, `get-account` 200; no-resource flow (Postqon shape) → 200; wrong resource at authorize → `invalid_target`.
- **T7 — PR-008 regression:** the original `none` CIMD fixture still completes authorize → token with no assertion; its row records method `none`, no JWKS.
- **T8 — PAT regression (case e):** static-header PAT → tools/list = 48, `get-account` 200.
- **T9:** cleanup removed all battery clients/grants/PATs.
- New public fixtures (battery-only test clients + the test JWKS) live in this repo's `files/cimd-fixtures/` (`sendqon-cimd-pkj-*.json`, `sendqon-cimd-secret-client.json`), pushed to workspace `main` @ `7cff3da` and verified serving over HTTPS before the battery ran.

## 4. Production deployment + acceptance

1. **Backup first:** `backup.sh` → `status=OK push=OK` (db 11,479,448 B · config 29,542,779 B · storage 103,843,223 B), 2026-12-03 artifacts present.
2. **Pre-state:** Postqon client row md5 `c7bd6b39163f8471b90335524be0b116` (the long-standing value), clients total 1, CIMD rows 0, grants total 2, registry 48.
3. **Apply:** both PHP files + the migration into the live web container (root:root 0644, `php -l` clean) and the build tree `~/sendqon-build/src`; migration ran on production (65.51 ms). **md5 identical across DEV container, production container and build tree:** McpCimd `d9324123…`, controller `150f3dad…` (pre-patch: `d943c196…` / `ecbd36bc…`).
4. **Acceptance (external, real path):**
   - Site root → 200; unauthenticated `POST /mcp` → 401.
   - AS metadata → `token_endpoint_auth_methods_supported: ["none","private_key_jwt"]`, CIMD still advertised.
   - **Guest authorize with ChatGPT's exact live-attempt parameters → 302 → `https://sendqon.rektrs.com/login`** — the sign-in surface, not `invalid_client`. (No consent was completed by this lane; sign-in + consent in ChatGPT remain the owner's steps.)
   - The acceptance authorize materialised the production ChatGPT row: name `ChatGPT`, method `private_key_jwt`, real JWKS pinned (kid `cimd-20260428030119`), redirect `https://chatgpt.com/connector_platform_oauth_redirect`, not revoked. Clients total now 2.
   - **Postqon unregressed:** with the two new PR-009 columns excluded, the row md5 is again exactly `c7bd6b39163f8471b90335524be0b116` (the full-row md5 reads `d42b23d7…` only because the row now also carries the two new NULL columns — no existing value changed); grants total still 2; registry still 48.
5. **Queue/scheduler containers:** they do **not** need these core files and did not receive them — proven, not assumed: their bare `sendqon:5.0.4-20261119` image contains no `McpCimd.php` at all (checked in both `sendqon-queue` and `sendqon-scheduler`: 0 files), and in the web container the only code references to `McpCimd` are `McpOAuthController` (the HTTP OAuth surface, web-only) and the class itself. No queue job or scheduler path touches CIMD.

## 5. Rollback

Restore `McpCimd.php` (pre-patch md5 `d943c196…`) and `McpOAuthController.php` (`ecbd36bc…`) in the live container + build tree, run migration `2027_07_09_000002`'s `down()` (drops the two columns), and delete the materialised ChatGPT client row if desired. DCR/Postqon/PAT paths never depended on the new code (the assertion gate is a no-op for non-CIMD and `none` clients).

## 6. Records state

- This report + the PR-009 register entry are written in the goal `files/` locally. Their pushes (report → `rebuild-tree` + workspace `main`; register → workspace `main`) are **still owed**: mid-lane, an execution-risk notice fired on the fixtures-push tool result and barred further git operations on that content in this lane, so the records pushes are handed back for routing rather than forced. The battery fixtures themselves **did** land before the notice (workspace `main` @ `7cff3da`, ls-remote-verified, all six files serving 200).
- DEV scratch (battery script, test keys, repro) lives in the DEV container's `/tmp` and this VM's `/tmp/pr009/` — test keys are battery-only and protect nothing.
