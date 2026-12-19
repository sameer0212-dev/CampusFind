# CampusFind

Lost & Found app for Air University students (Flutter + Firebase, project `campusfindapp-c3d0c`).

- Sign-in restricted to `@students.au.edu.pk` Google accounts
- Report, browse, claim and resolve lost/found items across 32 campus locations
- Gemini-powered (via `firebase_ai`) auto-fill and match suggestions
- Images stored as compressed base64 (< 195 KB) in Firestore
- Targets: Web and Android

## Run

```
flutter pub get
flutter test
flutter run -d chrome
```

For Web App Check pass a key: `--dart-define=RECAPTCHA_WEB_SITE_KEY=...` (see `lib/main.dart`).

Deploy rules: `firebase deploy --only firestore:rules`
