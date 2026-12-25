-- Aşama 3: aidat, kasa, bildirimler, kulüp logosu, maç karnesi, kişisel veri silme.
-- Tutarlar kuruş (tam sayı) olarak saklanır; yuvarlama hatası olmaz.
ALTER TABLE clubs ADD COLUMN sibling_discount INT NOT NULL DEFAULT 0;
ALTER TABLE clubs ADD COLUMN dues_auto INT NOT NULL DEFAULT 0;
ALTER TABLE athletes ADD COLUMN dues_kurus BIGINT NULL;
ALTER TABLE athletes ADD COLUMN deleted_at DATETIME NULL;
ALTER TABLE match_squad ADD COLUMN points INT NULL;

CREATE TABLE IF NOT EXISTS dues_charges (
  id {PK},
  club_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  period CHAR(7) NOT NULL,
  amount_kurus BIGINT NOT NULL,
  discount_kurus BIGINT NOT NULL DEFAULT 0,
  due_date DATE NOT NULL,
  note VARCHAR(255) NOT NULL DEFAULT '',
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  UNIQUE (club_id, athlete_id, period),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};
CREATE INDEX dues_charges_period ON dues_charges(club_id, period);

CREATE TABLE IF NOT EXISTS dues_payments (
  id {PK},
  club_id {REF} NOT NULL,
  charge_id {REF} NOT NULL,
  amount_kurus BIGINT NOT NULL,
  method VARCHAR(10) NOT NULL CHECK (method IN ('cash','transfer')),
  paid_on DATE NOT NULL,
  note VARCHAR(255) NOT NULL DEFAULT '',
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  cancelled_at DATETIME NULL,
  cancelled_by {REF} NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, charge_id) REFERENCES dues_charges(club_id, id),
  FOREIGN KEY (club_id, created_by) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX dues_payments_date ON dues_payments(club_id, paid_on);
CREATE INDEX dues_payments_charge ON dues_payments(charge_id);

CREATE TABLE IF NOT EXISTS dues_exemptions (
  id {PK},
  club_id {REF} NOT NULL,
  athlete_id {REF} NOT NULL,
  from_period CHAR(7) NOT NULL,
  to_period CHAR(7) NULL,
  reason VARCHAR(255) NOT NULL DEFAULT '',
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, athlete_id) REFERENCES athletes(club_id, id)
) {ENGINE};

CREATE TABLE IF NOT EXISTS cash_entries (
  id {PK},
  club_id {REF} NOT NULL,
  direction VARCHAR(3) NOT NULL CHECK (direction IN ('in','out')),
  category VARCHAR(60) NOT NULL,
  amount_kurus BIGINT NOT NULL,
  method VARCHAR(10) NOT NULL CHECK (method IN ('cash','transfer')),
  entry_date DATE NOT NULL,
  note VARCHAR(255) NOT NULL DEFAULT '',
  created_by {REF} NOT NULL,
  created_at DATETIME NOT NULL,
  cancelled_at DATETIME NULL,
  cancelled_by {REF} NULL,
  UNIQUE (club_id, id),
  FOREIGN KEY (club_id, created_by) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX cash_entries_date ON cash_entries(club_id, entry_date);

CREATE TABLE IF NOT EXISTS notifications (
  id {PK},
  club_id {REF} NOT NULL,
  user_id {REF} NOT NULL,
  kind VARCHAR(20) NOT NULL,
  title VARCHAR(150) NOT NULL,
  body VARCHAR(300) NOT NULL DEFAULT '',
  ref_id {REF} NULL,
  created_at DATETIME NOT NULL,
  read_at DATETIME NULL,
  FOREIGN KEY (club_id, user_id) REFERENCES users(club_id, id)
) {ENGINE};
CREATE INDEX notifications_user ON notifications(club_id, user_id, created_at);
