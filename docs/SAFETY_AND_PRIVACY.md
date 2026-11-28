# Safety, privacy and operational boundaries

HER-NET handles sensitive location and emergency information. This repository is a controlled MVP foundation only.

## Non-negotiable controls

- Never put Supabase service-role/secret keys in Flutter or a public repository.
- Nearby responders do not receive exact coordinates before authenticated acceptance and approval.
- Do not use editable user metadata for authorization.
- Users cannot self-approve as responders.
- Keep notification outbox records private to server-side functions.
- Keep evidence in a private bucket; do not publish emergency recordings.
- Give users explicit opt-in for police-station arrival tracking.
- Minimize station-arrival notification content and omit exact coordinates from contact messages.

## Police-station arrival

When opted in, the mobile app checks location while it is in the foreground against a verified station directory. A match creates a station visit and outbox events for selected contacts.

In this MVP:
- geofencing is foreground-only;
- the station directory starts empty and requires authoritative data;
- the outbox does not send SMS/push;
- actual delivery needs a provider and verified delivery receipts;
- no police-control-room integration is configured.

## Emergency response

SOS creates an incident and queues contact events. It does not guarantee delivery, nearby responder availability or police dispatch. In India, call 112 for immediate emergency assistance.

## Before a public pilot

Complete independent security and privacy review, penetration testing, legal assessment, false-activation drills, consent review for camera/microphone use, responder screening, location/battery/network failure testing, data retention/deletion policy and formal police integration agreements.
