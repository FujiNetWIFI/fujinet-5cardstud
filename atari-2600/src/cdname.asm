; cdname.asm -- bank 4: who you are.
;
; The shared FujiNet username lives in an appkey -- creator 1, app 1, key 0 --
; and every game in the family reads the same slot, which is the point of it.
; Read it, and if it is empty type one.
;
; The name never lands in console RAM. It goes straight from the appkey reply
; into a cartridge path buffer, and from there into every URL: 128 bytes of
; RAM, of which the stack owns the top, cannot hold nine bytes it does not
; have to.

        CPU     6502
        INCLUDE "vcs.inc"


        INCLUDE "fujinet.inc"
        INCLUDE "cddefs.inc"

CDBANK  EQU     BANKNAM
CDHASUI EQU     1
CDHASED EQU     1
CDHASNET EQU    0               ; appkeys are FUJI device calls, not N:

        INCLUDE "../build/tail.inc"

NAMEMAX EQU     8               ; the server's field is nine with the NUL
NAMEMIN EQU     2               ; C's get_username(): 2 to 8 characters

; The keyboard is the lobby's and CONFIG's: THE CURSOR POSITION IS THE
; CHARACTER. Thirty-two columns by three rows is 96 cells and ASCII 32..127 is
; 96 characters, so the grid is exactly full with no shift key and no paging:
;
;       ch = 32 + row*32 + col,  and cell 95 ($7F) is the backspace.
;
; Colour is per row on this display, so the cursor cannot be a highlighted
; cell. Its column is shown by a '^' on the row beneath its own, which is why
; the grid is double-spaced. SELECT opens ACCEPT / CANCEL / CLEAR over it.
;
; THE STRING BEING TYPED LIVES IN THE CARTRIDGE, in path buffer 3, the edit
; scratch, and this bank never holds more than the cursor. ACCEPT commits the
; scratch into PBNAME; CANCEL leaves PBNAME as it was, because it was never
; touched. The value row is painted by FB_PATH, since the page the characters
; go through is write-only.
EDROWT  EQU     0               ; title
EDROWV  EQU     1               ; the name so far
EDROWL  EQU     2               ; "LEN n/8"
EDROW0  EQU     4               ; grid row r is EDROW0 + r*2, its caret below
EDGROWS EQU     3
EDGCOLS EQU     32
EDCOL0  EQU     2               ; the grid's first column: 32 of 36, centred
EDROWH  EQU     TROWS-1         ; the keys
EDDEL   EQU     $7F             ; the last cell: backspace
EDMROW  EQU     5               ; the menu's title row; its items follow
EDMITEMS EQU    3
EDBEEP  EQU     $A5             ; frames left on the refusal's beep

        ORG     $1000

NMENTRY: lda    CDENT
        cmp     #ENCLRK
        bne     NMENT1
        jmp     NMCLR
NMENT1: lda     #2
        sta     VBLANK
        lda     #CWHITE
        sta     CDINK
        lda     #0
        sta     EDCOL
        sta     EDROW
        sta     EDMENU
        sta     EDBEEP
        lda     CDENT
        cmp     #ENEDIT
        beq     NMSEED

; Ask the cartridge's adapter for the shared username.
        jsr     FNCLS
        jsr     AKREAD
        bne     NMNEW           ; no appkey, or an empty one: type it
        jmp     NMDONE
NMNEW:  lda     #0
        sta     CDNLEN          ; no name: CANCEL has nowhere to go
        sta     EDLEN
        lda     #FP_SEL3
        jsr     FNWSEL
        jsr     FNWRST
        jmp     NMKEYS

; From the table list, to change it: the scratch starts as the name.
NMSEED: lda     #PBNAME
        jsr     FNWSEL
        lda     #FP_SEED
        sta     FNRSEL+FH_PATHO
        lda     #FP_SEL3
        jsr     FNWSEL
        lda     CDNLEN
        sta     EDLEN
NMKEYS: jsr     EDDRAW
        jmp     DLOOP

