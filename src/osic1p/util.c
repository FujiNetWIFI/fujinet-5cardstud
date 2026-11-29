#ifdef BUILD_OSIC1P

#include <stdint.h>
#include <fujinet-fuji.h>
#include "vid.h"
#include "../platform-specific/graphics.h"
#include "../platform-specific/util.h"

extern uint16_t port_ticks(void);

// The card's clock counts milliseconds; the game's timer counts 60ths of a
// second since the last resetTimer()
static uint16_t timerBase;

void resetTimer(void)
{
  timerBase = port_ticks();
}

int getTime(void)
{
  return (int)(((unsigned long)(uint16_t)(port_ticks() - timerBase) * 3) / 50);
}

// There is no lobby on the C1P: the card puts CONFIG back as drive A and the
// ROM starts over, to its D/C/W/M prompt, where D boots it
void quit(void)
{
  resetGraphics();
  fuji_set_boot_mode(FUJI_BOOT_MODE_CONFIG);
  __asm__("jmp $FF00");
}

#endif /* BUILD_OSIC1P */
