# 5 Card Stud on the Ohio Scientific Challenger 1P

`src/osic1p` is the client for the C1P (and Superboard II) with the FujiNet card.
It draws with the character ROM's own glyphs: the four suits, line pieces for the
frames, a checkerboard for face-down cards, lower case. A 630 color board, when
the card's CONFIG has color on, colors the screen.

One source, two programs, `OSI_LAYOUT=24` (the stock 24x24 screen, two-row cards,
two columns of seats) and `48` (the Series 2's 48x12, one-row cards, three columns).
`boot.s` is the disk's track 0: it asks the card for the layout CONFIG saved and loads
that program (24x24 when no card answers). The Superboard III's 32x28 runs the 24x24
one.

    make osic1p-dist        build/osic1p/fcs.65d   (FUJINET_LIB = fujinet-lib with the osic1p target)
    make osic1p-rig         the same for the private server below

Keys: `,` `.` left and right, `U` `D` up and down, RETURN, ESC (menu), RUB OUT.
The program loads at $1000 and needs the card's RAM at $2000-$7FFF (an 8K C1P).

## The rig

`run.sh SCENARIO DISK` plays a scenario in MAME's `c1pfn` (the C1P with the card,
`pico/osic1p/emu` in fujinet-firmware) against a private 5 Card Stud server and a
private fujinet-pc, never the live server: a disk is refused unless it was built for
`http://127.0.0.1:8097/` (`make osic1p-rig`). It takes a snapshot every 2 s into
`build/osic1p/run/<scenario>/snap/c1pfn/`; each is named in `mame.log` with its time.

    scenarios/tables   welcome and the table list
    scenarios/game     sit at the 6-bot room and watch
    scenarios/play     play a hand to the "won with" line   (real speed: minutes)
    scenarios/screens  help, menu (header `; prefs 1` runs the 48x12 program)
    scenarios/name     name entry, RUB OUT, quitting

Headers: `; prefs N` (1 = 48x12, 2 = color), `; table ID`, `; name NAME`, `; ram 4K`,
`; realtime`, `; timeout S`.

`shots.lua` wraps the card's `c1ptext.lua`; `boot.s` and `mkdisk.py` come from the
card's `client/boot.s` and `tools/mk65d.py`.
