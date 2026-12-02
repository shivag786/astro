# Astrovani mobile apps

Two Flutter apps that share one core package and the PHP + MySQL backend in `../api`.

```
mobile/
├── dharm_core/   shared: API client, session, models, Astrovani theme & UI kit (night-sky header,
│                 logo, wallet pill, buttons, tabs, date/time pickers), chat, audio/video call (Agora),
│                 live chat panel, ratings, brand assets (assets/brand)
├── user_app/     Astrovani (users)
└── pandit_app/   Astrovani Astrologer (astrologers / pandits)
```

## User app (Astrovani)
| Area | Screens |
|---|---|
| Onboarding | Intro slides, language, login with mobile number, OTP, birth details (with city search), notifications, terms & privacy |
| Home | Greeting, search, "Talk to Verified Astrologers" banner, services (audio call, chat, book appointment, kundli), categories, top astrologers, today's horoscope signs, store promo, divine services (mandir, e-pooja, live darshan, donation, mantra, community); side drawer |
| Astrologers | Search / online / recommended lists with category chips, language, price, rating, availability and sort filters; categories grid; profile (about, services, languages, charges, availability, reviews, chat / call / video / book) |
| Consultations | Chat (timer, rate, quick questions, birth details, photos), outgoing audio/video call, call screen with live billing and low-balance top-up, chat history with filters and transcript, missed calls, my bookings |
| Appointments | Book (type, date, time slot) → confirm → booking details (join, reschedule, cancel) → reschedule / cancel flows |
| Horoscope & Kundli | Daily / weekly / monthly / yearly horoscope with area ratings and lucky guide; kundli form, North Indian lagna & rashi charts, planetary positions, Ashtakavarga, houses, Vimshottari dasha, predictions, remedies |
| Wallet | My wallet, recharge (plans, bonus offers, payment method), top-up, transaction history & details, refund status & details, bonus credits & offers |
| Store | Store home, categories, product list with filters / sort / variants, search with suggestions & recent searches, product details, cart with coupons and free-shipping progress, addresses, payment, order placed, orders, order tracking, cancel order, wishlist |
| Profile | Profile & birth details, photo, language, notifications, help & support, complaints, FAQs, policies, delete account, logout |

## Pandit app (Astrovani Astrologer)
Login (password or OTP), registration in 3 steps (basic info → professional details & rates → ID documents), verification status, dashboard (online switch, today's earnings, quick actions, live requests), incoming audio/video call, consultation requests / chats / history, appointment calendar, manage availability (services, weekly hours, auto-reply, break), earnings dashboard, commission & payouts, withdrawals with bank details, ratings & reviews, profile settings, notifications & support, plus Go Live, pooja bookings, followers and community posts.

## Setup
1. Import the database files as described in the main [README](../README.md).
2. Put your Agora App ID and Certificate in `api/config.php` (needed for audio/video calls and in-app live).
3. Build with your server address:

```bash
cd mobile/user_app && flutter pub get
flutter build apk --release --split-per-abi --dart-define=API_BASE=https://yourdomain.com/api

cd ../pandit_app && flutter pub get
flutter build apk --release --split-per-abi --dart-define=API_BASE=https://yourdomain.com/api
```
Without `--dart-define` the apps use `http://192.168.31.244/building/api` (your PC on the same Wi-Fi).

## Notes
- **Brand:** logo, lotus mark and onboarding artwork are in `dharm_core/assets/brand/`; colours and fonts in `dharm_core/lib/src/theme.dart`; launcher icons are already generated for Android and iOS.
- **Calls when the app is closed:** incoming calls ring only while the Astrologer app is open. Ringing a closed app needs Firebase push notifications, which can be added later. In-app notifications (bell) work without it.
- **Translations:** wrap texts with `tr('...')`; new texts can be translated in Admin → Languages / Translations.
