; cdlobby.asm -- bank 0: the cold start and the table list.
;
; Bank 0 by construction: the cold stub in the fixed tail sends the console
; here, because it is the only bank whose number the stub can know before
; anything has run.

        CPU     6502
        INCLUDE "vcs.inc"


        INCLUDE "fujinet.inc"
        INCLUDE "cddefs.inc"

CDBANK  EQU     BANKLOB
CDHASUI EQU     1
CDHASED EQU     1               ; it writes the joined table's id into a
                                ;   cartridge path buffer
CDHASNET EQU    0               ; BANKNET fetches for it

        INCLUDE "../build/tail.inc"

        ORG     $1000

; ---------------------------------------------------------------------------
LENTRY: lda     #2
        sta     VBLANK
        lda     CDENT
        cmp     #ENCOLD
        beq     LCOLD
        jmp     LWARM

; ---------------------------------------------------------------------------
; The cold start proper. The stub in the tail does only what has to be done
; from an address every bank can see -- the arming pair and the bank switch --
; because the tail is 220 bytes and the shared transport wants 160 of them.
; The rest is here.
LCOLD:  ldx     #$FF
        txs
        lda     #0
LCL1:   sta     $80,x           ; RAM only: $00-$7F is the TIA
        dex
        bne     LCL1
        sta     $80
        lda     #2
        sta     VBLANK
        sta     AUDV0
        sta     AUDV1

; THE CARTRIDGE'S PATH BUFFERS SURVIVE A CONSOLE RESET -- there is no reset
; line on this connector and the cart never sees the switch -- so a client
; that assumes they are empty comes back from a RESET with the last session's
; player name still in its URLs. Empty all four and leave a known one
; selected.
        ldx     #FP_SEL3
LCL2:   txa
        sta     FNRSEL+FH_PATHO
        lda     #FP_RST
        sta     FNRSEL+FH_PATHO
        dex
        cpx     #FP_SEL0-1
        bne     LCL2

        jsr     FNARM           ; harmless twice, and cheap insurance
        jsr     FNCHK
        beq     LGOT
; No cartridge means no character generator either, so there is nothing to say
; it with. A red screen is the whole message.
        lda     #CRED
        sta     COLUBK
        lda     #0
        sta     VBLANK
LHALT:  jmp     LHALT

; The cartridge draws for the 36-column kernel from here on, and keeps it on
; across every bank switch, so this is the only bank that turns it on or lays
; the felt. A RESET comes back through here too; turning it on again keeps
; what it had.
LGOT:   jsr     DINIT
        jsr     K36ON
        jsr     LFELT
        jsr     LCARDS
        lda     #CWHITE
        sta     CDINK
        jsr     FNCLS
        lda     #ENNAME
        sta     CDENT
        lda     #BANKNAM
        jmp     CDGOTO

; K36ON -- the cartridge renders for the 36-column kernel. No band.
;
; The first turn-on writes all fourteen banks of kernel code before the cart
; answers, and a kernel bank selected before then is open bus: the console
; would jump into nothing. So the wait does not stop at FNBGO's 256 polls; it
; runs on, in blank frames, for a second and more.
K36ON:  lda     #1
        sta     FNRSEL+FH_BSL
        lda     #$FF
        sta     FNRSEL+FH_BSH
        lda     #FB_K36
        jsr     FNBGO
        ldy     #0
K36W1:  lda     FNBGEN
        cmp     CDGEN
        bne     K36W9
        jsr     FNFCHK          ; keeps X and Y
        dex
        bne     K36W1
        dey
        bne     K36W1
K36W9:  rts

; LFELT -- every row's background, and the selection bar's: the felt in two
; greens by turns under a darker header, and a red bar. They are the
; cartridge's from here on.
LFELT:  ldx     #0
LFE1:   stx     FNRSEL+FH_BDL
        lda     LFELTT,x
        sta     FNRSEL+FH_BCNT
        lda     #FB_K36BG
        jsr     FNBGO
        inx
        cpx     #TROWS
        bcc     LFE1
        lda     #K36BAR
        sta     FNRSEL+FH_BDL
        lda     #CRED
        sta     FNRSEL+FH_BCNT
        lda     #FB_K36BG
        jmp     FNBGO

