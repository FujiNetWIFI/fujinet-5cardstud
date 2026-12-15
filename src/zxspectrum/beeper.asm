; beeper.asm -- the Spectrum's speaker, bit 4 of port FEh, the border's bits kept black.
; Interrupts are off while it sounds and on again after: the program runs with them on.

    SECTION code_user

    PUBLIC  _zx_tone
    PUBLIC  _zx_noise

; zx_tone(delay, halves): a square wave of halves half periods, each delay * 26 + 73
; T-states (the 48K's 3.5 MHz: delay = (1750000 / Hz - 73) / 26)
_zx_tone:
    ld      hl,2
    add     hl,sp
    ld      e,(hl)
    inc     hl
    ld      d,(hl)              ; DE = halves
    inc     hl
    ld      c,(hl)
    inc     hl
    ld      b,(hl)              ; BC = delay
    ld      a,d
    or      e
    ret     z
    di
tone_half:
    ld      a,(speaker)
    xor     10h
    ld      (speaker),a
    out     (0FEh),a
    ld      h,b
    ld      l,c
tone_wait:
    dec     hl
    ld      a,h
    or      l
    jr      nz,tone_wait
    dec     de
    ld      a,d
    or      e
    jr      nz,tone_half
    xor     a
    ld      (speaker),a
    out     (0FEh),a
    ei
    ret

; zx_noise(delay, count): count random speaker levels, each held delay * 26 T-states and
; more; Metcalf's 16-bit xorshift
_zx_noise:
    ld      hl,2
    add     hl,sp
    ld      e,(hl)
    inc     hl
    ld      d,(hl)              ; DE = count
    inc     hl
    ld      c,(hl)
    inc     hl
    ld      b,(hl)              ; BC = delay
    ld      a,d
    or      e
    ret     z
    di
noise_step:
    ld      hl,(seed)
    ld      a,h
    rra
    ld      a,l
    rra
    xor     h
    ld      h,a
    ld      a,l
    rra
    ld      a,h
    rra
    xor     l
    ld      l,a
    xor     h
    ld      h,a
    ld      (seed),hl
    and     10h
    out     (0FEh),a
    ld      h,b
    ld      l,c
noise_wait:
    dec     hl
    ld      a,h
    or      l
    jr      nz,noise_wait
    dec     de
    ld      a,d
    or      e
    jr      nz,noise_step
    xor     a
    out     (0FEh),a
    ei
    ret

    SECTION data_user

speaker:    defb 0
seed:       defw 1
