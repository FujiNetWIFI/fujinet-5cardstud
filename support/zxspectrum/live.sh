#!/usr/bin/env bash
# live.sh [TAP] [--model DRIVER] -- 5 Card Stud in a MAME window against the production
# server (5card.carr-designs.com), through a fujinet-pc of its own; close the window to
# end. TAP defaults to r2r/zxspectrum/fcs.tap, the live tape `make zxspectrum` builds.
# The name you give and the game's settings are kept for the next time, in
# build/zxspectrum/run/window-live (delete it to start over).
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
TAP=$HERE/../../r2r/zxspectrum/fcs.tap
if [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; then
    TAP=$1
    shift
fi
exec "$HERE/run.sh" window "$TAP" --live --show "$@"
