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
        exit('Kurulum tamamlanmış ve kilitli. Yeni kulüp açmak için sunucu/config.php içindeki setup_key alanına en az 16 karakterlik bir anahtar yazın.');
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
            $yazi = "<?php\n// Kurulum sayfası tarafından yazıldı. Bu dosyayı kimseyle paylaşmayın.\nreturn " . var_export($config, true) . ";\n";
            if (@file_put_contents($ayarDosyasi, $yazi, LOCK_EX) === false) throw new ApiError('Ayar dosyası yazılamadı. "sunucu" klasörünün yazma izni olmalı (755).');
            @chmod($ayarDosyasi, 0600);
        } else {
            if (!hash_equals($anahtar, (string)($_POST['anahtar'] ?? ''))) { sleep(2); throw new ApiError('Kurulum anahtarı hatalı.'); }
            App::boot(new PDO($config['db_dsn'], $config['db_user'] ?? null, $config['db_pass'] ?? null), $config);
        }
        $mesaj = kurulum_calistir($_POST);
        if ($ilkKurulum) { $mesaj .= "\n\nKurulum tamamlandı ve bu sayfa kilitlendi."; $bitti = true; }
        else $mesaj .= "\nİşiniz bitince config.php içindeki setup_key alanını boşaltın.";
    }
} catch (ApiError $x) { $hata = $x->getMessage(); }
catch (Throwable $x) { error_log('[bulut-spor kurulum] ' . $x->getMessage()); $hata = 'Kurulum hatası: ' . $x->getMessage(); }
$apiAdresi = 'https://' . ($_SERVER['HTTP_HOST'] ?? 'ALANADINIZ') . rtrim(dirname($_SERVER['SCRIPT_NAME'] ?? '/'), '/') . '/api.php';
?>
<!doctype html><html lang="tr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Bulut Spor Kulübüm · Kurulum</title>
<style>body{font-family:system-ui,sans-serif;max-width:520px;margin:24px auto;padding:0 16px;color:#121F3C}h2{margin-top:28px;font-size:18px}label{display:block;margin:12px 0 4px;font-weight:600}input[type=text],input[type=password],input[type=tel]{width:100%;padding:10px;font-size:16px;box-sizing:border-box}button{margin-top:20px;padding:12px 20px;font-size:16px;background:#167BB2;color:#fff;border:0;border-radius:8px}pre{background:#EEF4FA;padding:12px;white-space:pre-wrap;border-radius:8px}.hata{background:#FDECEC;color:#8A1C1C}.not{color:#4A5470}</style></head><body>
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
<h2>Yeni kulüp (boş bırakılırsa yalnız tablolar güncellenir)</h2>
<?php endif; ?>
<label for="kod">Kulüp kodu (küçük harf, rakam, tire)</label><input type="text" id="kod" name="kod" value="<?= $e($_POST['kod'] ?? '') ?>">
<label for="brans">Branş</label><select id="brans" name="brans" style="width:100%;padding:10px;font-size:16px"><?php foreach (SPORTS as $k => $t) echo '<option value="' . $e($k) . '"' . (($_POST['brans'] ?? '') === $k ? ' selected' : '') . '>' . $e($t['label']) . '</option>'; ?></select>
<label for="name">Kulüp adı</label><input type="text" id="name" name="name" value="<?= $e($_POST['name'] ?? '') ?>">
<label for="full_name">Yönetici adı soyadı</label><input type="text" id="full_name" name="full_name" value="<?= $e($_POST['full_name'] ?? '') ?>">
<label for="phone">Yönetici telefonu</label><input type="tel" id="phone" name="phone" value="<?= $e($_POST['phone'] ?? '') ?>">
<label><input type="checkbox" name="ornek" value="1"> Uydurma isimlerle örnek kulüp de yükle (gösterim için)</label>
<button type="submit">Kur</button>
</form>
<?php endif; ?>
</body></html>
