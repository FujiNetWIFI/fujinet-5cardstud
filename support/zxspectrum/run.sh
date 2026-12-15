#!/usr/bin/env bash
# run.sh SCENARIO TAP [--show] [--model DRIVER]
#
# A live game of the ZX Spectrum port: a private 5 Card Stud server and a private
# fujinet-pc (never the production server), MAME's Spectrum with the FujiNet card in
# its expansion slot, TAP in slot 1, and the scenario's steps (support/zxspectrum/
# scenarios/*.steps, the card's zxtext.lua format) driving it. The tape has to be built
# for http://127.0.0.1:$CS_PORT/, as make zxspectrum-rig builds build/zxspectrum/
# fcs-rig.tap: it talks to whatever server it was built for.
#
# Header lines of a scenario:
#   ; timeout <seconds>      wall clock for the whole run (default 180)
#   ; model <DRIVER>         spectrum (default), spec128, specpls2, specpl2a, specpls3
#   ; realtime               run at real speed (bots move in wall time)
#   ; name <NAME>            the player's name appkey (default Rig; "-" for none)
#   ; table <ID>             start at this table (the server's ai2 ai4 ai6, or dev1-dev8
#                            with that many bots) instead of the table list
#   ; wav                    record the sound to sound.wav
# Output: build/zxspectrum/run/<scenario>/: mame.log (dumps, a SNAP line per picture),
# snap/<driver>/NNNN.png, server.log, fn.log; a run with --model is <scenario>-<driver>.
#
#   ZX_CARD=~/Workspace/fn-zx/pico/zxspectrum   the card's tree (zxtext.lua, fnmount.py)
#   MAME=~/Workspace/mame-zx-5cs  ROMS=~/Workspace/mame/roms  FNPC=~/Workspace/fnpc-zx
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
ZX_CARD=${ZX_CARD:-$HOME/Workspace/fn-zx/pico/zxspectrum}
MAME=${MAME:-$HOME/Workspace/mame-zx-5cs}
ROMS=${ROMS:-$HOME/Workspace/mame/roms}
FNPC=${FNPC:-$HOME/Workspace/fnpc-zx}
SERVER_SRC=${SERVER_SRC:-$HOME/Workspace/servers/fujinet-game-system/5cardstud/server}
CS_PORT=${CS_PORT:-8097}
BOIP=${BOIP:-1956}
WEB=${WEB:-8076}

usage="usage: run.sh SCENARIO TAP [--show] [--model DRIVER]"
SCEN=${1:?$usage}
TAP=${2:?$usage}
shift 2
SHOW= MODEL_ARG=
while [ $# -gt 0 ]; do
    case $1 in
    --show) SHOW=1 ;;
    --model) MODEL_ARG=$2; shift ;;
    *) echo "run.sh: unknown option $1" >&2; exit 2 ;;
    esac
    shift
done
[ -f "$SCEN" ] || SCEN=$HERE/scenarios/${SCEN%.steps}.steps
[ -f "$SCEN" ] || { echo "run.sh: no scenario $1" >&2; exit 2; }
[ -f "$TAP" ] || { echo "run.sh: no tape $TAP" >&2; exit 2; }
TAP=$(cd "$(dirname "$TAP")" && pwd)/$(basename "$TAP")
NAME=$(basename "$SCEN" .steps)
OUT=$REPO/build/zxspectrum/run/$NAME${MODEL_ARG:+-$MODEL_ARG}
rm -rf "$OUT"
mkdir -p "$OUT/snap"

TIMEOUT=180 MODEL=spectrum THROTTLE=-nothrottle PLAYER=Rig TABLE= WAV=
while read -r semi key rest; do
    [ "$semi" = ";" ] || continue
    case $key in
    timeout) TIMEOUT=$rest ;;
    model) MODEL=$rest ;;
    realtime) THROTTLE=-throttle ;;
    name) PLAYER=$rest ;;
    table) TABLE=$rest ;;
    wav) WAV=1 ;;
    esac
done < "$SCEN"
[ -z "$MODEL_ARG" ] || MODEL=$MODEL_ARG

# The tape has to talk to this rig's server, never the live one
if ! grep -aq "http://127.0.0.1:$CS_PORT/" "$TAP"; then
    echo "run.sh: $TAP isn't built for http://127.0.0.1:$CS_PORT/ (make zxspectrum-rig)" >&2
    exit 1