; LCARDS -- hand the cartridge this client's card glyphs, from this bank.
; They are the cartridge's until the kernel goes off, like the felt.
LCARDS: lda     #(CARDGLY)&$FF
        sta     FNRSEL+FH_BSL
        lda     #(CARDGLY)>>8
        sta     FNRSEL+FH_BSH
        lda     #CARDBK
        sta     FNRSEL+FH_BDL
        lda     #BANKLOB
        sta     FNRSEL+FH_BDH
        lda     #NCARDG
        sta     FNRSEL+FH_BCNT
        lda     #FB_K36GLY
        jmp     FNBGO

        INCLUDE "cards.inc"
        IF      CARDEND-CARDGLY<>NCARDG*K36GLEN
        FATAL   "cards.inc is not NCARDG glyphs"
        ENDIF

LFELTT: DB      CFELT0
        REPT    (TROWS-2)/2
        DB      CFELT1,CFELT2
        ENDM
        DB      CFELT1
        IF      *-LFELTT<>TROWS
        FATAL   "LFELTT is not a colour a row"
        ENDIF

; ---------------------------------------------------------------------------
; Back from a /tables fetch, or from a redraw.
; THE CARTRIDGE'S ROWS SURVIVE A BANK SWITCH. Coming back here from a table
; without clearing left the game's seat rows and its move menu showing under
; the lobby's title and footer -- and the lobby paints only the rows it uses,
; so nothing else would ever cover them.
LWARM:  lda     #CWHITE
        sta     CDINK
        jsr     FNCLS
        lda     #0
        sta     CDSEL
        jsr     LDRAW           ; the WHOLE list. LDROW is one row of it.
        jmp     DLOOP

; ---------------------------------------------------------------------------
APPVBL: jsr     INREPT
        sta     CDINP
        and     #IN_UP
        beq     LAV1
        lda     CDSEL
        beq     LAV1
        dec     CDSEL
        jmp     LDSEL
LAV1:   lda     CDINP
        and     #IN_DOWN
        beq     LAV2
        lda     CDSEL
        clc
        adc     #1
        cmp     CDCNT
        bcs     LAV2
        sta     CDSEL
        sec                     ; the row left is the one above
        sbc     #1
        jmp     LDSEL2
LAV2:   lda     CDINP
        and     #IN_RIGHT
        beq     LAV3
        lda     #ENTABLE        ; list again
        sta     CDENT
        lda     #BANKNET
        jmp     CDGOTO
LAV3:   lda     CDINP
        and     #IN_SEL
        beq     LAV4
        lda     #ENEDIT         ; change the name
        sta     CDENT
        lda     #BANKNAM
        jmp     CDGOTO
LAV4:   lda     CDINP
        and     #IN_FIRE
        beq     LAV5
        lda     CDCNT
        beq     LAV5
        jmp     LJOIN
LAV5:   rts

; ---------------------------------------------------------------------------
; LJOIN -- take the selected table's id into path buffer 0 and sit down.
;
; This is one of exactly two strings this client copies out of a reply, and it
; goes into the CARTRIDGE, not into console RAM: it has to survive every
; /state poll after it, and each poll repaints the window it came from. Nine
; bytes is more than the 128 can spare and the cartridge holds 256 for free.
;
; The field is fixed-width and space-padded, so it is pushed up to its NUL and
; never through it -- padding in the middle of a URL corrupts the request.
LJOIN:  lda     #PBTABLE
        jsr     FNWSEL
        jsr     FNWRST
        jsr     LTBPTR          ; FNPTRL/H -> the record
        ldy     #TBID
        ldx     #9
LJ1:    lda     (FNPTRL),y
        beq     LJ2
        cmp     #' '
        beq     LJ2
        sta     FNRSEL+FH_PATHC
        iny
        dex
        bne     LJ1
LJ2:    lda     #ENGCOLD
        sta     CDENT
        lda     #BANKGAM
        jmp     CDGOTO

; LTBPTR -- FNPTRL/H points at table CDSEL's record; LTBX at table X's.
;
; The records start at offset ONE, after the count byte, and are 36 bytes
; apart -- so the tenth one is past 256 and this has to be a pointer. Dividing
; the reply length by the stride to get the count looks equivalent to reading
; that first byte and is not: 181 bytes is 1 + 5*36, and the division says 5
; only by accident of rounding.
LTBPTR: ldx     CDSEL
LTBX:   lda     #(FNRPLY+1)&$FF
        sta     FNPTRL
        lda     #(FNRPLY+1)>>8
        sta     FNPTRH
        cpx     #0
        beq     LTB2
