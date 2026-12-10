; render.inc -- everything that COMPOSES the table.
;
; Two banks carry it. cdcomp has all of it, for the whole-table recompose
; after a poll, a chunk per frame (see cdcomp.asm). cdgame has only the bottom
; panel, for what a cursor key or the move clock repaints inside one vblank:
; the seats and the header are assembled into cdcomp alone, which is what
; leaves cdgame room to breathe.
;
; Nothing here reads input or decides anything: it composes rows into the
; cartridge and returns. The state it composes from is the reply window and
; zero page, both of which survive a bank switch. A row ends where its text
; does; the cartridge fills the rest with spaces.
; ---------------------------------------------------------------------------
; GFAIL -- a poll failed. Say so on the bottom panel and leave the table
; alone: the reply window still holds the last good state and it is still on
; screen.
GFAIL:  lda     #CWHITE
        sta     CDINK
        lda     #RBAR0
        jsr     FNROWA
        ldx     #(GSNET)&$FF
        ldy     #(GSNET)>>8
        jsr     FNSETP
        jsr     FNSTRA
        lda     CDERR
        jsr     GHEX
        lda     #' '
        jsr     FNCHR
        lda     CDSTEP
        clc
        adc     #'0'
        jsr     FNCHR
        jsr     FNENDR
        lda     #RBAR0+1
        jmp     GBCLR

; GHEX -- append A as two hex digits to the row being composed.
GHEX:   pha
        lsr     a
        lsr     a
        lsr     a
        lsr     a
        jsr     GHEX1
        pla
        and     #$0F
GHEX1:  cmp     #10
        bcc     GHEX2
        adc     #6              ; carry is set here, so this adds 7 in total
GHEX2:  adc     #'0'
        jmp     FNCHR

; GBCLR -- blank the rows from A to the bottom of the screen. Keeps Y.
GBCLR:  tax
GBCL1:  txa
        jsr     FNROWA
        jsr     FNENDR
        inx
        cpx     #TROWS
        bcc     GBCL1
        rts

        IF      CDBANK=BANKCMP
; ---------------------------------------------------------------------------
; GHEAD -- row 0: the title, and the pot in the last five columns.
GHEAD:  lda     #CWHITE
        sta     CDINK
        lda     #RHEAD
        jsr     FNROWA
        ldx     #(GSHEAD)&$FF
        ldy     #(GSHEAD)>>8
        jsr     FNSETP
        jsr     FNSTRA
        ldx     #GPOTLO
        jsr     CDSETN
        lda     #5
        jsr     CDDEC
        jmp     FNENDR

; ---------------------------------------------------------------------------
; GSEATA / GSEATB -- seat CDIDX, one row:
;
;    NAME....$PURSE  BET [[]] [][][][]
;
; in the seat's colour, which is where its status is carried: gold to act,
; white for you, grey for the others, dark for a seat that has folded or
; gone. Two decimal fields and a hand are more than one frame's vblank, so
; cdcomp composes the row in two halves on two frames: GSEATA begins it and
; GSEATB ends it. Nothing else sends a row in between, and the cartridge
; holds the row being composed until it ends. See cdcomp.asm.
GSEATA: lda     CDIDX
        clc
        adc     #RSEAT0
        jsr     FNROWA
        lda     CDIDX
        cmp     CDNPLR
        bcs     GSEMPTY

        ldx     CDIDX
        jsr     CDPLYR
        ldy     #PLSTAT
        lda     (FNPTRL),y
        cmp     #PSFOLD
        bcs     GSDIM           ; folded, or left
        lda     CDACT
        cmp     CDIDX
        beq     GSACT
        lda     CDIDX
        beq     GSYOU
        lda     #CGREY
        bne     GSCOL           ; always
GSYOU:  lda     #CWHITE
        bne     GSCOL           ; always
GSACT:  lda     #CGOLD
        bne     GSCOL           ; always
