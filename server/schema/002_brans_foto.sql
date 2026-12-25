-- Aşama 1b: branş şablonu, forma numarası, mevki. (Fotoğraf yolu için sütun 001'de var.)
ALTER TABLE athletes ADD COLUMN jersey_no INT NULL;
ALTER TABLE athletes ADD COLUMN position VARCHAR(40) NOT NULL DEFAULT '';
UPDATE clubs SET sport='football' WHERE sport IN ('Futbol','futbol');
UPDATE clubs SET sport='basketball' WHERE sport IN ('Basketbol','basketbol');
UPDATE clubs SET sport='volleyball' WHERE sport IN ('Voleybol','voleybol');
UPDATE clubs SET sport='swimming' WHERE sport IN ('Yüzme','yüzme');
UPDATE clubs SET sport='tennis' WHERE sport IN ('Tenis','tenis');
UPDATE clubs SET sport='individual' WHERE sport NOT IN ('football','basketball','volleyball','swimming','tennis','individual')
