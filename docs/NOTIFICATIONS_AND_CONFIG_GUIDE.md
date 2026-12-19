# CampusFind — Notifications, Firebase Console & Release Configuration Guide

This guide documents all manual configuration steps that require Firebase Console, Google Cloud Console, JDK `keytool`, or explicit project-owner approval. **Nothing in this guide has been deployed or changed in production automatically.**

---

## 1. Notifications Architecture & Feasibility (Phase 5.8)

### Current Firebase Setup
- Project ID: `campusfindapp-c3d0c`
- Configured platforms: Android, Web, Windows (web config)
- Packages currently used: `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_ai`, `firebase_app_check`, `google_sign_in`
- Packages NOT currently installed: `firebase_messaging`, `firebase_storage`

### Recommended Architecture
1. **FCM Token Storage**: Store device tokens under `users/{uid}/fcm_tokens/{tokenId}` (readable/writable only by `request.auth.uid == uid`).
2. **Event Triggers (Cloud Functions v2)**:
   - `onDocumentCreated("claims/{claimId}")` -> notify `posterUid` of a new claim.
   - `onDocumentUpdated("claims/{claimId}")` -> when `status` changes `pending -> approved` or `pending -> rejected`, notify `claimantUid`.
   - `onDocumentCreated("items/{itemId}")` -> query recent open opposite-type items in the same `category` + `campusLocation` and notify posters of potential matches.
3. **Billing / Blaze Plan Requirement**:
   - Deploying Cloud Functions v2 (for notifications and scheduled `archiveStaleItems`) requires upgrading Firebase project `campusfindapp-c3d0c` to the **Blaze (pay-as-you-go)** plan.
   - Typical campus traffic stays well inside the free monthly allowances (2M Cloud Function invocations, FCM is free).
   - **Action**: Set a Google Cloud billing budget alert (e.g., \$5/month) before enabling Blaze if you choose to deploy Functions.

### Zero-Cost Alternative on Spark Plan
- Continue using the in-app **My Activity** tab (live Firestore streams for incoming claims on your posts and claim status updates on your submitted claims) — no Blaze plan required.

---

## 2. Automatic Archiving (Phase 5.7)

- **Ready today (no Blaze needed)**: Moderators and admins can click **Archive Old (90d+)** in the Staff Dashboard → **All Campus Items** tab. It skips items with status `claimed` or `archived` and items with any `pending` claim.
- **Automated daily job (optional, requires Blaze)**: A ready-to-deploy Cloud Function template is saved in `functions/index.js`. To deploy ONLY after upgrading to Blaze and approving:
  ```bash
  cd functions && npm install && cd ..
  firebase deploy --only functions:archiveStaleItems
  ```

---

## 3. Firebase App Check (Phase 7.1)

The app already activates App Check in `lib/main.dart`:
- Android: `AndroidDebugProvider` (debug) / `AndroidPlayIntegrityProvider` (release)
- Web: `ReCaptchaEnterpriseProvider` when `--dart-define=RECAPTCHA_WEB_SITE_KEY=<key>` is supplied
- Apple: `AppleDebugProvider` (debug) / `AppleAppAttestWithDeviceCheckFallbackProvider` (release)

### Safe Rollout Checklist (do NOT enforce blindly)
1. In **Firebase Console → App Check → Apps**:
   - Register the **Android** app using Play Integrity (requires your release keystore SHA-256 fingerprint).
   - Register the **Web** app using **reCAPTCHA Enterprise** and copy the Site Key.
   - For local testing, register your Android debug token (printed in Logcat on first launch).
2. Rebuild Web with:
   ```bash
   flutter build web --dart-define=RECAPTCHA_WEB_SITE_KEY=<YOUR_SITE_KEY>
   ```
3. Monitor **App Check → Metrics** for 7 days in **Monitor** mode for both **Cloud Firestore** and **Firebase AI Logic**.
4. Only enable **Enforcement** once verified legitimate traffic approaches 100% valid tokens.

---

## 4. Firebase Authentication Providers (Phase 7.2)

- **Codebase audit result**: `lib/services/auth_service.dart` uses **Google Sign-In only** (`GoogleAuthProvider.credential`). No email/password, phone, or anonymous sign-in flows exist in the codebase.
- **Manual Console Check**:
  1. Open **Firebase Console → Authentication → Sign-in method**.
  2. Confirm **Google** is enabled.
  3. Disable any unused providers (Email/Password, Anonymous, Phone, etc.) after confirming no test accounts depend on them.
  4. Verify **Authorized domains** includes only your production hosting domain(s) and `localhost` (for dev).