; ---------------------------------------------------------------------------
APPVBL: lda     EDBEEP
        beq     NAV0
        dec     EDBEEP
        bne     NAV0
        lda     #0
        sta     AUDV0
NAV0:   jsr     INREPT
        sta     CDINP
        lda     EDMENU
        beq     NAV1
        jmp     EMKEY

NAV1:   lda     CDINP
        and     #IN_RIGHT
        beq     NAV2
        lda     EDCOL
        cmp     #EDGCOLS-1
        bcs     NAV9
        inc     EDCOL
        jmp     EDCARE

NAV2:   lda     CDINP
        and     #IN_LEFT
        beq     NAV3
        lda     EDCOL
        beq     NAV9
        dec     EDCOL
        jmp     EDCARE

NAV3:   lda     CDINP
        and     #IN_DOWN
        beq     NAV4
        lda     EDROW
        cmp     #EDGROWS-1
        bcs     NAV9
        jsr     EDCCLR          ; blank the caret row being left
        inc     EDROW
        jmp     EDCARE

NAV4:   lda     CDINP
        and     #IN_UP
        beq     NAV5
        lda     EDROW
        beq     NAV9
        jsr     EDCCLR
        dec     EDROW
        jmp     EDCARE

NAV5:   lda     CDINP
        and     #IN_SEL
        beq     NAV6
        lda     #1              ; ACCEPT / CANCEL / CLEAR
        sta     EDMENU
        lda     #0
        sta     CDSEL
        jmp     EMDRAW

NAV6:   lda     CDINP
        and     #IN_FIRE
        beq     NAV9
        jmp     EDTYPE
NAV9:   rts

; ---------------------------------------------------------------------------
; EDCH -- the character under the cursor, in A.
EDCH:   lda     EDROW
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a               ; row * 32 -- at most 64
        clc
        adc     EDCOL
        adc     #32
        rts

; EDTYPE -- FIRE. Append the character, or back one up. A character a URL
; cannot carry is refused -- the name goes into every request as it stands --
; and so is one past NAMEMAX: a beep, rather than silently dropping it.
EDTYPE: jsr     EDCH
        cmp     #EDDEL
        beq     EDBS
        jsr     EDSAFE
        bcc     EDERR
        ldx     EDLEN
        cpx     #NAMEMAX
        bcs     EDERR
        sta     FNRSEL+FH_PATHC
        inc     EDLEN
        jmp     EDT8
EDBS:   lda     EDLEN
        beq     EDT9            ; already empty; bottoming out is ordinary
        dec     EDLEN
        lda     #FP_POPCH
        sta     FNRSEL+FH_PATHO
EDT8:   jsr     EDVAL
        jmp     EDLENR
EDT9:   rts

; EDERR -- the refusal: a low buzz for eight frames.
EDERR:  lda     #8
        sta     AUDC0
        lda     #28
        sta     AUDF0
        lda     #8
        sta     AUDV0
        sta     EDBEEP
        rts

; EDSAFE -- C set if A may go into a URL as it is: A-Z a-z 0-9 - . _ ~.
EDSAFE: cmp     #'-'
        beq     EDSY
        cmp     #'.'
        beq     EDSY
        cmp     #'_'
        beq     EDSY
        cmp     #'~'
        beq     EDSY
        cmp     #'0'
        bcc     EDSN
        cmp     #'9'+1
        bcc     EDSY
        cmp     #'A'
        bcc     EDSN
        cmp     #'Z'+1
        bcc     EDSY
        cmp     #'a'
        bcc     EDSN
        cmp     #'z'+1
        bcc     EDSY
EDSN:   clc
        rts
EDSY:   sec
        rts

; ---------------------------------------------------------------------------
; EDVAL -- the name row, from the cartridge's own buffer. FB_PATH keeps the
; row's colour, which EDDRAW's FNCLS gave it.
EDVAL:  lda     #0
        sta     FNRSEL+FH_BSL
        sta     FNRSEL+FH_BSH
        sta     FNRSEL+FH_BDH
        lda     #EDROWV
        sta     FNRSEL+FH_BDL
        lda     #TCOLS
        sta     FNRSEL+FH_BCNT
        lda     #FB_PATH
        jmp     FNBGO

