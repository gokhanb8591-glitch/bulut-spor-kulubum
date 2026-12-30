<?php
// Kurulum sayfası.
// İlk açılışta (config.php yokken) veritabanı bilgilerini sorar, ayar dosyasını kendisi yazar,
// tabloları kurar ve isterseniz ilk kulübü açar; sonra kendini kilitler.
// Sonradan yeni kulüp açmak için config.php içindeki setup_key alanına en az 16 karakterlik
// bir anahtar yazılır; iş bitince yeniden boşaltılır.
declare(strict_types=1);
$kok = is_file(__DIR__ . '/sunucu-yolu.php') ? require __DIR__ . '/sunucu-yolu.php' : dirname(__DIR__);
require_once $kok . '/src/routes.php';
require_once $kok . '/src/migrate.php';
require_once $kok . '/src/demo.php';
header('Content-Type: text/html; charset=utf-8');
header('Cache-Control: no-store');
header('X-Robots-Tag: noindex');
$e = fn($v) => htmlspecialchars((string)$v, ENT_QUOTES, 'UTF-8');
$ayarDosyasi = $kok . '/config.php';
$ilkKurulum = !is_file($ayarDosyasi);
$mesaj = ''; $hata = ''; $bitti = false;

/** Ayar dosyasında tek alanı değiştirir. */
function ayar_degistir(string $dosya, array $config): void {
    if (@file_put_contents($dosya, "<?php\n// Kurulum sayfası tarafından yazıldı. Bu dosyayı kimseyle paylaşmayın.\nreturn " . var_export($config, true) . ";\n", LOCK_EX) === false) throw new ApiError('Ayar dosyası yazılamadı. "sunucu" klasörünün yazma izni olmalı (755).');
    @chmod($dosya, 0600); if (function_exists('opcache_invalidate')) @opcache_invalidate($dosya, true);
}
function kulup_bul(array $p): array {
    $c = q('SELECT id,code,name,license_active,license_until FROM clubs WHERE code=?', [strtolower(trim((string)($p['kod'] ?? '')))])->fetch();
    if (!$c) throw new ApiError('Bu kodla kulüp yok. Kulüpler: ' . (implode(', ', q('SELECT code FROM clubs ORDER BY code')->fetchAll(PDO::FETCH_COLUMN)) ?: 'henüz yok'));
    return $c;
}
/** Kulübün branşlarını ve branş başına giriş haklarını elle yazar. */
function lisans_yaz(array $p): string {
    $c = kulup_bul($p); $sports = [];
    foreach ((array)($p['branslar'] ?? []) as $k) {
        if (!isset(SPORTS[$k])) throw new ApiError('Branş seçin.');
        foreach (array_keys(SEAT_ROLES) as $rol) {
            $v = trim((string)($p['hak'][$k][$rol] ?? '')); if ($v !== '' && !preg_match('/^\d{1,6}$/', $v)) throw new ApiError('Giriş hakkı sayı olmalı; sınırsız için boş bırakın.');
            $sports[$k][$rol] = $v === '' ? null : (int)$v;
        }
    }
    if (!$sports) throw new ApiError('En az bir branş işaretleyin.');
    $son = trim((string)($p['bitis'] ?? '')) === '' ? null : date_field($p, 'bitis') . ' 23:59:59';
    license_apply((int)$c['id'], $sports, true, $son);
    return "Lisans kaydedildi: {$c['name']} ({$c['code']})\n" . lisans_metni((int)$c['id']);
}
function lisans_metni(int $id): string {
    $m = ''; $kul = license_usage($id);
    foreach (license_sports($id) as $k => $l) { $m .= SPORTS[$k]['label'] . ': '; $x = []; foreach (SEAT_ROLES as $rol => $ad) $x[] = "$ad " . ($kul[$k][$rol] ?? 0) . '/' . ($l[$rol] ?? 'sınırsız'); $m .= implode(', ', $x) . "\n"; }
    $son = q('SELECT license_until FROM clubs WHERE id=?', [$id])->fetchColumn();
    return $m . 'Bitiş: ' . ($son ? substr((string)$son, 0, 10) : 'süresiz') . "\n";
}
/** Yöneticiye yeni giriş kodu verir; eski şifresi kodu kullanınca geçersiz olur. */
function yonetici_kodu(array $p): string {
    $c = kulup_bul($p); $m = "{$c['name']}\nKulüp kodu: {$c['code']}\n";
    foreach (q("SELECT id,full_name,phone FROM users WHERE club_id=? AND role='admin' AND is_active=1 ORDER BY id", [$c['id']])->fetchAll() as $y) $m .= "\n{$y['full_name']}\nTelefon: {$y['phone']}\nGiriş kodu: " . issue_login_code(['club_id' => (int)$c['id']], (int)$y['id']) . "\n";
    return $m . "\nUygulamanın giriş ekranında \"Giriş kodum var\"a dokunup kodu yazın. Kod bir kez kullanılır.";
}

