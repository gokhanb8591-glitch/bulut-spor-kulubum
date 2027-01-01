#!/bin/sh
# cPanel için kurulum paketini üretir: sh server/bin/paket.sh <çıktı.zip>
# Paketin içindeki "bulut" klasörü olduğu gibi public_html içine atılır.
set -e
KOK="$(cd "$(dirname "$0")/../.." && pwd)"
CIKTI="${1:-$KOK/bulut-sunucu-kurulum.zip}"
GECICI="$(mktemp -d)"
mkdir -p "$GECICI/bulut/sunucu"
cp -r "$KOK/server/src" "$KOK/server/schema" "$KOK/server/config.sample.php" "$GECICI/bulut/sunucu/"
# İç klasöre internetten erişim kapalı (Apache 2.4 ve 2.2 için)
printf '<IfModule mod_authz_core.c>\nRequire all denied\n</IfModule>\n<IfModule !mod_authz_core.c>\nOrder allow,deny\nDeny from all\n</IfModule>\n' > "$GECICI/bulut/sunucu/.htaccess"
cp "$KOK/server/public/api.php" "$KOK/server/public/kur.php" "$KOK/server/public/kod.html" "$KOK/server/public/deneme.html" "$GECICI/bulut/"
printf "<?php\n// Sunucu kodunun yeri: bu klasörün içindeki \"sunucu\" klasörü.\nreturn __DIR__ . '/sunucu';\n" > "$GECICI/bulut/sunucu-yolu.php"
printf 'Options -Indexes\n' > "$GECICI/bulut/.htaccess"
cp "$KOK/KURULUM.md" "$GECICI/bulut/sunucu/KURULUM.txt"
rm -f "$CIKTI"
(cd "$GECICI" && zip -qr "$CIKTI" bulut)
rm -rf "$GECICI"
echo "$CIKTI"
