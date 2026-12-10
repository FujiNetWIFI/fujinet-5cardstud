# FujiNet 5 Card Stud — Atari 2600

The seventh hand-written client in this family, after the Intellivision,
Arcadia 2001, Astrocade, Odyssey², Channel F and the eleven C platforms — on
a console with **128 bytes of RAM, no framebuffer, one button and four
directions.**

Talks to the cartridge in
[`fujinet-firmware/pico/atari-2600`](../../fujinet-firmware/pico/atari-2600),
and to `https://5card.carr-designs.com/` in the `?bin=1` binary wire format.

```sh
make                       # build/5card.bin, 16384 bytes
make run                   # in a window
make drive                 # headless: type a name, sit, play
make frames                # every picture on line 40 of 262, through it all
make shots                 # a snapshot of every screen
make resettest             # a 6507 restart, mid-hand
make resetleave            # the RESET switch: menu, leave, back to the list
make hosttest              # the cartridge's kernel generator, colours and suits
```

**It needs cartridge firmware with the 36-column kernel** (`FN_BLIT_K36`,
fujinet-firmware #2641) **and its row colours and suits** (`FN_BLIT_K36BG`,
#2645). On firmware without the kernel the first frame jumps into a bank that
is not there and the console crashes; without #2645 it runs, with black rows,
a blue bar and `?` for every suit.

## What is different about this console

Everything follows from two facts, and the second is the one that shapes the
design.

**There are 128 bytes of RAM and the stack mirrors into the top of them.** So
the cartridge holds the state. The server's 418-byte `Game` struct sits in the
cartridge's 512-byte reply window and is read from there *in place* — that
window is 512 bytes and not 256 precisely so that a `Game` and a `Tables` both
land in one slice and no client ever has to page one. The player name and the
table id live in the cartridge's 256-byte path buffers. URLs are streamed a
character at a time straight into the TX page. Nothing in this client is a
buffer, and the two strings it does copy are copied cartridge-to-cartridge.

**There is no framebuffer**, so the cartridge draws the screen. It runs
Omegamatrix's **36 Character Kernel** (AtariAge, 2021, used with his
permission), whose glyphs are the *immediate operands* of unrolled code: the
cartridge writes that code from the rows this client sends it and serves it as
banks `$10-$1D`. The console positions the sprites, selects the first kernel
bank, and gets its own bank back at `$17FD`. 14 rows of 36 columns, a 3×12
glyph in a 4-pixel cell, every character drawn on alternate frames.

## The screen

```
 0   5 CARD STUD                    POT  1200     the header
 1   THOMC   $ 4850  100 [A♥] K♠T♦9♣2♣           a seat a row, in its
 2   ALICE   $  950   50  ▒▒  Q♥Q♣                status colour
 ..
 9  >CALL 100   07                                the bottom panel: the
10   RAISE 50                                      moves, with the bar and
11   FOLD                                          the clock; or WAITING ON
                                                   <name>; or the banner
```

A seat row is the name, the purse, the bet (clamped to 9999 in its four
columns) and the hand as card tiles (The cards, below): the hole card on
column 22, a gap, then the up cards from 26, so every seat's cards line up.
A card the server does not show you is the back. **Your own hole card is in
tall brackets** until the showdown, shown to you and marked as the one nobody
else sees, as every other platform's client marks it. The old 12-column port
hid it altogether.

**Colour is per row**, and that is the kernel, not a choice: its code writes
`GRP0`/`GRP1` every few cycles with no cycle free mid-line, so a colour can
change only between rows. Per-card suit colour is not possible on it; suits
are told apart by shape, on the card tiles. What the row colour carries
instead is a seat's status:
gold to act, white for you, light grey for the others, dark for a seat that
has folded or gone.

The **backgrounds are the cartridge's**, set once at the cold start
(`LFELT`): a dark green header, then two greens by turns, and a red bar. The
bar is whichever row has `>` in column 0, as CONFIG's is, so the move menu,
the table list and both menus put a `>` on the selection and the cartridge
does the rest. The black border is `PF0` down both edges, over the comb the
kernel's `HMOVE` leaves on the left.