/** Tabloları kurar, istenirse kulüp açar ve örnek kulübü yükler; ekrana yazılacak metni döndürür. */
function kurulum_calistir(array $p): string {
    $uygulanan = migrate(App::$pdo);
    $m = $uygulanan ? 'Tablolar kuruldu: ' . implode(', ', $uygulanan) . "\n" : "Tablolar güncel.\n";
    if (trim((string)($p['kod'] ?? '')) !== '') {
        $sifre = temp_password();
        create_club((string)$p['kod'], str_field($p, 'name', 150), str_field($p, 'full_name', 150), (string)($p['phone'] ?? ''), $sifre, (string)($p['brans'] ?? ''));
        $m .= "\nKulüp açıldı.\nKulüp kodu: " . strtolower(trim((string)$p['kod'])) . "\nYönetici telefonu: " . phone_norm((string)$p['phone']) . "\nGeçici şifre: $sifre\n";
    }
    if (!empty($p['ornek'])) {
        $r = seed_demo('ornek', '5550000001', temp_password());
        $m .= "\nÖrnek kulüp yüklendi (uydurma isimler).\nKulüp kodu: {$r['club_code']}\nŞifre (hepsi için): {$r['password']}\nYönetici: {$r['admin']}\nHoca: {$r['coach']}\nVeli: {$r['parent']}\n";
    }
    return $m . "\nBu şifreler bir daha gösterilmez; şimdi not alın.";
}