fi

pids=()
cleanup() {
    for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null && wait "$pid" 2>/dev/null || true; done
}
trap cleanup EXIT

for port in "$CS_PORT" "$BOIP" "$WEB"; do
    if ss -ltn | grep -q ":$port "; then echo "run.sh: port $port is taken" >&2; exit 1; fi
done

( cd "$SERVER_SRC" && go build -o "$OUT/csserver" . )
( cd "$OUT" && PORT=$CS_PORT exec ./csserver ) > "$OUT/server.log" 2>&1 &
pids+=($!)

# A copy of the card's fujinet-pc (FUJI_EOL "\r", tapes), its BoIP port moved, the
# player's name appkey seeded
FN=$OUT/fn
mkdir -p "$FN/SD/FujiNet" "$FN/SD/zx/run"
cp -a "$FNPC/data" "$FN/"
cp "$FNPC/fujinet" "$FN/fujinet"
sed -e "s/@HOST@/127.0.0.1/" -e "s/@PORT@/$BOIP/" "$ZX_CARD/emu/fnconfig.ini" > "$FN/fnconfig.ini"
[ "$PLAYER" = - ] || printf '%s' "$PLAYER" > "$FN/SD/FujiNet/00010100.key"
# the lobby's server appkey: the table to sit at, which skips the table list
[ -z "$TABLE" ] || printf 'http://127.0.0.1:%s/?table=%s' "$CS_PORT" "$TABLE" \
    > "$FN/SD/FujiNet/00010101.key"
cp "$TAP" "$FN/SD/zx/run/fcs.tap"
( cd "$FN" && exec ./fujinet -u "http://127.0.0.1:$WEB" -c fnconfig.ini -s SD ) \
    > "$OUT/fn.log" 2>&1 &
pids+=($!)
for _wait in $(seq 50); do
    ss -ltn | grep -q ":$BOIP " && ss -ltn | grep -q ":$CS_PORT " && break
    sleep 0.2
done
ss -ltn | grep -q ":$BOIP " || { echo "run.sh: no BoIP listener on $BOIP" >&2; exit 1; }
ss -ltn | grep -q ":$CS_PORT " || { echo "run.sh: no server on $CS_PORT" >&2; exit 1; }

export FUJINET_TCP=127.0.0.1:$BOIP
python3 -I "$ZX_CARD/../common/tools/fnmount.py" --clear --no-mount "0=/zx/run/fcs.tap" \
    > "$OUT/mount.log"

export ZX_STEPS=$SCEN ZX_FONTS=$HERE/font.bin ZX_TEXT_LUA=${ZX_TEXT_LUA:-$ZX_CARD/emu/zxtext.lua}
ARGS=("$MODEL" -exp fujinet -rompath "$ROMS" -skip_gameinfo
      -autoboot_script "$HERE/shots.lua" -snapshot_directory "$OUT/snap"
      -cfg_directory "$OUT/cfg" -nvram_directory "$OUT/nvram")
[ -z "$WAV" ] || ARGS+=(-wavwrite "$OUT/sound.wav")
# MAME_EXTRA="-debug -debugger none -debugscript FILE -oslog": breakpoints that log
# shellcheck disable=SC2206
[ -z "${MAME_EXTRA:-}" ] || ARGS+=($MAME_EXTRA)
if [ -n "$SHOW" ]; then
    ZX_KEEP=1 "$MAME/zx" "${ARGS[@]}" -window 2>&1 | tee "$OUT/mame.log" || true
    exit 0
fi
[ "$THROTTLE" = -throttle ] && export FUJINET_ASYNC=1
[ -n "$WAV" ] || ARGS+=(-sound none)
set +e
timeout -s KILL "$TIMEOUT" "$MAME/zx" "${ARGS[@]}" -video none "$THROTTLE" \
    > "$OUT/mame.log" 2>&1
set -e

grep -E "^\||VERDICT" "$OUT/mame.log" | tail -n 26     # the last screen dump
if grep -q "^VERDICT PASS" "$OUT/mame.log"; then
    echo "$NAME: PASS"
    exit 0
fi
echo "$NAME: FAIL ($(grep '^VERDICT' "$OUT/mame.log" || echo 'no verdict'); see $OUT/mame.log)"
exit 1
