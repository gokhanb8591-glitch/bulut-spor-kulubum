-- Aşama 4: velinin idman yanıtı, saha konumu, geç kalma dakikası, ödeme bilgisi, pasife düşmesin işareti.
ALTER TABLE venues ADD COLUMN address VARCHAR(300) NOT NULL DEFAULT '';
ALTER TABLE attendance ADD COLUMN late_minutes INT NULL;
ALTER TABLE athletes ADD COLUMN no_passive INT NOT NULL DEFAULT 0;
ALTER TABLE clubs ADD COLUMN iban VARCHAR(34) NOT NULL DEFAULT '';
ALTER TABLE clubs ADD COLUMN iban_name VARCHAR(150) NOT NULL DEFAULT '';
ALTER TABLE clubs ADD COLUMN pay_note VARCHAR(255) NOT NULL DEFAULT '';
ALTER TABLE clubs ADD COLUMN contact_phone VARCHAR(20) NOT NULL DEFAULT '';

CREATE TABLE IF NOT EXISTS training_replies (
  club_id {REF} NOT NULL,
  training_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  reply VARCHAR(3) NOT NULL CHECK (reply IN ('yes','no')),
  reason VARCHAR(300) NOT NULL DEFAULT '',
  replied_by {REF} NOT NULL,
  updated_at DATETIME NOT NULL,
  PRIMARY KEY (training_id, athlete_id),
  FOREIGN KEY (club_id, training_id) REFERENCES trainings(club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id),
  FOREIGN KEY (club_id, replied_by) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX training_replies_athlete ON training_replies(club_id, athlete_id);
