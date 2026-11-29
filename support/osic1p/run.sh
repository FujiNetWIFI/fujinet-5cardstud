#!/usr/bin/env bash
# run.sh SCENARIO DISK.65d [--show] [--async] [--layout 24|48]
#
# A live game of the C1P port: a private 5 Card Stud server and a private
# fujinet-pc (never the production server), MAME's c1pfn -- the Challenger 1P
# with the FujiNet card -- booting DISK from drive A, and the scenario's steps
# (support/osic1p/scenarios/*.steps, the card's c1ptext.lua format) driving it.
# The program on DISK has to be built with ENDPOINT=http://127.0.0.1:$CS_PORT/
# (make osic1p-rig does): it talks to whatever server it was built for.
#
# Header lines of a scenario:
#   ; timeout <seconds>      wall clock for the whole run (default 180)
#   ; ram <4K|8K>            the 600 board's own RAM (default 8K)
#   ; clock 2                the 1.97 MHz speed-up
#   ; realtime               run at real speed
#   ; name <NAME>            the player's name appkey (default RIG)
#   ; prefs <N>              the card's saved screen settings: 1 = 48x12, 2 = 630 color, 3 = both
#   ; table <ID>             start at this table (the server's ai2 ai4 ai6, or dev1-dev8 with that
#                            many bots) instead of the table list
# Output: build/osic1p/run/<scenario>/: mame.log (the dumps, a SNAP line per
# picture), snap/c1pfn/NNNN.png, server.log, fn.log.
#
#   OSI_CARD=~/Workspace/fn-osic1p/pico/osic1p   the card's tree (c1ptext.lua, fnmount.py)
#   MAME=~/Workspace/mame-osi  ROMS=~/Workspace/mame/roms  FNPC_DIST=~/Workspace/fnpc-osic1p
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
OSI_CARD=${OSI_CARD:-$HOME/Workspace/fn-osic1p/pico/osic1p}
MAME=${MAME:-$HOME/Workspace/mame-osi}
ROMS=${ROMS:-$HOME/Workspace/mame/roms}
FNPC_DIST=${FNPC_DIST:-$HOME/Workspace/fnpc-osic1p}
SERVER_SRC=${SERVER_SRC:-$HOME/Workspace/servers/fujinet-game-system/5cardstud/server}
CS_PORT=${CS_PORT:-8097}
BOIP=${BOIP:-1963}
WEB=$((BOIP + 6100))

SCEN=${1:?usage: run.sh SCENARIO DISK.65d [--show] [--async]}
DISK=${2:?usage: run.sh SCENARIO DISK.65d [--show] [--async]}
shift 2
SHOW=
unset FUJINET_ASYNC
while [ $# -gt 0 ]; do
    case $1 in
    --show) SHOW=1 ;;
    --async) export FUJINET_ASYNC=1 ;;
    *) echo "run.sh: unknown option $1" >&2; exit 2 ;;
    esac
    shift
done
[ -f "$SCEN" ] || SCEN=$HERE/scenarios/${SCEN%.steps}.steps
[ -f "$SCEN" ] || { echo "run.sh: no scenario $1" >&2; exit 2; }
[ -f "$DISK" ] || { echo "run.sh: no disk $DISK" >&2; exit 2; }
NAME=$(basename "$SCEN" .steps)
OUT=$REPO/build/osic1p/run/$NAME
rm -rf "$OUT"
mkdir -p "$OUT/snap"

TIMEOUT=180; RAM=8K; CLOCK=0; THROTTLE=-nothrottle; PLAYER=RIG; TABLE=; PREFS=0
while read -r semi key rest; do
    [ "$semi" = ";" ] || continue
    case $key in
    timeout) TIMEOUT=$rest ;;
    ram) RAM=$rest ;;
    clock) [ "$rest" = 2 ] && CLOCK=1 ;;
    realtime) THROTTLE=-throttle ;;
    name) PLAYER=$rest ;;
    table) TABLE=$rest ;;
    prefs) PREFS=$rest ;;
    esac
done < "$SCEN"

# The disk has to talk to this rig's server, never the live one
if ! grep -aq "http://127.0.0.1:$CS_PORT/" "$DISK" ; then
    echo "run.sh: $DISK isn't built for http://127.0.0.1:$CS_PORT/ (make osic1p-rig)" >&2
    exit 1
fi

pids=()
cleanup() {
    for p in "${pids[@]}"; do kill "$p" 2>/dev/null && wait "$p" 2>/dev/null || true; done
}
trap cleanup EXIT

for port in "$CS_PORT" "$BOIP" "$WEB"; do
    if ss -ltn | grep -q ":$port "; then echo "run.sh: port $port is taken" >&2; exit 1; fi
done