; EDLENR -- "LEN n/8", so a full name says why it stopped taking characters.
EDLENR: lda     #EDROWL
        ldx     #(NSLEN)&$FF
        ldy     #(NSLEN)>>8
        jsr     FNROWA
        jsr     FNSETP
        jsr     FNSTRA
        lda     EDLEN
        ora     #'0'
        jsr     FNCHR
        lda     #'/'
        jsr     FNCHR
        lda     #'0'+NAMEMAX
        jsr     FNCHR
        jmp     FNENDR

; EDGRID -- the grid rows. Drawn once; the cursor never changes them.
EDGRID: lda     #0
        sta     CDIDX           ; the grid row
EDG1:   asl     a
        clc
        adc     #EDROW0
        jsr     FNROWA
        lda     #EDCOL0
        jsr     FNSPC
        lda     CDIDX
        asl     a
        asl     a
        asl     a
        asl     a
        asl     a
        adc     #32             ; the row's first character
        tax
        ldy     #EDGCOLS
EDG2:   txa
        cmp     #EDDEL
        bne     EDG3
        lda     #'<'            ; the backspace cell, drawn as what it does
EDG3:   jsr     FNCHRK
        inx
        dey
        bne     EDG2
        jsr     FNENDR
        inc     CDIDX
        lda     CDIDX
        cmp     #EDGROWS
        bcc     EDG1
        rts

; EDCARE -- the caret under the cursor's column. EDCCLR -- blank the caret
; row the cursor is leaving.
EDCARE: jsr     EDCROW
        lda     EDCOL
        clc
        adc     #EDCOL0
        jsr     FNSPC
        lda     #'^'
        jsr     FNCHR
        jmp     FNENDR
EDCCLR: jsr     EDCROW
        jmp     FNENDR          ; an empty row composes as all spaces
EDCROW: lda     EDROW
        asl     a
        clc
        adc     #EDROW0+1
        jmp     FNROWA

; EDDRAW -- the whole keyboard.
EDDRAW: jsr     FNCLS
        lda     #EDROWT
        ldx     #(NSTITL)&$FF
        ldy     #(NSTITL)>>8
        jsr     FNSROW
        jsr     EDGRID
        jsr     EDCARE
        jsr     EDVAL
        jsr     EDLENR
        lda     #EDROWH
        ldx     #(NSHINT)&$FF
        ldy     #(NSHINT)>>8
        jmp     FNSROW

; ---------------------------------------------------------------------------
; The menu, over the middle of the keyboard: a title and three items, with
; '>' on the selection for the cartridge's red bar. LEFT or SELECT again
; closes it.
EMKEY:  lda     CDINP
        and     #IN_UP
        beq     EMK1
        lda     CDSEL
        beq     EMK9
        dec     CDSEL
        jmp     EMDRAW
EMK1:   lda     CDINP
        and     #IN_DOWN
        beq     EMK2
        lda     CDSEL
        cmp     #EDMITEMS-1
        bcs     EMK9
        inc     CDSEL
        jmp     EMDRAW
EMK2:   lda     CDINP
        and     #IN_SEL|IN_LEFT
        bne     EMCLOSE
        lda     CDINP
        and     #IN_FIRE
        beq     EMK9
        lda     CDSEL
        beq     EMOK
        cmp     #1
        beq     EMNO
; CLEAR: empty the scratch, and back to the keyboard.
        lda     #FP_RST
        sta     FNRSEL+FH_PATHO
        lda     #0
        sta     EDLEN
EMCLOSE: lda    #0
        sta     EDMENU
        jmp     EDDRAW
EMK9:   rts

