#ifdef BUILD_ZXSPECTRUM

#include "vars.h"

// The Adam's 32x24 seats: three hands down each side and two in the middle.
// A card is two cells wide and four tall, so a hand of five is ten columns:
// 0-9 on the left, 11-20 in the middle and 22-31 on the right, whose cards
// run leftward from column 30. Names sit on the row above the cards and
// purses on the row above that.
unsigned char playerXMaster[] = { 11, 0, 0, 0, 11, 30, 30, 30 };
unsigned char playerYMaster[] = { 18, 18, 10, 2, 2, 2, 10, 18 };

char playerDirMaster[] = { 1, 1, 1, 1, 1, -1, -1, -1 };
char playerBetXMaster[] = { 3, 10, 10, 10, 3, -8, -8, -8 };
char playerBetYMaster[] = { -4, -4, 0, 4, 4, 4, 0, -4 };

//                               2                3                4
char playerCountIndex[] = {0,4,0,0,0,0,0,0, 0,2,6,0,0,0,0,0, 0,2,4,6,0,0,0,0,
// 5                6                 7                8
    0,2,3,5,6,0,0,0, 0,2,3,4,5,6,0,0,  0,2,3,4,5,6,7,0, 0,1,2,3,4,5,6,7};

#endif /* BUILD_ZXSPECTRUM */