**The keyboard is the lobby's and CONFIG's**: 32 columns by 3 rows is exactly
ASCII 32-127, so the cursor *is* the character, with a `^` under its column
on the row below. FIRE types; the last cell is backspace. SELECT opens
ACCEPT / CANCEL / CLEAR over it. The name is typed into the cartridge's edit
scratch (path buffer 3) and only ACCEPT commits it, so CANCEL is safe; it is
two to eight characters, and only what a URL can carry (`A-Z a-z 0-9 - . _
~`), with a buzz for anything else. SELECT on the table list opens it on the
current name.

## The cards

A card is a **column pair drawn as one 7×12 tile**: the face in the row's
text colour, with the rank cut out at the top left and the pip below it, in
the row's background. The pictures are this client's, in `src/cards.inc`,
not the cartridge's: the bank-0 cold start hands them over with
`FN_BLIT_K36GLYPH` (20 glyphs, 240 bytes), and the cartridge keeps them until
the kernel goes off.

The kernel draws each column pair as the XOR of its two columns' glyphs, so a
card is a FACE (13 ranks and the back) in the even column and a PIP (4 suits)
in the odd one, and fifty-two cards cost eighteen glyphs. The other two are
the brackets round your hole card, one cell wide each: `[` in the odd column
of the pair before the card, `]` in the even column of the pair after it. A
card must start on an even column, which the fixed-width fields before it
make so and the assembler checks. A new picture is an edit to `cards.inc`;
no firmware changes.

Red suits are not possible: the kernel colours whole rows (see The screen).

## The banks

Seven 2K banks and the fixed half: 16384 bytes, one of the four sizes MAME's
cart slot accepts. A bank switch replaces every byte of `$1000-$17FF`, so each
bank carries its own copy of every module it calls; only zero page crosses,
and the screen's rows and the reply window are cartridge state that survives.
Banks `$0F` and up are the kernel's.

| | |
|---|---|
| 0 `cdlobby` | the cold start and the table list |
| 1 `cdgame` | the table: display, render, bet |
| 2 `cdnet` | one request, and back |
| 3 `cdmenu` | the in-game menu, leaving, help |
| 4 `cdname` | the keyboard and the shared username |
| 5 `cdcomp` | compose the whole table, a chunk per frame, with the picture up |
| 6 | spare, a stub back to bank 0 |

**The fetch has a bank of its own, and that is why there are seven.**
`net.inc` and `url.inc` are 550 bytes together and the game bank needs every
byte it can get; it came in 552 bytes over with the network in it. A poll
happens every ninety frames, so paying a bank switch for one costs nothing.

**It draws while it waits.** Both of a request's waits -- the settle loop's
delay and `NPGO`'s wait on `ACKSEQ` -- go through `NFRAME`, which is
`DFRAME`: the cartridge still holds the rows the last screen composed and
nothing is composed while a request is out, so the picture stays up through
every request, the lobby's as well as a poll.

**The frame engine** (`NEWFRM` and `FNFCHK` in the tail, `DFRAME` in
`cdisp36.inc`) is what keeps the picture still through all of it. A frame
ends inside the next one's blanking: `DFRAME` finishes with `NEWFRM`, which
gives the VSYNC and starts the timer, and returns. Everything between two
`DFRAME` calls runs against that timer instead of being added to the frame.
The timer runs to a *mark*, nine ticks short of the picture; work done by
then gets its picture, work that is not leaves the frame blank (`FNFCHK`
times its end and starts the next one). The nine ticks are where `DFRAME`
positions the kernel's sprites, which CONFIG does in `NEWFRM`; the tail has
no room for them. The budget is 34 ticks, 2,176 cycles, for the caller's work
*and* the hook, and anything that can run longer must call `FNFCHK`, or the
blank frame is timed from too late. `emu/frames.lua` (`make frames`) judges
it: every picture on line 40 of a 262-line frame, every blank frame within
six lines of 262, with `ACKSEQ` held back like a real cart. It passes 6,299 of
6,299 over a hundred seconds at a table, and the only blank frames are on a
screen change.

**`cdcomp` is here for TIMING, not size.** Composing the table is several
times a frame's vblank, so it composes **a chunk per frame** with the picture
up: the header, each seat in two halves (a row of two decimal fields and a
hand is more than one vblank), the cues, then the bottom panel -- or a new
banner, a row a frame. About twenty frames, during which the table is part
old and part new. How many chunks fit is asked of the timer (`CDROOM`), and
`TIMINT` is tested before `INTIM` is read, because reading `INTIM` just past
zero clears the latch `DFRAME` waits on and loses the mark. The table reads
no input meanwhile, so `cdcomp` keeps what is pressed in `CDKEYL` for it.

