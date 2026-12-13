# Restaurant-signup intent loss fix — 2026-12-14 (owner-reported 00:13 PKT)

## Root cause (evidence)

Owner screenshot: signed in, `operqon.cloud/customer/complete-signup.html` showed the ERP
business setup (Industry dropdown, Plan "Business · Rs 19,999.00/month · 100 seats") after a
restaurant signup. His words: "resturent signup k baad bhi onboarding main yeahi business
setup deta hy".

Mechanism, verified in the live apex files before the fix:

- `customer/assets/auth.js`: `?restaurant=1` stored intent ONLY in
  `sessionStorage.operqon_signup_intent`, then started registration.
- `customer/assets/complete-signup.js`: restaurant mode was decided ONLY by that
  sessionStorage key. No URL parameter was honoured on complete-signup itself, and there
  was no app-choice control on the page.
- sessionStorage is per-tab and cleared on sign-out (`logoutUrl()` calls
  `sessionStorage.clear()`). Email verification typically opens a new tab, and the owner
  signed in later in a fresh flow after the 2026-12-13 dead-end fix — intent was gone, so
  complete-signup defaulted to ERP. There was no way on that page to choose restaurant.
- Backend was not at fault: `onboarding_path="restaurant"` signup, ury trial order and
  bridge provisioning were already live (2026-12-11, E2E 26/26) and re-proven below.
- Owner account state: no tenant was created from his pending signup (read-only provider
  check: the only REKTRS-company tenant is the pre-existing Nov tenant, plan enterprise).
  No ERP tenant/invoice exists for his new account; nothing to repair server-side.

## Fix deployed live (portal apex only, same cycle)

Rollback named first: restore `*.bak-20261214-restintent` backups on the apex
(`customer/assets/auth.js`, `customer/assets/complete-signup.js`,
`customer/complete-signup.html`, `customer/index.html`). Provider image, tenant oc90 and
Keycloak untouched. Served files are `cache-control: no-store`, so no cache-bust needed.

1. `auth.js`: intent persisted in **localStorage** (30-day expiry) + sessionStorage mirror.
   `?restaurant=1` while already signed in routes straight to
   `complete-signup.html?restaurant=1` (no forced re-registration/second account); while
   signed out it starts registration with intent persisted. Session routing after sign-in
   carries intent into the complete-signup URL. Explicit ERP signup clears intent.
2. `complete-signup.html` + `complete-signup.js`: explicit **app choice** at the top —
   "Operqon ERP" vs "Operqon for Restaurants — Rs 12,000/month, 3-day free trial" —
   preselected from URL `?restaurant=1` → localStorage → sessionStorage, switchable either
   way. Restaurant mode: heading/intro/summary are restaurant-specific, ERP plan and
   industry pickers hidden AND disabled (no Rs 19,999 anywhere), submit reads
   "Start free trial", payload sends `onboarding_path="restaurant"` (no plan_code),
   success clears intent and redirects `dashboard.html#/store/ury`. ERP mode unchanged.
   No-token arrival with `?restaurant=1` persists intent before bouncing to sign-in, so
   the post-sign-in route returns on the restaurant path.
3. `index.html`: app-choice comment updated; restaurant link behaviour now covers the
   signed-in-incomplete case via auth.js.

Server-side intent persistence was considered and deliberately not built tonight: there is
no pending-signup record or intent endpoint in the provider (route census: session/signup/
store only), so it needs a new table + endpoints + provider image from the flagged VPS
tree. The localStorage + URL + on-page-choice combination makes intent loss unable to
strand the user (worst case on a different device, the restaurant radio is one click on
the same page). Server-side intent remains a hardening item for the next tree go-ahead
lane, together with pushing this portal source to the repo (live files are apex-only,
same as the 2026-12-13 signup fix).

## Verification (commands + exit codes)

- Syntax: `node --check auth.js` + `node --check complete-signup.js` — OK.
- Frontend harness (Node vm + DOM/storage stubs, exact owner failure shapes), exit 0,
  15/15 PASS: fresh sign-in with NO session intent + `?restaurant=1` → restaurant
  heading, plan+industry hidden, summary visible, "Start free trial", payload
  `onboarding_path=restaurant` without plan_code, redirect `dashboard.html#/store/ury`,
  intent cleared; localStorage-only intent (new tab/session) → restaurant mode; ERP
  default → plan visible/loaded, payload plan_code, redirect dashboard; on-page toggle
  ERP→restaurant → plan hidden, intent persisted, restaurant payload; expired intent
  (31d) → ERP.
- Auth harness, exit 0, 6/6 PASS: signed-in `?restaurant=1` →
  `complete-signup.html?restaurant=1`; guest `?restaurant=1` → registrations endpoint +
  intent persisted; session routing with local-only intent → restaurant URL; ERP session
  routing unchanged.
- Deploy: backups created exit 0; 4 files piped to apex, chmod 644, apex md5 ==
  local md5 (auth `74e9f970…`, complete-signup.js `7890a349…`, complete-signup.html
  `381efd27…`, index `c199b7ff…`); served curl from VPS: all 200 with identical md5,
  `complete-signup.html?restaurant=1` 200, markers present (app-choice-restaurant ×1,
  localStorage ×7 in complete-signup.js, restaurant route ×2 in auth.js), config.js
  content preserved (md5 `0b2126d9…`).
- Backend throwaway E2E (admin-created KC user, password generated on VPS never printed,
  direct grant enabled only for the test and disabled after, verified read-back):
  session1 token OK → `verified_no_tenant/complete_signup`; **fresh second sign-in**
  token OK → same state (owner failure shape); restaurant signup POST → **201**,
  `onboarding_path=restaurant`, `next=restaurant_trial`, bridge `provisioned=true`,
  launch_url `https://pos.rektrs.com/admin/`, trial period_end +3d; session after →
  `bound`, plan `restaurant`; Store ury `entitled=True, trial=True`; cancel order → 200,
  ury `entitled=False`. Cleanup: provider tenant suspended with audit row (verified
  read-back `suspended`), KC throwaway deleted (user count 10 → 10), direct grant off.
  Two earlier throwaway attempts failed token grant ("Account is not fully set up" —
  default required actions + required phoneNumber profile attribute); both users deleted,
  count unchanged, no tenant created.
- ERP regression: harness ERP mode + payload + redirect PASS; public plans load path
  unchanged. No ERP throwaway tenant was created (shows-setup check only, by design).

## Remaining (not dressed as done)

- Owner browser sitting still owed: his signed-in visit to
  `https://operqon.cloud/customer/complete-signup.html?restaurant=1` (or portal landing →
  restaurant choice) → restaurant form → Start free trial → Store Launch Restaurant POS,
  with screenshot. Turnstile/browser parts cannot be proven from curl/harness and are not
  claimed PASS.
- Server-side intent record + repo push of portal source: next tree go-ahead lane
  (exact wording already standing: "oc91 aur VPS tree par bhi proceed karo").
- Wiring unchanged 8/61.
