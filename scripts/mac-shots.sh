#!/bin/bash
# Pictures of every Mac screen: scripts/mac-shots.sh <Flamingo.app> <out folder>. Fails if a screen can't be drawn.
# The app is sandboxed, so each picture is saved in its own temporary folder and copied out.
set -u
BIN="$1/Contents/MacOS/Flamingo"; OUT=$2; FAIL=0
mkdir -p "$OUT"
shot() {
  local name=$1; shift
  for t in Light Dark; do
    local file="mac-$name-$(echo $t | tr A-Z a-z).png" line
    line=$("$BIN" -qa$t -qaShot "$file" "$@" 2>/dev/null | grep "^QA ")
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
shot layers -qaRoute layers
shot left -qaSide left -qaVisited
shot story -qaSide story -qaVisited
shot settings -qaSettings
exit $FAIL
