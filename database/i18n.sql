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
