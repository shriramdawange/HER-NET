# HER-NET — Complete Local Development & Environment Setup

> **Working branch:** `Shriram` (only branch to work in; do not touch `main`/`Agent` without explicit approval; no force-push).
> **Build policy:** **Do not build the app in local.** Local is for editing + non-build validation (`flutter analyze`, `flutter test`, `npm run lint`, `tsc`). **App builds happen on GitHub Actions** (`.github/workflows/flutter.yml`, `.github/workflows/web.yml`).
> **Platform:** native **Windows PowerShell**. **Docker is not used and not required.** No local Supabase; use **hosted Supabase**.
> HER-NET is a development **MVP, not a certified emergency service**. Never rely on it as the sole means of help; in India call **112**.

## 1. Prerequisites (install once)

| Tool | Requirement | Notes |
|---|---|---|
| Git | any recent | `git` |
| Windows PowerShell | 5.1+ (or PowerShell 7) | `&&` is **not** supported in Windows PowerShell 5.1; use `;`. No `head`/`tail`/`grep`. |
| Flutter SDK | **3.47.1 stable** (Dart **3.13.1**) | `apps/mobile` needs Dart `>=3.12.0 <4.0.0` (`pubspec.yaml`). Add `flutter\bin` to PATH. `flutter doctor`. |
| Android SDK + JDK | SDK 37, build-tools, **JDK 17** | For `flutter run` on Android. CI regenerates `android/`; locally run `flutter create` (below). Windows desktop/iOS not required for Android. |
| Node.js | **22** | `apps/web`; npm `>=9`. `node --version`. |
| Supabase CLI | optional | hosted `db push` / `secrets set` / `functions deploy`. No `supabase start` (no Docker). |
| Supabase account | required | one **hosted** project shared by mobile + web. |
| Firebase project | required for push | Android app `in.gensolutions.her_net`; `apps/mobile/google-services.json`; server **service-account JSON** (secret, never commit). |
| Twilio | optional | SMS dispatcher `dispatch-notifications`; app works without it (nothing is actually SMS-delivered until configured). |
| `gh` CLI | optional | not used by repo scripts. |
| Python | not required | CI uses Python for Firebase setup; not needed locally (no Docker). |

No `.env` real files are committed. Only `*.env.example` templates. No secrets are printed.

## 2. Clone & branch

```powershell
git clone https://github.com/shriramdawange/HER-NET.git
cd .\HER-NET
git checkout Shriram
git pull origin Shriram        # update from remote; preserve local work; do NOT force-push
git fetch --all --prune        # see all remote branches/info
```

Repo root is the nested `HER-NET\` folder. `apps\mobile`, `apps\web`, `supabase`, `docs`, `.github`.

## 3. Environment variables

You only need to **fill in generated `.env` files**. Flutter does **not** auto-read `.env`; mobile uses compile-time `--dart-define`. Real `.env`, `.env.local`, `*.local`, service-account JSON, `*.pem/key/p8/p12/jks/keystore`, `*.tsbuildinfo`, `node_modules`, `.dart_tool`, `build`, `.next` are git-ignored. **Never commit service-role keys, Firebase private keys, or `HER_NET_DISPATCH_SECRET`.**

### 3.1 Mobile — `apps/mobile`

Template `apps/mobile/.env.example` (**not** auto-read). Pass values at run time:

```powershell
cd apps\mobile
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co `
            --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
```
(or `--dart-define-from-file=` a local ignored JSON). App ships **hardcoded safe defaults** in `lib/main.dart`; publishable key is not a secret; RLS protects data. `apps/mobile/google-services.json` (committed; Firebase **client** config; its API key is not a server secret; package `in.gensolutions.her_net`).

### 3.2 Web — `apps/web`

```powershell
cd apps\web
Copy-Item .env.example .env.local   # then edit; .env.local is git-ignored
```
`apps/web/.env.example` → `.env.local`. Only two variables. `NEXT_PUBLIC_` ⇒ sent to the browser; **never** put service-role here.

### 3.3 Supabase — `supabase`

Template `supabase/.env.example`. **Server-only secrets**, set as **Edge Function secrets**, never in clients. `supabase/config.toml` has only `project_id="her-net"` + `[functions.*].verify_jwt`. No local `.env` required for hosted use.

