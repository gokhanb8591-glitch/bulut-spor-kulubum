<?php
declare(strict_types=1);
// Doğrulama e-postaları. config.php içinde 'mail' boşsa hostun kendi posta gönderimi (mail()) kullanılır;
// 'mail' => ['from'=>..., 'host'=>..., 'port'=>465, 'user'=>..., 'pass'=>...] yazılırsa SMTP ile gönderilir.

function mail_from(): string {
    $from = trim((string)(App::$config['mail']['from'] ?? ''));
    if ($from !== '' && filter_var($from, FILTER_VALIDATE_EMAIL)) return $from;
    // Alan adı istekteki başlıktan değil, sunucunun kendi ayarından gelir; yine de yalnız geçerli karakterler alınır.
    $host = preg_replace('/^www\./', '', strtolower((string)($_SERVER['SERVER_NAME'] ?? '')));
    return 'noreply@' . (preg_match('/^[a-z0-9.-]+\.[a-z]{2,}$/', $host) ? $host : 'localhost.localdomain');
}
/** Düz metin e-posta gönderir; gönderim kabul edildiyse true döner. */
function send_mail(string $to, string $subject, string $text, string $fromName = 'Bulut Spor Kulübüm'): bool {
    if (!filter_var($to, FILTER_VALIDATE_EMAIL) || preg_match('/[\r\n]/', $to)) return false;
    if (isset(App::$config['mail_test'])) return (bool)(App::$config['mail_test'])($to, $subject, $text); // Yalnız testler
    $enc = fn(string $s) => '=?UTF-8?B?' . base64_encode(mb_strcut(preg_replace('/[\r\n]+/', ' ', $s) ?? '', 0, 42)) . '?=';
    $from = mail_from();
    $head = ['From: ' . $enc($fromName) . " <$from>", 'MIME-Version: 1.0', 'Content-Type: text/plain; charset=UTF-8', 'Content-Transfer-Encoding: base64', 'Auto-Submitted: auto-generated'];
    $body = rtrim(chunk_split(base64_encode($text)));
    $c = (array)(App::$config['mail'] ?? []);
    try {
        if (!empty($c['host'])) { smtp_send($c, $from, $to, implode("\r\n", [...$head, "To: <$to>", 'Subject: ' . $enc($subject), 'Date: ' . date('r'), 'Message-ID: <' . bin2hex(random_bytes(12)) . strrchr($from, '@') . '>']) . "\r\n\r\n" . $body); return true; }
        return function_exists('mail') && @mail($to, $enc($subject), $body, implode("\r\n", $head), '-f' . escapeshellarg($from));
    } catch (Throwable $e) { error_log('[bulut-spor posta] ' . $e->getMessage()); return false; }
}
function smtp_send(array $c, string $from, string $to, string $message): void {
    $port = (int)($c['port'] ?? 465); $host = (string)$c['host'];
    $s = @stream_socket_client(($port === 465 ? 'ssl://' : 'tcp://') . "$host:$port", $no, $err, 10);
    if (!$s) throw new RuntimeException("SMTP bağlantısı kurulamadı: $err");
    stream_set_timeout($s, 15);
    $say = function (?string $line, int $want) use ($s): void {
        if ($line !== null) fwrite($s, $line . "\r\n");
        do { $r = fgets($s, 1024); if ($r === false) throw new RuntimeException('SMTP yanıt vermedi'); } while (isset($r[3]) && $r[3] === '-');
        if ((int)$r !== $want) throw new RuntimeException('SMTP yanıtı ' . (int)$r); // Sunucu metni gizli bilgi içerebilir, yazılmaz.
    };
    try {
        $me = substr((string)strrchr($from, '@'), 1);
        $say(null, 220); $say("EHLO $me", 250);
        if ($port !== 465) { $say('STARTTLS', 220); if (!stream_socket_enable_crypto($s, true, STREAM_CRYPTO_METHOD_TLS_CLIENT)) throw new RuntimeException('SMTP şifreli bağlantı kurulamadı'); $say("EHLO $me", 250); }
        if (!empty($c['user'])) { $say('AUTH LOGIN', 334); $say(base64_encode((string)$c['user']), 334); $say(base64_encode((string)$c['pass']), 235); }
        $say("MAIL FROM:<$from>", 250); $say("RCPT TO:<$to>", 250); $say('DATA', 354); $say($message . "\r\n.", 250);
        fwrite($s, "QUIT\r\n");
    } finally { fclose($s); }
}
