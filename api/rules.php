<?php
// Intervals include the start and exclude the end.
function fits(array $windows,int $s,int $e):bool {
    foreach($windows as $w) if($w['start_at']<=$s && $e<=$w['end_at']) return true;
    return false;
}
function validWindows(array $windows):bool {
    $last=0;
    foreach($windows as $w){
        if(!is_int($w['start_at']??null)||!is_int($w['end_at']??null)||
           $w['start_at']<$last||$w['end_at']<=$w['start_at']) return false;
        $last=$w['end_at'];
    }
    return true;
}
// Combine simultaneous starts and ends. Summing all intersecting loans
// would incorrectly count disjoint reservations as concurrent.
function peak(array $rows,int $s,int $e):int {
    $events=[];
    foreach($rows as $r){
        $a=max($s,$r['start_at']); $b=min($e,$r['end_at']);
        if($a>=$b) continue;
        $events[$a]=($events[$a]??0)+$r['qty'];
        $events[$b]=($events[$b]??0)-$r['qty'];
    }
    ksort($events,SORT_NUMERIC); $used=$max=0;
    foreach($events as $delta) $max=max($max,$used+=$delta);
    return $max;
}
function remaining($item,$rows,$student,$s,$e){
    if(!fits($item['windows'],$s,$e)) return 0;
    $same=$lab=[];
    foreach($rows as $r){
        if($student==$r['student'] && $r['start_at']<$e && $s<$r['end_at']) return 0;
        if($item['id']==$r['item']) $same[]=$r;
        if($item['lab']==$r['lab']) $lab[]=$r;
    }
    return max(0,min($item['stock']-peak($same,$s,$e),$item['capacity']-peak($lab,$s,$e)));
}