( cd "$SERVER_SRC" && go build -o "$OUT/csserver" . )
( cd "$OUT" && PORT=$CS_PORT exec ./csserver ) > "$OUT/server.log" 2>&1 &
pids+=($!)

# A copy of the card's fujinet-pc, its BoIP port moved, its name appkey seeded
FN=$OUT/fn
mkdir -p "$FN"
cp -a "$FNPC_DIST/data" "$FNPC_DIST/fnconfig.ini" "$FN"/
ln -s "$FNPC_DIST/fujinet" "$FN/fujinet"
# CONFIG, which the card remounts as drive A when the game quits (its flash file). The
# fujinet-pc builds of the card's first bring-up don't know the name yet, so quitting
# can't be run to the end here: it stops at the ROM's D/C/W/M prompt.
[ -f "$OSI_CARD/build/client/autorun.65d" ] && cp "$OSI_CARD/build/client/autorun.65d" "$FN/data/autorun.65d"
mkdir -p "$FN/SD/FujiNet" "$FN/SD/run"
python3 -I - "$FN/fnconfig.ini" "$BOIP" <<'PY'
import re, sys
s = open(sys.argv[1]).read()
s = re.sub(r"(\[BOIP\][^\[]*?\bport=)\d*", r"\g<1>" + sys.argv[2], s, flags=re.S)
s = re.sub(r"(\[BOIP\][^\[]*?\benabled=)\d*", r"\g<1>1", s, flags=re.S)
open(sys.argv[1], "w").write(s)
PY
printf '%s' "$PLAYER" > "$FN/SD/FujiNet/00010100.key"
( cd "$FN" && exec ./fujinet -u "http://127.0.0.1:$WEB" -c fnconfig.ini -s SD ) > "$OUT/fn.log" 2>&1 &
pids+=($!)
for _ in $(seq 50); do
    ss -ltn | grep -q ":$BOIP " && ss -ltn | grep -q ":$CS_PORT " && break
    sleep 0.2
done
ss -ltn | grep -q ":$BOIP " || { echo "run.sh: no BoIP listener on $BOIP" >&2; exit 1; }
ss -ltn | grep -q ":$CS_PORT " || { echo "run.sh: no server on $CS_PORT" >&2; exit 1; }

# the lobby's server appkey: the table to sit at, which skips the table list
[ -n "$TABLE" ] && printf 'http://127.0.0.1:%s/?table=%s' "$CS_PORT" "$TABLE" > "$FN/SD/FujiNet/00010101.key"

cp "$DISK" "$FN/SD/run/game.65d"
FUJINET_TCP=127.0.0.1:$BOIP python3 -I "$OSI_CARD/../common/tools/fnmount.py" --clear \
    "0=/run/game.65d:rw" > "$OUT/mount.log"

# the card's settings live in MAME's nvram: all its switches saved, then the prefs
mkdir -p "$OUT/nvram/c1pfn"
printf "$(printf '\\x0f\\x%02x' "$PREFS")" > "$OUT/nvram/c1pfn/fujinet"

STEPS=$OUT/steps
{
    echo 'config :fujinet:SWITCHES "FujiNet 24K RAM" 1'
    echo 'config :fujinet:SWITCHES "FujiNet floppy" 2'
    echo "config :CLOCK \"CPU clock\" $CLOCK"
    cat "$SCEN"
} > "$STEPS"

export FUJINET_TCP=127.0.0.1:$BOIP
export C1P_TEXT_LUA=$OSI_CARD/emu/c1ptext.lua
if [ -n "$SHOW" ]; then
    C1P_KEEP=1 C1P_STEPS=$STEPS "$MAME/osi" c1pfn -rompath "$ROMS" -skip_gameinfo -window \
        -ram "${RAM,,}" -autoboot_script "$HERE/shots.lua" -snapshot_directory "$OUT/snap" \
        -cfg_directory "$OUT/cfg" -nvram_directory "$OUT/nvram" 2>&1 | tee "$OUT/mame.log" || true
    exit 0
fi
C1P_STEPS=$STEPS timeout -s KILL "$TIMEOUT" "$MAME/osi" c1pfn -rompath "$ROMS" -skip_gameinfo \
    -video none -sound none -ram "${RAM,,}" "$THROTTLE" -autoboot_script "$HERE/shots.lua" \
    -snapshot_directory "$OUT/snap" -cfg_directory "$OUT/cfg" -nvram_directory "$OUT/nvram" \
    > "$OUT/mame.log" 2>&1 || true

if grep -q "^VERDICT PASS" "$OUT/mame.log"; then
    echo "$NAME: PASS"
    exit 0
fi
echo "$NAME: FAIL ($(grep '^VERDICT' "$OUT/mame.log" || echo 'no verdict'); see $OUT/mame.log)"
exit 1