try {
    $config = $ilkKurulum ? [] : require $ayarDosyasi;
    $anahtar = (string)($config['setup_key'] ?? '');
    if (!$ilkKurulum && strlen($anahtar) < 16) {
        http_response_code(403);
        exit('Kurulum tamamlanmış ve kilitli. Kulüp açmak, lisans vermek ya da yönetici şifresini yenilemek için sunucu/config.php içindeki setup_key alanına en az 16 karakterlik bir anahtar yazın.');
    }
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'POST') {
        if ($ilkKurulum) {
            $vt = trim((string)($_POST['vt_adi'] ?? '')); $kul = trim((string)($_POST['vt_kullanici'] ?? '')); $sif = (string)($_POST['vt_sifre'] ?? '');
            if (!preg_match('/^[A-Za-z0-9_]{1,64}$/', $vt) || !preg_match('/^[A-Za-z0-9_]{1,64}$/', $kul)) throw new ApiError('Veritabanı adı ve kullanıcı adı yalnız harf, rakam ve alt çizgi içerebilir.');
            // Yalnız bu sunucudaki veritabanına bağlanılır; başka sunucu adresi kabul edilmez.
            $config = ['db_dsn' => "mysql:host=localhost;dbname=$vt;charset=utf8mb4", 'db_user' => $kul, 'db_pass' => $sif, 'timezone' => 'Europe/Istanbul', 'token_days' => 30, 'setup_key' => ''];
            try { $pdo = new PDO($config['db_dsn'], $kul, $sif); }
            catch (PDOException) { sleep(2); throw new ApiError('Veritabanına bağlanılamadı. Veritabanı adı, kullanıcı adı ve şifreyi kontrol edin; kullanıcının veritabanına eklendiğinden emin olun.'); }
            App::boot($pdo, $config);
            ayar_degistir($ayarDosyasi, $config);
        } else {
            if (!hash_equals($anahtar, (string)($_POST['anahtar'] ?? ''))) { sleep(2); throw new ApiError('Kurulum anahtarı hatalı.'); }
            App::boot(new PDO($config['db_dsn'], $config['db_user'] ?? null, $config['db_pass'] ?? null), $config);
        }
        $islem = $ilkKurulum ? 'kur' : (string)($_POST['islem'] ?? 'kur');
        if ($islem !== 'kur') migrate(App::$pdo);
        $mesaj = match ($islem) {
            'lisans' => lisans_yaz($_POST),
            'kod' => yonetici_kodu($_POST),
            'panel' => (function () use ($ayarDosyasi, $config) {
                $k = trim((string)($_POST['panel_anahtari'] ?? '')); if ($k !== '' && !preg_match('/^[\x21-\x7E]{32,200}$/', $k)) throw new ApiError('Lisans paneli anahtarı en az 32 karakter olmalı.');
                ayar_degistir($ayarDosyasi, ['license_key' => $k] + $config);
                return $k === '' ? 'Lisans paneli bağlantısı kapatıldı. Yetkiler bu sayfadan verilir.' : 'Lisans paneli bağlandı. Kulüplerin yetkisi artık panelden gelir.';
            })(),
            'posta' => (function () use ($ayarDosyasi, $config) {
                $al = fn(string $k) => trim((string)($_POST[$k] ?? '')); $kime = $al('deneme'); $port = (int)($al('posta_port') ?: 465);
                foreach (['posta_adres', 'deneme'] as $k) if ($al($k) !== '' && !filter_var($al($k), FILTER_VALIDATE_EMAIL)) throw new ApiError('E-posta adresi geçersiz.');
                if ($al('posta_sunucu') !== '' && (!preg_match('/^[a-z0-9.-]{3,190}$/i', $al('posta_sunucu')) || !in_array($port, [465, 587], true) || $al('posta_adres') === '')) throw new ApiError('Posta sunucusu için gönderen adres yazın; port 465 ya da 587 olmalı.');
                $mail = $al('posta_adres') === '' ? [] : ['from' => $al('posta_adres')];
                if ($al('posta_sunucu') !== '') $mail += ['host' => $al('posta_sunucu'), 'port' => $port, 'user' => $al('posta_adres'), 'pass' => (string)($_POST['posta_sifre'] ?? '')];
                App::$config['mail'] = $mail;
                if ($kime === '') throw new ApiError('Deneme e-postasının gideceği adresi yazın.');
                if (!send_mail($kime, 'Deneme e-postası', "Bu e-posta geldiyse doğrulama kodları da ulaşır.\n")) throw new ApiError('E-posta gönderilemedi, ayar kaydedilmedi. Adresi, şifreyi ve posta sunucusunu kontrol edin.');
                ayar_degistir($ayarDosyasi, ['mail' => $mail] + $config);
                return "Ayar kaydedildi ve deneme e-postası gönderildi: $kime\nBirkaç dakika içinde gelmezse gereksiz (spam) klasörüne bakın.";
            })(),
            'kilitle' => (function () use ($ayarDosyasi, $config) { ayar_degistir($ayarDosyasi, ['setup_key' => ''] + $config); return 'Sayfa kilitlendi.'; })(),
            default => kurulum_calistir($_POST),
        };
        if ($islem === 'kilitle') $bitti = true;
        if ($ilkKurulum) { $mesaj .= "\n\nKurulum tamamlandı ve bu sayfa kilitlendi."; $bitti = true; }
        elseif ($islem !== 'kilitle') $mesaj .= "\n\nİşiniz bitince en alttaki \"Sayfayı kilitle\" düğmesine basın.";
    }
} catch (ApiError $x) { $hata = $x->getMessage(); }
catch (Throwable $x) { error_log('[bulut-spor kurulum] ' . $x->getMessage()); $hata = 'Kurulum hatası: ' . $x->getMessage(); }
$apiAdresi = 'https://' . ($_SERVER['HTTP_HOST'] ?? 'ALANADINIZ') . rtrim(dirname($_SERVER['SCRIPT_NAME'] ?? '/'), '/') . '/api.php';
?>
<!doctype html><html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Bulut Spor Kulübüm · Kurulum</title>
<style>body{font-family:system-ui,sans-serif;max-width:520px;margin:24px auto;padding:0 16px;color:#121F3C}h2{margin-top:28px;font-size:18px}label{display:block;margin:12px 0 4px;font-weight:600}input[type=text],input[type=password],input[type=tel],input[type=date]{width:100%;padding:10px;font-size:16px;box-sizing:border-box}table{width:100%;border-collapse:collapse}th{text-align:left;font-size:13px}td{padding:3px 4px 3px 0}td input[type=text]{padding:8px;min-width:52px}.b{margin:0;font-weight:500}form{border-top:1px solid #DDE5EC;margin-top:24px}button{margin-top:20px;padding:12px 20px;font-size:16px;background:#167BB2;color:#fff;border:0;border-radius:8px}pre{background:#EEF4FA;padding:12px;white-space:pre-wrap;border-radius:8px}.hata{background:#FDECEC;color:#8A1C1C}.not{color:#4A5470}</style></head><body>
<h1>Bulut Spor Kulübüm · Kurulum</h1>
<?php if ($mesaj) echo '<pre>' . $e($mesaj) . '</pre>'; if ($hata) echo '<pre class="hata">' . $e($hata) . '</pre>'; ?>
<?php if ($bitti): ?>
<p>Uygulamanın giriş ekranında "Sunucu ayarı"na şu adresi yazın:</p><pre><?= $e($apiAdresi) ?></pre>
<?php else: ?>
<form method="post" autocomplete="off">
<?php if ($ilkKurulum): ?>
<h2>1. Veritabanı</h2>
<p class="not">cPanel &gt; MySQL Databases bölümünde oluşturduğunuz veritabanının bilgileri.</p>
<label for="vt_adi">Veritabanı adı</label><input type="text" id="vt_adi" name="vt_adi" required value="<?= $e($_POST['vt_adi'] ?? '') ?>">
<label for="vt_kullanici">Veritabanı kullanıcısı</label><input type="text" id="vt_kullanici" name="vt_kullanici" required value="<?= $e($_POST['vt_kullanici'] ?? '') ?>">
<label for="vt_sifre">Veritabanı şifresi</label><input type="password" id="vt_sifre" name="vt_sifre" required>
<h2>2. İlk kulüp (isterseniz boş bırakın)</h2>
<?php else: ?>
<label for="anahtar">Kurulum anahtarı (config.php içindeki setup_key)</label><input type="password" id="anahtar" name="anahtar" required>
<h2>Yeni kulüp</h2>
<input type="hidden" name="islem" value="kur">
<?php endif; ?>
<label for="kod">Kulüp kodu (küçük harf, rakam, tire)</label><input type="text" id="kod" name="kod" value="<?= $e($_POST['kod'] ?? '') ?>">
<label for="brans">Branş</label><select id="brans" name="brans" style="width:100%;padding:10px;font-size:16px"><?php foreach (SPORTS as $k => $t) echo '<option value="' . $e($k) . '"' . (($_POST['brans'] ?? '') === $k ? ' selected' : '') . '>' . $e($t['label']) . '</option>'; ?></select>
<label for="name">Kulüp adı</label><input type="text" id="name" name="name" value="<?= $e($_POST['name'] ?? '') ?>">
<label for="full_name">Yönetici adı soyadı</label><input type="text" id="full_name" name="full_name" value="<?= $e($_POST['full_name'] ?? '') ?>">
<label for="phone">Yönetici telefonu</label><input type="tel" id="phone" name="phone" value="<?= $e($_POST['phone'] ?? '') ?>">
<label><input type="checkbox" name="ornek" value="1"> Uydurma isimlerle örnek kulüp de yükle (gösterim için)</label>
<button type="submit"><?= $ilkKurulum ? 'Kur' : 'Kulübü aç' ?></button>
</form>
<?php if (!$ilkKurulum): $anahtarAlani = '<label>Kurulum anahtarı</label><input type="password" name="anahtar" required>'; $kodAlani = '<label>Kulüp kodu</label><input type="text" name="kod" required value="' . $e($_POST['kod'] ?? '') . '">'; ?>
<form method="post" autocomplete="off"><h2>Kulüp lisansı</h2>
<p class="not">Kulübün kullanabileceği branşları işaretleyin, her branşta kaç veli, sporcu ve hoca giriş yapabilir yazın. Boş bırakılan sayı sınırsızdır. İşaretlenmeyen branşa kulüp ulaşamaz, kayıtları silinmez.</p>
<input type="hidden" name="islem" value="lisans"><?= $anahtarAlani . $kodAlani ?>
<table><tr><th>Branş</th><th>Veli</th><th>Sporcu</th><th>Hoca</th></tr>
<?php foreach (SPORTS as $k => $t): ?><tr><td><label class="b"><input type="checkbox" name="branslar[]" value="<?= $e($k) ?>"<?= in_array($k, (array)($_POST['branslar'] ?? []), true) ? ' checked' : '' ?>> <?= $e($t['label']) ?></label></td><?php foreach (SEAT_ROLES as $rol => $ad): ?><td><input type="text" inputmode="numeric" aria-label="<?= $e($t['label'] . ' ' . $ad) ?>" name="hak[<?= $e($k) ?>][<?= $e($rol) ?>]" value="<?= $e($_POST['hak'][$k][$rol] ?? '') ?>"></td><?php endforeach; ?></tr>
<?php endforeach; ?></table>
<label>Bitiş günü (boşsa süresiz)</label><input type="date" name="bitis" value="<?= $e($_POST['bitis'] ?? '') ?>">
<button type="submit">Lisansı kaydet</button></form>
<form method="post" autocomplete="off"><h2>Yönetici şifresini unuttu</h2><input type="hidden" name="islem" value="kod"><?= $anahtarAlani . $kodAlani ?><button type="submit">Giriş kodu ver</button></form>
<form method="post" autocomplete="off"><h2>WebFabrik lisans paneli</h2><p class="not">Panelin verdiği anahtarı yazarsanız yetkiler panelden gelir. Boş kaydederseniz bağlantı kapanır.</p><input type="hidden" name="islem" value="panel"><?= $anahtarAlani ?><label>Panel anahtarı</label><input type="password" name="panel_anahtari"><button type="submit">Kaydet</button></form>
<form method="post" autocomplete="off"><h2>Doğrulama e-postası</h2><p class="not">Veliler kaydolurken e-postalarına doğrulama kodu gider. cPanel &gt; Email Accounts bölümünde bir adres açın (ör. bilgi@alanadiniz) ve aşağıya yazın. Posta sunucusu genellikle mail.alanadiniz olur. Yalnız gönderen adresi yazarsanız hostun kendi gönderimi kullanılır.</p><input type="hidden" name="islem" value="posta"><?= $anahtarAlani ?>
<label>Gönderen adres</label><input type="text" name="posta_adres" value="<?= $e($_POST['posta_adres'] ?? ($config['mail']['from'] ?? '')) ?>"><label>Posta sunucusu</label><input type="text" name="posta_sunucu" value="<?= $e($_POST['posta_sunucu'] ?? ($config['mail']['host'] ?? '')) ?>"><label>Port (465 ya da 587)</label><input type="text" inputmode="numeric" name="posta_port" value="<?= $e($_POST['posta_port'] ?? ($config['mail']['port'] ?? '465')) ?>"><label>Adresin şifresi</label><input type="password" name="posta_sifre"><label>Deneme e-postası kime gitsin?</label><input type="text" name="deneme" required value="<?= $e($_POST['deneme'] ?? '') ?>"><button type="submit">Dene ve kaydet</button></form>
<form method="post" autocomplete="off"><h2>İşiniz bitti mi?</h2><input type="hidden" name="islem" value="kilitle"><?= $anahtarAlani ?><button type="submit">Sayfayı kilitle</button></form>
<?php endif; ?>
<?php endif; ?>
</body></html>
