<?php
require __DIR__.'/../api/rules.php';
$n=0;
function test($condition,$name){
    global $n;
    if(!$condition) throw new Exception("Failed $name");
    echo ++$n." passed: $name\n";
}
function window($s,$e){return ['start_at'=>$s,'end_at'=>$e];}
function loan($s,$e,$qty,$student=1,$item=1){return window($s,$e)+compact('qty','student','item')+['lab'=>1];}
$i=['id'=>1,'lab'=>1,'stock'=>3,'capacity'=>4,'windows'=>[window(10,90)]];
$a=loan(20,40,2);$b=loan(40,60,2,2);
test(validWindows([window(1,3),window(3,5)]),'adjacent windows');
test(!validWindows([window(1,4),window(3,5)]),'overlapping windows');
test(!validWindows([window(3,3)]),'empty interval');
test(remaining($i,[$a,$b],3,10,90)===1,'disjoint bookings use peak');
test(remaining($i,[$a],1,40,60)===3,'back-to-back loans');
test(remaining($i,[$a],1,39,60)===0,'one second overlap');
test(remaining($i,[loan(20,40,1,1,2)],1,20,35)===0,'same student across equipment');
test(remaining($i,[$a,loan(30,50,2,2,2)],3,30,35)===0,'shared bay full');
test(remaining($i,[loan(10,90,3)],2,20,30)===0,'last unit reserved');
test(remaining($i,[],1,9,50)===0,'outside hours');
test(!fits([window(10,39)],20,40),'edited window excludes reservation');
test(peak([$a,loan(30,60,1,2)],10,90)>2,'cannot reduce stock to two');
mt_srand(42);
for($case=0;$case<500;$case++){
    $r=[];$ticks=array_fill(0,100,0);
    for($j=0;$j<15;$j++){
        $s=mt_rand(0,98);$e=mt_rand($s+1,100);$q=mt_rand(1,5);
        $r[]=loan($s,$e,$q);
        for($k=$s;$k<$e;$k++) $ticks[$k]+=$q;
    }
    if(peak($r,20,70)!==max(array_slice($ticks,20,50))) throw new Exception("Peak mismatch $case");
}
echo "500 randomized peak comparisons passed\n";
