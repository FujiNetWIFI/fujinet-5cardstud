#ifdef BUILD_ZXSPECTRUM

/**
 * @brief   ZX Spectrum sound: the beeper
 * @license gpl v. 3, see LICENSE for details
 * @verbose Square waves and noise on the speaker (src/zxspectrum/beeper.asm),
 *          the CPU timing them. The cues are the MSX and Adam ones; the very
 *          low ones are raised to where the speaker sounds a note, not a
 *          buzz, and the deal is a flick of noise.
 */

#include <stdint.h>
#include "../platform-specific/sound.h"
#include "../misc.h"

// src/zxspectrum/beeper.asm
extern void zx_tone(uint16_t delay, uint16_t halves);
extern void zx_noise(uint16_t delay, uint16_t count);

/**
 * @brief A note
 * @param hertz pitch
 * @param gate how long it sounds, in frames (50 a second)
 * @param postGate frames of silence after it
 */
static void beep(uint16_t hertz, uint8_t gate, uint8_t postGate)
{
  static uint32_t half;
  static uint16_t delay;

  half = 1750000UL / hertz;               // T-states in half a period
  delay = half > 99 ? (uint16_t)((half - 73) / 26) : 1;
  zx_tone(delay, (uint16_t)(((uint32_t)hertz * gate) / 25));
  pause(postGate);
}

void initSound()
{
}

void soundDealCard()
{
  zx_noise(3, 450);
  pause(4);
}

void soundJoinGame()
{
  beep(430, 5, 8);
  beep(340, 5, 0);
  beep(500, 5, 0);
}

void soundPlayerLeft()
{
  static uint16_t hertz;

  for (hertz = 320; hertz >= 200; hertz -= 40)
    beep(hertz, 2, 15);
}

void soundPlayerJoin()
{
  static uint16_t hertz;

  for (hertz = 200; hertz <= 320; hertz += 40)
    beep(hertz, 2, 15);
}

void soundGameDone()
{
  beep(311, 10, 0);
  beep(330, 20, 0);
  beep(392, 10, 0);
  beep(415, 20, 0);
}

void soundMyTurn()
{
  beep(430, 4, 2);
  beep(430, 4, 2);
}

// Once a second while the player picks a move: a tick, not a tone
void soundTick()
{
  zx_tone(30, 6);
}

void soundCursor()
{
  beep(300, 1, 0);
}

void soundCursorInvalid()
{
  beep(100, 2, 0);
}

void soundSelectMove()
{
  beep(300, 3, 1);
  beep(350, 3, 0);
}

// A chip clinks onto the pot, each a little higher
void soundTakeChip(uint16_t counter)
{
  beep(1200 + counter * 120, 1, 2);
}

#endif /* BUILD_ZXSPECTRUM */
