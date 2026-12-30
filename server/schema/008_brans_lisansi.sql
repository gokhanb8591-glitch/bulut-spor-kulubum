-- Kulübün lisansındaki branşlar ve o branşta giriş yapabilecek veli, sporcu ve hoca sayısı (boşsa sınırsız). Burada olmayan branşa kulüpte kimse ulaşamaz.
CREATE TABLE IF NOT EXISTS club_sports (
  club_id {REF} NOT NULL,
  sport VARCHAR(30) NOT NULL,
  limit_parent INT NULL,
  limit_athlete INT NULL,
  limit_coach INT NULL,
  PRIMARY KEY (club_id, sport),
  FOREIGN KEY (club_id) REFERENCES clubs(id)
) {ENGINE};
-- Var olan kulübün yetkisi, şu an kullandığı branştır.
INSERT INTO club_sports(club_id,sport) SELECT id,CASE WHEN sport='' THEN 'individual' ELSE sport END FROM clubs c WHERE NOT EXISTS (SELECT 1 FROM club_sports s WHERE s.club_id=c.id);
-- Örnek kulüpte birden çok branş gösterilir.
INSERT INTO club_sports(club_id,sport) SELECT id,'football' FROM clubs c WHERE code='ornek' AND NOT EXISTS (SELECT 1 FROM club_sports s WHERE s.club_id=c.id AND s.sport='football');
INSERT INTO club_sports(club_id,sport) SELECT id,'basketball' FROM clubs c WHERE code='ornek' AND NOT EXISTS (SELECT 1 FROM club_sports s WHERE s.club_id=c.id AND s.sport='basketball');
INSERT INTO club_sports(club_id,sport) SELECT id,'swimming' FROM clubs c WHERE code='ornek' AND NOT EXISTS (SELECT 1 FROM club_sports s WHERE s.club_id=c.id AND s.sport='swimming');
ALTER TABLE clubs ADD COLUMN license_active INT NOT NULL DEFAULT 1;
ALTER TABLE clubs ADD COLUMN license_until DATETIME NULL;
ALTER TABLE clubs ADD COLUMN license_asked_at DATETIME NULL;
ALTER TABLE clubs ADD COLUMN license_next_sync DATETIME NULL;
-- Her grup bir branşa aittir; sporcu, idman, maç ve hoca yetkisi gruptan gelir.
ALTER TABLE club_groups ADD COLUMN sport VARCHAR(30) NOT NULL DEFAULT '';
UPDATE club_groups SET sport=COALESCE((SELECT CASE WHEN c.sport='' THEN 'individual' ELSE c.sport END FROM clubs c WHERE c.id=club_groups.club_id),'individual') WHERE sport='';
-- Birden çok branşı olan kulüpte bu oturumda bakılan branş.
ALTER TABLE auth_tokens ADD COLUMN sport VARCHAR(30) NULL;
-- Sporcunun kendi hesabı.
ALTER TABLE athletes ADD COLUMN user_id {REF} NULL;
CREATE INDEX ix_athletes_user ON athletes(club_id,user_id);
-- Tek kullanımlık giriş kodları; yalnız özet saklanır.
CREATE TABLE IF NOT EXISTS login_codes (
  code_hash CHAR(64) NOT NULL PRIMARY KEY,
  club_id {REF} NOT NULL,
  user_id {REF} NOT NULL,
  expires_at DATETIME NOT NULL,
  created_at DATETIME NOT NULL,
  FOREIGN KEY (club_id, user_id) REFERENCES users(club_id, id)
) {ENGINE};