---

## 5. Google Cloud API Key Restrictions (Phase 7.3)

Open **Google Cloud Console → APIs & Services → Credentials** for project `campusfindapp-c3d0c`.

### Android Key (`AIzaSyAVV...`)
- **Application restrictions**: Android apps
  - Add package name: `com.example.campusfind` (and your new permanent package name after migration)
  - Add SHA-1 fingerprints for both debug and release keystores.
- **API restrictions**: Restrict key to only the APIs used:
  - Identity Toolkit API
  - Token Service API
  - Cloud Firestore API
  - Firebase App Check API
  - Firebase Installations API
  - Generative Language API / Firebase AI Logic API (whichever is enabled)

### Web / Browser Key (`AIzaSyAzb...`)
- **Application restrictions**: HTTP referrers (websites)
  - `https://campusfindapp-c3d0c.web.app/*`
  - `https://campusfindapp-c3d0c.firebaseapp.com/*`
  - `http://localhost:*/*` (remove or keep strictly for local dev)
- **API restrictions**: Same minimal Firebase API list above.

> Always test Android Sign-In, Web Sign-In, Firestore reads/writes, and AI Matching immediately after saving restrictions.

---

## 6. Android Release Signing & Permanent Application ID (Phase 7.4)

`android/app/build.gradle.kts` is now configured to read release signing credentials from `android/key.properties` or environment variables (`KEYSTORE_FILE`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`). `android/.gitignore` already ignores `key.properties`, `*.keystore`, and `*.jks`.

### Step A — Generate a Release Keystore (run locally once JDK is installed)
```powershell
keytool -genkey -v -keystore C:\secure\campusfind-upload-key.jks -keyalg RSA -keysize 2048 -validity 10000 -alias campusfind
```
Store the `.jks` file **outside** the Git repository and back it up safely.

### Step B — Create `android/key.properties` (never commit!)
```properties
storeFile=C:/secure/campusfind-upload-key.jks
storePassword=YOUR_STRONG_STORE_PASSWORD
keyAlias=campusfind
keyPassword=YOUR_STRONG_KEY_PASSWORD
```
(Or set the equivalent CI environment variables: `KEYSTORE_FILE`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.)

### Step C — Migrate `applicationId` off `com.example.campusfind`
Do NOT change `applicationId` until you complete these steps in order:
1. Choose a permanent reverse-domain ID (e.g., `pk.edu.au.campusfind`).
2. In **Firebase Console → Project Settings → Your apps**, add a **new Android app** with that package name and register both debug and release **SHA-1** and **SHA-256** fingerprints.
3. Download the updated `google-services.json` into `android/app/google-services.json`.
4. Update `namespace` and `applicationId` in `android/app/build.gradle.kts` and the package path of `MainActivity.kt`.
5. Run `flutterfire configure` if regenerating `lib/firebase_options.dart`.
6. Verify Google Sign-In on a release APK/AAB before removing the old Android app entry.

---

## 7. Deploying Updated Firestore Rules & Indexes

After reviewing and testing the rules in the Firebase Emulator Suite:

```bash
# Deploy Firestore security rules only
firebase deploy --only firestore:rules

# Deploy Firestore composite indexes for paginated filters & AI matching
firebase deploy --only firestore:indexes
```

---

## 8. Two-Account Manual Functional Test Checklist

Use two `@students.au.edu.pk` accounts (Student A & Student B) plus one staff (`moderator` or `admin`) account:
1. **Student A** reports a Found item with a picked photo (verify no Paste URL field, EXIF stripped) and a private verification question/answer.
2. **Student B** searches, filters by category/location, tests **Load More** pagination, opens the item, confirms the expected answer is NOT visible, and submits a claim answering the private verification question.
3. **Student B** tries submitting a second claim -> blocked with friendly duplicate message.
4. **Student B** tries editing Student A's item -> denied by Firestore rules.
5. **Student A** edits their own item (e.g. description) -> succeeds.
6. **Student A** views incoming claim (sees verification answer + expected answer) and clicks **Approve Handoff**.
7. **Student B** sees their **Handover Verification Code** on the approved claim card.
8. **Student A** enters Student B's handover code in **Confirm Handover** -> confirmed once; second confirmation blocked.
9. Test **Withdraw Claim** on a separate pending claim -> status becomes `withdrawn`; cannot resubmit.
10. Test **Report Abuse** on an item or claim -> visible in Staff Dashboard → **Abuse Reports** tab where staff can resolve or dismiss.
11. Test **AI Smart Matches** -> returns relevant open/claimed opposite-type items including older matching items in the same category.
