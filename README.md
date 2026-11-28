# HER-NET

**People Around. Safety Within.**

HER-NET is a Flutter-based women's safety and community emergency response platform. It is designed around one coordinated emergency session that connects a person requesting help, trusted contacts, approved responders and authorized authorities.

> This repository is an MVP foundation, not a certified emergency service. Police integration, SMS/push delivery, background geofencing, identity verification, recording and evidence retention require jurisdiction-specific partners, permissions, security review and operational testing before real-world use.

## Product principles

- One emergency, one session, multiple authorized participants.
- A nearby responder sees only a coarse alert until they accept and are authorized.
- Exact location and private evidence are never broadcast to all nearby users.
- Responders are an additional help layer, never a replacement for police or emergency services.
- Station-arrival notifications are separate from SOS: when a user reaches a verified police station geofence, HER-NET can record the visit and create contact notification events according to the user's consent and settings.

## Planned capabilities

- Email/password authentication and user profile
- Safety circle / trusted contacts
- Shake/tap SOS entry point and emergency-session flow
- Live location updates while an incident is active
- Verified, opt-in responder presence and staged nearby alerts
- Accept & Help workflow with exact-location authorization
- Police station directory and arrival/departure visit events
- Incident timeline, notification outbox and secure evidence metadata
- Role-aware dashboards and audit events
- Supabase Auth, Postgres, RLS, Realtime, Edge Functions and private Storage buckets

## Repository branches

- `main`: stable integration branch
- `Shriram`: founder/owner development branch
- `Agent`: AI implementation branch

Work on `Agent` first, review it, then merge to `Shriram` and promote tested releases to `main`.

## Project layout

```
apps/mobile/          Flutter application
supabase/migrations/  Database schema and RLS
supabase/functions/   Authenticated Edge Functions
docs/                 Architecture, safety and release checklists
.github/workflows/    Flutter CI
```

## Local setup

1. Install the current stable Flutter SDK and Android Studio / Android SDK.
2. Copy `.env.example` to `.env` and add your Supabase project URL and publishable key.
3. From `apps/mobile`, run `flutter pub get` and then `flutter run`.
4. Apply the SQL migrations to a dedicated HER-NET Supabase project.
5. Deploy the Edge Functions and configure secrets using the Supabase Dashboard / CLI.

Never commit service-role keys, private API keys, real personal data, police credentials or real incident evidence.

## Safety and implementation status

The first milestone is a controlled MVP with test accounts and simulated emergencies. Do not use it as the sole means of seeking help. In India, users should retain access to official emergency channels such as 112. Do not describe an alert as delivered to police unless a verified, authorized integration confirms delivery.

See `docs/SAFETY_AND_PRIVACY.md`, `docs/ARCHITECTURE.md` and `docs/ROADMAP.md`.
