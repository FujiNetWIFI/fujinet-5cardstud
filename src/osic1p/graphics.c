#ifdef BUILD_OSIC1P

#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <conio.h>
#include "vid.h"
#include "../platform-specific/graphics.h"
#include "../platform-specific/util.h"
#include "../misc.h"

// The bottom row is the status bar; the 24x24 screen keeps the row above it
// for the rest of a long result
#define STATUS_Y (HEIGHT - 1)
#define PLAY_ROWS (HEIGHT - STATUS_LINES)

extern uint16_t port_ticks(void);

// Cards are drawn whole, never overlapped
bool always_render_full_cards = 1;

// 0 shows the 630's color (when it is there), 1 doesn't
unsigned char colorMode;

uint8_t cycleNextColor()
{
  if (vid_board)
  {
    colorMode = !colorMode;
    vid_set_color(colorMode == 0);
  }
  return colorMode;
}

void setColorMode(unsigned char mode)
{
  colorMode = mode;
}

void enableDoubleBuffer()
{
  vid_direct(false);
}

void disableDoubleBuffer()
{
  vid_flush();
  vid_direct(true);
}

void drawBuffer()
{
  vid_flush();
}

void drawTextAt(unsigned char x, unsigned char y, const char *s)
{
  vid_text(x, y, s, C_PLAIN);
}

void drawText(unsigned char x, unsigned char y, const char *s)
{
  vid_text(x, y, s, C_PLAIN);
}

void clearStatusBar()
{
  static uint8_t row;

  for (row = PLAY_ROWS; row < HEIGHT; row++)
    vid_fill(0, row, WIDTH, ' ', C_CYAN);
}

// The server sends its text in lower case
static void capitalize(unsigned char x, unsigned char y, const char *s)
{
  if (s[0] >= 'a' && s[0] <= 'z')
    vid_put(x, y, s[0] - 32, C_CYAN);
}

void drawStatusTextAt(unsigned char x, const char *s)
{
  vid_text(x, STATUS_Y, s, C_CYAN);
  capitalize(x, STATUS_Y, s);
}

// Text too long for the bar goes on a second line, at a \n or else broken at a
// space
void drawStatusText(const char *s)
{
#if STATUS_LINES > 1
  static uint8_t len, cut;

  clearStatusBar();
  len = (uint8_t)strlen(s);
  for (cut = 0; s[cut] && s[cut] != '\n'; cut++)
    ;
  if (s[cut] != '\n')
  {
    cut = len;
    if (len > WIDTH)
    {
      cut = WIDTH;
      while (cut > 0 && s[cut] != ' ')
        cut--;
      if (cut == 0)
        cut = WIDTH;
    }
  }
  if (cut < len)
  {
    for (len = 0; len < cut && len < WIDTH; len++)
      vid_put(len, STATUS_Y - 1, (uint8_t)s[len], C_CYAN);
    capitalize(0, STATUS_Y - 1, s);
    s += cut;
    if (*s == ' ' || *s == '\n')
      s++;
  }
#else
  clearStatusBar();
#endif
  drawStatusTextAt(0, s);
}

void drawStatusTimer()
{
}

void drawChip(unsigned char x, unsigned char y)
{
  vid_put(x, y, '$', C_YELLOW);
}

void drawBlank(unsigned char x, unsigned char y)
{
  vid_put(x, y, ' ', C_PLAIN);
}

void osiTextCursor(unsigned char x, unsigned char y)
{
  vid_put(x, y, G_BLOCK, C_PLAIN);
}

// No inverse video: the active player's name is yellow and bracketed by
// arrows on whichever sides have room
void osiActiveName(unsigned char x, unsigned char y, unsigned char w)
{
  vid_recolor(x, y, w, C_YELLOW);
  if (x > 0 && vid_get(x - 1, y) == ' ')
    vid_put(x - 1, y, '>', C_YELLOW);
  if (x + w < WIDTH && vid_get(x + w, y) == ' ')
    vid_put(x + w, y, '<', C_YELLOW);
}

static void frame(unsigned char x, unsigned char y, unsigned char w, unsigned char h)
{
  static unsigned char i;

  vid_put(x, y, G_TL, C_GREEN);
  vid_fill(x + 1, y, w, G_TOP, C_GREEN);
  vid_put(x + w + 1, y, G_TR, C_GREEN);
  for (i = 1; i <= h; i++)
  {
    vid_put(x, y + i, G_LEFT, C_GREEN);
    vid_put(x + w + 1, y + i, G_RIGHT, C_GREEN);
  }
  vid_put(x, y + h + 1, G_BL, C_GREEN);
  vid_fill(x + 1, y + h + 1, w, G_BOTTOM, C_GREEN);
  vid_put(x + w + 1, y + h + 1, G_BR, C_GREEN);
}

void drawBox(unsigned char x, unsigned char y, unsigned char w, unsigned char h)
{
  frame(x, y, w, h);
}

// Leaves the status bar, which a screen may set before clearing the table
void resetScreen()
{
  static unsigned char y;

  for (y = 0; y < PLAY_ROWS; y++)
    vid_fill(0, y, WIDTH, ' ', C_PLAIN);
}