GSEMPTY: lda    #CDIM           ; an empty seat: a blank row, ended here
        sta     CDINK
        jmp     FNENDR
GSDIM:  lda     #CDIM
GSCOL:  sta     CDINK           ; FNENDR uses it, a frame from now

        lda     #' '
        jsr     FNCHR
        ldx     #8
        jsr     GNAME           ; columns 1-8
        lda     #'$'
        jsr     FNCHR
        ldy     #PLPRSLO
        jsr     CDPW
        lda     #5
        jmp     CDDEC           ; the purse, 10-14

GSEATB: lda     CDIDX
        cmp     CDNPLR
        bcs     GSB9            ; empty: GSEATA ended it
        ldx     CDIDX
        jsr     CDPLYR
        lda     #' '
        jsr     FNCHR
        ldy     #PLBETLO
        jsr     CDPW
        jsr     GCL4
        lda     #4
        jsr     CDDEC           ; the bet, 16-19
        lda     #' '
        jsr     FNCHR
        ldy     #PLHAND
        lda     (FNPTRL),y
        beq     GSB8            ; nothing dealt: the row ends at the bet
        jsr     GBRKT
        jsr     FNCHR           ; '[' or a space, 21
        jsr     GCARD           ; the hole card, CHOLE
        lda     CDTMP
        jsr     FNCHR           ; ']' or a space
        lda     #' '
        jsr     FNCHR
        lda     #4
        sta     CDTMP           ; the up cards, from CUP
GSB7:   lda     (FNPTRL),y
        beq     GSB8
        jsr     GCARD
        dec     CDTMP
        bne     GSB7
GSB8:   jmp     FNENDR
GSB9:   rts
        IF      1+8+1+5+1+4+1+1<>CHOLE
        FATAL   "the hole card is not where CHOLE says"
        ENDIF
        IF      CHOLE+2+2<>CUP
        FATAL   "the up cards are not where CUP says"
        ENDIF
        IF      (CHOLE&1)<>0 || (CUP&1)<>0
        FATAL   "a card must start on an even column"
        ENDIF
        IF      CUP+2*4>TCOLS
        FATAL   "the up cards run off the row"
        ENDIF

; GBRKT -- the brackets round the hole card, whose rank is in A: A = the
; column before it, CDTMP = the column after. Your own hole card is shown to
; you and to nobody else until the showdown, so it is the one every platform's
; client marks: here with '[' and ']' a card tall, in the cells either side of
; the tile. A '?' is never yours to see -- a spectator's seat 0 -- so it
; gets spaces, as every other seat does.
GBRKT:  ldx     #' '
        cmp     #'?'
        beq     GBK1            ; hidden from you too
        lda     CDIDX
        bne     GBK1            ; not you
        lda     CDROUND
        cmp     #5
        beq     GBK1            ; the showdown: everyone sees it
        ldx     #CARDRB
        stx     CDTMP
        lda     #CARDLB
        rts
GBK1:   stx     CDTMP
        txa
        rts

; GCL4 -- clamp CDNUM to 9999, for the bet's four columns. A clamped 9999 is
; honest where a truncated 1234-out-of-12345 is a lie about an order of
; magnitude.
GCL4:   lda     CDNUM1
        cmp     #(10000)>>8
        bcc     GCL4X
        bne     GCL4C
        lda     CDNUM0
        cmp     #(10000)&$FF
        bcc     GCL4X
GCL4C:  lda     #(9999)&$FF
        sta     CDNUM0
        lda     #(9999)>>8
        sta     CDNUM1
GCL4X:  rts

