# plans.sh inflow seed "plans" "places": one run after another; call it twice at most at a time
cd "$(dirname "$0")/.."
for p in $3; do for l in $4; do t="p$1_$2_${p}_$l"; led=1; [ $p = none ] && led=0
TIMEOUT=110 sh tools/run_windowed.sh _scratch/$t.log res://scenes/trial.tscn -- --test=plans --plan=$p --led=$led --fixed=0.0333 --rate=3 --secs=200 --las=$l --seed=$2 --inflow=$1 --tag=$t >/dev/null 2>&1; done; done
