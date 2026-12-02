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