; GCARD -- the card at (FNPTRL),Y as a card tile, a column pair (cards.inc):
; the face, CARDA plus the rank's place in A 2-9 T J Q K, then the pip,
; CARDPIP plus the suit's place in GSUITS. A '?' -- a card the server does
; not show you -- is the back and a space. Y moves on to the next card.
;
; The wire's ranks are lower case, "23456789tjqka": a digit's face is its
; value less one, the letters come from GRLET.
GCARD:  lda     (FNPTRL),y      ; the rank
        cmp     #'2'
        bcc     GCBACK
        cmp     #'9'+1
        bcs     GCLET
        sbc     #'1'-1          ; the carry is clear: '2' is 1, '9' is 8
        jmp     GCFACE
GCLET:  ldx     #GRLETN-1
GCL1:   cmp     GRLET,x
        beq     GCL2
        dex
        bpl     GCL1
GCBACK: lda     #CARDBK         ; '?', or anything else: the back
        jsr     FNCHR
        lda     #' '
        bne     GCD6            ; always
GCL2:   lda     GRLIX,x
GCFACE: clc
        adc     #CARDA
        jsr     FNCHR
        iny
        lda     (FNPTRL),y      ; the suit
        dey
        ldx     #3
GCD4:   cmp     GSUITS,x
        beq     GCD5
        dex
        bpl     GCD4
        lda     #' '            ; no suit: the face alone
        bne     GCD6            ; always
GCD5:   txa
        clc
        adc     #CARDPIP
GCD6:   jsr     FNCHR
        iny
        iny
        rts

GSUITS: DB      "hdcs"          ; CARDPIP's order
GRLET:  DB      "atjqk"         ; the letter ranks...
GRLETN  EQU     *-GRLET
GRLIX:  DB      0,9,10,11,12    ; ...and their faces, less CARDA
GSHEAD: DB      " 5 CARD STUD               POT ",0
        IF      GSHEAD+31<>*-1
        FATAL   "the pot must end in the last column"
        ENDIF
        ENDIF

; GNAME -- append X characters of the seat's name, space-padded to X.
;
; The server sends name[9] space-padded. Stopping at the pad as well as at the
; NUL is what keeps a short name from dragging the padding into the display.
GNAME:  ldy     #PLNAME
GNAM1:  lda     (FNPTRL),y
        beq     GNAM2
        cmp     #' '
        beq     GNAM2
        sta     FNRSEL+FH_TCHR
        iny
        dex
        bne     GNAM1
        rts
GNAM2:  lda     #' '
        sta     FNRSEL+FH_TCHR
        dex
        bne     GNAM2
        rts

; ---------------------------------------------------------------------------
; GMYTRN -- Z set if it is your turn to act.
;
; activePlayer 0 is you, $FF is nobody. A spectator never acts, and neither
; does anyone the server has offered no moves.
GMYTRN: lda     CDVIEW
        bne     GMT1
        lda     CDACT
        bne     GMT1
        lda     CDNMV
        beq     GMT1
        lda     #0
        rts
GMT1:   lda     #1
        rts

; ---------------------------------------------------------------------------
; GBAR -- the bottom panel, five rows.
GBAR:   lda     #CWHITE
        sta     CDINK
        lda     CDLRPG
        beq     GBAR1
        rts                     ; the banner is up: it stays as it was drawn
GBAR1:  jsr     GMYTRN
        beq     GBMENU
        jmp     GBWAIT

; The move menu, one move a row. The selected one has '>' in column 0, which
; is what puts the cartridge's red bar under it, and the move clock beside
; its name. Five rows hold all five moves the wire can carry.
GBMENU: lda     CDSEL
        cmp     CDNMV
        bcc     GBM1
        lda     #0
        sta     CDSEL
GBM1:   lda     #0
        sta     CDIDX
GBM2:   jsr     GBROW
        inc     CDIDX
        lda     CDIDX
        cmp     #NBARROW
        bne     GBM2
        rts

; GBONE -- move row CDIDX alone, for a cursor key or the clock's tick: the
; whole menu is most of a vblank, one row a fraction of it. Nothing while the
; banner holds the panel.
GBONE:  lda     CDLRPG
        bne     GBR9X
