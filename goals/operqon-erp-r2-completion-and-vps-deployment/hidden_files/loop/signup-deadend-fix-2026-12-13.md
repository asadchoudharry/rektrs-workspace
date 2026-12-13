# Signup dead-end fix — 2026-12-13 (owner-reported 23:43 PKT)

## Root cause (evidence)

Owner screenshot: `login.rektrs.com/realms/operqon-customers/login-actions/required-action?client_id=operqon-customer-portal…`
themed page "INFORMATION / Account updated / Your account has been updated." — no button, flow stuck.
Login then said invalid; restaurant app selection not discoverable.

Timeline from Keycloak container logs (masked, PKT):
- 23:39:44 registration created the user; log WARN `Could not find configuration for Required Action register`
  — portal `auth.js` used `kc_action=register`, which is not a Keycloak required action.
- 23:41:11 `VERIFY_EMAIL` event, welcome email sent (custom listener) — email verified.
- 23:41:27 password credential created — password is set in the post-verify UPDATE_PASSWORD step
  (realm `verifyEmail=true`, so the registration form renders no password field; verified by fetching
  the registrations form: email/firstName/phoneNumber/turnstile present, no password field).
- 23:41:37 `CUSTOM_REQUIRED_ACTION_ERROR error="expired_code" restart_after_timeout="true"` — flow
  continuation session already gone.
- 23:41:54 + 23:42:34 `LOGIN_ERROR error="invalid_user_credentials"` (user found; password mismatch).

Why no button: stock base `info.ftl` (extracted from keycloak-themes 26.8.1 jar) renders a continue
link only when `pageRedirectUri`, `actionUri`, or `client.baseUrl` is set. All three were empty:
continuation expired, and client `operqon-customer-portal` had no rootUrl/baseUrl (kcadm get).
Realm theme `rektrs-neon` (both operqon-customers and operqon-provider) had no `info.ftl` override —
`error.ftl` got the same dead-end fix in QA R22, `info.ftl` was missed.

Invalid login: account exists, enabled, emailVerified, requiredActions empty, password credential
present. Credential verification itself is sound (throwaway proof below). The mismatch is consistent
with password confusion from the split flow (no password at registration; password set minutes later
in a separate step, then a dead-end page, then login) — the exact typed values are not knowable and
were not probed. Systemic contributors fixed below; forgot-password remains the recovery path.

Realm facts: registrationEmailAsUsername=true, loginWithEmailAllowed=true, verifyEmail=true,
duplicateEmailsAllowed=false, default required actions TERMS_AND_CONDITIONS + VERIFY_EMAIL,
password policy length(10)+digit+upper+lower, brute force on (failureFactor 10), events storage off
(jboss-logging only), smtpServer empty (verify mail goes through the custom welcome-email listener;
0 mail errors in 96h logs).

## Fix deployed live (same cycle)

Rollback named first: delete new `info.ftl` files + restore messages backups
(`.bak-20261213-signupfix`), clear client rootUrl/baseUrl, restore apex
`auth.js.bak-20261213-signupfix` / `index.html.bak-20261213-signupfix`, restart Keycloak.

1. `themes/rektrs-neon/login/info.ftl` + `themes/rektrs/login/info.ftl` (new, 0644): stock info page
   plus always-rendered Continue button (pageRedirectUri → actionUri → client.baseUrl →
   `https://operqon.cloud/customer/` fallback), sign-in hint text, 2.5s auto-continue only when a
   flow continuation URI exists. Message keys `rektrsContinue` / `rektrsInfoContinueHint` appended.
2. Client `operqon-customer-portal`: rootUrl `https://operqon.cloud`,
   baseUrl `https://operqon.cloud/customer/` (kcadm update exit 0, read-back verified).
3. Portal apex `customer/assets/auth.js`: register now uses
   `/protocol/openid-connect/registrations` endpoint; invalid `kc_action=register` removed.
4. Portal apex `customer/index.html`: visible app choice — "Operqon ERP" signup and
   "Operqon for Restaurants — Rs 12,000/month, 3-day free trial" (`?restaurant=1`, existing intent
   wiring), one-account note. Store card + Launch POS unchanged.
5. Keycloak restarted for theme cache purge; discovery 502→503→200 within ~20s.

Deploy script + template: `hidden_files/loop/signup-fix-20261213/` (deploy.sh, info.ftl).
One-login rule, Rs 12,000/mo, 3-day trial, launch-before-payment unchanged. oc90/restwire9 untouched.
Wiring unchanged 8/61.

## Verification (commands + exit codes)

- Served portal: index 200 md5 `5403dcdf…` == apex; auth.js 200 md5 `c6bf76c9…` == apex;
  config.js 200 content preserved; "Operqon for Restaurants" present ×1; `registrations` ×2;
  `set("kc_action", "register")` absent (grep count 0).
- Registrations endpoint GET with portal params: 200, `kc-register-form`, email/firstName/phoneNumber,
  Turnstile present, no password field (by verifyEmail design).
- Login page GET: 200, `kc-form-login`, username+password+Turnstile.
- Throwaway credential acceptance (admin-created, password generated on VPS, never printed;
  direct grant enabled only for the test, disabled after; user deleted, count back to 9):
  correct password + required actions pending → 400 "Account is not fully set up";
  wrong password → 400 "Invalid user credentials";
  correct password + setup complete → **200 Bearer**. Cleanup verified
  (directAccessGrantsEnabled=false read-back, user count 9).
- Keycloak logs 15m post-restart: 0 freemarker/template errors.

## Remaining (not dressed as done)

- Real browser flow still owed (parent/owner sitting): fresh registration with Turnstile + email
  verify + update-password → info page Continue render/click → portal sign-in with the set password →
  restaurant choice → Store trial → Launch POS, with screenshots. Curl cannot pass Turnstile and the
  info page only renders inside that flow, so this is not claimed PASS here.
- Assad's own account: exists, verified, password set 23:41 PKT. Sign in at
  https://operqon.cloud/customer/ with his email + the password from the update-password step;
  if invalid again, use Forgot password on the login page (reset mail route via custom sender is
  unproven — realm smtpServer is empty). Restaurant: portal landing app choice, or after sign-in
  Store → Operqon for Restaurants → trial order → Launch Restaurant POS.
- Repo push of theme/portal source: live files are on VPS theme dir + apex; flagged trees untouched,
  so code push rides the next tree go-ahead lane. Docs pushed to rektrs-workspace.
