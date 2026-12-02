# Astrovani (Flutter apps + PHP API + Admin)

> The real estate website (public site + property admin) lives in its own project: `C:\xampp\htdocs\realestate`.

Astrovani connects users with verified astrologers (chat, audio and video calls billed per minute from a wallet), with appointments, daily/weekly/monthly/yearly horoscope, free kundli, a spiritual store, and the earlier DharmSetu features (temples, e-pooja, donations, live darshan, mantras, communities).

```
building/
├── api/            PHP REST API (/api/app/*, /api/admin/*)
│   └── lib/        app.php (auth, astrologers, chat, calls), astrovani.php (wallet, payments, appointments,
│                   store, orders, refunds, pandit earnings), kundli.php, horoscope.php, dharm.php, resources.php
├── database/       schema.sql, astro_app.sql, dharmsetu.sql, astrovani.sql (+ *_sample.sql demo data)
├── frontend/       React admin panel (Vite) at /admin
├── mobile/         Flutter apps: user_app (Astrovani), pandit_app (Astrovani Astrologer), dharm_core (shared)
└── scripts/package.mjs  builds the deploy/ folder
```

## Run locally (XAMPP)
1. Start Apache + MySQL in XAMPP.
2. Create the DB `building_db` and import, in this order: `schema.sql`, `astro_app.sql`, `dharmsetu.sql`, `astrovani.sql`.
   For demo content also import `dharmsetu_sample.sql` and `astrovani_sample.sql` (6 astrologers, 23 products, offers, coupons, recharge plans).
   `astrovani.sql` is safe to re-run on an existing database: it only adds missing tables and columns.
3. `cd frontend && npm install && npm run dev` → http://localhost:5173/admin (login **admin@example.com / admin123**).
4. Apps: see [mobile/README.md](mobile/README.md). Demo astrologer login for the Pandit app: `raghav@astrovani.test` / `pandit123`.

## Turn on paid consultations
Out of the box, consultations are **free** (launch mode). To charge per minute from the wallet:
- **Admin → Plans & Pricing:** switch *free mode* off (optionally keep a few free trial minutes for new users).
- **Admin → Astrologer Management:** set each astrologer's chat / audio / video rate per minute and, if needed, a personal commission.
- **Admin → App Settings:** default platform commission, minimum withdrawal, minimum recharge, shipping, COD limit, welcome and referral bonus, and the policy pages shown in the apps.

## Payments
Admin → App Settings → *Payment gateway*:
- **test** – every payment succeeds instantly (for trying the apps; never use on a live site).
- **upi** – the user pays to your UPI ID (also set in App Settings) and enters the UTR; verify it in **Payments & Finance → Payments** (set *Success* and the wallet is credited / order placed automatically).
- **razorpay** – put `key_id` / `key_secret` in `api/config.php`. The app opens a Razorpay payment page (UPI, cards, net banking, wallets) and confirms the payment when the user returns.

## Admins, roles and permissions
- The first admin (and any admin that existed before this feature) is a **super admin**: full access, can read **All Chats** (every user ↔ astrologer conversation with its complete history) and manage other admins.
- **Settings & System → Admin Users & Roles** (super admins only): add sub admins, tick the modules each one may open (Dashboard, User Management, Astrologer Management, Consultations, All Chats, App Settings, Plans, Website branding, and every content section such as Orders or Payments), deactivate or delete them. Changes apply on their next click.
- Sub admins see only their modules in the menu; the API refuses everything else (`api/lib/admins.php` maps each `/admin/...` path to a module). There is always at least one active super admin.

## Engagement & retention
- **Home "Today":** daily check-in with streaks and coins, quote of the day, mantra and bhajan of the day (rotate daily), today's Panchang and upcoming vrats / festivals, admin announcements (banner or one-time popup) and open surveys.
- **Panchang & calendar** (Profile → Panchang & Festivals): tithi, nakshatra, yoga, karana, sunrise / sunset, Rahu kaal and Abhijit muhurat for any date, a monthly list of vrats and festivals, and vrat reminders people can follow. Ekadashi, Purnima, Amavasya, Pradosh, Chaturthi and Masik Shivratri are calculated automatically (sunrise rule, location set in Engagement → Settings); add festivals and special dates in **Engagement Content → Festival Calendar**.
- **Rewards** (Profile → Rewards & Coins): coins for check-ins, streaks (7 / 30 days), consultations, orders, reviews, badges, surveys and referrals; 14 badges with progress; redeem coins into bonus wallet balance; promo codes (**Engagement Content → Promo Codes**); limited-time offers and coupons with days left.
- **Referral:** each user's code; the inviter gets ₹ bonus + coins and the friend gets a ₹ bonus after the friend's first successful recharge.
- **Greetings:** birthday, anniversary (users add the date in Edit Profile) and festival greetings; optional daily inspiration push; evening streak reminders.
- **Personalisation with consent** (Profile → My Interests): interests steer recommended astrologers in For You; turning personalisation off stops it.
- **Feedback, surveys, announcements:** Profile → Send Feedback; surveys and announcements are created under Engagement Content; results and feedback in **Engagement → Feedback / Survey results**.
- **Re-engagement:** automatic message to users inactive for N days, at most once every M days, respecting offer opt-outs and quiet hours (Engagement → Settings).
All daily messages go out at the daily horoscope time and need the scheduler (cron).

