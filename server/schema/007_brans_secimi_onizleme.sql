-- 0 ise yönetici uygulamayı açınca branş seçme ekranı gelir.
ALTER TABLE clubs ADD COLUMN sport_confirmed INT NOT NULL DEFAULT 0;
-- Yöneticinin "veli gözüyle gör" oturumu: bakan yöneticinin kimliği. Doluysa oturum yalnız okur.
ALTER TABLE auth_tokens ADD COLUMN viewed_by {REF} NULL;
