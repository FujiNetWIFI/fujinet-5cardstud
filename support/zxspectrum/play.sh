#!/usr/bin/env bash
# play.sh [TAP] [--model DRIVER] -- 5 Card Stud in a MAME window, on the rig's private
# server and fujinet-pc (never the live server); close the window to end. TAP defaults to
# build/zxspectrum/fcs-rig.tap, which `make zxspectrum-rig` builds.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
TAP=$HERE/../../build/zxspectrum/fcs-rig.tap
if [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; then
    TAP=$1
    shift
fi
exec "$HERE/run.sh" window "$TAP" --show "$@"