## Analytics & reports
Admin → **Analytics** (permission "Analytics"), with a date range (presets or custom), grouping by day / week / month, charts and a CSV download on every chart and table:
- **Users:** live now (users / astrologers online, calls and chats in progress, live streams and viewers — refreshes every 30 s), total users, new registrations and active users vs the previous period, DAU / WAU / MAU and stickiness, day-1 / 7 / 30 retention.
- **Engagement:** users and opens per feature (astrology, horoscope, kundli, mantra, bhajan, E-Pooja, temples, live, community, shop, donations, wallet), most-played tracks, community activity.
- **Consultations:** chat / audio / video sessions, minutes, revenue, missed rate, busiest hours, top astrologers, live streams, appointments and pooja bookings.
- **Revenue:** money in by source (recharges, store, donations, poojas, packages), refunds, platform commission, astrologer earnings and payouts, payments by method and status.
- **Notifications:** sent / delivered / opened / clicked per channel, campaign attribution (paid or consulted within 3 days), automatic messages.
- **Funnels & cohorts:** sign-up → consultation, → store order and → seva funnels, weekly retention cohorts.

How it is measured: the API records each person's active days (`daily_active`) and which features they open (`feature_daily`, from the app's API calls — no app tracking code needed); history is back-filled from existing consultations, orders, payments and logins. Email opens use a tracking image (some mail apps block images) and clicks use the campaign's button link; push opens are taps; WhatsApp opens are read receipts — set the webhook URL and verify token from Notifications → Settings in Meta's WhatsApp configuration.

## Users, family profiles & reports
- **Admin → User Management:** totals (active, new, blocked), search by name / phone / email / referral code, filters (city, language, joined, active / inactive, birth details, consulted, wallet, reported), sorting and CSV export. Click a user for the full page: astrology profile and zodiac sign, family profiles, devices, activity summary, **activity timeline** (logins, profile changes, consultations, bookings, orders, payments, reports, admin actions), bookings, wallet & transactions, notification preferences; plus message, wallet credit/debit and block (with a reason).
- **Family profiles:** users add spouse, children, parents… (Profile → Family Profiles). Each has a kundli, daily horoscope and recommendations, and can be shared with an astrologer from the chat ("Share Birth Details" asks whose).
- **For You:** personal recommendations from the sign — today's guidance, lucky colour / number / day / gemstone, mantra and remedy, plus astrologers, products and poojas picked for it (home screen and Profile).
- **Reports:** users report astrologers (profile or chat) and astrologers report users (chat). Admin → Reports (permission "Reports") to read the chat, add a note, block / unblock, resolve or dismiss. Astrologers can also be blocked from Astrologer Management; blocked accounts are logged out everywhere, cannot log in, and blocked astrologers are hidden from users.

## Notifications (email, WhatsApp, push, in-app)
Admin → **Notifications** (super admins, or sub admins given the "Notifications" module):
- **Campaigns** – offers, announcements and festival wishes to users or astrologers, filtered by city, language, zodiac sign, activity, wallet, purchases; personalised with `{{first_name}}`, `{{city}}`, `{{sign}}`, `{{wallet}}`; send now or schedule.
- **Message Templates** – the text of every automatic message (welcome, account changes, bookings and reminders, payment/donation receipts, orders, refunds, chat, calls, live, daily horoscope, birthdays, support replies, astrologer approval and payouts) per channel, with test sending.
- **Delivery Reports** – every message with its status (sent / queued / failed / skipped and why), per-channel delivery rate, retry and "process queue now".
- **Settings** – Firebase (push), reminders, daily horoscope time, birthday wishes, quiet hours, weekly limit for promotions, and the scheduler.

