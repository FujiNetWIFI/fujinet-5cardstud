#!/usr/bin/env bash
# run.sh -- run a 5 Card Stud client ROM in a FujiNet-patched MAME.
#
#   ./run.sh [rom] [lua-script]
#
# With a script it runs headless and exits; without one it opens a window.
# `rom` is a basename in build/ and defaults to 5card.
#
# The MAME tree must have had fujinet-firmware/pico/atari-2600/emu/apply.sh
# run against it from firmware with the 36-column kernel and FN_BLIT_K36BG,
# and for anything that touches the network a fujinet-pc must be listening --
# the cartridge model talks to a real one over BoIP. MAME is the single-driver
# build: MAME=<tree> (default ~/Workspace/mame-a2600) and MAME_EXE=<binary>
# (default a2600).
#
# Four environment facts this wraps, each of which costs time to rediscover:
#   - MAME must run FROM ITS OWN TREE or -autoboot_script is silently ignored.
#   - SDL_VIDEODRIVER=dummy is required wherever there is no DISPLAY, because
#     SDL comes up before the video backend is chosen.
#   - fujinet-pc's BoIP listener takes ONE client, so a MAME left running
#     starves the next run and the symptom is a hang, not an error. Only a
#     MAME running THIS image is stopped: other rigs on the machine are not
#     ours to kill.
#   - THROTTLED IS NOT A PERFORMANCE CHOICE. The 5 Card Stud server's start
#     countdown and its move clock are WALL CLOCK, so an unthrottled run sits
#     at "starting in 2" forever and never gets a turn. Set FAST=1 only for a
#     screenshot of something that does not wait on the server.

set -euo pipefail
cd "$(dirname "$0")"
HERE=$(pwd)

ROM=${1:-5card}
SCRIPT=${2:-}
MAME=${MAME:-$HOME/Workspace/mame-a2600}
MAME_EXE=${MAME_EXE:-a2600}

pkill -f -- "-cart $HERE/build/$ROM.bin" 2>/dev/null || true

args=(a2600 -cartslot "${SLOT:-fujinet}" -cart "$HERE/build/$ROM.bin"
      -snapshot_directory "$HERE/build/snap")

if [ -n "$SCRIPT" ]; then
    args+=(-autoboot_script "$HERE/emu/$SCRIPT.lua"
           -video none -sound none
           -seconds_to_run "${SECS:-20}")
    [ -n "${FAST:-}" ] && args+=(-nothrottle)
fi

[ -n "${DISPLAY:-}" ] || export SDL_VIDEODRIVER=dummy
export CDEMU="$HERE/emu"        # where the harnesses find k36.lua
export FUJINET_TCP="${FUJINET_TCP:-127.0.0.1:9995}"

cd "$MAME"
exec "./$MAME_EXE" "${args[@]}"
