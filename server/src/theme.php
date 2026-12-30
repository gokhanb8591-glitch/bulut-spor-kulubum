<?php
declare(strict_types=1);
// Kulübün görünümü: renkler yüklenen logodan çıkarılır; yönetici uygulamanın orijinal rengine dönebilir.

const ORIGINAL_COLORS = ['#167BB2', '#121F3C'];

/** Renk tonu (0-360), doygunluk ve açıklık (0-1). */
function rgb_hsl(int $r, int $g, int $b): array {
    $r /= 255; $g /= 255; $b /= 255;
    $max = max($r, $g, $b); $min = min($r, $g, $b); $d = $max - $min; $l = ($max + $min) / 2;
    if ($d < 0.00001) return [0.0, 0.0, $l];
    $s = $d / (1 - abs(2 * $l - 1));
    $h = $max == $r ? fmod(($g - $b) / $d + 6, 6) : ($max == $g ? ($b - $r) / $d + 2 : ($r - $g) / $d + 4);
    return [$h * 60, min(1.0, $s), $l];
}

/** $b, $a renginin beyazla karışımı mı? */
function is_tint(string $a, string $b): bool {
    $x = sscanf($a, '#%02x%02x%02x'); $y = sscanf($b, '#%02x%02x%02x');
    $t = (array_sum($y) - array_sum($x)) / max(1, 765 - array_sum($x));
    if ($t <= 0) return false;
    foreach ($x as $i => $v) if (abs($v + (255 - $v) * $t - $y[$i]) > 16) return false;
    return true;
}

/**
 * Logonun baskın renkleri; en çok iki renk döner, çıkmazsa boş dizi.
 * Saydam ve beyaz zemin sayılmaz. Ana renk, üstünde beyaz yazı okunabilecek kadar koyu olanlardan seçilir;
 * yalnız açık renkler varsa en koyusu ana renk olur (uygulama gerektiği kadar koyulaştırır).
 */
function logo_colors(string $bytes): array {
    if (!function_exists('imagecreatefromstring')) return [];
    $src = @imagecreatefromstring($bytes);
    if (!$src) return [];
    $n = 96; $im = imagecreatetruecolor($n, $n);
    imagealphablending($im, false); imagesavealpha($im, true);
    imagefill($im, 0, 0, imagecolorallocatealpha($im, 255, 255, 255, 127));
    imagecopyresampled($im, $src, 0, 0, 0, 0, $n, $n, imagesx($src), imagesy($src));
    $bins = []; $dark = 0; $used = 0;
    for ($y = 0; $y < $n; $y++) for ($x = 0; $x < $n; $x++) {
        $c = imagecolorat($im, $x, $y);
        if ((($c >> 24) & 127) > 40) continue;
        $r = ($c >> 16) & 255; $g = ($c >> 8) & 255; $b = $c & 255;
        [$h, $s, $l] = rgb_hsl($r, $g, $b);
        if ($l > 0.93) continue;
        $used++;
        if ($l < 0.12 || ($s < 0.18 && $l < 0.35)) { $dark++; continue; }
        if ($s < 0.25) continue;
        // 24 derecelik ton dilimleri; koyu ve açık tonlar ayrı sayılır (ör. lacivert ile açık mavi).
        $k = (int)floor(fmod($h + 12, 360) / 24) . ($l < 0.33 ? 'k' : 'a');
        $bins[$k] ??= [0, 0, 0, 0];
        $bins[$k][0]++; $bins[$k][1] += $r; $bins[$k][2] += $g; $bins[$k][3] += $b;
    }
    if ($used < 40) return [];
    $list = [];
    foreach ($bins as [$count, $r, $g, $b]) {
        if ($count < $used * 0.04) continue;
        $rgb = [(int)round($r / $count), (int)round($g / $count), (int)round($b / $count)];
        $lum = (0.2126 * ($rgb[0] / 255) ** 2.2) + (0.7152 * ($rgb[1] / 255) ** 2.2) + (0.0722 * ($rgb[2] / 255) ** 2.2);
        $list[] = ['hex' => sprintf('#%02X%02X%02X', ...$rgb), 'n' => $count, 'lum' => $lum];
    }
    if ($dark >= $used * 0.04) $list[] = ['hex' => '#222222', 'n' => $dark * 0.35, 'lum' => 0.015];
    if (!$list) return [];
    usort($list, fn($a, $b) => $b['n'] <=> $a['n']);
    $main = null;
    foreach ($list as $x) if ($x['lum'] <= 0.38 && $x['n'] >= $list[0]['n'] * 0.2) { $main = $x; break; }
    // Yalnız açık renkler varsa en koyusu: sarı turuncu logoda turuncu.
    if (!$main) {
        $genis = array_values(array_filter($list, fn($x) => $x['n'] >= $list[0]['n'] * 0.2));
        usort($genis, fn($a, $b) => $a['lum'] <=> $b['lum']); $main = $genis[0];
    }
    $out = [$main['hex']];
    foreach ($list as $x) {
        if ($x['hex'] === $main['hex'] || abs($x['lum'] - $main['lum']) <= 0.08) continue;
        // Ana rengin beyaza karışmış tonu çoğunlukla kenar yumuşatmasıdır; alanı büyük değilse renk sayılmaz.
        if (is_tint($main['hex'], $x['hex']) && $x['n'] < $used * 0.25) continue;
        $out[] = $x['hex']; break;
    }
    return $out;
}

