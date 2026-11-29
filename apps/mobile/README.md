# Flutter mobile app

This directory contains the HER-NET Flutter client.

## Run on Android

Generate the Android project with the valid source namespace `com.gensolutions.her_net`, then set the Android `applicationId` to `in.gensolutions.her_net` to match Firebase. Do not use `--org in.gensolutions`: `in` is a reserved Java/Kotlin keyword. Copy `google-services.json` into android/app, then run flutter pub get and flutter run with your Supabase URL and publishable key.

The Android application ID must stay exactly `in.gensolutions.her_net` to match the Firebase Android registration. The Gradle namespace and generated Kotlin package should remain `com.gensolutions.her_net`.

## Push notifications

On Android, HER-NET requests notification permission after sign-in, registers the FCM device token in the signed-in user's device_push_tokens row, and handles foreground/background messages. Push only reaches a HER-NET account with an active app installation and an enabled device token. A phone-only contact that has not linked a HER-NET account cannot receive FCM; SMS is a separate provider integration.

The Firebase service-account JSON must never be committed. Store it in Supabase Edge Function secrets as FCM_SERVICE_ACCOUNT_JSON; FCM_PROJECT_ID is optional when the JSON already contains project_id. The FCM dispatcher uses the server-only SUPABASE_SERVICE_ROLE_KEY for internal server-to-server authentication. HER_NET_DISPATCH_SECRET is for the separate Twilio SMS dispatcher, not FCM.

## Android permissions

The CI workflow adds foreground location and Android 13+ notification permissions. Background location and a persistent foreground service are deliberately not requested in this MVP.

Camera, microphone, contacts and background location permissions must be added only alongside the actual feature, consent UI, platform-specific handling and privacy disclosure.
