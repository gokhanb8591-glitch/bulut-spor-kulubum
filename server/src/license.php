<?php
declare(strict_types=1);
// Kulübün lisansı: hangi branşlar, branş başına kaç veli, sporcu ve hoca hesabı, ne zamana kadar.
// Yetkiyi WebFabrik lisans paneli verir (bkz. LISANS-API.md); panel bağlı değilse kur.php sayfasından elle verilir.

const LICENSE_URL = 'https://webfabrik.com.tr/api/v1/apps/bulut-spor-kulubum/clubs/sync';
const LICENSE_EVERY = 900; const LICENSE_RETRY = 300; const LICENSE_FORCE = 60;

/** Ücretlendirilen roller ve ekranda yazılan adları. Yönetici sayılmaz. */
const SEAT_ROLES = ['parent' => 'veli', 'athlete' => 'sporcu', 'coach' => 'hoca'];

/** Lisanstaki branşlar: anahtar => [parent, athlete, coach] giriş hakları (null ise sınırsız). Sıra SPORTS dizisindeki gibidir. */
function license_sports(int $clubId): array {
    $rows = []; foreach (q('SELECT sport,limit_parent parent,limit_athlete athlete,limit_coach coach FROM club_sports WHERE club_id=?', [$clubId])->fetchAll() as $r) $rows[$r['sport']] = array_map(fn($v) => $v === null ? null : (int)$v, array_diff_key($r, ['sport' => 1]));
    $out = []; foreach (array_keys(SPORTS) as $k) if (isset($rows[$k])) $out[$k] = $rows[$k];
    return $out;
}
/**
 * Branş başına kullanılan giriş hakkı. Veli, aktif çocuğu olan hesap; sporcu, kodu ya da hesabı olan aktif çocuk; hoca, yetkili grubu olan hesaptır.
 * Pasife düşen ya da ayrılan çocuğun hakkı kulübe geri döner.
 * İki branşta yeri olan kişi iki branşta da sayılır. "members" yalnız bilgi içindir: kayıtlı aktif sporcu sayısı.
 */
function license_usage(int $clubId): array {
    $say = fn(string $sql) => q($sql, [$clubId])->fetchAll(PDO::FETCH_KEY_PAIR);
    $n = ['parent' => $say("SELECT g.sport,COUNT(DISTINCT u.id) FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id JOIN users u ON u.club_id=a.club_id AND u.id IN (a.parent_user_id,a.parent2_user_id) WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND u.is_active=1 AND u.role='parent' GROUP BY g.sport"),
        'athlete' => $say("SELECT g.sport,COUNT(*) FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL AND (EXISTS (SELECT 1 FROM users u WHERE u.club_id=a.club_id AND u.id=a.user_id AND u.is_active=1) OR EXISTS (SELECT 1 FROM member_codes m WHERE m.club_id=a.club_id AND m.athlete_id=a.id AND m.kind='athlete')) GROUP BY g.sport"),
        'coach' => $say("SELECT g.sport,COUNT(DISTINCT u.id) FROM coach_groups c JOIN club_groups g ON g.club_id=c.club_id AND g.id=c.group_id JOIN users u ON u.club_id=c.club_id AND u.id=c.user_id WHERE c.club_id=? AND u.is_active=1 AND u.role='coach' GROUP BY g.sport"),
        'members' => $say('SELECT g.sport,COUNT(*) FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE a.club_id=? AND a.is_active=1 AND a.deleted_at IS NULL GROUP BY g.sport')];
    $out = [];
    foreach (array_keys(license_sports($clubId) + $n['parent'] + $n['athlete'] + $n['coach'] + $n['members']) as $k) foreach ($n as $rol => $x) $out[$k][$rol] = (int)($x[$k] ?? 0);
    return $out;
}
/** Branşta bu rolden bir kişi daha açılabilir mi. */
function license_has_seat(array $u, string $sport, string $role): bool {
    $limit = license_sports($u['club_id'])[$sport][$role] ?? null;
    return $limit === null || (license_usage($u['club_id'])[$sport][$role] ?? 0) < $limit;
}
/**
 * Hesap sayısını değiştirebilecek işi yapar; bir branşta rol sınırı bu işle aşılıyorsa hiçbir şey yazılmaz.
 * Sınır sonradan düşürülmüşse var olan hesaplar çalışmaya ve düzenlenmeye devam eder, yalnız sayı artırılamaz.
 */
