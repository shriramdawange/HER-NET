# Supabase setup

Use a new, dedicated HER-NET project. Do not reuse an existing production database.

1. Create the project in the selected Supabase organization and region.
2. Apply migrations in timestamp order from `supabase/migrations`.
3. Set Edge Function secrets in the Supabase project:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY` (or adapt the function bootstrap to your current publishable-key setup)
   - `SUPABASE_SERVICE_ROLE_KEY` (server only; never put in Flutter or Git)
4. Deploy with JWT verification enabled:
   - `start-emergency`
   - `accept-responder`
   - `station-checkin`
5. Add a verified police station dataset through a controlled admin process.
6. Test with synthetic users and simulated incidents before inviting real users.

## Notifications

The Edge Functions write to `notification_outbox`; a provider worker is not yet configured. A queued row is not a delivered SMS, push notification or police dispatch. Configure and test a provider, retry behavior, delivery receipts and incident escalation before making delivery claims.

## Responder approval

Insert rows into `responder_verifications` with status `approved` only after the external screening and operator approval process. The mobile app cannot approve users.
