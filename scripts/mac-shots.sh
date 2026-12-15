#!/bin/bash
# Pictures of every Mac screen: scripts/mac-shots.sh <Flamingo.app> <out folder>. Fails if a screen can't be drawn.
# FRONT=1 brings each window to the front, so it's drawn as the active one; only for a Mac nobody is using.
# The app is sandboxed, so each picture is saved in its own temporary folder and copied out.
set -u
BIN="$1/Contents/MacOS/Flamingo"; OUT=$2; FAIL=0
mkdir -p "$OUT"
shot() {
  local name=$1; shift
  for t in Light Dark; do
    local file="mac-$name-$(echo $t | tr A-Z a-z).png" line
    line=$("$BIN" -qa$t ${FRONT:+-qaFront} -qaShot "$file" "$@" 2>/dev/null | grep "^QA ")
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
shot shops-on -qaShops -qaZoom 720,640,4
shot layers -qaRoute layers
shot left -qaSide left -qaVisited
shot story -qaSide story -qaVisited
shot settings -qaSettings
exit $FAIL
