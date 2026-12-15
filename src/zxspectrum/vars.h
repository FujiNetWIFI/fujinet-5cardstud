#ifdef BUILD_ZXSPECTRUM

#ifndef KEYMAP_H
#define KEYMAP_H

// The ZX Spectrum (48K or more) with the FujiNet card. The screen is the
// Spectrum's own bitmap and attributes, 32x24 cells: green felt, cards drawn
// as cards (src/zxspectrum/graphics.c), a black status panel on rows 22-23.

#define WIDTH 32
#define HEIGHT 24

#define SINGLE_BUFFER 1

#define POT_Y_MODIFIER -1
#define STATUS_TIMER_WIDTH 0
#define HOW_TO_PLAY_ROW_START 1

// The font has lower case: the server's text is capitalized (src/stateclient.c)
#define MIXED_CASE

// A status text wider than a row wraps onto the panel's first row
#define NARROW_STATUS

// The keyboard is scanned by the program itself (src/zxspectrum/input.c),
// every frame; the main loop listens this many frames each time round, as a
// tap is shorter than a call to the server
#define USE_PLATFORM_SPECIFIC_INPUT 1
#define POLL_KEYS_FRAMES 15

// The table list's keys, over both rows of the status panel
#define TABLE_HINTS "ENTER Join  R Refresh  H Help\nC Color  N Name  Q Quit"

// The active player's name is black on yellow; the name-entry cursor a
// flashing block
#define drawActiveName zxActiveName
void zxActiveName(unsigned char col, unsigned char row, unsigned char width);
#define drawTextCursor zxTextCursor
void zxTextCursor(unsigned char col, unsigned char row);

// Key codes are the Spectrum's own: CAPS SHIFT 5-8 for the arrows, 0 for
// DELETE, 1 for EDIT. 5-8 alone are the cursor joystick's directions; SYMBOL
// SHIFT N M J L give the , . - = the other ports use.
#define KEY_LEFT_ARROW      0x08
#define KEY_LEFT_ARROW_2    '5'
#define KEY_LEFT_ARROW_3    ','

#define KEY_RIGHT_ARROW     0x09
#define KEY_RIGHT_ARROW_2   '8'
#define KEY_RIGHT_ARROW_3   '.'

#define KEY_UP_ARROW        0x0B
#define KEY_UP_ARROW_2      '7'
#define KEY_UP_ARROW_3      '-'

#define KEY_DOWN_ARROW      0x0A
#define KEY_DOWN_ARROW_2    '6'
#define KEY_DOWN_ARROW_3    '='

#define KEY_RETURN       0x0D
#define KEY_ESCAPE       0x1B // BREAK (CAPS SHIFT + SPACE)
#define KEY_ESCAPE_ALT   0x07 // EDIT (CAPS SHIFT + 1)
#define KEY_SPACE        0x20
#define KEY_BACKSPACE    0x0C // DELETE (CAPS SHIFT + 0)

// A Kempston joystick: bit 0 right, 1 left, 2 down, 3 up, 4 fire
#define JOY_RIGHT(bits)  ((bits) & 0x01)
#define JOY_LEFT(bits)   ((bits) & 0x02)
#define JOY_DOWN(bits)   ((bits) & 0x04)
#define JOY_UP(bits)     ((bits) & 0x08)
#define JOY_BTN_1(bits)  ((bits) & 0x10)

#define LINE_ENDING 0x0D
#define ALT_LETTER_START 0x0
#define ALT_LETTER_END 0x0
#define ALT_LETTER_AND 0x0

#define QUERY_SUFFIX ""

// Screen specific player/bet coordinates (src/zxspectrum/vars.c)
extern unsigned char playerXMaster[];
extern unsigned char playerYMaster[];

extern char playerDirMaster[];
extern char playerBetXMaster[];
extern char playerBetYMaster[];

// Hard coded arrangement of players around the table by player count: index
// positions in the Master arrays above
extern char playerCountIndex[];

#endif /* KEYMAP_H */

#endif /* BUILD_ZXSPECTRUM */
