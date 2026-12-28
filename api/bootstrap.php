<?php
declare(strict_types=1);
ini_set('display_errors','0');
date_default_timezone_set('UTC');
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');
class ClientProblem extends Exception {}
function check($ok,$message){if(!$ok) throw new ClientProblem($message);}
function reply($data=[]){
    global $db;
    if(isset($db)&&$db->inTransaction()) $db->commit();
    echo json_encode(['data'=>$data],JSON_THROW_ON_ERROR); exit;
}
set_exception_handler(function(Throwable $e){
    global $db;
    if(isset($db)&&$db->inTransaction()) $db->rollBack();
    $known=$e instanceof ClientProblem;
    if(!$known) error_log((string)$e);
    http_response_code($known?422:500);
    echo json_encode(['error'=>$known?$e->getMessage():'Server error. Check the hosting log.']); exit(1);
});
$config=require dirname(__DIR__,2).'/lablink-private.php';
$db=new PDO($config['dsn'],$config['user'],$config['pass'],[
 PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC,
 PDO::ATTR_EMULATE_PREPARES=>false]);
function run($sql,...$args){global $db;$q=$db->prepare($sql);$q->execute($args);return $q;}
function one($sql,...$args){return run($sql,...$args)->fetch();}
function rows($sql,...$args){return run($sql,...$args)->fetchAll();}
function sendMailTo($to,$subject,$body){
    global $config;
    return mail($to,$subject,$body,['From'=>$config['from'],'Content-Type'=>'text/plain; charset=UTF-8']);
}
function guard(){
    global $db;
    $db->beginTransaction();
    check(one('SELECT id FROM schedule_guard WHERE id=1 FOR UPDATE'),'Missing scheduling lock.');
    run("UPDATE loans SET status='missed' WHERE status='reserved' AND end_at<=?",time());
}
