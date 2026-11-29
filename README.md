# HER-NET

**People Around. Safety Within.**

HER-NET is a Flutter-based women's safety and community emergency response platform. It coordinates a person requesting help, their trusted contacts, approved responders and authorised station personnel through one Emergency Session.

> HER-NET is a development MVP and controlled-pilot prototype, not a certified emergency service. It must not be relied on as the sole means of seeking help. In India, call 112 for immediate assistance.

## Repository branches

- `main` — stable integration branch
- `Shriram` — founder/owner development branch
- `Agent` — AI implementation branch

## Applications

- **Mobile app:** `apps/mobile` — Flutter Android client for users, trusted contacts and responders.
- **Police web console:** `apps/web` — responsive Next.js console for super-admin and station-scoped police roles. It shares the same Supabase project and realtime data with the Flutter app.

## Current implementation

- Flutter email/password authentication and user profiles
- Safety Circle contact management, with linked HER-NET account IDs for in-app push
- SOS emergency-session creation and foreground location updates
- Approved responder matching, offers and Accept & Help flow
- Exact location release only after the responder is authenticated, approved and owns the accepted offer
- Firebase Cloud Messaging Android token registration and secure server-side push-dispatch code
- Opt-in police-station arrival checks against verified, active station records
- Role-scoped police console: super-admin, police admin and police officer
- Live incident queue, incident map, station assignment, acknowledgement and resolution status
- Super-admin user-access, responder-review, police-station directory and audit views
- Supabase RLS, scoped memberships, station assignment policies and audit triggers
- Flutter and web CI workflows

## Important limitations

- The police console is an incident-coordination workspace, **not** a police computer-aided dispatch system. It does not automatically alert a police control room or dispatch officers.
- The first super-admin must be bootstrapped by the project owner. No account receives police/super-admin privileges through public signup.
- The police station directory currently contains no verified station records. Add only officially sourced records; new records start pending/inactive.
- Station-arrival monitoring in the mobile MVP is foreground-only.
- FCM can reach registered HER-NET app devices with active push tokens. Phone-only contacts need a separate SMS provider; SMS delivery is not configured.
- FCM service-account credentials and dispatcher secrets must be configured securely in Supabase Edge Function secrets before push sending is activated.
- No government police data-sharing agreement, official station coverage process, police CAD integration, background geofencing, identity-verification operation or production field validation is configured.
- Shake-to-SOS, recording/evidence upload and background location monitoring remain future work.

See:
- `docs/MAHARASHTRA_POLICE_STATION_DATA.md` — OSM discovery import, verification workflow and station-intelligence boundaries.
- `docs/IMPLEMENTATION_STATUS.md`
- `docs/SAFETY_AND_PRIVACY.md`
- `docs/ROADMAP.md`
- `docs/ADMIN_DASHBOARD.md`

## Local development

### Flutter app

```powershell
cd apps/mobile
flutter create --platforms=android,ios --org com.gensolutions --project-name her_net .
Copy-Item google-services.json android/app/google-services.json
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

The generated Android namespace is `com.gensolutions.her_net` (use `--org com.gensolutions`, because `in` is a reserved Java/Kotlin keyword). Keep the Gradle `applicationId` exactly `in.gensolutions.her_net` to match the existing Firebase registration.

### Police web console

```powershell
cd apps/web
Copy-Item .env.example .env.local
npm install
npm run dev
```

Set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` in `.env.local`. The first-super-admin bootstrap steps are in `docs/ADMIN_DASHBOARD.md`.

Never commit service-role keys, private API credentials, police credentials, personal location trails or real incident evidence. Never expose Supabase service-role credentials to Flutter or browser code.
