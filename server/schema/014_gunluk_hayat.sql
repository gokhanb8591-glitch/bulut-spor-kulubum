-- "İdmana ulaştı" ve "teslim alındı". Yalnız idman günü, idman saatlerinde yazılır.
ALTER TABLE clubs ADD COLUMN arrival_notice SMALLINT NOT NULL DEFAULT 1;
CREATE TABLE IF NOT EXISTS arrivals (
  club_id {REF} NOT NULL,
  training_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  arrived_at DATETIME NOT NULL,
  left_at DATETIME NULL,
  left_with VARCHAR(100) NOT NULL DEFAULT '',
  left_by {REF} NULL,
  PRIMARY KEY (club_id, training_id, athlete_id),
  FOREIGN KEY (club_id, training_id) REFERENCES trainings(club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
-- Birlikte gidelim: velilerin kendi aralarında kurduğu yol grubu. Kulüp açmadıkça kapalıdır.
ALTER TABLE clubs ADD COLUMN carpool_open SMALLINT NOT NULL DEFAULT 0;
CREATE TABLE IF NOT EXISTS carpools (
  id {PK},
  club_id {REF} NOT NULL,
  group_id {REF} NOT NULL,
  name VARCHAR(80) NOT NULL,
  code CHAR(8) NOT NULL,
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  UNIQUE (club_id, code),
  FOREIGN KEY (club_id, group_id) REFERENCES club_groups(club_id, id)
) {ENGINE};
CREATE TABLE IF NOT EXISTS carpool_members (
  club_id {REF} NOT NULL,
  carpool_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  user_id {REF} NOT NULL,
  joined_at DATETIME NOT NULL,
  PRIMARY KEY (club_id, carpool_id, athlete_id),
  FOREIGN KEY (club_id, carpool_id) REFERENCES carpools(club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
-- direction: go götüren, back getiren.
CREATE TABLE IF NOT EXISTS carpool_rides (
  club_id {REF} NOT NULL,
  carpool_id {REF} NOT NULL,
  training_id {REF} NOT NULL,
  direction VARCHAR(4) NOT NULL CHECK (direction IN ('go','back')),
  driver_user_id {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  PRIMARY KEY (club_id, carpool_id, training_id, direction),
  FOREIGN KEY (club_id, carpool_id) REFERENCES carpools(club_id, id),
  FOREIGN KEY (club_id, training_id) REFERENCES trainings(club_id, id)
) {ENGINE};
-- O gün kendi velisiyle gidecek ya da dönecek çocuk.
CREATE TABLE IF NOT EXISTS carpool_out (
  club_id {REF} NOT NULL,
  carpool_id {REF} NOT NULL,
  training_id {REF} NOT NULL,
  direction VARCHAR(4) NOT NULL,
  athlete_id {REF} NOT NULL,
  PRIMARY KEY (club_id, carpool_id, training_id, direction, athlete_id)
) {ENGINE};
-- Sınav dönemi: velinin girdiği sınav ve çakışan idmanlar için hocanın onayladığı plan.
CREATE TABLE IF NOT EXISTS exams (
  id {PK},
  club_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  title VARCHAR(80) NOT NULL,
  exam_date DATE NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'new' CHECK (status IN ('new','waiting','ok','no')),
  reply VARCHAR(300) NOT NULL DEFAULT '',
  return_told SMALLINT NOT NULL DEFAULT 0,
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
CREATE TABLE IF NOT EXISTS exam_items (
  club_id {REF} NOT NULL,
  exam_id {REF} NOT NULL,
  training_id {REF} NOT NULL,
  choice VARCHAR(6) NOT NULL CHECK (choice IN ('skip','light','come')),
  PRIMARY KEY (club_id, exam_id, training_id),
  FOREIGN KEY (club_id, exam_id) REFERENCES exams(club_id, id)
) {ENGINE};
-- Asistanın kulübe özel cevapları ve cevaplayamadığı sorular. Soranın kim olduğu yazılmaz.
CREATE TABLE IF NOT EXISTS club_answers (
  id {PK},
  club_id {REF} NOT NULL,
  question VARCHAR(200) NOT NULL,
  answer VARCHAR(600) NOT NULL DEFAULT '',
  asked INT NOT NULL DEFAULT 0,
  updated_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id) REFERENCES clubs(id)
) {ENGINE};
-- Açık saha mı? Boşsa branşa göre karar verilir.
ALTER TABLE venues ADD COLUMN outdoor SMALLINT NULL;
CREATE TABLE IF NOT EXISTS weather_cache (
  city VARCHAR(30) NOT NULL PRIMARY KEY,
  fetched_at DATETIME NOT NULL,
  data MEDIUMTEXT NOT NULL
) {ENGINE};
