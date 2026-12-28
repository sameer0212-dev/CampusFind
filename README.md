# CampusFind — Air University Lost & Found

A cross-platform **Lost & Found Management System** built with **Flutter**, **Firebase**, **Gemini AI**, and **Google Maps Platform** for **Air University – Islamabad** (`@students.au.edu.pk`).

**Live Web App:** https://campusfindapp-c3d0c.web.app  
**Firebase / GCP Project:** `campusfindapp-c3d0c`  
**Android Package:** `com.example.campusfind`

---

## Key Features

- **University Google Sign-In & Role-Based Access (`AuthGate`, `AppUser`):**
  - Restricted to `@students.au.edu.pk` accounts (with automatic `student` vs. `faculty` role inference on first login, plus `moderator` and `admin` roles).
- **Found-Item Privacy & Photo Blurring (`ItemImageView`):**
  - All `found` item photos (and sensitive document uploads) are automatically blurred on public feeds (`"Hidden Until Verified"` / `"Sensitive Info Hidden"`) and only unblurred for the poster, staff, or an approved claimant.
  - Uploaded photos are compressed client-side to `≤ 195 KB` JPEGs (`ItemService.encodeImageBytesToDataUri`) with EXIF/GPS metadata stripped, stored directly in Firestore without requiring Firebase Storage / Blaze plan.
- **Offline + Gemini AI Safety & Smart Matching (`PrivacyValidator`, `AiSafetyService`, `AiMatchingService`):**
  - **Offline Regex Blocker:** Hard-blocks CNICs (13-digit and labeled partial), bank card numbers, expiry dates, CVV/PIN hints, and Pakistani phone numbers before submission.
  - **AI Draft Auto-Fill:** Converts rough notes into structured title, description, category, and campus location.
  - **AI Photo & Question Safety:** Scans Found photos for sensitive info (cards, CNICs, QR codes, OTPs) and catches spoilable verification questions.
  - **AI Smart Matches:** Ranks opposite-type open items with confidence scores and 1-sentence explanations.
- **Google Maps Platform (`LocationPickerScreen`, `ItemLocationPreviewCard`):**
  - Interactive tap-to-pin `GoogleMap`, campus preset chips, permission-safe GPS lookup (`geolocator`), and read-only map previews with **Directions** / **Open in Google Maps**.
- **Cryptographic Handover & Karma System (`ClaimService`, `KarmaBadge`, `StaffDashboardScreen`):**
  - Deterministic claim IDs (`${itemId}_${claimantUid}`), private verification Q&A (`items/{id}/private`), and 8-character `handover_codes` verified at pickup.
  - Confirmed handovers award **`+50` pts** (**`+60`** within 24h) and `+1 returnedCount`; `≥ 50` pts earns the **Trusted Helper** badge; Faculty Lost posts receive **Priority** sorting.
  - Staff Dashboard supports claim review, abuse reports, strikes (`-25` pts, 7-day auto-suspend at 3 strikes), bans, and 90-day item archiving.
- **Theme Studio (`ThemeController`):**
  - 4 custom campus themes persisted on-device via `SharedPreferences`.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Frontend** | Flutter (Material 3), Dart `^3.13.5` |
| **Auth & Database** | `firebase_auth`, `google_sign_in`, `cloud_firestore`, Firestore Security Rules & Composite Indexes |
| **AI & App Security** | `firebase_ai` (`gemini-3.5-flash-lite`), `firebase_app_check` (ReCaptcha Enterprise / Play Integrity) |
| **Maps & Location** | `google_maps_flutter`, `google_maps_flutter_web`, `geolocator`, `url_launcher` |
| **Media & Storage** | `image_picker`, `image` (client-side JPEG compression & EXIF strip), `shared_preferences` |

---

## Getting Started

### Prerequisites
- Flutter SDK (Dart `^3.13.5`)
- Android SDK & `adb` (for Android builds)
- Google Chrome & Node.js / `npx` (for Web & Firebase CLI)

### 1. Install Dependencies & Verify
```powershell
flutter pub get
flutter analyze
flutter test
```

### 2. Run Locally on Chrome (`localhost:7357`)
```powershell
flutter run -d chrome --web-port 7357 --dart-define=RECAPTCHA_WEB_SITE_KEY=<YOUR_RECAPTCHA_SITE_KEY>
```
*(Register the Chrome DevTools App Check debug token UUID in **Firebase Console → App Check → Web** for local AI calls.)*

### 3. Build & Deploy Web (Firebase Hosting)
```powershell
flutter build web --release --dart-define=RECAPTCHA_WEB_SITE_KEY=<YOUR_RECAPTCHA_SITE_KEY>
npx firebase-tools deploy --only hosting,firestore:rules,firestore:indexes
```

### 4. Build & Install Android Release APK
```powershell
flutter build apk --release --dart-define=APPCHECK_ANDROID_PROVIDER=skip
adb install -r --user 10 build\app\outputs\flutter-apk\app-release.apk
```
*(Omit `--dart-define=APPCHECK_ANDROID_PROVIDER=skip` for Play Store / Play Integrity builds.)*

---

## Project Structure

```text
lib/
├── main.dart                  # Firebase, App Check, ThemeController & AuthService init
├── models/                    # AppUser, LostFoundItem, ItemClaim, ItemLocation, AbuseReport
├── screens/                   # AuthGate, SignIn, StudentHome, ReportItem, ItemDetail, MyActivity, StaffDashboard
├── services/                  # Auth, User, Item, Claim, AiMatching, AiSafety, Location, AbuseReport
├── theme/                     # 4 custom themes + ThemeController (SharedPreferences)
├── utils/                     # PrivacyValidator (offline regex blocker)
└── widgets/                   # ItemImageView (blur), GoogleMap picker/preview, Badges, ClaimReview
```

---

## Group Members (BSCS 3-A | Fall 2026)
- **Sameer Samsoon** (2501247)
- **Ahsan Khan** (2501316)
- **Rohan Ali** (2501388)
- **Ali Afzan Khan** (2504746)