Setup:
1. **Scheduler:** add a cron job every 5 minutes: `php /home/<user>/public_html/api/cron.php` (or open the secret URL shown in Notifications → Settings). Needed for scheduled campaigns, reminders and the daily horoscope; other messages go out immediately.
2. **Email:** SMTP in App Settings → Login methods (otherwise PHP `mail()`).
3. **Push:** create a Firebase project, add an Android app per app, paste Project ID, Sender ID, Web API key, both App IDs and the service account JSON in Notifications → Settings. No `google-services.json` is needed in the apps.
4. **WhatsApp:** connect in App Settings → Login methods, then enter an approved template name per message (Meta only allows approved templates and charges per message; promotional WhatsApp is opt-in).

People choose what they get in the apps under **Profile → Notification Preferences** (per category and channel, plus how often to get offers); marketing emails include a one-click unsubscribe link. Account & security messages always arrive.

## App appearance
**Admin → App Settings → App appearance** sets the apps' primary, accent and header colours (or a preset), the body and heading fonts (any font from fonts.google.com; Poppins and Playfair Display are built in) and the text size, with a live preview. The apps apply it when they open; a new Google font downloads once per phone and then works offline. Hindi and Gujarati text keep the built-in Indian-language fonts as a fallback.

## Community, chat & live
- **Community feed** (user app → Community): a Feed of posts from your communities (or Everyone) and a Communities tab. Members post text + photo, and anyone can like (double-tap a photo), comment and share (native share sheet). Astrologers post from **Profile → My Community**, pin posts and remove comments in the communities they run. Users get a push / in-app message when someone comments on their post.
- **Chat:** real-time chat with photos, camera, **videos** (up to 25 MB; the server's PHP `upload_max_filesize` / `post_max_size` must allow it) and **gifts**; the ⋯ menu reports or blocks the other person; long-press a message to report it.
- **Calls:** audio / video calls with history (Consultations → Chat History filters All / Chat / Audio / Video, plus Missed Calls) and a one-tap **call again** button.
- **Live:** floating reactions (emojis set in Community & Safety), comments, viewer and like counts, and **digital gifts** with full-screen animations (float, burst, rain, spin, glow). Hosts long-press a message to remove it, mute or block the viewer, and can turn comments off; gift totals show on the host screen.
- **Gifts** (Admin → Community → Gifts): name, emoji or picture, price and animation. They are paid from the user's wallet; the astrologer earns the price minus commission (Community & Safety setting, or their normal commission), and it shows in their Earnings. History in **Gift History**.
- **Safety:** report posts, comments, live messages and chat messages (Admin → Reports shows the content with **Hide content / Show again**); block people (Profile → Blocked accounts to undo). Blocking hides their posts, comments and live messages and stops chats and calls in both directions.
- **Admin → Community & Safety:** turn user posts on/off, approve user posts first (approve in Community Posts by setting Status to Visible), block links and phone numbers, banned words, messages-per-minute limit, auto-hide after N reports, live reaction emojis, gifts on/off and gift commission. Moderate in **Community Posts**, **Post Comments** and **Live Chat Messages** (set Status to Hidden).

## Donations, mandirs & e-pooja
- **Donations** (Home → Donation, or Donate on a temple): causes from **Admin → Seva → Donation Categories** (emoji or picture, suggested amounts, optional goal with a progress bar, everywhere or one temple). Pay from the wallet or online (the payment gateway in App Settings). Every paid donation gets a receipt number (DN2026-000123), a receipt message and a printable receipt page (Download / print receipt → save as PDF); history and receipts are in Profile → Pooja Bookings & Donations.
- **Donor privacy:** each donor chooses *name and amount*, *name only* or *anonymous* ("A devotee"). The public "Recent seva" list and the amounts can be switched off in **App Settings → Donations & premium**, where you also set the note printed on receipts.
- **Mandirs:** up to 4 photos (swipe, tap to zoom), timings with an Open now / Closed badge and a timings note, address with directions (latitude / longitude or a Maps link), phone, facilities, live darshan, poojas, pandits and recent donors.
- **E-Pooja:** packages per pooja ("Family (up to 4 names) | 1100", one per line in Admin → E-Pooja), benefits and "what you get" lists, booking with sankalp details, wallet or online payment (paid bookings are confirmed automatically), a reminder the day before (cron), cancel before the pooja day with a refund to the wallet, and status steps Booked → Confirmed → Performed. In **Seva → Pooja Bookings**, set Completed and add the video link: the devotee is told and can watch it from the booking.

## Astro shop & premium
- **Products:** up to 5 photos with swipe, full-screen zoom (pinch / double-tap) and thumbnails; search, filters, cart, coupons, checkout and order tracking as before.
- **Premium membership** (Profile / side menu → Astrovani Premium): plans in **Admin → Premium → Premium Plans** with real perks: store discount %, free delivery, cashback % on paid consultations (credited as bonus balance), check-in coin multiplier, plus extra perk lines. Pay from the wallet or online; buying again extends the membership. Auto-renew takes the price from the wallet when it ends; reminders go out 3 and 1 day before (setting `premium_reminder_days`), then it renews or expires automatically (cron). Members are listed in **Premium Members** (change the end date to extend, or cancel). Turn premium off in App Settings → Donations & premium.
- Consultation booking, availability, payments and reviews, the wallet, coupons, coins / rewards and transaction history work as described above.

## UI, animation & loading (both apps)
- **Splash:** animated 3-second splash (logo, glow, turning zodiac wheel, progress line). Afterwards the app opens the right screen for the login state: onboarding / login, profile setup, or Home (astrologer app: login, verification pending, or Dashboard). The length is `Session.minSplash` in `dharm_core/lib/src/session.dart`.
- **Transitions & micro-animations:** every page fades and glides in (iOS keeps its swipe-back); cards, tiles and buttons shrink slightly when pressed; the bottom bar icons bounce and give a light haptic tap; lists and empty states animate in.
- **Mantra & bhajan player:** tap the mini player (or a playing track) for the full-screen player. It has turning artwork with gold ripples while playing, sound bars, a seek bar, previous / play / next, repeat-one for jaap and a 108-bead jaap counter (tap to count, long-press to reset), plus lyrics.
- **Search bars** type out example searches as their placeholder (Home, Astrologers, Store, Store search, Temples, Categories).
- **Back button on the main screen:** on another tab it returns to Home; on Home it asks "Leaving so soon?" before closing the app.
- **Loading / errors / empty:** shimmer skeletons while loading; friendly offline or server-error screens with **Try again**; illustrated empty states.
- **Responsive:** the phone's text size is respected but kept between 0.85× and 1.35× together with the admin text size, so cards and buttons do not break. On tablets and in landscape the app is shown in a centred phone-width column.

## App content (CMS)
**Admin → App Content** changes what the apps show, without an app update (the apps re-read it when opened or brought back to the foreground):
- **Home layout:** order, show / hide and rename the home sections (banners, quick services, categories, Today, top astrologers, For You, horoscope, store, divine services). **Home Banners** now appear on the Astrovani home as an auto-sliding carousel and can open a temple, astrologer, product, the store, premium, horoscope, kundli, community, mantra, offers or a website.
- **Consultation Categories:** name, the astrologer skill it lists, icon, colour and order (first 6 on the home screen).
- **Legal pages:** Terms, Privacy, Refund, Shipping & Delivery, Disclaimer, Community Guidelines and About, with a "last updated" date shown in the app (Help & Support → Legal & policies).
- **FAQs:** questions by category, searchable in the app (Help & Support → FAQs).
- The dashboard shows a **Needs attention** strip: astrologers to approve, payments and donations to verify, poojas in the next 2 days, orders to ship, refunds, payouts, reports, posts to approve, open tickets and low stock.

## Security & privacy
- **Login codes:** shown in the app only in debug or when **OTP test mode** is on (Admin → Security & Audit). If no SMS / WhatsApp / email provider works, sending fails with a clear message instead of revealing the code. `npm run package` always turns `debug` off in the packaged config.
- **Rate limits:** 5 OTPs per number and 20 per network per hour; 30 OTP checks per 10 minutes; app logins lock for 15 minutes after 8 wrong passwords; admin sign-in locks after 5; sign-ups, email codes, reports and feedback are limited too.
- **Admin security (super admin):** security checks (debug, OTP test mode, OTP provider, payment gateway, cron, HTTPS), signed-in admin sessions with sign-out, optional IP allowlist (it refuses a list that would lock you out), failed sign-ins.
- **Audit log:** every change made in the admin panel (who, what, when, IP, the values sent — passwords and keys hidden) and every admin sign-in.
- **Personal data:** astrologers never receive a user's phone, email or wallet — only name, photo and the birth details needed for a reading.
- **Consent:** users choose "Offers & updates" and "Help improve the app" once after login (Allow all / Only necessary / Customise) and can change it in Profile → Privacy & consent. Offers off unsubscribes them from marketing; analytics off stops feature tracking and deletes what was counted.

## Performance
- API responses are gzip-compressed (about 60% smaller); extra database indexes for chats and payments.
- Polling (chats, live, home badges, astrologer dashboard) pauses while the app is in the background and catches up on return — less battery and data.
- Images are decoded at their display size; always-running animations are isolated so they do not repaint the whole screen.

## Testing & release checklist
Automated (run on the development PC):
- **API:** 11 end-to-end suites (≈280 checks: login, notifications, users, analytics, engagement, community & live, donations & e-pooja, premium, CMS & security, roles) plus a smoke test of every API screen for server errors.
- **App layout:** `cd mobile/dharm_core && flutter test` checks the shared screens at 320, 360, 412 and 800 px wide with large text for overflow, and the background polling pause.

Before each release, on two or three real Android phones (a small ~5", a common ~6.5", and a tablet if possible):
1. Sign up / log in with mobile OTP, email and Google; log out and in again.
2. Recharge the wallet (real gateway), chat and call an astrologer, rate the consultation.
3. Donate (wallet and online), open and download the receipt; book an e-pooja, cancel one.
4. Buy a product (wallet and COD), track the order; buy and auto-renew Premium.
5. Post, like, comment, share and report in the community; watch a live session, send a reaction and a gift.
6. Check notifications (push, email, WhatsApp) arrive, and the links open the right screen.
7. Change something in App Content (hide a home section, edit a banner) and reopen the app: it should appear without an update.
8. Turn on large text and dark/battery saver modes; rotate a tablet; use the app on slow mobile data.

## Login methods
**Admin → App Settings → Login methods** turns each way of logging in on or off, separately for the user app and the astrologer app. The apps show only the options that are on, and the API refuses the others. At least one method must stay on per app.

| Method | What it includes | Needs |
|---|---|---|
| Mobile number + OTP | OTP by SMS, WhatsApp, or WhatsApp with SMS fallback | SMS: your provider's HTTP GET URL with `{phone}` and `{otp}` (MSG91, 2Factor, Fast2SMS…). WhatsApp: Meta WhatsApp Cloud API phone number ID, permanent token and an approved **Authentication** template with a copy-code button (Meta charges per message). |
| Email + password | Sign-up, email verification code, forgot password, login | Emails go through the SMTP server set there (e.g. Hostinger: `smtp.hostinger.com`, 465, SSL), or PHP `mail()` if no SMTP host is set. |
| Google | One-tap Google sign-in; users are created on first login, astrologers must already have an account with that email | Google Cloud Console → Credentials: a **Web** client ID (paste it in admin) plus an **Android** client ID per app with its package name and the SHA-1 of the signing key. |

Without an SMS / WhatsApp / email provider (or with `debug` on in `api/config.php`) the codes are shown in the apps for testing. Secrets (tokens, SMTP password, SMS URL) are stored server-side and never sent to the apps. Both apps also have **Profile → Devices & Sessions** (log out one device or all others; sessions last 90 days from last use) and **Delete Account**.

## Admin panel
- **Dashboard:** users, astrologers, consultations, orders, revenue and payouts with growth, revenue chart, growth bars, consultation types, users by city, recent consultations and orders, pending approvals, support tickets, quick actions and system status; CSV report download.
- **User Management:** block/unblock, credit or debit the wallet (main or bonus balance).
- **Astrologer Management:** approve / reject astrologers who registered from the Pandit app (their ID documents are private and viewable only here), rates, services, commission.
- **Payments & Finance:** payments (UPI verification), wallet ledger, recharge plans, offers & bonuses, refunds, astrologer payouts.
- **E-Commerce:** product categories, products (3 photos, badges, filters), orders (status → the user is notified, tracking ID, cancel = automatic refund), coupons.
- **Marketing & Engagement:** in-app notifications to all users / all astrologers / one person, support tickets (reply → notification).
- Plus the DharmSetu content sections (temples, banners, poojas, horoscope, mantras, communities, live, languages).

## Deploy to Hostinger
1. **Build:** `cd frontend && npm run package` creates `deploy/public_html/` (admin build, `api/`, `.htaccess`, demo images) and `deploy/database/`.
2. **Database:** create a MySQL database and user in hPanel, then import the SQL files in the order above.
3. **Upload** the contents of `deploy/public_html/` into `public_html/`.
4. **Configure** `public_html/api/config.php`: DB details, `'debug' => false`, Agora keys (calls), SMS URL (OTP), Razorpay keys (if used).
5. Make sure `public_html/api/uploads/` is writable (755). `uploads/astro_docs/` must stay protected by its `.htaccess`.
6. Visit `/admin`, change the password, then go through **App Settings** and **Plans & Pricing**.
7. Enable SSL in hPanel.

> To update later, run `npm run package` again and re-upload everything **except** `api/config.php` and `api/uploads/`.
