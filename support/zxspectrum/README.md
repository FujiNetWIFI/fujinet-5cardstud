# 5 Card Stud on the ZX Spectrum

`src/zxspectrum` is the client for a ZX Spectrum (48K or more: 48K, 128K, +2, +2A, +3) with
the FujiNet card. It draws on the Spectrum's own bitmap and attributes: green felt, a black
status panel, and cards drawn as cards, 16x24 pixels, the red suits red and the black
black, the court cards with little figures. The player's own hole card stands a cell
higher than the rest; others' hole cards show as a sliver of their back. Dealt cards fly
from the pot. Sound is the beeper.

    make FUJINET_LIB=<fujinet-lib with the zxspectrum target> PLATFORMS=zxspectrum zxspectrum
                            r2r/zxspectrum/fcs.tap: put it in slot 1 and boot it from CONFIG
    make FUJINET_LIB=... zxspectrum-rig      build/zxspectrum/fcs-rig.tap, for the private server below

The tape is a BASIC loader and the program at 32768; the card's tape boot loads it.

Keys: CAPS SHIFT 5-8 (or 5-8 alone) for the arrows, ENTER or SPACE to choose, BREAK
(or EDIT) for the menu, DELETE in the name. A Kempston joystick works too. The menu's C
turns the felt blue and back; the choice is saved with the other settings.

## The pictures

`mkart.py` draws them from text: the ranks, suits, figures, backs, caps, chip and frames,
written to `src/zxspectrum/art.c` and `art.h`, and `font.bin` for the rig. The font is the
Namco arcade font of the Adam, MSX and ColecoVision clients (`src/adam/font.bin`), with the
lower case drawn for it in fujinet-rss-ticker's `tools/adamfont.py`. Text on the green felt
is black (white on the blue felt).

    support/zxspectrum/mkart.py [--preview build/zxspectrum/preview.png]

## Playing it

    support/zxspectrum/live.sh [TAP] [--model spec128]

Opens a MAME window with the card on the live tape, `r2r/zxspectrum/fcs.tap`, against the
production server; close it to end. The name you give and the game's settings are kept for
the next time in `build/zxspectrum/run/window-live` (delete it to start over).

    support/zxspectrum/play.sh [TAP] [--model spec128]

The same on `build/zxspectrum/fcs-rig.tap` against a private server of its own.

## The rig

`run.sh SCENARIO build/zxspectrum/fcs-rig.tap [--model DRIVER] [--show] [--live]` plays a scenario in MAME's Spectrum with
the card in its expansion slot (the card's `pico/zxspectrum/emu` in fujinet-firmware,
grafted into its own MAME tree, `$MAME`, default `~/Workspace/mame-zx-5cs`) against a
private 5 Card Stud server and a private fujinet-pc (a copy of `$FNPC`'s, built with
`FUJI_EOL="\r"`), never the live server: a tape is refused unless it was built for
`http://127.0.0.1:8097/`; with `--live` it is the other way round, the live tape against the
production server and no private one. The steps are the card's `zxtext.lua`, read through `shots.lua`,
which takes a snapshot every `ZX_SNAP_EVERY` seconds (default 2; `ZX_SNAP_FROM` and
`ZX_SNAP_UNTIL` bound them) into `build/zxspectrum/run/<scenario>/snap/<driver>/`.

    scenarios/tables     CONFIG boots the tape: welcome and the table list
    scenarios/name       name entry, DELETE, the table list, Q back to CONFIG
    scenarios/joystick   the Kempston: down the table list, fire to join
    scenarios/game       sit at the 6-bot room and watch      (real speed)
    scenarios/play       play every turn through two results  (real speed: minutes)
    scenarios/screens    the menu, the felt color, the help
    scenarios/leave      the menu's Q: leave the table
    scenarios/sound      record the beeper to sound.wav

Headers: `; table ID` (ai2, ai4, ai6, dev1-dev8), `; name NAME` (`-` for none),
`; model DRIVER`, `; realtime`, `; wav`, `; timeout S`.
