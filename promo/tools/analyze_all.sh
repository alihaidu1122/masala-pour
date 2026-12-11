#!/bin/bash
# analyze_all.sh LOGDIR "v02:45" "v03:54" ...  — writes src/videos/data/vNN.json
cd "$(dirname "$0")/.."
LOGS=$1; shift
for pair in "$@"; do
  v=${pair%%:*}; l=${pair##*:}
  python3 tools/analyze.py $l public/clips/${v}_raw.mov $LOGS/run_$l.log > src/videos/data/$v.json
  python3 -c "
import json; d=json.load(open('src/videos/data/$v.json'))
print('$v L$l moves',d['moves'],'pours',len(d['pours']),'seals',len(d['seals']),'/',d['spices'],'win',d['win'],'first',d['pours'][:2],'events',len(d['events']))"
done
tools/write_index.sh
