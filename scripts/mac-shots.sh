#!/bin/bash
# Pictures of every Mac screen: scripts/mac-shots.sh <Flamingo.app> <out folder>. Fails if a screen can't be drawn.
# THEMES=Light or Dark takes half of them. FRONT=1 brings each window to the front, so it's drawn as the active one; only for a Mac nobody is using.
# The app is sandboxed, so each picture is saved in its own temporary folder and copied out.
set -u
BIN="$1/Contents/MacOS/Flamingo"; OUT=$2; FAIL=0
mkdir -p "$OUT"; LOG=$(mktemp)
shot() {
  local name=$1; shift
  for t in ${THEMES:-Light Dark}; do
    local file="mac-$name-$(echo $t | tr A-Z a-z).png" line
    # a frozen app fails after 40 seconds, and leaves a note of where it was stuck
    "$BIN" -qa$t ${FRONT:+-qaFront} -qaShot "$file" "$@" > "$LOG" 2>/dev/null & local pid=$!
    for _ in {1..80}; do kill -0 $pid 2>/dev/null || break; sleep 0.5; done
    if kill -0 $pid 2>/dev/null; then sample $pid 3 -file "$OUT/stuck-$name.txt" > /dev/null 2>&1; kill -9 $pid; echo "QA FAIL $file: frozen"; FAIL=1; wait $pid 2>/dev/null; continue; fi
    line=$(grep "^QA " "$LOG")
    echo "${line:-QA FAIL $file: no answer}"
    case "$line" in "QA PASS "*) cp "${line#QA PASS }" "$OUT/" ;; *) FAIL=1 ;; esac
  done
}
shot map
shot hint -qaHint
shot region -qaSide region/vice-city
shot streets -qaZoom 866,612,5
shot place -qaRoute place/shore-court-garage -qaVisited
shot robberies -qaSide cat/robbery -qaVisited
shot search -qaRoute search
shot route -qaRoute trip/ambrosia
shot finds -qaRoute collectible/cocaine-flamingos
shot find -qaRoute place/fl:003
shot shops -qaSide cat/service
shot gas -qaRoute layer/gas
shot todo -qaSide cat/todo
shot hideouts -qaRoute layer/hideout
shot shops-on -qaZoom 720,640,4 -qaShops   # in this order: macOS pairs up the arguments, and opens one left over as a file
shot layers -qaRoute layers
shot left -qaSide left -qaVisited
shot hundred -qaSide hundred -qaVisited
shot story -qaSide story -qaVisited
shot settings -qaSettings
exit $FAIL
