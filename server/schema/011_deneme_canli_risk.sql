-- Deneme idmanı başvuruları. Başvuru hesap açmaz; kulüp kabul edip kadroya alınca sporcu kaydı oluşur.
CREATE TABLE IF NOT EXISTS trial_requests (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NULL,
  child_name VARCHAR(150) NOT NULL,
  birth_year INT NOT NULL,
  parent_name VARCHAR(150) NOT NULL,
  phone VARCHAR(25) NOT NULL,
  trial_date DATE NULL,
  start_time CHAR(5) NULL,
  note VARCHAR(300) NOT NULL DEFAULT '',
  status VARCHAR(10) NOT NULL DEFAULT 'new' CHECK (status IN ('new','planned','came','missed','joined','closed')),
  athlete_id {REF} NULL,
  created_at DATETIME NOT NULL,
  updated_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
CREATE INDEX ix_trials_status ON trial_requests(club_id, status);
ALTER TABLE clubs ADD COLUMN trial_open SMALLINT NOT NULL DEFAULT 0;
ALTER TABLE clubs ADD COLUMN trial_note VARCHAR(300) NOT NULL DEFAULT '';
-- Kulüp listesinde görünen il.
ALTER TABLE clubs ADD COLUMN city VARCHAR(30) NOT NULL DEFAULT '';
-- Canlı maç: süre, live_seconds ile live_since'ten bu yana geçen sürenin toplamıdır. Arada live_since boştur.
ALTER TABLE club_matches ADD COLUMN live_status SMALLINT NOT NULL DEFAULT 0;
ALTER TABLE club_matches ADD COLUMN live_our INT NOT NULL DEFAULT 0;
ALTER TABLE club_matches ADD COLUMN live_their INT NOT NULL DEFAULT 0;
ALTER TABLE club_matches ADD COLUMN live_seconds INT NOT NULL DEFAULT 0;
ALTER TABLE club_matches ADD COLUMN live_since DATETIME NULL;
CREATE TABLE IF NOT EXISTS match_events (
  id {PK},
  club_id {REF} NOT NULL,
  match_id {REF} NOT NULL,
  kind VARCHAR(10) NOT NULL CHECK (kind IN ('start','score','break','resume','note')),
  side VARCHAR(4) NOT NULL DEFAULT '',
  points INT NOT NULL DEFAULT 0,
  minute INT NOT NULL DEFAULT 0,
  our INT NOT NULL DEFAULT 0,
  their INT NOT NULL DEFAULT 0,
  note VARCHAR(160) NOT NULL DEFAULT '',
  created_at DATETIME NOT NULL,
  FOREIGN KEY (club_id, match_id) REFERENCES club_matches(club_id, id)
) {ENGINE};
-- Ayrılabilecek sporcunun velisiyle görüşüldüğü gün; görüşülen çocuk iki hafta listeden düşer.
CREATE TABLE IF NOT EXISTS retention_contacts (
  club_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  contacted_by {REF} NOT NULL,
  contacted_at DATETIME NOT NULL,
  note VARCHAR(300) NOT NULL DEFAULT '',
  PRIMARY KEY (club_id, athlete_id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id),
  FOREIGN KEY (club_id, contacted_by) REFERENCES users(club_id, id)
) {ENGINE};
