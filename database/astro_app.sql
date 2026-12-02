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
