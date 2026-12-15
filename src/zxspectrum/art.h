/* art.h -- written by support/zxspectrum/mkart.py: edit that, not this. */
#ifndef ART_H
#define ART_H

#include <stdint.h>

/* 8 bytes a cell, top row first. font: characters 20h-7Fh. faces: 52 cards, suit
   by suit (hearts, diamonds, clubs, spades) from the two to the ace, each its four
   cells top left, top right, bottom left, bottom right; back: the same for a back. */
extern const uint8_t font[768];
extern const uint8_t faces[1664];
extern const uint8_t back[32];
extern const uint8_t pieces[160];

#define ART_BLANK (pieces + 0)
#define ART_BLOCK (pieces + 8)
#define ART_CAP_TL (pieces + 16)
#define ART_CAP_TR (pieces + 24)
#define ART_CAP_BL (pieces + 32)
#define ART_CAP_BR (pieces + 40)
#define ART_RISE_TL (pieces + 48)
#define ART_RISE_TR (pieces + 56)
#define ART_CHIP (pieces + 64)
#define ART_FRM_TL (pieces + 72)
#define ART_FRM_TR (pieces + 80)
#define ART_FRM_BL (pieces + 88)
#define ART_FRM_BR (pieces + 96)
#define ART_FRM_H (pieces + 104)
#define ART_FRM_V (pieces + 112)
#define ART_RULE (pieces + 120)
#define ART_FELT_TL (pieces + 128)
#define ART_FELT_TR (pieces + 136)
#define ART_FELT_BL (pieces + 144)
#define ART_FELT_BR (pieces + 152)

#endif /* ART_H */
