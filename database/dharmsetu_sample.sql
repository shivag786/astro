-- =========================================================
--  OPTIONAL DharmSetu demo content (import after dharmsetu.sql)
--  Demo pandit login for the Pandit app:  pandit@dharmsetu.test / pandit123
--  Audio files are placeholders (SoundHelix) – replace with real mantras/bhajans in Admin.
--  Everything can be edited or deleted from the admin panel.
-- =========================================================
SET NAMES utf8mb4;

INSERT INTO temples (name, deity, city, state, address, description, image, open_time, close_time, rating, rating_count, is_featured, sort_order) VALUES
('Kashi Vishwanath Temple', 'Lord Shiva', 'Varanasi', 'Uttar Pradesh', 'Lahori Tola, Domari, Varanasi',
 'One of the twelve Jyotirlingas, Kashi Vishwanath is among the most sacred Shiva temples. Daily Mangala Aarti, Rudrabhishek and Sandhya Aarti are performed here.',
 'https://images.unsplash.com/photo-1561361058-c24cecae35ca?auto=format&fit=crop&w=1200&q=80', '03:00 AM', '11:00 PM', 4.8, 12400, 1, 1),
('Sankat Mochan Hanuman Mandir', 'Lord Hanuman', 'Varanasi', 'Uttar Pradesh', 'Saket Nagar, Varanasi',
 'Founded by Goswami Tulsidas, Sankat Mochan is believed to remove all troubles of devotees. Tuesdays and Saturdays are especially auspicious.',
 'https://images.unsplash.com/photo-1571536802807-30451e3955d8?auto=format&fit=crop&w=1200&q=80', '05:00 AM', '10:00 PM', 4.7, 8200, 1, 2),
('Shri Harmandir Sahib', 'Waheguru', 'Amritsar', 'Punjab', 'Golden Temple Road, Amritsar',
 'The holiest Gurdwara, open to all. Langar is served to thousands of devotees every day.',
 'https://images.unsplash.com/photo-1514222134-b57cbb8ce073?auto=format&fit=crop&w=1200&q=80', '02:30 AM', '10:00 PM', 4.9, 21000, 1, 3),
('Meenakshi Amman Temple', 'Goddess Meenakshi', 'Madurai', 'Tamil Nadu', 'Madurai Main, Madurai',
 'Famous for its towering gopurams, the temple is dedicated to Goddess Meenakshi and Lord Sundareswarar.',
 'https://images.unsplash.com/photo-1582510003544-4d00b7f74220?auto=format&fit=crop&w=1200&q=80', '05:00 AM', '10:00 PM', 4.8, 9800, 0, 4);

SET @kashi = (SELECT id FROM temples WHERE name = 'Kashi Vishwanath Temple' ORDER BY id DESC LIMIT 1);
SET @hanuman = (SELECT id FROM temples WHERE name = 'Sankat Mochan Hanuman Mandir' ORDER BY id DESC LIMIT 1);

INSERT INTO temple_schedule (temple_id, name, time_label, sort_order) VALUES
(@kashi, 'Mangala Aarti', '3:00 AM', 1), (@kashi, 'Rudrabhishek', '10:30 AM', 2), (@kashi, 'Sandhya Aarti', '7:00 PM', 3), (@kashi, 'Shayan Aarti', '10:30 PM', 4),
(@hanuman, 'Pratah Aarti', '5:00 AM', 1), (@hanuman, 'Bhog Aarti', '12:00 PM', 2), (@hanuman, 'Sandhya Aarti', '7:30 PM', 3);

-- Demo pandit (login from the Pandit app)
INSERT INTO astrologers (name, designation, temple_id, email, phone, password_hash, gender, experience_years, languages, skills, short_bio, bio, is_visible, sort_order)
VALUES ('Pandit Ramesh Shastri', 'Vedic Pandit', @kashi, 'pandit@dharmsetu.test', '9000000011',
 '$2y$10$u.Qn.8h3NUR/48DAwtjfrOZeLZmnhhQtvpTtfKcqLygGgVzZW5LUC', 'Male', 20, '["Hindi","English"]', '["Vedic","Kundli Matching","Prashna"]',
 'Pooja • Astrology • Vedic Mantra', '|| हर हर महादेव || पिछले 20 वर्षों से काशी में वैदिक मंत्र, पूजा और ज्योतिष पर कार्य कर रहा हूँ।', 1, 1);
SET @pandit = LAST_INSERT_ID();

INSERT INTO poojas (name, category, temple_id, astrologer_id, description, image, price, duration_minutes, sort_order) VALUES
('Rudrabhishek', 'special', @kashi, @pandit, 'Abhishek of Shivling with milk, honey and Ganga jal with Vedic Rudri path. Brings peace, health and removes obstacles.', 'https://images.unsplash.com/photo-1561361058-c24cecae35ca?auto=format&fit=crop&w=800&q=80', 501, 45, 1),
('Satyanarayan Katha', 'daily', @kashi, @pandit, 'Katha and pooja of Lord Satyanarayan for prosperity and family well-being.', NULL, 1100, 60, 2),
('Mahamrityunjay Jaap', 'special', @kashi, @pandit, '1.25 lakh jaap of Mahamrityunjay mantra for health and long life.', NULL, 751, 60, 3),
('Navgrah Shanti', 'special', @kashi, @pandit, 'Pooja to calm the nine planets and reduce malefic effects in the kundli.', NULL, 1500, 120, 4),
('Hanuman Chalisa Path (11 times)', 'daily', @hanuman, NULL, 'Path of Hanuman Chalisa 11 times with sindoor and chola offering.', 'https://images.unsplash.com/photo-1571536802807-30451e3955d8?auto=format&fit=crop&w=800&q=80', 251, 30, 5),
('Maha Shivratri Special Abhishek', 'festival', @kashi, @pandit, 'Four prahar abhishek on Maha Shivratri with your name and gotra in sankalp.', NULL, 2100, 240, 6);

