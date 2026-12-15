; screen.asm -- the ZX Spectrum client's lowest drawing, frame and port helpers.
;
; A cell is 8 bitmap bytes 256 apart: the bitmap's thirds put a character row's top bits
; (row AND 18h) in the address's high byte and its low bits (row AND 7) above the column.
; Its attribute is 5800h + row * 32 + column.

    SECTION code_user

    PUBLIC  _cell_draw
    PUBLIC  _cell_edge
    PUBLIC  _cell_save
    PUBLIC  _cell_load
    PUBLIC  _fly_cells
    PUBLIC  _zx_vsync
    PUBLIC  _zx_port

    PUBLIC  _cell_col
    PUBLIC  _cell_row
    PUBLIC  _cell_attr
    PUBLIC  _cell_glyph
    PUBLIC  _fly_col
    PUBLIC  _fly_row
    PUBLIC  _fly_glyphs
    PUBLIC  _fly_attrs

; cell_addr: DE = the bitmap address of cell (cell_col, cell_row)'s top line, HL = its
; attribute's address
cell_addr:
    ld      a,(_cell_row)
    ld      c,a
    and     18h
    or      40h
    ld      d,a                 ; 40h + (row AND 18h)
    ld      a,c
    and     7
    rrca
    rrca
    rrca                        ; (row AND 7) * 32
    ld      e,a
    ld      a,(_cell_col)
    or      e
    ld      e,a
    ld      l,a                 ; the attribute's low byte is the same
    ld      a,c
    rrca
    rrca
    rrca
    and     3
    or      58h
    ld      h,a                 ; 58h + row / 8
    ret

; cell_draw(): cell_glyph's 8 bytes and cell_attr into the cell
_cell_draw:
    call    cell_addr
    ld      a,(_cell_attr)
    ld      (hl),a
    ld      hl,(_cell_glyph)
    ld      b,8
draw_line:
    ld      a,(hl)
    ld      (de),a
    inc     hl
    inc     d
    djnz    draw_line
    ret

; cell_edge(): set the cell's left column of pixels, the line between two cards
_cell_edge:
    call    cell_addr
    ld      b,8
edge_line:
    ld      a,(de)
    or      80h
    ld      (de),a
    inc     d
    djnz    edge_line
    ret

; cell_save(): the cell's 8 bytes and attribute to the 9 bytes at cell_glyph
_cell_save:
    call    cell_addr
    ld      c,(hl)
    ld      hl,(_cell_glyph)
    ld      b,8
save_line:
    ld      a,(de)
    ld      (hl),a
    inc     hl
    inc     d
    djnz    save_line
    ld      (hl),c
    ret

; cell_load(): the 9 bytes cell_save() kept, back
_cell_load:
    call    cell_addr
    push    hl
    ld      hl,(_cell_glyph)
    ld      b,8
load_line:
    ld      a,(hl)
    ld      (de),a
    inc     hl
    inc     d
    djnz    load_line
    ld      a,(hl)
    pop     hl
    ld      (hl),a
    ret

; fly_cells(op), fastcall L: 0 keeps the 2x4 cells at (fly_col, fly_row) and draws the
; card fly_glyphs and fly_attrs give over them, a cell at a time, left then right, top
; down; 1 puts the cells back. All of it in the time the top border takes, so a card in
; flight shows whole. Cells off the table (columns past 31, rows past 21) are left.
_fly_cells:
    ld      a,l
    ld      (fly_op),a
    ld      hl,fly_under
    ld      (fly_buf),hl
    ld      b,0
fly_next:
    push    bc
    ld      a,b
    and     1
    ld      c,a
    ld      a,(_fly_col)
    add     a,c
    cp      32
    jr      nc,fly_skip
    ld      (_cell_col),a
    ld      a,b
    srl     a
    ld      c,a
    ld      a,(_fly_row)
    add     a,c
    cp      22
    jr      nc,fly_skip
    ld      (_cell_row),a
    ld      hl,(fly_buf)
    ld      (_cell_glyph),hl
    ld      a,(fly_op)
    or      a
    jr      nz,fly_back
    call    _cell_save
    pop     bc
    push    bc
    ld      a,b
    add     a,a
    ld      e,a
    ld      d,0
    ld      hl,_fly_glyphs
    add     hl,de
    ld      a,(hl)
    inc     hl
    ld      h,(hl)
    ld      l,a
    ld      (_cell_glyph),hl
    ld      e,b
    ld      hl,_fly_attrs
    add     hl,de
    ld      a,(hl)
    ld      (_cell_attr),a
    call    _cell_draw
    jr      fly_skip
fly_back:
    call    _cell_load
fly_skip:
    ld      hl,(fly_buf)
    ld      de,9
    add     hl,de
    ld      (fly_buf),hl
    pop     bc
    inc     b
    ld      a,b
    cp      8
    jr      nz,fly_next
    ret

; zx_vsync(): wait for the next frame's interrupt
_zx_vsync:
    ei
    halt
    ret

; zx_port(port), fastcall: L = IN from the 16-bit port HL
_zx_port:
    ld      b,h
    ld      c,l
    in      l,(c)
    ld      h,0
    ret

    SECTION bss_user

_cell_col:      defs 1
_cell_row:      defs 1
_cell_attr:     defs 1
_cell_glyph:    defs 2
_fly_col:       defs 1
_fly_row:       defs 1
_fly_glyphs:    defs 16
_fly_attrs:     defs 8
fly_op:         defs 1
fly_buf:        defs 2
fly_under:      defs 8 * 9