; GBROW -- move row CDIDX: a blank row past the last move.
GBROW:  lda     CDIDX
        clc
        adc     #RBAR0
        jsr     FNROWA
        lda     CDIDX
        cmp     CDNMV
        bcs     GBR9            ; past the last move: a blank row
        cmp     CDSEL
        beq     GBR3
        lda     #' '
        jsr     FNCHR
        lda     CDIDX
        jsr     GMVOFF
        ldy     #10
        jsr     FNRPLA
        jmp     GBR9
GBR3:   lda     #'>'
        jsr     FNCHR
        lda     CDIDX
        jsr     GMVOFF
        ldy     #10             ; validMoves[i].name is ten bytes, padded to
        jsr     FNRPLA          ;   ten so the clock lands in one place
        lda     #' '
        jsr     FNCHR
; The clock, two digits. Not CDDEC: that is five subtractions a digit and the
; clock repaints every second.
        lda     CDCLK
        cmp     #100
        bcc     GBR4
        lda     #99
GBR4:   ldx     #'0'-1
        sec
GBR5:   inx
        sbc     #10
        bcs     GBR5
        adc     #10+'0'
        pha
        txa
        jsr     FNCHR
        pla
        jsr     FNCHR
GBR9:   jmp     FNENDR
GBR9X:  rts

; GMVOFF -- X = the reply offset of move A's name. Every move slot is inside
; the first 256 bytes of the reply, so one byte of index reaches all five.
GMVOFF: sta     CDTMP
        asl     a               ; i*2
        asl     a               ; i*4
        asl     a               ; i*8
        clc
        adc     CDTMP           ; i*9
        adc     CDTMP           ; i*10
        adc     CDTMP           ; i*11
        adc     CDTMP           ; i*12
        adc     CDTMP           ; i*13 = i*MVSTRID
        clc
        adc     #GMOVES+MVNAME
        tax
        rts

; Not your turn: who the table is waiting on, or where the hand is.
GBWAIT: lda     #RBAR0
        jsr     FNROWA
        lda     CDVIEW
        beq     GBW1
        ldx     #(GSVIEW)&$FF
        ldy     #(GSVIEW)>>8
        jmp     GBW3
GBW1:   lda     CDACT
        bmi     GBW2            ; $FF: nobody is to act
        ldx     #(GSWAIT)&$FF
        ldy     #(GSWAIT)>>8
        jmp     GBW3
GBW2:   ldx     #(GSRND)&$FF
        ldy     #(GSRND)>>8
GBW3:   jsr     FNSETP
        jsr     FNSTRA
; Then the seat, or the round.
        lda     CDACT
        cmp     #MAXPLYR
        bcs     GBW4            ; $FF fails this too
        tax
        jsr     CDPLYR
        ldx     #8
        jsr     GNAME
        jmp     GBW5
GBW4:   lda     CDROUND
        clc
        adc     #'0'
        jsr     FNCHR
GBW5:   jsr     FNENDR
        lda     #RBAR0+1
        jmp     GBCLR

; ---------------------------------------------------------------------------
; The end-of-hand banner.
;
        IF      CDBANK=BANKCMP
; Fired on a CHECKSUM of lastResult, not on the round. Triggering off the
; round is wrong twice over: at a small table where everyone folds, the server
; finishes the hand and deals the next one without the round ever leaving 1,
; so there is no edge to see -- and even at a full table the showdown can fall
; between two polls. What always changes is lastResult itself. A checksum can
; collide, in which case one banner is missed.
GLRCHK: ldx     #0
        lda     #0
GLR1:   clc
        adc     FNRPLY+GLAST,x
        inx
        cpx     #20
        bne     GLR1
        cmp     CDLRSUM
        beq     GLR3            ; nothing new
        sta     CDLRSUM