INSERT INTO media_tracks (title, category, deity, artist, audio, duration, plays, sort_order) VALUES
('Gayatri Mantra', 'mantra', 'Maa Gayatri', 'DharmSetu', 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3', '5:24', 320000, 1),
('Om Namah Shivaya', 'mantra', 'Lord Shiva', 'DharmSetu', 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-2.mp3', '6:12', 210000, 2),
('Hanuman Chalisa', 'chalisa', 'Lord Hanuman', 'DharmSetu', 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-3.mp3', '12:45', 540000, 3),
('Durga Aarti', 'aarti', 'Maa Durga', 'DharmSetu', 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-4.mp3', '4:32', 180000, 4),
('Krishna Bhajan', 'bhajan', 'Lord Krishna', 'DharmSetu', 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-5.mp3', '7:18', 320000, 5),
('Om Jai Jagdish Hare', 'aarti', 'Lord Vishnu', 'DharmSetu', 'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-6.mp3', '5:50', 150000, 6);

INSERT IGNORE INTO horoscopes (sign, for_date, prediction, lucky_color, lucky_number) VALUES
('aries', CURDATE(), 'Today is a good day for new beginnings. You may get support from your seniors. Avoid overthinking and stay positive.', 'Red', '9'),
('taurus', CURDATE(), 'Financial matters look stable. Spend quality time with family and avoid unnecessary arguments.', 'White', '6'),
('gemini', CURDATE(), 'Communication is your strength today. A pending task will get completed with a little effort.', 'Green', '5'),
('cancer', CURDATE(), 'Take care of your health and diet. Emotional clarity will help you take a right decision.', 'Silver', '2'),
('leo', CURDATE(), 'Your leadership will be appreciated. A good time to start something creative.', 'Gold', '1'),
('virgo', CURDATE(), 'Focus on details at work. Small savings today will help in the future.', 'Navy Blue', '7'),
('libra', CURDATE(), 'Relationships improve. A short journey or meeting with an old friend is possible.', 'Pink', '6'),
('scorpio', CURDATE(), 'Hard work will bring results. Avoid sharing secrets with everyone.', 'Maroon', '8'),
('sagittarius', CURDATE(), 'A spiritual or religious activity will bring peace of mind. Good news from the family side.', 'Yellow', '3'),
('capricorn', CURDATE(), 'Career growth is indicated. Be patient with colleagues and plan your finances.', 'Brown', '10'),
('aquarius', CURDATE(), 'New ideas will come to your mind. Meditation will keep you calm and focused.', 'Sky Blue', '4'),
('pisces', CURDATE(), 'Intuition is strong today. Help someone in need and you will feel blessed.', 'Sea Green', '7');

INSERT INTO communities (name, description, image, temple_id, astrologer_id, sort_order) VALUES
('Kashi Vishwanath Mandir', 'Daily darshan updates, aarti timings and festival news from Kashi.', 'https://images.unsplash.com/photo-1561361058-c24cecae35ca?auto=format&fit=crop&w=600&q=80', @kashi, NULL, 1),
('Pandit Ramesh Shastri', 'Satsang, Vedic mantra and daily guidance from Pandit Ramesh Shastri ji.', NULL, NULL, @pandit, 2),
('Astrology & Life Guidance', 'Ask questions, learn about grahas, rashis and remedies.', NULL, NULL, @pandit, 3),
('Spiritual Bhajan & Kirtan', 'Share and listen to bhajans and kirtans with fellow devotees.', 'https://images.unsplash.com/photo-1571536802807-30451e3955d8?auto=format&fit=crop&w=600&q=80', NULL, NULL, 4);

INSERT INTO community_posts (community_id, author_type, astrologer_id, body)
SELECT id, 'astrologer', @pandit, 'हर हर महादेव 🙏 आज शाम 7 बजे लाइव सत्संग में जुड़ें। Join today''s live satsang at 7 PM.' FROM communities WHERE astrologer_id = @pandit ORDER BY id LIMIT 1;

INSERT INTO banners (title, subtitle, image, button_text, link_type, link_id, sort_order) VALUES
('Kashi Vishwanath Temple', 'Live Darshan • Daily Pooja • Donation', 'https://images.unsplash.com/photo-1561361058-c24cecae35ca?auto=format&fit=crop&w=1200&q=80', 'View Now', 'temple', @kashi, 1),
('Book E-Pooja from Home', 'Rudrabhishek, Satyanarayan Katha & more', 'https://images.unsplash.com/photo-1604079628040-94301bb21b91?auto=format&fit=crop&w=1200&q=80', 'Book Now', 'pooja', NULL, 2);
