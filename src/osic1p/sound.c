#ifdef BUILD_OSIC1P

#include <stdint.h>
#include "vid.h"
#include "../platform-specific/sound.h"
#include "../platform-specific/graphics.h"
#include "../misc.h"

// The only sound is the 630 board's tone generator: a divisor at $F7C0 and
// its enable bit in $F7E0. A tone is the divisor's frequency divided down from
// 49152 Hz, so 49152/f; with no 630 there is none, and the calls return at
// once.
#define TONE_DIVISOR (*(volatile uint8_t *)0xF7C0)
#define TONE_CONTROL (*(volatile uint8_t *)0xF7E0)
#define TONE_ON      0x02

#define NOTE_A3  223
#define NOTE_C4  188
#define NOTE_G4  125
#define NOTE_C5  94
#define NOTE_E5  75
#define NOTE_G5  63
#define NOTE_C6  47

static void tone(uint8_t divisor, uint8_t frames)
{
  if (!vid_board)
    return;
  TONE_DIVISOR = divisor;
  TONE_CONTROL = TONE_ON;
  pause(frames);
  TONE_CONTROL = 0;
}

static void rest(uint8_t frames)
{
  if (vid_board)
    pause(frames);
}

void initSound()
{
}

void soundJoinGame()
{
  tone(NOTE_C5, 4);
  tone(NOTE_E5, 4);
  tone(NOTE_G5, 4);
  tone(NOTE_C6, 8);
}

void soundMyTurn()
{
  tone(NOTE_G5, 4);
  rest(2);
  tone(NOTE_C6, 6);
}

void soundGameDone()
{
  tone(NOTE_G4, 5);
  tone(NOTE_C5, 5);
  tone(NOTE_E5, 5);
  tone(NOTE_G5, 10);
}

void soundDealCard()
{
  tone(NOTE_C6, 1);
}

void soundTick()
{
  tone(NOTE_G5, 1);
}

void soundPlayerJoin()
{
  tone(NOTE_E5, 3);
  tone(NOTE_G5, 4);
}

void soundPlayerLeft()
{
  tone(NOTE_G5, 3);
  tone(NOTE_E5, 4);
}

void soundSelectMove()
{
  tone(NOTE_C5, 3);
  tone(NOTE_G5, 4);
}

void soundCursor()
{
  tone(NOTE_E5, 1);
}

void soundCursorInvalid()
{
  tone(NOTE_A3, 3);
}

// One chip for each player, pitched up the table
void soundTakeChip(uint16_t counter)
{
  tone(NOTE_C4 - (uint8_t)(counter * 8), 1);
}

#endif /* BUILD_OSIC1P */
