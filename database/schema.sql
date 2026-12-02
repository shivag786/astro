-- =========================================================
--  DharmSetu Admin - Base Schema (admins + settings) (MySQL 5.7+ / MariaDB 10.3+)
--  Import this file into an EMPTY database (phpMyAdmin > Import).
--  Default admin login:  admin@example.com  /  admin123
--  >>> Change the password right after first login (Admin > Settings > Account) <<<
-- =========================================================

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS settings;
DROP TABLE IF EXISTS admin_tokens;
DROP TABLE IF EXISTS admins;

SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE admins (
  id            INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name          VARCHAR(100) NOT NULL,
  email         VARCHAR(150) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  created_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE admin_tokens (
  id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  admin_id   INT UNSIGNED NOT NULL,
  token_hash CHAR(64) NOT NULL UNIQUE,
  expires_at DATETIME NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_tokens_admin FOREIGN KEY (admin_id) REFERENCES admins(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE settings (
  setting_key   VARCHAR(64) PRIMARY KEY,
  setting_value TEXT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Default admin (password: admin123)
INSERT INTO admins (name, email, password_hash) VALUES
('Administrator', 'admin@example.com', '$2y$10$QY7o/0mbofb8Hvto./yPP.DpwSE52OI6.zxjHs7gtkqpRCjaKwFhO');

-- Default site settings (all editable from Admin > Settings)
INSERT INTO settings (setting_key, setting_value) VALUES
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
