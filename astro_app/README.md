# Astro Connect — Flutter app

A Flutter app for users to **chat** and **video call** astrologers. It uses the same PHP + MySQL backend as the website (`../api`).

| Who | How they get in | What they can do |
|---|---|---|
| **User** | Registers in the app (name, mobile, password, optional birth details) | Browse/search astrologers, free chat, live video call, history, rate astrologers, see packages |
| **Astrologer** | Admin creates the account in **Admin → Astrologers**; the astrologer logs in with that email/password ("I'm an Astrologer") | Go online/offline, receive video calls (rings in the app), reply to chats, see the user's birth details, history |
| **Admin** | Website admin panel | Add/edit/delete astrologers, show/hide them, enable chat/video per astrologer, block users, view all chats and calls, set free mode and packages |

## How the features work
- **Real-time chat:** messages are saved in MySQL. The open chat screen fetches new messages every 1.5 s (`after_id`), so both sides see them without refreshing. It also shows a typing indicator, read ticks (✓✓) and online status. This works on any shared hosting, with no WebSocket server needed.
- **Video calls:** [Agora](https://www.agora.io) (free tier: 10,000 minutes a month). The flow is: user taps Call → the astrologer's app rings → Accept → live 1-to-1 video, with mute, camera off, flip camera, speaker and end controls. Calls not answered within 45 s become "missed".
- **Free now, packages later:** with **Free mode ON** (Admin → Plans & Pricing), all chats and calls are free. The backend already tracks every session's duration and billing mode. When you switch free mode OFF:
  - each new user gets the configured free-trial minutes;
  - after that, they need a package (or wallet balance);
  - users without minutes see "Choose a package".

  Packages are created in the admin panel. Until a payment gateway is connected, the admin can give a package to a user from **App Users**.

## 1. Backend setup (once)
1. Import `database/astro_app.sql` into the same database as the website (phpMyAdmin → Import). It only adds new tables.
2. Create a free Agora account at https://console.agora.io and create a project. Copy the **App ID** and **App Certificate** into `api/config.php`:
   ```php
   'agora' => ['app_id' => 'xxxxxxxx', 'app_certificate' => 'yyyyyyyy'],
   ```
   The certificate enables secure tokens, which the API generates automatically. Chat works even without Agora.
3. In the admin panel, open **Astrologers** and add astrologers. Share their login email and password with them.

## 2. Run the app
Requires the Flutter SDK (3.22 or newer) and Android Studio or a phone.
```bash
cd astro_app
flutter pub get
flutter run
```
Set the API address in `lib/config.dart`:
- Android emulator + XAMPP: `http://10.0.2.2/building/api` (default)
- Real phone on the same Wi-Fi: `http://<your-PC-IP>/building/api`
- Live: `https://yourdomain.com/api`

**Build an APK for Android (small size):**
```bash
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
```
This creates one APK per phone CPU type in `build/app/outputs/flutter-apk/`. Share **`app-arm64-v8a-release.apk`**, which works on almost all phones from the last 7–8 years. `app-armeabi-v7a-release.apk` is for very old phones. A plain `flutter build apk --release` puts all CPU types into one file, which is about 3× larger.

Optional Agora add-ons the app doesn't use (lip sync, spatial audio, virtual background and similar) are excluded in `android/app/build.gradle.kts`.
**Build for Play Store:** `flutter build appbundle --release` (set up app signing first).

### iOS (needs a Mac)
After `flutter pub get`, `cd ios && pod install`. Then open `ios/Podfile` and add the following inside `post_install` → `target.build_configurations.each do |config|`:
```ruby
config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)', 'PERMISSION_CAMERA=1', 'PERMISSION_MICROPHONE=1']
```
The camera and microphone permission texts are already in `ios/Runner/Info.plist`.

## Notes and limits
- **Incoming calls ring while the astrologer app is open** (foreground or recently used). To ring a phone when the app is fully closed, add push notifications (Firebase Cloud Messaging and CallKit) later. The `consultations` table and API are ready for this.
- An astrologer counts as "online" when their online switch is ON **and** the app has contacted the server within the last 90 seconds. Closing the app makes them appear offline automatically.
- `android:usesCleartextTraffic="true"` is enabled so you can test against `http://` XAMPP. Use `https://` in production.
- No OTP verification yet. Registration uses mobile number and password; an SMS OTP provider can be added later.

## Project structure
```
lib/
  config.dart            API base URL
  main.dart              app entry, routes users/astrologers to their home
  models.dart            data classes
  services/api.dart      HTTP client (X-Auth-Token)
  services/session.dart  login state + app config
  screens/auth/          role select, login, register
  screens/user/          astrologer list/detail, packages, profile
  screens/astro/         astrologer home (online switch + call ringing), profile
  screens/common/        chat, conversations, history, change password
  screens/call/          outgoing call, incoming call, Agora video call
```
