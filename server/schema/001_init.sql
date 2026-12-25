-- Bulut Spor Kulübüm · temel şema (aşama 1: kurulum, üyeler, yoklama)
-- {PK} {REF} {ENGINE} belirteçleri bin/migrate.php tarafından MySQL ya da SQLite'a çevrilir.
-- Kural: kulübe ait her tabloda club_id vardır ve bağlantılar (club_id, id) çiftiyle kurulur;
-- böylece bir kulübün kaydı başka kulübün kaydına veritabanı düzeyinde de bağlanamaz.

CREATE TABLE IF NOT EXISTS clubs (
  id {PK},
  code VARCHAR(40) NOT NULL UNIQUE,
  name VARCHAR(150) NOT NULL,
  sport VARCHAR(80) NOT NULL DEFAULT '',
  logo_path VARCHAR(255) NULL,
  color_primary VARCHAR(9) NOT NULL DEFAULT '#167BB2',
  color_secondary VARCHAR(9) NOT NULL DEFAULT '#121F3C',
  currency VARCHAR(3) NOT NULL DEFAULT 'TRY',
  dues_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
  dues_day INT NOT NULL DEFAULT 1,
  passive_after_days INT NOT NULL DEFAULT 0,
  is_active INT NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL
) {ENGINE};

CREATE TABLE IF NOT EXISTS users (
  id {PK},
  club_id {REF} NOT NULL,
  role VARCHAR(10) NOT NULL CHECK (role IN ('admin','coach','parent','athlete')),
  full_name VARCHAR(150) NOT NULL,
  phone VARCHAR(20) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  is_active INT NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  UNIQUE (club_id, phone),
  FOREIGN KEY (club_id) REFERENCES clubs(id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS auth_tokens (
  token_hash CHAR(64) NOT NULL PRIMARY KEY,
  club_id {REF} NOT NULL,
  user_id {REF} NOT NULL,
  expires_at DATETIME NOT NULL,
  created_at DATETIME NOT NULL,
  FOREIGN KEY (club_id, user_id) REFERENCES users(club_id, id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS login_attempts (
  id {PK},
  login_key VARCHAR(80) NOT NULL,
  created_at DATETIME NOT NULL
) {ENGINE};
CREATE INDEX login_attempts_key ON login_attempts(login_key, created_at);

CREATE TABLE IF NOT EXISTS club_groups (
  id {PK},
  club_id {REF} NOT NULL,
  name VARCHAR(100) NOT NULL,
  birth_year_from INT NULL,
  birth_year_to INT NULL,
  is_active INT NOT NULL DEFAULT 1,
  UNIQUE (club_id, id),
  UNIQUE (club_id, name),
  FOREIGN KEY (club_id) REFERENCES clubs(id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS venues (
  id {PK},
  club_id {REF} NOT NULL,
  name VARCHAR(150) NOT NULL,
  is_active INT NOT NULL DEFAULT 1,
  UNIQUE (club_id, id),
  UNIQUE (club_id, name),
  FOREIGN KEY (club_id) REFERENCES clubs(id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS schedules (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NOT NULL,
  venue_id {REF} NULL,
  weekday INT NOT NULL CHECK (weekday BETWEEN 1 AND 7),
  start_time CHAR(5) NOT NULL,
  duration_minutes INT NOT NULL DEFAULT 60,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id),
  FOREIGN KEY (club_id, venue_id) REFERENCES venues(club_id, id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS coach_groups (
  club_id {REF} NOT NULL,
  user_id {REF} NOT NULL,
  group_id {REF} NOT NULL,
  PRIMARY KEY (user_id, group_id),
  FOREIGN KEY (club_id, user_id) REFERENCES users(club_id, id),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS athletes (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NOT NULL,
  full_name VARCHAR(150) NOT NULL,
  birth_date DATE NOT NULL,
  guardian_name VARCHAR(150) NOT NULL DEFAULT '',
  guardian_phone VARCHAR(20) NOT NULL DEFAULT '',
  parent_user_id {REF} NULL,
  photo_path VARCHAR(255) NULL,
  is_active INT NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id),
  FOREIGN KEY (club_id, parent_user_id) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX athletes_group ON athletes(club_id, group_id);

CREATE TABLE IF NOT EXISTS trainings (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NOT NULL,
  venue_id {REF} NULL,
  training_date DATE NOT NULL,
  start_time CHAR(5) NOT NULL,
  duration_minutes INT NOT NULL DEFAULT 60,
  status VARCHAR(10) NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled','completed','approved','cancelled')),
  revision INT NOT NULL DEFAULT 1,
  created_by {REF} NOT NULL,
  completed_by {REF} NULL,
  completed_at DATETIME NULL,
  approved_by {REF} NULL,
  approved_at DATETIME NULL,
  UNIQUE (club_id, id),
  UNIQUE (club_id, group_id, training_date, start_time),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id),
  FOREIGN KEY (club_id, venue_id) REFERENCES venues(club_id, id),
  FOREIGN KEY (club_id, created_by) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX trainings_date ON trainings(club_id, training_date);

CREATE TABLE IF NOT EXISTS attendance (
  club_id {REF} NOT NULL,
  training_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  status VARCHAR(10) NOT NULL CHECK (status IN ('present','absent','excused','late')),
  note VARCHAR(255) NOT NULL DEFAULT '',
  marked_by {REF} NOT NULL,
  updated_at DATETIME NOT NULL,
  PRIMARY KEY (training_id, athlete_id),
  FOREIGN KEY (club_id, training_id) REFERENCES trainings(club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id),
  FOREIGN KEY (club_id, marked_by) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX attendance_athlete ON attendance(club_id, athlete_id);

CREATE TABLE IF NOT EXISTS attendance_corrections (
  id {PK},
  club_id {REF} NOT NULL,
  training_id {REF} NOT NULL,
  requested_by {REF} NOT NULL,
  items_json TEXT NOT NULL,
  reason VARCHAR(500) NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected')),
  decided_by {REF} NULL,
  decided_at DATETIME NULL,
  created_at DATETIME NOT NULL,
  FOREIGN KEY (club_id, training_id) REFERENCES trainings(club_id, id),
  FOREIGN KEY (club_id, requested_by) REFERENCES users(club_id, id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS audit_log (
  id {PK},
  club_id {REF} NOT NULL,
  user_id {REF} NULL,
  action VARCHAR(60) NOT NULL,
  entity VARCHAR(40) NOT NULL,
  entity_id {REF} NULL,
  detail_json TEXT NULL,
  created_at DATETIME NOT NULL,
  FOREIGN KEY (club_id) REFERENCES clubs(id)
) {ENGINE};
CREATE INDEX audit_club ON audit_log(club_id, created_at);

CREATE TABLE IF NOT EXISTS schema_migrations (name VARCHAR(100) NOT NULL PRIMARY KEY, applied_at DATETIME NOT NULL) {ENGINE};
