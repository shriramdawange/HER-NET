# HER-NET

### People Around. Safety Within.

**A connected safety and emergency-coordination network built around people, trusted relationships, informed response and privacy.**

HER-NET is a women's safety and community emergency-response platform. Its central idea is simple: **when someone needs help, they should not have to coordinate the entire response alone.** HER-NET brings the person asking for help, their trusted people, approved community responders and authorised station personnel into one coordinated Emergency Session.

It combines a Flutter mobile app with a role-based police operations console and a shared backend. The product is being developed as a controlled MVP and pilot foundation, with a long-term goal of making safety support more connected, location-aware, accountable and accessible.

> **Important:** HER-NET is an independent development project. It is not an official police or government application, a certified emergency service, or a replacement for emergency calling. It does not currently dispatch police or guarantee that an alert will be delivered or answered. In India, call **112** for immediate emergency assistance.

---

## Contents

- [The idea](#the-idea)
- [Why HER-NET should exist](#why-her-net-should-exist)
- [Our vision, mission and motivation](#our-vision-mission-and-motivation)
- [The problem we are trying to solve](#the-problem-we-are-trying-to-solve)
- [The HER-NET approach](#the-her-net-approach)
- [Who HER-NET is for](#who-her-net-is-for)
- [How the network works](#how-the-network-works)
- [Product experience and capabilities](#product-experience-and-capabilities)
- [The intelligence layer](#the-intelligence-layer)
- [Privacy, consent and trust](#privacy-consent-and-trust)
- [What makes the idea different](#what-makes-the-idea-different)
- [Current product status](#current-product-status)
- [Roadmap and long-term direction](#roadmap-and-long-term-direction)
- [How we measure impact](#how-we-measure-impact)
- [Technology and architecture](#technology-and-architecture)
- [Repository structure](#repository-structure)
- [Getting started](#getting-started)
- [Contributing](#contributing)
- [Data sources and acknowledgements](#data-sources-and-acknowledgements)

---

## The idea

HER-NET is intended to be more than an SOS button.

An SOS button can start an alert. A useful safety network must also help organise what happens next: who has been informed, who is able to help, whether a responder has accepted, whether location sharing has been authorised, which station is responsible for an assigned incident, and whether the incident has been acknowledged or resolved.

HER-NET is built around a single concept: the **Emergency Session**.

An Emergency Session is the shared incident record that connects the help request with the people and authorised roles involved in responding. It gives the process a timeline and clear states instead of leaving each person with a different call, message or partial update.

The network is designed to connect four layers:

1. **The person seeking help** — the person who starts and controls the emergency session.
2. **The Safety Circle** — trusted contacts chosen by that person.
3. **The responder network** — separate HER-NET accounts that have been reviewed and approved before they can receive responder offers.
4. **The authorised operations layer** — super-admin and station-scoped police-console users who can review, assign, acknowledge and resolve incidents within their permissions.

The purpose is coordination with clear boundaries—not uncontrolled access to people's location or an unverified promise of emergency response.

## Why HER-NET should exist

A person facing a safety concern may have to make several decisions at once: call someone, explain where they are, share their location, find someone nearby and keep track of who is responding. Their trusted people may be worried but lack a common picture of what is happening. Potential helpers may not know whether help is already on the way. An organisation may not have a shared, auditable incident record.

HER-NET is motivated by that coordination gap.

We believe the experience of asking for help should be designed around the person, not around a collection of disconnected features. The goal is to reduce avoidable confusion and make each step understandable:

- A clear way to start an emergency session.
- A trusted network chosen by the person using the app.
- A controlled process for offering help to approved responders.
- Location sharing that requires the right authorisation.
- A common incident record for permitted operations users.
- Clear status and acknowledgement rather than silent assumptions.
- A foundation that can be tested with real partners before any wider rollout.

This is a product motivation and design goal, not a claim that the current MVP can guarantee safety or replace emergency services.

## Our vision, mission and motivation

### Vision

**A world where asking for help connects people to a trusted, coordinated support network—without taking away their privacy, dignity or control.**

We want safety technology to feel dependable and human. It should make it easier for people to reach their chosen support network, help approved responders understand how to assist, and give authorised operators a responsible way to coordinate incidents.

### Mission

Build and validate a privacy-first safety and emergency-coordination platform that connects:

- people who need assistance;
- trusted family members, friends and contacts;
- screened and approved community responders;
- authorised station personnel and administrators; and
- useful, carefully verified location intelligence.

### Our motivation

- **People before technology:** the app should support the person, not make them manage a complicated system during a stressful moment.
- **Connection over isolation:** a request for help should be able to reach a chosen network rather than depend on a single point of contact.
- **Coordination over noise:** everyone with permission should be able to understand the incident's current state.
- **Privacy over surveillance:** location and sensitive information must be shared only for a clear purpose and under defined permissions.
- **Trust over open access:** responders and police-console users need role-based approval; a public signup must never grant emergency authority.
- **Honesty over false assurance:** a queued alert, provider acceptance, an operator acknowledgement and a person actually receiving help are different events. HER-NET must represent them accurately.

## The problem we are trying to solve

HER-NET is designed around several connected problems.

| Challenge | Why it matters | HER-NET's intended response |
|---|---|---|
| Emergency communication is fragmented | Different people can receive partial information and lose track of updates | A common Emergency Session and timeline |
| Trusted contacts may not know the status | A contact may not know whether the alert was sent, acknowledged or superseded | Safety Circle notifications and delivery/acknowledgement visibility where configured |
| Nearby help is difficult to coordinate | Potential helpers need a controlled way to receive and accept an offer | Approved responder matching and an Accept & Help flow |
| Exact location is sensitive | Sharing a person's precise location too early can create risk | Approximate responder distance first; exact location only through the authorised consent flow |
| Responsibilities can be unclear | Incidents may be left without a known station assignment or status | Station-scoped console, assignment, acknowledgement and resolution states |
| Location data can be incomplete | A map point is not proof of an official, staffed or available police station | Separate mapped candidates from officially sourced and verified station records |

The problem is not solved merely by collecting more data. It requires careful permission design, reliable delivery, clear operating procedures, trusted partners and validation under realistic conditions.

## The HER-NET approach

HER-NET is built on a few product principles.

### 1. One incident, one shared timeline

The Emergency Session is the centre of the workflow. The aim is to keep the incident's state, assignments and events connected rather than scattered across unrelated screens.

### 2. A person chooses their trusted network

The Safety Circle is based on contacts selected by the user. Where a contact is linked to a HER-NET account, the platform can address that account for in-app push delivery. Phone-only contacts require a separately configured messaging provider such as SMS.

### 3. Responders are not anonymous, unrestricted users

Responder status is held separately from ordinary profile data. A user cannot approve themselves through a profile setting. The responder workflow is intended for distinct accounts that have been reviewed and approved by an authorised operator.

### 4. Location access is progressive and consent-based

A responder offer can communicate approximate distance. Exact emergency coordinates are protected by a separate permission process: the responder must be authenticated, approved and associated with the accepted offer; the person requesting help must then explicitly approve location access. Access can be rejected or revoked.

### 5. Operations access is scoped

Super-admins have platform-wide administrative responsibilities. Police admins and officers have station-scoped incident access. A station user should not automatically see every incident in the platform.

### 6. The interface must tell the truth

HER-NET distinguishes an alert being queued, a provider accepting a message, a recipient acknowledging it, a responder accepting an offer and an operator acknowledging an assignment. None of these states should be presented as proof of a different state.

---

## Who HER-NET is for

### People using HER-NET

People who want a practical way to reach trusted contacts and, where available, approved responders during a safety concern. The person using the app remains central to the session and its sensitive permissions.

### Trusted contacts — the Safety Circle

Family members, friends or other people selected by the user. They are part of the user's chosen support network. In-app push depends on a linked HER-NET account and active device token; phone-only notification requires a configured SMS provider.

### Approved community responders

People using a separate HER-NET account who have passed the platform's operator approval process. They can receive an offer and choose whether to accept it. They do not receive exact location simply because they are nearby or have responder availability enabled.

### Police-station personnel

Authorised station members who can view incidents explicitly assigned to their station and act within their role. They can acknowledge or resolve station assignments. Their account must be provisioned by a super-admin.

### Super-admins and platform operators

Responsible for onboarding and access control, reviewing responder applications, maintaining the station directory, assigning incidents, monitoring operational records and inspecting audit activity.

---

## How the network works

The following is the intended end-to-end coordination journey. Some provider and field operations still need configuration and validation before this can be treated as an operational emergency workflow.

### 1. Set up a Safety Circle

A user creates an account and adds trusted contacts. Contacts can be stored with a name, phone number and relationship. A linked HER-NET account enables in-app account-based push delivery.

### 2. Start an Emergency Session

The user starts an SOS flow from the mobile app. The backend creates an emergency session, records an incident event and prepares notification-outbox records for eligible contacts. The session can include the available location information.

### 3. Notify and coordinate

The notification service processes eligible push messages for registered HER-NET devices. Delivery status is tracked separately from user acknowledgement. SMS is a separate integration and must not be assumed active unless its provider and credentials have been configured and tested.

### 4. Offer help to approved responders

The backend looks for distinct, approved responders who have enabled availability and have sufficiently recent location information. Offers can be made in distance stages. The responder sees approximate distance, not unrestricted exact location.

### 5. Accept & Help

A responder may accept an offer. The backend guards against multiple responders claiming the same incident. Acceptance alone does not grant exact-location access.

### 6. Request and grant location access

The responder requests access through the location-consent workflow. The user can approve, reject or revoke the request. Exact location is returned only when the relevant authentication, approval, accepted-offer and ownership conditions are satisfied.

### 7. Coordinate through the police console

The super-admin can review an incident and assign it to a verified station record. An authorised station member can see the incident within that station's scope, acknowledge the assignment and mark it resolved when appropriate. Actions are recorded in the incident/audit trail.

### 8. Close and review

The user's emergency session can be closed through the authorised close workflow. The incident timeline and relevant operational records provide a basis for review and future process improvement.

**A key operating distinction:** HER-NET's current police console is an incident-coordination workspace. It is not integrated with a police computer-aided dispatch system or a government control room, and it does not automatically dispatch officers.

---

## Product experience and capabilities

### Mobile application — Flutter

The mobile app is the person's main safety interface. Current product areas include:

- Email/password authentication and user profile.
- Safety Circle contact management.
- SOS initiation and Emergency Session creation.
- Foreground emergency-location updates.
- Responder availability and pending responder offers.
- Accept & Help flow for approved responders.
- Consent-based incident location access.
- Police-station directory and station-arrival visit history.
- Nearby station map with distinct verified and unverified markers.
- Push-token registration and notification handling on supported Android devices.

The product should stay focused during a stressful moment: clear actions, readable status, restrained prompts and minimal unnecessary steps.

### Police operations console — Next.js

The web console is a separate interface but uses the same Supabase project and incident data as the mobile app. It is designed for authorised users, not public signup.

Current areas include:

- Role-aware login and protected dashboard access.
- New, acknowledged, assigned and resolved incident buckets.
- Live incident list and map context.
- Station assignment and reassignment for super-admins.
- Station-member acknowledgement and resolution actions.
- Responder verification review.
- User/staff access provisioning.
- Police-station directory management.
- Notification delivery and acknowledgement monitoring.
- Audit trail for administrative activity.
- Realtime updates with a refresh fallback.

### Backend and coordination services — Supabase

The shared backend provides:

- Authentication and user identity.
- Postgres records for profiles, emergency sessions, contacts, responder presence/offers, assignments, events and notification outbox.
- Row Level Security (RLS) for owner, responder and station-scoped access.
- Edge Functions for sensitive workflows and server-side integrations.
- Realtime publication for selected incident and operational tables.
- Private evidence metadata/storage foundations for future evidence workflows.
- Server-side use of privileged service credentials only.

### Notification and acknowledgement model

Notifications are a critical dependency, so their states are intentionally separate:

- **Queued:** a message is prepared for dispatch.
- **Provider accepted:** the external provider accepted the request.
- **Delivered/displayed:** a recipient device or provider reports an appropriate delivery state, where supported.
- **Acknowledged:** an intended recipient or authorised operator explicitly acknowledges the notification.

Provider acceptance is not proof that someone saw or read a message. Actual device delivery needs correctly configured provider credentials, registered devices, network access and controlled end-to-end testing.

---

## The intelligence layer

HER-NET's intelligence layer is intended to make the platform more context-aware. It starts with useful, transparent location information—not speculative claims about police availability.

### Maharashtra police-station discovery

The project uses OpenStreetMap (OSM) as a discovery source for mapped police-related facilities. The Maharashtra Overpass query looks for `amenity=police` objects and returns nodes, ways and relations with available tags and coordinates.

OSM is community-maintained. It can contain unnamed, incomplete, outdated, duplicate-in-the-real-world or incorrectly tagged locations. A mapped point is **not** proof that the facility is an official, staffed or currently available police station.

HER-NET therefore stores imported OSM points in a separate `police_station_candidates` table. They remain unverified candidates and cannot be used for station assignment, responder routing or station-arrival detection.

### Verified station directory

The `police_stations` table is the separate operational directory. A super-admin must check the station name and coordinates against an authoritative police/government source, enter that source reference and explicitly verify/activate the record. New records start pending and inactive.

Only verified and active records are intended for HER-NET's station workflows.

### Nearby station experience

The mobile Police Stations page can show:

- the user's current location, when they choose to locate;
- verified active station markers;
- OSM discovery candidates in a visibly different style;
- distance-sorted lists when a current GPS position is available; and
- source/verification context so a user can tell what is confirmed and what is not.

The super-admin directory can show station-record counts, mapped candidate coverage and the number of HER-NET incidents assigned/acknowledged at each station.

### What the intelligence layer does not claim

It is not currently:

- a live police officer GPS or patrol tracking system;
- a duty roster or station-open/closed feed;
- a real-time station staffing or availability indicator;
- a police CAD or control-room integration;
- a response-time prediction engine; or
- an automatic guarantee that a nearby station will respond.

Those capabilities require authoritative data, formal partnerships, operational processes, secure integrations and real-world validation. HER-NET must not manufacture or infer them from map data.

Read [Maharashtra police-station data and intelligence layer](docs/MAHARASHTRA_POLICE_STATION_DATA.md) for the import and verification workflow.

---

## Privacy, consent and trust

Safety software handles information that can put people at risk if it is exposed or misused. Privacy and access control are core product requirements—not optional settings.

### Non-negotiable principles

- **No public police signup:** police-console access is provisioned through authorised administration.
- **No self-approved responders:** responder approval is stored separately and controlled by operators.
- **No unrestricted exact location:** exact incident location requires the defined accepted-offer and explicit-consent process.
- **No client-side service-role credentials:** privileged Supabase keys remain server-side.
- **Owner and station scoping:** users and station members only access records permitted by the relevant RLS and role rules.
- **Private emergency records:** notification outbox and sensitive administrative data are not open public data.
- **Explicit opt-in for station-arrival tracking:** the user controls this feature.
- **Minimal notification content:** messages should not leak unnecessary location, phone or other sensitive information.
- **Auditability:** role grants, station assignments and other privileged actions should be traceable.
- **Honest status:** the interface must not imply delivery, acknowledgement or dispatch when only an earlier step has occurred.

### Data minimisation

Collect only the data required for the selected workflow. Use approximate distance where exact coordinates are not yet authorised. Keep evidence private. Define retention and deletion rules before a public pilot. Any future camera, microphone, recording, background-location or evidence feature must be introduced with explicit consent, a clear purpose, platform permissions and appropriate safeguards.

### Responsible use

HER-NET must never be used to track someone without their knowledge, impersonate an official authority, create fake station records, expose emergency information, or encourage unverified people to intervene in unsafe situations.

For the full engineering checklist, see [Safety and Privacy](docs/SAFETY_AND_PRIVACY.md).

---

## What makes the idea different

HER-NET's differentiation is the way the pieces are intended to work together:

1. **A network, not just an alarm.** The product connects a user, trusted contacts, approved responders and authorised operations roles around one incident.
2. **A single Emergency Session.** Incident state, offers, assignments and events are designed to stay connected.
3. **Privacy-first response.** Approximate distance and explicit location consent create a deliberate boundary between finding a potential helper and disclosing exact location.
4. **Human approval and accountability.** Responders and console users have role-based trust controls rather than unrestricted access.
5. **Shared mobile and operations workflow.** The mobile app and police console work on the same backend and incident model.
6. **Grounded location intelligence.** Community-mapped points are useful for discovery, but are visibly separated from verified operational station records.
7. **Truthful operational states.** Alert queueing, provider acceptance, acknowledgement and incident resolution are represented as different things.

The long-term value is not a large list of features. It is a trustworthy and testable coordination workflow.

## Current product status

**Status: controlled MVP / pilot foundation — not production-ready for emergency reliance.**

The repository currently contains the Flutter client, Next.js police console, Supabase schema and Edge Functions, responder and consent workflows, incident coordination views, notification monitoring code and the Maharashtra OSM discovery workflow.

As of the current repository state:

- The police station operational directory has no verified station records.
- The OSM candidate table and protected importer are available, but the Maharashtra import still needs to be run and its results reviewed.
- FCM dispatch code exists, but production credentials, device configuration and real-device delivery must be verified before claiming dependable delivery.
- Phone-only SMS delivery requires its provider configuration and delivery testing.
- Station-arrival monitoring in the mobile MVP is foreground-only.
- The police console does not have official police control-room/CAD integration.
- The project has not completed the independent security, privacy, legal and field-validation work required for a public emergency service.

Do not describe HER-NET as officially partnered, police-operated, fully staffed, live-dispatch enabled or capable of guaranteeing a response unless those facts become true through formal agreements and validated operations.

The current implementation and remaining work are tracked in:

- [Implementation status](docs/IMPLEMENTATION_STATUS.md)
- [Roadmap](docs/ROADMAP.md)
- [Police console operations](docs/ADMIN_DASHBOARD.md)
- [Safety and privacy](docs/SAFETY_AND_PRIVACY.md)

## Roadmap and long-term direction

The roadmap is staged. Reliability and trust come before expansion.

### Phase 1 — Make the core workflow dependable

- Complete provider-backed push/SMS configuration, receipts, retries and failure handling.
- Validate the complete SOS-to-device flow on real devices.
- Test contact acknowledgement and escalation behaviour.
- Complete responder onboarding, screening and operator approval procedures.
- Validate duplicate prevention, cancellation, resolution and incident ownership.
- Test location accuracy, battery consumption, weak connectivity and permission denial.
- Populate the station directory only from authoritative sources.

### Phase 2 — Improve coordination and incident support

- Improve incident timeline, notification acknowledgement and operational monitoring.
- Formalise station assignment and escalation procedures with authorised partners.
- Introduce an evidence workflow with explicit consent, private encrypted storage, access audit and retention controls.
- Evaluate voice communication and other in-session support features.
- Improve accessibility, localisation and usability under stress.

### Phase 3 — Prepare for a controlled field pilot

- Obtain formal partner agreements and operating procedures.
- Complete an independent security review and penetration test.
- Complete legal and privacy assessment for the intended operating regions.
- Validate responder identity, screening, training and ongoing approval.
- Run simulated drills and controlled field tests.
- Establish clear ownership, support, incident review and escalation responsibilities.
- Define service-level objectives and publish only measured, defensible performance claims.

### Phase 4 — Scale responsibly

Only after pilot evidence supports it, evaluate:

- additional cities and districts;
- expanded authoritative station coverage;
- approved responder organisations and community partners;
- background-location/geofencing with appropriate platform and consent safeguards;
- additional communication channels;
- deeper operational integrations; and
- more advanced geospatial analytics.

Every expansion should be gated by safety, privacy, reliability and partner readiness—not by feature count.

---

## How we measure impact

HER-NET should be evaluated through controlled tests and authorised pilots. These are proposed measures, not current performance claims.

| Area | What to measure |
|---|---|
| Alert reliability | Percentage of eligible alerts accepted by the provider and confirmed delivered where receipt data is available |
| Contact coordination | Time from incident creation to contact acknowledgement |
| Responder coordination | Time to first eligible offer, acceptance rate and duplicate-claim prevention |
| Location privacy | Consent granted/rejected/revoked outcomes and unauthorised-access test results |
| Station workflow | Time from station assignment to operator acknowledgement and resolution |
| Data quality | Percentage of station records with authoritative source, verified coordinates and recent review |
| Usability | Time to complete critical actions, task success, accessibility issues and user feedback |
| Reliability | Crash rate, failed requests, offline behaviour, battery usage and recovery after network loss |
| Trust | User understanding of who can see information, why it is shared and how to revoke access |

A successful pilot is not simply one where the app runs. It is one where people understand the system, the system behaves predictably under failure, access remains controlled and partner responsibilities are clear.

## Technology and architecture

HER-NET uses a shared backend so the mobile app and operations console work with one incident model.

| Layer | Technology | Responsibility |
|---|---|---|
| Mobile | Flutter / Dart | User, Safety Circle, responder and station-directory experience |
| Web console | Next.js, React, TypeScript | Super-admin and station-scoped operations |
| Backend | Supabase Auth | Account identity and sessions |
| Database | Supabase Postgres | Emergency sessions, contacts, responders, assignments, station records and audit events |
| Access control | Postgres RLS and private helper functions | Owner, responder, super-admin and station-scoped permissions |
| Server workflows | Supabase Edge Functions / Deno | SOS, responder acceptance, location consent, station check-in and dispatch |
| Realtime | Supabase Realtime | Incident and operational updates within database permissions |
| Push | Firebase Cloud Messaging | Push to supported HER-NET app installations with registered device tokens |
| Maps and discovery | OpenStreetMap / Overpass | Map tiles and discovery of candidate police facilities |

### High-level architecture

```text
                 HER-NET MOBILE APP
              User / Safety Circle / Responder
                           |
                           v
                 SUPABASE AUTHENTICATION
                           |
                           v
                 SHARED EMERGENCY SESSION
                           |
             +-------------+-------------+
             |             |             |
             v             v             v
        CONTACTS       RESPONDERS     LOCATION
        & OUTBOX       & OFFERS       CONSENT
             |             |             |
             +-------------+-------------+
                           |
                           v
                    INCIDENT EVENTS
                           |
              +------------+------------+
              |                         |
              v                         v
       NOTIFICATION SERVICES      POLICE CONSOLE
       FCM / configured SMS       Super-admin / station roles
                                        |
                                        v
                              ASSIGN / ACKNOWLEDGE /
                                   RESOLVE
```

### Security architecture

- Supabase service-role/secret keys are used only in server-side functions.
- Browser and mobile applications use publishable client credentials with RLS.
- Edge Functions authenticate callers and re-check sensitive permissions.
- Responder approval is separate from user-editable profile metadata.
- Exact location access is guarded by the accepted-offer and explicit-consent workflow.
- Station users are scoped through administrative membership and incident assignment.
- Administrative and incident events provide an audit trail.

For deeper implementation detail, see [Architecture](docs/ARCHITECTURE.md) and [Repository Audit](docs/REPOSITORY_AUDIT.md).

## Repository structure

```text
HER-NET/
├── apps/
│   ├── mobile/                 # Flutter Android application
│   └── web/                    # Next.js police operations console
├── supabase/
│   ├── functions/              # Authenticated Edge Functions
│   ├── migrations/             # Database schema and policies
│   └── config.toml             # Function JWT configuration
├── docs/
│   ├── ARCHITECTURE.md
│   ├── ADMIN_DASHBOARD.md
│   ├── SAFETY_AND_PRIVACY.md
│   ├── IMPLEMENTATION_STATUS.md
│   ├── ROADMAP.md
│   └── MAHARASHTRA_POLICE_STATION_DATA.md
└── .github/
    └── workflows/              # Flutter and web CI
```

## Getting started

### Requirements

- Git
- Flutter SDK compatible with the Dart constraint in `apps/mobile/pubspec.yaml`
- Android SDK and Android Studio tooling for Android development
- Node.js 22 or the version specified by the repository's CI
- A Supabase project
- A Firebase project for Android push testing

Docker is not required for the documented workflow. The project uses a hosted Supabase backend.

### Run the mobile app

From PowerShell:

```powershell
cd apps\mobile
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
```

Generate the native Android project when required by local setup and keep the Android application ID aligned with the Firebase registration: `in.gensolutions.her_net`. Place the Firebase client configuration in the expected Android location. Never place Firebase service-account JSON in the mobile app.

### Run the web console

```powershell
cd apps\web
Copy-Item .env.example .env.local
npm install
npm run dev
```

Set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` in `.env.local`. Open `http://localhost:3000/login`.

The first super-admin must be provisioned through the owner-controlled process documented in [Police Console Operations](docs/ADMIN_DASHBOARD.md). There is no public police signup or role selector.

### Backend setup

Apply migrations and deploy Edge Functions only against the intended Supabase project after checking migration history and configuration. Configure provider credentials as server-side Edge Function secrets. Never put service-role keys, FCM service-account private keys or dispatch secrets in Flutter, browser variables or source control.

See [Local Setup](docs/LOCAL_SETUP.md) and [Supabase README](supabase/README.md) for detailed steps.

### Development checks

```powershell
# Mobile
cd apps\mobile
dart format lib test
flutter analyze
flutter test

# Web
cd apps\web
npm run lint
npx tsc --noEmit
```

CI workflows also validate the web application and build the Android debug APK.

---

## Contributing

HER-NET is a safety-focused project. Contributions should improve reliability, privacy, accessibility, usability or operational clarity.

Before opening a change:

1. Read the relevant architecture, safety and privacy documentation.
2. Keep sensitive workflows server-authorised and protected by RLS.
3. Do not add a privileged role, responder approval or location permission through editable client metadata.
4. Do not add real personal location trails, emergency evidence or secrets to test fixtures or commits.
5. Keep OSM discovery candidates separate from officially verified station records.
6. Make notification and dispatch status explicit; do not equate provider acceptance with a person receiving help.
7. Add tests and update the implementation status/roadmap when behaviour changes.

For a safety-critical change, explain the threat or failure mode it addresses, how permissions are enforced, and how it was tested.

## Data sources and acknowledgements

### OpenStreetMap

HER-NET uses OpenStreetMap data for map context and police-facility discovery. OSM is a community-maintained resource and is not an official police directory.

Please retain attribution:

**© OpenStreetMap contributors**

OpenStreetMap data is available under the Open Database License (ODbL). Review the licence terms and attribution requirements when using or redistributing derived data. See [OpenStreetMap Copyright and Licence](https://www.openstreetmap.org/copyright).

### Official station verification

OSM candidates must be checked against authoritative Maharashtra Police or government sources before being entered into HER-NET's verified operational directory. A map point or aggregate station count is not enough to verify an individual station.

### Emergency assistance in India

For immediate emergency assistance in India, call **112**. HER-NET is not a replacement for that service.

---

## The commitment

**HER-NET exists to connect people, not to watch them. To coordinate help, not to promise what it cannot deliver. To make safety more understandable, more accountable and more human.**

**People Around. Safety Within.**
