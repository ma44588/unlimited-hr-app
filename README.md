# Unlimited HR — Flutter app

## Setup (once)

```bash
cd mobile
flutter create --org com.unlimitedsolutions --project-name unlimited_hr --platforms android,ios .
flutter pub get
```

`flutter create .` adds the android/ and ios/ folders and keeps the files in lib/.

## Permissions to add after `flutter create`

**Android** — `android/app/src/main/AndroidManifest.xml` (inside `<manifest>`):

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.USE_BIOMETRIC"/>
```

For local testing over plain http add `android:usesCleartextTraffic="true"` to `<application>` (remove it for release).
`local_auth` needs `MainActivity` to extend `FlutterFragmentActivity` instead of `FlutterActivity`.

**iOS** — `ios/Runner/Info.plist`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>نستخدم موقعك للتحقق من وجودك في موقع العمل عند تسجيل الحضور</string>
<key>NSFaceIDUsageDescription</key>
<string>لتسجيل الدخول بسرعة باستخدام Face ID</string>
```

## Server URL while developing

| Where the app runs | URL to type |
|---|---|
| Android emulator | `http://10.0.2.2:8069` |
| iOS simulator | `http://localhost:8069` |
| Real phone on the same Wi-Fi | `http://<your-computer-IP>:8069` |

## Run

```bash
flutter run
```

## Test without a server (demo mode)

Type `demo` in the server URL field. The app then uses fake data from `lib/core/fake_backend.dart`
with the same shapes as the real API, so nothing is needed on Odoo yet.

- Employee number: anything (start with `MGR` to log in as a manager)
- PIN: any 6 digits (`000000` shows the wrong-PIN error)
