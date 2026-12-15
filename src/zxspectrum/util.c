#ifdef BUILD_ZXSPECTRUM

/**
 * @brief   ZX Spectrum utilities: the clock and quitting
 * @license gpl v. 3, see LICENSE for details
 */

#include <stdint.h>
#include "../platform-specific/graphics.h"
#include "../platform-specific/util.h"

// The ROM's frame counter, which its interrupt (IM 1, left on) counts up 50
// times a second. Not while the FujiNet card's window is in for a call: the
// card answers that interrupt, so the clock stands still for its length.
#define FRAMES (*(volatile uint16_t *)0x5C78)

// The card's own calls, in fujinet-lib's bus/zxspectrum (not in include/)
#define FUJI_ZX_RESET_CONFIG 1
extern uint8_t fuji_zx_reset(uint8_t target);

static uint16_t timerStart;

void resetTimer()
{
  timerStart = FRAMES;
}

// In sixtieths of a second, as the shared code counts
int getTime()
{
  static uint16_t frames;

  frames = FRAMES - timerStart;
  return (int)(frames + frames / 5);
}

// No lobby for the Spectrum yet: the card resets it into CONFIG
void quit()
{
  drawStatusText("Back to CONFIG..");
  fuji_zx_reset(FUJI_ZX_RESET_CONFIG);
  drawStatusText("The FujiNet card did not answer");
}

#endif /* BUILD_ZXSPECTRUM */
