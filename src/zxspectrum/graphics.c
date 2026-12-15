#ifdef BUILD_ZXSPECTRUM

/**
 * @brief   ZX Spectrum graphics for 5 Card Stud
 * @license gpl v. 3, see LICENSE for details
 * @verbose The Spectrum's bitmap and attributes as 32x24 cells: green felt,
 *          a black status panel on rows 22-23, cards drawn as cards. A card
 *          is two cells wide and four tall: its top and bottom cells are caps
 *          (the card's top and bottom 4 pixel rows, white ink on the felt,
 *          corners rounded) and the 2x2 cells between are one attribute, the
 *          suit's ink on white paper, so the face is a 16x16 picture
 *          (support/zxspectrum/mkart.py draws them all). A map of what each
 *          cell holds stands in for the Adam port's reads of the screen.
 */

#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <arch/z80.h>
#include "art.h"
#include "vars.h"
#include "../platform-specific/graphics.h"
#include "../misc.h"

// src/zxspectrum/screen.asm
extern uint8_t cell_col, cell_row, cell_attr;
extern const uint8_t *cell_glyph;
extern void cell_draw(void);
extern void cell_edge(void);
extern void zx_vsync(void);
extern uint8_t fly_col, fly_row;
extern const uint8_t *fly_glyphs[8];
extern uint8_t fly_attrs[8];
extern void __FASTCALL__ fly_cells(uint8_t restore);

#define BITMAP ((uint8_t *)0x4000)
#define ATTRS  ((uint8_t *)0x5800)
#define BORDCR (*(uint8_t *)0x5C48)

// The Spectrum's colors, and an attribute: paper * 8 + ink, FLASH 80h
#define ZX_BLACK   0
#define ZX_BLUE    1
#define ZX_RED     2
#define ZX_GREEN   4
#define ZX_YELLOW  6
#define ZX_WHITE   7
#define ATTR(paper, ink) ((paper) * 8 + (ink))
#define ATTR_FLASH 0x80

#define STATUS_ROW 22         // the panel's first row; HEIGHT-1 is its second
#define PLAY_ROWS  22

#define ATTR_STATUS ATTR(ZX_BLACK, ZX_WHITE)
#define ATTR_HILITE ATTR(ZX_YELLOW, ZX_BLACK)
#define ATTR_RED    ATTR(ZX_WHITE, ZX_RED)
#define ATTR_INK    ATTR(ZX_WHITE, ZX_BLACK)

// What a cell holds
#define KIND_FELT 0
#define KIND_TEXT 1
#define KIND_CAP  2
#define KIND_FACE 3           // a face card's left column, where the rank is
#define KIND_BODY 4           // any other column of a card or back

// A card back flying from the pot to where it is dealt, in this many frames
#define FLY_STEPS 6
#define FLY_COL   15
#define FLY_ROW   9

bool always_render_full_cards = 0;

// 0: green felt, 1: blue felt (the menu's color toggle)
unsigned char colorMode;

static uint8_t feltText;      // text on the felt: black ink (white on the blue felt)
static uint8_t capAttr;       // white ink on the felt: the cards' caps
static uint8_t chipAttr;      // yellow ink on the felt: chips, frames
static uint8_t backAttr;      // a back: white lattice on its color
static uint8_t cornerAttr;    // the felt's corners against the black

// Where the lifted card stands, its box's top left cell as drawCard() was
// given it; LIFT_NONE when there is none
#define LIFT_NONE 0xFF
static uint8_t liftCol = LIFT_NONE, liftRow;

static uint8_t kinds[WIDTH * HEIGHT];
static bool noFly;            // the logo's and the corners' cards are not dealt

static void setPalette(void)
{
  static uint8_t paper;

  paper = colorMode ? ZX_BLUE : ZX_GREEN;
  feltText = ATTR(paper, colorMode ? ZX_WHITE : ZX_BLACK);
  capAttr = ATTR(paper, ZX_WHITE);
  chipAttr = ATTR(paper, ZX_YELLOW);
  backAttr = ATTR(colorMode ? ZX_RED : ZX_BLUE, ZX_WHITE);
  cornerAttr = ATTR(ZX_BLACK, paper);
}

static uint16_t cellIndex(uint8_t col, uint8_t row)
{
  return ((uint16_t)row << 5) + col;
}