; ACCEPT, but only a name C's get_username() would take: two to eight
; characters. Anything else beeps and stays.
EMOK:   lda     EDLEN
        cmp     #NAMEMIN
        bcc     EMERR
        lda     #PBNAME         ; the scratch becomes the name
        jsr     FNWSEL
        lda     #FP_COMMIT
        sta     FNRSEL+FH_PATHO
        lda     EDLEN
        sta     CDNLEN
        jsr     AKWRITE         ; best effort: the table works without it
        jmp     NMDONE
; CANCEL: the name was never touched. With no name yet there is nothing to go
; back to, so it beeps.
EMNO:   lda     CDNLEN
        beq     EMERR
        lda     #ENLOBBY
        sta     CDENT
        lda     #BANKLOB
        jmp     CDGOTO
EMERR:  jmp     EDERR

EMDRAW: lda     #EDMROW
        ldx     #(NSMENU)&$FF
        ldy     #(NSMENU)>>8
        jsr     FNSROW
        lda     #0
        sta     CDIDX
EMD1:   lda     CDIDX
        clc
        adc     #EDMROW+1
        jsr     FNROWA
        lda     CDIDX
        cmp     CDSEL
        bne     EMD2
        lda     #'>'
        bne     EMD3            ; always
EMD2:   lda     #' '
EMD3:   jsr     FNCHR
        ldx     CDIDX
        lda     NSITEML,x
        ldy     NSITEMH,x
        tax
        jsr     FNSETP
        jsr     FNSTRA
        jsr     FNENDR
        inc     CDIDX
        lda     CDIDX
        cmp     #EDMITEMS
        bne     EMD1
        lda     #EDMROW+EDMITEMS+1
        jsr     FNROWA          ; and a blank row under it
        jmp     FNENDR

; ---------------------------------------------------------------------------
; Where the name goes once there is one.
NMDONE: jsr     SRVSET
        bcc     NMTAB
; The lobby sat us down: straight to that table, as LJOIN does.
        lda     #ENGCOLD
        sta     CDENT
        lda     #BANKGAM
        jmp     CDGOTO
NMTAB:  lda     #ENTABLE
        sta     CDENT
        lda     #BANKNET
        jmp     CDGOTO

; Leaving a table the lobby joined: forget it, then /leave.
NMCLR:  lda     #2
        sta     VBLANK
        jsr     AKCLR           ; best effort
        lda     #ENLEAVE
        sta     CDENT
        lda     #BANKNET
        jmp     CDGOTO

; ---------------------------------------------------------------------------
; AKOPEN -- OPEN_APPKEY with mode A. Returns 0 if the adapter took it.
;
; The payload is a SIX-BYTE PACKED STRUCT and not four parameters:
; AppKeyMixin::appkey_open() does one transaction_get() of sizeof(appkey),
; which is creator as a u16, then app, key, mode and a reserved byte. The
; Intellivision port documents what happens when that last byte is left off --
; transaction_get() waits for a byte that never arrives, and it reads back as
; a timeout rather than as a protocol error.
;
; It also fails outright when no SD card is mounted on the adapter, which is
; not a client bug and is why the keyboard is the fallback rather than an
; error screen.
; FNGO -- commit and wait. NOT in the fixed tail any more: the frame engine took
; its room, and this bank is the only caller.
;
; The frames go on, blank, while it spins: without that, an appkey call sent
; no VSYNC for as long as it took.
;
; FNGO -- commit and wait. Returns A = FNE* (0 = the transaction completed).
;
; THE RULE EVERY PORT IN THIS FAMILY LEARNED THE HARD WAY: the next sequence
; number comes from the CART'S OWN persisted ACKSEQ + 1, never from a counter
; in RAM. A console RESET restarts this client and re-zeroes its variables but
; does NOT reset the cartridge -- there is no reset line on the connector at
; all, and the RESET switch is a bit in a RIOT register the cart never sees.
; A program-local counter would restart at 1, collide with a sequence already
; answered, and every later transaction would be dropped in silence.
FNGO:   lda     FNACKS
        clc
        adc     #1
        bne     FNGO1
        lda     #1              ; 0 is reserved as "never used"