; An empty lastResult is not a result. The first poll after sitting down arms
; the baseline without announcing it, which is what CDLRSUM starting at zero
; does for free: a NUL-padded field sums to zero and matches.
        lda     FNRPLY+GLAST
        beq     GLR3
        lda     #1
        sta     CDLRPG
        lda     #LRHOLD
        sta     CDLRHLD
        lda     #SNDEND
        jsr     SNDFIRE
        sec                     ; a new banner
        rts
GLR3:   clc
        rts

; GCUES -- the sound cues, on edges rather than on states.
GCUES:  lda     CDROUND
        cmp     CDPRVRD
        beq     GC1
        sta     CDPRVRD
        lda     #SNDDEAL
        jsr     SNDFIRE
GC1:    rts
        ENDIF

; GLRNEXT -- the hold expired. lastResult is at most eighty bytes, and five
; rows of thirty-six hold it whole, so there is no second page: the banner
; goes and the panel comes back.
GLRNEXT: lda    #0
        sta     CDLRPG
        jmp     GBAR

        IF      CDBANK=BANKCMP
; GBLRI, GBLROW -- the banner, broken at word boundaries over the panel's
; rows, a row a call: a row of it is most of a frame's vblank. GBLRI starts
; it; each GBLROW draws row CDIDX and returns CDIDX past it. FNPTRL/H carries
; the place in the message from one call to the next.
GBLRI:  lda     #(FNRPLY+GLAST)&$FF
        sta     FNPTRL
        lda     #(FNRPLY+GLAST)>>8
        sta     FNPTRH
        lda     #RBAR0
        sta     CDIDX
        lda     #CWHITE
        sta     CDINK
        rts

GBLROW: lda     CDIDX
        jsr     FNROWA
        lda     #' '            ; column 0, as every other row leaves it
        jsr     FNCHR
        ldy     #0
        lda     (FNPTRL),y
        beq     GBLRD           ; the message has ended: a blank row
        jsr     GLRLEN
        sta     CDTMP
        ldy     #0
GBLRE:  lda     (FNPTRL),y
        sta     FNRSEL+FH_TCHR
        iny
        cpy     CDTMP
        bcc     GBLRE
        lda     CDTMP
        jsr     GLRADV
GBLRD:  jsr     FNENDR
        inc     CDIDX
        lda     CDIDX
        rts

; GLRLEN -- A = how many characters at FNPTRL/H go on one row, at least one:
; all of them up to the NUL if the message ends inside the row; otherwise
; GLRW, or up to the last space if the edge would cut a word. A word longer
; than the row still breaks hard -- there is nowhere else for it to go.
GLRW    EQU     TCOLS-1         ; column 0 is left blank
GLRLEN: ldy     #0
GLL1:   lda     (FNPTRL),y
        beq     GLLEND          ; the message ends inside this row
        iny
        cpy     #GLRW
        bne     GLL1
        lda     (FNPTRL),y      ; the character just past a full row
        beq     GLLEND
        cmp     #' '
        beq     GLLEND          ; it breaks cleanly anyway
        dey
GLL2:   lda     (FNPTRL),y
        cmp     #' '
        beq     GLLEND          ; the space itself is dropped by GLRADV
        dey
        bne     GLL2
        ldy     #GLRW
GLLEND: tya
        rts

; GLRADV -- FNPTRL/H += A, then past a space if the break landed on one.
GLRADV: clc
        adc     FNPTRL
        sta     FNPTRL
        bcc     GLRA1
        inc     FNPTRH
GLRA1:  ldy     #0
        lda     (FNPTRL),y
        cmp     #' '
        bne     GLRA2
        inc     FNPTRL
        bne     GLRA2
        inc     FNPTRH
GLRA2:  rts

        ENDIF

GSNET:  DB      " NET ERR ",0
GSWAIT: DB      " WAITING ON ",0
GSRND:  DB      " ROUND ",0
GSVIEW: DB      " VIEWING ",0
