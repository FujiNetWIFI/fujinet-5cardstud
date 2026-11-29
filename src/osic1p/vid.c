#ifdef BUILD_OSIC1P

#include <string.h>
#include "vid.h"

#define VRAM     ((volatile uint8_t *)0xD000)
#define COLORRAM ((volatile uint8_t *)0xD400)
#define VCTRL    (*(volatile uint8_t *)0xD800)

// The layout bit and 630 color bit of $D800, which can't be read back
#define VCTRL_48  0x01
#define VCTRL_CLR 0x02

#if OSI_LAYOUT == 48
#define FIRST  0x8B // the first visible cell of video RAM
#define STRIDE 64   // and the distance between rows
#define LAYOUT_BITS VCTRL_48
#else
#define FIRST  0x85
#define STRIDE 32
#define LAYOUT_BITS 0
#endif

#define CELLS ((unsigned)WIDTH * HEIGHT)

// The card's CONTROL register and the answer to its INFO command, which the
// card's CONFIG reads too: 'C' '1', then four settings, the last the
// screen preferences. The pipe's reads are the lib's.
#define PIPE_CONTROL (*(volatile uint8_t *)0xC201)
#define CTL_FLUSH    0x08
#define CTL_INFO     0x60
#define INFO_LEN     6
#define INFO_WAIT_MS 300
#define PREF_COLOR   0x02

extern int port_getc_timeout(uint16_t timeout);

bool vid_board, vid_color_on;

static uint8_t vbuf[CELLS];
static uint8_t cbuf[CELLS];
static uint8_t dirty[HEIGHT];
static uint16_t row_cell[HEIGHT]; // where a row starts in video RAM
static bool direct;
static bool card_wants_color;

// Color RAM keeps only 4 bits on a 630 board; nothing else is there
static bool probe_630(void)
{
  static uint8_t old, low, high;

  old = COLORRAM[0];
  COLORRAM[0] = 0x05;
  low = COLORRAM[0] & 0x0F;
  COLORRAM[0] = 0x0A;
  high = COLORRAM[0] & 0x0F;
  COLORRAM[0] = old;
  return low == 0x05 && high == 0x0A;
}

// What the card's CONFIG saved for color; true when no card answers
static bool card_color_pref(void)
{
  static uint8_t info[INFO_LEN], idx;
  static int got;

  PIPE_CONTROL = CTL_FLUSH;
  PIPE_CONTROL = CTL_INFO;
  for (idx = 0; idx < INFO_LEN; idx++)
  {
    got = port_getc_timeout(INFO_WAIT_MS);
    if (got < 0)
      return true;
    info[idx] = (uint8_t)got;
  }
  if (info[0] != 'C' || info[1] != '1')
    return true;
  return (info[5] & PREF_COLOR) != 0;
}

void vid_init(void)
{
  static uint8_t row;

  for (row = 0; row < HEIGHT; row++)
    row_cell[row] = FIRST + (uint16_t)row * STRIDE;

  vid_board = probe_630();
  card_wants_color = vid_board && card_color_pref();
  vid_color_on = false;
  VCTRL = LAYOUT_BITS;

  memset((void *)VRAM, ' ', 0x400);
  memset(vbuf, ' ', sizeof(vbuf));
  memset(cbuf, C_WHITE, sizeof(cbuf));
  memset(dirty, 0, sizeof(dirty));
  direct = false;
}

void vid_exit(void)
{
  VCTRL = 0;
}

void vid_set_color(bool on)
{
  on = on && card_wants_color;
  if (on == vid_color_on)
    return;
  vid_color_on = on;
  VCTRL = LAYOUT_BITS | (on ? VCTRL_CLR : 0);
  if (on)
  {
    memset((void *)COLORRAM, C_WHITE, 0x400);
    // Show the colors the buffer holds
    memset(dirty, 1, sizeof(dirty));
    vid_flush();
  }
}

void vid_direct(bool on)
{
  direct = on;
}

void vid_flush(void)
{
  static uint8_t row, col;
  static volatile uint8_t *v;
  static volatile uint8_t *c;
  static uint8_t *b;
  static uint8_t *k;

  for (row = 0; row < HEIGHT; row++)
  {
    if (!dirty[row])
      continue;
    dirty[row] = 0;
    v = VRAM + row_cell[row];
    c = COLORRAM + row_cell[row];
    b = vbuf + (unsigned)row * WIDTH;
    k = cbuf + (unsigned)row * WIDTH;
    for (col = 0; col < WIDTH; col++)
    {
      if (*v != *b)
        *v = *b;
      if (vid_color_on && (*c & 0x0F) != *k)
        *c = *k;
      v++;
      c++;
      b++;
      k++;
    }
  }
}

void vid_put(uint8_t x, uint8_t y, uint8_t code, uint8_t color)
{
  static unsigned cell;

  if (x >= WIDTH || y >= HEIGHT)
    return;
  cell = (unsigned)y * WIDTH + x;
  vbuf[cell] = code;
  cbuf[cell] = color;
  if (direct)
  {
    VRAM[row_cell[y] + x] = code;
    if (vid_color_on)
      COLORRAM[row_cell[y] + x] = color;
  }
  else
    dirty[y] = 1;
}

void vid_fill(uint8_t x, uint8_t y, uint8_t width, uint8_t code, uint8_t color)
{
  while (width--)
    vid_put(x++, y, code, color);
}

// The character set has a few ASCII codes it draws as something else
static uint8_t to_cell(uint8_t code)
{
  switch (code)
  {
  case '{':
    return '(';
  case '}':
    return ')';
  case '~':
    return '-';
  case '`':
    return '\'';
  case '|':
    return '!';
  }
  if (code < 0x20)
    return ' ';
  return code > 0x7E ? '?' : code;
}

uint8_t vid_text(uint8_t x, uint8_t y, const char *s, uint8_t color)
{
  while (*s)
    vid_put(x++, y, to_cell((uint8_t)*s++), color);
  return x;
}

uint8_t vid_get(uint8_t x, uint8_t y)
{
  if (x >= WIDTH || y >= HEIGHT)
    return ' ';
  return vbuf[(unsigned)y * WIDTH + x];
}

void vid_recolor(uint8_t x, uint8_t y, uint8_t width, uint8_t color)
{
  while (width--)
  {
    if (x < WIDTH)
      vid_put(x, y, vid_get(x, y), color);
    x++;
  }
}

#endif /* BUILD_OSIC1P */
