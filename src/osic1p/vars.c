#ifdef BUILD_OSIC1P

#include "vars.h"

// Seat 0 is the player. The rest follow the table round: up the left side and
// over the top, then down the right. playerX is the first card's column (a
// right-hand seat's cards run leftward from it); playerY its row. Above it are
// the name and the purse, and the bet is at playerY + playerBetY + 1, with
// the last move on the row above it.
#if OSI_LAYOUT == 48

// Three columns: left seats at 0, the centre ones at 17 (a hand is 14 cells
// wide) and right ones at 45, whose name and purse end in column 47. The bets
// sit by the name row, on the side of the hand that has room.
unsigned char playerXMaster[] = { 17, 0, 0, 0, 17, 45, 45, 45 };
unsigned char playerYMaster[] = { 10, 10, 6, 2, 2, 2, 6, 10 };

char playerDirMaster[] = { 1, 1, 1, 1, 1, -1, -1, -1 };
char playerBetXMaster[] = { 10, 10, 10, 10, 10, -6, -6, -6 };
char playerBetYMaster[] = { -2, -2, -2, -2, -2, -2, -2, -2 };

#else

// Two columns of four. A hand is 10 cells wide, so the left seats are at 0 and
// the right ones at 22 (cards 14-23). The bet is on the row below the cards,
// off to one side so it isn't mistaken for the purse of the seat below.
unsigned char playerXMaster[] = { 0, 0, 0, 0, 22, 22, 22, 22 };
unsigned char playerYMaster[] = { 17, 12, 7, 2, 2, 7, 12, 17 };

char playerDirMaster[] = { 1, 1, 1, 1, -1, -1, -1, -1 };
char playerBetXMaster[] = { 5, 5, 5, 5, -2, -2, -2, -2 };
char playerBetYMaster[] = { 1, 1, 1, 1, 1, 1, 1, 1 };

#endif

// Seats to use for each player count, indexes into the arrays above
//                               2                3                4
char playerCountIndex[] = {0,4,0,0,0,0,0,0, 0,2,6,0,0,0,0,0, 0,2,4,6,0,0,0,0,
// 5                6                 7                8
   0,2,3,5,6,0,0,0, 0,2,3,4,5,6,0,0,  0,2,3,4,5,6,7,0, 0,1,2,3,4,5,6,7};

#endif /* BUILD_OSIC1P */
