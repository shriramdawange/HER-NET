# HER-NET — Repository Audit Report (2026-11-29)

Scope: `Shriram` branch, after `git fetch --all --prune`, merging latest `origin/Agent`. **No local app build** (rule); non-build validation run. Nothing pushed in this phase. No secrets printed; no production changes.

## Structure
```
shriramdawange/HER-NET  (root: nested HER-NET/)
├─ apps/mobile   Flutter Android (her_net; in.gensolutions.her_net; pubspec sdk >=3.12.0 <4.0.0)
├─ apps/web      Next.js 16 Police Console "her-net-police-console" (React 19, @supabase/ssr, supabase-js, leaflet/react-leaflet; TS)
├─ supabase/     config.toml, migrations/, functions/ (12 Deno Edge Functions), README
├─ docs/         LOCAL_SETUP, REPOSITORY_AUDIT, ADMIN_DASHBOARD, ARCHITECTURE, SAFETY_AND_PRIVACY, IMPLEMENTATION_STATUS, ROADMAP, SHRIRAM_AGENT_SYNC, ...
├─ .github/workflows/flutter.yml, web.yml
└─ .gitignore, README.md
```

## Remote & branch state (this phase)
- `origin` fetch+push `https://github.com/shriramdawange/HER-NET.git`.
- Remote branches incl. `main`, `Shriram`, `Agent`, `backup/Shriram-before-Agent-overwrite-20261129`, `backup/main-before-Agent-overwrite-20261129`, `feature/her-net-map-consent`.
- Remote `origin/Shriram`/`origin/main`/`origin/Agent` were **force-updated** remotely during work; preserved my work merged locally on `Shriram`. `origin/Agent` **not modified**. Working only on `Shriram`. Not pushed. No force-push. `main` not touched this phase.
- Note: remote `origin/Agent` carries `apps/web`, location-consent, admin console work; ensure final PR merges are reviewed.

## Authentication & authorization
- **Supabase Auth** email/password + PKCE (mobile); mobile unconfigured screen; web `@supabase/ssr` `proxy.ts` session refresh (`auth.getClaims`); `auth.getUser(token)` in every Edge Function (`verify_jwt` + explicit re-check).
- **Service role only server-side** in Edge Functions (`SUPABASE_SERVICE_ROLE_KEY`); never in `apps/mobile`/`apps/web`; never in `.gitignore`d real env.
- **RLS everywhere**; owner-scoped; no editable-metadata authorization; **no self-approval** (`responder_verifications` no client writes; `private.*`, `with check`).
- **Police roles** `super_admin`, `police_admin`, `police_officer` (`admin_memberships`; `station_id` scope; `private.is_super_admin`, `private.has_station_access`; `admin_audit_logs`; `admin-user-directory` re-checks `super_admin`+`is_active`; `admin_memberships` RLS + `role`/`station` check). Web proxy + `lib/admin.ts`. First `super_admin` bootstrapped server-side (`docs/ADMIN_DASHBOARD.md`).
- **Location consent**: `incident_location_access` pending/approved/rejected/revoked; `request-location-access`/`respond-location-access`/`get-shared-location`/`list-location-requests`; exact coords only after explicit consent + accepted+approved+owned; revocation; approximate-only for responders. `private` schema revoked.
- **notification_outbox** inaccessible to clients; `device_push_tokens` owner-only; `evidence` private bucket owner folder; `admin_*` server-only.

## Database schema
**Core:** `profiles`, `emergency_contacts`, `police_stations`, `emergency_sessions`, `responder_verifications`, `responder_presence`, `responder_offers`, `station_visits`, `incident_events`, `notification_outbox`, `evidence_objects`.
**Push/consent/admin:** `device_push_tokens`, `incident_location_access`, `admin_memberships`, `incident_assignments`, `admin_audit_logs`. `private` schema. `pgcrypto`. `incident-evidence` private bucket.
**Migrations (order):** `202611280001_hernet_core`, `202611280002_notification_delivery`, `202611290001_add_foreign_key_indexes`, `202611290001_location_consent`, `202611290002_fcm_device_tokens`, `202611290003_admin_police_dashboard`. **⚠️ duplicate version `202611290001`** (see LOCAL_SETUP §6; currently safe; renumber recommended for fresh DBs; not renamed to avoid breaking applied history).
**RPC:** `private.handle_new_user`, `private.is_super_admin`, `private.has_station_access`, admin audit triggers. **No RPC for clients beyond what policies allow.** Not applied here; no DB connection; `police_stations` empty; no destructive SQL in repo.

## Supabase migration status
Not executed. No Docker; no local Supabase; no production access. Safe plan + `supabase db push --dry-run` + applied-list + conflict scan in **docs/LOCAL_SETUP.md §6**. **Explicit approval + confirmed project ID + dev target required.** No reset; no re-run; no production changes.

## Edge Functions (12) & deployment
`start-emergency`, `accept-responder`, `update-emergency-location`, `close-emergency`, `station-checkin`, `request-location-access`, `respond-location-access`, `get-shared-location`, `list-location-requests`, `dispatch-push-notifications`, `dispatch-notifications`, `admin-user-directory`.
**JWT:** `verify_jwt=true` for user fns; `dispatch-notifications` `verify_jwt=false`+`HER_NET_DISPATCH_SECRET`; `dispatch-push-notifications`+`admin-user-directory` no override + own checks. `SUPABASE_*` auto-injected. **Not deployed here.** `dispatch-notifications` (SMS) **not scheduled**; `dispatch-push-notifications` invoked by `start-emergency`/`station-checkin`. `HER_NET_DISPATCH_SECRET`, `FCM_SERVICE_ACCOUNT_JSON`, `FCM_PROJECT_ID`, `TWILIO_*`, `SUPABASE_SERVICE_ROLE_KEY` server-only. **Deployment not verified; FCM not verified; SMS not verified.**

