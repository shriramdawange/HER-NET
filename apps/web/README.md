# HER-NET Police Command Console

Next.js web application for super-admin and police-station operations. It shares authentication, database tables and live events with the HER-NET Flutter app.

## Run locally

From this folder, install dependencies, copy `.env.example` to `.env.local`, then set the HER-NET Supabase URL and publishable key. Run `npm run dev` and open `http://localhost:3000/login`.

The console has no public sign-up. Provision the first super-admin using the owner-only SQL bootstrap in `docs/ADMIN_DASHBOARD.md`. Once signed in, the super-admin can grant station-scoped police-admin and police-officer memberships.

## Hosting

Import the `shriramdawange/HER-NET` repository into Vercel and set the Root Directory to `apps/web`. Add only `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` as browser-facing environment variables. Do not add the Supabase service-role/secret key to this app.

The admin account directory is read through the `admin-user-directory` Supabase Edge Function, where super-admin status is checked server-side.

## Maps

The pilot uses OpenStreetMap's community tile service for the background map. Review the current tile usage policy and select a suitable commercial/provider or self-hosted tile service before production or high-volume use.