### Variable reference

**Mobile (`apps/mobile`, compile-time `--dart-define`, client-public):**

| Variable | Required | Used by | Where to obtain |
|---|---|---|---|
| `SUPABASE_URL` | no (has safe default) | `lib/main.dart` → `Supabase.initialize` | Supabase Dashboard → Project Settings → API → Project URL |
| `SUPABASE_PUBLISHABLE_KEY` | no (has safe default) | `lib/main.dart` (`sb_publishable_…`) | Supabase → API keys → **publishable** (not service-role) |

(Firebase Android config is **file-based**, not env: `apps/mobile/google-services.json`. No service-role/FCM server env on mobile.)

**Web (`apps/web`, `process.env`, `NEXT_PUBLIC_`, client-public):**

| Variable | Required | Used by | Where to obtain |
|---|---|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | yes | `lib/supabase/client.ts`, `server.ts`, `proxy.ts` | Supabase → Project URL (same project as mobile) |
| `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` | yes | `lib/supabase/client.ts`, `server.ts`, `proxy.ts` | Supabase → **publishable** key (never service-role) |

`.env.local` documented name; `.env.example` template. No server-only web env.

**Supabase Edge Functions (`supabase/functions/*`, `Deno.env`, server-only):**

| Variable | Required | Secret? | Used by | Where to obtain |
|---|---|---|---|---|
| `SUPABASE_URL` | yes | no (public value; server-only read) | all 12 functions | auto-injected hosted; Supabase → Project URL |
| `SUPABASE_ANON_KEY` | yes (10 fns) | no (public; server-only read) | JWT verify `auth.getUser`, `apikey` | auto-injected hosted; Supabase → publishable/anon key |
| `SUPABASE_SERVICE_ROLE_KEY` | yes | **YES server-only secret** | all 12 functions | Supabase → service-role key; never ship to clients |
| `HER_NET_DISPATCH_SECRET` | yes (SMS only) | **YES** | `dispatch-notifications` (Twilio SMS); header `x-hernet-dispatch-secret` | generate random; set only for SMS worker; never client |
| `FCM_SERVICE_ACCOUNT_JSON` | yes (push) | **YES** | `dispatch-push-notifications` (FCM v1; `project_id`,`client_email`,`private_key`,`token_uri?`) | Firebase → Project settings → Service accounts → Generate new private key; **never commit**; distinct from client `google-services.json` |
| `FCM_PROJECT_ID` | no | no | `dispatch-push-notifications`; defaults to `serviceAccount.project_id`; must equal it | Firebase project id (also in service-account JSON) |
| `TWILIO_ACCOUNT_SID` | yes (SMS) | server-only | `dispatch-notifications` | Twilio Console |
| `TWILIO_AUTH_TOKEN` | yes (SMS) | **YES** | `dispatch-notifications` | Twilio Console |
| `TWILIO_FROM_NUMBER` | yes (SMS) | server-only | `dispatch-notifications` | Twilio number |

**JWT / auth separation (not env names):** `supabase/config.toml` `[functions.*].verify_jwt`. User-facing functions including `start-emergency`, `station-checkin`, assignment and owner-status endpoints require JWT verification. `dispatch-notifications` (Twilio SMS) uses `verify_jwt=false` plus `HER_NET_DISPATCH_SECRET`. `dispatch-push-notifications` uses `verify_jwt=false` plus its own `x-hernet-internal-key` check against the server-only `SUPABASE_SERVICE_ROLE_KEY`; internal callers send that key only in `x-hernet-internal-key` and do not add a conflicting `Authorization` header. `admin-user-directory` uses its own super-admin check. Clients use the publishable key; never ship service-role credentials.

**CI (`.github/workflows`):** `flutter.yml` no env; requires committed `apps/mobile/google-services.json` package `in.gensolutions.her_net`; no `secrets.*`. `web.yml` `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` placeholders; `npm install`+`next build`. No local build; no production changes from CI. **Vercel** uses the same `NEXT_PUBLIC_*` at runtime + build; nothing else; service-role never to Vercel client (no server-only web env). See §7.

