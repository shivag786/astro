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
