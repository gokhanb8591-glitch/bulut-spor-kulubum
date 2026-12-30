-- Logodan çıkarılan renkler: "#RRGGBB,#RRGGBB" (ilki ana renk, ikincisi vurgu). Boşsa logodan renk çıkmamıştır.
ALTER TABLE clubs ADD COLUMN logo_colors VARCHAR(40) NOT NULL DEFAULT '';