static void put(uint8_t col, uint8_t row, const uint8_t *glyph, uint8_t attr, uint8_t kind)
{
  if (col >= WIDTH || row >= HEIGHT)
    return;
  cell_col = col;
  cell_row = row;
  cell_attr = attr;
  cell_glyph = glyph;
  cell_draw();
  kinds[cellIndex(col, row)] = kind;
}

static uint8_t textAttr(uint8_t row)
{
  return row >= STATUS_ROW ? ATTR_STATUS : feltText;
}

static void putChar(uint8_t col, uint8_t row, char chr, uint8_t attr)
{
  if ((uint8_t)chr < 0x20 || (uint8_t)chr > 0x7F)
    chr = '?';
  put(col, row, font + ((uint16_t)((uint8_t)chr - 0x20) << 3), attr,
      chr == ' ' ? KIND_FELT : KIND_TEXT);
}

// Rows first to last, every cell empty in attr
static void clearRows(uint8_t first, uint8_t last, uint8_t attr)
{
  static uint8_t row, line;
  static uint8_t *dest;

  for (row = first; row <= last; row++)
  {
    dest = BITMAP + ((uint16_t)(row & 0x18) << 8) + ((row & 7) << 5);
    for (line = 0; line < 8; line++)
    {
      memset(dest, 0, WIDTH);
      dest += 256;
    }
    memset(ATTRS + cellIndex(0, row), attr, WIDTH);
    memset(kinds + cellIndex(0, row), KIND_FELT, WIDTH);
  }
}

static void recolor(uint8_t col, uint8_t row, uint8_t width, uint8_t attr)
{
  if (row >= HEIGHT || col >= WIDTH)
    return;
  if (width > WIDTH - col)
    width = WIDTH - col;
  memset(ATTRS + cellIndex(col, row), attr, width);
}

static void feltCorners(void)
{
  put(0, 0, ART_FELT_TL, cornerAttr, KIND_FELT);
  put(WIDTH - 1, 0, ART_FELT_TR, cornerAttr, KIND_FELT);
  put(0, PLAY_ROWS - 1, ART_FELT_BL, cornerAttr, KIND_FELT);
  put(WIDTH - 1, PLAY_ROWS - 1, ART_FELT_BR, cornerAttr, KIND_FELT);
}

void initGraphics()
{
  setPalette();
  z80_outp(0xFE, ZX_BLACK);
  BORDCR = ATTR(ZX_BLACK, ZX_WHITE);
  clearRows(0, PLAY_ROWS - 1, feltText);
  clearRows(STATUS_ROW, HEIGHT - 1, ATTR_STATUS);
  feltCorners();
}

void resetGraphics()
{
}

// src/zxspectrum/input.c
extern void zxPollKeys(void);

void waitvsync()
{
  zx_vsync();
  zxPollKeys();
}

void enableDoubleBuffer()
{
}

void disableDoubleBuffer()
{
}

void drawBuffer()
{
}

unsigned char cycleNextColor()
{
  colorMode = !colorMode;
  setPalette();
  return colorMode;
}

void setColorMode(unsigned char mode)
{
  colorMode = mode ? 1 : 0;
  setPalette();
}

// The table, the status panel left as it is: a screen may set it first
void resetScreen()
{
  clearRows(0, PLAY_ROWS - 1, feltText);
  feltCorners();
  liftCol = LIFT_NONE;
}

void drawText(unsigned char col, unsigned char row, const char *text)
{
  static uint8_t attr;

  attr = textAttr(row);
  while (*text && col < WIDTH)
    putChar(col++, row, *text++, attr);
}

void drawTextAt(unsigned char col, unsigned char row, const char *text)
{
  drawText(col, row, text);
}

void clearStatusBar()
{
  clearRows(STATUS_ROW, HEIGHT - 1, ATTR_STATUS);
}

// count characters of text from (col, row); a text's first is capitalized
// (capital true), as the server writes in lower case
static void statusChars(uint8_t col, uint8_t row, const char *text, uint8_t count, bool capital)
{
  static char chr;

  while (count-- && *text && col < WIDTH)
  {
    chr = *text++;
    if (capital && chr >= 'a' && chr <= 'z')
      chr -= 32;
    capital = false;
    putChar(col++, row, chr, ATTR_STATUS);
  }
}

