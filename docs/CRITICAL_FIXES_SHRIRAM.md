# HER-NET — Priority Fixes on `Shriram` (2026-11-29)

Scope: `Shriram` only. No `main`/`Agent`. No local app build (rule); **no production DB/Firebase/Google access**; **not claiming live verification**. `flutter analyze` + `flutter test`, `npm run lint` + `tsc`, honest status. HER-NET is an MVP, **not a certified emergency service**; call **112 in India**.

## What was changed (code) vs. what still needs runtime verification

| Priority | Item | Code change on `Shriram` | Verifiable locally | **Needs live access to confirm** |
|---|---|---|---|---|
| Critical | Fix FCM dispatch; seven alerts stuck | `dispatch-push-notifications` **optional `outbox_ids` + sweep stuck `queued` `fcm_push`**; only `queued` processed; never re-send `sent`/`failed`; `attempt_count`,`last_attempt_at`,`last_error`,`provider_status`; `last_attempt_at` recorded; **SMS `dispatch-notifications` no longer steals `fcm_push`** (`.not("channel","eq","fcm_push")`). `start-emergency`/`station-checkin` still pass `outbox_ids`. New migration `202611290004...`. | analyze/test/lint clean | **No** — needs `HER_NET_DISPATCH_SECRET`, `FCM_SERVICE_ACCOUNT_JSON`, `FCM_PROJECT_ID`, `SUPABASE_*`, `device_push_tokens`, `notification_outbox`, linked `contact_user_id`, Firebase console, real device. **The 7 stuck rows are NOT inspected; not proven sent.** See §FCM. |
| Critical | Make active emergency alerts impossible to miss | Web `LiveCommandCenter`: active first, `aria-live`, `role`, prominent active; mobile persistent active-emergency card + high-priority FCM + `POST_NOTIFICATIONS`. **Not a guarantee of human attention.** | analyze/test/lint clean | **No** — UX + real push not verified; no sound/escalation redesign. |
| Critical | Verify police dashboard Realtime + RLS | `supabase_realtime` publication adds **`responder_offers` + `notification_outbox`** (already had `emergency_sessions`,`incident_assignments`,`incident_events`,`admin_audit_logs`); RLS unchanged/owner+admin. Web `proxy` + SSR + `admin-user-directory`. Migration `202611290004`. | analyze/lint clean; SQL inspection | **No** — **cannot verify live Realtime delivery or RLS on a real project**; `supabase_realtime` must be applied; `postgres_changes` requires publication + `select` RLS + project Realtime enabled + role scope. See §Realtime. |
| Critical | Investigate Google Safe Browsing flag | `apps/web/next.config.ts` security headers; no injected content; HTTPS; no phishing copy. | lint/typecheck | **No** — **cannot inspect Google Search Console / Safe Browsing API / hosting**; cannot clear a flag. See §SafeBrowsing. |
| High | Show new, acknowledged, assigned, resolved separately | Web `LiveCommandCenter` buckets **`new`/`acknowledged`/`assigned`/`resolved`** + counts + `all`, separate from `active`. `incident_assignments.status`. | lint/typecheck | partial — UI logic; not verified against live data. |
| High | Notification acknowledgement + failure monitoring | migration `202611290004`: `notification_outbox.acknowledged_at`, `acknowledged_by`, `last_attempt_at`; `public.acknowledge_notification(uuid)` (security definer, `auth.uid()`); `notification_outbox_failures` view; `public.notification_delivery_health()`; indexes; dispatch-push records attempts; `notification_outbox` realtime. | SQL inspection | **No** — not applied; no UI wired; **not proving delivery**; SMS/FCM callbacks not wired. |

## CRITICAL 1 — FCM dispatch & stuck alerts (root cause + fix; honest)
**Found defect:** `dispatch-push-notifications` processed **only** `outbox_ids` passed in; empty ⇒ `{processed:0}`; **no sweep/retry of stuck `queued`** `notification_outbox` `channel='fcm_push'` rows; `start-emergency`/`station-checkin` call it with collected ids, and any row whose dispatch call failed stayed `queued`. **Fix:** optional `outbox_ids`; if **omitted/empty, sweep `queued` `fcm_push`** (`created_at`, limit 50); only `queued`; idempotent-ish; `attempt_count`,`last_attempt_at`,`last_error`,`provider_status`; `UNREGISTERED`/`INVALID_ARGUMENT`→`is_active=false`. **SMS `dispatch-notifications` `.not("channel","eq","fcm_push")`.** 

