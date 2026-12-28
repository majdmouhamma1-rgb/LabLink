<?php
// Run from the hosting shell. Keep next to lablink-private.php.
if(PHP_SAPI!=='cli') exit;
foreach(['pdo_mysql','gd','openssl'] as $ext){
    if(!extension_loaded($ext)) exit("Missing $ext\n");
}
if(!function_exists('mail')) exit("PHP mail is disabled\n");
$c=require __DIR__.'/lablink-private.php';
$db=new PDO($c['dsn'],$c['user'],$c['pass'],[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION]);
echo "Database ".$db->query('SELECT VERSION()')->fetchColumn()."\n";
foreach(['users','equipment','categories','labs','windows_open','loans','sessions','challenges','verification','reminders','schedule_guard'] as $t){
    echo "$t rows: ".$db->query("SELECT COUNT(*) FROM $t")->fetchColumn()."\n";
}
echo "Verify delivery by registering through the app.\n";