FNGO1:  sta     FNSEQ
        ldx     #FR_SEQ
        jsr     FNRW            ; launching it is this single commit
        lda     FNTMO
        sta     FNCNT
FNGO2:  ldy     #0
FNGO3:  ldx     #0
        ; ACKSEQ is published LAST, after the reply, its length and the error
        ; code are all in place, so a match means everything behind it is
        ; already readable.
FNGO4:  jsr     FNFCHK          ; the frames go on, blank, while this spins
        lda     FNACKS
        cmp     FNSEQ
        beq     FNGO5
        dex
        bne     FNGO4
        dey
        bne     FNGO3
        dec     FNCNT
        bne     FNGO2
        lda     #FNEWAIT
        rts
FNGO5:  lda     FNERR
        rts


AKOPEN: pha                     ; the mode...
        txa
        pha                     ; ...and the key
        lda     #FNDEVF
        sta     FNDEV
        lda     #FCAKOPN
        sta     FNCMD
        lda     #0
        sta     FNNPR
        jsr     FNBEG
        lda     #(AKCREAT)&$FF
        sta     FNTX
        lda     #(AKCREAT)>>8
        sta     FNTX
        lda     #AKAPP
        sta     FNTX
        pla
        sta     FNTX            ; the key
        pla
        sta     FNTX            ; the mode
        lda     #0
        sta     FNTX            ; reserved, and not optional
        jsr     FNGO
        bne     AKOX
        jmp     FNACK
AKOX:   rts

; AKREAD -- the shared username into path buffer 1. Z set if there was one.
;
; The name goes straight from the reply into a cartridge path buffer: 128
; bytes of console RAM, of which the stack owns the top, cannot hold nine
; bytes it does not have to.
AKREAD: lda     #AKMRD
        ldx     #AKKEY
        jsr     AKOPEN
        bne     AKBAD

        lda     #FNDEVF
        sta     FNDEV
        lda     #FCAKRD
        sta     FNCMD
        lda     #0
        sta     FNNPR
        jsr     FNBEG
        jsr     FNGO
        bne     AKBAD
        jsr     FNACK
        bne     AKBAD
; The reply is a length word and then the value.
        lda     FNRPLY+0
        ora     FNRPLY+1
        beq     AKBAD           ; the slot is empty: type one
        lda     #PBNAME
        jsr     FNWSEL
        jsr     FNWRST
; The length word says how much there is; NAMEMAX is all the server takes,
; and a NUL inside it ends it too. A space is a '+', as the C client sends
; it: the lobby's keyboard offers spaces, and a raw one in the URL ends the
; request.
        lda     FNRPLY+1
        bne     AKRMAX
        lda     FNRPLY+0
        cmp     #NAMEMAX+1
        bcc     AKRLEN
AKRMAX: lda     #NAMEMAX
AKRLEN: sta     CDNLEN
        ldx     #0
AKR1:   lda     FNRPLY+2,x
        beq     AKR3
        cmp     #' '
        bne     AKR2
        lda     #'+'
AKR2:   sta     FNRSEL+FH_PATHC
        inx
        cpx     CDNLEN
        bne     AKR1
AKR3:   stx     CDNLEN
        txa
        beq     AKBAD           ; nothing before the NUL: type one
        lda     #0
        rts
AKBAD:  lda     #$FF
        rts

; AKWRITE -- store what was typed, so the next FujiNet game finds it.
; Best effort: a table works perfectly well without the slot being written.
AKWRITE: lda    #AKMWR
        ldx     #AKKEY
        jsr     AKOPEN
        bne     AKWX
        lda     #FNDEVF
        sta     FNDEV
        lda     #FCAKWR
        sta     FNCMD
        lda     #1
        sta     FNNPR
        jsr     FNBEG
        lda     CDNLEN
        jsr     FNPB
        lda     #PBNAME
        jsr     FNWSEL
        jsr     FNWRAW
        jsr     FNGO
AKWX:   rts