`cdgame` carries only the bottom panel. A cursor key repaints the two move
rows it touches and the clock repaints its own row, a second at a time: the
whole menu is most of a vblank and the clock used to cost a blank frame a
second.

**The shared transport and the text primitives are in the fixed tail.**
`$1F20-$1FFB` is the one region every bank sees at the same address, so it is
the only place shared code can live. `CDGOTO` resets the stack and then
switches; `KGO`, three bytes in, is the same switch without the reset, which
is how the display enters the kernel's banks with `S` already the kernel's. `tools/mktail.py` reads the addresses back out of
the tail's own listing into `build/tail.inc`, so there is no hand-maintained
address list to go stale.

A bank switch is a JUMP, never a call — the store that switches is the last
instruction fetched from the old bank — so "where to carry on" is **data**, in
`CDENT`. That is the Odyssey² port's `X_RET` by another name.

## The network layer

Four requests, and `/move/XX` **replaces** `/state` for that poll: its reply
*is* the next state, so there is no separate submit anywhere.

```
N:<endpoint>tables?bin=1
N:<endpoint>state?table=<id>&player=<name>&bin=1
N:<endpoint>move/<CC>?table=<id>&player=<name>&bin=1
N:<endpoint>leave?table=<id>&player=<name>&bin=1
```

Seven rules, each learned the hard way somewhere in this family:

1. **The CLOSE goes at the START of the next request**, never after the READ.
   Every transaction repaints the reply window and every screen renders
   straight out of it between polls.
2. **Capture `RXLEN` immediately** after the READ; the next transaction
   overwrites it with its own, which is always zero.
3. **Settle `NET_STATUS` on two agreeing readings AND a minimum.** Two
   agreeing readings alone is not enough — the Channel F port watched a
   `/state` settle at 129 bytes of a 385-byte response.
4. **Check STATUS byte 3.** The HTTP GET is deferred until the first STATUS
   call, so that byte is the only place an HTTP error is visible; an error
   page has a readable body and a plausible length.
5. **Validate `154 + 33 * playerCount` against the reply length** before
   believing any offset in it.
6. **SEQ comes from the cartridge's own ACKSEQ + 1**, never from a counter in
   RAM. There is no reset line on this connector.
7. **Never read `$1D00-$1EFF`, and only `STA`/`STX`/`STY` may target them.**
   No read-modify-write, no indirect store anywhere. `checkrom.py` is a static
   proof of this, because the 6507 has no interrupts.

No `&be=1`: the Go server's big-endian path is the road much less travelled,
and the Intellivision port found pot and bet corruption on it that always
landed on exact multiples of 256.

## Controls

| | |
|---|---|
| Stick | move the cursor — the move menu, the list, the keyboard |
| Fire | select, submit, sit; type a character |
| Stick left | the in-game menu; left again backs out. **RESET does the same** — see below |
| Stick right | poll now |
| SELECT | on the list, change your name; on the keyboard, ACCEPT / CANCEL / CLEAR |
| RESET | **the in-game menu** — resume, how to play, or leave the table — and RESET again backs out of it. It is the button to reach for: the only labelled one the console has that the game is not already using, since the move menu owns up, down and fire. Leaving from there sends `/leave` and then a fresh `/tables`. It used to jump straight to the lobby with `ENCOLD`, which **abandoned the seat**: no `/leave` ever went out, the server held the place until its own timeout, and the table went on listing a player who had gone |

The end-of-hand banner fires on a **checksum of `lastResult`**, not on the
round. Triggering off the round is wrong twice over: at a small table where
everyone folds, the server finishes the hand and deals the next without the
round ever leaving 1, so there is no edge to see — and even at a full table
the showdown can fall between two polls. It fills the bottom panel, broken
on spaces, for three seconds: eighty characters fit in five rows of 36.

The table is drawn **before** the banner is considered. The poll carrying the
showdown message is the same one carrying the revealed hands, and by the next
poll the server has dealt again.

## Things that cost real time