/** İkinci renk yoksa vurgu beyazdır. */
function set_logo_theme(int|string $clubId, array $colors): void {
    q('UPDATE clubs SET color_primary=?,color_secondary=? WHERE id=?', [$colors[0], $colors[1] ?? '#FFFFFF', $clubId]);
}

/** mode: "logo" logonun renkleri, "original" uygulamanın orijinal rengi, "sport" branşın renkleri, "custom" elle seçilen renkler. */
function r_club_theme(array $u, array $b): array {
    need_role($u, 'admin');
    $mode = (string)($b['mode'] ?? '');
    if ($mode === 'original') {
        q('UPDATE clubs SET color_primary=?,color_secondary=? WHERE id=?', [...ORIGINAL_COLORS, $u['club_id']]);
    } elseif ($mode === 'sport') {
        set_logo_theme($u['club_id'], club_sport($u)['colors']);
    } elseif ($mode === 'logo') {
        $club = q('SELECT logo_path,logo_colors FROM clubs WHERE id=?', [$u['club_id']])->fetch();
        $colors = array_filter(explode(',', (string)$club['logo_colors']));
        // Logosunu bu özellikten önce yüklemiş kulüp.
        if (!$colors && $club['logo_path']) {
            $file = photo_response($u, (string)$club['logo_path'])['__file'] ?? '';
            $colors = is_file($file) ? logo_colors((string)file_get_contents($file)) : [];
            q('UPDATE clubs SET logo_colors=? WHERE id=?', [implode(',', $colors), $u['club_id']]);
        }
        if (!$colors) fail($club['logo_path'] ? 'Logodan renk çıkarılamadı.' : 'Önce kulüp logosunu yükleyin.');
        set_logo_theme($u['club_id'], array_values($colors));
    } elseif ($mode === 'custom') {
        $c = [(string)($b['color_primary'] ?? ''), (string)($b['color_secondary'] ?? '')];
        foreach ($c as $x) if (!preg_match('/^#[0-9A-Fa-f]{6}$/', $x)) fail('Renk #RRGGBB biçiminde olmalı.');
        q('UPDATE clubs SET color_primary=?,color_secondary=? WHERE id=?', [...$c, $u['club_id']]);
    } else fail('Görünüm seçimi geçersiz.');
    audit($u, 'club.theme', 'club', $u['club_id']);
    return r_me($u);
}
