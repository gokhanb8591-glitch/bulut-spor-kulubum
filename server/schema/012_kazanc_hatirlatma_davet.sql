-- Kendiliğinden aidat hatırlatması. Günde bir kez, o gün uygulamaya giren ilk kişiyle çalışır.
ALTER TABLE clubs ADD COLUMN remind_auto SMALLINT NOT NULL DEFAULT 0;
ALTER TABLE clubs ADD COLUMN remind_checked_on DATE NULL;
-- Gönderilen her hatırlatma; step, son ödeme gününden kaç gün sonra olduğudur (eksi: önce).
CREATE TABLE IF NOT EXISTS dues_reminders (
  id {PK},
  club_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  channel VARCHAR(10) NOT NULL CHECK (channel IN ('app','whatsapp')),
  step INT NOT NULL,
  due_date DATE NOT NULL,
  debt_kurus INT NOT NULL,
  created_by {REF} NULL,
  created_at DATETIME NOT NULL,
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
CREATE INDEX ix_reminders_athlete ON dues_reminders(club_id, athlete_id, created_at);
-- Veli arkadaşını davet eder; başvuru davet edeni taşır, çocuk kaydolunca kulüp ödülü verir.
ALTER TABLE clubs ADD COLUMN invite_open SMALLINT NOT NULL DEFAULT 0;
ALTER TABLE clubs ADD COLUMN invite_text VARCHAR(150) NOT NULL DEFAULT '';
ALTER TABLE clubs ADD COLUMN invite_kurus INT NOT NULL DEFAULT 0;
CREATE TABLE IF NOT EXISTS parent_invites (
  club_id {REF} NOT NULL,
  user_id {REF} NOT NULL,
  token CHAR(12) NOT NULL,
  created_at DATETIME NOT NULL,
  PRIMARY KEY (club_id, user_id),
  UNIQUE (token),
  FOREIGN KEY (club_id, user_id) REFERENCES users(club_id, id)
) {ENGINE};
ALTER TABLE trial_requests ADD COLUMN invited_by {REF} NULL;
ALTER TABLE trial_requests ADD COLUMN rewarded_at DATETIME NULL;
ALTER TABLE trial_requests ADD COLUMN reward_note VARCHAR(150) NOT NULL DEFAULT '';
