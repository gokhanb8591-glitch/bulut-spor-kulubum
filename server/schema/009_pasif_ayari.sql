-- Aidat borcu nedeniyle kendiliğinden pasife düşme: açık mı, en son ne zaman değiştirildi, bugün denetlendi mi.
-- Var olan kulüpte kapalı başlar; yönetici açmadan hiçbir sporcu kendiliğinden pasife düşmez.
ALTER TABLE clubs ADD COLUMN passive_auto INT NOT NULL DEFAULT 0;
ALTER TABLE clubs ADD COLUMN passive_changed_at DATETIME NULL;
ALTER TABLE clubs ADD COLUMN passive_checked_on DATE NULL;
ALTER TABLE athletes ADD COLUMN passive_since DATE NULL;
-- debt: aidat borcu, manual: yönetici elle aldı, boş: eski kayıt.
ALTER TABLE athletes ADD COLUMN passive_reason VARCHAR(20) NULL;
-- Yeniden aktif edilen sporcunun gün sayımı bu tarihten başlar.
ALTER TABLE athletes ADD COLUMN passive_grace DATE NULL;
