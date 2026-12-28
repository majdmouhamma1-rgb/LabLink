<?php
// Upload beside bootstrap.php. Configure cron_key in the private config outside public_html.
declare(strict_types=1);
ini_set('display_errors','0');
header('Cache-Control: no-store');
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    http_response_code(405);
    header('Allow: POST');
    exit;
}
$settings = require dirname(__DIR__,2).'/lablink-private.php';
$secret = $settings['cron_key'] ?? '';
if (!is_string($secret) || strlen($secret)<32 ||
    !hash_equals($secret, $_SERVER['HTTP_X_LABLINK_KEY'] ?? '')) {
    http_response_code(403);
    exit;
}
require __DIR__.'/bootstrap.php';
if (!one("SELECT GET_LOCK('lablink_mail',0) ok")['ok']) {
    http_response_code(503);
    reply(['busy'=>true]);
}
$now = time();
$jobs = rows("SELECT r.*, u.email, e.name, b.name station
 FROM reminders r JOIN loans l ON r.loan_id=l.id
 JOIN users u ON r.uid=u.id JOIN equipment e ON e.id=l.item
 JOIN labs b ON b.id=e.lab
 WHERE r.sent IS NULL AND r.due<=? AND r.due+3600>?
 AND ((r.kind='pickup' AND l.status='reserved')
 OR (r.kind='return' AND l.status IN ('reserved','active')))
 ORDER BY r.due LIMIT 20", $now, $now);
$accepted = $failed = 0;
foreach ($jobs as $j) {
    $at = (new DateTimeImmutable('@'.($j['due']+3600)))
        ->setTimezone(new DateTimeZone('Asia/Beirut'))->format('d M Y H:i T');
    $text = "Loan #{$j['loan_id']} • {$j['name']}\n{$j['station']}\nScheduled {$j['kind']} at $at.";
    if (!sendMailTo($j['email'], 'LabLink '.$j['kind'].' reminder', $text)) {
        $failed++;
        continue;
    }
    run('UPDATE reminders SET sent=? WHERE loan_id=? AND uid=? AND kind=?',
        time(), $j['loan_id'], $j['uid'], $j['kind']);
    $accepted++;
}
if ($failed) http_response_code(502);
reply(['accepted'=>$accepted,'failed'=>$failed]);
