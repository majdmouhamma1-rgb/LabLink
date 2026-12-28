<?php
require __DIR__.'/bootstrap.php';
require __DIR__.'/rules.php';
if($_SERVER['REQUEST_METHOD']==='GET') reply(['service'=>'LabLink','version'=>2,'database'=>(bool)one('SELECT id FROM schedule_guard WHERE id=1')]);
$body=json_decode(file_get_contents('php://input'),true);
function field($key,$limit){
    global $body;
    $x=$body[$key]??null;
    check(is_string($x)&&trim($x)!==''&&strlen(trim($x))<=$limit,"Check $key (maximum $limit bytes).");
    return trim($x);
}
function number($key,$min=1,$max=4102444800){
    global $body;
    $x=$body[$key]??null;
    check(is_int($x)&&$x>=$min&&$x<=$max,"Check $key.");
    return $x;
}
$op=field('op',25);
require __DIR__.'/auth.php';
guard();
$now=time();
$catalog=rows('SELECT e.*,u.name attendant,b.name station,b.capacity,c.name category_name FROM equipment e JOIN labs b ON e.lab=b.id JOIN users u ON e.owner=u.id JOIN categories c ON e.category=c.id ORDER BY e.name');
$items=[];
foreach($catalog as $i){
    $i['windows']=rows('SELECT start_at,end_at FROM windows_open WHERE item=? ORDER BY start_at',$i['id']);
    $items[$i['id']]=$i;
}
$open=rows("SELECT l.*,e.lab FROM loans l JOIN equipment e ON l.item=e.id WHERE l.status IN ('reserved','active')");
foreach($open as $k=>$r) if($r['status']==='active'&&$r['end_at']<=$now) $open[$k]['end_at']=PHP_INT_MAX;
if($op==='home'){
    $filter=match($role){'student'=>"l.student=$uid",'attendant'=>"e.owner=$uid",'admin'=>'1=1'};
    $data=['me'=>$me,'labs'=>rows('SELECT * FROM labs'),'categories'=>rows('SELECT * FROM categories'),
      'items'=>array_values(array_filter($items,fn($i)=>$role!=='attendant'||$i['owner']==$uid)),
      'loans'=>rows("SELECT l.*,e.name,e.category,e.lab,b.name station,u.name borrower FROM loans l JOIN users u ON l.student=u.id JOIN equipment e ON e.id=l.item JOIN labs b ON b.id=e.lab WHERE $filter ORDER BY l.start_at DESC"),
      'alerts'=>rows("SELECT r.kind,r.due,e.name,l.id FROM reminders r JOIN loans l ON r.loan_id=l.id JOIN equipment e ON e.id=l.item WHERE r.uid=? AND r.due<=? AND l.status IN ('reserved','active') AND (r.kind='return' OR l.status='reserved') ORDER BY due DESC",$uid,$now)];
    if($role==='admin') $data['staff']=rows("SELECT id,name,email FROM users WHERE role='attendant'");
    reply($data);
}
if($op==='search'||$op==='book'){
    check($role==='student','Student access only.');
    $s=number('start_at',$now);$e=number('end_at',$s+1);$qty=number('qty',1,9999);
    $found=[];
    foreach($items as $i){
        $i['left']=remaining($i,$open,$uid,$s,$e);
        if($i['left']>=$qty) $found[$i['id']]=$i;
    }
    if($op==='search') reply(['items'=>array_values($found)]);
    $id=number('id');
    check(isset($found[$id]),'That slot is unavailable. Check your loans and search again.');
    run('INSERT INTO loans(student,item,start_at,end_at,qty) VALUES(?,?,?,?,?)',$uid,$id,$s,$e,$qty);
    $loan=$db->lastInsertId();
    foreach([$uid,$items[$id]['owner']] as $recipient)
        foreach(['pickup'=>$s,'return'=>$e] as $kind=>$at)
            run('INSERT INTO reminders(loan_id,uid,kind,due) VALUES(?,?,?,?)',$loan,$recipient,$kind,$at-3600);
    reply(['id'=>$loan]);
}
if($op==='save'){
    check($role==='attendant','Attendant access only.');
    $id=number('id',0); $stock=number('stock',0,9999);
    $windows=$body['windows']??null;
    check(is_array($windows)&&array_is_list($windows)&&validWindows($windows),'Windows overlap or have invalid dates.');
    if($id){
        check(($items[$id]['owner']??null)===$uid,'You do not manage this equipment.');
        $own=array_filter($open,fn($r)=>$r['item']==$id);
        check(peak($own,$now,PHP_INT_MAX)<=$stock,'Existing loans require more units.');
        foreach($own as $r){
            $original=one('SELECT end_at FROM loans WHERE id=?',$r['id']);
            check(fits($windows,$r['start_at'],$original['end_at']),'A loan needs its original time window.');
        }
        run('UPDATE equipment SET stock=?,specs=? WHERE id=?',$stock,field('specs',500),$id);
        run('DELETE FROM windows_open WHERE item=?',$id);
    }else{
        $lab=number('lab');$cat=number('category');
        check(one('SELECT id FROM labs WHERE id=?',$lab)&&one('SELECT id FROM categories WHERE id=?',$cat),'Select a lab and category.');
        run('INSERT INTO equipment(owner,category,lab,name,specs,stock) VALUES(?,?,?,?,?,?)',$uid,$cat,$lab,field('name',100),field('specs',500),$stock);
        $id=$db->lastInsertId();
    }
    foreach($windows as $w) run('INSERT INTO windows_open VALUES(?,?,?)',$id,$w['start_at'],$w['end_at']);
    reply();
}
$id=number('id');
$l=one('SELECT * FROM loans WHERE id=?',$id);
check($l,'Unknown loan.');
$manager=$role==='attendant'&&$items[$l['item']]['owner']===$uid;
$borrower=$role==='student'&&$uid===$l['student'];
if($op==='cancel'&&$borrower&&$l['status']==='reserved'){
    run("UPDATE loans SET status='cancelled' WHERE id=?",$id);
}elseif($op==='pickup'&&$manager&&$l['status']==='reserved'){
    check($l['start_at']<=$now&&$now<$l['end_at'],'Outside pickup time.');
    $others=array_filter($open,fn($r)=>$r['id']!=$id);
    check(remaining($items[$l['item']],$others,$l['student'],$now,$l['end_at'])>=$l['qty'],'Outstanding loans prevent pickup.');
    run("UPDATE loans SET status='active',picked_at=? WHERE id=?",$now,$id);
}elseif($op==='return'&&($manager||$borrower)&&$l['status']==='active'){
    run("UPDATE loans SET status='returned',returned_at=? WHERE id=?",$now,$id);
}else throw new ClientProblem('Action unavailable. Refresh the ledger.');
reply();