LTB1:   lda     FNPTRL
        clc
        adc     #TBSTRID
        sta     FNPTRL
        bcc     LTB1A
        inc     FNPTRH
LTB1A:  dex
        bne     LTB1
LTB2:   rts

; ---------------------------------------------------------------------------
; LDRAW -- the whole lobby:
;
;    0   5 CARD STUD
;    2  >TABLE NAME              1 / 8     one table a row, '>' on the
;   ..                                     selection, which is what puts the
;   11                                     cartridge's red bar under it
;   12  NO TABLES, when there are none
;   13  the keys
LDRAW:  lda     #RLTITL
        ldx     #(LSTITL)&$FF
        ldy     #(LSTITL)>>8
        jsr     FNSROW
        lda     #0
        sta     CDIDX
LD1:    lda     CDIDX
        jsr     LDROW
        inc     CDIDX
        lda     CDIDX
        cmp     #MAXTBL
        bne     LD1
; An empty lobby is a real answer, not a failure. Say so and offer the retry.
        lda     #RLNONE
        jsr     FNROWA
        lda     CDCNT
        bne     LD2
        ldx     #(LSNONE)&$FF
        ldy     #(LSNONE)>>8
        jsr     FNSETP
        jsr     FNSTRA
LD2:    jsr     FNENDR
        lda     #RLFOOT
        ldx     #(LSFOOT)&$FF
        ldy     #(LSFOOT)>>8
        jmp     FNSROW

; ---------------------------------------------------------------------------
; LDSEL -- the cursor moved up, and nothing else did: the row it left, below
; it, and the row it is on are the only ones that can have changed. LDSEL2 is
; the same with the row left in A. A whole LDRAW is several frames' vblank,
; and the overrun would make the keypress blink.
LDSEL:  lda     CDSEL
        clc
        adc     #1
LDSEL2: jsr     LDROW
        lda     CDSEL
        jmp     LDROW

; LDROW -- table A's row: '>' if it is the selection, its name, and the seats
; it has, which the server sends ready-made as "cur / max". Past the end of
; the list, a blank row. Clobbers CDTMP, X and Y.
LDROW:  sta     CDTMP
        clc
        adc     #RLIST0
        jsr     FNROWA
        lda     CDTMP
        cmp     CDCNT
        bcs     LDR9
        cmp     CDSEL
        bne     LDR1
        lda     #'>'
        bne     LDR2            ; always
LDR1:   lda     #' '
LDR2:   jsr     FNCHR
        ldx     CDTMP
        jsr     LTBX
        ldy     #TBNAME
        ldx     #TBNMLEN
LDR3:   lda     (FNPTRL),y
        beq     LDR4
        sta     FNRSEL+FH_TCHR
        iny
        dex
        bne     LDR3
        beq     LDR5            ; always
LDR4:   lda     #' '
        sta     FNRSEL+FH_TCHR
        dex
        bne     LDR4
LDR5:   jsr     FNFCHK          ; half a row in: a frame checkpoint, for the
        lda     #' '            ;   whole-list draw that runs past the mark
        jsr     FNCHR
        jsr     FNCHR
        ldy     #TBPLYRS
        ldx     #6
LDR6:   lda     (FNPTRL),y
        beq     LDR9
        sta     FNRSEL+FH_TCHR
        iny
        dex
        bne     LDR6
LDR9:   jmp     FNENDR

RLTITL  EQU     0
RLIST0  EQU     2               ; the bar can be on row 2 and below
RLNONE  EQU     RLIST0+MAXTBL
RLFOOT  EQU     TROWS-1
TBNMLEN EQU     21

LSTITL: DB      " 5 CARD STUD",0
LSNONE: DB      " NO TABLES",0
LSFOOT: DB      " FIRE SIT  RIGHT LIST  SELECT NAME",0

        INCLUDE "cdlib.inc"
        INCLUDE "state.inc"
        INCLUDE "cdisp36.inc"

        END
