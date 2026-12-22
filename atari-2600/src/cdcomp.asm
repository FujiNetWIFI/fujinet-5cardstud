; cdcomp.asm -- bank 5: compose the whole table, a chunk per frame, with the
; picture up.
;
; THIS BANK EXISTS FOR A TIMING REASON, not a size one, which makes it the odd
; one out. Composing the table's fourteen rows is several times the vblank --
; the only time a frame has for work, 34 ticks of the timer -- and running it
; between frames would make that frame longer than 262 scanlines. A frame of a
; different length is a picture in a different place, so the table would jump
; once every poll; doing it in a blank frame instead costs a blink.
;
; So it runs the display and composes a CHUNK PER FRAME, small enough to fit
; the vblank: the header, then each seat in two halves (a row of two decimal
; fields and a hand is more than one vblank), then the cues, then the bottom
; panel -- or a new end-of-hand banner, a row a frame. The picture is up the
; whole time and every frame is 262 scanlines. A recompose is about twenty
; frames, during which the table is part old and part new, which for a poll
; that moved a clock digit is invisible and for a fresh deal reads as the
; cards arriving.
;
; How many chunks is decided by the timer, not by a constant: after each one
; it asks INTIM whether there is room for another before the vblank runs out.
; TIMINT is checked FIRST, because reading INTIM clears the latch DFRAME is
; waiting on and doing that past zero would cost the frame a few scanlines.
;
; It carries render.inc whole. Bank 1 carries only the bottom panel, for what
; a cursor key or the clock repaints: a row or two, which fits a vblank with
; room to spare.

        CPU     6502
        INCLUDE "vcs.inc"


        INCLUDE "fujinet.inc"
        INCLUDE "cddefs.inc"

CDBANK  EQU     BANKCMP
CDHASUI EQU     1               ; it composes, so it needs the text primitives
CDHASED EQU     0               ; but not the editor
CDHASNET EQU    0               ; and it issues no requests

        INCLUDE "../build/tail.inc"

        ORG     $1000

; ---------------------------------------------------------------------------
; The compose cursor. It borrows CDINP, which is the game bank's input mask
; for ONE frame and is recomputed from scratch by that bank's APPVBL before
; anything reads it -- so it is dead across a bank switch, the way CDERR2 and
; SNDCNT are dead in the banks that are not theirs.
CCSTEP  EQU     CDINP

CSHEAD  EQU     0               ; the pot and your purse
CSSEAT  EQU     1               ; seat s's halves are CSSEAT+2s and +2s+1
CSCUE   EQU     CSSEAT+2*MAXPLYR ; the cues, and the banner's checksum
CSPANEL EQU     CSCUE+1         ; the bottom panel
CSBANR  EQU     CSCUE+2         ; ...or a new banner, a row a frame
CSDONE  EQU     CSCUE+3

; Ticks of 64 cycles a chunk needs. The longest is half a seat or a row of
; the banner, about 1,200 cycles, or the move menu, about 1,600; this is
; generous, because the cost of being wrong is a frame that stays blank, a
; blink.
CSROOM  EQU     28

CENTRY: lda     #2
        sta     VBLANK
        lda     #CSHEAD
        sta     CCSTEP

CLOOP:  jsr     DFRAME
        lda     CCSTEP
        cmp     #CSDONE
        bne     CLOOP

; Back to the table, composed. ENGRUN and not ENGAME: ENGAME means "back from
; a poll, so recompose", which is what sent us here.
        lda     #ENGRUN
        sta     CDENT
        lda     #BANKGAM
        jmp     CDGOTO

; ---------------------------------------------------------------------------
; APPVBL -- one chunk of the compose, inside the frame's vblank.
;
; The budget is 34 ticks of the timer, 2,176 cycles, and work that outlasts it
; leaves the frame blank (FNFCHK): a blink. Everything below is sized against
; that.
;
; The clock is NEWFRM's, shared with whatever ran since the last DFRAME -- the
; handover into this bank is a few hundred cycles of it -- so a chunk starts
; only if CSROOM ticks are still left before the mark. Otherwise this frame
; just draws, and the next one has the whole clock.
;
; A recompose is twenty frames, a third of a second, and the table reads no
; input meanwhile. So a button pressed now is kept in CDKEYL for the table to
; find, rather than lost: the menu's RESET is pressed once and briefly.
APPVBL: jsr     INSCAN
        ora     CDKEYL
        sta     CDKEYL
        jsr     CDROOM
        bcc     CAX
        lda     CCSTEP
        bne     CA1

; The header, and the clear if this is a table we have not drawn before. FNCLS
; blanks every row, so it must not happen on an ordinary poll: the rows it
; wiped would show blank until their chunk came round.
        lda     CDREDRW
        beq     CAH1
        lda     #0
        sta     CDREDRW
; The clear is a frame's work of its own.
        lda     #CWHITE
        sta     CDINK
        jmp     FNCLS
CAH1:   jsr     GHEAD
        inc     CCSTEP
        rts

CA1:    cmp     #CSCUE
        bcc     CASEAT
        bne     CA2

; The cues and the banner's checksum. A new banner is drawn a row a frame in
; place of the panel; one already up stays as it is.
        jsr     GCUES
        jsr     GLRCHK
        bcc     CA1B
        jsr     GBLRI
        lda     #CSBANR
        sta     CCSTEP
        rts
CA1B:   inc     CCSTEP          ; CSPANEL
        rts

CA2:    cmp     #CSPANEL
        bne     CA3
        jsr     GBAR
        lda     #CSDONE
        sta     CCSTEP
        rts

CA3:    cmp     #CSBANR
        bne     CAX             ; CSDONE: the loop is about to notice
        jsr     GBLROW
        cmp     #RBAR0+NBARROW
        bcc     CAX
        lda     #CSDONE
        sta     CCSTEP
CAX:    rts

; Half a seat, then as many more halves as the vblank still has room for.
CASEAT: sec
        sbc     #CSSEAT
        lsr     a               ; the seat; the half in the carry
        sta     CDIDX
        bcs     CAS2
        jsr     GSEATA
        jmp     CAS3
CAS2:   jsr     GSEATB
CAS3:   inc     CCSTEP
        lda     CCSTEP
        cmp     #CSCUE
        bcs     CAX2
        jsr     CDROOM
        bcc     CAX2
        lda     CCSTEP
        jmp     CASEAT
CAX2:   rts

; CDROOM -- is there room for one more chunk before the mark? C set if so.
;
; TIMINT is tested BEFORE INTIM is read, because reading INTIM clears the
; latch DFRAME waits on, and clearing it past zero loses the mark: the timer
; free-runs, the latch is not set again until it wraps 256 ticks later, and
; the frame runs 213 scanlines on with no VSYNC. That window is only the four
; cycles between the two instructions, and the SELECT recompose, which draws
; the same frame every time, sat in it for as long as SELECT was held.
;
; So the read is checked too: more than the timer was loaded with is a wrap.
; The latch it cleared is set again, and there is no room.
CDROOM: bit     TIMINT
        bmi     CDRNO
        lda     INTIM
        cmp     #VBTIM+1
        bcs     CDRWRAP
        cmp     #CSROOM
        rts
CDRWRAP: lda    #0
        sta     TIM1T           ; expires at once: the latch is set again
CDRNO:  clc
        rts

        INCLUDE "cdlib.inc"
        INCLUDE "sound.inc"
        INCLUDE "state.inc"
        INCLUDE "render.inc"
        INCLUDE "cdisp36.inc"

        END
