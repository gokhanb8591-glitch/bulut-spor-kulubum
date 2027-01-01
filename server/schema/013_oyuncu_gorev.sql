-- Oyuncu kartı: hocanın ay ay verdiği puanlar (40-99) ve veliye gidecek notu. scores: {"Hız":70,...}
CREATE TABLE IF NOT EXISTS player_scores (
  club_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  period CHAR(7) NOT NULL,
  scores VARCHAR(500) NOT NULL DEFAULT '{}',
  note VARCHAR(500) NOT NULL DEFAULT '',
  created_by {REF} NOT NULL,
  updated_at DATETIME NOT NULL,
  PRIMARY KEY (club_id, athlete_id, period),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
-- Son haber verilen gelişim mektubu ayı.
ALTER TABLE clubs ADD COLUMN letter_period CHAR(7) NULL;
-- Evde görev ve çocuğun videosu. Video iki hafta sonra silinir, kazanılan puan kalır.
CREATE TABLE IF NOT EXISTS home_tasks (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NOT NULL,
  title VARCHAR(120) NOT NULL,
  detail VARCHAR(600) NOT NULL DEFAULT '',
  link VARCHAR(300) NOT NULL DEFAULT '',
  points INT NOT NULL DEFAULT 20,
  due_date DATE NOT NULL,
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  deleted_at DATETIME NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id)
) {ENGINE};
CREATE TABLE IF NOT EXISTS task_videos (
  id {PK},
  club_id {REF} NOT NULL,
  task_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  file_path VARCHAR(120) NULL,
  size_bytes INT NOT NULL DEFAULT 0,
  status VARCHAR(10) NOT NULL DEFAULT 'loading' CHECK (status IN ('loading','sent','ok','redo')),
  reply VARCHAR(300) NOT NULL DEFAULT '',
  points INT NOT NULL DEFAULT 0,
  sent_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  reviewed_at DATETIME NULL,
  UNIQUE (club_id, task_id, athlete_id),
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, task_id) REFERENCES home_tasks(club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
-- Videoyu telefonun oynatıcısında açan kısa süreli bağlantı.
CREATE TABLE IF NOT EXISTS media_links (
  token_hash CHAR(64) NOT NULL PRIMARY KEY,
  club_id {REF} NOT NULL,
  video_id {REF} NOT NULL,
  expires_at DATETIME NOT NULL
) {ENGINE};
