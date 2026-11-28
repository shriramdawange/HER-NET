# HER-NET

**People Around. Safety Within.**

HER-NET is a Flutter-based women's safety and community emergency response platform. It coordinates a person requesting help, their trusted contacts, approved responders and authorized authorities through one Emergency Session.

> This is a development MVP foundation, not a certified emergency service. It must not be relied on as the sole means of seeking help. In India, call 112 for immediate assistance.

## Repository branches

- `main` — stable integration branch
- `Shriram` — founder/owner development branch
- `Agent` — AI implementation branch

## Current implementation

- Flutter app with Supabase email/password authentication
- Safety Circle contact management
- SOS incident creation
- Approved responder matching and Accept & Help
- Exact location release only after the responder is authenticated, approved and owns the accepted offer
- Opt-in police-station arrival alert events
- Supabase migration, RLS policies and Edge Function source
- Flutter CI workflow

## Important limitations

- Edge Functions and migrations are source files only until deployed to a dedicated Supabase project.
- The police station directory starts empty and needs verified data.
- Station-arrival monitoring is foreground-only in this MVP.
- Notification events are queued in the database; SMS/push delivery provider is not configured.
- No direct police-control-room integration is configured.
- Shake-to-SOS, recording, evidence upload, live incident tracking, safe close, voice calls and admin dashboards remain unfinished.

See `docs/IMPLEMENTATION_STATUS.md`, `docs/SAFETY_AND_PRIVACY.md` and `docs/ROADMAP.md`.

## Local run

```powershell
cd apps/mobile
flutter create --platforms=android,ios .
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Never commit service-role keys, private API credentials, police credentials, personal location trails or real incident evidence.
