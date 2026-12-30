-- Her çocuğa ait kalıcı kodlar: 1. veli, 2. veli, sporcu. Kod ilk kullanan hesaba bağlanır; sonra yalnız o hesabı geri almaya yarar.
-- Kod açık yazılır, çünkü yönetici listeden yeniden bakıp verir. Kullanılmış kod tek başına hesabı açmaz, e-posta doğrulaması da gerekir.
CREATE TABLE IF NOT EXISTS member_codes (
  id {PK},
  club_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  kind VARCHAR(10) NOT NULL CHECK (kind IN ('parent1','parent2','athlete')),
  code CHAR(8) NOT NULL UNIQUE,
  user_id {REF} NULL,
  used_at DATETIME NULL,
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, athlete_id, kind),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id),
  FOREIGN KEY (club_id, user_id) REFERENCES users(club_id, id)
) {ENGINE};
-- E-postaya gönderilen altı haneli doğrulamalar; kayıt bilgisi doğrulanana kadar burada bekler.
CREATE TABLE IF NOT EXISTS email_checks (
  token_hash CHAR(64) NOT NULL PRIMARY KEY,
  club_id {REF} NOT NULL,
  code_id {REF} NOT NULL,
  purpose VARCHAR(10) NOT NULL CHECK (purpose IN ('register','recover')),
  pin_hash VARCHAR(255) NOT NULL,
  data_json TEXT NOT NULL,
  tries INT NOT NULL DEFAULT 0,
  expires_at DATETIME NOT NULL,
  created_at DATETIME NOT NULL,
  FOREIGN KEY (club_id) REFERENCES clubs(id)
) {ENGINE};
CREATE INDEX email_checks_code ON email_checks(club_id, code_id);
-- Kullanıcı adı bütün sunucuda tektir; kulüp kodu yazmadan giriş yapılır.
ALTER TABLE users ADD COLUMN username VARCHAR(40) NULL;
ALTER TABLE users ADD COLUMN email VARCHAR(190) NULL;
ALTER TABLE users ADD COLUMN email_verified_at DATETIME NULL;
CREATE UNIQUE INDEX ux_users_username ON users(username);
-- Çocuğun ikinci velisi.
ALTER TABLE athletes ADD COLUMN parent2_user_id {REF} NULL;
CREATE INDEX ix_athletes_parent2 ON athletes(club_id,parent2_user_id);