- **`OPEN_APPKEY` takes a six-byte packed struct, not four parameters.**
  `AppKeyMixin::appkey_open()` does one `transaction_get()` of
  `sizeof(appkey)` — creator as a u16, then app, key, mode and a **reserved**
  byte that is not optional; leave it off and the firmware waits for a byte
  that never arrives, which reads back as a timeout rather than a protocol
  error. Sent as parameters it is NAK'd, so every boot fell through to the
  keyboard and the shared username was never found. It also fails outright
  when the adapter has no SD card mounted, which is not a client bug, and is
  why the keyboard is the fallback rather than an error screen.
- **RAM is not cleared by a reset, and `CDENT` lives in it.** A restart taken
  at the keyboard came back into the *lobby's warm path*, which redraws a
  table list out of a reply window that is holding a `Game` — so it read table
  names out of the middle of `lastResult`. The cold stub forces `ENCOLD` now.
- **The RESET switch is a SWITCH here**, `SWCHB` bit 0, which the program
  reads. It reboots nothing at all unless the client acts on it, and the first
  reset test pressed it and concluded the client had stopped talking. The test
  uses `soft_reset()`; the client acts on the switch by choice — and what it
  does with it is *open the in-game menu*, not restart. `make resettest` and
  `make resetleave` are therefore two tests of two different things, and
  neither substitutes for the other.
- **A bank switch is a JUMP, so nothing ever returns through one** — and the
  switches are taken from inside `APPVBL`, which `DLOOP` reaches with a `JSR`.
  Two bytes of stack leaked per poll, a poll every ninety frames, and after
  thirty-five of them the stack had grown down out of `$C0-$FF` and was
  overwriting `CDMOVE`, `CDENT` and `CDFRAME`. The symptom was a bank entry
  dispatching on an entry code that was really the low byte of a return
  address, about fifty seconds into every session. The trampoline resets `SP`
  now, which is the one place it can be got right once — and paying for those
  three bytes is why `FNCLS` is not in the tail.
- **`checkbanks.py` skipped every address above `$1800`** to ignore the flat
  ROM's vectors, and so reported a bank whose code ran to `$1A28` as fitting.
  It flagged five bytes of a string that straddled the boundary and hid the
  other 550. A check that cannot see the failure it exists for is worse than
  no check, because it is believed. It now skips only segments explicitly
  `ORG`'d above the limit.
- **Included lines in an AS listing carry an `(N)` include-depth prefix.**
  Missing it made the same tool report a 1146-byte image as 331 bytes used.
- **`CDTMP` is not safe across a call.** The per-frame input mask lived there,
  every draw routine borrows it for scratch, and the input tests are
  interleaved with draw calls — so the second test of a frame read a move
  index or a string length as a button press. That walked the move cursor on
  its own and, in the in-game menu, pressed LEAVE.
- **`CDDEC` borrowed `CDTMP` for its field width** and silently ate the seat
  loop's index, so the loop never terminated and the screen was never
  unblanked. It uses no scratch cell at all now.
- **The cartridge's rows survive a bank switch.** Returning to the lobby
  without clearing left the game's seat rows and move menu showing under the
  lobby's title and footer.
- **A kernel bank selected before the cartridge has written the kernel is
  open bus.** The first turn-on writes fourteen banks of code before it
  answers, so `K36ON` waits for it in blank frames, a second and more, not
  FNBGO's 256 polls.
- **The cartridge has one row buffer.** `FNENDR` waits for `FN_B_TEXTGEN` to
  flip before the next row begins, or a row begun while the cart is rebuilding
  the kernel's code writes over the one it has not copied yet. MAME renders a
  row on the spot and can never show this.
- **`IF` conditions must be evaluatable in the assembler's FIRST pass.**
  `CDBANK EQU BANKGAM` placed before the include that defines `BANKGAM`
  assembles every bank with all three request paths in it.
- **The unblank has to land on a line boundary.** Clearing `VBLANK` wherever
  `APPVBL` happened to finish unblanked the raster mid-scanline, and on a
  felt-coloured band that is a visible notch in the corner.
- **`$1F0E` is not the console's bank.** While the kernel draws, it names the
  kernel's bank, and a frame notifier samples mid-picture. The harnesses tap
  the bank select (`emu/k36.lua`), and load that module once: a second copy's
  tap replaced the first's and left `resetleave` waiting on a stale bank.
