# HER-NET Police Console

The police/super-admin web console lives in `apps/web`. It shares the existing Supabase Auth, Postgres tables, Edge Functions and Realtime publication with the Flutter app. It is not a second database or a second emergency workflow.

## Roles

- `super_admin`: platform-wide view; assign incidents to police stations; manage station memberships; review responder verification; manage the station directory; inspect audit records.
- `police_admin`: view incidents assigned to their station; acknowledge or resolve assignments; inspect the station audit trail.
- `police_officer`: same incident scope as a station member, without platform-wide administration.
- Ordinary HER-NET accounts are not members of `admin_memberships` and cannot enter the console.

The browser login page intentionally has no public sign-up or admin-role picker. An existing Supabase Auth account must be provisioned by an existing super-admin or the project owner.

## First super-admin bootstrap (project-owner action)

1. Create the first operator account in Supabase Authentication → Users (use an official mailbox).
2. Copy that account's UUID.
3. In the Supabase SQL Editor, run the following after replacing the UUID:

```sql
insert into public.admin_memberships (user_id, role, station_id, is_active)
values ('REPLACE_WITH_AUTH_USER_UUID', 'super_admin', null, true);
```

This initial bootstrap cannot be performed from the public web client. The UI's membership policy prevents an existing user from granting themselves `super_admin`.

After the first super-admin signs in at `/login`, they can provision police administrators and officers against an active police-station record. Revoke access by removing a membership row or setting `is_active = false`.

Police-station records start **pending and inactive**. A super-admin must enter an official source/reference and verify the station before it becomes active. Only verified, active stations can receive assignments, staff memberships or trigger the app's opt-in station-arrival check. Verification and responder approval changes are written to the audit trail.

## Local development

From `apps/web`:

```bash
npm install
cp .env.example .env.local
npm run dev
```

Set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` to the HER-NET project's values. Only the publishable key belongs in the browser. Never add the Supabase service-role/secret key to Next.js environment variables exposed to the client.

The `admin-user-directory` Edge Function is deployed with JWT verification enabled. It validates the caller again and returns a minimal account directory only to active super-admins.

## Realtime and privacy model

The console subscribes to Postgres Changes for emergency sessions, incident assignments, incident events and responder offers. Supabase Realtime applies the underlying table's RLS rules. The existing Flutter client continues to use the same tables and notification flows.

- Super-admins can read all emergency sessions.
- Station members can read only sessions with an explicit `incident_assignments` row for their station.
- Station members can read only the profile display name associated with an assigned incident.
- Exact coordinates are shown only when the caller is authorised to read that incident row.
- Role grants, removals and incident assignment changes are written to `admin_audit_logs`.
- Super-admin responder verification is separate from a user's self-selected responder availability.

Postgres Changes is a straightforward choice for this controlled pilot. Supabase recommends considering private Broadcast channels for larger-scale realtime workloads.

## Current operational boundaries

This console is an incident coordination workspace, not a police computer-aided dispatch (CAD) integration. The HER-NET prototype does not automatically notify a police control room or dispatch officers. A super-admin must assign an incident to a station, and an authorised station member can acknowledge or resolve the assignment. The police station directory must contain verified records before station workflows are useful.

Do not use this pilot for live emergency operations until the police department has authorised access, station coverage/assignment procedures, identity checks, operational ownership, security review and field validation. This console must not be represented as an official police system without a formal partnership.
