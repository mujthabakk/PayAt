# PayAt: setup guide

PayAt is a payment collection dashboard. One Flutter codebase runs as a **website** and as an **Android/iOS app**, with **Firebase** as the backend.

## What's in the app

| Feature | Where |
|---|---|
| Login with email and password only | Login screen |
| **+ button** to add an entry: S.No (auto), Name, Phone, Amount, Payment mode (Cash / UPI / Card / Bank Transfer / Cheque / Other), optional note and date | Every screen |
| Dashboard: total amount, person count (unique phone numbers), entry count, today's total, breakdown by payment mode, recent entries | Dashboard tab |
| Search, filter by payment mode, sort, edit, delete, share one receipt | Entries tab |
| Reports: All time / Today / This week / This month / custom dates, filter by mode | Reports tab |
| Download PDF, Share PDF, Print, Excel/CSV, share as text (WhatsApp), copy | Reports tab |
| The admin (`admin@gmail.com`) sees **all** entries; any other user sees only their own | Built in, enforced by `firestore.rules` |

## Try it now (demo mode)

Until Firebase is connected, the app runs in **demo mode**: data is saved on this device only.

```bash
flutter run -d chrome
```

Log in with `admin@gmail.com` / `admin@123##2`.

## Connect Firebase (one-time setup)

### 1. Create the project
1. Go to https://console.firebase.google.com and click **Add project**.
2. Open **Build → Authentication → Get started**. Enable **Email/Password**.
3. Open **Authentication → Users → Add user** and enter:
   - Email: `admin@gmail.com`
   - Password: `admin@123##2`
4. Open **Build → Firestore Database → Create database**. Production mode is fine, because the rules are set in step 3.

### 2. Link the app to the project
```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure          # pick your project; tick web, android, ios
```
This replaces `lib/firebase_options.dart` with your real keys. The app then uses Firebase automatically and the demo banner goes away.

### 3. Deploy the security rules
```bash
firebase use --add             # select your project
firebase deploy --only firestore:rules
```

### 4. Publish the website
```bash
flutter build web --release
firebase deploy --only hosting
```
You get a link like `https://<project>.web.app`. On a phone, open it and choose **Add to Home Screen** to install it like an app.

### 5. Build the mobile app
```bash
flutter build apk --release        # Android: build/app/outputs/flutter-apk/app-release.apk
flutter build ios --release        # iOS: needs Xcode and an Apple developer account
```

## Adding more staff logins
In **Firebase Console → Authentication → Add user**, create any email and password. Those users can add entries and see only their own. The admin sees everyone's entries, plus an "Added by" column.

## Changing settings
Edit `lib/core/constants.dart` to change:
- the app name
- the admin email (also change it in `firestore.rules`)
- the currency symbol
- the list of payment modes

## Security notes
- Passwords are stored only in Firebase Authentication, never in the app or the database. (The demo-mode password in `lib/data/repository.dart` is used only when Firebase is not connected.)
- **Change the admin password** after the first login. Use Firebase Console → Authentication → the user's menu → Reset password.
- The Firestore rules check every entry's fields and block reading other users' data.

## Project layout
```
lib/
  main.dart                 starts the app; uses Firebase, or demo mode if no keys
  core/constants.dart       app name, admin email, currency, payment modes
  core/theme.dart           colors and styles
  models/payment.dart       Payment model and dashboard totals
  data/repository.dart      Firebase backend and offline demo backend
  screens/login_screen.dart
  screens/dashboard_screen.dart   app shell, navigation, add/edit/delete
  screens/overview_view.dart      Dashboard tab
  screens/entries_view.dart       Entries tab
  screens/reports_view.dart       Reports tab
  services/report_service.dart    PDF, CSV and share
  widgets/payment_form.dart       the + entry form
firestore.rules             database security rules
firebase.json               Firebase hosting and rules config
```
