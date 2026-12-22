#ifdef BUILD_OSIC1P

/**
 * @file vid.h
 * @brief The C1P's text screen: a back buffer flushed to video RAM.
 *
 * A cell is a byte of video RAM -- a glyph of the character ROM, which has no
 * inverse video -- and, with a 630 color board, a nibble of color RAM: bit 0
 * inverts the cell, bits 3-1 are its red, green and blue. Drawing goes into
 * the back buffer; vid_flush() writes the cells that differ, so a screen
 * redrawn in full every poll does not flicker. vid_direct(true) also writes
 * each cell as it is drawn, for the animations.
 */

#ifndef OSIC1P_VID_H
#define OSIC1P_VID_H

#include <stdint.h>
#include <stdbool.h>
#include "vars.h"

// Colors, as the 630 decodes the nibble. The 630 draws a cell's background
// as a dim version of its color, so only C_PLAIN is white on black: the rest
// are tiles, grey behind white, dark red behind red and so on.
#define C_PLAIN   0x00
#define C_WHITE   0x0E
#define C_RED     0x02
#define C_GREEN   0x04
#define C_YELLOW  0x06
#define C_BLUE    0x08
#define C_MAGENTA 0x0A
#define C_CYAN    0x0C
#define C_INVERT  0x01

// Glyphs of the character ROM
#define G_HEART   0xE5
#define G_CLUB    0xE6
#define G_SPADE   0xE7
#define G_DIAMOND 0xE8
#define G_BACK    0xBB // checkerboard: a face-down card
#define G_BLOCK   0xA1 // a solid cell
#define G_RULE    0x83 // a horizontal rule through the cell's middle
#define G_TL      0xD2 // box corners and sides: lines on the cell's edge
#define G_TR      0xCF
#define G_BL      0xD1
#define G_BR      0xD0
#define G_TOP     0x87
#define G_BOTTOM  0x80
#define G_LEFT    0x88
#define G_RIGHT   0x8F

/** Is there a 630 board (color RAM and the tone generator)? */
extern bool vid_board;

/** Is its color on? */
extern bool vid_color_on;

/** Set the layout, find out whether a 630 board is there, and clear the screen */
void vid_init(void);

/** Back to what the ROM and OS-65D expect: 24x24, no color */
void vid_exit(void);

/** Turn the 630's color on or off (without a board, nothing happens) */
void vid_set_color(bool on);

/** Draw straight to the screen as well as into the buffer */
void vid_direct(bool on);

/** Write the cells that changed to the screen */
void vid_flush(void);

/** Set one cell and its color */
void vid_put(uint8_t x, uint8_t y, uint8_t code, uint8_t color);

/** Set width cells from x to one glyph */
void vid_fill(uint8_t x, uint8_t y, uint8_t width, uint8_t code, uint8_t color);

/** Write text (at most width cells of it) from x; returns the column after */
uint8_t vid_text(uint8_t x, uint8_t y, const char *s, uint8_t color);

/** The glyph in a cell */
uint8_t vid_get(uint8_t x, uint8_t y);

/** Change the color of width cells, keeping their glyphs */
void vid_recolor(uint8_t x, uint8_t y, uint8_t width, uint8_t color);

#endif /* OSIC1P_VID_H */

#endif /* BUILD_OSIC1P */