// The second row, or both when text won't fit on one: it carries on at the left
void drawStatusTextAt(unsigned char col, const char *text)
{
  static uint8_t len, row, room;

  len = (uint8_t)strlen(text);
  row = (uint8_t)(col + len) > WIDTH ? STATUS_ROW : HEIGHT - 1;
  room = WIDTH - col;
  statusChars(col, row, text, room, true);
  if (len > room && row == STATUS_ROW)
    statusChars(0, HEIGHT - 1, text + room, WIDTH, false);
}

// A text too long for one row is broken at a \n, or else at the last space
// that fits, onto both
void drawStatusText(const char *text)
{
  static uint8_t len, cut;

  clearStatusBar();
  len = (uint8_t)strlen(text);
  for (cut = 0; text[cut] && text[cut] != '\n'; cut++)
    ;
  if (text[cut] != '\n')
  {
    if (len <= WIDTH)
    {
      statusChars(0, HEIGHT - 1, text, WIDTH, true);
      return;
    }
    cut = WIDTH;
    while (cut > 0 && text[cut] != ' ')
      cut--;
    if (cut == 0)
      cut = WIDTH;
  }
  statusChars(0, STATUS_ROW, text, cut, true);
  text += cut;
  if (*text == ' ' || *text == '\n')
    text++;
  statusChars(0, HEIGHT - 1, text, WIDTH, false);
}

void drawStatusTimer()
{
}

void drawChip(unsigned char col, unsigned char row)
{
  put(col, row, ART_CHIP, row >= STATUS_ROW ? ATTR(ZX_BLACK, ZX_YELLOW) : chipAttr, KIND_TEXT);
}

void drawBlank(unsigned char col, unsigned char row)
{
  put(col, row, ART_BLANK, textAttr(row), KIND_FELT);
}

// The name-entry cursor: a block, flashing as the Spectrum'text own does
void zxTextCursor(unsigned char col, unsigned char row)
{
  put(col, row, ART_BLOCK, ATTR_FLASH | textAttr(row), KIND_TEXT);
}

// The player whose turn it is: the name black on yellow, until it is drawn again
void zxActiveName(unsigned char col, unsigned char row, unsigned char width)
{
  recolor(col, row, width, ATTR_HILITE);
}

// On the status panel the move under the cursor; elsewhere a rule
void drawLine(unsigned char col, unsigned char row, unsigned char width)
{
  if (row == HEIGHT - 1)
  {
    recolor(col, row, width, ATTR_HILITE);
    return;
  }
  while (width-- && col < WIDTH)
    put(col++, row, ART_RULE, feltText, KIND_TEXT);
}

void hideLine(unsigned char col, unsigned char row, unsigned char width)
{
  if (row == HEIGHT - 1)
  {
    recolor(col, row, width, ATTR_STATUS);
    return;
  }
  while (width-- && col < WIDTH)
    put(col++, row, ART_BLANK, textAttr(row), KIND_FELT);
}

void drawBox(unsigned char col, unsigned char row, unsigned char width, unsigned char height)
{
  static uint8_t idx;

  width++;
  height++;
  put(col, row, ART_FRM_TL, chipAttr, KIND_TEXT);
  put(col + width, row, ART_FRM_TR, chipAttr, KIND_TEXT);
  put(col, row + height, ART_FRM_BL, chipAttr, KIND_TEXT);
  put(col + width, row + height, ART_FRM_BR, chipAttr, KIND_TEXT);
  for (idx = 1; idx < width; idx++)
  {
    put(col + idx, row, ART_FRM_H, chipAttr, KIND_TEXT);
    put(col + idx, row + height, ART_FRM_H, chipAttr, KIND_TEXT);
  }
  for (idx = 1; idx < height; idx++)
  {
    put(col, row + idx, ART_FRM_V, chipAttr, KIND_TEXT);
    put(col + width, row + idx, ART_FRM_V, chipAttr, KIND_TEXT);
  }
}

/* ---- cards ---------------------------------------------------------------------------- */

static bool isCard(uint8_t col, uint8_t row)
{
  static uint8_t kind;

  if (col >= WIDTH || row >= HEIGHT)
    return false;
  kind = kinds[cellIndex(col, row)];
  return kind == KIND_FACE || kind == KIND_BODY;
}

