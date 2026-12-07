# Stadium Arena Match Booking App

Mobile booking system for live stunt shows and esports tournaments built with Flutter and Firebase (Cloud Firestore + Firebase Auth).

## Apps

- **Vendor App** (`apps/vendor_app`): No login required. Add and delete shows with cover photos (gallery or camera), show date, up to 5 daily time slots (fixed 47 seats per session), view booked seat locations and customer details, and receive notifications showing total booked seats whenever a booking is made.
- **Customer App** (`apps/customer_app`): Email/password registration and login. Browse recently added shows, search by title, view session availability, book seats on the 47-seat arena map with real-time seat blocking, and view booked tickets under **My Tickets**.
- **Shared Package** (`packages/arena_core`): Models, Firestore/Auth repositories, image compression helper, and the 47-seat `ArenaSeatGrid` widget.
- **Firebase Rules** (`firebase/`): Firestore security rules and index configuration deployed to `stadium-arena-book-6d948`.

## Running Locally

```bash
# Shared package tests
cd packages/arena_core && flutter pub get && flutter test

# Vendor App
cd ../../apps/vendor_app && flutter pub get && flutter run

# Customer App
cd ../customer_app && flutter pub get && flutter run
```

## Building Android APKs

```bash
cd apps/vendor_app && flutter build apk --release
cd ../customer_app && flutter build apk --release
```

## Configuring Firebase

Firebase client configuration files (`firebase_options.dart`, `google-services.json`, and `GoogleService-Info.plist`) are gitignored to avoid committing API keys. Before running or building the apps on a fresh clone, generate them with the FlutterFire CLI (or copy `lib/firebase_options.example.dart` to `lib/firebase_options.dart` and fill in your values):

```bash
firebase login
cd firebase && firebase use --add && firebase deploy --only firestore
cd ../apps/vendor_app && flutterfire configure --platforms=android,ios,web
cd ../customer_app && flutterfire configure --platforms=android,ios,web
```