; AKCLR -- empty the lobby's server key, so a reboot does not sit us back down
; at the table we just left. Best effort.
AKCLR:  lda     #AKMWR
        ldx     #AKSRV
        jsr     AKOPEN
        bne     AKCX
        lda     #FNDEVF
        sta     FNDEV
        lda     #FCAKWR
        sta     FNCMD
        lda     #1
        sta     FNNPR
        jsr     FNBEG
        lda     #0
        jsr     FNPB            ; a length of nothing
        jmp     FNGO
AKCX:   rts

; SRVSET -- the server and the table, the way the lobby left them. C set if
; the lobby joined us to a table, with its id in PBTABLE. Either way the
; cartridge's third path buffer ends up holding the server url that BLDURL
; streams: the lobby's own when it gave one, the baked-in one when it did not.
;
; The lobby's value is the server url with "?table=<id>" on the end, which is
; what the C clients split.
SRVSET: jsr     SRVREAD
        tay                     ; 0 = there is one; CDTMP = where its '?' is
        lda     #FP_SEL2
        jsr     FNWSEL
        jsr     FNWRST
        cpy     #0
        bne     SRVDEF
        ldx     #2
SRV1:   jsr     FNFCHK
        cpx     CDTMP
        beq     SRV2
        lda     FNRPLY,x
        sta     FNRSEL+FH_PATHC
        inx
        bne     SRV1
SRV2:   lda     #PBTABLE
        jsr     FNWSEL
        jsr     FNWRST
        lda     CDTMP
        clc
        adc     #7              ; past "?table="
        tax
        ldy     #9              ; an id is eight characters and a NUL
        jsr     FNWRPL
        sec
        rts
SRVDEF: ldy     #0
SRVD1:  jsr     FNFCHK          ; a few hundred cycles, after an appkey call
        lda     UENDPT,y        ;   that may have run to the mark
        beq     SRVD2
        sta     FNRSEL+FH_PATHC
        iny
        bne     SRVD1
SRVD2:  clc
        rts

; SRVREAD -- the lobby's server key. A = 0 if it holds "<server>?table=<id>",
; and CDTMP is the offset of its '?' in the reply window.
SRVREAD: lda    #AKMRD
        ldx     #AKSRV
        jsr     AKOPEN
        bne     SRVBAD
        lda     #FNDEVF
        sta     FNDEV
        lda     #FCAKRD
        sta     FNCMD
        lda     #0
        sta     FNNPR
        jsr     FNBEG
        jsr     FNGO
        bne     SRVBAD
        jsr     FNACK
        bne     SRVBAD
        lda     FNRPLY+0
        ora     FNRPLY+1
        beq     SRVBAD          ; nothing written: no lobby, or we left
        ldx     #1
SRVQ:   inx
        beq     SRVBAD
        lda     FNRPLY,x
        beq     SRVBAD
        cmp     #'?'
        bne     SRVQ
        stx     CDTMP
        ldy     #0
SRVT:   inx
        lda     FNRPLY,x
        cmp     UTBL,y
        bne     SRVBAD
        iny
        cpy     #6
        bne     SRVT
        lda     FNRPLY+1,x      ; and something after it
        beq     SRVBAD
        lda     #0
        rts
SRVBAD: lda     #$FF
        rts

UTBL:   DB      "table="

        INCLUDE "../build/endpoint.inc"

NSTITL: DB      " YOUR NAME",0
NSLEN:  DB      " LEN ",0
NSHINT: DB      " FIRE TYPES   SELECT: OK OR CANCEL",0
NSMENU: DB      " YOUR NAME:",0
NSITEML: DB     (NSOK)&$FF,(NSNO)&$FF,(NSCLR)&$FF
NSITEMH: DB     (NSOK)>>8,(NSNO)>>8,(NSCLR)>>8
NSOK:   DB      "ACCEPT",0
NSNO:   DB      "CANCEL",0
NSCLR:  DB      "CLEAR",0

        INCLUDE "cdlib.inc"
        INCLUDE "state.inc"
        INCLUDE "cdisp36.inc"

        END
