-- Aşama 2: maç programı (takım branşlarında maç, bireysel branşlarda yarış ya da müsabaka), maç kadrosu, haberler.
CREATE TABLE IF NOT EXISTS club_matches (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NOT NULL,
  title VARCHAR(120) NOT NULL DEFAULT '',
  opponent VARCHAR(120) NOT NULL DEFAULT '',
  is_home INT NOT NULL DEFAULT 1,
  place VARCHAR(150) NOT NULL DEFAULT '',
  match_date DATE NOT NULL,
  start_time CHAR(5) NOT NULL,
  note VARCHAR(500) NOT NULL DEFAULT '',
  status VARCHAR(10) NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','played','cancelled')),
  our_score INT NULL,
  their_score INT NULL,
  score_detail VARCHAR(120) NOT NULL DEFAULT '',
  result_note VARCHAR(500) NOT NULL DEFAULT '',
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id),
  FOREIGN KEY (club_id, created_by) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX club_matches_date ON club_matches(club_id, match_date);

CREATE TABLE IF NOT EXISTS match_squad (
  club_id {REF} NOT NULL,
  match_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  PRIMARY KEY (match_id, athlete_id),
  FOREIGN KEY (club_id, match_id) REFERENCES club_matches(club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS news (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NULL,
  title VARCHAR(150) NOT NULL,
  body TEXT NOT NULL,
  photo_path VARCHAR(255) NULL,
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  updated_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id),
  FOREIGN KEY (club_id, created_by) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX news_date ON news(club_id, created_at);
