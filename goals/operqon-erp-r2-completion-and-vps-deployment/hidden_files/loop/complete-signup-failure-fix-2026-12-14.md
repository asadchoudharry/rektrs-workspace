# Complete-signup failure fix — 2026-12-14 (owner-reported 00:39 PKT)

## Root cause (evidence)

Owner clicked "Start free trial" on `complete-signup.html?restaurant=1` and got only
"We could not complete your sign-up. Please try again shortly."

- Caddy access log (`/var/log/caddy/operqon-access.log`): owner page load
  2026-12-13T19:38:38Z, then `POST /api/v1/customer/signup` **401** at 19:39:08Z and
  again **401** at 19:39:12Z. Provider container has no access logs (uvicorn startup
  lines only), so Caddy is the request evidence.
- Realm `operqon-customers` `accessTokenLifespan = 300` (kcadm read-back) — access
  tokens live **5 minutes**. Owner had signed in ~26 minutes before submitting.
- Portal `auth.js` callback stored only `operqon_access` + id_token — the refresh
  token was discarded, no expiry was tracked. `complete-signup.js` sent the stale
  token, had no 401 handling, and fell through to the generic error; every retry
  resent the same expired token (dashboard.js already redirects on 401;
  complete-signup did not).
- Not slug collision, not bridge, not plan: no tenant/order/entitlement was created
  for the owner (DB check: no tenant holder for his email; latest tenant was the
  previous lane's throwaway; original `rektrs-private-limited` tenant untouched,
  active/enterprise). Backend slug allocation already suffixes (`-2`, `-3`, …) and
  signup retry is already idempotent (bound caller → 200 replay) — both re-proven
  below. Nothing partial to repair for the owner.

## Fix deployed live (portal apex only, same cycle)

Rollback named first: restore `auth.js.bak-20261214-tokenfix` /
`complete-signup.js.bak-20261214-tokenfix` on the apex. Provider image, tenant oc90
and Keycloak untouched. Served files are no-store; no cache-bust needed.

1. `auth.js` callback now persists `operqon_refresh` + `operqon_access_exp`.
   New `?signin=1` route starts **login** (never registration) while preserving
   restaurant intent — the session-expired recovery path for accounts that already
   exist (including the owner's current session, which has no stored refresh token).
2. `complete-signup.js`: refreshes proactively when the access token is expired /
   within 30s of expiry, retries the submit once after a 401 + refresh, and on an
   unrecoverable 401 shows an explicit "Your sign-in session expired… Nothing was
   created yet" message with a **"Sign in again to finish"** link
   (`./?signin=1&restaurant=1`) instead of the generic error. 403 gets a
   verify-email message. Stale tokens are cleared; intent is preserved.

Owner retry path: open the complete-signup link, click Start free trial → explicit
session-expired message → "Sign in again to finish" → sign in (Keycloak SSO session
may still be alive) → routed back to restaurant complete-signup with a fresh token
(refresh now stored) → Start free trial succeeds. Or sign in fresh first, then open
the link. His company slug will auto-suffix (base slug belongs to the existing
Rektrs tenant; `-2` was taken by tonight's throwaway, so expect `-3`) — no action
needed, trial/bridge/Launch are unaffected.

## Verification (commands + exit codes)

- Syntax `node --check` both files OK. Frontend harness (Node vm + stubs) **9/9
  exit 0**: expired token + refresh → refresh called first, signup sent with new
  token, redirect `dashboard.html#/store/ury`, refresh rotated/stored; expired +
  no refresh (owner's exact session shape) → session-expired message, sign-in link
  with restaurant preserved, stale token cleared; `?signin=1` → login endpoint,
  not registrations.
- Deploy: backups exit 0; apex md5 == local == served (`auth.js 016c76e0…`,
  `complete-signup.js e366746f…`), complete-signup page 200, config.js preserved
  (md5 `0b2126d9…`).
- Backend throwaway E2E (admin-created KC users, generated password never printed,
  direct grant enabled only for the test and restored, verified): token
  `expires_in=300`, refresh token present; refresh grant **200** with new access
  token; restaurant signup with company **"REKTRS (PRIVATE) LIMITED"** (slug
  collision) → **201**, slug `rektrs-private-limited-2`, `next=restaurant_trial`,
  bridge `provisioned=true`; **double-submit** → 200 replay same slug, exactly
  **1** ury order; session `bound`, plan `restaurant`; trial cancel 200. ERP
  regression throwaway → **201** starter/paid. Cleanup: both KC users deleted
  (count back to 10), direct grant off, both throwaway tenants suspended with
  audit rows (read-back `suspended`), owner holder still none, original Rektrs
  tenant active/enterprise untouched.
- First E2E attempt failed token grant ("Account is not fully set up" — default
  required actions TERMS_AND_CONDITIONS + VERIFY_EMAIL); cleared via admin update
  on the throwaway only; no tenant created by that attempt.

## Remaining (not dressed as done)

- Owner browser retry + screenshot (session-expired link → sign in → restaurant
  trial → Launch POS) still owed; browser/Turnstile parts not claimed PASS.
- Dashboard token refresh: dashboard already redirects to sign-in on 401 (no dead
  end), but silent refresh there is a follow-up, not done tonight.
- Portal source repo push + server-side intent: next tree go-ahead lane
  ("oc91 aur VPS tree par bhi proceed karo").
- Wiring unchanged 8/61.
