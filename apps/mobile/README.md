# Flutter mobile app

This directory contains the HER-NET Flutter client.

## Run on Android

Generate the native Android project with the HER-NET package identifier in.gensolutions.her_net, copy google-services.json into android/app, then run flutter pub get and flutter run with your Supabase URL and publishable key.

The Android application ID must stay exactly in.gensolutions.her_net to match the Firebase Android registration.

## Push notifications

On Android, HER-NET requests notification permission after sign-in, registers the FCM device token in the signed-in user's device_push_tokens row, and handles foreground/background messages. Push only reaches a HER-NET account with an active app installation and an enabled device token. A phone-only contact that has not linked a HER-NET account cannot receive FCM; SMS is a separate provider integration.

The Firebase service-account JSON must never be committed. Store it in Supabase Edge Function secrets as FCM_SERVICE_ACCOUNT_JSON, with FCM_PROJECT_ID and HER_NET_DISPATCH_SECRET. The dispatcher accepts server-to-server requests only.

## Android permissions

The CI workflow adds foreground location and Android 13+ notification permissions. Background location and a persistent foreground service are deliberately not requested in this MVP.

Camera, microphone, contacts and background location permissions must be added only alongside the actual feature, consent UI, platform-specific handling and privacy disclosure.
