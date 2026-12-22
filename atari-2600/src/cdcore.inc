; cdcore.inc -- the transport, assembled ONCE into the fixed tail.
;
; $1F20-$1FFB is the only region of the window that every bank sees at the
; same address, so it is the only place shared code can live. Each 2K bank
; otherwise carries its own copy of everything it calls, and the transport is
; 137 bytes of that -- three times over, in a client whose game bank came in
; exactly 2048 bytes full.
;
; The banks do not include this file. They include build/tail.inc, which
; tools/mktail.py generates from THIS file's assembled addresses, so the two
; cannot drift: there is no hand-maintained address list to get wrong.
;
; TWO RULES ABOUT THE CONTROL PAGES, both enforced by tools/checkrom.py:
;
;   A register write is TWO stores on this console, not one:
;
;       lda #value
;       sta FNRSEL+reg          ; arm; this store's data is ignored
;       sta FNCMT               ; commit: register `reg` = value
;
;   And never a read-modify-write instruction on the control or TX pages.
;   INC/DEC/ASL/LSR/ROL/ROR absolute are three bus cycles at one address --
;   read, write old, write new -- and the cartridge's "last value before the
;   address changed" sampling has no defined answer in that burst. Only
;   STA/STX/STY, and never an indirect store anywhere.

;
; `sta FNRSEL,x` is safe for any X: the base low byte is $00 so the index can
; never carry, which means the dummy read STA abs,X always performs lands on
; the SAME address as the write.
FNRW:   sta     FNRSEL,x
        sta     FNCMT
        rts

; FNARM and FNCHK are bank 0's: only the cold start calls them, and CDCOLD
; sends the arming pair itself.

; FNBEG -- begin a transaction described by FNDEV / FNCMD / FNNPR.
; Rewinds the TX stream LAST, so parameters may be appended immediately.
FNBEG:  lda     #16             ; ~9s; longer than the cart's own 5s budget so
        sta     FNTMO           ;   a real timeout is reported as ITS error
        lda     FNDEV
        ldx     #FR_DEV
        jsr     FNRW
        lda     FNCMD
        ldx     #FR_CMD
        jsr     FNRW
        lda     FNNPR
        ldx     #FR_NPAR
        jsr     FNRW
        lda     #0
        ldx     #FR_DRST
        jmp     FNRW

; FNPB -- append a one-byte parameter with value A. The stream is
; NPARAM x { size byte, then that many value bytes } and then the payload.
FNPB:   pha
        lda     #1
        sta     FNTX
        pla
        sta     FNTX
        rts

; FNPW -- append a two-byte little-endian parameter. A = low, X = high.
FNPW:   pha
        lda     #2
        sta     FNTX
        pla
        sta     FNTX
        txa
        sta     FNTX
        rts

; FNACK -- 0 on success, FNENAK if the server said no.
FNACK:  lda     FNRCMD
        cmp     #$06
        beq     FNACK1
        lda     #FNENAK
        rts
FNACK1: lda     #FNEOK
        rts

; -----------------------------------------------------------------------
; Text, composed by the cartridge. Shared for the same reason the transport
; is: every bank draws.

; FNROWA -- begin composing text row A.
FNROWA: sta     FNRSEL+FH_TROW
        rts

; FNCHR -- append character A to the row being composed.
FNCHR:  sta     FNRSEL+FH_TCHR
        rts

; FNENDR -- render the composed row, in colour CDINK. Keeps X and Y.
;
; It is a frame-engine CHECKPOINT: composing is the long work that runs past
; the mark, and a blank frame has to be timed from the mark, not from whenever
; the work happens to end.
;
; Then it WAITS for the cartridge to take the row: FNBTXG's bit 7 flips once
; it has. The cart has one row buffer, and a next row begun before it has
; copied this one out writes over it -- which happens on a real cart while it
; is rebuilding the kernel's code, and never in MAME, which renders the row on
; the spot. Not while a transaction is out: the cart defers rows until it is
; back, so nothing is composed then. At most 256 polls.
FNENDR: jsr     FNFCHK
        lda     FNBTXG
        sta     CDGEN
        lda     CDINK
        sta     FNRSEL+FH_TEND
        lda     FNACKS
        cmp     FNSEQ
        bne     FNEN9
        lda     #0
        sta     CDGCNT
FNEN1:  lda     FNBTXG
        eor     CDGEN
        bmi     FNEN9
        dec     CDGCNT
        bne     FNEN1
FNEN9:  rts

; FNSPC -- append A spaces.
FNSPC:  tax
FNSPC1: lda     #' '
        sta     FNRSEL+FH_TCHR
        dex
        bne     FNSPC1
        rts

; -----------------------------------------------------------------------
; The frame engine. DFRAME (cdisp36.inc, in every bank) does the picture; these
; two are shared because the waits in every bank have to keep the frames going.

; NEWFRM -- VSYNC and the start of the blanking. The leading WSYNC is the
; thirtieth line of the overscan DFRAME just ran. Returns with VBLANK set and
; the timer running to the mark.
NEWFRM: sta     WSYNC
        lda     #2
        sta     VSYNC
        sta     WSYNC
        sta     WSYNC
        sta     WSYNC
        lda     #0
        sta     VSYNC
        lda     #2
        sta     VBLANK
        lda     #VBTIM-VBTMIN
        sta     TIM64T
        rts

; FNFCHK -- frames through long work. Call it often from anything that can run
; past the mark. At the mark the frame turns blank and its end is timed; at
; the end, NEWFRM. Keeps X and Y. A is lost.
FNFCHK: bit     TIMINT
        bpl     FNFC9
        lsr     FRMPH           ; the blank frame is over
        bcs     NEWFRM
        inc     FRMPH
        lda     #BLKT
        sta     T1024T
FNFC9:  rts
