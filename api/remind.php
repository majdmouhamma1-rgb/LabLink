<?php
if(PHP_SAPI!=='cli'){http_response_code(404);exit;}
require __DIR__.'/bootstrap.php';
if(!one("SELECT GET_LOCK('lablink_mail',0) ok")['ok']) exit;
$jobs=rows("SELECT r.*,u.email,e.name,b.name station,l.start_at,l.end_at FROM reminders r
 JOIN loans l ON r.loan_id=l.id JOIN users u ON r.uid=u.id JOIN equipment e ON e.id=l.item
 JOIN labs b ON b.id=e.lab WHERE r.sent IS NULL AND r.due<=? AND r.due+3600>?
 AND ((r.kind='pickup' AND l.status='reserved') OR (r.kind='return' AND l.status IN ('reserved','active')))",time(),time());
foreach($jobs as $j){
    $at=(new DateTimeImmutable('@'.($j['due']+3600)))->setTimezone(new DateTimeZone('Asia/Beirut'))->format('d M Y H:i T');
    $text="Loan #{$j['loan_id']} • {$j['name']}\n{$j['station']}\nScheduled {$j['kind']} at $at.";
    if(sendMailTo($j['email'],'LabLink '.$j['kind'].' reminder',$text))
        run('UPDATE reminders SET sent=? WHERE loan_id=? AND uid=? AND kind=?',time(),$j['loan_id'],$j['uid'],$j['kind']);
}
