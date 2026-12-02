-- =========================================================
--  ASTROVANI — FULL DATABASE UPGRADE (safe for an existing live database)
--  Import this ONE file into your existing database (phpMyAdmin > Import).
--  * Creates every missing table and column (base, astrology app, DharmSetu, languages, Astrovani).
--  * Never drops, empties or overwrites existing data: users, astrologers, chats, wallet,
--    temples, settings and translations you edited all stay as they are.
--  * Adds Astrovani demo content only where those tables are still empty
--    (demo astrologers are added only if their emails do not exist).
--  * Safe to import again.
--  Take a backup first (phpMyAdmin > Export).
-- =========================================================
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 1;


-- ---------- base tables (admins, settings) — created only when missing ----------
CREATE TABLE IF NOT EXISTS admins (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name          VARCHAR(100) NOT NULL,
  email         VARCHAR(150) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS admin_tokens (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  admin_id    INT UNSIGNED NOT NULL,
  token_hash  CHAR(64) NOT NULL UNIQUE,
  expires_at  DATETIME NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_admin (admin_id),
  CONSTRAINT fk_tokens_admin FOREIGN KEY (admin_id) REFERENCES admins(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS settings (
  setting_key   VARCHAR(64) PRIMARY KEY,
  setting_value TEXT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Default admin only when there is no admin at all (admin@example.com / admin123 — change it after login)
INSERT INTO admins (name, email, password_hash)
SELECT 'Administrator', 'admin@example.com', '$2y$10$QY7o/0mbofb8Hvto./yPP.DpwSE52OI6.zxjHs7gtkqpRCjaKwFhO'
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM admins);

INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('site_name',        'DreamNest Realty'),
('tagline',          'Find a place you will love to call home'),
('logo',             ''),
('favicon',          ''),
('brand_color',      '#4f46e5'),
('currency_symbol',  '₹'),
('contact_phone',    '+91 98765 43210'),
('whatsapp',         '919876543210'),
('contact_email',    'info@example.com'),
('address',          'Your office address, City, State'),
('office_hours',     'Mon - Sat, 9:30 AM - 7:00 PM'),
('hero_title',       'Find Your Perfect Home, Office or Shop'),
('hero_subtitle',    'Verified rental and sale properties, handpicked for tenants, families and investors.'),
('hero_image',       ''),
('footer_about',     'We help tenants, families and businesses find verified properties for rent, lease and sale with complete transparency.'),
('facebook',         ''),
('instagram',        ''),
('youtube',          ''),
('chatbot_name',     'Nestor'),
('chatbot_welcome',  'Hi! I can help you find properties for rent or sale, answer questions, or connect you with our team.');


-- ================= astro_app.sql =================
-- =========================================================
--  Astrology App tables (Flutter app: users, astrologers, chat, video calls, packages)
--  Import AFTER schema.sql. Safe to import on a live site: it only CREATEs new tables
--  and adds new settings (existing website data is not touched).
-- =========================================================
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS astrologers (
  id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name                VARCHAR(120) NOT NULL,
  email               VARCHAR(150) NOT NULL UNIQUE,      -- login id for the app
  phone               VARCHAR(30)  NULL,
  password_hash       VARCHAR(255) NOT NULL,
  photo               VARCHAR(500) NULL,
  gender              VARCHAR(20)  NULL,
  experience_years    SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  languages           VARCHAR(500) NULL,                 -- JSON array
  skills              VARCHAR(1000) NULL,                -- JSON array (Vedic, Tarot, ...)
  short_bio           VARCHAR(255) NULL,
  bio                 TEXT NULL,
  chat_rate           DECIMAL(10,2) NOT NULL DEFAULT 0,  -- per minute, used when paid mode is enabled
  call_rate           DECIMAL(10,2) NOT NULL DEFAULT 0,  -- per minute (video)
  rating              DECIMAL(3,2) NOT NULL DEFAULT 0,
  rating_count        INT UNSIGNED NOT NULL DEFAULT 0,
  total_consultations INT UNSIGNED NOT NULL DEFAULT 0,
  chat_enabled        TINYINT(1) NOT NULL DEFAULT 1,
  call_enabled        TINYINT(1) NOT NULL DEFAULT 1,
  is_visible          TINYINT(1) NOT NULL DEFAULT 1,     -- shown in the app (admin controlled)
  is_online           TINYINT(1) NOT NULL DEFAULT 0,     -- astrologer's own online switch
  last_seen_at        DATETIME NULL,
  sort_order          INT NOT NULL DEFAULT 0,
  created_at          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at          TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_visible (is_visible, is_online)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS app_users (
  id                INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name              VARCHAR(120) NOT NULL,
  phone             VARCHAR(30)  NOT NULL UNIQUE,
  email             VARCHAR(150) NULL UNIQUE,
  password_hash     VARCHAR(255) NOT NULL,
  gender            VARCHAR(20)  NULL,
  birth_date        DATE NULL,
  birth_time        TIME NULL,
  birth_place       VARCHAR(150) NULL,
  wallet_balance    DECIMAL(12,2) NOT NULL DEFAULT 0,  -- future: wallet based billing
  free_seconds_used INT UNSIGNED NOT NULL DEFAULT 0,   -- future: free trial minutes usage
  status            ENUM('active','blocked') NOT NULL DEFAULT 'active',
  last_seen_at      DATETIME NULL,
  created_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS app_tokens (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_type  ENUM('user','astrologer') NOT NULL,
  owner_id    INT UNSIGNED NOT NULL,
  token_hash  CHAR(64) NOT NULL UNIQUE,
  device      VARCHAR(120) NULL,
  expires_at  DATETIME NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_owner (owner_type, owner_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Plans for the future paid mode (not shown to users while free mode is ON)
CREATE TABLE IF NOT EXISTS packages (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name          VARCHAR(120) NOT NULL,
  description   VARCHAR(500) NULL,
  price         DECIMAL(10,2) NOT NULL DEFAULT 0,
  chat_minutes  INT UNSIGNED NOT NULL DEFAULT 0,
  call_minutes  INT UNSIGNED NOT NULL DEFAULT 0,
  validity_days INT UNSIGNED NOT NULL DEFAULT 30,
  is_active     TINYINT(1) NOT NULL DEFAULT 1,
  sort_order    INT NOT NULL DEFAULT 0,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Packages owned by users (purchased later via payment gateway, or given by admin)
CREATE TABLE IF NOT EXISTS user_packages (
  id                INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id           INT UNSIGNED NOT NULL,
  package_id        INT UNSIGNED NULL,
  package_name      VARCHAR(120) NOT NULL,
  chat_seconds_left INT UNSIGNED NOT NULL DEFAULT 0,
  call_seconds_left INT UNSIGNED NOT NULL DEFAULT 0,
  amount_paid       DECIMAL(10,2) NOT NULL DEFAULT 0,
  payment_ref       VARCHAR(120) NULL,
  status            ENUM('active','expired','cancelled') NOT NULL DEFAULT 'active',
  expires_at        DATETIME NULL,
  created_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_user (user_id, status),
  CONSTRAINT fk_up_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE,
  CONSTRAINT fk_up_package FOREIGN KEY (package_id) REFERENCES packages(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- One conversation per user <-> astrologer pair
CREATE TABLE IF NOT EXISTS conversations (
  id                 INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id            INT UNSIGNED NOT NULL,
  astrologer_id      INT UNSIGNED NOT NULL,
  last_message_id    BIGINT UNSIGNED NULL,
  last_message_at    DATETIME NULL,
  user_last_read_id  BIGINT UNSIGNED NOT NULL DEFAULT 0,
  astro_last_read_id BIGINT UNSIGNED NOT NULL DEFAULT 0,
  user_typing_at     DATETIME NULL,
  astro_typing_at    DATETIME NULL,
  created_at         TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_pair (user_id, astrologer_id),
  INDEX idx_astro (astrologer_id, last_message_at),
  CONSTRAINT fk_conv_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE,
  CONSTRAINT fk_conv_astro FOREIGN KEY (astrologer_id) REFERENCES astrologers(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS messages (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  conversation_id INT UNSIGNED NOT NULL,
  sender_type     ENUM('user','astrologer','system') NOT NULL,
  body            TEXT NOT NULL,
  created_at      DATETIME NOT NULL,
  INDEX idx_conv (conversation_id, id),
  CONSTRAINT fk_msg_conv FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Every chat session / video call. Duration + billing fields are ready for paid mode.
CREATE TABLE IF NOT EXISTS consultations (
  id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id          INT UNSIGNED NOT NULL,
  astrologer_id    INT UNSIGNED NOT NULL,
  conversation_id  INT UNSIGNED NULL,
  type             ENUM('chat','video') NOT NULL,
  status           ENUM('ringing','active','completed','rejected','missed','cancelled') NOT NULL DEFAULT 'active',
  channel_name     VARCHAR(64) NULL,                 -- video call channel (Agora)
  billing_mode     ENUM('free','trial','package','wallet') NOT NULL DEFAULT 'free',
  user_package_id  INT UNSIGNED NULL,
  rate_per_min     DECIMAL(10,2) NOT NULL DEFAULT 0,
  amount           DECIMAL(10,2) NOT NULL DEFAULT 0,
  started_at       DATETIME NULL,
  last_activity_at DATETIME NULL,
  ended_at         DATETIME NULL,
  duration_seconds INT UNSIGNED NOT NULL DEFAULT 0,
  ended_by         VARCHAR(20) NULL,
  created_at       DATETIME NOT NULL,
  INDEX idx_user (user_id, created_at),
  INDEX idx_astro (astrologer_id, status),
  CONSTRAINT fk_cons_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE,
  CONSTRAINT fk_cons_astro FOREIGN KEY (astrologer_id) REFERENCES astrologers(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS astro_reviews (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  consultation_id INT UNSIGNED NOT NULL UNIQUE,
  user_id         INT UNSIGNED NOT NULL,
  astrologer_id   INT UNSIGNED NOT NULL,
  rating          TINYINT UNSIGNED NOT NULL,
  comment         VARCHAR(1000) NULL,
  is_visible      TINYINT(1) NOT NULL DEFAULT 1,
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_astro (astrologer_id, is_visible),
  CONSTRAINT fk_rev_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE,
  CONSTRAINT fk_rev_astro FOREIGN KEY (astrologer_id) REFERENCES astrologers(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- App settings (editable in Admin > Astrology > Plans & Pricing)
INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('app_name',            'AstroTalk Connect'),
('consult_free_mode',   '1'),     -- 1 = chat & video are FREE for everyone (launch period)
('free_trial_minutes',  '5'),     -- used only when free mode is OFF: free minutes per new user
('chat_idle_minutes',   '10'),    -- chat session auto-ends after this much inactivity
('max_call_minutes',    '60'),    -- safety limit for a single video call
('app_support_phone',   '');


-- ================= dharmsetu.sql =================
-- =========================================================
--  DharmSetu content tables (temples, live darshan, e-pooja, donations,
--  mantra & bhajan, horoscope, communities, live satsang, banners)
--  Import AFTER schema.sql and astro_app.sql. Only creates new tables / columns.
--  (Uses "ADD COLUMN IF NOT EXISTS" -> MariaDB 10.3+, which XAMPP and Hostinger use.)
-- =========================================================
SET NAMES utf8mb4;

-- Pandits / astrologers: extra profile fields
ALTER TABLE astrologers
  ADD COLUMN IF NOT EXISTS designation     VARCHAR(60)  NOT NULL DEFAULT 'Pandit' AFTER name,
  ADD COLUMN IF NOT EXISTS temple_id       INT UNSIGNED NULL AFTER designation,
  ADD COLUMN IF NOT EXISTS cover_image     VARCHAR(500) NULL AFTER photo,
  ADD COLUMN IF NOT EXISTS followers_count INT UNSIGNED NOT NULL DEFAULT 0 AFTER total_consultations;

ALTER TABLE app_users
  ADD COLUMN IF NOT EXISTS city VARCHAR(100) NULL AFTER birth_place;

CREATE TABLE IF NOT EXISTS temples (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name            VARCHAR(160) NOT NULL,
  deity           VARCHAR(120) NULL,
  city            VARCHAR(100) NULL,
  state           VARCHAR(100) NULL,
  address         VARCHAR(255) NULL,
  description     TEXT NULL,
  image           VARCHAR(500) NULL,
  open_time       VARCHAR(20)  NULL,
  close_time      VARCHAR(20)  NULL,
  map_url         VARCHAR(500) NULL,
  live_url        VARCHAR(500) NULL,     -- YouTube live / video link for Live Darshan
  is_live         TINYINT(1) NOT NULL DEFAULT 0,
  accepts_donation TINYINT(1) NOT NULL DEFAULT 1,
  rating          DECIMAL(3,2) NOT NULL DEFAULT 0,
  rating_count    INT UNSIGNED NOT NULL DEFAULT 0,
  followers_count INT UNSIGNED NOT NULL DEFAULT 0,
  is_featured     TINYINT(1) NOT NULL DEFAULT 0,
  is_active       TINYINT(1) NOT NULL DEFAULT 1,
  sort_order      INT NOT NULL DEFAULT 0,
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_active (is_active, is_featured)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Daily aarti / pooja timings of a temple ("Today's Pooja")
CREATE TABLE IF NOT EXISTS temple_schedule (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  temple_id  INT UNSIGNED NOT NULL,
  name       VARCHAR(120) NOT NULL,
  time_label VARCHAR(20)  NOT NULL,     -- e.g. 6:00 AM
  sort_order INT NOT NULL DEFAULT 0,
  CONSTRAINT fk_sched_temple FOREIGN KEY (temple_id) REFERENCES temples(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS banners (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title      VARCHAR(160) NOT NULL,
  subtitle   VARCHAR(255) NULL,
  image      VARCHAR(500) NULL,
  button_text VARCHAR(40) NULL,
  link_type  VARCHAR(20) NOT NULL DEFAULT 'none',   -- none | temple | pooja | donation | live | url
  link_id    INT UNSIGNED NULL,
  link_url   VARCHAR(500) NULL,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  sort_order INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E-Pooja catalogue
CREATE TABLE IF NOT EXISTS poojas (
  id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name             VARCHAR(160) NOT NULL,
  category         VARCHAR(20) NOT NULL DEFAULT 'special',   -- special | festival | daily
  temple_id        INT UNSIGNED NULL,
  astrologer_id    INT UNSIGNED NULL,                        -- pandit who performs it
  description      TEXT NULL,
  image            VARCHAR(500) NULL,
  price            DECIMAL(10,2) NOT NULL DEFAULT 0,
  duration_minutes INT UNSIGNED NOT NULL DEFAULT 60,
  is_active        TINYINT(1) NOT NULL DEFAULT 1,
  sort_order       INT NOT NULL DEFAULT 0,
  created_at       TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS pooja_bookings (
  id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id        INT UNSIGNED NOT NULL,
  pooja_id       INT UNSIGNED NULL,
  pooja_name     VARCHAR(160) NOT NULL,
  temple_id      INT UNSIGNED NULL,
  astrologer_id  INT UNSIGNED NULL,
  devotee_name   VARCHAR(120) NOT NULL,
  gotra          VARCHAR(80) NULL,
  phone          VARCHAR(30) NOT NULL,
  booking_date   DATE NOT NULL,
  notes          VARCHAR(1000) NULL,
  amount         DECIMAL(10,2) NOT NULL DEFAULT 0,
  status         VARCHAR(20) NOT NULL DEFAULT 'pending',     -- pending | confirmed | completed | cancelled
  payment_status VARCHAR(20) NOT NULL DEFAULT 'unpaid',      -- unpaid | submitted | paid
  payment_ref    VARCHAR(80) NULL,
  created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_user (user_id),
  INDEX idx_astro (astrologer_id, status),
  CONSTRAINT fk_book_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS donations (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id         INT UNSIGNED NOT NULL,
  temple_id       INT UNSIGNED NULL,
  astrologer_id   INT UNSIGNED NULL,
  live_session_id INT UNSIGNED NULL,
  purpose         VARCHAR(160) NOT NULL DEFAULT 'General Seva',
  amount          DECIMAL(10,2) NOT NULL,
  donor_name      VARCHAR(120) NOT NULL,
  show_name       TINYINT(1) NOT NULL DEFAULT 1,
  message         VARCHAR(500) NULL,
  payment_status  VARCHAR(20) NOT NULL DEFAULT 'unpaid',     -- unpaid | submitted | paid | failed
  payment_ref     VARCHAR(80) NULL,
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_user (user_id),
  INDEX idx_live (live_session_id),
  CONSTRAINT fk_don_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Mantra, aarti, bhajan, chalisa (audio)
CREATE TABLE IF NOT EXISTS media_tracks (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title       VARCHAR(160) NOT NULL,
  category    VARCHAR(20) NOT NULL DEFAULT 'mantra',   -- mantra | aarti | bhajan | chalisa
  deity       VARCHAR(80) NULL,
  artist      VARCHAR(120) NULL,
  audio       VARCHAR(500) NOT NULL,                   -- uploaded file or https URL
  image       VARCHAR(500) NULL,
  duration    VARCHAR(10) NULL,                        -- e.g. 5:24
  lyrics      TEXT NULL,
  plays       INT UNSIGNED NOT NULL DEFAULT 0,
  is_active   TINYINT(1) NOT NULL DEFAULT 1,
  sort_order  INT NOT NULL DEFAULT 0,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Daily horoscope (admin enters per sign per date; app shows the latest entry up to the date)
CREATE TABLE IF NOT EXISTS horoscopes (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  sign         VARCHAR(20) NOT NULL,      -- aries ... pisces
  for_date     DATE NOT NULL,
  prediction   TEXT NOT NULL,
  lucky_color  VARCHAR(40) NULL,
  lucky_number VARCHAR(20) NULL,
  created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_sign_date (sign, for_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS communities (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name          VARCHAR(160) NOT NULL,
  description   VARCHAR(1000) NULL,
  image         VARCHAR(500) NULL,
  temple_id     INT UNSIGNED NULL,
  astrologer_id INT UNSIGNED NULL,          -- pandit who runs it (can post & go live)
  members_count INT UNSIGNED NOT NULL DEFAULT 0,
  is_active     TINYINT(1) NOT NULL DEFAULT 1,
  sort_order    INT NOT NULL DEFAULT 0,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS community_members (
  community_id INT UNSIGNED NOT NULL,
  user_id      INT UNSIGNED NOT NULL,
  created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (community_id, user_id),
  CONSTRAINT fk_cm_comm FOREIGN KEY (community_id) REFERENCES communities(id) ON DELETE CASCADE,
  CONSTRAINT fk_cm_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS community_posts (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  community_id  INT UNSIGNED NOT NULL,
  author_type   VARCHAR(20) NOT NULL DEFAULT 'admin',   -- admin | astrologer
  astrologer_id INT UNSIGNED NULL,
  body          TEXT NOT NULL,
  image         VARCHAR(500) NULL,
  is_active     TINYINT(1) NOT NULL DEFAULT 1,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_comm (community_id, id),
  CONSTRAINT fk_post_comm FOREIGN KEY (community_id) REFERENCES communities(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Users follow pandits and temples
CREATE TABLE IF NOT EXISTS follows (
  user_id     INT UNSIGNED NOT NULL,
  target_type VARCHAR(20) NOT NULL,     -- astrologer | temple
  target_id   INT UNSIGNED NOT NULL,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (user_id, target_type, target_id),
  INDEX idx_target (target_type, target_id),
  CONSTRAINT fk_follow_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Live darshan (YouTube link set by admin) and live satsang (pandit broadcasts from the Pandit app via Agora)
CREATE TABLE IF NOT EXISTS live_sessions (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title         VARCHAR(160) NOT NULL,
  description   VARCHAR(500) NULL,
  source        VARCHAR(10) NOT NULL DEFAULT 'youtube',   -- youtube | agora
  youtube_url   VARCHAR(500) NULL,
  channel_name  VARCHAR(64) NULL,
  thumbnail     VARCHAR(500) NULL,
  temple_id     INT UNSIGNED NULL,
  astrologer_id INT UNSIGNED NULL,
  community_id  INT UNSIGNED NULL,
  status        VARCHAR(10) NOT NULL DEFAULT 'live',      -- scheduled | live | ended
  scheduled_at  DATETIME NULL,
  started_at    DATETIME NULL,
  ended_at      DATETIME NULL,
  peak_viewers  INT UNSIGNED NOT NULL DEFAULT 0,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS live_comments (
  id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  session_id  INT UNSIGNED NOT NULL,
  sender_type VARCHAR(20) NOT NULL,     -- user | astrologer
  sender_id   INT UNSIGNED NOT NULL,
  name        VARCHAR(120) NOT NULL,
  body        VARCHAR(500) NOT NULL,
  kind        VARCHAR(10) NOT NULL DEFAULT 'comment',   -- comment | donation | join
  amount      DECIMAL(10,2) NULL,
  created_at  DATETIME NOT NULL,
  INDEX idx_session (session_id, id),
  CONSTRAINT fk_lc_session FOREIGN KEY (session_id) REFERENCES live_sessions(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS live_presence (
  session_id INT UNSIGNED NOT NULL,
  user_id    INT UNSIGNED NOT NULL,
  last_seen  DATETIME NOT NULL,
  PRIMARY KEY (session_id, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- App settings (Admin > DharmSetu > App Settings)
INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('dharm_app_name',      'DharmSetu'),
('dharm_tagline',       'Bhakti • Seva • Samvaad'),
('dharm_splash_quote',  '|| सर्वे भवन्तु सुखिनः ||'),
('dharm_onboard_title', 'आस्था, सेवा और सच्चे मार्ग का संगम'),
('dharm_onboard_text',  'Bhagwan ki kripa, sadhuon ka margdarshan aur bhakton ka saath – ab ek hi platform par.'),
('dharm_onboard_image', ''),
('upi_id',              ''),
('upi_name',            'DharmSetu'),
('donation_amounts',    '101,501,1001,5001'),
('donation_note',       'Your donation helps in daily pooja, temple maintenance and social welfare activities.');


-- ================= i18n.sql =================
-- =========================================================
--  App language system (import after dharmsetu.sql)
--  - app_languages:    languages shown in the app's language picker
--  - app_translations: UI text per language. lang = 'en' rows are the master list of texts.
--  - translation_cache: cache for optional Google auto-translation of content
--  Manage everything in Admin > DharmSetu App > Languages / Translations.
-- =========================================================
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS app_languages (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code        VARCHAR(10) NOT NULL UNIQUE,      -- en, hi, gu, mr ...
  name        VARCHAR(60) NOT NULL,             -- English name
  native_name VARCHAR(60) NOT NULL,             -- हिन्दी, ગુજરાતી ...
  is_active   TINYINT(1) NOT NULL DEFAULT 1,
  sort_order  INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS app_translations (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  lang       VARCHAR(10) NOT NULL,
  src        VARCHAR(255) COLLATE utf8mb4_bin NOT NULL,  -- English text used in the app (case-sensitive)
  text       TEXT NOT NULL,                     -- translated text
  is_auto    TINYINT(1) NOT NULL DEFAULT 0,     -- 1 = machine translated (review & edit)
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_lang_src (lang, src)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS translation_cache (
  hash       CHAR(40) PRIMARY KEY,
  lang       VARCHAR(10) NOT NULL,
  text       MEDIUMTEXT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO app_languages (code, name, native_name, is_active, sort_order) VALUES
('en', 'English',  'English',  1, 1),
('hi', 'Hindi',    'हिन्दी',    1, 2),
('gu', 'Gujarati', 'ગુજરાતી',   1, 3),
('mr', 'Marathi',  'मराठी',     0, 4),
('bn', 'Bengali',  'বাংলা',     0, 5),
('pa', 'Punjabi',  'ਪੰਜਾਬੀ',    0, 6),
('ta', 'Tamil',    'தமிழ்',     0, 7),
('te', 'Telugu',   'తెలుగు',    0, 8),
('kn', 'Kannada',  'ಕನ್ನಡ',     0, 9),
('ml', 'Malayalam','മലയാളം',   0, 10);

-- Upgrade for installs created before the case-sensitive key fix
ALTER TABLE app_translations MODIFY src VARCHAR(255) COLLATE utf8mb4_bin NOT NULL;


-- ================= translations.sql (missing texts only) =================
-- =========================================================
--  Built-in UI translations (English master list + Hindi + Gujarati).
--  Generated by database/translations_src.py. Import after i18n.sql.
--  Safe to re-import: existing rows are updated.
-- =========================================================
SET NAMES utf8mb4;

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', '  Followers', '  Followers', 0),
('hi', '  Followers', '  फ़ॉलोअर्स', 0),
('gu', '  Followers', '  ફોલોઅર્સ', 0),
('en', '100% Safe & Secure', '100% Safe & Secure', 0),
('hi', '100% Safe & Secure', '100% सुरक्षित', 0),
('gu', '100% Safe & Secure', '100% સુરક્ષિત', 0),
('en', 'Aarti', 'Aarti', 0),
('hi', 'Aarti', 'आरती', 0),
('gu', 'Aarti', 'આરતી', 0),
('en', 'About', 'About', 0),
('hi', 'About', 'परिचय', 0),
('gu', 'About', 'પરિચય', 0),
('en', 'Accept', 'Accept', 0),
('hi', 'Accept', 'स्वीकार करें', 0),
('gu', 'Accept', 'સ્વીકારો', 0),
('en', 'Advanced prediction', 'Advanced prediction', 0),
('hi', 'Advanced prediction', 'उन्नत भविष्यवाणी', 0),
('gu', 'Advanced prediction', 'ઉન્નત ભવિષ્યવાણી', 0),
('en', 'All', 'All', 0),
('hi', 'All', 'सभी', 0),
('gu', 'All', 'બધા', 0),
('en', 'All Signs', 'All Signs', 0),
('hi', 'All Signs', 'सभी राशियाँ', 0),
('gu', 'All Signs', 'બધી રાશિઓ', 0),
('en', 'All cities', 'All cities', 0),
('hi', 'All cities', 'सभी शहर', 0),
('gu', 'All cities', 'બધા શહેરો', 0),
('en', 'Already paid? Enter transaction ID', 'Already paid? Enter transaction ID', 0),
('hi', 'Already paid? Enter transaction ID', 'भुगतान कर दिया? ट्रांज़ैक्शन ID डालें', 0),
('gu', 'Already paid? Enter transaction ID', 'ચુકવણી કરી દીધી? ટ્રાન્ઝેક્શન ID દાખલ કરો', 0),
('en', 'Ask the admin to create a community for you.', 'Ask the admin to create a community for you.', 0),
('hi', 'Ask the admin to create a community for you.', 'अपने लिए समुदाय बनाने हेतु एडमिन से कहें।', 0),
('gu', 'Ask the admin to create a community for you.', 'તમારા માટે સમુદાય બનાવવા એડમિનને કહો.', 0),
('en', 'Be the first to offer seva 🙏', 'Be the first to offer seva 🙏', 0),
('hi', 'Be the first to offer seva 🙏', 'सबसे पहले सेवा अर्पित करें 🙏', 0),
('gu', 'Be the first to offer seva 🙏', 'સૌથી પહેલા સેવા અર્પણ કરો 🙏', 0),
('en', 'Bhajan', 'Bhajan', 0),
('hi', 'Bhajan', 'भजन', 0),
('gu', 'Bhajan', 'ભજન', 0),
('en', 'Bhakti  •  Seva  •  Samvaad', 'Bhakti  •  Seva  •  Samvaad', 0),
('hi', 'Bhakti  •  Seva  •  Samvaad', 'भक्ति  •  सेवा  •  संवाद', 0),
('gu', 'Bhakti  •  Seva  •  Samvaad', 'ભક્તિ  •  સેવા  •  સંવાદ', 0),
('en', 'Birth details', 'Birth details', 0),
('hi', 'Birth details', 'जन्म विवरण', 0),
('gu', 'Birth details', 'જન્મ વિગતો', 0),
('en', 'Birth details (for kundli & horoscope)', 'Birth details (for kundli & horoscope)', 0),
('hi', 'Birth details (for kundli & horoscope)', 'जन्म विवरण (कुंडली और राशिफल के लिए)', 0),
('gu', 'Birth details (for kundli & horoscope)', 'જન્મ વિગતો (કુંડળી અને રાશિફળ માટે)', 0),
('en', 'Book E-Pooja', 'Book E-Pooja', 0),
('hi', 'Book E-Pooja', 'ई-पूजा बुक करें', 0),
('gu', 'Book E-Pooja', 'ઈ-પૂજા બુક કરો', 0),
('en', 'Book Now', 'Book Now', 0),
('hi', 'Book Now', 'अभी बुक करें', 0),
('gu', 'Book Now', 'હમણાં બુક કરો', 0),
('en', 'Book a Pooja', 'Book a Pooja', 0),
('hi', 'Book a Pooja', 'पूजा बुक करें', 0),
('gu', 'Book a Pooja', 'પૂજા બુક કરો', 0),
('en', 'Book an e-pooja from the home screen.', 'Book an e-pooja from the home screen.', 0),
('hi', 'Book an e-pooja from the home screen.', 'होम स्क्रीन से ई-पूजा बुक करें।', 0),
('gu', 'Book an e-pooja from the home screen.', 'હોમ સ્ક્રીન પરથી ઈ-પૂજા બુક કરો.', 0),
('en', 'Book for {amount}', 'Book for {amount}', 0),
('hi', 'Book for {amount}', '{amount} में बुक करें', 0),
('gu', 'Book for {amount}', '{amount} માં બુક કરો', 0),
('en', 'Book pooja from home', 'Book pooja from home', 0),
('hi', 'Book pooja from home', 'घर बैठे पूजा बुक करें', 0),
('gu', 'Book pooja from home', 'ઘરે બેઠા પૂજા બુક કરો', 0),
('en', 'Bookings', 'Bookings', 0),
('hi', 'Bookings', 'बुकिंग', 0),
('gu', 'Bookings', 'બુકિંગ', 0),
('en', 'Booking…', 'Booking…', 0),
('hi', 'Booking…', 'बुक हो रहा है…', 0),
('gu', 'Booking…', 'બુક થઈ રહ્યું છે…', 0),
('en', 'Buy now', 'Buy now', 0),
('hi', 'Buy now', 'अभी खरीदें', 0),
('gu', 'Buy now', 'હમણાં ખરીદો', 0),
('en', 'Call ended', 'Call ended', 0),
('hi', 'Call ended', 'कॉल समाप्त', 0),
('gu', 'Call ended', 'કૉલ સમાપ્ત', 0),
('en', 'Call ended.', 'Call ended.', 0),
('hi', 'Call ended.', 'कॉल समाप्त हुई।', 0),
('gu', 'Call ended.', 'કૉલ સમાપ્ત થયો.', 0),
('en', 'Call not connected', 'Call not connected', 0),
('hi', 'Call not connected', 'कॉल कनेक्ट नहीं हुई', 0),
('gu', 'Call not connected', 'કૉલ કનેક્ટ ન થયો', 0),
('en', 'Caller cancelled the call', 'Caller cancelled the call', 0),
('hi', 'Caller cancelled the call', 'कॉलर ने कॉल रद्द कर दी', 0),
('gu', 'Caller cancelled the call', 'કૉલરે કૉલ રદ કર્યો', 0),
('en', 'Camera and microphone permission is needed for video calls.', 'Camera and microphone permission is needed for video calls.', 0),
('hi', 'Camera and microphone permission is needed for video calls.', 'वीडियो कॉल के लिए कैमरा और माइक्रोफ़ोन की अनुमति आवश्यक है।', 0),
('gu', 'Camera and microphone permission is needed for video calls.', 'વિડિયો કૉલ માટે કેમેરા અને માઇક્રોફોનની પરવાનગી જરૂરી છે.', 0),
('en', 'Camera and microphone permission is needed to go live', 'Camera and microphone permission is needed to go live', 0),
('hi', 'Camera and microphone permission is needed to go live', 'लाइव जाने के लिए कैमरा और माइक्रोफ़ोन की अनुमति आवश्यक है', 0),
('gu', 'Camera and microphone permission is needed to go live', 'લાઇવ થવા માટે કેમેરા અને માઇક્રોફોનની પરવાનગી જરૂરી છે', 0),
('en', 'Camera and microphone permission is required', 'Camera and microphone permission is required', 0),
('hi', 'Camera and microphone permission is required', 'कैमरा और माइक्रोफ़ोन की अनुमति आवश्यक है', 0),
('gu', 'Camera and microphone permission is required', 'કેમેરા અને માઇક્રોફોનની પરવાનગી જરૂરી છે', 0),
('en', 'Camera off', 'Camera off', 0),
('hi', 'Camera off', 'कैमरा बंद', 0),
('gu', 'Camera off', 'કેમેરા બંધ', 0),
('en', 'Camera on', 'Camera on', 0),
('hi', 'Camera on', 'कैमरा चालू', 0),
('gu', 'Camera on', 'કેમેરા ચાલુ', 0),
('en', 'Cancel', 'Cancel', 0),
('hi', 'Cancel', 'रद्द करें', 0),
('gu', 'Cancel', 'રદ કરો', 0),
('en', 'Chalisa', 'Chalisa', 0),
('hi', 'Chalisa', 'चालीसा', 0),
('gu', 'Chalisa', 'ચાલીસા', 0),
('en', 'Change password', 'Change password', 0),
('hi', 'Change password', 'पासवर्ड बदलें', 0),
('gu', 'Change password', 'પાસવર્ડ બદલો', 0),
('en', 'Chat', 'Chat', 0),
('hi', 'Chat', 'चैट', 0),
('gu', 'Chat', 'ચેટ', 0),
('en', 'Chat & video consultations are FREE for a limited time!', 'Chat & video consultations are FREE for a limited time!', 0),
('hi', 'Chat & video consultations are FREE for a limited time!', 'सीमित समय के लिए चैट और वीडियो परामर्श निःशुल्क!', 0),
('gu', 'Chat & video consultations are FREE for a limited time!', 'મર્યાદિત સમય માટે ચેટ અને વિડિયો પરામર્શ મફત!', 0),
('en', 'Chat | Call | Video', 'Chat | Call | Video', 0),
('hi', 'Chat | Call | Video', 'चैट | कॉल | वीडियो', 0),
('gu', 'Chat | Call | Video', 'ચેટ | કૉલ | વિડિયો', 0),
('en', 'Chats', 'Chats', 0),
('hi', 'Chats', 'चैट्स', 0),
('gu', 'Chats', 'ચેટ્સ', 0),
('en', 'Check back during aarti time 🙏', 'Check back during aarti time 🙏', 0),
('hi', 'Check back during aarti time 🙏', 'आरती के समय फिर देखें 🙏', 0),
('gu', 'Check back during aarti time 🙏', 'આરતીના સમયે ફરી જુઓ 🙏', 0),
('en', 'Choose a package', 'Choose a package', 0),
('hi', 'Choose a package', 'पैकेज चुनें', 0),
('gu', 'Choose a package', 'પેકેજ પસંદ કરો', 0),
('en', 'Choose language', 'Choose language', 0),
('hi', 'Choose language', 'भाषा चुनें', 0),
('gu', 'Choose language', 'ભાષા પસંદ કરો', 0),
('en', 'Close', 'Close', 0),
('hi', 'Close', 'बंद करें', 0),
('gu', 'Close', 'બંધ કરો', 0),
('en', 'Coming soon', 'Coming soon', 0),
('hi', 'Coming soon', 'जल्द आ रहा है', 0),
('gu', 'Coming soon', 'ટૂંક સમયમાં', 0),
('en', 'Communities', 'Communities', 0),
('hi', 'Communities', 'समुदाय', 0),
('gu', 'Communities', 'સમુદાયો', 0),
('en', 'Community', 'Community', 0),
('hi', 'Community', 'समुदाय', 0),
('gu', 'Community', 'સમુદાય', 0),
('en', 'Community host', 'Community host', 0),
('hi', 'Community host', 'समुदाय संचालक', 0),
('gu', 'Community host', 'સમુદાય સંચાલક', 0),
('en', 'Community update', 'Community update', 0),
('hi', 'Community update', 'समुदाय अपडेट', 0),
('gu', 'Community update', 'સમુદાય અપડેટ', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', 'Completed', 'Completed', 0),
('hi', 'Completed', 'पूर्ण', 0),
('gu', 'Completed', 'પૂર્ણ', 0),
('en', 'Confirm', 'Confirm', 0),
('hi', 'Confirm', 'पुष्टि करें', 0),
('gu', 'Confirm', 'પુષ્ટિ કરો', 0),
('en', 'Confirm new password', 'Confirm new password', 0),
('hi', 'Confirm new password', 'नया पासवर्ड पुष्टि करें', 0),
('gu', 'Confirm new password', 'નવો પાસવર્ડ પુષ્ટિ કરો', 0),
('en', 'Confirmed', 'Confirmed', 0),
('hi', 'Confirmed', 'पुष्ट', 0),
('gu', 'Confirmed', 'પુષ્ટ', 0),
('en', 'Connecting to live…', 'Connecting to live…', 0),
('hi', 'Connecting to live…', 'लाइव से जुड़ रहे हैं…', 0),
('gu', 'Connecting to live…', 'લાઇવ સાથે જોડાઈ રહ્યા છીએ…', 0),
('en', 'Connecting…', 'Connecting…', 0),
('hi', 'Connecting…', 'जुड़ रहे हैं…', 0),
('gu', 'Connecting…', 'જોડાઈ રહ્યા છીએ…', 0),
('en', 'Consultation History', 'Consultation History', 0),
('hi', 'Consultation History', 'परामर्श इतिहास', 0),
('gu', 'Consultation History', 'પરામર્શ ઇતિહાસ', 0),
('en', 'Consultation history', 'Consultation history', 0),
('hi', 'Consultation history', 'परामर्श इतिहास', 0),
('gu', 'Consultation history', 'પરામર્શ ઇતિહાસ', 0),
('en', 'Consultation in progress', 'Consultation in progress', 0),
('hi', 'Consultation in progress', 'परामर्श जारी है', 0),
('gu', 'Consultation in progress', 'પરામર્શ ચાલુ છે', 0),
('en', 'Consultations are free right now', 'Consultations are free right now', 0),
('hi', 'Consultations are free right now', 'अभी परामर्श निःशुल्क हैं', 0),
('gu', 'Consultations are free right now', 'હાલ પરામર્શ મફત છે', 0),
('en', 'Continue', 'Continue', 0),
('hi', 'Continue', 'जारी रखें', 0),
('gu', 'Continue', 'ચાલુ રાખો', 0),
('en', 'Continue as guest', 'Continue as guest', 0),
('hi', 'Continue as guest', 'अतिथि के रूप में जारी रखें', 0),
('gu', 'Continue as guest', 'મહેમાન તરીકે ચાલુ રાખો', 0),
('en', 'Could not load', 'Could not load', 0),
('hi', 'Could not load', 'लोड नहीं हो सका', 0),
('gu', 'Could not load', 'લોડ થઈ શક્યું નહીં', 0),
('en', 'Could not open the link', 'Could not open the link', 0),
('hi', 'Could not open the link', 'लिंक नहीं खुल सका', 0),
('gu', 'Could not open the link', 'લિંક ખોલી શકાઈ નહીં', 0),
('en', 'Create a free account to chat with pandits, book poojas, donate and follow temples.', 'Create a free account to chat with pandits, book poojas, donate and follow temples.', 0),
('hi', 'Create a free account to chat with pandits, book poojas, donate and follow temples.', 'पंडित जी से चैट, पूजा बुकिंग, दान और मंदिर फ़ॉलो करने के लिए निःशुल्क खाता बनाएँ।', 0),
('gu', 'Create a free account to chat with pandits, book poojas, donate and follow temples.', 'પંડિતજી સાથે ચેટ, પૂજા બુકિંગ, દાન અને મંદિર ફોલો કરવા માટે મફત ખાતું બનાવો.', 0),
('en', 'Create account', 'Create account', 0),
('hi', 'Create account', 'खाता बनाएँ', 0),
('gu', 'Create account', 'ખાતું બનાવો', 0),
('en', 'Create free account', 'Create free account', 0),
('hi', 'Create free account', 'निःशुल्क खाता बनाएँ', 0),
('gu', 'Create free account', 'મફત ખાતું બનાવો', 0),
('en', 'Current password', 'Current password', 0),
('hi', 'Current password', 'वर्तमान पासवर्ड', 0),
('gu', 'Current password', 'વર્તમાન પાસવર્ડ', 0),
('en', 'Custom amount', 'Custom amount', 0),
('hi', 'Custom amount', 'अपनी राशि', 0),
('gu', 'Custom amount', 'તમારી રકમ', 0),
('en', 'Daily', 'Daily', 0),
('hi', 'Daily', 'दैनिक', 0),
('gu', 'Daily', 'દૈનિક', 0),
('en', 'Daily & Kundli', 'Daily & Kundli', 0),
('hi', 'Daily & Kundli', 'दैनिक और कुंडली', 0),
('gu', 'Daily & Kundli', 'દૈનિક અને કુંડળી', 0),
('en', 'Daily Horoscope', 'Daily Horoscope', 0),
('hi', 'Daily Horoscope', 'दैनिक राशिफल', 0),
('gu', 'Daily Horoscope', 'દૈનિક રાશિફળ', 0),
('en', 'Darshan', 'Darshan', 0),
('hi', 'Darshan', 'दर्शन', 0),
('gu', 'Darshan', 'દર્શન', 0),
('en', 'Darshan {time}', 'Darshan {time}', 0),
('hi', 'Darshan {time}', 'दर्शन {time}', 0),
('gu', 'Darshan {time}', 'દર્શન {time}', 0),
('en', 'Date of birth', 'Date of birth', 0),
('hi', 'Date of birth', 'जन्म तिथि', 0),
('gu', 'Date of birth', 'જન્મ તારીખ', 0),
('en', 'Decline', 'Decline', 0),
('hi', 'Decline', 'अस्वीकार करें', 0),
('gu', 'Decline', 'નકારો', 0),
('en', 'Detailed birth chart', 'Detailed birth chart', 0),
('hi', 'Detailed birth chart', 'विस्तृत जन्म कुंडली', 0),
('gu', 'Detailed birth chart', 'વિગતવાર જન્મ કુંડળી', 0),
('en', 'Devotee', 'Devotee', 0),
('hi', 'Devotee', 'भक्त', 0),
('gu', 'Devotee', 'ભક્ત', 0),
('en', 'Devotee name *', 'Devotee name *', 0),
('hi', 'Devotee name *', 'भक्त का नाम *', 0),
('gu', 'Devotee name *', 'ભક્તનું નામ *', 0),
('en', 'Devotees can chat & video call you', 'Devotees can chat & video call you', 0),
('hi', 'Devotees can chat & video call you', 'भक्त आपसे चैट और वीडियो कॉल कर सकते हैं', 0),
('gu', 'Devotees can chat & video call you', 'ભક્તો તમારી સાથે ચેટ અને વિડિયો કૉલ કરી શકે છે', 0),
('en', 'DharmSetu', 'DharmSetu', 0),
('hi', 'DharmSetu', 'धर्मसेतु', 0),
('gu', 'DharmSetu', 'ધર્મસેતુ', 0),
('en', 'DharmSetu Pandit', 'DharmSetu Pandit', 0),
('hi', 'DharmSetu Pandit', 'धर्मसेतु पंडित', 0),
('gu', 'DharmSetu Pandit', 'ધર્મસેતુ પંડિત', 0),
('en', 'Directions', 'Directions', 0),
('hi', 'Directions', 'रास्ता', 0),
('gu', 'Directions', 'રસ્તો', 0),
('en', 'Discover', 'Discover', 0),
('hi', 'Discover', 'खोजें', 0),
('gu', 'Discover', 'શોધો', 0),
('en', 'Discover Communities', 'Discover Communities', 0),
('hi', 'Discover Communities', 'समुदाय खोजें', 0),
('gu', 'Discover Communities', 'સમુદાયો શોધો', 0),
('en', 'Donate', 'Donate', 0),
('hi', 'Donate', 'दान करें', 0),
('gu', 'Donate', 'દાન કરો', 0),
('en', 'Donate Now', 'Donate Now', 0),
('hi', 'Donate Now', 'अभी दान करें', 0),
('gu', 'Donate Now', 'હમણાં દાન કરો', 0),
('en', 'Donate {amount}', 'Donate {amount}', 0),
('hi', 'Donate {amount}', '{amount} दान करें', 0),
('gu', 'Donate {amount}', '{amount} દાન કરો', 0),
('en', 'Donation', 'Donation', 0),
('hi', 'Donation', 'दान', 0),
('gu', 'Donation', 'દાન', 0),
('en', 'Donation registered 🙏', 'Donation registered 🙏', 0),
('hi', 'Donation registered 🙏', 'दान दर्ज हो गया 🙏', 0),
('gu', 'Donation registered 🙏', 'દાન નોંધાયું 🙏', 0),
('en', 'Done', 'Done', 0),
('hi', 'Done', 'हो गया', 0),
('gu', 'Done', 'થઈ ગયું', 0),
('en', 'E-Pooja', 'E-Pooja', 0),
('hi', 'E-Pooja', 'ई-पूजा', 0),
('gu', 'E-Pooja', 'ઈ-પૂજા', 0),
('en', 'END', 'END', 0),
('hi', 'END', 'समाप्त', 0),
('gu', 'END', 'સમાપ્ત', 0),
('en', 'Earpiece', 'Earpiece', 0),
('hi', 'Earpiece', 'ईयरपीस', 0),
('gu', 'Earpiece', 'ઇયરપીસ', 0),
('en', 'Edit profile', 'Edit profile', 0),
('hi', 'Edit profile', 'प्रोफ़ाइल संपादित करें', 0),
('gu', 'Edit profile', 'પ્રોફાઇલ સંપાદિત કરો', 0),
('en', 'Email', 'Email', 0),
('hi', 'Email', 'ईमेल', 0),
('gu', 'Email', 'ઈમેલ', 0),
('en', 'Email (optional)', 'Email (optional)', 0),
('hi', 'Email (optional)', 'ईमेल (वैकल्पिक)', 0),
('gu', 'Email (optional)', 'ઈમેલ (વૈકલ્પિક)', 0),
('en', 'Email or mobile', 'Email or mobile', 0),
('hi', 'Email or mobile', 'ईमेल या मोबाइल', 0),
('gu', 'Email or mobile', 'ઈમેલ અથવા મોબાઇલ', 0),
('en', 'End', 'End', 0),
('hi', 'End', 'समाप्त', 0),
('gu', 'End', 'સમાપ્ત', 0),
('en', 'End chat', 'End chat', 0),
('hi', 'End chat', 'चैट समाप्त करें', 0),
('gu', 'End chat', 'ચેટ સમાપ્ત કરો', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', 'End live', 'End live', 0),
('hi', 'End live', 'लाइव समाप्त करें', 0),
('gu', 'End live', 'લાઇવ સમાપ્ત કરો', 0),
('en', 'End live?', 'End live?', 0),
('hi', 'End live?', 'लाइव समाप्त करें?', 0),
('gu', 'End live?', 'લાઇવ સમાપ્ત કરવું છે?', 0),
('en', 'End this chat?', 'End this chat?', 0),
('hi', 'End this chat?', 'यह चैट समाप्त करें?', 0),
('gu', 'End this chat?', 'આ ચેટ સમાપ્ત કરવી છે?', 0),
('en', 'Enjoy unlimited chat and video consultations during our launch period.', 'Enjoy unlimited chat and video consultations during our launch period.', 0),
('hi', 'Enjoy unlimited chat and video consultations during our launch period.', 'लॉन्च अवधि में असीमित चैट और वीडियो परामर्श का आनंद लें।', 0),
('gu', 'Enjoy unlimited chat and video consultations during our launch period.', 'લૉન્ચ સમયગાળા દરમિયાન અમર્યાદિત ચેટ અને વિડિયો પરામર્શનો આનંદ લો.', 0),
('en', 'Enter a valid phone', 'Enter a valid phone', 0),
('hi', 'Enter a valid phone', 'सही फ़ोन नंबर डालें', 0),
('gu', 'Enter a valid phone', 'સાચો ફોન નંબર દાખલ કરો', 0),
('en', 'Enter custom amount', 'Enter custom amount', 0),
('hi', 'Enter custom amount', 'अपनी राशि डालें', 0),
('gu', 'Enter custom amount', 'તમારી રકમ દાખલ કરો', 0),
('en', 'Everything is FREE right now!', 'Everything is FREE right now!', 0),
('hi', 'Everything is FREE right now!', 'अभी सब कुछ निःशुल्क है!', 0),
('gu', 'Everything is FREE right now!', 'હાલ બધું મફત છે!', 0),
('en', 'FREE', 'FREE', 0),
('hi', 'FREE', 'निःशुल्क', 0),
('gu', 'FREE', 'મફત', 0),
('en', 'Featured', 'Featured', 0),
('hi', 'Featured', 'विशेष', 0),
('gu', 'Featured', 'વિશેષ', 0),
('en', 'Festival', 'Festival', 0),
('hi', 'Festival', 'त्योहार', 0),
('gu', 'Festival', 'તહેવાર', 0),
('en', 'Flip', 'Flip', 0),
('hi', 'Flip', 'पलटें', 0),
('gu', 'Flip', 'ફેરવો', 0),
('en', 'Follow', 'Follow', 0),
('hi', 'Follow', 'फ़ॉलो करें', 0),
('gu', 'Follow', 'ફોલો કરો', 0),
('en', 'Followed {t}', 'Followed {t}', 0),
('hi', 'Followed {t}', '{t} फ़ॉलो किया', 0),
('gu', 'Followed {t}', '{t} ફોલો કર્યું', 0),
('en', 'Followers', 'Followers', 0),
('hi', 'Followers', 'फ़ॉलोअर्स', 0),
('gu', 'Followers', 'ફોલોઅર્સ', 0),
('en', 'Following', 'Following', 0),
('hi', 'Following', 'फ़ॉलो कर रहे हैं', 0),
('gu', 'Following', 'ફોલો કરી રહ્યા છો', 0),
('en', 'Free consultation in progress', 'Free consultation in progress', 0),
('hi', 'Free consultation in progress', 'निःशुल्क परामर्श जारी है', 0),
('gu', 'Free consultation in progress', 'મફત પરામર્શ ચાલુ છે', 0),
('en', 'Full name', 'Full name', 0),
('hi', 'Full name', 'पूरा नाम', 0),
('gu', 'Full name', 'પૂરું નામ', 0),
('en', 'Full name *', 'Full name *', 0),
('hi', 'Full name *', 'पूरा नाम *', 0),
('gu', 'Full name *', 'પૂરું નામ *', 0),
('en', 'Gender', 'Gender', 0),
('hi', 'Gender', 'लिंग', 0),
('gu', 'Gender', 'લિંગ', 0),
('en', 'Get Started', 'Get Started', 0),
('hi', 'Get Started', 'शुरू करें', 0),
('gu', 'Get Started', 'શરૂ કરો', 0),
('en', 'Go Live', 'Go Live', 0),
('hi', 'Go Live', 'लाइव जाएँ', 0),
('gu', 'Go Live', 'લાઇવ થાઓ', 0),
('en', 'Go Live (Satsang)', 'Go Live (Satsang)', 0),
('hi', 'Go Live (Satsang)', 'लाइव जाएँ (सत्संग)', 0),
('gu', 'Go Live (Satsang)', 'લાઇવ થાઓ (સત્સંગ)', 0),
('en', 'Go Live Now', 'Go Live Now', 0),
('hi', 'Go Live Now', 'अभी लाइव जाएँ', 0),
('gu', 'Go Live Now', 'હમણાં લાઇવ થાઓ', 0),
('en', 'Go online to receive calls', 'Go online to receive calls', 0),
('hi', 'Go online to receive calls', 'कॉल पाने के लिए ऑनलाइन हों', 0),
('gu', 'Go online to receive calls', 'કૉલ મેળવવા ઓનલાઇન થાઓ', 0),
('en', 'Gotra', 'Gotra', 0),
('hi', 'Gotra', 'गोत्र', 0),
('gu', 'Gotra', 'ગોત્ર', 0),
('en', 'Home', 'Home', 0),
('hi', 'Home', 'होम', 0),
('gu', 'Home', 'હોમ', 0),
('en', 'Horoscope', 'Horoscope', 0),
('hi', 'Horoscope', 'राशिफल', 0),
('gu', 'Horoscope', 'રાશિફળ', 0),
('en', 'Horoscope will be updated soon. 🙏', 'Horoscope will be updated soon. 🙏', 0),
('hi', 'Horoscope will be updated soon. 🙏', 'राशिफल जल्द अपडेट होगा। 🙏', 0),
('gu', 'Horoscope will be updated soon. 🙏', 'રાશિફળ ટૂંક સમયમાં અપડેટ થશે. 🙏', 0),
('en', 'Host', 'Host', 0),
('hi', 'Host', 'होस्ट', 0),
('gu', 'Host', 'હોસ્ટ', 0),
('en', 'I already have an account', 'I already have an account', 0),
('hi', 'I already have an account', 'मेरा खाता पहले से है', 0),
('gu', 'I already have an account', 'મારું ખાતું પહેલેથી છે', 0),
('en', 'I have paid', 'I have paid', 0),
('hi', 'I have paid', 'मैंने भुगतान कर दिया', 0),
('gu', 'I have paid', 'મેં ચુકવણી કરી દીધી', 0),
('en', 'Incoming video call', 'Incoming video call', 0),
('hi', 'Incoming video call', 'इनकमिंग वीडियो कॉल', 0),
('gu', 'Incoming video call', 'આવતો વિડિયો કૉલ', 0),
('en', 'It takes less than a minute 🙏', 'It takes less than a minute 🙏', 0),
('hi', 'It takes less than a minute 🙏', 'इसमें एक मिनट से भी कम समय लगता है 🙏', 0),
('gu', 'It takes less than a minute 🙏', 'આમાં એક મિનિટથી પણ ઓછો સમય લાગે છે 🙏', 0),
('en', 'Jai Shree Krishna 🙏', 'Jai Shree Krishna 🙏', 0),
('hi', 'Jai Shree Krishna 🙏', 'जय श्री कृष्ण 🙏', 0),
('gu', 'Jai Shree Krishna 🙏', 'જય શ્રી કૃષ્ણ 🙏', 0),
('en', 'Join', 'Join', 0),
('hi', 'Join', 'जुड़ें', 0),
('gu', 'Join', 'જોડાઓ', 0),
('en', 'Join Community', 'Join Community', 0),
('hi', 'Join Community', 'समुदाय से जुड़ें', 0),
('gu', 'Join Community', 'સમુદાયમાં જોડાઓ', 0),
('en', 'Join Live Satsang', 'Join Live Satsang', 0),
('hi', 'Join Live Satsang', 'लाइव सत्संग से जुड़ें', 0),
('gu', 'Join Live Satsang', 'લાઇવ સત્સંગમાં જોડાઓ', 0),
('en', 'Join now', 'Join now', 0),
('hi', 'Join now', 'अभी जुड़ें', 0),
('gu', 'Join now', 'હમણાં જોડાઓ', 0),
('en', 'Joined — tap to leave', 'Joined — tap to leave', 0),
('hi', 'Joined — tap to leave', 'जुड़ गए — छोड़ने के लिए टैप करें', 0),
('gu', 'Joined — tap to leave', 'જોડાયા — છોડવા ટેપ કરો', 0),
('en', 'KP Astrology', 'KP Astrology', 0),
('hi', 'KP Astrology', 'केपी ज्योतिष', 0),
('gu', 'KP Astrology', 'કેપી જ્યોતિષ', 0),
('en', 'Kundli', 'Kundli', 0),
('hi', 'Kundli', 'कुंडली', 0),
('gu', 'Kundli', 'કુંડળી', 0),
('en', 'Kundli Matching', 'Kundli Matching', 0),
('hi', 'Kundli Matching', 'कुंडली मिलान', 0),
('gu', 'Kundli Matching', 'કુંડળી મેળાપ', 0),
('en', 'Language', 'Language', 0),
('hi', 'Language', 'भाषा', 0),
('gu', 'Language', 'ભાષા', 0),
('en', 'Listen & play', 'Listen & play', 0),
('hi', 'Listen & play', 'सुनें और चलाएँ', 0),
('gu', 'Listen & play', 'સાંભળો અને વગાડો', 0),
('en', 'Live', 'Live', 0),
('hi', 'Live', 'लाइव', 0),
('gu', 'Live', 'લાઇવ', 0),
('en', 'Live Chat', 'Live Chat', 0),
('hi', 'Live Chat', 'लाइव चैट', 0),
('gu', 'Live Chat', 'લાઇવ ચેટ', 0),
('en', 'Live Darshan', 'Live Darshan', 0),
('hi', 'Live Darshan', 'लाइव दर्शन', 0),
('gu', 'Live Darshan', 'લાઇવ દર્શન', 0),
('en', 'Live Darshan & Satsang', 'Live Darshan & Satsang', 0),
('hi', 'Live Darshan & Satsang', 'लाइव दर्शन और सत्संग', 0),
('gu', 'Live Darshan & Satsang', 'લાઇવ દર્શન અને સત્સંગ', 0),
('en', 'Live Darshan Available', 'Live Darshan Available', 0),
('hi', 'Live Darshan Available', 'लाइव दर्शन उपलब्ध', 0),
('gu', 'Live Darshan Available', 'લાઇવ દર્શન ઉપલબ્ધ', 0),
('en', 'Live Now', 'Live Now', 0),
('hi', 'Live Now', 'अभी लाइव', 0),
('gu', 'Live Now', 'હમણાં લાઇવ', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', 'Live Satsang', 'Live Satsang', 0),
('hi', 'Live Satsang', 'लाइव सत्संग', 0),
('gu', 'Live Satsang', 'લાઇવ સત્સંગ', 0),
('en', 'Live ended 🙏', 'Live ended 🙏', 0),
('hi', 'Live ended 🙏', 'लाइव समाप्त 🙏', 0),
('gu', 'Live ended 🙏', 'લાઇવ સમાપ્ત 🙏', 0),
('en', 'Live has ended', 'Live has ended', 0),
('hi', 'Live has ended', 'लाइव समाप्त हो गया', 0),
('gu', 'Live has ended', 'લાઇવ સમાપ્ત થઈ ગયું', 0),
('en', 'Log in with your mobile number or email', 'Log in with your mobile number or email', 0),
('hi', 'Log in with your mobile number or email', 'अपने मोबाइल नंबर या ईमेल से लॉगिन करें', 0),
('gu', 'Log in with your mobile number or email', 'તમારા મોબાઇલ નંબર અથવા ઈમેલથી લૉગિન કરો', 0),
('en', 'Log out', 'Log out', 0),
('hi', 'Log out', 'लॉग आउट', 0),
('gu', 'Log out', 'લૉગ આઉટ', 0),
('en', 'Log out?', 'Log out?', 0),
('hi', 'Log out?', 'लॉग आउट करें?', 0),
('gu', 'Log out?', 'લૉગ આઉટ કરવું છે?', 0),
('en', 'Login', 'Login', 0),
('hi', 'Login', 'लॉगिन', 0),
('gu', 'Login', 'લૉગિન', 0),
('en', 'Login / Sign up', 'Login / Sign up', 0),
('hi', 'Login / Sign up', 'लॉगिन / साइन अप', 0),
('gu', 'Login / Sign up', 'લૉગિન / સાઇન અપ', 0),
('en', 'Login to chat with pandits and astrologers', 'Login to chat with pandits and astrologers', 0),
('hi', 'Login to chat with pandits and astrologers', 'पंडित और ज्योतिषी से चैट के लिए लॉगिन करें', 0),
('gu', 'Login to chat with pandits and astrologers', 'પંડિત અને જ્યોતિષી સાથે ચેટ માટે લૉગિન કરો', 0),
('en', 'Login to continue', 'Login to continue', 0),
('hi', 'Login to continue', 'जारी रखने के लिए लॉगिन करें', 0),
('gu', 'Login to continue', 'ચાલુ રાખવા લૉગિન કરો', 0),
('en', 'Login to see your poojas, donations and consultations', 'Login to see your poojas, donations and consultations', 0),
('hi', 'Login to see your poojas, donations and consultations', 'अपनी पूजा, दान और परामर्श देखने के लिए लॉगिन करें', 0),
('gu', 'Login to see your poojas, donations and consultations', 'તમારી પૂજા, દાન અને પરામર્શ જોવા લૉગિન કરો', 0),
('en', 'Login with the details given by admin', 'Login with the details given by admin', 0),
('hi', 'Login with the details given by admin', 'एडमिन द्वारा दिए गए विवरण से लॉगिन करें', 0),
('gu', 'Login with the details given by admin', 'એડમિને આપેલી વિગતોથી લૉગિન કરો', 0),
('en', 'Lucky Colour', 'Lucky Colour', 0),
('hi', 'Lucky Colour', 'शुभ रंग', 0),
('gu', 'Lucky Colour', 'શુભ રંગ', 0),
('en', 'Lucky Number', 'Lucky Number', 0),
('hi', 'Lucky Number', 'शुभ अंक', 0),
('gu', 'Lucky Number', 'શુભ અંક', 0),
('en', 'Lyrics', 'Lyrics', 0),
('hi', 'Lyrics', 'बोल', 0),
('gu', 'Lyrics', 'શબ્દો', 0),
('en', 'Make a Donation', 'Make a Donation', 0),
('hi', 'Make a Donation', 'दान करें', 0),
('gu', 'Make a Donation', 'દાન કરો', 0),
('en', 'Managed by the admin. Contact admin to update.', 'Managed by the admin. Contact admin to update.', 0),
('hi', 'Managed by the admin. Contact admin to update.', 'एडमिन द्वारा प्रबंधित। बदलाव के लिए एडमिन से संपर्क करें।', 0),
('gu', 'Managed by the admin. Contact admin to update.', 'એડમિન દ્વારા સંચાલિત. ફેરફાર માટે એડમિનનો સંપર્ક કરો.', 0),
('en', 'Mandir', 'Mandir', 0),
('hi', 'Mandir', 'मंदिर', 0),
('gu', 'Mandir', 'મંદિર', 0),
('en', 'Mandir  •  Pandit  •  Astrology  •  Community', 'Mandir  •  Pandit  •  Astrology  •  Community', 0),
('hi', 'Mandir  •  Pandit  •  Astrology  •  Community', 'मंदिर  •  पंडित  •  ज्योतिष  •  समुदाय', 0),
('gu', 'Mandir  •  Pandit  •  Astrology  •  Community', 'મંદિર  •  પંડિત  •  જ્યોતિષ  •  સમુદાય', 0),
('en', 'Mantra', 'Mantra', 0),
('hi', 'Mantra', 'मंत्र', 0),
('gu', 'Mantra', 'મંત્ર', 0),
('en', 'Mantra & Bhajan', 'Mantra & Bhajan', 0),
('hi', 'Mantra & Bhajan', 'मंत्र और भजन', 0),
('gu', 'Mantra & Bhajan', 'મંત્ર અને ભજન', 0),
('en', 'Mark completed', 'Mark completed', 0),
('hi', 'Mark completed', 'पूर्ण चिह्नित करें', 0),
('gu', 'Mark completed', 'પૂર્ણ તરીકે ચિહ્નિત કરો', 0),
('en', 'Minimum 6 characters', 'Minimum 6 characters', 0),
('hi', 'Minimum 6 characters', 'कम से कम 6 अक्षर', 0),
('gu', 'Minimum 6 characters', 'ઓછામાં ઓછા 6 અક્ષરો', 0),
('en', 'Missed call from {name}', 'Missed call from {name}', 0),
('hi', 'Missed call from {name}', '{name} की मिस्ड कॉल', 0),
('gu', 'Missed call from {name}', '{name} નો મિસ્ડ કૉલ', 0),
('en', 'Mobile number *', 'Mobile number *', 0),
('hi', 'Mobile number *', 'मोबाइल नंबर *', 0),
('gu', 'Mobile number *', 'મોબાઇલ નંબર *', 0),
('en', 'Mobile number or email', 'Mobile number or email', 0),
('hi', 'Mobile number or email', 'मोबाइल नंबर या ईमेल', 0),
('gu', 'Mobile number or email', 'મોબાઇલ નંબર અથવા ઈમેલ', 0),
('en', 'More Services', 'More Services', 0),
('hi', 'More Services', 'अन्य सेवाएँ', 0),
('gu', 'More Services', 'અન્ય સેવાઓ', 0),
('en', 'Mute', 'Mute', 0),
('hi', 'Mute', 'म्यूट', 0),
('gu', 'Mute', 'મ્યૂટ', 0),
('en', 'My Bookings', 'My Bookings', 0),
('hi', 'My Bookings', 'मेरी बुकिंग', 0),
('gu', 'My Bookings', 'મારી બુકિંગ', 0),
('en', 'My Chats', 'My Chats', 0),
('hi', 'My Chats', 'मेरी चैट्स', 0),
('gu', 'My Chats', 'મારી ચેટ્સ', 0),
('en', 'My Communities', 'My Communities', 0),
('hi', 'My Communities', 'मेरे समुदाय', 0),
('gu', 'My Communities', 'મારા સમુદાયો', 0),
('en', 'My Followers', 'My Followers', 0),
('hi', 'My Followers', 'मेरे फ़ॉलोअर्स', 0),
('gu', 'My Followers', 'મારા ફોલોઅર્સ', 0),
('en', 'My Profile', 'My Profile', 0),
('hi', 'My Profile', 'मेरी प्रोफ़ाइल', 0),
('gu', 'My Profile', 'મારી પ્રોફાઇલ', 0),
('en', 'Namaste, Devotee 🙏', 'Namaste, Devotee 🙏', 0),
('hi', 'Namaste, Devotee 🙏', 'नमस्ते, भक्त जी 🙏', 0),
('gu', 'Namaste, Devotee 🙏', 'નમસ્તે, ભક્તજી 🙏', 0),
('en', 'Namaste, {name}', 'Namaste, {name}', 0),
('hi', 'Namaste, {name}', 'नमस्ते, {name}', 0),
('gu', 'Namaste, {name}', 'નમસ્તે, {name}', 0),
('en', 'New', 'New', 0),
('hi', 'New', 'नया', 0),
('gu', 'New', 'નવું', 0),
('en', 'New here? Create an account', 'New here? Create an account', 0),
('hi', 'New here? Create an account', 'नए हैं? खाता बनाएँ', 0),
('gu', 'New here? Create an account', 'નવા છો? ખાતું બનાવો', 0),
('en', 'New password', 'New password', 0),
('hi', 'New password', 'नया पासवर्ड', 0),
('gu', 'New password', 'નવો પાસવર્ડ', 0),
('en', 'New password must be at least 6 characters', 'New password must be at least 6 characters', 0),
('hi', 'New password must be at least 6 characters', 'नया पासवर्ड कम से कम 6 अक्षर का होना चाहिए', 0),
('gu', 'New password must be at least 6 characters', 'નવો પાસવર્ડ ઓછામાં ઓછો 6 અક્ષરનો હોવો જોઈએ', 0),
('en', 'No UPI app found on this phone', 'No UPI app found on this phone', 0),
('hi', 'No UPI app found on this phone', 'इस फ़ोन में कोई UPI ऐप नहीं मिला', 0),
('gu', 'No UPI app found on this phone', 'આ ફોનમાં કોઈ UPI એપ મળી નથી', 0),
('en', 'No bookings here', 'No bookings here', 0),
('hi', 'No bookings here', 'यहाँ कोई बुकिंग नहीं', 0),
('gu', 'No bookings here', 'અહીં કોઈ બુકિંગ નથી', 0),
('en', 'No chats yet', 'No chats yet', 0),
('hi', 'No chats yet', 'अभी कोई चैट नहीं', 0),
('gu', 'No chats yet', 'હજી કોઈ ચેટ નથી', 0),
('en', 'No community assigned', 'No community assigned', 0),
('hi', 'No community assigned', 'कोई समुदाय नहीं दिया गया', 0),
('gu', 'No community assigned', 'કોઈ સમુદાય સોંપાયો નથી', 0),
('en', 'No consultations yet', 'No consultations yet', 0),
('hi', 'No consultations yet', 'अभी कोई परामर्श नहीं', 0),
('gu', 'No consultations yet', 'હજી કોઈ પરામર્શ નથી', 0),
('en', 'No donations yet', 'No donations yet', 0),
('hi', 'No donations yet', 'अभी कोई दान नहीं', 0),
('gu', 'No donations yet', 'હજી કોઈ દાન નથી', 0),
('en', 'No followers yet', 'No followers yet', 0),
('hi', 'No followers yet', 'अभी कोई फ़ॉलोअर नहीं', 0),
('gu', 'No followers yet', 'હજી કોઈ ફોલોઅર નથી', 0),
('en', 'No new communities', 'No new communities', 0),
('hi', 'No new communities', 'कोई नया समुदाय नहीं', 0),
('gu', 'No new communities', 'કોઈ નવો સમુદાય નથી', 0),
('en', 'No pandits found', 'No pandits found', 0),
('hi', 'No pandits found', 'कोई पंडित नहीं मिला', 0),
('gu', 'No pandits found', 'કોઈ પંડિત મળ્યા નથી', 0),
('en', 'No pooja bookings yet', 'No pooja bookings yet', 0),
('hi', 'No pooja bookings yet', 'अभी कोई पूजा बुकिंग नहीं', 0),
('gu', 'No pooja bookings yet', 'હજી કોઈ પૂજા બુકિંગ નથી', 0),
('en', 'No poojas available', 'No poojas available', 0),
('hi', 'No poojas available', 'कोई पूजा उपलब्ध नहीं', 0),
('gu', 'No poojas available', 'કોઈ પૂજા ઉપલબ્ધ નથી', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', 'No temples found', 'No temples found', 0),
('hi', 'No temples found', 'कोई मंदिर नहीं मिला', 0),
('gu', 'No temples found', 'કોઈ મંદિર મળ્યું નથી', 0),
('en', 'No tracks yet', 'No tracks yet', 0),
('hi', 'No tracks yet', 'अभी कोई ट्रैक नहीं', 0),
('gu', 'No tracks yet', 'હજી કોઈ ટ્રેક નથી', 0),
('en', 'No updates yet', 'No updates yet', 0),
('hi', 'No updates yet', 'अभी कोई अपडेट नहीं', 0),
('gu', 'No updates yet', 'હજી કોઈ અપડેટ નથી', 0),
('en', 'Not now', 'Not now', 0),
('hi', 'Not now', 'अभी नहीं', 0),
('gu', 'Not now', 'હમણાં નહીં', 0),
('en', 'Nothing live right now', 'Nothing live right now', 0),
('hi', 'Nothing live right now', 'अभी कुछ भी लाइव नहीं है', 0),
('gu', 'Nothing live right now', 'હાલ કંઈ લાઇવ નથી', 0),
('en', 'Offer Donation', 'Offer Donation', 0),
('hi', 'Offer Donation', 'दान अर्पित करें', 0),
('gu', 'Offer Donation', 'દાન અર્પણ કરો', 0),
('en', 'Offer Seva 🙏', 'Offer Seva 🙏', 0),
('hi', 'Offer Seva 🙏', 'सेवा अर्पित करें 🙏', 0),
('gu', 'Offer Seva 🙏', 'સેવા અર્પણ કરો 🙏', 0),
('en', 'Offline', 'Offline', 0),
('hi', 'Offline', 'ऑफ़लाइन', 0),
('gu', 'Offline', 'ઓફલાઇન', 0),
('en', 'On a call', 'On a call', 0),
('hi', 'On a call', 'कॉल पर हैं', 0),
('gu', 'On a call', 'કૉલ પર છે', 0),
('en', 'Online', 'Online', 0),
('hi', 'Online', 'ऑनलाइन', 0),
('gu', 'Online', 'ઓનલાઇન', 0),
('en', 'Online now', 'Online now', 0),
('hi', 'Online now', 'अभी ऑनलाइन', 0),
('gu', 'Online now', 'હમણાં ઓનલાઇન', 0),
('en', 'Online payment coming soon', 'Online payment coming soon', 0),
('hi', 'Online payment coming soon', 'ऑनलाइन भुगतान जल्द आ रहा है', 0),
('gu', 'Online payment coming soon', 'ઓનલાઇન ચુકવણી ટૂંક સમયમાં', 0),
('en', 'Open chat', 'Open chat', 0),
('hi', 'Open chat', 'चैट खोलें', 0),
('gu', 'Open chat', 'ચેટ ખોલો', 0),
('en', 'Optional – you can add these later.', 'Optional – you can add these later.', 0),
('hi', 'Optional – you can add these later.', 'वैकल्पिक – आप इन्हें बाद में भी जोड़ सकते हैं।', 0),
('gu', 'Optional – you can add these later.', 'વૈકલ્પિક – તમે આ પછીથી પણ ઉમેરી શકો છો.', 0),
('en', 'Our team will contact you to complete the payment. You can track it in Bookings.', 'Our team will contact you to complete the payment. You can track it in Bookings.', 0),
('hi', 'Our team will contact you to complete the payment. You can track it in Bookings.', 'भुगतान पूरा करने के लिए हमारी टीम आपसे संपर्क करेगी। आप इसे बुकिंग में देख सकते हैं।', 0),
('gu', 'Our team will contact you to complete the payment. You can track it in Bookings.', 'ચુકવણી પૂર્ણ કરવા અમારી ટીમ તમારો સંપર્ક કરશે. તમે તેને બુકિંગમાં જોઈ શકો છો.', 0),
('en', 'Our team will verify the payment shortly. You can track it in Bookings.', 'Our team will verify the payment shortly. You can track it in Bookings.', 0),
('hi', 'Our team will verify the payment shortly. You can track it in Bookings.', 'हमारी टीम जल्द ही भुगतान की पुष्टि करेगी। आप इसे बुकिंग में देख सकते हैं।', 0),
('gu', 'Our team will verify the payment shortly. You can track it in Bookings.', 'અમારી ટીમ ટૂંક સમયમાં ચુકવણીની ચકાસણી કરશે. તમે તેને બુકિંગમાં જોઈ શકો છો.', 0),
('en', 'Packages', 'Packages', 0),
('hi', 'Packages', 'पैकेज', 0),
('gu', 'Packages', 'પેકેજ', 0),
('en', 'Paid', 'Paid', 0),
('hi', 'Paid', 'भुगतान हो गया', 0),
('gu', 'Paid', 'ચુકવણી થઈ ગઈ', 0),
('en', 'Pandit & Astrologer', 'Pandit & Astrologer', 0),
('hi', 'Pandit & Astrologer', 'पंडित और ज्योतिषी', 0),
('gu', 'Pandit & Astrologer', 'પંડિત અને જ્યોતિષી', 0),
('en', 'Pandit / Astrologer', 'Pandit / Astrologer', 0),
('hi', 'Pandit / Astrologer', 'पंडित / ज्योतिषी', 0),
('gu', 'Pandit / Astrologer', 'પંડિત / જ્યોતિષી', 0),
('en', 'Pandits of this temple', 'Pandits of this temple', 0),
('hi', 'Pandits of this temple', 'इस मंदिर के पंडित', 0),
('gu', 'Pandits of this temple', 'આ મંદિરના પંડિત', 0),
('en', 'Password', 'Password', 0),
('hi', 'Password', 'पासवर्ड', 0),
('gu', 'Password', 'પાસવર્ડ', 0),
('en', 'Password *', 'Password *', 0),
('hi', 'Password *', 'पासवर्ड *', 0),
('gu', 'Password *', 'પાસવર્ડ *', 0),
('en', 'Password changed', 'Password changed', 0),
('hi', 'Password changed', 'पासवर्ड बदल गया', 0),
('gu', 'Password changed', 'પાસવર્ડ બદલાઈ ગયો', 0),
('en', 'Passwords do not match', 'Passwords do not match', 0),
('hi', 'Passwords do not match', 'पासवर्ड मेल नहीं खाते', 0),
('gu', 'Passwords do not match', 'પાસવર્ડ મેળ ખાતા નથી', 0),
('en', 'Pay later', 'Pay later', 0),
('hi', 'Pay later', 'बाद में भुगतान करें', 0),
('gu', 'Pay later', 'પછી ચૂકવો', 0),
('en', 'Pay now', 'Pay now', 0),
('hi', 'Pay now', 'अभी भुगतान करें', 0),
('gu', 'Pay now', 'હમણાં ચૂકવો', 0),
('en', 'Pay with UPI (GPay, PhonePe, Paytm)', 'Pay with UPI (GPay, PhonePe, Paytm)', 0),
('hi', 'Pay with UPI (GPay, PhonePe, Paytm)', 'UPI से भुगतान करें (GPay, PhonePe, Paytm)', 0),
('gu', 'Pay with UPI (GPay, PhonePe, Paytm)', 'UPI થી ચૂકવો (GPay, PhonePe, Paytm)', 0),
('en', 'Payment failed', 'Payment failed', 0),
('hi', 'Payment failed', 'भुगतान विफल', 0),
('gu', 'Payment failed', 'ચુકવણી નિષ્ફળ', 0),
('en', 'Payment pending', 'Payment pending', 0),
('hi', 'Payment pending', 'भुगतान बाकी', 0),
('gu', 'Payment pending', 'ચુકવણી બાકી', 0),
('en', 'Payment under verification', 'Payment under verification', 0),
('hi', 'Payment under verification', 'भुगतान की जाँच हो रही है', 0),
('gu', 'Payment under verification', 'ચુકવણીની ચકાસણી ચાલુ છે', 0),
('en', 'Performed by verified pandits with your name & gotra in sankalp', 'Performed by verified pandits with your name & gotra in sankalp', 0),
('hi', 'Performed by verified pandits with your name & gotra in sankalp', 'सत्यापित पंडितों द्वारा आपके नाम और गोत्र के संकल्प के साथ', 0),
('gu', 'Performed by verified pandits with your name & gotra in sankalp', 'ચકાસાયેલા પંડિતો દ્વારા તમારા નામ અને ગોત્રના સંકલ્પ સાથે', 0),
('en', 'Phone *', 'Phone *', 0),
('hi', 'Phone *', 'फ़ोन *', 0),
('gu', 'Phone *', 'ફોન *', 0),
('en', 'Photo, expertise & rates', 'Photo, expertise & rates', 0),
('hi', 'Photo, expertise & rates', 'फ़ोटो, विशेषज्ञता और दरें', 0),
('gu', 'Photo, expertise & rates', 'ફોટો, નિષ્ણાતતા અને દરો', 0),
('en', 'Place of birth', 'Place of birth', 0),
('hi', 'Place of birth', 'जन्म स्थान', 0),
('gu', 'Place of birth', 'જન્મ સ્થળ', 0),
('en', 'Please choose or enter an amount', 'Please choose or enter an amount', 0),
('hi', 'Please choose or enter an amount', 'कृपया राशि चुनें या डालें', 0),
('gu', 'Please choose or enter an amount', 'કૃપા કરી રકમ પસંદ કરો અથવા દાખલ કરો', 0),
('en', 'Please enter a valid mobile number', 'Please enter a valid mobile number', 0),
('hi', 'Please enter a valid mobile number', 'कृपया सही मोबाइल नंबर डालें', 0),
('gu', 'Please enter a valid mobile number', 'કૃપા કરી સાચો મોબાઇલ નંબર દાખલ કરો', 0),
('en', 'Please enter the UPI transaction ID / UTR (from your UPI app)', 'Please enter the UPI transaction ID / UTR (from your UPI app)', 0),
('hi', 'Please enter the UPI transaction ID / UTR (from your UPI app)', 'कृपया UPI ट्रांज़ैक्शन ID / UTR डालें (अपने UPI ऐप से)', 0),
('gu', 'Please enter the UPI transaction ID / UTR (from your UPI app)', 'કૃપા કરી UPI ટ્રાન્ઝેક્શન ID / UTR દાખલ કરો (તમારી UPI એપમાંથી)', 0),
('en', 'Please enter your name', 'Please enter your name', 0),
('hi', 'Please enter your name', 'कृपया अपना नाम डालें', 0),
('gu', 'Please enter your name', 'કૃપા કરી તમારું નામ દાખલ કરો', 0),
('en', 'Please use the Pandit app to log in as a pandit.', 'Please use the Pandit app to log in as a pandit.', 0),
('hi', 'Please use the Pandit app to log in as a pandit.', 'पंडित के रूप में लॉगिन के लिए पंडित ऐप का उपयोग करें।', 0),
('gu', 'Please use the Pandit app to log in as a pandit.', 'પંડિત તરીકે લૉગિન માટે પંડિત એપનો ઉપયોગ કરો.', 0),
('en', 'Please wait…', 'Please wait…', 0),
('hi', 'Please wait…', 'कृपया प्रतीक्षा करें…', 0),
('gu', 'Please wait…', 'કૃપા કરી રાહ જુઓ…', 0),
('en', 'Pooja Bookings', 'Pooja Bookings', 0),
('hi', 'Pooja Bookings', 'पूजा बुकिंग', 0),
('gu', 'Pooja Bookings', 'પૂજા બુકિંગ', 0),
('en', 'Pooja booked 🙏', 'Pooja booked 🙏', 0),
('hi', 'Pooja booked 🙏', 'पूजा बुक हो गई 🙏', 0),
('gu', 'Pooja booked 🙏', 'પૂજા બુક થઈ ગઈ 🙏', 0),
('en', 'Pooja date', 'Pooja date', 0),
('hi', 'Pooja date', 'पूजा की तिथि', 0),
('gu', 'Pooja date', 'પૂજાની તારીખ', 0),
('en', 'Popular', 'Popular', 0),
('hi', 'Popular', 'लोकप्रिय', 0),
('gu', 'Popular', 'લોકપ્રિય', 0),
('en', 'Post', 'Post', 0),
('hi', 'Post', 'पोस्ट करें', 0),
('gu', 'Post', 'પોસ્ટ કરો', 0),
('en', 'Post an update to your community', 'Post an update to your community', 0),
('hi', 'Post an update to your community', 'अपने समुदाय में अपडेट पोस्ट करें', 0),
('gu', 'Post an update to your community', 'તમારા સમુદાયમાં અપડેટ પોસ્ટ કરો', 0),
('en', 'Post community update', 'Post community update', 0),
('hi', 'Post community update', 'समुदाय अपडेट पोस्ट करें', 0),
('gu', 'Post community update', 'સમુદાય અપડેટ પોસ્ટ કરો', 0),
('en', 'Posted to your community 🙏', 'Posted to your community 🙏', 0),
('hi', 'Posted to your community 🙏', 'आपके समुदाय में पोस्ट हो गया 🙏', 0),
('gu', 'Posted to your community 🙏', 'તમારા સમુદાયમાં પોસ્ટ થઈ ગયું 🙏', 0),
('en', 'Posting…', 'Posting…', 0),
('hi', 'Posting…', 'पोस्ट हो रहा है…', 0),
('gu', 'Posting…', 'પોસ્ટ થઈ રહ્યું છે…', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', 'Pranam 🙏', 'Pranam 🙏', 0),
('hi', 'Pranam 🙏', 'प्रणाम 🙏', 0),
('gu', 'Pranam 🙏', 'પ્રણામ 🙏', 0),
('en', 'Prayer / message (optional)', 'Prayer / message (optional)', 0),
('hi', 'Prayer / message (optional)', 'प्रार्थना / संदेश (वैकल्पिक)', 0),
('gu', 'Prayer / message (optional)', 'પ્રાર્થના / સંદેશ (વૈકલ્પિક)', 0),
('en', 'Profile', 'Profile', 0),
('hi', 'Profile', 'प्रोफ़ाइल', 0),
('gu', 'Profile', 'પ્રોફાઇલ', 0),
('en', 'Profile updated', 'Profile updated', 0),
('hi', 'Profile updated', 'प्रोफ़ाइल अपडेट हो गई', 0),
('gu', 'Profile updated', 'પ્રોફાઇલ અપડેટ થઈ ગઈ', 0),
('en', 'Quick Services', 'Quick Services', 0),
('hi', 'Quick Services', 'त्वरित सेवाएँ', 0),
('gu', 'Quick Services', 'ઝડપી સેવાઓ', 0),
('en', 'Rate your consultation', 'Rate your consultation', 0),
('hi', 'Rate your consultation', 'अपने परामर्श को रेट करें', 0),
('gu', 'Rate your consultation', 'તમારા પરામર્શને રેટ કરો', 0),
('en', 'Rate {name}', 'Rate {name}', 0),
('hi', 'Rate {name}', '{name} को रेट करें', 0),
('gu', 'Rate {name}', '{name} ને રેટ કરો', 0),
('en', 'Rate ★', 'Rate ★', 0),
('hi', 'Rate ★', 'रेट करें ★', 0),
('gu', 'Rate ★', 'રેટ કરો ★', 0),
('en', 'Required', 'Required', 0),
('hi', 'Required', 'आवश्यक', 0),
('gu', 'Required', 'જરૂરી', 0),
('en', 'Reviews', 'Reviews', 0),
('hi', 'Reviews', 'समीक्षाएँ', 0),
('gu', 'Reviews', 'સમીક્ષાઓ', 0),
('en', 'Sankalp / special request (optional)', 'Sankalp / special request (optional)', 0),
('hi', 'Sankalp / special request (optional)', 'संकल्प / विशेष अनुरोध (वैकल्पिक)', 0),
('gu', 'Sankalp / special request (optional)', 'સંકલ્પ / વિશેષ વિનંતી (વૈકલ્પિક)', 0),
('en', 'Sankalp details', 'Sankalp details', 0),
('hi', 'Sankalp details', 'संकल्प विवरण', 0),
('gu', 'Sankalp details', 'સંકલ્પ વિગતો', 0),
('en', 'Save', 'Save', 0),
('hi', 'Save', 'सहेजें', 0),
('gu', 'Save', 'સાચવો', 0),
('en', 'Saving…', 'Saving…', 0),
('hi', 'Saving…', 'सहेज रहे हैं…', 0),
('gu', 'Saving…', 'સાચવી રહ્યા છીએ…', 0),
('en', 'Say Jai Shri Ram 🙏', 'Say Jai Shri Ram 🙏', 0),
('hi', 'Say Jai Shri Ram 🙏', 'जय श्री राम कहें 🙏', 0),
('gu', 'Say Jai Shri Ram 🙏', 'જય શ્રી રામ કહો 🙏', 0),
('en', 'Say hello 👋', 'Say hello 👋', 0),
('hi', 'Say hello 👋', 'नमस्ते कहें 👋', 0),
('gu', 'Say hello 👋', 'નમસ્તે કહો 👋', 0),
('en', 'Search mandir, deity, city…', 'Search mandir, deity, city…', 0),
('hi', 'Search mandir, deity, city…', 'मंदिर, देवता, शहर खोजें…', 0),
('gu', 'Search mandir, deity, city…', 'મંદિર, દેવતા, શહેર શોધો…', 0),
('en', 'Search mandir, pandit, mantra…', 'Search mandir, pandit, mantra…', 0),
('hi', 'Search mandir, pandit, mantra…', 'मंदिर, पंडित, मंत्र खोजें…', 0),
('gu', 'Search mandir, pandit, mantra…', 'મંદિર, પંડિત, મંત્ર શોધો…', 0),
('en', 'Search pandit, Vastu, Tarot…', 'Search pandit, Vastu, Tarot…', 0),
('hi', 'Search pandit, Vastu, Tarot…', 'पंडित, वास्तु, टैरो खोजें…', 0),
('gu', 'Search pandit, Vastu, Tarot…', 'પંડિત, વાસ્તુ, ટેરો શોધો…', 0),
('en', 'Select', 'Select', 0),
('hi', 'Select', 'चुनें', 0),
('gu', 'Select', 'પસંદ કરો', 0),
('en', 'Seva', 'Seva', 0),
('hi', 'Seva', 'सेवा', 0),
('gu', 'Seva', 'સેવા', 0),
('en', 'Seva received', 'Seva received', 0),
('hi', 'Seva received', 'प्राप्त सेवा', 0),
('gu', 'Seva received', 'મળેલી સેવા', 0),
('en', 'Share satsang timings, blessings, guidance…', 'Share satsang timings, blessings, guidance…', 0),
('hi', 'Share satsang timings, blessings, guidance…', 'सत्संग का समय, आशीर्वाद, मार्गदर्शन साझा करें…', 0),
('gu', 'Share satsang timings, blessings, guidance…', 'સત્સંગનો સમય, આશીર્વાદ, માર્ગદર્શન શેર કરો…', 0),
('en', 'Share your experience (optional)', 'Share your experience (optional)', 0),
('hi', 'Share your experience (optional)', 'अपना अनुभव साझा करें (वैकल्पिक)', 0),
('gu', 'Share your experience (optional)', 'તમારો અનુભવ શેર કરો (વૈકલ્પિક)', 0),
('en', 'Share your question and birth details. {name} will reply here.', 'Share your question and birth details. {name} will reply here.', 0),
('hi', 'Share your question and birth details. {name} will reply here.', 'अपना प्रश्न और जन्म विवरण साझा करें। {name} यहीं उत्तर देंगे।', 0),
('gu', 'Share your question and birth details. {name} will reply here.', 'તમારો પ્રશ્ન અને જન્મ વિગતો શેર કરો. {name} અહીં જ જવાબ આપશે.', 0),
('en', 'Show in community', 'Show in community', 0),
('hi', 'Show in community', 'समुदाय में दिखाएँ', 0),
('gu', 'Show in community', 'સમુદાયમાં બતાવો', 0),
('en', 'Show my name as donor', 'Show my name as donor', 0),
('hi', 'Show my name as donor', 'दाता के रूप में मेरा नाम दिखाएँ', 0),
('gu', 'Show my name as donor', 'દાતા તરીકે મારું નામ બતાવો', 0),
('en', 'Skip', 'Skip', 0),
('hi', 'Skip', 'छोड़ें', 0),
('gu', 'Skip', 'છોડો', 0),
('en', 'Speaker', 'Speaker', 0),
('hi', 'Speaker', 'स्पीकर', 0),
('gu', 'Speaker', 'સ્પીકર', 0),
('en', 'Special', 'Special', 0),
('hi', 'Special', 'विशेष', 0),
('gu', 'Special', 'વિશેષ', 0),
('en', 'Start a chat with a pandit or astrologer.', 'Start a chat with a pandit or astrologer.', 0),
('hi', 'Start a chat with a pandit or astrologer.', 'किसी पंडित या ज्योतिषी से चैट शुरू करें।', 0),
('gu', 'Start a chat with a pandit or astrologer.', 'કોઈ પંડિત અથવા જ્યોતિષી સાથે ચેટ શરૂ કરો.', 0),
('en', 'Start a live satsang', 'Start a live satsang', 0),
('hi', 'Start a live satsang', 'लाइव सत्संग शुरू करें', 0),
('gu', 'Start a live satsang', 'લાઇવ સત્સંગ શરૂ કરો', 0),
('en', 'Starting camera…', 'Starting camera…', 0),
('hi', 'Starting camera…', 'कैमरा चालू हो रहा है…', 0),
('gu', 'Starting camera…', 'કેમેરા ચાલુ થઈ રહ્યો છે…', 0),
('en', 'Starting…', 'Starting…', 0),
('hi', 'Starting…', 'शुरू हो रहा है…', 0),
('gu', 'Starting…', 'શરૂ થઈ રહ્યું છે…', 0),
('en', 'Stream not available', 'Stream not available', 0),
('hi', 'Stream not available', 'स्ट्रीम उपलब्ध नहीं', 0),
('gu', 'Stream not available', 'સ્ટ્રીમ ઉપલબ્ધ નથી', 0),
('en', 'Submit', 'Submit', 0),
('hi', 'Submit', 'जमा करें', 0),
('gu', 'Submit', 'સબમિટ કરો', 0),
('en', 'Submitting…', 'Submitting…', 0),
('hi', 'Submitting…', 'जमा हो रहा है…', 0),
('gu', 'Submitting…', 'સબમિટ થઈ રહ્યું છે…', 0),
('en', 'Support', 'Support', 0),
('hi', 'Support', 'सहायता', 0),
('gu', 'Support', 'સહાય', 0),
('en', 'Support Temple & Seva', 'Support Temple & Seva', 0),
('hi', 'Support Temple & Seva', 'मंदिर और सेवा में सहयोग करें', 0),
('gu', 'Support Temple & Seva', 'મંદિર અને સેવામાં સહયોગ કરો', 0),
('en', 'Support the temple & get blessings', 'Support the temple & get blessings', 0),
('hi', 'Support the temple & get blessings', 'मंदिर में सहयोग करें और आशीर्वाद पाएँ', 0),
('gu', 'Support the temple & get blessings', 'મંદિરમાં સહયોગ કરો અને આશીર્વાદ મેળવો', 0),
('en', 'Support {name}', 'Support {name}', 0),
('hi', 'Support {name}', '{name} में सहयोग करें', 0),
('gu', 'Support {name}', '{name} માં સહયોગ કરો', 0),
('en', 'Temples', 'Temples', 0),
('hi', 'Temples', 'मंदिर', 0),
('gu', 'Temples', 'મંદિરો', 0),
('en', 'Temples Near You', 'Temples Near You', 0),
('hi', 'Temples Near You', 'आपके आस-पास के मंदिर', 0),
('gu', 'Temples Near You', 'તમારી આસપાસના મંદિરો', 0),
('en', 'Thank you for your feedback!', 'Thank you for your feedback!', 0),
('hi', 'Thank you for your feedback!', 'आपकी प्रतिक्रिया के लिए धन्यवाद!', 0),
('gu', 'Thank you for your feedback!', 'તમારા પ્રતિસાદ બદલ આભાર!', 0),
('en', 'Thank you! Payment submitted', 'Thank you! Payment submitted', 0),
('hi', 'Thank you! Payment submitted', 'धन्यवाद! भुगतान जमा हो गया', 0),
('gu', 'Thank you! Payment submitted', 'આભાર! ચુકવણી સબમિટ થઈ ગઈ', 0),
('en', 'This live session has ended 🙏', 'This live session has ended 🙏', 0),
('hi', 'This live session has ended 🙏', 'यह लाइव सत्र समाप्त हो गया 🙏', 0),
('gu', 'This live session has ended 🙏', 'આ લાઇવ સત્ર સમાપ્ત થયું 🙏', 0),
('en', 'This login is not a pandit account.', 'This login is not a pandit account.', 0),
('hi', 'This login is not a pandit account.', 'यह पंडित खाता नहीं है।', 0),
('gu', 'This login is not a pandit account.', 'આ પંડિત ખાતું નથી.', 0),
('en', 'Time of birth', 'Time of birth', 0),
('hi', 'Time of birth', 'जन्म समय', 0),
('gu', 'Time of birth', 'જન્મ સમય', 0),
('en', 'Title', 'Title', 0),
('hi', 'Title', 'शीर्षक', 0),
('gu', 'Title', 'શીર્ષક', 0),
('en', 'To get a package now, call us at {phone}', 'To get a package now, call us at {phone}', 0),
('hi', 'To get a package now, call us at {phone}', 'अभी पैकेज लेने के लिए हमें {phone} पर कॉल करें', 0),
('gu', 'To get a package now, call us at {phone}', 'હમણાં પેકેજ મેળવવા અમને {phone} પર કૉલ કરો', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', 'Top Donors', 'Top Donors', 0),
('hi', 'Top Donors', 'शीर्ष दानदाता', 0),
('gu', 'Top Donors', 'ટોચના દાતાઓ', 0),
('en', 'Top Followers', 'Top Followers', 0),
('hi', 'Top Followers', 'शीर्ष फ़ॉलोअर्स', 0),
('gu', 'Top Followers', 'ટોચના ફોલોઅર્સ', 0),
('en', 'Transparent Process', 'Transparent Process', 0),
('hi', 'Transparent Process', 'पारदर्शी प्रक्रिया', 0),
('gu', 'Transparent Process', 'પારદર્શક પ્રક્રિયા', 0),
('en', 'Try again', 'Try again', 0),
('hi', 'Try again', 'फिर से प्रयास करें', 0),
('gu', 'Try again', 'ફરી પ્રયાસ કરો', 0),
('en', 'Turn off to donate anonymously', 'Turn off to donate anonymously', 0),
('hi', 'Turn off to donate anonymously', 'गुप्त दान के लिए बंद करें', 0),
('gu', 'Turn off to donate anonymously', 'ગુપ્ત દાન માટે બંધ કરો', 0),
('en', 'Type a message…', 'Type a message…', 0),
('hi', 'Type a message…', 'संदेश लिखें…', 0),
('gu', 'Type a message…', 'સંદેશ લખો…', 0),
('en', 'UPI transaction ID / UTR', 'UPI transaction ID / UTR', 0),
('hi', 'UPI transaction ID / UTR', 'UPI ट्रांज़ैक्शन ID / UTR', 0),
('gu', 'UPI transaction ID / UTR', 'UPI ટ્રાન્ઝેક્શન ID / UTR', 0),
('en', 'Unmute', 'Unmute', 0),
('hi', 'Unmute', 'अनम्यूट', 0),
('gu', 'Unmute', 'અનમ્યૂટ', 0),
('en', 'Update password', 'Update password', 0),
('hi', 'Update password', 'पासवर्ड अपडेट करें', 0),
('gu', 'Update password', 'પાસવર્ડ અપડેટ કરો', 0),
('en', 'Updates', 'Updates', 0),
('hi', 'Updates', 'अपडेट', 0),
('gu', 'Updates', 'અપડેટ્સ', 0),
('en', 'User chats will appear here.', 'User chats will appear here.', 0),
('hi', 'User chats will appear here.', 'भक्तों की चैट यहाँ दिखेंगी।', 0),
('gu', 'User chats will appear here.', 'ભક્તોની ચેટ અહીં દેખાશે.', 0),
('en', 'Video', 'Video', 0),
('hi', 'Video', 'वीडियो', 0),
('gu', 'Video', 'વિડિયો', 0),
('en', 'Video Call', 'Video Call', 0),
('hi', 'Video Call', 'वीडियो कॉल', 0),
('gu', 'Video Call', 'વિડિયો કૉલ', 0),
('en', 'Video call', 'Video call', 0),
('hi', 'Video call', 'वीडियो कॉल', 0),
('gu', 'Video call', 'વિડિયો કૉલ', 0),
('en', 'View All', 'View All', 0),
('hi', 'View All', 'सभी देखें', 0),
('gu', 'View All', 'બધું જુઓ', 0),
('en', 'View Details', 'View Details', 0),
('hi', 'View Details', 'विवरण देखें', 0),
('gu', 'View Details', 'વિગતો જુઓ', 0),
('en', 'View Now', 'View Now', 0),
('hi', 'View Now', 'अभी देखें', 0),
('gu', 'View Now', 'હમણાં જુઓ', 0),
('en', 'View packages', 'View packages', 0),
('hi', 'View packages', 'पैकेज देखें', 0),
('gu', 'View packages', 'પેકેજ જુઓ', 0),
('en', 'Waiting for {name} to join…', 'Waiting for {name} to join…', 0),
('hi', 'Waiting for {name} to join…', '{name} के जुड़ने की प्रतीक्षा…', 0),
('gu', 'Waiting for {name} to join…', '{name} જોડાય તેની રાહ…', 0),
('en', 'You', 'You', 0),
('hi', 'You', 'आप', 0),
('gu', 'You', 'તમે', 0),
('en', 'You are LIVE – open', 'You are LIVE – open', 0),
('hi', 'You are LIVE – open', 'आप लाइव हैं – खोलें', 0),
('gu', 'You are LIVE – open', 'તમે લાઇવ છો – ખોલો', 0),
('en', 'You are OFFLINE', 'You are OFFLINE', 0),
('hi', 'You are OFFLINE', 'आप ऑफ़लाइन हैं', 0),
('gu', 'You are OFFLINE', 'તમે ઓફલાઇન છો', 0),
('en', 'You are ONLINE', 'You are ONLINE', 0),
('hi', 'You are ONLINE', 'आप ऑनलाइन हैं', 0),
('gu', 'You are ONLINE', 'તમે ઓનલાઇન છો', 0),
('en', 'You are offline.', 'You are offline.', 0),
('hi', 'You are offline.', 'आप ऑफ़लाइन हैं।', 0),
('gu', 'You are offline.', 'તમે ઓફલાઇન છો.', 0),
('en', 'You are online. Devotees can call you now.', 'You are online. Devotees can call you now.', 0),
('hi', 'You are online. Devotees can call you now.', 'आप ऑनलाइन हैं। भक्त अब आपको कॉल कर सकते हैं।', 0),
('gu', 'You are online. Devotees can call you now.', 'તમે ઓનલાઇન છો. ભક્તો હવે તમને કૉલ કરી શકે છે.', 0),
('en', 'You can start a new chat anytime.', 'You can start a new chat anytime.', 0),
('hi', 'You can start a new chat anytime.', 'आप कभी भी नई चैट शुरू कर सकते हैं।', 0),
('gu', 'You can start a new chat anytime.', 'તમે ગમે ત્યારે નવી ચેટ શરૂ કરી શકો છો.', 0),
('en', 'You have not joined any community', 'You have not joined any community', 0),
('hi', 'You have not joined any community', 'आप किसी समुदाय से नहीं जुड़े हैं', 0),
('gu', 'You have not joined any community', 'તમે કોઈ સમુદાયમાં જોડાયા નથી', 0),
('en', 'You will go offline', 'You will go offline', 0),
('hi', 'You will go offline', 'आप ऑफ़लाइन हो जाएँगे', 0),
('gu', 'You will go offline', 'તમે ઓફલાઇન થઈ જશો', 0),
('en', 'Your donation helps in daily pooja, temple maintenance and social welfare activities.', 'Your donation helps in daily pooja, temple maintenance and social welfare activities.', 0),
('hi', 'Your donation helps in daily pooja, temple maintenance and social welfare activities.', 'आपका दान दैनिक पूजा, मंदिर रखरखाव और समाज सेवा कार्यों में सहायक होता है।', 0),
('gu', 'Your donation helps in daily pooja, temple maintenance and social welfare activities.', 'તમારું દાન દૈનિક પૂજા, મંદિર જાળવણી અને સમાજ સેવા કાર્યોમાં મદદરૂપ થાય છે.', 0),
('en', 'Your followers & community members can watch and chat', 'Your followers & community members can watch and chat', 0),
('hi', 'Your followers & community members can watch and chat', 'आपके फ़ॉलोअर्स और समुदाय सदस्य देख और चैट कर सकते हैं', 0),
('gu', 'Your followers & community members can watch and chat', 'તમારા ફોલોઅર્સ અને સમુદાય સભ્યો જોઈ અને ચેટ કરી શકે છે', 0),
('en', 'Your plan', 'Your plan', 0),
('hi', 'Your plan', 'आपका प्लान', 0),
('gu', 'Your plan', 'તમારો પ્લાન', 0),
('en', 'Your profile is hidden by the admin. Devotees cannot see you right now.', 'Your profile is hidden by the admin. Devotees cannot see you right now.', 0),
('hi', 'Your profile is hidden by the admin. Devotees cannot see you right now.', 'एडमिन ने आपकी प्रोफ़ाइल छिपा दी है। अभी भक्त आपको नहीं देख सकते।', 0),
('gu', 'Your profile is hidden by the admin. Devotees cannot see you right now.', 'એડમિને તમારી પ્રોફાઇલ છુપાવી છે. હાલ ભક્તો તમને જોઈ શકતા નથી.', 0),
('en', 'active', 'active', 0),
('hi', 'active', 'चालू', 0),
('gu', 'active', 'ચાલુ', 0),
('en', 'cancelled', 'cancelled', 0),
('hi', 'cancelled', 'रद्द', 0),
('gu', 'cancelled', 'રદ', 0),
('en', 'completed', 'completed', 0),
('hi', 'completed', 'पूर्ण', 0),
('gu', 'completed', 'પૂર્ણ', 0),
('en', 'confirmed', 'confirmed', 0),
('hi', 'confirmed', 'पुष्ट', 0),
('gu', 'confirmed', 'પુષ્ટ', 0),
('en', 'missed', 'missed', 0),
('hi', 'missed', 'मिस्ड', 0),
('gu', 'missed', 'મિસ્ડ', 0),
('en', 'offline', 'offline', 0),
('hi', 'offline', 'ऑफ़लाइन', 0),
('gu', 'offline', 'ઓફલાઇન', 0),
('en', 'on a call', 'on a call', 0),
('hi', 'on a call', 'कॉल पर', 0),
('gu', 'on a call', 'કૉલ પર', 0),
('en', 'online', 'online', 0),
('hi', 'online', 'ऑनलाइन', 0),
('gu', 'online', 'ઓનલાઇન', 0),
('en', 'pending', 'pending', 0),
('hi', 'pending', 'लंबित', 0),
('gu', 'pending', 'બાકી', 0),
('en', 'rejected', 'rejected', 0),
('hi', 'rejected', 'अस्वीकृत', 0),
('gu', 'rejected', 'નકારાયું', 0),
('en', 'typing…', 'typing…', 0),
('hi', 'typing…', 'लिख रहे हैं…', 0),
('gu', 'typing…', 'લખી રહ્યા છે…', 0),
('en', '{name} did not answer. Please try again later or send a chat message.', '{name} did not answer. Please try again later or send a chat message.', 0),
('hi', '{name} did not answer. Please try again later or send a chat message.', '{name} ने उत्तर नहीं दिया। कृपया बाद में प्रयास करें या चैट संदेश भेजें।', 0),
('gu', '{name} did not answer. Please try again later or send a chat message.', '{name} એ જવાબ ન આપ્યો. કૃપા કરી પછીથી પ્રયાસ કરો અથવા ચેટ સંદેશ મોકલો.', 0),
('en', '{name} is not available right now.', '{name} is not available right now.', 0),
('hi', '{name} is not available right now.', '{name} अभी उपलब्ध नहीं हैं।', 0),
('gu', '{name} is not available right now.', '{name} હાલ ઉપલબ્ધ નથી.', 0),
('en', '{n} Followers', '{n} Followers', 0),
('hi', '{n} Followers', '{n} फ़ॉलोअर्स', 0),
('gu', '{n} Followers', '{n} ફોલોઅર્સ', 0),
('en', '{n} followers', '{n} followers', 0),
('hi', '{n} followers', '{n} फ़ॉलोअर्स', 0),
('gu', '{n} followers', '{n} ફોલોઅર્સ', 0),
('en', '{n} members', '{n} members', 0),
('hi', '{n} members', '{n} सदस्य', 0),
('gu', '{n} members', '{n} સભ્યો', 0),
('en', '{n} min', '{n} min', 0),
('hi', '{n} min', '{n} मिनट', 0),
('gu', '{n} min', '{n} મિનિટ', 0),
('en', '{n} plays', '{n} plays', 0),
('hi', '{n} plays', '{n} बार सुना गया', 0),
('gu', '{n} plays', '{n} વખત સાંભળ્યું', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin

INSERT INTO app_translations (lang, src, text, is_auto) VALUES
('en', '{n} reviews', '{n} reviews', 0),
('hi', '{n} reviews', '{n} समीक्षाएँ', 0),
('gu', '{n} reviews', '{n} સમીક્ષાઓ', 0)
ON DUPLICATE KEY UPDATE id = id; -- keep translations already edited in admin


-- ================= astrovani.sql =================
-- =========================================================
--  Astrovani tables: wallet & payments, OTP login, appointments, kundli,
--  spiritual store (products, cart, orders, coupons), offers, refunds,
--  notifications, support tickets and pandit payouts.
--  Import AFTER schema.sql, astro_app.sql and dharmsetu.sql.
--  Safe to re-import: it only creates missing tables / columns.
-- =========================================================
SET NAMES utf8mb4;

-- ---------- existing tables: new columns ----------
ALTER TABLE app_users
  ADD COLUMN IF NOT EXISTS bonus_balance     DECIMAL(12,2) NOT NULL DEFAULT 0 AFTER wallet_balance,
  ADD COLUMN IF NOT EXISTS photo             VARCHAR(500) NULL AFTER email,
  ADD COLUMN IF NOT EXISTS city              VARCHAR(120) NULL AFTER birth_place,
  ADD COLUMN IF NOT EXISTS birth_lat         DECIMAL(9,5) NULL AFTER city,
  ADD COLUMN IF NOT EXISTS birth_lon         DECIMAL(9,5) NULL AFTER birth_lat,
  ADD COLUMN IF NOT EXISTS language          VARCHAR(10) NULL AFTER birth_lon,
  ADD COLUMN IF NOT EXISTS notify_enabled    TINYINT(1) NOT NULL DEFAULT 1 AFTER language,
  ADD COLUMN IF NOT EXISTS terms_accepted_at DATETIME NULL AFTER notify_enabled,
  ADD COLUMN IF NOT EXISTS is_premium        TINYINT(1) NOT NULL DEFAULT 0 AFTER terms_accepted_at,
  ADD COLUMN IF NOT EXISTS referral_code     VARCHAR(20) NULL AFTER is_premium;

ALTER TABLE astrologers
  ADD COLUMN IF NOT EXISTS audio_rate         DECIMAL(10,2) NOT NULL DEFAULT 0 AFTER chat_rate,
  ADD COLUMN IF NOT EXISTS audio_enabled      TINYINT(1) NOT NULL DEFAULT 1 AFTER chat_enabled,
  ADD COLUMN IF NOT EXISTS approval_status    ENUM('pending','approved','rejected') NOT NULL DEFAULT 'approved' AFTER is_visible,
  ADD COLUMN IF NOT EXISTS reject_reason      VARCHAR(255) NULL AFTER approval_status,
  ADD COLUMN IF NOT EXISTS is_verified        TINYINT(1) NOT NULL DEFAULT 0 AFTER approval_status,  -- blue tick, set per astrologer by admin
  ADD COLUMN IF NOT EXISTS city               VARCHAR(120) NULL AFTER gender,
  ADD COLUMN IF NOT EXISTS birth_date         DATE NULL AFTER city,
  ADD COLUMN IF NOT EXISTS availability       TEXT NULL,          -- JSON {mon:{on:1,from:'09:00',to:'18:00'},...}
  ADD COLUMN IF NOT EXISTS documents          TEXT NULL,          -- JSON {id_proof:{path,status},certificate:{...},...}
  ADD COLUMN IF NOT EXISTS bank_name          VARCHAR(120) NULL,
  ADD COLUMN IF NOT EXISTS bank_account       VARCHAR(40) NULL,
  ADD COLUMN IF NOT EXISTS bank_ifsc          VARCHAR(20) NULL,
  ADD COLUMN IF NOT EXISTS bank_holder        VARCHAR(120) NULL,
  ADD COLUMN IF NOT EXISTS upi_id             VARCHAR(80) NULL,
  ADD COLUMN IF NOT EXISTS commission_percent DECIMAL(5,2) NULL,  -- NULL = use the default from settings
  ADD COLUMN IF NOT EXISTS auto_reply         VARCHAR(500) NULL,
  ADD COLUMN IF NOT EXISTS break_until        DATETIME NULL;

ALTER TABLE consultations
  MODIFY COLUMN type ENUM('chat','video','audio') NOT NULL,
  ADD COLUMN IF NOT EXISTS appointment_id INT UNSIGNED NULL AFTER conversation_id,
  ADD COLUMN IF NOT EXISTS astro_earning  DECIMAL(10,2) NOT NULL DEFAULT 0 AFTER amount;

ALTER TABLE horoscopes
  ADD COLUMN IF NOT EXISTS period     ENUM('daily','weekly','monthly','yearly') NOT NULL DEFAULT 'daily' AFTER sign,
  ADD COLUMN IF NOT EXISTS love       VARCHAR(500) NULL AFTER prediction,
  ADD COLUMN IF NOT EXISTS career     VARCHAR(500) NULL AFTER love,
  ADD COLUMN IF NOT EXISTS finance    VARCHAR(500) NULL AFTER career,
  ADD COLUMN IF NOT EXISTS health     VARCHAR(500) NULL AFTER finance,
  ADD COLUMN IF NOT EXISTS lucky_time VARCHAR(40) NULL AFTER lucky_number;
ALTER TABLE horoscopes DROP INDEX IF EXISTS uq_sign_date;
ALTER TABLE horoscopes ADD UNIQUE INDEX IF NOT EXISTS uq_sign_period_date (sign, period, for_date);

-- ---------- OTP login ----------
CREATE TABLE IF NOT EXISTS otp_codes (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  phone      VARCHAR(20) NOT NULL,
  code_hash  CHAR(64) NOT NULL,
  attempts   TINYINT UNSIGNED NOT NULL DEFAULT 0,
  expires_at DATETIME NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_phone (phone, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- wallet ----------
CREATE TABLE IF NOT EXISTS recharge_plans (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  amount     DECIMAL(10,2) NOT NULL,
  bonus      DECIMAL(10,2) NOT NULL DEFAULT 0,
  tag        VARCHAR(30) NULL,               -- Popular / Most Popular / Best Value
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  sort_order INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS wallet_transactions (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id      INT UNSIGNED NOT NULL,
  txn_code     VARCHAR(30) NOT NULL UNIQUE,
  kind         ENUM('recharge','consultation','bonus','refund','order','adjustment') NOT NULL,
  direction    ENUM('credit','debit') NOT NULL,
  amount       DECIMAL(12,2) NOT NULL,          -- main balance part
  bonus_amount DECIMAL(12,2) NOT NULL DEFAULT 0, -- bonus balance part
  title        VARCHAR(160) NOT NULL,
  subtitle     VARCHAR(255) NULL,
  ref_type     VARCHAR(30) NULL,
  ref_id       INT UNSIGNED NULL,
  payment_id   INT UNSIGNED NULL,
  status       ENUM('pending','success','failed') NOT NULL DEFAULT 'success',
  balance_after DECIMAL(12,2) NULL,
  created_at   DATETIME NOT NULL,
  INDEX idx_user (user_id, id),
  CONSTRAINT fk_wt_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- One row per payment attempt (wallet recharge or store order)
CREATE TABLE IF NOT EXISTS payments (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id      INT UNSIGNED NOT NULL,
  purpose      ENUM('wallet','order') NOT NULL,
  ref_id       INT UNSIGNED NULL,               -- order id for purpose=order
  amount       DECIMAL(12,2) NOT NULL,
  bonus        DECIMAL(12,2) NOT NULL DEFAULT 0,
  offer_id     INT UNSIGNED NULL,
  method       VARCHAR(40) NULL,                -- upi / card / netbanking / wallet / cod
  gateway      VARCHAR(30) NOT NULL,            -- test / upi / razorpay
  gateway_ref  VARCHAR(120) NULL,               -- razorpay payment link id
  pay_url      VARCHAR(500) NULL,
  utr          VARCHAR(80) NULL,
  status       ENUM('pending','submitted','success','failed','cancelled') NOT NULL DEFAULT 'pending',
  created_at   DATETIME NOT NULL,
  paid_at      DATETIME NULL,
  INDEX idx_user (user_id, id),
  INDEX idx_status (status),
  CONSTRAINT fk_pay_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS offers (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title         VARCHAR(160) NOT NULL,
  subtitle      VARCHAR(255) NULL,
  kind          ENUM('recharge','festival','referral') NOT NULL DEFAULT 'recharge',
  bonus_percent DECIMAL(5,2) NOT NULL DEFAULT 0,
  flat_bonus    DECIMAL(10,2) NOT NULL DEFAULT 0,
  min_amount    DECIMAL(10,2) NOT NULL DEFAULT 0,
  badge         VARCHAR(30) NULL,
  image         VARCHAR(500) NULL,
  valid_till    DATE NULL,
  is_active     TINYINT(1) NOT NULL DEFAULT 1,
  sort_order    INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- appointments ----------
CREATE TABLE IF NOT EXISTS appointments (
  id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code           VARCHAR(30) NOT NULL UNIQUE,
  user_id        INT UNSIGNED NOT NULL,
  astrologer_id  INT UNSIGNED NOT NULL,
  type           ENUM('chat','audio','video') NOT NULL,
  slot_date      DATE NOT NULL,
  slot_time      TIME NOT NULL,
  duration_min   SMALLINT UNSIGNED NOT NULL DEFAULT 30,
  rate           DECIMAL(10,2) NOT NULL DEFAULT 0,
  amount         DECIMAL(10,2) NOT NULL DEFAULT 0,
  status         ENUM('pending','confirmed','completed','cancelled','rejected') NOT NULL DEFAULT 'confirmed',
  cancel_reason  VARCHAR(255) NULL,
  cancelled_by   VARCHAR(20) NULL,
  note           VARCHAR(500) NULL,
  rescheduled_from VARCHAR(40) NULL,            -- "2026-10-20 14:00"
  created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_user (user_id, slot_date),
  INDEX idx_astro (astrologer_id, slot_date),
  CONSTRAINT fk_apt_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE,
  CONSTRAINT fk_apt_astro FOREIGN KEY (astrologer_id) REFERENCES astrologers(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- kundli ----------
CREATE TABLE IF NOT EXISTS kundlis (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id    INT UNSIGNED NOT NULL,
  name       VARCHAR(120) NOT NULL,
  gender     VARCHAR(20) NULL,
  birth_date DATE NOT NULL,
  birth_time TIME NOT NULL,
  place      VARCHAR(150) NOT NULL,
  lat        DECIMAL(9,5) NOT NULL,
  lon        DECIMAL(9,5) NOT NULL,
  tz_offset  DECIMAL(4,2) NOT NULL DEFAULT 5.5,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_user (user_id),
  CONSTRAINT fk_kundli_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- store ----------
CREATE TABLE IF NOT EXISTS product_categories (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name        VARCHAR(120) NOT NULL,
  subtitle    VARCHAR(160) NULL,
  image       VARCHAR(500) NULL,
  color       VARCHAR(10) NULL,
  is_active   TINYINT(1) NOT NULL DEFAULT 1,
  sort_order  INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS products (
  id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  category_id    INT UNSIGNED NULL,
  name           VARCHAR(160) NOT NULL,
  subtitle       VARCHAR(160) NULL,              -- "Original & Certified Gemstone"
  image          VARCHAR(500) NULL,
  image2         VARCHAR(500) NULL,
  image3         VARCHAR(500) NULL,
  price          DECIMAL(10,2) NOT NULL,
  mrp            DECIMAL(10,2) NULL,
  badges         VARCHAR(255) NULL,              -- comma list: IGI Certified, Natural & Original, Energized
  variant        VARCHAR(80) NULL,               -- gemstone type / mukhi, used by filters
  origin         VARCHAR(60) NULL,
  color          VARCHAR(30) NULL,
  description    TEXT NULL,
  stock          INT NOT NULL DEFAULT 100,
  rating         DECIMAL(3,2) NOT NULL DEFAULT 0,
  rating_count   INT UNSIGNED NOT NULL DEFAULT 0,
  sold_count     INT UNSIGNED NOT NULL DEFAULT 0,
  is_featured    TINYINT(1) NOT NULL DEFAULT 0,
  is_bestseller  TINYINT(1) NOT NULL DEFAULT 0,
  is_active      TINYINT(1) NOT NULL DEFAULT 1,
  sort_order     INT NOT NULL DEFAULT 0,
  created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_cat (category_id, is_active),
  CONSTRAINT fk_prod_cat FOREIGN KEY (category_id) REFERENCES product_categories(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS cart_items (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id    INT UNSIGNED NOT NULL,
  product_id INT UNSIGNED NOT NULL,
  qty        SMALLINT UNSIGNED NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_cart (user_id, product_id),
  CONSTRAINT fk_cart_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE,
  CONSTRAINT fk_cart_prod FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS wishlist (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id    INT UNSIGNED NOT NULL,
  product_id INT UNSIGNED NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_wish (user_id, product_id),
  CONSTRAINT fk_wish_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE,
  CONSTRAINT fk_wish_prod FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS addresses (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id    INT UNSIGNED NOT NULL,
  label      VARCHAR(20) NOT NULL DEFAULT 'Home',
  name       VARCHAR(120) NOT NULL,
  phone      VARCHAR(20) NOT NULL,
  pincode    VARCHAR(10) NOT NULL,
  line1      VARCHAR(255) NOT NULL,
  locality   VARCHAR(160) NULL,
  city       VARCHAR(120) NOT NULL,
  state      VARCHAR(120) NOT NULL,
  is_default TINYINT(1) NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_user (user_id),
  CONSTRAINT fk_addr_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS coupons (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code         VARCHAR(30) NOT NULL UNIQUE,
  title        VARCHAR(160) NOT NULL,           -- "Get 10% OFF"
  description  VARCHAR(255) NULL,
  kind         ENUM('percent','flat','free_shipping') NOT NULL DEFAULT 'percent',
  value        DECIMAL(10,2) NOT NULL DEFAULT 0,
  max_discount DECIMAL(10,2) NULL,
  min_order    DECIMAL(10,2) NOT NULL DEFAULT 0,
  first_order_only TINYINT(1) NOT NULL DEFAULT 0,
  badge        VARCHAR(30) NULL,                -- Recommended / Best Offer
  valid_till   DATE NULL,
  is_active    TINYINT(1) NOT NULL DEFAULT 1,
  sort_order   INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS orders (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code            VARCHAR(30) NOT NULL UNIQUE,
  user_id         INT UNSIGNED NOT NULL,
  address         TEXT NOT NULL,                 -- JSON snapshot
  items_count     SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  subtotal        DECIMAL(12,2) NOT NULL,
  discount        DECIMAL(12,2) NOT NULL DEFAULT 0,
  shipping        DECIMAL(10,2) NOT NULL DEFAULT 0,
  total           DECIMAL(12,2) NOT NULL,
  coupon_code     VARCHAR(30) NULL,
  payment_method  VARCHAR(40) NOT NULL,          -- upi / card / netbanking / wallet / cod
  payment_status  ENUM('pending','paid','failed','refunded','cod') NOT NULL DEFAULT 'pending',
  status          ENUM('pending_payment','placed','confirmed','processing','shipped','out_for_delivery','delivered','cancelled','returned') NOT NULL DEFAULT 'placed',
  courier         VARCHAR(60) NULL,
  tracking_id     VARCHAR(60) NULL,
  expected_from   DATE NULL,
  expected_to     DATE NULL,
  timeline        TEXT NULL,                     -- JSON {status: datetime}
  cancel_reason   VARCHAR(255) NULL,
  created_at      DATETIME NOT NULL,
  updated_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_user (user_id, id),
  INDEX idx_status (status),
  CONSTRAINT fk_order_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS order_items (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  order_id   INT UNSIGNED NOT NULL,
  product_id INT UNSIGNED NULL,
  name       VARCHAR(160) NOT NULL,
  subtitle   VARCHAR(160) NULL,
  image      VARCHAR(500) NULL,
  badges     VARCHAR(255) NULL,
  price      DECIMAL(10,2) NOT NULL,
  mrp        DECIMAL(10,2) NULL,
  qty        SMALLINT UNSIGNED NOT NULL,
  INDEX idx_order (order_id),
  CONSTRAINT fk_oi_order FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- refunds ----------
CREATE TABLE IF NOT EXISTS refunds (
  id             INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code           VARCHAR(30) NULL UNIQUE,
  user_id        INT UNSIGNED NOT NULL,
  title          VARCHAR(160) NOT NULL,          -- "Refund - Cancelled Consultation"
  ref_type       VARCHAR(30) NULL,               -- appointment / order / consultation / payment
  ref_id         INT UNSIGNED NULL,
  ref_label      VARCHAR(160) NULL,
  amount         DECIMAL(12,2) NOT NULL,
  refund_to      ENUM('wallet','source') NOT NULL DEFAULT 'wallet',
  payment_method VARCHAR(60) NULL,
  status         ENUM('requested','under_review','initiated','completed','failed','cancelled') NOT NULL DEFAULT 'requested',
  reason         VARCHAR(255) NULL,
  admin_note     VARCHAR(255) NULL,
  timeline       TEXT NULL,                      -- JSON {status: datetime}
  created_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_user (user_id, id),
  CONSTRAINT fk_refund_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- notifications & support ----------
CREATE TABLE IF NOT EXISTS notifications (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_type  ENUM('user','astrologer','all_users','all_astrologers') NOT NULL,
  owner_id    INT UNSIGNED NULL,
  title       VARCHAR(160) NOT NULL,
  body        VARCHAR(500) NULL,
  kind        VARCHAR(30) NOT NULL DEFAULT 'info', -- info / wallet / order / appointment / offer / call
  is_read     TINYINT(1) NOT NULL DEFAULT 0,
  created_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_owner (owner_type, owner_id, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS support_tickets (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_type  ENUM('user','astrologer') NOT NULL,
  owner_id    INT UNSIGNED NOT NULL,
  owner_name  VARCHAR(120) NULL,
  subject     VARCHAR(160) NOT NULL,
  message     TEXT NOT NULL,
  priority    ENUM('low','medium','high') NOT NULL DEFAULT 'medium',
  status      ENUM('open','in_progress','resolved','closed') NOT NULL DEFAULT 'open',
  admin_reply TEXT NULL,
  created_at  DATETIME NOT NULL,
  updated_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_owner (owner_type, owner_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- pandit payouts ----------
CREATE TABLE IF NOT EXISTS withdrawals (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  astrologer_id INT UNSIGNED NOT NULL,
  amount        DECIMAL(12,2) NOT NULL,
  method        VARCHAR(160) NULL,               -- "HDFC Bank ••••4567" / UPI
  status        ENUM('requested','processing','paid','rejected') NOT NULL DEFAULT 'requested',
  admin_note    VARCHAR(255) NULL,
  paid_ref      VARCHAR(80) NULL,
  created_at    DATETIME NOT NULL,
  updated_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_astro (astrologer_id, id),
  CONSTRAINT fk_wd_astro FOREIGN KEY (astrologer_id) REFERENCES astrologers(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- settings ----------
INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('dharm_app_name',        'Astrovani'),
('dharm_tagline',         'Guidance for a Brighter Tomorrow'),
('payment_gateway',       'test'),     -- test | upi | razorpay  (keys go in api/config.php)
('commission_percent',    '30'),       -- platform share of consultation earnings
('min_withdrawal',        '500'),
('min_recharge',          '100'),
('shipping_charge',       '99'),
('free_shipping_above',   '3300'),
('cod_max_amount',        '10000'),
('welcome_bonus',         '50'),
('referral_bonus',        '100'),
('signup_free_minutes',   '0');

-- Astrovani rebrand of the existing app name (only when it still has the old default)
UPDATE settings SET setting_value = 'Astrovani' WHERE setting_key = 'dharm_app_name' AND setting_value IN ('DharmSetu', '');
UPDATE settings SET setting_value = 'Guidance for a Brighter Tomorrow' WHERE setting_key = 'dharm_tagline' AND setting_value IN ('Bhakti • Seva • Samvaad', '');

-- Admin panel branding (only replaces the old real-estate defaults)
UPDATE settings SET setting_value = 'Astrovani' WHERE setting_key = 'site_name' AND setting_value IN ('DreamNest Realty', 'Real Estate', '');
UPDATE settings SET setting_value = '#f97316' WHERE setting_key = 'brand_color' AND setting_value = '#4f46e5';
UPDATE settings SET setting_value = 'uploads/site/sample_astrovani_lotus.png' WHERE setting_key = 'logo' AND setting_value = '';
UPDATE settings SET setting_value = 'Guidance for a Brighter Tomorrow' WHERE setting_key = 'tagline' AND setting_value LIKE 'Find a place%';

-- ---------- Login methods: email sign-up / verification / password reset, Google, device sessions ----------
ALTER TABLE app_users
  MODIFY COLUMN phone VARCHAR(30) NULL,                       -- email / Google accounts may have no mobile number
  ADD COLUMN IF NOT EXISTS email_verified_at DATETIME NULL AFTER email;

ALTER TABLE astrologers
  ADD COLUMN IF NOT EXISTS email_verified_at DATETIME NULL AFTER email;

ALTER TABLE app_tokens
  ADD COLUMN IF NOT EXISTS ip           VARCHAR(45) NULL AFTER device,
  ADD COLUMN IF NOT EXISTS last_used_at DATETIME NULL AFTER ip;

CREATE TABLE IF NOT EXISTS email_codes (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  email      VARCHAR(150) NOT NULL,
  role       ENUM('user','astrologer') NOT NULL,
  purpose    ENUM('verify','reset') NOT NULL,
  code_hash  CHAR(64) NOT NULL,
  attempts   TINYINT UNSIGNED NOT NULL DEFAULT 0,
  expires_at DATETIME NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_email (email, role, purpose)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- Admin roles: super admin + sub admins with module permissions ----------
ALTER TABLE admins
  ADD COLUMN IF NOT EXISTS role          ENUM('super','sub') NOT NULL DEFAULT 'super' AFTER password_hash,  -- existing admins stay super admins
  ADD COLUMN IF NOT EXISTS permissions   TEXT NULL AFTER role,                                            -- JSON list of module keys (sub admins)
  ADD COLUMN IF NOT EXISTS is_active     TINYINT(1) NOT NULL DEFAULT 1 AFTER permissions,
  ADD COLUMN IF NOT EXISTS last_login_at DATETIME NULL AFTER is_active;

-- ---------- Email, WhatsApp & push notifications ----------
-- Templates per event and channel (admin can edit; built-in defaults are used when a row is missing).
CREATE TABLE IF NOT EXISTS notification_templates (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  event_key   VARCHAR(60) NOT NULL,
  channel     ENUM('email','whatsapp','push','inapp') NOT NULL,
  is_active   TINYINT(1) NOT NULL DEFAULT 1,
  subject     VARCHAR(200) NULL,          -- email subject / push & in-app title
  body        TEXT NULL,                  -- text with {{placeholders}}
  wa_template VARCHAR(120) NULL,          -- approved WhatsApp template name (Meta)
  wa_lang     VARCHAR(12) NULL,
  wa_params   VARCHAR(500) NULL,          -- comma-separated placeholders, in template order
  updated_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_event_channel (event_key, channel)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Firebase Cloud Messaging device tokens.
CREATE TABLE IF NOT EXISTS push_tokens (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_type   ENUM('user','astrologer') NOT NULL,
  owner_id     INT UNSIGNED NOT NULL,
  token        VARCHAR(255) NOT NULL,
  platform     VARCHAR(20) NULL,
  created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  last_seen_at DATETIME NULL,
  UNIQUE KEY uq_token (token),
  KEY idx_owner (owner_type, owner_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- What each user / astrologer wants to receive (JSON) + their email unsubscribe token.
CREATE TABLE IF NOT EXISTS notification_prefs (
  owner_type        ENUM('user','astrologer') NOT NULL,
  owner_id          INT UNSIGNED NOT NULL,
  prefs             TEXT NULL,
  unsubscribe_token CHAR(32) NOT NULL,
  updated_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (owner_type, owner_id),
  UNIQUE KEY uq_unsub (unsubscribe_token)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Admin campaigns: promotions, announcements and special occasions, sent now or scheduled.
CREATE TABLE IF NOT EXISTS notification_campaigns (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title        VARCHAR(160) NOT NULL,
  category     ENUM('promotions','announcements','occasions') NOT NULL DEFAULT 'promotions',
  audience     ENUM('users','astrologers') NOT NULL DEFAULT 'users',
  filters      TEXT NULL,                 -- JSON: city, language, sign, inactive_days, active_days, has_orders...
  channels     VARCHAR(60) NOT NULL,      -- comma list: email,whatsapp,push,inapp
  subject      VARCHAR(200) NULL,
  body         TEXT NOT NULL,
  image_url    VARCHAR(500) NULL,
  wa_template  VARCHAR(120) NULL,
  wa_lang      VARCHAR(12) NULL,
  wa_params    VARCHAR(500) NULL,
  schedule_at  DATETIME NULL,
  status       ENUM('draft','scheduled','sending','sent','cancelled') NOT NULL DEFAULT 'draft',
  targeted     INT UNSIGNED NOT NULL DEFAULT 0,
  created_by   INT UNSIGNED NULL,
  created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  sent_at      DATETIME NULL,
  KEY idx_due (status, schedule_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Every email / WhatsApp / push / in-app message: the send queue and the delivery report.
CREATE TABLE IF NOT EXISTS notification_log (
  id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  event_key   VARCHAR(60) NOT NULL,
  campaign_id INT UNSIGNED NULL,
  channel     ENUM('email','whatsapp','push','inapp') NOT NULL,
  owner_type  ENUM('user','astrologer') NOT NULL,
  owner_id    INT UNSIGNED NOT NULL,
  recipient   VARCHAR(190) NULL,          -- email / phone / "n devices"
  title       VARCHAR(200) NULL,
  body        TEXT NULL,
  payload     TEXT NULL,                  -- JSON extras (push data, WhatsApp params, image)
  status      ENUM('queued','sent','failed','skipped') NOT NULL DEFAULT 'queued',
  error       VARCHAR(255) NULL,
  dedupe_key  VARCHAR(120) NULL,          -- stops reminders / daily messages being sent twice
  attempts    TINYINT UNSIGNED NOT NULL DEFAULT 0,
  send_after  DATETIME NULL,              -- quiet hours: wait until this time
  created_at  DATETIME NOT NULL,
  sent_at     DATETIME NULL,
  KEY idx_queue (status, send_after),
  KEY idx_campaign (campaign_id, status),
  KEY idx_owner (owner_type, owner_id, created_at),
  KEY idx_report (created_at, channel, status),
  UNIQUE KEY uq_dedupe (dedupe_key, channel)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- User management & astrology profiles ----------
-- Saved kundlis double as family profiles (spouse, children, parents…) under one account.
ALTER TABLE kundlis
  ADD COLUMN IF NOT EXISTS relation   VARCHAR(20) NOT NULL DEFAULT 'other' AFTER name,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP NULL DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP;

ALTER TABLE app_users
  ADD COLUMN IF NOT EXISTS block_reason VARCHAR(255) NULL AFTER status,
  ADD COLUMN IF NOT EXISTS blocked_at   DATETIME NULL AFTER block_reason;

ALTER TABLE astrologers
  ADD COLUMN IF NOT EXISTS is_blocked   TINYINT(1) NOT NULL DEFAULT 0 AFTER is_verified,
  ADD COLUMN IF NOT EXISTS block_reason VARCHAR(255) NULL AFTER is_blocked;

-- Things not recorded elsewhere (logins, profile edits, blocks…) for the user activity timeline.
CREATE TABLE IF NOT EXISTS user_activity (
  id         BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_type ENUM('user','astrologer') NOT NULL,
  owner_id   INT UNSIGNED NOT NULL,
  action     VARCHAR(40) NOT NULL,
  detail     VARCHAR(255) NULL,
  actor      VARCHAR(80) NULL,          -- "admin:Name" when an admin did it
  ip         VARCHAR(45) NULL,
  created_at DATETIME NOT NULL,
  KEY idx_owner (owner_type, owner_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Users reporting astrologers and astrologers reporting users.
CREATE TABLE IF NOT EXISTS reports (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  reporter_type   ENUM('user','astrologer') NOT NULL,
  reporter_id     INT UNSIGNED NOT NULL,
  target_type     ENUM('user','astrologer') NOT NULL,
  target_id       INT UNSIGNED NOT NULL,
  reason          VARCHAR(40) NOT NULL,
  details         TEXT NULL,
  conversation_id INT UNSIGNED NULL,
  status          ENUM('open','reviewing','resolved','dismissed') NOT NULL DEFAULT 'open',
  admin_note      VARCHAR(500) NULL,
  action_taken    VARCHAR(60) NULL,
  handled_by      INT UNSIGNED NULL,
  created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at      TIMESTAMP NULL DEFAULT NULL ON UPDATE CURRENT_TIMESTAMP,
  KEY idx_status (status, created_at),
  KEY idx_target (target_type, target_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- Analytics ----------
-- One row per person per day they used the app (daily / weekly / monthly active users, retention, cohorts).
CREATE TABLE IF NOT EXISTS daily_active (
  day        DATE NOT NULL,
  owner_type ENUM('user','astrologer') NOT NULL,
  owner_id   INT UNSIGNED NOT NULL,
  PRIMARY KEY (day, owner_type, owner_id),
  KEY idx_owner (owner_type, owner_id, day)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Feature use per person per day (owner_id 0 = guests, counted together).
CREATE TABLE IF NOT EXISTS feature_daily (
  day      DATE NOT NULL,
  feature  VARCHAR(30) NOT NULL,
  owner_id INT UNSIGNED NOT NULL,
  hits     INT UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (day, feature, owner_id),
  KEY idx_feature (feature, day)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Opens / clicks for email (pixel + tracked button), push (tap) and WhatsApp (read receipts).
ALTER TABLE notification_log
  ADD COLUMN IF NOT EXISTS provider_id VARCHAR(120) NULL AFTER error,
  ADD COLUMN IF NOT EXISTS opened_at   DATETIME NULL AFTER sent_at,
  ADD COLUMN IF NOT EXISTS clicked_at  DATETIME NULL AFTER opened_at,
  ADD KEY IF NOT EXISTS idx_provider (provider_id);

ALTER TABLE notification_campaigns
  ADD COLUMN IF NOT EXISTS link_url VARCHAR(500) NULL AFTER image_url;

-- Backfill activity from history so charts are not empty on the first day (safe to re-run).
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(created_at), 'user', user_id FROM consultations;
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(created_at), 'astrologer', astrologer_id FROM consultations WHERE status <> 'missed';
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(created_at), 'user', user_id FROM orders;
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(created_at), 'user', user_id FROM payments;
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(created_at), 'user', user_id FROM appointments;
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(created_at), 'user', id FROM app_users;
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(last_seen_at), 'user', id FROM app_users WHERE last_seen_at IS NOT NULL;
INSERT IGNORE INTO daily_active (day, owner_type, owner_id) SELECT DATE(created_at), owner_type, owner_id FROM app_tokens;

-- ---------- Engagement & retention ----------
ALTER TABLE app_users
  ADD COLUMN IF NOT EXISTS coins             INT NOT NULL DEFAULT 0 AFTER bonus_balance,
  ADD COLUMN IF NOT EXISTS interests         VARCHAR(500) NULL,                -- JSON list chosen by the user
  ADD COLUMN IF NOT EXISTS personalize       TINYINT(1) NOT NULL DEFAULT 1,    -- consent to use activity for recommendations
  ADD COLUMN IF NOT EXISTS anniversary_date  DATE NULL AFTER birth_place,
  ADD COLUMN IF NOT EXISTS referred_by       INT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS referral_rewarded TINYINT(1) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS vrat_follows      VARCHAR(255) NULL;                -- JSON list: ekadashi, purnima, amavasya, pradosh, sankashti, shivratri

CREATE TABLE IF NOT EXISTS user_checkins (
  user_id INT UNSIGNED NOT NULL,
  day     DATE NOT NULL,
  streak  INT UNSIGNED NOT NULL DEFAULT 1,
  coins   INT NOT NULL DEFAULT 0,
  PRIMARY KEY (user_id, day)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Coin ledger: positive = earned, negative = redeemed. ref makes each award happen once.
CREATE TABLE IF NOT EXISTS coin_txns (
  id         BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id    INT UNSIGNED NOT NULL,
  amount     INT NOT NULL,
  reason     VARCHAR(40) NOT NULL,
  note       VARCHAR(160) NULL,
  ref        VARCHAR(80) NULL,
  created_at DATETIME NOT NULL,
  KEY idx_user (user_id, id),
  UNIQUE KEY uq_ref (ref)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS user_badges (
  user_id    INT UNSIGNED NOT NULL,
  badge      VARCHAR(40) NOT NULL,
  awarded_at DATETIME NOT NULL,
  PRIMARY KEY (user_id, badge)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS spiritual_quotes (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  text       VARCHAR(500) NOT NULL,
  author     VARCHAR(120) NULL,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Festivals and auspicious dates entered by the admin (recurring vrats are calculated from the Panchang).
CREATE TABLE IF NOT EXISTS festivals (
  id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name        VARCHAR(120) NOT NULL,
  date        DATE NOT NULL,
  type        ENUM('festival','vrat','auspicious') NOT NULL DEFAULT 'festival',
  description VARCHAR(500) NULL,
  greeting    VARCHAR(300) NULL,
  image       VARCHAR(500) NULL,
  is_active   TINYINT(1) NOT NULL DEFAULT 1,
  created_at  TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_date (date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS promo_codes (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code       VARCHAR(40) NOT NULL,
  title      VARCHAR(160) NULL,
  reward     ENUM('coins','bonus') NOT NULL DEFAULT 'coins',
  amount     DECIMAL(10,2) NOT NULL DEFAULT 0,
  max_uses   INT UNSIGNED NULL,
  per_user   INT UNSIGNED NOT NULL DEFAULT 1,
  starts_on  DATE NULL,
  ends_on    DATE NULL,
  used_count INT UNSIGNED NOT NULL DEFAULT 0,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS promo_redemptions (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  code_id    INT UNSIGNED NOT NULL,
  user_id    INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL,
  KEY idx_code_user (code_id, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS app_feedback (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  owner_type ENUM('user','astrologer') NOT NULL,
  owner_id   INT UNSIGNED NOT NULL,
  rating     TINYINT UNSIGNED NULL,
  message    TEXT NULL,
  context    VARCHAR(60) NULL,
  status     ENUM('new','read','done') NOT NULL DEFAULT 'new',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY idx_status (status, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Surveys: one question per line as "type | question | option1, option2" (type: choice, multi, rating, text).
CREATE TABLE IF NOT EXISTS surveys (
  id           INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title        VARCHAR(160) NOT NULL,
  description  VARCHAR(500) NULL,
  questions    TEXT NOT NULL,
  audience     ENUM('users','astrologers') NOT NULL DEFAULT 'users',
  reward_coins INT NOT NULL DEFAULT 0,
  starts_on    DATE NULL,
  ends_on      DATE NULL,
  is_active    TINYINT(1) NOT NULL DEFAULT 1,
  created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS survey_responses (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  survey_id  INT UNSIGNED NOT NULL,
  owner_type ENUM('user','astrologer') NOT NULL,
  owner_id   INT UNSIGNED NOT NULL,
  answers    TEXT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_once (survey_id, owner_type, owner_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS announcements (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title      VARCHAR(160) NOT NULL,
  body       VARCHAR(1000) NULL,
  image      VARCHAR(500) NULL,
  link       VARCHAR(500) NULL,
  style      ENUM('banner','popup') NOT NULL DEFAULT 'banner',
  audience   ENUM('users','astrologers','all') NOT NULL DEFAULT 'users',
  starts_on  DATE NULL,
  ends_on    DATE NULL,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS announcement_seen (
  announcement_id INT UNSIGNED NOT NULL,
  owner_type      ENUM('user','astrologer') NOT NULL,
  owner_id        INT UNSIGNED NOT NULL,
  dismissed_at    DATETIME NOT NULL,
  PRIMARY KEY (announcement_id, owner_type, owner_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- A few quotes to start with (only when the table is empty).
INSERT INTO spiritual_quotes (text, author, sort_order)
SELECT * FROM (
  SELECT 'You have a right to perform your duty, but not to the fruits of your actions.' AS t, 'Bhagavad Gita 2.47' AS a, 1 AS o
  UNION ALL SELECT 'The mind is restless and difficult to restrain, but it is subdued by practice.', 'Bhagavad Gita 6.35', 2
  UNION ALL SELECT 'Arise, awake, and stop not till the goal is reached.', 'Swami Vivekananda', 3
  UNION ALL SELECT 'Truth is one; the wise call it by many names.', 'Rig Veda 1.164.46', 4
  UNION ALL SELECT 'When meditation is mastered, the mind is steady like the flame of a lamp in a windless place.', 'Bhagavad Gita 6.19', 5
  UNION ALL SELECT 'Service to mankind is service to God.', 'Swami Vivekananda', 6
  UNION ALL SELECT 'Where there is righteousness, there is victory.', 'Mahabharata', 7
) q
WHERE NOT EXISTS (SELECT 1 FROM spiritual_quotes);

-- ---------- Community, live & safety: feed, likes, comments, shares, gifts, blocking, moderation ----------
ALTER TABLE community_posts
  ADD COLUMN IF NOT EXISTS user_id        INT UNSIGNED NULL AFTER astrologer_id,
  ADD COLUMN IF NOT EXISTS status         VARCHAR(12) NOT NULL DEFAULT 'visible' AFTER is_active,   -- visible | pending | hidden
  ADD COLUMN IF NOT EXISTS likes_count    INT UNSIGNED NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS comments_count INT UNSIGNED NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS shares_count   INT UNSIGNED NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS reports_count  INT UNSIGNED NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS is_pinned      TINYINT(1) NOT NULL DEFAULT 0,
  ADD INDEX IF NOT EXISTS idx_post_user (user_id);

CREATE TABLE IF NOT EXISTS post_likes (
  post_id    INT UNSIGNED NOT NULL,
  owner_type VARCHAR(12) NOT NULL,          -- user | astrologer
  owner_id   INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL,
  PRIMARY KEY (post_id, owner_type, owner_id),
  CONSTRAINT fk_pl_post FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS post_comments (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  post_id       INT UNSIGNED NOT NULL,
  owner_type    VARCHAR(12) NOT NULL,       -- user | astrologer
  owner_id      INT UNSIGNED NOT NULL,
  name          VARCHAR(120) NOT NULL,
  body          VARCHAR(1000) NOT NULL,
  status        VARCHAR(12) NOT NULL DEFAULT 'visible',   -- visible | hidden
  reports_count INT UNSIGNED NOT NULL DEFAULT 0,
  created_at    DATETIME NOT NULL,
  KEY idx_post (post_id, id),
  KEY idx_owner (owner_type, owner_id, created_at),
  CONSTRAINT fk_pc_post FOREIGN KEY (post_id) REFERENCES community_posts(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- People someone blocked: hidden from their feed / live chat and cannot message or call them.
CREATE TABLE IF NOT EXISTS user_blocks (
  blocker_type VARCHAR(12) NOT NULL,
  blocker_id   INT UNSIGNED NOT NULL,
  blocked_type VARCHAR(12) NOT NULL,
  blocked_id   INT UNSIGNED NOT NULL,
  created_at   DATETIME NOT NULL,
  PRIMARY KEY (blocker_type, blocker_id, blocked_type, blocked_id),
  KEY idx_blocked (blocked_type, blocked_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Digital gifts (Admin → Community → Gifts), sent in live sessions and chats from the wallet.
CREATE TABLE IF NOT EXISTS gifts (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name       VARCHAR(60) NOT NULL,
  icon       VARCHAR(16) NOT NULL,          -- emoji shown and animated in the apps
  image      VARCHAR(500) NULL,             -- optional picture instead of the emoji
  price      DECIMAL(10,2) NOT NULL DEFAULT 0,
  animation  VARCHAR(12) NOT NULL DEFAULT 'float',      -- float | burst | rain | spin | glow
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_gift_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gift_sends (
  id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  gift_id         INT UNSIGNED NULL,
  gift_name       VARCHAR(60) NOT NULL,
  icon            VARCHAR(16) NOT NULL,
  user_id         INT UNSIGNED NOT NULL,
  astrologer_id   INT UNSIGNED NOT NULL,
  live_session_id INT UNSIGNED NULL,
  conversation_id INT UNSIGNED NULL,
  price           DECIMAL(10,2) NOT NULL,
  astro_earning   DECIMAL(10,2) NOT NULL DEFAULT 0,
  created_at      DATETIME NOT NULL,
  KEY idx_astro (astrologer_id, created_at),
  KEY idx_user (user_id, created_at),
  KEY idx_live (live_session_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO gifts (name, icon, price, animation, sort_order) VALUES
('Flower', '🌸', 11, 'float', 1), ('Diya', '🪔', 21, 'glow', 2), ('Pranam', '🙏', 31, 'float', 3), ('Nariyal', '🥥', 51, 'burst', 4),
('Ghanti', '🔔', 101, 'spin', 5), ('Lotus', '🪷', 151, 'burst', 6), ('Mukut', '👑', 501, 'rain', 7), ('Mandir', '🛕', 1001, 'rain', 8);

ALTER TABLE live_comments
  ADD COLUMN IF NOT EXISTS status    VARCHAR(12) NOT NULL DEFAULT 'visible',   -- visible | hidden
  ADD COLUMN IF NOT EXISTS hidden_at DATETIME NULL,
  ADD COLUMN IF NOT EXISTS gift_id   INT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS extra     VARCHAR(255) NULL;                        -- gift icon / animation (JSON)

ALTER TABLE live_sessions
  ADD COLUMN IF NOT EXISTS likes_count      INT UNSIGNED NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS gifts_total      DECIMAL(10,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS comments_enabled TINYINT(1) NOT NULL DEFAULT 1;

-- Viewers the host muted in one live session.
CREATE TABLE IF NOT EXISTS live_mutes (
  session_id INT UNSIGNED NOT NULL,
  user_id    INT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL,
  PRIMARY KEY (session_id, user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Reports can point at a post, comment, live comment or chat message.
ALTER TABLE reports
  ADD COLUMN IF NOT EXISTS content_type VARCHAR(20) NULL AFTER conversation_id,   -- post | comment | live_comment | message
  ADD COLUMN IF NOT EXISTS content_id   BIGINT UNSIGNED NULL AFTER content_type,
  ADD COLUMN IF NOT EXISTS content_text VARCHAR(1000) NULL AFTER content_id;

INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('community_user_posts', '1'), ('community_post_approval', '0'), ('gifts_enabled', '1'), ('gift_commission_percent', ''),
('spam_banned_words', ''), ('spam_block_links', '1'), ('spam_block_phone', '1'), ('spam_max_per_minute', '6'), ('spam_auto_hide_reports', '3'),
('live_reactions', '❤️,🙏,🔥,👏,🌸,🕉️');

-- ---------- Seva & premium: donation categories, receipts, donor privacy, temple details, pooja packages, premium plans ----------
ALTER TABLE wallet_transactions
  MODIFY COLUMN kind ENUM('recharge','consultation','bonus','refund','order','adjustment','gift','donation','pooja','premium','cashback') NOT NULL;
ALTER TABLE payments
  MODIFY COLUMN purpose ENUM('wallet','order','donation','pooja','premium') NOT NULL;

-- Donation categories (Admin → Seva → Donation Categories)
CREATE TABLE IF NOT EXISTS donation_categories (
  id                INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name              VARCHAR(120) NOT NULL,
  description       VARCHAR(500) NULL,
  icon              VARCHAR(16) NULL,             -- emoji shown when there is no image
  image             VARCHAR(500) NULL,
  temple_id         INT UNSIGNED NULL,            -- only for this temple (empty: everywhere)
  suggested_amounts VARCHAR(120) NULL,            -- e.g. 101,251,501,1100
  goal_amount       DECIMAL(12,2) NULL,
  is_featured       TINYINT(1) NOT NULL DEFAULT 0,
  is_active         TINYINT(1) NOT NULL DEFAULT 1,
  sort_order        INT NOT NULL DEFAULT 0,
  created_at        TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_dc_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO donation_categories (name, description, icon, suggested_amounts, goal_amount, is_featured, sort_order) VALUES
('Anna Daan', 'Feed devotees and the needy with prasad and meals.', '🍛', '101,251,501,1100', 100000, 1, 1),
('Gau Seva', 'Fodder, shelter and care for cows in gaushalas.', '🐄', '101,251,501,1100', 75000, 1, 2),
('Temple Renovation', 'Help restore and maintain temple buildings.', '🛕', '501,1100,2100,5100', 500000, 1, 3),
('Deep Daan', 'Light diyas in the temple on your behalf.', '🪔', '51,101,251,501', NULL, 0, 4),
('Vidya Daan', 'Support the education of children and Vedic students.', '📚', '251,501,1100,2100', 200000, 0, 5),
('General Seva', 'Where it is needed most: daily pooja, festivals and seva.', '🙏', '101,251,501,1001', NULL, 0, 6);

ALTER TABLE donations
  ADD COLUMN IF NOT EXISTS category_id INT UNSIGNED NULL AFTER live_session_id,
  ADD COLUMN IF NOT EXISTS hide_amount TINYINT(1) NOT NULL DEFAULT 0 AFTER show_name,
  ADD COLUMN IF NOT EXISTS receipt_no  VARCHAR(30) NULL,
  ADD COLUMN IF NOT EXISTS method      VARCHAR(20) NULL,
  ADD COLUMN IF NOT EXISTS payment_id  INT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS paid_at     DATETIME NULL,
  ADD INDEX IF NOT EXISTS idx_don_cat (category_id, payment_status),
  ADD INDEX IF NOT EXISTS idx_don_paid (payment_status, id);

-- Temple details: more photos, map location, phone, facilities
ALTER TABLE temples
  ADD COLUMN IF NOT EXISTS image2     VARCHAR(500) NULL AFTER image,
  ADD COLUMN IF NOT EXISTS image3     VARCHAR(500) NULL AFTER image2,
  ADD COLUMN IF NOT EXISTS image4     VARCHAR(500) NULL AFTER image3,
  ADD COLUMN IF NOT EXISTS lat        DECIMAL(9,6) NULL AFTER map_url,
  ADD COLUMN IF NOT EXISTS lon        DECIMAL(9,6) NULL AFTER lat,
  ADD COLUMN IF NOT EXISTS phone      VARCHAR(30) NULL AFTER lon,
  ADD COLUMN IF NOT EXISTS facilities VARCHAR(500) NULL AFTER phone,       -- comma separated: Parking, Prasad, Wheelchair…
  ADD COLUMN IF NOT EXISTS timings_note VARCHAR(255) NULL AFTER close_time; -- e.g. "Closed 1–4 PM for bhog"

-- Pooja packages and details
ALTER TABLE poojas
  ADD COLUMN IF NOT EXISTS packages    TEXT NULL AFTER price,      -- one per line: "Family (up to 4 names) | 1100"
  ADD COLUMN IF NOT EXISTS benefits    TEXT NULL AFTER packages,   -- one per line
  ADD COLUMN IF NOT EXISTS includes    TEXT NULL AFTER benefits,   -- one per line: "Video of the pooja", "Prasad by post"
  ADD COLUMN IF NOT EXISTS is_featured TINYINT(1) NOT NULL DEFAULT 0;

ALTER TABLE pooja_bookings
  ADD COLUMN IF NOT EXISTS booking_code     VARCHAR(30) NULL AFTER id,
  ADD COLUMN IF NOT EXISTS package_name     VARCHAR(120) NULL AFTER pooja_name,
  ADD COLUMN IF NOT EXISTS method           VARCHAR(20) NULL,
  ADD COLUMN IF NOT EXISTS payment_id       INT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS paid_at          DATETIME NULL,
  ADD COLUMN IF NOT EXISTS video_url        VARCHAR(500) NULL,     -- recording / live link shared after the pooja
  ADD COLUMN IF NOT EXISTS admin_note       VARCHAR(500) NULL,
  ADD COLUMN IF NOT EXISTS reminder_sent_at DATETIME NULL;

-- Products: up to 5 photos
ALTER TABLE products
  ADD COLUMN IF NOT EXISTS image4 VARCHAR(500) NULL,
  ADD COLUMN IF NOT EXISTS image5 VARCHAR(500) NULL;

-- Premium membership (Admin → Premium → Plans)
CREATE TABLE IF NOT EXISTS subscription_plans (
  id                     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name                   VARCHAR(80) NOT NULL,
  subtitle               VARCHAR(160) NULL,
  price                  DECIMAL(10,2) NOT NULL,
  mrp                    DECIMAL(10,2) NULL,
  duration_days          INT UNSIGNED NOT NULL DEFAULT 30,
  perks                  TEXT NULL,                       -- extra lines shown in the app, one per line
  store_discount_percent DECIMAL(5,2) NOT NULL DEFAULT 0,
  free_shipping          TINYINT(1) NOT NULL DEFAULT 0,
  consult_cashback_percent DECIMAL(5,2) NOT NULL DEFAULT 0,
  coin_multiplier        DECIMAL(4,2) NOT NULL DEFAULT 1,
  badge                  VARCHAR(30) NULL,                -- e.g. "Most popular"
  is_active              TINYINT(1) NOT NULL DEFAULT 1,
  sort_order             INT NOT NULL DEFAULT 0,
  created_at             TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_plan_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO subscription_plans (name, subtitle, price, mrp, duration_days, perks, store_discount_percent, free_shipping, consult_cashback_percent, coin_multiplier, badge, sort_order) VALUES
('Premium Monthly', 'Try every premium benefit for a month', 199, 299, 30, 'Premium badge on your profile\nPriority support', 5, 1, 5, 2, NULL, 1),
('Premium Quarterly', 'Three months of savings and blessings', 499, 897, 90, 'Premium badge on your profile\nPriority support', 10, 1, 10, 2, 'Most popular', 2),
('Premium Yearly', 'Best value for regular seekers', 1499, 3588, 365, 'Premium badge on your profile\nPriority support\nFestival puja reminders first', 15, 1, 15, 3, 'Best value', 3);

CREATE TABLE IF NOT EXISTS user_subscriptions (
  id               INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id          INT UNSIGNED NOT NULL,
  plan_id          INT UNSIGNED NULL,
  plan_name        VARCHAR(80) NOT NULL,
  price            DECIMAL(10,2) NOT NULL,
  starts_at        DATETIME NULL,
  ends_at          DATETIME NULL,
  status           VARCHAR(12) NOT NULL DEFAULT 'pending',   -- pending | active | expired | cancelled
  auto_renew       TINYINT(1) NOT NULL DEFAULT 0,             -- renew from the wallet when it ends
  method           VARCHAR(20) NULL,
  payment_id       INT UNSIGNED NULL,
  reminded_days    VARCHAR(20) NULL,                          -- reminders already sent, e.g. "3,1"
  created_at       DATETIME NOT NULL,
  KEY idx_us_user (user_id, status),
  KEY idx_us_end (status, ends_at),
  CONSTRAINT fk_us_user FOREIGN KEY (user_id) REFERENCES app_users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE app_users
  ADD COLUMN IF NOT EXISTS premium_until DATETIME NULL AFTER is_premium;

INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('donor_feed_enabled', '1'), ('donor_feed_show_amounts', '1'), ('donation_receipt_note', 'Thank you for your generous seva. This receipt is computer generated.'),
('premium_enabled', '1'), ('premium_reminder_days', '3,1');

-- ---------- Admin CMS, audit log & security: rate limits, admin sessions, consent, FAQs, consultation categories ----------
-- Rate limiting (OTP, logins, sign-ups, reports…): one row per bucket and time window
CREATE TABLE IF NOT EXISTS rate_limits (
  bucket       VARCHAR(190) NOT NULL PRIMARY KEY,
  hits         INT UNSIGNED NOT NULL DEFAULT 0,
  window_start DATETIME NOT NULL,
  KEY idx_rl_window (window_start)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Every change an admin makes, plus admin sign-ins (Admin → Security → Audit log)
CREATE TABLE IF NOT EXISTS admin_audit_log (
  id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  admin_id    INT UNSIGNED NULL,
  admin_name  VARCHAR(120) NULL,
  action      VARCHAR(160) NOT NULL,
  method      VARCHAR(8) NOT NULL,
  path        VARCHAR(255) NOT NULL,
  section     VARCHAR(60) NULL,
  target_id   VARCHAR(40) NULL,
  status      SMALLINT UNSIGNED NOT NULL DEFAULT 200,
  details     TEXT NULL,
  ip          VARCHAR(45) NULL,
  user_agent  VARCHAR(255) NULL,
  created_at  DATETIME NOT NULL,
  KEY idx_audit_admin (admin_id, id),
  KEY idx_audit_section (section, id),
  KEY idx_audit_time (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE admin_tokens
  ADD COLUMN IF NOT EXISTS ip           VARCHAR(45) NULL,
  ADD COLUMN IF NOT EXISTS user_agent   VARCHAR(255) NULL,
  ADD COLUMN IF NOT EXISTS last_used_at DATETIME NULL;

-- Consent for marketing messages and analytics (NULL = not asked yet)
ALTER TABLE app_users
  ADD COLUMN IF NOT EXISTS consent_marketing TINYINT(1) NULL,
  ADD COLUMN IF NOT EXISTS consent_analytics TINYINT(1) NULL,
  ADD COLUMN IF NOT EXISTS consent_at        DATETIME NULL;

-- FAQs (Admin → App Content → FAQs)
CREATE TABLE IF NOT EXISTS faqs (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  category   VARCHAR(60) NOT NULL DEFAULT 'General',
  question   VARCHAR(300) NOT NULL,
  answer     TEXT NOT NULL,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_faq_q (question)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO faqs (category, question, answer, sort_order) VALUES
('Consultations', 'How do I talk to an astrologer?', 'Open Astrologers, choose someone who is online and tap Chat, Call or Video. You pay per minute from your wallet; the first minutes may be free for new users.', 1),
('Consultations', 'What if the astrologer does not answer my call?', 'You are never charged for missed or declined calls. You will find them under Consultations → Missed Calls and can call again or send a chat message.', 2),
('Wallet & payments', 'How do I add money to my wallet?', 'Go to Wallet → Add Money, choose an amount (offers add bonus balance) and pay with UPI, card or net banking.', 3),
('Wallet & payments', 'Can I get a refund?', 'Refunds for cancelled orders, poojas and failed payments go back to your wallet. See Refunds in your wallet, and our Refund Policy for details.', 4),
('Poojas & donations', 'How does an e-pooja work?', 'Choose a pooja and package, add the devotee name and gotra, and pay. A verified pandit performs it on the chosen date; we remind you the day before and share the video afterwards.', 5),
('Poojas & donations', 'Where is my donation receipt?', 'Every paid donation has a receipt number. Open Profile → Pooja Bookings & Donations → Donations and tap a donation to download or share the receipt.', 6),
('Account & privacy', 'Who can see my birth details?', 'Only you, and the astrologer you consult when you share them in a chat. Astrologers never see your phone number, email or wallet.', 7),
('Account & privacy', 'How do I delete my account?', 'Go to Profile → Delete Account. Your personal data is removed; you can sign up again any time.', 8);

-- Consultation categories shown in the apps (Admin → App Content → Consultation Categories)
CREATE TABLE IF NOT EXISTS consult_categories (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  label      VARCHAR(60) NOT NULL,
  skill      VARCHAR(80) NOT NULL,
  icon       VARCHAR(40) NOT NULL DEFAULT 'star',
  color      VARCHAR(9) NOT NULL DEFAULT '#F97316',
  subtitle   VARCHAR(160) NULL,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_cc_label (label)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT IGNORE INTO consult_categories (label, skill, subtitle, icon, color, sort_order) VALUES
('Love & Relationship', 'Love & Relationship', 'Get guidance for love, marriage and relationships.', 'favorite_border', '#E5484D', 1),
('Career & Job', 'Career', 'Find the right career path and achieve professional growth.', 'work_outline', '#2F6FEB', 2),
('Health & Wellness', 'Health', 'Get astrology solutions for better health and a balanced life.', 'spa_outlined', '#1F9D55', 3),
('Marriage & Family', 'Marriage', 'Get advice for marriage, family harmony and compatibility.', 'diversity_1_outlined', '#F97316', 4),
('Finance & Wealth', 'Finance', 'Attract prosperity and financial stability.', 'savings_outlined', '#D99A1E', 5),
('Child & Parenthood', 'Child', 'Guidance for child birth, education and bright future.', 'child_care_outlined', '#E5484D', 6),
('Education', 'Education', 'Make the right study choices and achieve academic success.', 'school_outlined', '#7C5CFC', 7),
('Property & Real Estate', 'Property', 'Get insights for buying property, home and vehicle.', 'home_work_outlined', '#2F6FEB', 8),
('Legal Matters', 'Legal', 'Find solutions for legal issues and disputes.', 'gavel_outlined', '#E5484D', 9),
('Spiritual Growth', 'Spiritual', 'Discover your spiritual path and inner peace.', 'self_improvement', '#1F9D55', 10),
('Kundli & Horoscope', 'Vedic', 'Detailed Kundli analysis and personalized predictions.', 'brightness_7_outlined', '#E5484D', 11),
('Numerology', 'Numerology', 'Discover the power of numbers and your lucky digits.', 'pin_outlined', '#7C5CFC', 12),
('Vastu Shastra', 'Vastu', 'Create positive energy in your home and workplace.', 'architecture_outlined', '#D99A1E', 13),
('Remedies & Pooja', 'Remedies', 'Get effective remedies, mantra and pooja guidance.', 'local_fire_department_outlined', '#14B8A6', 14);

-- Faster chat lists and payment lookups
ALTER TABLE consultations ADD INDEX IF NOT EXISTS idx_cons_conv (conversation_id, type, status);
ALTER TABLE payments ADD INDEX IF NOT EXISTS idx_pay_ref (purpose, ref_id);

INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('otp_test_mode', '0'), ('admin_ip_allowlist', ''), ('home_sections', '');

-- ---------- Standard festivals 2026–2027 (calculated from the Panchang; skipped if already present) ----------
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Makar Sankranti / Pongal', '2026-01-14', 'festival', 'Sun enters Capricorn; harvest festival, kite flying and til-gud.', 'Happy Makar Sankranti! May the sun bring warmth and prosperity to your life.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Makar Sankranti / Pongal' AND YEAR(date) = YEAR('2026-01-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Mauni Amavasya', '2026-01-18', 'festival', 'Day of silence and holy bath.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Mauni Amavasya' AND YEAR(date) = YEAR('2026-01-18'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Vasant Panchami', '2026-01-23', 'festival', 'Worship of Goddess Saraswati; start of spring.', 'May Maa Saraswati bless you with wisdom and knowledge. Happy Vasant Panchami!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Vasant Panchami' AND YEAR(date) = YEAR('2026-01-23'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Maha Shivratri', '2026-02-15', 'festival', 'The great night of Lord Shiva — fasting and night-long worship.', 'Har Har Mahadev! May Lord Shiva bless you this Maha Shivratri.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Maha Shivratri' AND YEAR(date) = YEAR('2026-02-15'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Holika Dahan', '2026-03-03', 'festival', 'Bonfire marking the victory of good over evil, on Phalguna Purnima evening.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Holika Dahan' AND YEAR(date) = YEAR('2026-03-03'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Holi', '2026-03-04', 'festival', 'Festival of colours.', 'Wishing you and your family a joyful and colourful Holi!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Holi' AND YEAR(date) = YEAR('2026-03-04'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Chaitra Navratri begins / Gudi Padwa / Ugadi', '2026-03-19', 'festival', 'Hindu New Year (Vikram Samvat) and the first day of Chaitra Navratri.', 'Happy Hindu New Year! May this Navratri bring health, happiness and prosperity.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Chaitra Navratri begins / Gudi Padwa / Ugadi' AND YEAR(date) = YEAR('2026-03-19'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Ram Navami', '2026-03-26', 'festival', 'Birth of Lord Rama at midday (Vaishnava calendars may observe the next day when Navami is present at sunrise).', 'Jai Shri Ram! Wishing you a blessed Ram Navami.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Ram Navami' AND YEAR(date) = YEAR('2026-03-26'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Hanuman Jayanti', '2026-04-02', 'festival', 'Birth of Lord Hanuman.', 'Jai Bajrangbali! May Lord Hanuman give you strength and courage.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Hanuman Jayanti' AND YEAR(date) = YEAR('2026-04-02'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Mesha Sankranti / Baisakhi', '2026-04-14', 'festival', 'Solar new year; harvest festival.', 'Happy Baisakhi!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Mesha Sankranti / Baisakhi' AND YEAR(date) = YEAR('2026-04-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Akshaya Tritiya', '2026-04-19', 'festival', 'An auspicious day for new beginnings, gold and charity.', 'May this Akshaya Tritiya bring never-ending prosperity to your home.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Akshaya Tritiya' AND YEAR(date) = YEAR('2026-04-19'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Buddha Purnima', '2026-05-01', 'festival', 'Birth, enlightenment and nirvana of Lord Buddha.', 'Wishing you peace and compassion this Buddha Purnima.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Buddha Purnima' AND YEAR(date) = YEAR('2026-05-01'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Jagannath Rath Yatra', '2026-07-16', 'festival', 'Chariot festival of Lord Jagannath at Puri.', 'Jai Jagannath! Happy Rath Yatra.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Jagannath Rath Yatra' AND YEAR(date) = YEAR('2026-07-16'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Devshayani Ekadashi', '2026-07-24', 'festival', 'Lord Vishnu goes into yoga nidra; Chaturmas begins.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Devshayani Ekadashi' AND YEAR(date) = YEAR('2026-07-24'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Guru Purnima', '2026-07-29', 'festival', 'A day to honour our gurus and teachers.', 'Happy Guru Purnima! Gratitude to every guru who lights our path.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Guru Purnima' AND YEAR(date) = YEAR('2026-07-29'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Hariyali Teej', '2026-08-15', 'festival', 'Monsoon festival; women fast for marital bliss.', 'Happy Hariyali Teej!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Hariyali Teej' AND YEAR(date) = YEAR('2026-08-15'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Nag Panchami', '2026-08-17', 'festival', 'Worship of the serpent deities.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Nag Panchami' AND YEAR(date) = YEAR('2026-08-17'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Raksha Bandhan', '2026-08-28', 'festival', 'Festival celebrating the bond between brothers and sisters.', 'Happy Raksha Bandhan! May the bond of love grow stronger every year.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Raksha Bandhan' AND YEAR(date) = YEAR('2026-08-28'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Krishna Janmashtami', '2026-09-04', 'festival', 'Birth of Lord Krishna, celebrated at midnight (Smarta tradition may observe the previous night when Ashtami begins before midnight).', 'Jai Shri Krishna! Wishing you a joyful Janmashtami.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Krishna Janmashtami' AND YEAR(date) = YEAR('2026-09-04'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Hartalika Teej', '2026-09-14', 'festival', 'Fast for Goddess Parvati and Lord Shiva.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Hartalika Teej' AND YEAR(date) = YEAR('2026-09-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Ganesh Chaturthi', '2026-09-14', 'festival', 'Birth of Lord Ganesha; start of the 10-day Ganeshotsav.', 'Ganpati Bappa Morya! Wishing you a blessed Ganesh Chaturthi.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Ganesh Chaturthi' AND YEAR(date) = YEAR('2026-09-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Anant Chaturdashi / Ganesh Visarjan', '2026-09-25', 'festival', 'Last day of Ganeshotsav.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Anant Chaturdashi / Ganesh Visarjan' AND YEAR(date) = YEAR('2026-09-25'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Pitru Paksha begins', '2026-09-27', 'festival', 'Fortnight of offerings to ancestors (shraddha).', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Pitru Paksha begins' AND YEAR(date) = YEAR('2026-09-27'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Sarva Pitru Amavasya (Mahalaya)', '2026-10-10', 'festival', 'Shraddha for all ancestors; end of Pitru Paksha.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Sarva Pitru Amavasya (Mahalaya)' AND YEAR(date) = YEAR('2026-10-10'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Sharad Navratri begins', '2026-10-11', 'festival', 'Nine nights of worship of Goddess Durga (Ghatasthapana).', 'Happy Navratri! May Maa Durga bless you with strength and joy.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Sharad Navratri begins' AND YEAR(date) = YEAR('2026-10-11'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Durga Ashtami', '2026-10-19', 'festival', 'Maha Ashtami of Navratri.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Durga Ashtami' AND YEAR(date) = YEAR('2026-10-19'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Maha Navami', '2026-10-20', 'festival', 'Ninth day of Navratri.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Maha Navami' AND YEAR(date) = YEAR('2026-10-20'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Dussehra (Vijayadashami)', '2026-10-20', 'festival', 'Victory of Lord Rama over Ravana.', 'Happy Dussehra! May good always triumph over evil in your life.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Dussehra (Vijayadashami)' AND YEAR(date) = YEAR('2026-10-20'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Sharad Purnima', '2026-10-25', 'festival', 'Full moon of Ashwin; kheer kept under the moonlight.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Sharad Purnima' AND YEAR(date) = YEAR('2026-10-25'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Karwa Chauth', '2026-10-29', 'festival', 'Wives fast till moonrise for their husbands\' long life.', 'Happy Karwa Chauth! May your bond be blessed forever.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Karwa Chauth' AND YEAR(date) = YEAR('2026-10-29'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Dhanteras', '2026-11-06', 'festival', 'Worship of Lord Dhanvantari and Goddess Lakshmi; buying gold and utensils.', 'Happy Dhanteras! May your home be filled with wealth and health.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Dhanteras' AND YEAR(date) = YEAR('2026-11-06'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Narak Chaturdashi (Choti Diwali)', '2026-11-08', 'festival', 'Victory of Lord Krishna over Narakasura.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Narak Chaturdashi (Choti Diwali)' AND YEAR(date) = YEAR('2026-11-08'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Diwali (Lakshmi Puja)', '2026-11-08', 'festival', 'Festival of lights; Lakshmi Puja in the evening.', 'Happy Diwali! May the festival of lights fill your home with joy, peace and prosperity. 🪔' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Diwali (Lakshmi Puja)' AND YEAR(date) = YEAR('2026-11-08'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Govardhan Puja', '2026-11-10', 'festival', 'Worship of Govardhan hill and Lord Krishna (Annakut).', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Govardhan Puja' AND YEAR(date) = YEAR('2026-11-10'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Bhai Dooj', '2026-11-11', 'festival', 'Sisters pray for their brothers\' long life.', 'Happy Bhai Dooj!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Bhai Dooj' AND YEAR(date) = YEAR('2026-11-11'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Chhath Puja', '2026-11-15', 'festival', 'Worship of Surya Dev and Chhathi Maiya (main evening arghya).', 'Happy Chhath Puja! May Surya Dev bless you.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Chhath Puja' AND YEAR(date) = YEAR('2026-11-15'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Dev Uthani Ekadashi', '2026-11-20', 'festival', 'Lord Vishnu awakens; Tulsi Vivah and the wedding season begin.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Dev Uthani Ekadashi' AND YEAR(date) = YEAR('2026-11-20'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Kartik Purnima / Guru Nanak Jayanti', '2026-11-24', 'festival', 'Holy dip day; birth anniversary of Guru Nanak Dev Ji.', 'Happy Kartik Purnima and Guru Nanak Jayanti!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Kartik Purnima / Guru Nanak Jayanti' AND YEAR(date) = YEAR('2026-11-24'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Vivah Panchami', '2026-12-14', 'festival', 'Wedding anniversary of Lord Rama and Sita.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Vivah Panchami' AND YEAR(date) = YEAR('2026-12-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Gita Jayanti', '2026-12-20', 'festival', 'The day Lord Krishna gave the Bhagavad Gita.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Gita Jayanti' AND YEAR(date) = YEAR('2026-12-20'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Makar Sankranti / Pongal', '2027-01-14', 'festival', 'Sun enters Capricorn; harvest festival, kite flying and til-gud.', 'Happy Makar Sankranti! May the sun bring warmth and prosperity to your life.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Makar Sankranti / Pongal' AND YEAR(date) = YEAR('2027-01-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Mauni Amavasya', '2027-02-06', 'festival', 'Day of silence and holy bath.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Mauni Amavasya' AND YEAR(date) = YEAR('2027-02-06'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Vasant Panchami', '2027-02-11', 'festival', 'Worship of Goddess Saraswati; start of spring.', 'May Maa Saraswati bless you with wisdom and knowledge. Happy Vasant Panchami!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Vasant Panchami' AND YEAR(date) = YEAR('2027-02-11'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Maha Shivratri', '2027-03-06', 'festival', 'The great night of Lord Shiva — fasting and night-long worship.', 'Har Har Mahadev! May Lord Shiva bless you this Maha Shivratri.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Maha Shivratri' AND YEAR(date) = YEAR('2027-03-06'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Holika Dahan', '2027-03-22', 'festival', 'Bonfire marking the victory of good over evil, on Phalguna Purnima evening.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Holika Dahan' AND YEAR(date) = YEAR('2027-03-22'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Holi', '2027-03-23', 'festival', 'Festival of colours.', 'Wishing you and your family a joyful and colourful Holi!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Holi' AND YEAR(date) = YEAR('2027-03-23'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Chaitra Navratri begins / Gudi Padwa / Ugadi', '2027-04-07', 'festival', 'Hindu New Year (Vikram Samvat) and the first day of Chaitra Navratri.', 'Happy Hindu New Year! May this Navratri bring health, happiness and prosperity.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Chaitra Navratri begins / Gudi Padwa / Ugadi' AND YEAR(date) = YEAR('2027-04-07'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Mesha Sankranti / Baisakhi', '2027-04-14', 'festival', 'Solar new year; harvest festival.', 'Happy Baisakhi!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Mesha Sankranti / Baisakhi' AND YEAR(date) = YEAR('2027-04-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Ram Navami', '2027-04-15', 'festival', 'Birth of Lord Rama at midday (Vaishnava calendars may observe the next day when Navami is present at sunrise).', 'Jai Shri Ram! Wishing you a blessed Ram Navami.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Ram Navami' AND YEAR(date) = YEAR('2027-04-15'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Hanuman Jayanti', '2027-04-20', 'festival', 'Birth of Lord Hanuman.', 'Jai Bajrangbali! May Lord Hanuman give you strength and courage.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Hanuman Jayanti' AND YEAR(date) = YEAR('2027-04-20'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Akshaya Tritiya', '2027-05-08', 'festival', 'An auspicious day for new beginnings, gold and charity.', 'May this Akshaya Tritiya bring never-ending prosperity to your home.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Akshaya Tritiya' AND YEAR(date) = YEAR('2027-05-08'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Buddha Purnima', '2027-05-20', 'festival', 'Birth, enlightenment and nirvana of Lord Buddha.', 'Wishing you peace and compassion this Buddha Purnima.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Buddha Purnima' AND YEAR(date) = YEAR('2027-05-20'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Jagannath Rath Yatra', '2027-07-05', 'festival', 'Chariot festival of Lord Jagannath at Puri.', 'Jai Jagannath! Happy Rath Yatra.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Jagannath Rath Yatra' AND YEAR(date) = YEAR('2027-07-05'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Devshayani Ekadashi', '2027-07-13', 'festival', 'Lord Vishnu goes into yoga nidra; Chaturmas begins.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Devshayani Ekadashi' AND YEAR(date) = YEAR('2027-07-13'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Guru Purnima', '2027-07-18', 'festival', 'A day to honour our gurus and teachers.', 'Happy Guru Purnima! Gratitude to every guru who lights our path.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Guru Purnima' AND YEAR(date) = YEAR('2027-07-18'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Hariyali Teej', '2027-08-04', 'festival', 'Monsoon festival; women fast for marital bliss.', 'Happy Hariyali Teej!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Hariyali Teej' AND YEAR(date) = YEAR('2027-08-04'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Nag Panchami', '2027-08-06', 'festival', 'Worship of the serpent deities.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Nag Panchami' AND YEAR(date) = YEAR('2027-08-06'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Raksha Bandhan', '2027-08-17', 'festival', 'Festival celebrating the bond between brothers and sisters.', 'Happy Raksha Bandhan! May the bond of love grow stronger every year.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Raksha Bandhan' AND YEAR(date) = YEAR('2027-08-17'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Krishna Janmashtami', '2027-08-25', 'festival', 'Birth of Lord Krishna, celebrated at midnight (Smarta tradition may observe the previous night when Ashtami begins before midnight).', 'Jai Shri Krishna! Wishing you a joyful Janmashtami.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Krishna Janmashtami' AND YEAR(date) = YEAR('2027-08-25'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Hartalika Teej', '2027-09-03', 'festival', 'Fast for Goddess Parvati and Lord Shiva.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Hartalika Teej' AND YEAR(date) = YEAR('2027-09-03'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Ganesh Chaturthi', '2027-09-04', 'festival', 'Birth of Lord Ganesha; start of the 10-day Ganeshotsav.', 'Ganpati Bappa Morya! Wishing you a blessed Ganesh Chaturthi.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Ganesh Chaturthi' AND YEAR(date) = YEAR('2027-09-04'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Anant Chaturdashi / Ganesh Visarjan', '2027-09-14', 'festival', 'Last day of Ganeshotsav.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Anant Chaturdashi / Ganesh Visarjan' AND YEAR(date) = YEAR('2027-09-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Pitru Paksha begins', '2027-09-16', 'festival', 'Fortnight of offerings to ancestors (shraddha).', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Pitru Paksha begins' AND YEAR(date) = YEAR('2027-09-16'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Sarva Pitru Amavasya (Mahalaya)', '2027-09-30', 'festival', 'Shraddha for all ancestors; end of Pitru Paksha.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Sarva Pitru Amavasya (Mahalaya)' AND YEAR(date) = YEAR('2027-09-30'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Sharad Navratri begins', '2027-09-30', 'festival', 'Nine nights of worship of Goddess Durga (Ghatasthapana).', 'Happy Navratri! May Maa Durga bless you with strength and joy.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Sharad Navratri begins' AND YEAR(date) = YEAR('2027-09-30'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Durga Ashtami', '2027-10-07', 'festival', 'Maha Ashtami of Navratri.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Durga Ashtami' AND YEAR(date) = YEAR('2027-10-07'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Maha Navami', '2027-10-09', 'festival', 'Ninth day of Navratri.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Maha Navami' AND YEAR(date) = YEAR('2027-10-09'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Dussehra (Vijayadashami)', '2027-10-09', 'festival', 'Victory of Lord Rama over Ravana.', 'Happy Dussehra! May good always triumph over evil in your life.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Dussehra (Vijayadashami)' AND YEAR(date) = YEAR('2027-10-09'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Sharad Purnima', '2027-10-14', 'festival', 'Full moon of Ashwin; kheer kept under the moonlight.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Sharad Purnima' AND YEAR(date) = YEAR('2027-10-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Karwa Chauth', '2027-10-18', 'festival', 'Wives fast till moonrise for their husbands\' long life.', 'Happy Karwa Chauth! May your bond be blessed forever.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Karwa Chauth' AND YEAR(date) = YEAR('2027-10-18'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Dhanteras', '2027-10-27', 'festival', 'Worship of Lord Dhanvantari and Goddess Lakshmi; buying gold and utensils.', 'Happy Dhanteras! May your home be filled with wealth and health.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Dhanteras' AND YEAR(date) = YEAR('2027-10-27'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Narak Chaturdashi (Choti Diwali)', '2027-10-28', 'festival', 'Victory of Lord Krishna over Narakasura.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Narak Chaturdashi (Choti Diwali)' AND YEAR(date) = YEAR('2027-10-28'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Diwali (Lakshmi Puja)', '2027-10-29', 'festival', 'Festival of lights; Lakshmi Puja in the evening.', 'Happy Diwali! May the festival of lights fill your home with joy, peace and prosperity. 🪔' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Diwali (Lakshmi Puja)' AND YEAR(date) = YEAR('2027-10-29'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Govardhan Puja', '2027-10-30', 'festival', 'Worship of Govardhan hill and Lord Krishna (Annakut).', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Govardhan Puja' AND YEAR(date) = YEAR('2027-10-30'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Bhai Dooj', '2027-10-31', 'festival', 'Sisters pray for their brothers\' long life.', 'Happy Bhai Dooj!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Bhai Dooj' AND YEAR(date) = YEAR('2027-10-31'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Chhath Puja', '2027-11-04', 'festival', 'Worship of Surya Dev and Chhathi Maiya (main evening arghya).', 'Happy Chhath Puja! May Surya Dev bless you.' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Chhath Puja' AND YEAR(date) = YEAR('2027-11-04'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Dev Uthani Ekadashi', '2027-11-09', 'festival', 'Lord Vishnu awakens; Tulsi Vivah and the wedding season begin.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Dev Uthani Ekadashi' AND YEAR(date) = YEAR('2027-11-09'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Kartik Purnima / Guru Nanak Jayanti', '2027-11-14', 'festival', 'Holy dip day; birth anniversary of Guru Nanak Dev Ji.', 'Happy Kartik Purnima and Guru Nanak Jayanti!' FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Kartik Purnima / Guru Nanak Jayanti' AND YEAR(date) = YEAR('2027-11-14'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Vivah Panchami', '2027-12-03', 'festival', 'Wedding anniversary of Lord Rama and Sita.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Vivah Panchami' AND YEAR(date) = YEAR('2027-12-03'));
INSERT INTO festivals (name, date, type, description, greeting) SELECT 'Gita Jayanti', '2027-12-09', 'festival', 'The day Lord Krishna gave the Bhagavad Gita.', NULL FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM festivals WHERE name = 'Gita Jayanti' AND YEAR(date) = YEAR('2027-12-09'));


-- ================= astrovani_sample.sql (demo content) =================
-- =========================================================
--  Astrovani demo content (optional). Import AFTER astrovani.sql.
--  Astrologer logins (Pandit app):  raghav@astrovani.test ... / pandit123
--  Photos live in api/uploads/astrologers|products|product_categories (sample_*.jpg)
-- =========================================================
SET NAMES utf8mb4;

-- ---------- astrologers ----------
INSERT IGNORE INTO astrologers (name, designation, email, phone, password_hash, photo, gender, city, experience_years, languages, skills,
  short_bio, bio, chat_rate, audio_rate, call_rate, rating, rating_count, total_consultations, is_visible, approval_status, sort_order) VALUES
('Acharya Raghav', 'Vedic Astrology Specialist', 'raghav@astrovani.test', '9000000101', '$2y$10$DOOCULtp33qAJsJMAzF1keIJLYAb7mnQuzcaUE9aQFk0dl9R8xtLK',
  'uploads/astrologers/sample_acharya_raghav.jpg', 'male', 'Varanasi', 12, '["Hindi","English","Sanskrit"]',
  '["Vedic","Love & Relationship","Career","Marriage","Kundli Matching","Finance","Remedies"]',
  'Vedic Astrology Specialist', 'I am Acharya Raghav, a Vedic Astrology expert with 12+ years of experience in guiding people through life''s challenges. I specialize in love, career, health, finance, marriage, kundli analysis and remedies. My approach combines traditional Vedic wisdom with practical solutions to help you make better decisions and live a balanced life.',
  45, 55, 60, 4.9, 2348, 5000, 1, 'approved', 1),
('Dr. Meera Sharma', 'Numerology & Career Expert', 'meera@astrovani.test', '9000000102', '$2y$10$DOOCULtp33qAJsJMAzF1keIJLYAb7mnQuzcaUE9aQFk0dl9R8xtLK',
  'uploads/astrologers/sample_meera_sharma.jpg', 'female', 'Jaipur', 8, '["Hindi","English"]',
  '["Numerology","Career","Health","Finance","Name Correction"]',
  'Numerology & Career Expert', 'Dr. Meera Sharma helps people align career and life decisions using numerology, name correction and Vedic insights.',
  40, 45, 55, 4.8, 1820, 3200, 1, 'approved', 2),
('Pandit Vikram', 'Tarot & Horoscope Expert', 'vikram@astrovani.test', '9000000103', '$2y$10$DOOCULtp33qAJsJMAzF1keIJLYAb7mnQuzcaUE9aQFk0dl9R8xtLK',
  'uploads/astrologers/sample_pandit_vikram.jpg', 'male', 'Delhi', 10, '["Hindi","English"]',
  '["Tarot","Love & Relationship","Finance","Vastu","Career"]',
  'Tarot & Horoscope Expert', 'Pandit Vikram reads tarot and horoscopes with clarity and compassion, with a focus on love, finance and vastu.',
  50, 50, 65, 4.7, 1530, 4100, 1, 'approved', 3),
('Astro Priya', 'Love & Relationship Expert', 'priya@astrovani.test', '9000000104', '$2y$10$DOOCULtp33qAJsJMAzF1keIJLYAb7mnQuzcaUE9aQFk0dl9R8xtLK',
  'uploads/astrologers/sample_astro_priya.jpg', 'female', 'Mumbai', 7, '["Hindi","English","Marathi"]',
  '["Love & Relationship","Marriage","Kundli Matching","Child","Spiritual"]',
  'Love & Relationship Expert', 'Astro Priya specialises in relationships, marriage compatibility and kundli matching.',
  35, 40, 50, 4.8, 1240, 2900, 1, 'approved', 4),
('Guru Dev Sharma', 'Vedic Astrology & Healing', 'gurudev@astrovani.test', '9000000105', '$2y$10$DOOCULtp33qAJsJMAzF1keIJLYAb7mnQuzcaUE9aQFk0dl9R8xtLK',
  'uploads/astrologers/sample_guru_dev.jpg', 'male', 'Haridwar', 15, '["Hindi","English","Sanskrit"]',
  '["Vedic","Health","Spiritual","Remedies","Legal","Property"]',
  'Vedic Astrology & Healing', 'Guru Dev Sharma combines Vedic astrology with spiritual healing, mantra and pooja remedies.',
  60, 60, 75, 4.6, 2010, 6200, 1, 'approved', 5),
('Ananya Joshi', 'Vastu & Numerology Expert', 'ananya@astrovani.test', '9000000106', '$2y$10$DOOCULtp33qAJsJMAzF1keIJLYAb7mnQuzcaUE9aQFk0dl9R8xtLK',
  'uploads/astrologers/sample_ananya_joshi.jpg', 'female', 'Pune', 9, '["Hindi","English","Gujarati"]',
  '["Vastu","Numerology","Property","Career","Finance","Education"]',
  'Vastu & Numerology Expert', 'Ananya Joshi brings positive energy into homes and workplaces through Vastu and numerology.',
  40, 45, 55, 4.5, 960, 1800, 1, 'approved', 6);

-- ---------- wallet ----------
INSERT INTO recharge_plans (amount, bonus, tag, sort_order)
SELECT * FROM (SELECT 200 a, 0 b, 'Popular' t, 1 s UNION ALL SELECT 500, 50, 'Best Value', 2 UNION ALL SELECT 1000, 150, 'Most Popular', 3
  UNION ALL SELECT 2000, 400, NULL, 4 UNION ALL SELECT 5000, 1250, NULL, 5 UNION ALL SELECT 10000, 2500, NULL, 6) x
WHERE NOT EXISTS (SELECT 1 FROM recharge_plans);

INSERT INTO offers (title, subtitle, kind, bonus_percent, flat_bonus, min_amount, badge, valid_till, sort_order)
SELECT * FROM (
  SELECT 'Get 10% Extra Credits' t, 'Recharge ₹500 and get ₹50 bonus credits' s, 'recharge' k, 10 p, 0 f, 500 m, '10% BONUS' b, NULL v, 1 o UNION ALL
  SELECT 'Get 15% Extra Credits', 'Recharge ₹1,000 and get ₹150 bonus credits', 'recharge', 15, 0, 1000, '15% BONUS', NULL, 2 UNION ALL
  SELECT 'Get 20% Extra Credits', 'Recharge ₹2,000 and get ₹400 bonus credits', 'recharge', 20, 0, 2000, '20% BONUS', NULL, 3 UNION ALL
  SELECT 'Navratri Special', 'Get 25% extra credits on every recharge', 'festival', 25, 0, 500, '25% BONUS', '2026-10-31', 4 UNION ALL
  SELECT 'Diwali Mega Offer', 'Flat ₹500 bonus on recharge of ₹2,000', 'festival', 0, 500, 2000, 'LIMITED TIME', '2026-11-15', 5 UNION ALL
  SELECT 'Refer & Earn', 'Invite your friends and both get ₹100 bonus credits', 'referral', 0, 100, 0, NULL, NULL, 6
) x WHERE NOT EXISTS (SELECT 1 FROM offers);

-- ---------- store ----------
INSERT INTO product_categories (name, subtitle, image, color, sort_order)
SELECT * FROM (
  SELECT 'Gemstones' n, 'Natural & Certified Gemstones' s, 'uploads/product_categories/sample_gemstones.jpg' i, '#FDECEF' c, 1 o UNION ALL
  SELECT 'Rudraksha', 'Original & Energized Rudraksha Beads', 'uploads/product_categories/sample_rudraksha.jpg', '#FDF1E6', 2 UNION ALL
  SELECT 'Puja Items', 'Idols, Diyas, Pooja Essentials', 'uploads/product_categories/sample_puja_items.jpg', '#FDF4E3', 3 UNION ALL
  SELECT 'Yantra', 'Energized Yantras for Success', 'uploads/product_categories/sample_yantra.jpg', '#FDF4E3', 4 UNION ALL
  SELECT 'Bracelets', 'Healing Crystal Bracelets', 'uploads/product_categories/sample_bracelets.jpg', '#F1EEFB', 5 UNION ALL
  SELECT 'Spiritual Books', 'Vedic, Hindu & Astrology Books', 'uploads/product_categories/sample_spiritual_books.jpg', '#F1EEFB', 6 UNION ALL
  SELECT 'Vastu Items', 'Vastu Solutions for Positive Energy', 'uploads/product_categories/sample_vastu.jpg', '#FDF4E3', 7 UNION ALL
  SELECT 'Incense & Dhoop', 'Natural Incense for Divine Vibes', 'uploads/product_categories/sample_incense.jpg', '#F1EEFB', 8 UNION ALL
  SELECT 'Home Decor', 'Spiritual & Healing Home Decor', 'uploads/product_categories/sample_home_decor.jpg', '#FDF1E6', 9
) x WHERE NOT EXISTS (SELECT 1 FROM product_categories);

INSERT INTO products (category_id, name, subtitle, image, price, mrp, badges, variant, origin, color, description, rating, rating_count, sold_count, is_bestseller, is_featured, sort_order)
SELECT (SELECT id FROM product_categories WHERE name = x.cat), x.n, x.s, x.i, x.p, x.m, x.b, x.v, x.o, x.c, x.d, x.r, x.rc, x.sold, x.best, x.feat, x.so FROM (
  SELECT 'Gemstones' cat, 'Natural Ruby (Manik)' n, 'Original & Certified Gemstone' s, 'uploads/products/sample_ruby.jpg' i, 5500 p, 7000 m, 'IGI Certified, Natural & Original, Energized' b, 'Ruby (Manik)' v, 'Burmese' o, 'Red' c,
    'Natural Ruby (Manik) for the Sun. Brings confidence, leadership and success. Comes with an IGI lab certificate and is energized by our pandits before dispatch.' d, 4.8 r, 320 rc, 410 sold, 1 best, 1 feat, 1 so UNION ALL
  SELECT 'Gemstones', 'Natural Emerald (Panna)', 'Original & Certified Gemstone', 'uploads/products/sample_emerald.jpg', 6200, 8000, 'IGI Certified, Natural & Original', 'Emerald (Panna)', 'Colombian', 'Green', 'Emerald for Mercury: intellect, communication and business growth.', 4.7, 280, 260, 0, 0, 2 UNION ALL
  SELECT 'Gemstones', 'Yellow Sapphire (Pukhraj)', 'Original & Certified Gemstone', 'uploads/products/sample_yellow_sapphire.jpg', 6800, 9000, 'Lab Certified, Energized', 'Yellow Sapphire (Pukhraj)', 'Sri Lankan', 'Yellow', 'Yellow Sapphire for Jupiter: wisdom, prosperity and marriage happiness.', 4.8, 210, 230, 1, 0, 3 UNION ALL
  SELECT 'Gemstones', 'Blue Sapphire (Neelam)', 'Original & Certified Gemstone', 'uploads/products/sample_blue_sapphire.jpg', 5999, 7500, 'IGI Certified, Natural & Original', 'Blue Sapphire (Neelam)', 'Sri Lankan', 'Blue', 'Blue Sapphire for Saturn. Wear only after expert consultation.', 4.6, 190, 150, 0, 0, 4 UNION ALL
  SELECT 'Gemstones', 'Diamond (Heera)', 'Original & Certified Gemstone', 'uploads/products/sample_diamond.jpg', 12500, 15000, 'IGI Certified', 'Diamond (Heera)', 'African', 'White', 'Diamond for Venus: love, luxury and creativity.', 4.9, 120, 80, 0, 1, 5 UNION ALL
  SELECT 'Gemstones', 'Red Coral (Moonga)', 'Original & Certified Gemstone', 'uploads/products/sample_red_coral.jpg', 4200, 5500, 'Lab Certified, Natural & Original', 'Red Coral (Moonga)', 'Italian', 'Orange', 'Red Coral for Mars: courage, energy and property gains.', 4.7, 260, 210, 0, 0, 6 UNION ALL
  SELECT 'Gemstones', 'Natural Pearl (Moti)', 'Original & Certified Gemstone', 'uploads/products/sample_pearl.jpg', 2999, 3500, 'Lab Certified, Premium Quality', 'Pearl (Moti)', 'Indian', 'White', 'Natural Pearl for the Moon: calm mind and emotional balance.', 4.8, 95, 120, 0, 0, 7 UNION ALL
  SELECT 'Gemstones', 'Cat''s Eye (Lehsunia)', 'Original & Certified Gemstone', 'uploads/products/sample_cats_eye.jpg', 3500, 4500, 'Lab Certified', 'Cat''s Eye (Lehsunia)', 'Sri Lankan', 'Brown', 'Cat''s Eye for Ketu: protection and spiritual insight.', 4.5, 70, 60, 0, 0, 8 UNION ALL
  SELECT 'Gemstones', 'Hessonite (Gomed)', 'Original & Certified Gemstone', 'uploads/products/sample_hessonite.jpg', 2800, 3600, 'Lab Certified, Energized', 'Hessonite (Gomed)', 'Sri Lankan', 'Orange', 'Hessonite for Rahu: clarity and success over obstacles.', 4.6, 85, 75, 0, 0, 9 UNION ALL
  SELECT 'Rudraksha', '5 Mukhi Rudraksha', 'Original & Energized', 'uploads/products/sample_rudraksha_5.jpg', 700, 900, 'Lab Certified, Energized', '5 Mukhi', 'Nepali', 'Brown', 'Five-faced Rudraksha blessed by Lord Kalagni Rudra: peace, health and good fortune.', 4.8, 450, 820, 1, 1, 10 UNION ALL
  SELECT 'Rudraksha', '7 Mukhi Rudraksha', 'Original & Energized', 'uploads/products/sample_rudraksha_7.jpg', 1200, 1600, 'Lab Certified, Energized', '7 Mukhi', 'Nepali', 'Brown', 'Seven-faced Rudraksha of Goddess Lakshmi for wealth.', 4.7, 320, 300, 0, 0, 11 UNION ALL
  SELECT 'Rudraksha', '8 Mukhi Rudraksha', 'Original & Energized', 'uploads/products/sample_rudraksha_8.jpg', 1500, 2000, 'Lab Certified', '8 Mukhi', 'Nepali', 'Brown', 'Eight-faced Rudraksha of Lord Ganesha: removes obstacles.', 4.6, 280, 190, 0, 0, 12 UNION ALL
  SELECT 'Rudraksha', '9 Mukhi Rudraksha', 'Original & Energized', 'uploads/products/sample_rudraksha_9.jpg', 1800, 2500, 'Lab Certified', '9 Mukhi', 'Nepali', 'Brown', 'Nine-faced Rudraksha of Goddess Durga: energy and fearlessness.', 4.8, 210, 160, 0, 0, 13 UNION ALL
  SELECT 'Rudraksha', '11 Mukhi Rudraksha', 'Original & Energized', 'uploads/products/sample_rudraksha_11.jpg', 2500, 3500, 'Lab Certified', '11 Mukhi', 'Nepali', 'Brown', 'Eleven-faced Rudraksha of Lord Hanuman: courage and protection.', 4.7, 190, 110, 0, 0, 14 UNION ALL
  SELECT 'Rudraksha', '14 Mukhi Rudraksha', 'Original & Energized', 'uploads/products/sample_rudraksha_14.jpg', 5500, 7000, 'Lab Certified, Energized', '14 Mukhi', 'Nepali', 'Brown', 'Fourteen-faced Rudraksha (Deva Mani): intuition and decision making.', 4.9, 150, 70, 0, 0, 15 UNION ALL
  SELECT 'Rudraksha', 'Rudraksha Japa Mala (108+1)', 'Original & Energized', 'uploads/products/sample_rudraksha_mala.jpg', 999, 1499, 'Energized', 'Mala', 'Nepali', 'Brown', '108+1 bead Rudraksha mala for japa and meditation.', 4.7, 340, 600, 1, 0, 16 UNION ALL
  SELECT 'Puja Items', 'Brass Akhand Diya', 'Pure Brass Pooja Essential', 'uploads/product_categories/sample_puja_items.jpg', 899, 1199, 'Handcrafted', 'Diya', 'Indian', 'Gold', 'Handcrafted pure brass diya for daily aarti.', 4.6, 140, 300, 0, 0, 17 UNION ALL
  SELECT 'Yantra', 'Shree Yantra (Gold Plated)', 'Energized Yantra', 'uploads/product_categories/sample_yantra.jpg', 1499, 1999, 'Energized, Positive Energy', 'Shree Yantra', 'Indian', 'Gold', 'Energized Shree Yantra for wealth and prosperity.', 4.8, 220, 240, 1, 1, 18 UNION ALL
  SELECT 'Bracelets', '7 Chakra Healing Bracelet', 'Natural Crystal Bracelet', 'uploads/product_categories/sample_bracelets.jpg', 799, 1099, 'Natural & Original, Energized', 'Chakra', 'Indian', 'Multi', 'Seven chakra stones to balance energy and mood.', 4.6, 260, 520, 1, 0, 19 UNION ALL
  SELECT 'Spiritual Books', 'Brihat Parashara Hora Shastra', 'Vedic Astrology Classic', 'uploads/product_categories/sample_spiritual_books.jpg', 650, 850, NULL, 'Book', 'Indian', NULL, 'The classic text of Vedic astrology with Hindi & English commentary.', 4.9, 90, 140, 0, 0, 20 UNION ALL
  SELECT 'Vastu Items', 'Vastu Pyramid', 'Energy & Prosperity', 'uploads/product_categories/sample_vastu.jpg', 1200, 1500, 'Original & Certified, Positive Energy', 'Pyramid', 'Indian', 'Gold', 'Vastu pyramid to correct energy imbalances in home and office.', 4.6, 76, 180, 1, 0, 21 UNION ALL
  SELECT 'Incense & Dhoop', 'Sandalwood Dhoop Sticks', 'Natural Incense', 'uploads/product_categories/sample_incense.jpg', 249, 349, 'Natural', 'Dhoop', 'Indian', NULL, 'Hand-rolled sandalwood dhoop for a divine fragrance.', 4.5, 410, 900, 0, 0, 22 UNION ALL
  SELECT 'Home Decor', 'Tree of Life (Amethyst)', 'Spiritual & Healing Decor', 'uploads/product_categories/sample_home_decor.jpg', 1499, 1999, 'Healing Energy', 'Tree', 'Indian', 'Purple', 'Amethyst tree of life for peace and positivity at home.', 4.5, 68, 90, 0, 0, 23
) x WHERE NOT EXISTS (SELECT 1 FROM products);

INSERT INTO coupons (code, title, description, kind, value, max_discount, min_order, first_order_only, badge, valid_till, sort_order)
SELECT * FROM (
  SELECT 'ASTRO10' c, 'Get 10% OFF' t, 'on orders above ₹1,499' d, 'percent' k, 10 v, 1000 mx, 1499 mn, 0 f, 'Recommended' b, '2026-12-31' vt, 1 o UNION ALL
  SELECT 'ASTRO20', 'Get 20% OFF', 'on orders above ₹2,999', 'percent', 20, 2000, 2999, 0, NULL, '2026-12-31', 2 UNION ALL
  SELECT 'WELCOME50', 'Get ₹50 OFF', 'on your first order', 'flat', 50, NULL, 0, 1, NULL, '2026-12-31', 3 UNION ALL
  SELECT 'FREESHIP', 'Free Shipping', 'on orders above ₹3,300', 'free_shipping', 0, NULL, 3300, 0, NULL, '2026-12-31', 4 UNION ALL
  SELECT 'FESTIVE25', 'Get 25% OFF', 'on Gemstones, Rudraksha & Vastu items', 'percent', 25, 2500, 999, 0, 'Best Offer', '2026-10-31', 5
) x WHERE NOT EXISTS (SELECT 1 FROM coupons);

-- ---------- policy pages (editable in Admin > App Settings) ----------
INSERT IGNORE INTO settings (setting_key, setting_value) VALUES
('page_terms', 'By using Astrovani you agree to use the platform for guidance only. Astrological advice is not a substitute for medical, legal or financial advice. Consultations are charged per minute from your wallet balance. You must be 18 years or older to use paid services.'),
('page_privacy', 'We collect your name, mobile number and birth details only to provide horoscope, kundli and consultation services. Your chats and calls are private between you and your astrologer. We never sell your personal data.'),
('page_refund', 'Wallet recharges are non-refundable but never expire. If a consultation fails because of a technical issue, the charged amount is refunded to your wallet within 24 hours. Store orders can be cancelled before shipping for a full refund to the original payment method within 3-5 business days.'),
('page_about', 'Astrovani connects you with verified astrologers for guidance on love, career, health, finance, marriage and more, along with daily horoscope, free kundli and an authentic spiritual store.'),
('page_faq', 'How are consultations charged?\nPer minute, from your wallet. You only pay for the connected time.\n\nIs my chat private?\nYes. Only you and your astrologer can see it.\n\nHow do I get a refund?\nOpen Wallet > Refund Status, or contact support from Help & Support.');