// The line down a card's left edge, where it sits against another card
static void edge(uint8_t col, uint8_t row)
{
  cell_col = col;
  cell_row = row;
  cell_edge();
  cell_row = row + 1;
  cell_edge();
}

// One column of a card: side 0 its left, 1 its right. body is its 32 bytes
// of face (top left, top right, bottom left, bottom right). A lifted card
// (the player's hole card) stands a whole cell higher than the rest, the
// felt showing under it.
static void cardColumn(uint8_t col, uint8_t row, uint8_t side, const uint8_t *body,
                       uint8_t attr, uint8_t kind, bool lifted)
{
  if (lifted)
  {
    put(col, row + 3, ART_BLANK, feltText, KIND_FELT);
    row--;
  }
  put(col, row, side ? ART_CAP_TR : ART_CAP_TL, capAttr, KIND_CAP);
  put(col, row + 3, side ? ART_CAP_BR : ART_CAP_BL, capAttr, KIND_CAP);
  put(col, row + 1, body + side * 8, attr, kind);
  put(col, row + 2, body + 16 + side * 8, attr, kind);
}

// A card drawn level, or a back, at the lifted card's place: the cap left
// above it goes
static void dropLift(uint8_t col, uint8_t row)
{
  if (col != liftCol || row != liftRow)
    return;
  put(col, row - 1, ART_BLANK, feltText, KIND_FELT);
  put(col + 1, row - 1, ART_BLANK, feltText, KIND_FELT);
  liftCol = LIFT_NONE;
}

static void backCard(uint8_t col, uint8_t row)
{
  cardColumn(col, row, 0, back, backAttr, KIND_BODY, false);
  cardColumn(col + 1, row, 1, back, backAttr, KIND_BODY, false);
}

static uint8_t rankIndex(char chr)
{
  switch (chr)
  {
  case 't':
    return 8;
  case 'j':
    return 9;
  case 'q':
    return 10;
  case 'k':
    return 11;
  case 'a':
    return 12;
  }
  return (uint8_t)(chr - '2');
}

static uint8_t suitIndex(char chr)
{
  switch (chr)
  {
  case 'h':
    return 0;
  case 'd':
    return 1;
  case 'c':
    return 2;
  }
  return 3;
}

static void faceCard(uint8_t col, uint8_t row, const char *card, bool lifted)
{
  static uint8_t rank, suit, attr;
  static const uint8_t *body;

  rank = rankIndex(card[0]);
  if (rank > 12)
  {
    backCard(col, row);
    return;
  }
  suit = suitIndex(card[1]);
  body = faces + ((uint16_t)(suit * 13 + rank) << 5);
  attr = suit < 2 ? ATTR_RED : ATTR_INK;
  if (lifted)
  {
    liftCol = col;
    liftRow = row;
  }
  else
    dropLift(col, row);
  cardColumn(col, row, 0, body, attr, KIND_FACE, lifted);
  cardColumn(col + 1, row, 1, body, attr, KIND_BODY, lifted);
  if (col > 0 && isCard(col - 1, row + 1))
    edge(col, row + 1);
  if (col + 2 < WIDTH && kinds[cellIndex(col + 2, row + 1)] == KIND_FACE)
    edge(col + 2, row + 1);
}

// A back flies from the pot to (col, row), a frame a step. Each step is drawn
// as the frame starts, in the top border's time (screen.asm), so it shows
// whole for a whole frame; the cells under it are put back the frame after.
static void fly(uint8_t col, uint8_t row)
{
  static uint8_t step, atCol, atRow, idx;

  for (idx = 0; idx < 8; idx++)
    fly_attrs[idx] = (idx < 2 || idx > 5) ? capAttr : backAttr;
  fly_glyphs[0] = ART_CAP_TL;
  fly_glyphs[1] = ART_CAP_TR;
  for (idx = 0; idx < 4; idx++)
    fly_glyphs[idx + 2] = back + idx * 8;
  fly_glyphs[6] = ART_CAP_BL;
  fly_glyphs[7] = ART_CAP_BR;

  for (step = 1; step < FLY_STEPS; step++)
  {
    atCol = (uint8_t)(FLY_COL + ((int)col - FLY_COL) * step / FLY_STEPS);
    atRow = (uint8_t)(FLY_ROW + ((int)row - FLY_ROW) * step / FLY_STEPS);
    zx_vsync();
    if (step > 1)
      fly_cells(1);
    fly_col = atCol;
    fly_row = atRow;
    fly_cells(0);
  }
  zx_vsync();
  fly_cells(1);
}

