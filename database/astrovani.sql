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

-- Home → Live Astrologers: short videos added by the admin (Content → Live Videos).
CREATE TABLE IF NOT EXISTS astro_videos (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title         VARCHAR(150) NOT NULL,
  astrologer_id INT UNSIGNED NULL,
  photo         VARCHAR(500) NULL,
  youtube_url   VARCHAR(500) NOT NULL,
  is_active     TINYINT(1) NOT NULL DEFAULT 1,
  sort_order    INT NOT NULL DEFAULT 0,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_active (is_active, sort_order)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