function license_guard(array $u, callable $fn): mixed {
    return tx(function () use ($u, $fn) {
        // Aynı anda gelen iki kayıt sınırı aşmasın.
        if (App::$pdo->getAttribute(PDO::ATTR_DRIVER_NAME) === 'mysql') q('SELECT id FROM clubs WHERE id=? FOR UPDATE', [$u['club_id']]);
        $once = license_usage($u['club_id']); $r = $fn(); $sonra = license_usage($u['club_id']);
        foreach (license_sports($u['club_id']) as $k => $limits) foreach ($limits as $rol => $limit)
            if ($limit !== null && $sonra[$k][$rol] > $limit && $sonra[$k][$rol] > ($once[$k][$rol] ?? 0)) fail(SPORTS[$k]['label'] . " branşında $limit " . SEAT_ROLES[$rol] . ' hakkınız dolu. Yeni kişi eklemek için ek paket alın ya da kullanılmayan bir hesabı kapatın.', 409);
        return $r;
    });
}
/** Dolan ve dolmak üzere olan (onda dokuzu kullanılan) giriş hakları, yöneticinin ana sayfası için. */
function license_warnings(int $clubId): array {
    $usage = license_usage($clubId); $out = [];
    foreach (license_sports($clubId) as $k => $limits) foreach ($limits as $rol => $limit) {
        $n = $usage[$k][$rol];
        if (!$limit || $n < $limit * 0.9) continue; // null sınırsız, 0 bu rol hiç alınmamış demektir.
        $out[] = ['sport' => $k, 'role' => $rol, 'full' => $n >= $limit ? 1 : 0,
            'text' => SPORTS[$k]['label'] . ': ' . SEAT_ROLES[$rol] . " giriş hakkı $n / $limit. " . ($n >= $limit ? 'Sınır doldu, yeni kişi için ek paket alın.' : 'Sınıra yaklaştınız.')];
    }
    return $out;
}
/** Lisansı yazar. $sports: anahtar => [parent, athlete, coach] sınırları. Kulübün kayıtlarına dokunmaz. */
function license_apply(int $clubId, array $sports, bool $active, ?string $until): void {
    foreach ($sports as $k => $limits) if (!isset(SPORTS[$k]) || array_filter($limits, fn($n) => $n !== null && (!is_int($n) || $n < 0))) fail('Lisans bilgisi geçersiz.');
    tx(function () use ($clubId, $sports, $active, $until) {
        q('DELETE FROM club_sports WHERE club_id=?', [$clubId]);
        foreach ($sports as $k => $l) q('INSERT INTO club_sports(club_id,sport,limit_parent,limit_athlete,limit_coach) VALUES(?,?,?,?,?)', [$clubId, $k, $l['parent'] ?? null, $l['athlete'] ?? null, $l['coach'] ?? null]);
        q('UPDATE clubs SET license_active=?,license_until=? WHERE id=?', [$active ? 1 : 0, $until, $clubId]);
    });
}
/** Panelin yanıtını denetler ve uygular. Yanıt eksik ya da bozuksa eldeki yetki değişmez. */
function license_from_panel(int $clubId, mixed $r): bool {
    if (!is_array($r) || ($r['ok'] ?? null) !== true || ($r['known'] ?? null) !== true || !is_bool($r['active'] ?? null) || !is_array($r['sports'] ?? null)) return false;
    if (!array_key_exists('until', $r) || !($r['until'] === null || (is_int($r['until']) && $r['until'] > 0))) return false;
    $sports = [];
    foreach ($r['sports'] as $s) {
        if (!is_array($s) || !is_string($s['key'] ?? null) || !is_array($s['limits'] ?? null)) return false;
        $limits = [];
        foreach (array_keys(SEAT_ROLES) as $rol) {
            // Eksik alan sınırsız sayılmaz; sınırsız için panel açıkça null yazar.
            if (!array_key_exists($rol, $s['limits']) || !(($n = $s['limits'][$rol]) === null || (is_int($n) && $n >= 0))) return false;
            $limits[$rol] = $n;
        }
        if (isset(SPORTS[$s['key']])) $sports[$s['key']] = $limits; // Bu sürümün tanımadığı branş atlanır.
    }
    license_apply($clubId, $sports, $r['active'], $r['until'] === null ? null : date('Y-m-d H:i:s', intdiv($r['until'], 1000)));
    return true;
}
function license_post(string $url, string $key, array $body): mixed {
    if (isset(App::$config['license_http'])) return (App::$config['license_http'])($url, $key, $body); // Yalnız testler
    if (!str_starts_with($url, 'https://') || !function_exists('curl_init')) return null;
    $c = curl_init($url);
    curl_setopt_array($c, [CURLOPT_POST => true, CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => false, CURLOPT_CONNECTTIMEOUT => 3, CURLOPT_TIMEOUT => 5,
        CURLOPT_HTTPHEADER => ['Content-Type: application/json', 'X-WF-Key: ' . $key], CURLOPT_POSTFIELDS => json_encode($body, JSON_UNESCAPED_UNICODE)]);
    $r = curl_exec($c); $code = (int)curl_getinfo($c, CURLINFO_RESPONSE_CODE);
    if ($code !== 200) { error_log('[bulut-spor lisans] yanıt ' . $code . ' ' . curl_error($c)); return null; }
    return json_decode((string)$r, true);
}
/** Zamanı geldiyse paneli sorar. Panel bağlı değilse ya da yanıt vermezse son bilinen yetki geçerlidir. */
function license_sync(int $clubId, bool $force = false): bool {
    $key = (string)(App::$config['license_key'] ?? ''); if ($key === '') return false;
    $c = q('SELECT code,name,license_asked_at,license_next_sync FROM clubs WHERE id=?', [$clubId])->fetch();
    // Elle yenileme de aynı dakika içinde yeniden sormaz.
    $due = $force ? ($c['license_asked_at'] === null || $c['license_asked_at'] <= date('Y-m-d H:i:s', time() - LICENSE_FORCE)) : ($c['license_next_sync'] === null || $c['license_next_sync'] <= now());
    if (!$due) return false;
    // Sıra önce kapatılır; aynı anda gelen istekler paneli ikinci kez sormaz.
    $eski = $c['license_asked_at'];
    if (!q('UPDATE clubs SET license_asked_at=?,license_next_sync=? WHERE id=? AND ' . ($eski === null ? 'license_asked_at IS NULL' : 'license_asked_at=?'), [now(), date('Y-m-d H:i:s', time() + LICENSE_RETRY), $clubId, ...($eski === null ? [] : [$eski])])->rowCount()) return false;
    $usage = []; foreach (license_usage($clubId) as $k => $n) $usage[] = ['sport' => (string)$k] + $n;
    $catalog = []; foreach (SPORTS as $k => $s) $catalog[] = ['key' => $k, 'label' => $s['label']];
    $r = license_post((string)(App::$config['license_url'] ?? LICENSE_URL), $key, ['club' => ['code' => $c['code'], 'name' => $c['name']], 'catalog' => $catalog, 'usage' => $usage]);
    $ok = license_from_panel($clubId, $r);
    if ($ok || (is_array($r) && ($r['known'] ?? null) === false)) q('UPDATE clubs SET license_next_sync=? WHERE id=?', [date('Y-m-d H:i:s', time() + LICENSE_EVERY), $clubId]);
    return $ok;
}
/** Lisansı kapalı ya da süresi dolmuş kulüp hiçbir kayda ulaşamaz. */
function license_error(int $clubId): ?string {
    $c = q('SELECT license_active,license_until FROM clubs WHERE id=?', [$clubId])->fetch();
    if (!(int)$c['license_active']) return 'Kulübünüzün lisansı kapalı. Açtırmak için bizimle iletişime geçin.';
    if ($c['license_until'] !== null && $c['license_until'] < now()) return 'Kulübünüzün lisans süresi doldu. Kayıtlarınız duruyor, yenileyince kaldığınız yerden devam edersiniz.';
    if (!license_sports($clubId)) return 'Kulübünüze henüz branş yetkisi verilmedi.';
    return null;
}

