<?php
if($op==='captcha'){
    foreach(['challenges','sessions','verification'] as $table) run("DELETE FROM $table WHERE expires<=?",time());
    $id=bin2hex(random_bytes(16)); $answer='';
    $im=imagecreatetruecolor(126,36);
    imagefill($im,0,0,imagecolorallocate($im,229,247,240));
    $ink=imagecolorallocate($im,19,43,58); $noise=imagecolorallocate($im,135,187,174);
    for($i=0;$i<9;$i++) imageline($im,0,random_int(0,35),125,random_int(0,35),$noise);
    for($i=0;$i<6;$i++){
        $c='23456789ABCDEFGHJKLMNPQRSTUVWXYZ'[random_int(0,31)];
        $answer.=$c; imagestring($im,5,7+19*$i,random_int(2,17),$c,$ink);
    }
    ob_start();imagepng($im);$png=ob_get_clean();
    run('INSERT INTO challenges VALUES(?,?,?)',$id,password_hash($answer,PASSWORD_DEFAULT),time()+300);
    reply(['challenge'=>$id,'image'=>base64_encode($png)]);
}
if(in_array($op,['login','send','register'],true)){
    $id=field('challenge',32);
    $cap=one('SELECT * FROM challenges WHERE id=? AND expires>?',$id,time());
    check($cap && run('DELETE FROM challenges WHERE id=?',$id)->rowCount() &&
        password_verify(strtoupper(field('answer',10)),$cap['answer']),'Incorrect or expired image code.');
    $email=strtolower(field('email',190));
    check(filter_var($email,FILTER_VALIDATE_EMAIL),'Enter a valid email address.');
    $user=one('SELECT * FROM users WHERE email=?',$email);
    if($op==='send'){
        check(!$user,'Already registered. Sign in.');
        $code=(string)random_int(100000,999999);
        $db->beginTransaction();
        $old=one('SELECT * FROM verification WHERE email=? FOR UPDATE',$email);
        check(!$old||$old['expires']<=time()+540,'Wait a minute before requesting another code.');
        run('REPLACE INTO verification VALUES(?,?,?,0)',$email,password_hash($code,PASSWORD_DEFAULT),time()+600);
        check(sendMailTo($email,'LabLink verification',"Your code is $code. It expires in 10 minutes."),'Email delivery failed. Contact the lab.');
        reply();
    }
    $pw=$body['password']??'';
    check(is_string($pw)&&strlen($pw)>=8&&strlen($pw)<=72,'Password must be 8 to 72 bytes.');
    if($op==='register'){
        check(!$user,'Already registered.');
        $name=field('name',70); $code=field('code',6);
        $db->beginTransaction();
        $verify=one('SELECT * FROM verification WHERE email=? AND expires>? AND attempts<5 FOR UPDATE',$email,time());
        check($verify,'Request a new email code.');
        if(!password_verify($code,$verify['code_hash'])){
            run('UPDATE verification SET attempts=attempts+1 WHERE email=?',$email);
            $db->commit();throw new ClientProblem('Invalid email code.');
        }
        run('DELETE FROM verification WHERE email=?',$email);
        run('INSERT INTO users(name,email,password_hash) VALUES(?,?,?)',$name,$email,password_hash($pw,PASSWORD_DEFAULT));
        $uid=$db->lastInsertId();
    }else{
        check($user&&password_verify($pw,$user['password_hash']),'Incorrect email or password.');
        $uid=$user['id'];
    }
    $token=bin2hex(random_bytes(32));
    run('INSERT INTO sessions VALUES(?,?,?)',hash('sha256',$token),$uid,time()+86400);
    reply(['token'=>$token]);
}
$digest=hash('sha256',field('token',64));
$me=one('SELECT u.id,u.name,u.role,s.expires FROM sessions s JOIN users u ON u.id=s.uid WHERE s.digest=? AND s.expires>?',$digest,time());
check($me,'Session expired');
if($op==='logout'){run('DELETE FROM sessions WHERE digest=?',$digest);reply();}
$uid=$me['id']; $role=$me['role'];