static unsigned char suit_glyph(char s)
{
  switch (s)
  {
  case 'h':
    return G_HEART;
  case 'd':
    return G_DIAMOND;
  case 'c':
    return G_CLUB;
  }
  return G_SPADE;
}

// A card is its rank and suit on a tile of its color, red for hearts and
// diamonds and white (grey on the 630) for clubs and spades. The player's own
// hole card, which the others can't see, has a thin bar after it, setting it
// off from the up cards; a face-down one is a checkerboard.
void drawCard(unsigned char x, unsigned char y, unsigned char partial, const char *s, unsigned char isHidden)
{
  static uint8_t rank, suit, color, mark;

  (void)partial;

  if (s[0] == '?')
  {
#if OSI_LAYOUT == 48
    vid_put(x, y, G_BACK, C_BLUE);
    vid_put(x + 1, y, G_BACK, C_BLUE);
    vid_put(x + 2, y, ' ', C_PLAIN);
#else
    vid_put(x, y, G_BACK, C_BLUE);
    vid_put(x + 1, y, G_BACK, C_BLUE);
    vid_put(x, y + 1, G_BACK, C_BLUE);
    vid_put(x + 1, y + 1, G_BACK, C_BLUE);
#endif
    return;
  }

  switch (s[0])
  {
  case 't':
    rank = 'T';
    break;
  case 'a':
  case 'j':
  case 'q':
  case 'k':
    rank = s[0] - 32;
    break;
  default:
    rank = s[0];
  }

  suit = suit_glyph(s[1]);
  color = (suit == G_HEART || suit == G_DIAMOND) ? C_RED : C_WHITE;
  mark = isHidden ? G_LEFT : ' ';

#if OSI_LAYOUT == 48
  vid_put(x, y, rank, color);
  vid_put(x + 1, y, suit, color);
  vid_put(x + 2, y, mark, C_PLAIN);
#else
  vid_put(x, y, rank, color);
  vid_put(x + 1, y, mark, C_PLAIN);
  vid_put(x, y + 1, suit, color);
  vid_put(x + 1, y + 1, ' ', C_PLAIN);
#endif
}

// The move cursor on the status bar is inverted when there is color and
// bracketed when there is not; elsewhere a rule
void drawLine(unsigned char x, unsigned char y, unsigned char w)
{
  if (y != STATUS_Y)
  {
    vid_fill(x, y, w, G_RULE, C_PLAIN);
    return;
  }
  vid_recolor(x, y, w, C_CYAN | C_INVERT);
  if (x > 0 && vid_get(x - 1, y) == ' ')
    vid_put(x - 1, y, '[', C_CYAN);
  if (x + w < WIDTH && vid_get(x + w, y) == ' ')
    vid_put(x + w, y, ']', C_CYAN);
}

void hideLine(unsigned char x, unsigned char y, unsigned char w)
{
  if (y != STATUS_Y)
  {
    vid_fill(x, y, w, ' ', C_PLAIN);
    return;
  }
  vid_recolor(x, y, w, C_CYAN);
  if (x > 0 && vid_get(x - 1, y) == '[')
    vid_put(x - 1, y, ' ', C_CYAN);
  if (x + w < WIDTH && vid_get(x + w, y) == ']')
    vid_put(x + w, y, ' ', C_CYAN);
}

// The four suits in the corners of the play area
void drawBorder()
{
  vid_put(0, 0, G_SPADE, C_PLAIN);
  vid_put(WIDTH - 1, 0, G_HEART, C_RED);
  vid_put(0, PLAY_ROWS - 1, G_DIAMOND, C_RED);
  vid_put(WIDTH - 1, PLAY_ROWS - 1, G_CLUB, C_PLAIN);
}

void drawLogo()
{
  static unsigned char x, y;

#if OSI_LAYOUT == 48
  y = 1;
#else
  y = 4;
#endif
  x = WIDTH / 2 - 12;
  frame(x, y, 22, 2);
  vid_text(x + 5, y + 1, "F U J I N E T", C_YELLOW);
  vid_text(x + 6, y + 2, "5 CARD STUD", C_PLAIN);
  vid_put(x + 2, y + 1, G_SPADE, C_PLAIN);
  vid_put(x + 21, y + 1, G_HEART, C_RED);
  vid_put(x + 2, y + 2, G_DIAMOND, C_RED);
  vid_put(x + 21, y + 2, G_CLUB, C_PLAIN);
}

void initGraphics()
{
  vid_init();
  vid_set_color(colorMode == 0);
}

void resetGraphics()
{
  vid_exit();
}

// The C1P has no vertical sync: frames are 1000/60 ms of the card's clock.
// Its keyboard is a matrix nothing scans but the program, so every frame
// looks: cc65's kbhit() keeps the key it finds for the next cgetc().
void waitvsync()
{
  static uint16_t last;
  static uint8_t phase, len;

  vid_flush();
  kbhit();
  len = phase == 2 ? 16 : 17;
  while ((uint16_t)(port_ticks() - last) < len)
    ;
  last = port_ticks();
  phase = phase == 2 ? 0 : phase + 1;
}

#endif /* BUILD_OSIC1P */
