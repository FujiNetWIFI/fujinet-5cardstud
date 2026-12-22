; cdmenu.asm -- bank 3: the in-game menu and the help screen.
;
; Reached by the RESET switch at the table, or by pushing the stick LEFT. The
; 2600 has one button and four directions and no keypad, and the move menu
; already owns up, down and fire -- so left is what is left of the stick, and
; RESET is the only labelled button going spare. It is a SWITCH on this
; console, SWCHB bit 0, which the program reads: it restarts nothing, and what
; it means is the client's to choose. Both gestures also back OUT of here, for
; the same reason a door opens both ways.

        CPU     6502
        INCLUDE "vcs.inc"


        INCLUDE "fujinet.inc"
        INCLUDE "cddefs.inc"

CDBANK  EQU     BANKMNU
CDHASUI EQU     1
CDHASED EQU     0
CDHASNET EQU    0               ; /leave is BANKNET's, like every request

        INCLUDE "../build/tail.inc"

RMTITL  EQU     0
RMITEM0 EQU     3
NMITEMS EQU     3

MIRES   EQU     0               ; resume
MIHELP  EQU     1               ; how to play
MILEAVE EQU     2               ; leave the table

        ORG     $1000

MENTRY: lda     #2
        sta     VBLANK
        lda     #CWHITE
        sta     CDINK
        jsr     FNCLS
        lda     #0
        sta     CDSEL
        sta     CDMHELP
        jsr     MDRAW
        jmp     DLOOP

APPVBL: jsr     INREPT
        sta     CDINP

; The help screen swallows everything but a button, which closes it.
        lda     CDMHELP
        beq     MAV0
        lda     CDINP
        and     #IN_FIRE|IN_LEFT|IN_RST
        beq     MAVR
        lda     #0
        sta     CDMHELP
        jsr     FNCLS
        jmp     MDRAW

MAV0:   lda     CDINP
        and     #IN_UP
        beq     MAV1
        lda     CDSEL
        beq     MAV1
        dec     CDSEL
        jsr     MDRAW
MAV1:   lda     CDINP
        and     #IN_DOWN
        beq     MAV2
        lda     CDSEL
        cmp     #NMITEMS-1
        bcs     MAV2
        inc     CDSEL
        jsr     MDRAW
MAV2:   lda     CDINP
        and     #IN_LEFT|IN_RST ; either one again backs out, as it came in
        bne     MRESUME
        lda     CDINP
        and     #IN_FIRE
        beq     MAVR
        lda     CDSEL
        cmp     #MIHELP
        beq     MHELP
        cmp     #MILEAVE
        beq     MLEAVE
MRESUME: lda    #ENGAME
        sta     CDENT
        lda     #0
        sta     CDERR           ; resuming is not a failed poll
        lda     #BANKGAM
        jmp     CDGOTO
MAVR:   rts

MHELP:  lda     #1
        sta     CDMHELP
        jsr     FNCLS
        jmp     MDRAW

; Leaving is a request, and requests live in BANKNET. It sends /leave and goes
; on to the lobby whatever the server says: the seat is given up either way,
; and a client that refused to leave because the link hiccuped would be stuck.
MLEAVE: lda     #ENCLRK         ; the lobby's server key first, or a reboot
        sta     CDENT           ;   would sit us back down at this table
        lda     #BANKNAM
        jmp     CDGOTO

; ---------------------------------------------------------------------------
; MDRAW -- the menu: a title, and the items with '>' on the selection, which
; is what puts the cartridge's red bar under it.
MDRAW:  lda     CDMHELP
        bne     MDHELP
        lda     #RMTITL
        ldx     #(MSTITL)&$FF
        ldy     #(MSTITL)>>8
        jsr     FNSROW
        lda     #0
        sta     CDIDX
MD1:    lda     CDIDX
        clc
        adc     #RMITEM0
        jsr     FNROWA
        lda     CDIDX
        cmp     CDSEL
        bne     MD2
        lda     #'>'
        bne     MD3             ; always
MD2:    lda     #' '
MD3:    jsr     FNCHR
        ldx     CDIDX
        lda     MSITEML,x
        ldy     MSITEMH,x
        tax
        jsr     FNSETP
        jsr     FNSTRA
        jsr     FNENDR
        inc     CDIDX
        lda     CDIDX
        cmp     #NMITEMS
        bne     MD1
        rts

; MDHELP -- the help screen: rows of text in ROM, one NUL-terminated string a
; row, an empty one a blank row, and $FF after the last.
MDHELP: lda     #(MSHELP)&$FF
        sta     FNPTRL
        lda     #(MSHELP)>>8
        sta     FNPTRH
        lda     #0
        sta     CDIDX
MDH1:   ldy     #0
        lda     (FNPTRL),y
        cmp     #$FF
        beq     MDH9
        lda     CDIDX
        jsr     FNROWA
MDH2:   lda     (FNPTRL),y
        beq     MDH3
        jsr     FNCHRK
        iny
        bne     MDH2
MDH3:   jsr     FNENDR
        iny                     ; past the NUL: the next row
        tya
        clc
        adc     FNPTRL
        sta     FNPTRL
        bcc     MDH4
        inc     FNPTRH
MDH4:   inc     CDIDX
        bne     MDH1            ; always
MDH9:   rts

MSTITL: DB      " TABLE MENU",0
MSITEML: DB     (MSRES)&$FF,(MSHLP)&$FF,(MSLVE)&$FF
MSITEMH: DB     (MSRES)>>8,(MSHLP)>>8,(MSLVE)>>8
MSRES:  DB      "RESUME",0
MSHLP:  DB      "HOW TO PLAY",0
MSLVE:  DB      "LEAVE TABLE",0
MSHELP: DB      " HOW TO PLAY",0
        DB      0
        DB      " ONE CARD DOWN, FOUR UP, ONE A ROUND",0
        DB      " WITH A BET AFTER EACH. THE BEST",0
        DB      " FIVE-CARD HAND TAKES THE POT.",0
        DB      " YOUR DOWN CARD IS THE ONE IN [ ].",0
        DB      0
        DB      " UP, DOWN  PICK A MOVE",0
        DB      " FIRE      SEND IT",0
        DB      " RIGHT     ASK THE TABLE NOW",0
        DB      " LEFT      THIS MENU, OR RESET",0
        DB      0
        DB      " FIRE CLOSES",0
        DB      $FF

        INCLUDE "cdlib.inc"
        INCLUDE "state.inc"
        INCLUDE "cdisp36.inc"

        END
