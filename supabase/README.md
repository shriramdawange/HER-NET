# Supabase backend

HER-NET's Flutter client and police web console use the same Supabase project. See [the police dashboard operations guide](../docs/ADMIN_DASHBOARD.md) for role provisioning and access boundaries.

Server-side credentials (service-role or Supabase secret keys) belong only in Edge Function secrets. Never commit them or expose them to Flutter/web clients.