**Seven stuck alerts:** I cannot see your DB. Inspect (read-only):
```sql
select id,status,channel,event_type,attempt_count,last_error,provider_status,created_at,sent_at,acknowledged_at
from public.notification_outbox
where status='queued' and channel='fcm_push' order by created_at asc;   -- expect ~7
select public.notification_delivery_health();                           -- queued_fcm_push / stuck_queued_older_than_15m
```
**Unblock + retry (after `FCM_SERVICE_ACCOUNT_JSON` is set + function deployed + device registered):** call `dispatch-push-notifications` `POST` `{"outbox_ids":[...7 ids...]}` **or** `{}` to sweep, headers `apikey` and `x-hernet-internal-key: <service-role>`; do not send an Authorization header for the internal FCM dispatcher. **Schedule sweep** (Supabase Cron `pg_cron`/external scheduler → `dispatch-push-notifications` `{}`, `verify_jwt=false`, protected by `x-hernet-internal-key` using the server-only service-role key). **Not applied here.**
**Required runtime config (server-only; never print):** `FCM_SERVICE_ACCOUNT_JSON`, `FCM_PROJECT_ID`, `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`; function deployed; `apps/mobile/google-services.json`; `in.gensolutions.her_net`; `POST_NOTIFICATIONS`; `device_push_tokens` active; `emergency_contacts.contact_user_id` linked; `notification_outbox.channel='fcm_push'`. **FCM acceptance ≠ delivered. Not claimed working.** `firebase_messaging` 17.1.0 uses `getToken`/`onTokenRefresh`, **not** `onRegistered` (FID) — verified. SMS/Twilio separate; `dispatch-notifications` not scheduled.

## CRITICAL 3 — Police dashboard Realtime + RLS (inspected; cannot verify live)
**Realtime:** `LiveCommandCenter` `supabase.channel(...).on("postgres_changes",...).subscribe` + `scheduleRefresh`. `supabase_realtime` publication previously lacked `responder_offers`. **Migration adds `responder_offers` + `notification_outbox`.** Others published. 
**Verify on real project (read-only + runtime):**
```sql
select pubname,schemaname,tablename from pg_publication_tables where pubname='supabase_realtime' order by tablename;
select relname, relrowsecurity from pg_class where relnamespace='public'::regnamespace and relname in
  ('emergency_sessions','incident_assignments','incident_events','admin_audit_logs','responder_offers','notification_outbox','admin_memberships','incident_location_access');
select schemaname,tablename,policyname,permissive,roles,cmd,qual,with_check from pg_policies order by schemaname,tablename,policyname;
```
**RLS** owner/admin scoped; `notification_outbox` revoked clients; `admin_*` super-admin; `private.is_super_admin/has_station_access`; Realtime respects `select` RLS. Web server uses publishable key + user session, **no service-role client**. **Cannot confirm** live delivery, project Realtime enabled, role, or `proxy` on target without a running project + migration applied. **"connected/reconnecting" ≠ RLS correctness.**

## CRITICAL 4 — Google Safe Browsing (cannot inspect; runbook; cannot clear flag)
**Cannot** access Google Search Console / Safe Browsing / hosting. Repo is a legitimate Next.js app; no phishing/credential-harvesting/redirects/malware/injected scripts; HTTPS; **added security headers** (`nosniff`, `X-Frame-Options DENY`, `Referrer-Policy`, `HSTS`, `Permissions-Policy`, no `X-Powered-By`). **Not claiming flag removed.** 
**Runbook:** Google Search Console → Security & Manual Actions; `https://transparencyreport.google.com/safe-browsing/search`; verify domain + DNS; check deployed URL + no compromised injected content + no external suspicious scripts/iframes + no redirect; review recent `apps/web` commits; `npm audit`; request review after fixing. **Not a guarantee.** No production changes.

## HIGH 5 — New / acknowledged / assigned / resolved separately
`Incident.status` (`active`/`responder_assigned`/`resolved`/`cancelled`) + `incident_assignments.status` (`assigned`/`acknowledged`/`resolved`/`cancelled`). Buckets `new`,`acknowledged`,`assigned`,`resolved`. 

## HIGH 6 — Notification acknowledgement + failure monitoring
`acknowledged_at`,`acknowledged_by`,`last_attempt_at`; `acknowledge_notification(uuid)`; `notification_outbox_failures`; `notification_delivery_health()`. **Failure monitoring =** `status=failed`,`provider_status`,`attempt_count`,`last_error`,`last_attempt_at`,`channel`,`event_type`,`notification_outbox_failures`,`notification_delivery_health`. **Acknowledgement =** `acknowledged_at`. Call `supabase.rpc('acknowledge_notification',{p_notification_id:'<id>'})`. **No web/mobile ack UI yet; not verified.** "sent"≠"acknowledged"; FCM acceptance≠read. **No SMS/FCM provider callbacks wired.**

## Validation (no local build; honest)
`flutter analyze` No issues · `flutter test` 1/1 · `npm run lint` 0 · `npx tsc --noEmit` ✓. **Not run:** `flutter build apk`, `next build`, `supabase db push`, `supabase functions deploy`, live FCM/Twilio, live Realtime, RLS against real DB, Google Safe Browsing check, Vercel. No secrets printed. No production changes. **Committed on `Shriram`, not pushed, `main`/`Agent` untouched.**