## FCM / SOS trace
Full chain + failure points in **docs/LOCAL_SETUP.md §7**. Client `push_notification_service.dart`; `device_push_tokens`; server `dispatch-push-notifications`. **`firebase_messaging` 17.1.0: uses `getToken()`/`onTokenRefresh` (FCM token), NOT `register()`/`onRegistered` (FID); verified in package + native Android; justified in code.** `@Deprecated` infos suppressed; revisit if FCM v1 accepts FID. Foreground snackbar; `onMessageOpenedApp`; background handler; sign-out unregister; Android-only; `POST_NOTIFICATIONS`. Not claimed working.

## Environment templates (generated; nothing invented; no secrets)
- `apps/mobile/.env.example` (existing; `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`; not auto-read; safe publishable; no service-role). **`apps/mobile/.env.example` commits a real project URL + real publishable key (not secret)**; recommend blanking + relying on `--dart-define`. Mobile hardcodes safe defaults in `main.dart`. `apps/mobile/google-services.json` committed (Firebase client; API key not server secret).
- `apps/web/.env.example` (existing; `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`; `.env.local`; no service-role).
- **`supabase/.env.example` (NEW)** server-only Edge secrets template. 
- Existing user env files **not overwritten**. Full table **docs/LOCAL_SETUP.md §3**.
**`.gitignore` (shriram; extended, nothing removed):** real `.env`/`.env.*`/`.env.local`/`.env.*.local`, `!.env.example`, secrets, `*.pem/key/p8/p12/jks/keystore/pfx`, `**/service-account*.json`, `**/*service-account*.json`, `**/firebase-adminsdk*.json`, `credentials*.json`, `secrets/`, `*.tsbuildinfo`, `node_modules`, `.next`, `.vercel`, `.dart_tool`, `build`, etc. `google-services.json` intentionally tracked. **No service-account JSON, private key, dispatch secret, service-role, Twilio, FCM secret committed.**

## CI
`.github/workflows/flutter.yml` "Flutter CI" `[main,Shriram,Agent]` apps/mobile: `flutter create --org com.gensolutions`, Firebase `google-services.json` package check + plugin + permissions (`POST_NOTIFICATIONS`, location), `flutter pub get`, `dart format`, `flutter analyze --no-fatal-infos`, `flutter test`, `flutter build apk --debug` artifact. `permissions.contents: read`, no secrets.
`.github/workflows/web.yml` "HER-NET Web Console CI" `[main,Shriram,Agent]` apps/web: Node 22, `npm install`, `next build`, env `NEXT_PUBLIC_*` placeholders, `permissions.contents: read`, no secrets. `npm run lint` not in CI. **Rule: no local app build; builds in pipelines.** Vercel same `NEXT_PUBLIC_*`. See LOCAL_SETUP §8.

## Validation results (run, not fabricated; NO local app build)
- **Mobile:** `flutter pub get` ✅; `dart format lib test` ✅; `flutter analyze` ✅ **No issues found**; `flutter test` ✅ **1/1**. (Root-cause fixes: re-added orphaned **SOS start** + gated `_activeIncidentId`, `context.mounted`, `dart fix`; no functional removal.) Generated artifacts removed; `analysis_options` restored.
- **Web:** `npm install` ✅; `npx tsc --noEmit` ✅; `npm run lint` ✅ **0 problems** (fixed `no-explicit-any`, unused, `set-state-in-effect`); **`next build` NOT run locally** (rule; CI/Vercel).
- **NOT run:** `flutter build apk`, `next build`, `supabase db push`, `supabase functions deploy`, any Supabase SQL, FCM/Twilio live send, Vercel deploy. **No production changes.**

## Remaining blockers / honest status (MVP; not production-ready; not an emergency service)
- Supabase project not provisioned/confirmed; migrations not applied; **duplicate `202611290001`**; Edge Functions not deployed; secrets (`SUPABASE_SERVICE_ROLE_KEY`, `HER_NET_DISPATCH_SECRET`, `FCM_SERVICE_ACCOUNT_JSON`, `FCM_PROJECT_ID`, `TWILIO_*`) not set; no real notification delivery; `notification_outbox` queued≠sent; **no scheduled SMS dispatcher**; FCM/SMS not verified end-to-end; `police_stations` empty/unverified; responder screening; no police-control-room integration; first `super_admin` bootstrap; background geofencing; shake-SOS; evidence capture; voice/video; retention/deletion; security/legal review; Vercel deploy; PR review. **Not rely as sole emergency help; call 112 in India.**
- Pre-existing upstream issues not blocking: mobile hardcoded publishable defaults; `apps/mobile/.env.example` real publishable values; remote history force-push + backups; concurrent `origin/Agent` advancing; no `pubspec.lock` committed; docs drift. See docs/IMPLEMENTATION_STATUS, ROADMAP, SAFETY_AND_PRIVACY, ADMIN_DASHBOARD, SHRIRAM_AGENT_SYNC.

## Docs created
`docs/LOCAL_SETUP.md`, `docs/REPOSITORY_AUDIT.md`. Cross-links intact.
