# HER-NET architecture

## Core domain

One Emergency Session coordinates identity, Safety Circle, location, incident orchestration, responder discovery, notification outbox, evidence metadata and the audit timeline.

## Flutter client

The initial client provides email/password authentication, SOS initiation, trusted-contact CRUD, pending responder offers and Accept & Help, plus opt-in police-station arrival monitoring while the app is in the foreground.

## Supabase services

- Postgres stores domain records.
- RLS limits personal records to their owner.
- Edge Functions authenticate the caller and use the service-role key server-side only.
- Nearby responder offers contain approximate distance only.
- Exact emergency coordinates are returned by `accept-responder` only after the responder is authenticated, approved and owns the accepted offer.
- `notification_outbox` records intended messages. A delivery provider is not configured in this initial slice.

## Trust boundary

Responder approval is not a user-editable profile field. Approval lives in `responder_verifications`, which has no client write policy.

## Geospatial model

Station and responder distances are computed server-side using Haversine calculations. Replace this with indexed PostGIS geography when the verified station and responder dataset grows.

## Deployment

1. Create a dedicated Supabase project.
2. Apply migrations.
3. Configure Edge Function secrets: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`.
4. Deploy the three functions with JWT verification enabled.
5. Import a verified police station directory.
6. Configure an approved messaging provider before claiming alerts are delivered.