// A face down card that isn't being dealt is a fold: the rest of the hand goes
static void clearHand(uint8_t col, uint8_t row)
{
  static uint8_t first, last, line;

  if (col >= WIDTH - 2)
  {
    first = col - 8;
    last = col - 1;
  }
  else
  {
    first = col + 2;
    last = col + 9 < WIDTH ? col + 9 : WIDTH - 1;
  }
  for (line = row; line < row + 4; line++)
    for (col = first; col <= last; col++)
      put(col, line, ART_BLANK, feltText, KIND_FELT);
}

/**
 * @brief Draw a card with its box's top left cell at (col, row)
 * @param partial a sliver of a back: PARTIAL_LEFT its left column at col,
 *        PARTIAL_RIGHT its right one at col+1
 * @param card rank and suit, "as" the ace of spades, "??" face down
 * @param isHidden the player's own hole card: face up, lifted
 */
void drawCard(unsigned char col, unsigned char row, unsigned char partial, const char *card,
              unsigned char isHidden)
{
  if (partial == PARTIAL_LEFT)
  {
    dropLift(col, row);
    cardColumn(col, row, 0, back, backAttr, KIND_BODY, false);
    return;
  }
  if (partial == PARTIAL_RIGHT)
  {
    cardColumn(col + 1, row, 1, back, backAttr, KIND_BODY, false);
    return;
  }
  if (doAnim && !noFly)
    fly(col, row);
  if (card[0] == '?')
  {
    if (!doAnim)
      clearHand(col, row);
    dropLift(col, row);
    backCard(col, row);
    return;
  }
  faceCard(col, row, card, isHidden != 0);
}

// The four aces in the corners
void drawBorder()
{
  noFly = true;
  drawCard(1, 0, FULL_CARD, "as", 0);
  drawCard(WIDTH - 3, 0, FULL_CARD, "ah", 0);
  drawCard(1, PLAY_ROWS - 4, FULL_CARD, "ad", 0);
  drawCard(WIDTH - 3, PLAY_ROWS - 4, FULL_CARD, "ac", 0);
  noFly = false;
}

/* ---- the logo ------------------------------------------------------------------------- */

// A nibble's four pixels, each made two
static const uint8_t spread[16] = {
  0x00, 0x03, 0x0C, 0x0F, 0x30, 0x33, 0x3C, 0x3F,
  0xC0, 0xC3, 0xCC, 0xCF, 0xF0, 0xF3, 0xFC, 0xFF
};

// A character twice the size, over 2x2 cells
static void bigChar(uint8_t col, uint8_t row, char chr, uint8_t attr)
{
  static uint8_t quad[4][8];
  static uint8_t line, bits, half, slot;
  static const uint8_t *glyph;

  glyph = font + ((uint16_t)((uint8_t)chr - 0x20) << 3);
  for (line = 0; line < 8; line++)
  {
    bits = glyph[line];
    half = line < 4 ? 0 : 2;
    slot = (line & 3) << 1;
    quad[half][slot] = quad[half][slot + 1] = spread[bits >> 4];
    quad[half + 1][slot] = quad[half + 1][slot + 1] = spread[bits & 15];
  }
  for (line = 0; line < 4; line++)
    put(col + (line & 1), row + (line >> 1), quad[line], attr, KIND_TEXT);
}

static const char *const flush[] = { "ts", "js", "qs", "ks", "as" };

void drawLogo()
{
  static const char title[] = "5 CARD STUD";
  static uint8_t idx, col;

  drawText(WIDTH / 2 - 3, 1, "FujiNet");
  col = WIDTH / 2 - (sizeof(title) - 1);
  for (idx = 0; title[idx]; idx++, col += 2)
    bigChar(col, 3, title[idx], feltText);
  noFly = true;
  for (idx = 0; idx < 5; idx++)
    drawCard(WIDTH / 2 - 5 + idx * 2, 6, FULL_CARD, flush[idx], 0);
  noFly = false;
}

#endif /* BUILD_ZXSPECTRUM */
