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

PAD3    EQU     $81
SAVSP   EQU     $82

        INCLUDE "fujinet.inc"
        INCLUDE "cddefs.inc"

CDBANK  EQU     BANKNAM
CDHASUI EQU     1
CDHASED EQU     1
CDHASNET EQU    0               ; appkeys are FUJI device calls, not N:

        INCLUDE "../build/tail.inc"

NAMEMAX EQU     8               ; the server's field is nine with the NUL

; The keyboard's grid: three rows of twelve, which is A-Z and 0-9 exactly,
; then a row of three control cells. Twelve columns will not hold a
; conventional four-by-sixteen keyboard, and 36 is the number that comes out
; even.
KGRIDW  EQU     12
KGRIDH  EQU     3
KCELLS  EQU     KGRIDW*KGRIDH
KOK     EQU     KCELLS+0
KDEL    EQU     KCELLS+1
KSPC    EQU     KCELLS+2
KLAST   EQU     KCELLS+2

RNTITL  EQU     0
RNNAME  EQU     3
RNGRID  EQU     6               ; three rows: 6, 7, 8
RNCTRL  EQU     11
RNPICK  EQU     14
RNFOOT  EQU     19

        ORG     $1000

NMENTRY: lda    CDENT
        cmp     #ENCLRK
        bne     NMENT1
        jmp     NMCLR
NMENT1: lda     #2
        sta     VBLANK
        jsr     DINIT
        jsr     FNCLS
        jsr     CDINKW

; Ask the cartridge's adapter for the shared username.
        jsr     AKREAD
        bne     NMEDIT          ; no appkey, or an empty one: type it
        jmp     NMDONE

; ---------------------------------------------------------------------------
; The keyboard.
NMEDIT: lda     #0
        sta     CDSEL
        sta     CDNLEN
        lda     #PBNAME
        jsr     FNWSEL
        jsr     FNWRST
        jsr     NMDRAW
        jmp     DLOOP

APPVBL: jsr     INREPT
        sta     CDINP
        and     #IN_LEFT
        beq     NAV1
        lda     CDSEL
        beq     NAV1
        dec     CDSEL
        jsr     NMDRAW
NAV1:   lda     CDINP
        and     #IN_RIGHT
        beq     NAV2
        lda     CDSEL
        cmp     #KLAST
        bcs     NAV2
        inc     CDSEL
        jsr     NMDRAW
NAV2:   lda     CDINP
        and     #IN_UP
        beq     NAV3
        lda     CDSEL
        sec
        sbc     #KGRIDW
        bcc     NAV3
        sta     CDSEL
        jsr     NMDRAW
NAV3:   lda     CDINP
        and     #IN_DOWN
        beq     NAV4
; DOWN out of the last grid row always lands on OK, whatever column it
; started in. The control row is three cells wide against the grid's twelve,
; so a straight +12 reaches OK, DEL or SPC depending on where you happened to
; be and nothing at all from nine of the twelve columns -- which reads as a
; stuck cursor rather than as a boundary, and put a space on the end of a name
; that was trying to press OK.
        lda     CDSEL
        cmp     #KCELLS
        bcs     NAV4            ; already on the control row: nowhere below
        cmp     #KCELLS-KGRIDW
        bcc     NAV3B           ; not in the last grid row: a plain row step
        lda     #KOK
        jmp     NAV3A
NAV3B:  clc
        adc     #KGRIDW
NAV3A:  sta     CDSEL
        jsr     NMDRAW
NAV4:   lda     CDINP
        and     #IN_FIRE
        beq     NAV5
        jmp     NMFIRE
NAV5:   rts

; ---------------------------------------------------------------------------
NMFIRE: lda     CDSEL
        cmp     #KOK
        beq     NMOK
        cmp     #KDEL
        beq     NMBS
        cmp     #KSPC
        bne     NMCHR
        lda     #' '
        jmp     NMADD
NMCHR:  jsr     NMGLYPH
NMADD:  ldx     CDNLEN
        cpx     #NAMEMAX
        bcs     NMR
        sta     FNRSEL+FH_PATHC
        inc     CDNLEN
        jmp     NMDRAW
NMBS:   lda     CDNLEN
        beq     NMR
        jsr     FNWPOP
        dec     CDNLEN
        jmp     NMDRAW
NMR:    rts

; OK with nothing typed is not OK: the server would see an empty player.
NMOK:   lda     CDNLEN
        beq     NMR
        jsr     AKWRITE         ; best effort: the table works without it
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

; NMGLYPH -- A = the character at grid cell CDSEL.
NMGLYPH: ldx    CDSEL
        lda     KCHARS,x
        rts