/** Veli çocuklarını, sporcu kendini görür: sorguda (a = athletes) ve okunmuş satırda bu kişinin çocuğu mu. */
function own_sql(array $u): string { $id = (int)$u['id']; return $u['role'] === 'athlete' ? "a.user_id=$id" : "(a.parent_user_id=$id OR a.parent2_user_id=$id)"; }
function is_own(array $u, array $a): bool { return in_array($u['id'], $u['role'] === 'athlete' ? [(int)$a['user_id']] : [(int)$a['parent_user_id'], (int)$a['parent2_user_id']], true); }
function is_family(array $u): bool { return in_array($u['role'], ['parent', 'athlete'], true); }

// ---- Bakılan branş ve erişilebilir gruplar ------------------------------------------

/** Kullanıcının ulaşabildiği branşlar: yöneticide lisansın tamamı, hocada gruplarının, velide çocuklarının, sporcuda kendi branşı. */
function user_sports(array $u): array {
    $lic = array_keys(license_sports($u['club_id']));
    if ($u['role'] === 'admin') return $lic;
    $sql = $u['role'] === 'coach' ? 'SELECT DISTINCT g.sport FROM coach_groups c JOIN club_groups g ON g.club_id=c.club_id AND g.id=c.group_id WHERE c.club_id=? AND c.user_id=?'
        : 'SELECT DISTINCT g.sport FROM athletes a JOIN club_groups g ON g.club_id=a.club_id AND g.id=a.group_id WHERE a.club_id=? AND ' . own_sql($u) . ' AND a.deleted_at IS NULL ORDER BY g.sport';
    return array_values(array_intersect($lic, q($sql, $u['role'] === 'coach' ? [$u['club_id'], $u['id']] : [$u['club_id']])->fetchAll(PDO::FETCH_COLUMN)));
}
/** Oturumda seçilen branş; seçilmemişse ya da yetkisi kalkmışsa kulübün ana branşı, o da yoksa ilk yetkili branş. */
function active_sport(array $u, ?string $chosen): string {
    $list = user_sports($u); $main = (string)q('SELECT sport FROM clubs WHERE id=?', [$u['club_id']])->fetchColumn();
    foreach ([(string)$chosen, $main] as $k) if (in_array($k, $list, true)) return $k;
    return $list[0] ?? (isset(SPORTS[$main]) ? $main : 'individual');
}
/** Bir grubun branş şablonu. */
function group_sport(array $u, int $groupId): array { return sport_template((string)q('SELECT sport FROM club_groups WHERE club_id=? AND id=?', [$u['club_id'], $groupId])->fetchColumn()); }
/** Kulübün sporcusu; branşının yetkisi yoksa ya da hoca o grupta değilse kapalıdır. */
function athlete_row(array $u, int $id): array { $a = club_row($u, 'athletes', $id); need_group($u, (int)$a['group_id']); return $a; }