- **A blank frame is timed from whenever `FNFCHK` notices the mark.** Copying
  the server URL into the cartridge after an appkey call ran seven lines past
  it with no checkpoint, and the first `/tables` frame was 269 lines.
- **Throttled is not a performance choice.** The server's start countdown and
  its move clock are wall clock, so an unthrottled run sits at "starting in 2"
  forever and never gets a turn.
- **MAME must run from its own tree** or `-autoboot_script` is silently
  ignored; `SDL_VIDEODRIVER=dummy` wherever there is no `DISPLAY`;
  `fujinet-pc`'s BoIP listener takes one client, so a stray MAME starves the
  next run and the symptom is a hang, not an error.
- **Re-run `emu/apply.sh` after any edit to a shared firmware source.** MAME
  compiles its own copies.

## How it is checked

The screen is the cartridge's model, so the harnesses read it out of MAME's
`k36text` share (`emu/k36.lua`): each row's text, its colour, its background
and the bar's row. A snapshot is for the eye; MAME's TIA mis-draws the
kernel's first two columns, so judge pixels from column 2, or in Stella
(the Go 2600 desktop draws the client's card glyphs from v0.13.0).

| | |
|---|---|
| `make hosttest` | the cartridge's kernel generator: every row's lines against Omegamatrix's ROM (with `K36_ROM=`), both frames walked a cycle at a time, the row backgrounds, the bar's colour, the suit glyphs. |
| build gates | `checkdefs.py` (the client's equates against the firmware header), `checkrom.py` (image size, the `"FUJI"` claim, the reset vector in the fixed half, no RMW or indirect store on the control pages), `checkbanks.py` per bank (to `$17FD`, the kernel's way back) and `mktail.py` on the tail. All fail the build. |
| `make drive` | types a name on the keyboard, sits at a table and plays, dumping `hand[11]` beside the row that shows it. |
| `make frames` | every picture on line 40 of 262 and every blank frame within six lines, through the name, the keyboard, a seat, polls, the menu and LEAVE, with `ACKSEQ` held back like a real cart. |
| `make shots` | a snapshot and the rows of every screen: the keyboard and its menu, the list, the table, your turn, the banner, the menu and its help. Start it with no username key. |
| `make resettest` | restarts the 6507 mid-hand with `soft_reset()` and asserts the cartridge's sequence carried across it. It fails, as it did before the 36-column kernel: the client makes more requests after a restart than it expects. |
| `make resetleave` | presses the RESET *switch* at a table, walks the menu to LEAVE and fires: asserts the menu opened, that `/leave` then `/tables` went out, and that the lobby came back with a list on it. |
| `emu/handoff.lua` | the lobby's join, below. |
| `emu/lobbyjump.lua` | a cursor press on the list costs no frame: 262 lines each. |

They want a private server and `fujinet-pc` (a network namespace: `unshare
-rn`), never production. MAME is the single-driver `~/Workspace/mame-a2600`
with the firmware's `emu/apply.sh` grafted in.

## Not here

- **Colour per suit.** The kernel colours whole rows; see The screen.
- **Real hardware.** The RP2040 firmware builds and `checksram.py` passes, but
  bus timing is the one thing emulation cannot settle — the same position the
  Channel F port is in.
- **PAL.** The frame's line counts are NTSC.
- **Dealing animations.** A per-round click stands in.

## The lobby handoff

The lobby writes the joined table's server url, `<server>/?table=<id>`, to
appkey creator 1, app 1, key 1 (the game's own key, `AKSRV`) and boots us. The
username is key 0, shared by every game.

`cdname` reads both at start-up (`SRVSET`). With a table in the key it goes
straight to `ENGCOLD`, as the list's own join does, and never shows the
client's list. The server in the key goes into the cartridge's third path
buffer, which is where `BLDURL` streams the server from; with no key (or an
empty one) it gets the baked-in `ENDPOINT` instead, so a build that talks to
one server still follows a lobby that lists another. A space in the username
goes out as `+`, as the C client sends it.

LEAVE goes by way of `cdname` (`ENCLRK`) first and empties the key, or a reboot
would sit us back down at the table we left. The client's own list never
writes it.

`emu/handoff.lua` checks the lot against a staged key file, with the build
baked to a dead server: seated with no list, polls reach the lobby's server,
LEAVE lands in the list and empties the key.