; ---------------------------------------------------------------------------
; NMDRAW -- the whole keyboard.
NMDRAW: lda     #RNTITL
        jsr     FNROWA
        ldx     #(NSTITL)&$FF
        ldy     #(NSTITL)>>8
        jsr     FNSETP
        jsr     FNSTRA
        jsr     FNENDR

; What has been typed, rendered by the CARTRIDGE out of the buffer holding it.
; The console cannot read that buffer back -- the page it is written through is
; write-only -- so FB_PATH is the only way to see it at all.
        lda     #PBNAME
        jsr     FNWSEL
        lda     #0
        sta     FNRSEL+FH_BSL
        sta     FNRSEL+FH_BSH
        sta     FNRSEL+FH_BDH
        lda     #RNNAME
        sta     FNRSEL+FH_BDL
        lda     #FNTCOL
        sta     FNRSEL+FH_BCNT
        lda     #FB_PATH
        sta     FNRSEL+FH_BGO

; The grid.
        lda     #0
        sta     CDIDX
NMD1:   lda     CDIDX
        clc
        adc     #RNGRID
        jsr     FNROWA
        lda     CDIDX
        asl     a
        asl     a
        sta     CDTMP           ; row * 4
        asl     a               ; row * 8
        clc
        adc     CDTMP           ; row * 12
        tax
        ldy     #KGRIDW
NMD2:   lda     KCHARS,x
        sta     FNRSEL+FH_TCHR
        inx
        dey
        bne     NMD2
        jsr     FNENDR
        inc     CDIDX
        lda     CDIDX
        cmp     #KGRIDH
        bne     NMD1

        lda     #RNCTRL
        jsr     FNROWA
        ldx     #(NSCTRL)&$FF
        ldy     #(NSCTRL)>>8
        jsr     FNSETP
        jsr     FNSTRA
        jsr     FNENDR

; The cursor. A whole-row red bar says WHICH ROW, and this row says which cell
; in it -- there is no inverse video on this machine and no per-cell colour,
; so one highlight cannot say both.
        lda     #RNPICK
        jsr     FNROWA
        lda     #'>'
        jsr     FNCHR
        lda     CDSEL
        cmp     #KCELLS
        bcs     NMD3
        jsr     NMGLYPH
        jsr     FNCHR
        lda     #'<'
        jsr     FNCHR
        jmp     NMD4
NMD3:   sec
        sbc     #KCELLS
        asl     a
        asl     a               ; four bytes a control word
        tax
        ldy     #4
NMD3A:  lda     NSCTLW,x
        sta     FNRSEL+FH_TCHR
        inx
        dey
        bne     NMD3A
NMD4:   jsr     FNENDR

; Which row the bar is on.
        lda     CDSEL
        cmp     #KCELLS
        bcc     NMD5
        lda     #RNCTRL
        sta     CDBAR
        jmp     NMD6
NMD5:   ldx     #0
NMD5A:  cmp     #KGRIDW
        bcc     NMD5B
        sec
        sbc     #KGRIDW
        inx
        jmp     NMD5A
NMD5B:  txa
        clc
        adc     #RNGRID
        sta     CDBAR
NMD6:   lda     #RNFOOT
        jsr     FNROWA
        ldx     #(NSFOOT)&$FF
        ldy     #(NSFOOT)>>8
        jsr     FNSETP
        jsr     FNSTRA
        jmp     FNENDR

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
; A space is a '+', as the C client sends it: the lobby's keyboard offers
; spaces, and a raw one in the URL ends the request.
        ldx     #2
        ldy     #NAMEMAX+1
AKR1:   lda     FNRPLY,x
        beq     AKR3
        cmp     #' '
        bne     AKR2
        lda     #'+'
AKR2:   sta     FNRSEL+FH_PATHC
        inx
        dey
        bne     AKR1
AKR3:   lda     #0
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
SRV1:   cpx     CDTMP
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
SRVD1:  lda     UENDPT,y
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

NSTITL: DB      "YOUR NAME",0
NSCTRL: DB      "OK  DEL SPC",0
NSCTLW: DB      "OK  DEL SPC "
NSFOOT: DB      "FIRE PICKS",0
; A-Z then 0-9: thirty-six cells in three rows of twelve, which is the one
; shape that comes out even in this many columns.
KCHARS: DB      "ABCDEFGHIJKL"
        DB      "MNOPQRSTUVWX"
        DB      "YZ0123456789"

CDBGT:  DB      CBLACK,CBLACK,CBLACK,CBLACK,CBLACK,CBLACK
        DB      CBLACK,CBLACK,CBLACK,CBLACK,CBLACK,CBLACK
        DB      CBLACK,CBLACK,CBLACK,CBLACK,CBLACK,CBLACK
        DB      CBLACK,CBLACK,CBLACK
        DB      CGREEN

        INCLUDE "cdlib.inc"
        INCLUDE "state.inc"
        INCLUDE "cdisp.inc"

        END
