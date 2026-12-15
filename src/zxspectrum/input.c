#ifdef BUILD_ZXSPECTRUM

/**
 * @brief   ZX Spectrum keyboard and joystick
 * @license gpl v. 3, see LICENSE for details
 * @verbose The eight half-rows of five keys, scanned straight from the ULA
 *          (fujinet-config's src/zxspectrum/kbd.c does the same). CAPS SHIFT
 *          gives capitals and the Spectrum's own codes for the arrows, DELETE,
 *          EDIT and BREAK; SYMBOL SHIFT the symbols printed in red. A key is
 *          taken once it has held for a frame, then ignored until it has been
 *          let go; every frame looks, so a tap isn't missed while the program
 *          is busy.
 */

#include <stdint.h>
#include <stdbool.h>
#include "vars.h"
#include "../platform-specific/input.h"

// src/zxspectrum/screen.asm: IN from a 16-bit port
extern uint8_t __FASTCALL__ zx_port(uint16_t port);

#define KEMPSTON_PORT 0x001F
#define SAMPLES 2000

// Half-row by half-row (FEFE first), bit 0 up: unshifted, CAPS SHIFT and
// SYMBOL SHIFT. 0 is a shift key itself, or nothing.
static const char plain[41] =
  "\0zxcv" "asdfg" "qwert" "12345" "09876" "poiuy" "\rlkjh" " \0mnb";
static const char capital[41] =
  "\0ZXCV" "ASDFG" "QWERT" "\x07\0\0\0\x08" "\x0C\0\x09\x0B\x0A" "POIUY" "\rLKJH" "\x1B\0MNB";
static const char symbol[41] =
  "\0:`?/" "~|\\{}" "<>><>" "!@#$%" "_)('&" "\";`][" "\r=+-^" " \0.,*";

static bool kempston;

static uint8_t halfRow(uint8_t row)
{
  return zx_port(((uint16_t)(uint8_t)~(1 << row) << 8) | 0xFE);
}

// A Kempston answers with 000FUDLR; with none, the bus floats (FFh in the
// border, screen bytes otherwise), so a frame's worth of reads tells.
void initPlatformKeyboardInput(void)
{
  static uint16_t count;

  kempston = true;
  for (count = 0; count < SAMPLES; count++)
  {
    if (zx_port(KEMPSTON_PORT) & 0xE0)
    {
      kempston = false;
      break;
    }
  }
}

// The key down now, if any; the last one found when several are
static uint8_t scanKeys(void)
{
  static uint8_t key, row, bits, col, idx;
  static bool capsDown, symDown;

  key = 0;
  capsDown = !(halfRow(0) & 0x01);
  symDown = !(halfRow(7) & 0x02);
  for (row = 0, idx = 0; row < 8; row++)
  {
    bits = halfRow(row);
    for (col = 0; col < 5; col++, idx++, bits >>= 1)
      if (!(bits & 1) && plain[idx])
        key = (uint8_t)(symDown ? symbol[idx] : capsDown ? capital[idx] : plain[idx]);
  }
  return key;
}

// The low byte of the ROM's frame counter (its interrupt counts it)
#define FRAMES_LOW (*(volatile uint8_t *)0x5C78)

static uint8_t lastKey, pendingKey;

// Every frame (waitvsync()), and whenever a key is asked for: a key newly
// down is kept until it is asked for, so a tap while the program is busy
// drawing or pausing isn't lost. It counts once it has read the same across
// a frame: CAPS SHIFT and 0 pressed together may reach the scan a moment
// apart, and the 0 alone must not be typed.
void zxPollKeys(void)
{
  static uint8_t key, candidate, since;

  key = scanKeys();
  if (key != candidate)
  {
    candidate = key;
    since = FRAMES_LOW;
    if (!key)
      lastKey = 0;
    return;
  }
  if (!key || key == lastKey || FRAMES_LOW == since)
    return;
  lastKey = key;
  pendingKey = key;
}

int getPlatformKey(void)
{
  static uint8_t key;

  zxPollKeys();
  key = pendingKey;
  pendingKey = 0;
  return key;
}

unsigned char readJoystick()
{
  static uint8_t value;

  if (!kempston)
    return 0;
  value = zx_port(KEMPSTON_PORT);
  if (value & 0xE0)
    return 0;
  return value & 0x1F;
}

#endif /* BUILD_ZXSPECTRUM */
