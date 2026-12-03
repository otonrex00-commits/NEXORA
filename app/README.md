# NEXORA Flutter client

This is the shared Flutter client for Android and iOS.

## Build prerequisites

- Flutter stable SDK
- Android SDK / Android Studio for Android builds
- Xcode on macOS for iOS builds
- Supabase URL and publishable key supplied at build time

## Run locally

```sh
flutter create --platforms=android,ios --project-name nexora .
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://wjnhtxzdcsflbnvaihmt.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

The current screens are an authentication foundation and a six-destination shell. A successful compile does not mean all product features or provider integrations are complete. Phone OTP delivery depends on a configured Supabase phone provider.