## 4. Mobile app (`apps/mobile`) — local, no build

```powershell
cd apps\mobile
flutter pub get
dart format lib test
flutter analyze                 # expect: No issues found   (CI: --no-fatal-infos)
flutter test                    # expect: All tests passed
```

**Android project + Firebase (local dev; mirrors CI `flutter.yml`, still not a local build):**
```powershell
flutter create --platforms=android --org com.gensolutions --project-name her_net .
# This generates the valid source namespace com.gensolutions.her_net. Keep Gradle applicationId = in.gensolutions.her_net for Firebase. CI then injects google-services + permissions + `com.google.gms.google-services`; locally ensure
# apps\mobile\google-services.json exists and Android has ACCESS_COARSE_LOCATION / ACCESS_FINE_LOCATION / POST_NOTIFICATIONS.
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co `
            --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
```
**Startup (one documented command):** `cd apps\mobile; flutter pub get; flutter run` (with `--dart-define` above). **Do not `flutter build apk` locally** — Android APK is built in **GitHub Actions `flutter.yml`**.

## 5. Police Web Console (`apps/web`) — local, no build

```powershell
cd apps\web
npm install --no-audit --no-fund
Copy-Item .env.example .env.local      # fill NEXT_PUBLIC_* ; do NOT add service-role
npm run dev                            # http://localhost:3000 ; Next.js dev
```
Non-build checks: `npm run lint`, `npx tsc --noEmit`. **Do not `next build` locally** — production build runs in **GitHub Actions `web.yml`** and **Vercel**.

**Startup (one documented command):** `cd apps\web; npm install; npm run dev`.

**Roles:** `super_admin`, `police_admin`, `police_officer`. Console reads/admin via Supabase + `admin-user-directory`; **no service-role in browser**. Access controlled server-side (`proxy.ts`, `lib/admin.ts`, `admin_memberships`, `private.is_super_admin()`, `private.has_station_access()`, `incident_assignments`; `admin-user-directory` re-checks `super_admin`). **Role provisioning:** `docs/ADMIN_DASHBOARD.md` — first `super_admin` bootstrapped with service-role server-side; `admin_memberships` rows `role`,`station_id`,`is_active`. `npm run lint` is **not** in CI but is provided; `next build` type-checks.

## 6. Supabase backend — migrations & functions

**No Docker / no `supabase start`.** Hosted project. `supabase/config.toml` `project_id="her-net"`. Use Supabase CLI only for `db push`/`secrets`/`functions deploy` against a **confirmed** project.

### Migration order (apply in this order; `supabase/migrations/`)
1. `202611280001_hernet_core.sql`
2. `202611280002_notification_delivery.sql`
3. `202611290001_add_foreign_key_indexes.sql`
4. `202611290001_location_consent.sql`
5. `202611290002_fcm_device_tokens.sql`
6. `202611290003_admin_police_dashboard.sql`

> **⚠️ Schema conflict found:** `202611290001_add_foreign_key_indexes.sql` and `202611290001_location_consent.sql` share version `202611290001`. They create independent objects and currently order safely (FK-indexes only touch core tables; `location_consent` creates `incident_location_access`, needed before `202611290003_admin_police_dashboard`). Supabase keys migration history by **version**, so a duplicate version can collide. **Recommended safe renumber for fresh projects:** `202611290001_add_foreign_key_indexes` → `202611290001`; `location_consent` → `202611290002_location_consent`; `fcm_device_tokens` → `202611290003_fcm_device_tokens`; `admin_police_dashboard` → `202611290004_admin_police_dashboard` (keep `location_consent` before admin). Do **not** renumber on a DB that already applied these; verify `supabase_migrations.schema_migrations`. Not auto-renamed here to avoid breaking already-applied history. (No `*.sql` is destructive; `create … if not exists`, `drop policy if exists`, `revoke`, additive `alter`.)

### Safe migration workflow (not run here; explicit approval required)
```powershell
supabase login
supabase link --project-ref YOUR_PROJECT_REF      # confirm project ID first
supabase migration list                            # already-applied vs pending
supabase db push --dry-run                         # preview; inspect for conflicts/destructive ops
# supabase db push                                 # ONLY after checking + explicit approval; target a DEV project
```
- **Before applying SQL:** list applied migrations (`select version,name from supabase_migrations.schema_migrations order by version`); find missing; detect conflicts (duplicate version; `create table` vs existing); scan for destructive ops (`drop table`, `delete`, `truncate`, `drop column`, destructive `alter`, `revoke`). **Never `supabase db reset`, never delete production data, never blindly re-run, never target production without explicit approval.** Police-station rows: `police_stations` starts empty; import verified data separately (never fabricate).

### What's in the database (see `docs/REPOSITORY_AUDIT.md`)
Tables incl. `profiles`, `emergency_contacts`, `police_stations`, `emergency_sessions`, `responder_verifications`, `responder_presence`, `responder_offers`, `station_visits`, `incident_events`, `notification_outbox`, `evidence_objects`, `device_push_tokens`, `incident_location_access`, `admin_memberships`, `incident_assignments`, `admin_audit_logs`. **RLS everywhere**; owner-scoped; `notification_outbox`/`admin_*` server-only; `responder_verifications` no client writes; private `incident-evidence` bucket; `private.*` helpers. **RPC:** `private.handle_new_user`, `private.is_super_admin`, `private.has_station_access`, admin audit triggers. (`pgcrypto`.)

### Edge Functions — 12 (`supabase/functions/*/index.ts`, Deno; `npm:@supabase/supabase-js@2`)
`start-emergency`, `accept-responder`, `update-emergency-location`, `close-emergency`, `station-checkin`, `request-location-access`, `respond-location-access`, `get-shared-location`, `list-location-requests`, `dispatch-push-notifications`, `dispatch-notifications`, `admin-user-directory`. Required secrets §3.3. `start-emergency`, `station-checkin` and station assignment call `dispatch-push-notifications` with `x-hernet-internal-key` set to the server-only service-role key; they do not use `HER_NET_DISPATCH_SECRET` for FCM. `dispatch-notifications` (SMS/Twilio) `verify_jwt=false` + `HER_NET_DISPATCH_SECRET`, server-to-server, never from mobile; **not scheduled by repo**. Deploy (after approval; `verify_jwt` per `config.toml`):
```powershell
supabase functions deploy            # all, or: supabase functions deploy start-emergency ...
supabase secrets set HER_NET_DISPATCH_SECRET=... FCM_SERVICE_ACCOUNT_JSON=... FCM_PROJECT_ID=... TWILIO_AUTH_TOKEN=...
```
(Service-role/SUPABASE_URL/ANON auto-injected hosted; never print secrets.)

## 7. SOS flow & FCM (notifications)

**SOS tap → incident → queue → dispatcher → FCM → device:**
1. `apps/mobile` Home `_startEmergency` → confirm → `_location.currentPosition()` → `start-emergency` (`verify_jwt`, user JWT).
2. `start-emergency`: validate coords; insert `emergency_sessions`; `incident_events(emergency_activated)`; queue `notification_outbox` for `notify_on_sos` contacts (`emergency_sos`, no coordinates); match **approved** `responder_verifications` responders (available, ≤5km; 500m→2km→5km; ≤50; `approximate_distance_m` only); insert `responder_offers`; queue `nearby_responder_offer`; call `dispatch-push-notifications` with `x-hernet-dispatch-secret` + Bearer service key + `outbox_ids`; `police_dispatch=not_configured`.
3. `accept-responder` (`verify_jwt`, approved responder, one-claim guard, `unique(emergency_id,responder_id)`); responder then `request-location-access`; user `respond-location-access` approve/reject/revoke; `get-shared-location`/`list-location-requests`; **exact location only after explicit consent + accepted+approved+owned**; live updates `update-emergency-location`; `close-emergency`.
4. `dispatch-push-notifications`: read `notification_outbox` `status=queued,channel=fcm_push` for given `outbox_ids`; resolve recipient (`contact_user_id` linking or self); read `device_push_tokens` (`is_active`); FCM v1 `messages:send`; **no coordinates/phone/PII in payload**; `UNREGISTERED`/`INVALID_ARGUMENT`→`is_active=false`; retries; `sent_at`. (SMS path separate `dispatch-notifications`+Twilio.)
5. **FCM client** `apps/mobile/lib/core/push_notification_service.dart` (Android-only; never blocks emergency; `POST_NOTIFICATIONS`): `Firebase.initializeApp` after Supabase; permission; **`getToken()`/`onTokenRefresh` → `device_push_tokens`** (`firebase_messaging` 17.1.0; intentionally NOT `register()`/`onRegistered`→FID; verified; justified in code); foreground snackbar; `onMessageOpenedApp`; background handler; **unregister token on sign-out**. **Not claimed working** until `FCM_SERVICE_ACCOUNT_JSON` is configured + active device token + provider acceptance + actual device delivery verified. `HER_NET_DISPATCH_SECRET` is not required for FCM.

**Where delivery can fail:** no Firebase service-account secret; no `google-services.json`; no `POST_NOTIFICATIONS`; no active `device_push_tokens`; user not linked `contact_user_id`; `notification_outbox` only `queued`; no scheduler for `dispatch-notifications`; Twilio unset; `police_station` empty/unverified; offline device; no police integration. **FCM acceptance ≠ displayed/read.**

## 8. Vercel deployment readiness (NOT deploying; no production changes)

`apps/web`. Verify existing Vercel project (don't create new): Git repo `shriramdawange/HER-NET`, branch `Shriram`, **root directory `apps/web`**, framework Next.js, **build `npm run build`**, output default, install `npm install`, `nodejs22.x`. **Env** `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` (all environments). **No service-role.** `.gitignore` `.vercel`. **No production env changes / no deploy without explicit approval.** Pipeline build runs `npm run build` in `web.yml`. Production merges happen via reviewed PRs `Shriram`→`main`.

## 9. Startup (one documented command each; no local build)

```powershell
# Prereqs installed; fill apps\mobile\.env (or use --dart-define) + apps\web\.env.local
# Mobile
cd apps\mobile; flutter pub get; flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
# Web
cd apps\web; npm install; npm run dev
```
**Builds:** only on GitHub Actions (`flutter.yml` APK artifact; `web.yml` Next build) / Vercel. Local = `flutter analyze`, `flutter test`, `npm run lint`, `npx tsc --noEmit`, `dart format`.

## 10. Troubleshooting (Windows, no Docker)

- `flutter doctor`; ensure `flutter\bin` PATH, Android SDK + `ANDROID_HOME`, JDK 17; `flutter create --platforms=android ...`; `flutter pub get`.
- **`&&` invalid / `head`/`tail`/`grep` not found** in Windows PowerShell → use `;`, `Select-Object -First/-Last`, `Select-String`. (No Python needed locally.)
- **Mobile config screen** = `SUPABASE_URL` not https or `SUPABASE_PUBLISHABLE_KEY` not `sb_publishable_`; `isConfigured=false`. (Hardcoded safe defaults usually prevent this.)
- **Web `Missing NEXT_PUBLIC_...`** → create `apps/web/.env.local`; restart `npm run dev`. **`proxy` no-op** if unset.
- **Firebase** `google-services.json` missing; package `in.gensolutions.her_net`; `com.google.gms.google-services`; `POST_NOTIFICATIONS`; `FCM_SERVICE_ACCOUNT_JSON` invalid (not printed); `FCM_PROJECT_ID` mismatch. **FCM not delivered** → see §7.
- **Supabase** migration duplicate `202611290001`; not applied vs applied; never `db reset`. **RLS** denies; use correct role/`admin_memberships`.
- **`flutter analyze` infos** ok in CI `--no-fatal-infos`; **`unused_element` warning is fatal**. **`tsc` vs `next build`**; `eslint`. `dart format`.
- **Node 22**; `npm install` vs `npm ci`. No Docker.

See `docs/REPOSITORY_AUDIT.md`, `docs/ADMIN_DASHBOARD.md`, `docs/ARCHITECTURE.md`, `docs/SAFETY_AND_PRIVACY.md`, `docs/IMPLEMENTATION_STATUS.md`, `docs/ROADMAP.md`, `supabase/README.md`, `apps/web/README.md`, `apps/mobile/README.md`, `docs/SHRIRAM_AGENT_SYNC.md`.
