# Flutter mobile app

This directory contains the HER-NET Flutter client.

## Run

```powershell
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

If native platform folders are absent, generate them once with:

```powershell
flutter create --platforms=android,ios .
```

## Android permissions

After platform generation, add the required location permissions to
`android/app/src/main/AndroidManifest.xml`. Start with foreground location
only: `ACCESS_COARSE_LOCATION` and `ACCESS_FINE_LOCATION`. Background location
and a persistent foreground service are deliberately not requested in this MVP.

Camera, microphone, contacts and background location permissions must be added
only alongside the actual feature, consent UI, platform-specific handling and
privacy disclosure. Do not assume the operating system permits silent recording.
