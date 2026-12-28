# b2.sh prefix seed
cd "$(dirname "$0")/.."
lane(){ for j in $1; do TIMEOUT=110 sh tools/run_windowed.sh _scratch/$P${j%%:*}_${j##*:}.log res://scenes/trial.tscn -- --test=trial --fixed=0.0333 --rate=3 --secs=200 --las=${j%%:*} --led=${j##*:} --seed=$S $X >/dev/null 2>&1; done; }
P=$1; S=$2; X=$3; A=""; B=""; for l in -44,-180 -22,-180 0,-180 22,-180 44,-180 -30,-150; do A="$A $l:1 $l:0"; done; for l in 0,-150 30,-150 -40,-118 -13,-118 0,-118 40,-118; do B="$B $l:1 $l:0"; done
lane "$A" & sleep 7; lane "$B" & wait
