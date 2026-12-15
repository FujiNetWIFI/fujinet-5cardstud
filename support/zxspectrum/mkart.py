#!/usr/bin/env python3
"""mkart.py -- the ZX Spectrum client's pictures, drawn here in text: writes
src/zxspectrum/art.c and art.h, and support/zxspectrum/font.bin (the rig's screen reader).

    mkart.py [--preview FILE.png]

A card is 16x24 pixels in a box of 2x4 cells. The top and bottom cells are its caps, the
card's top and bottom 4 pixel rows drawn in white ink on the felt's paper, corners rounded.
The 2x2 cells between are one attribute, white paper and the suit's ink, so the card's face
is a 16x16 picture in one color: the rank and a small suit down the left, a big suit (or a
figure) on the right. Column 0 is left clear for the line the client draws where a card
sits against the one before it, column 1 to keep that line off the rank.

The font is the Namco arcade font of the Adam, MSX and ColecoVision clients (src/adam/
font.bin), with the lower case fujinet-rss-ticker's tools/adamfont.py draws for it.
--preview draws every card, the backs and the other pieces in the Spectrum's colors.
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
SRC = os.path.join(REPO, "src", "zxspectrum")

# ---- ranks: 5 wide (the ten 6), 7 tall, from column 2, row 1 of the face -----------------

RANKS = {
    "a": [".###.",
          "##.##",
          "##.##",
          "#####",
          "##.##",
          "##.##",
          "##.##"],
    "2": [".###.",
          "##.##",
          "...##",
          "..##.",
          ".##..",
          "##...",
          "#####"],
    "3": ["####.",
          "...##",
          "...##",
          ".###.",
          "...##",
          "...##",
          "####."],
    "4": ["...##",
          "..###",
          ".#.##",
          "#..##",
          "#####",
          "...##",
          "...##"],
    "5": ["#####",
          "##...",
          "####.",
          "...##",
          "...##",
          "##.##",
          ".###."],
    "6": [".###.",
          "##...",
          "##...",
          "####.",
          "##.##",
          "##.##",
          ".###."],
    "7": ["#####",
          "...##",
          "...##",
          "..##.",
          "..##.",
          ".##..",
          ".##.."],
    "8": [".###.",
          "##.##",
          "##.##",
          ".###.",
          "##.##",
          "##.##",
          ".###."],
    "9": [".###.",
          "##.##",
          "##.##",
          ".####",
          "...##",
          "...##",
          ".###."],
    "t": ["##.###",
          "##.#.#",
          "##.#.#",
          "##.#.#",
          "##.#.#",
          "##.#.#",
          "##.###"],
    "j": ["..###",
          "...##",
          "...##",
          "...##",
          "##.##",
          "##.##",
          ".###."],
    "q": [".###.",
          "##.##",
          "##.##",
          "##.##",
          "##.##",
          ".###.",
          "...##"],
    "k": ["##.##",
          "##.##",
          "####.",
          "###..",
          "####.",
          "##.##",
          "##.##"],
}

# ---- suits ------------------------------------------------------------------------------

SMALL = {   # under the rank: column 2, row 9 (not on an ace)
    "h": [".#.#.",
          "#####",
          "#####",
          ".###.",
          "..#.."],
    "d": ["..#..",
          ".###.",
          "#####",
          ".###.",
          "..#.."],
    "c": [".###.",
          ".###.",
          "#.#.#",
          "#####",
          "..#..",
          ".###."],
    "s": ["..#..",
          ".###.",
          "#####",
          "#####",
          "..#..",
          ".###."],
}

PIP = {     # the big suit of a number card: column 8, row 5 (the MS-DOS client's suits)
    "h": [".##.##.",
          "#######",
          "#######",
          ".#####.",
          "..###..",
          "...#...",
          "......."],
    "d": ["...#...",
          "..###..",
          ".#####.",
          "#######",
          ".#####.",
          "..###..",
          "...#..."],
    "c": ["..###..",
          "..###..",
          "##.#.##",
          "#######",
          "##.#.##",
          "...#...",
          ".#####."],
    "s": ["...#...",
          "..###..",
          ".#####.",
          "#######",
          "###.###",
          "...#...",
          ".#####."],
}

ACE = {     # an ace's: column 6, row 6
    "h": [".###.###.",
          "#########",
          "#########",
          "#########",
          ".#######.",
          "..#####..",
          "...###...",
          "....#....",
          "........."],
    "d": ["....#....",
          "...###...",
          "..#####..",
          ".#######.",
          "#########",
          ".#######.",
          "..#####..",
          "...###...",
          "....#...."],
    "c": ["...###...",
          "..#####..",
          "...###...",
          ".###.###.",
          "#########",
          ".###.###.",
          "....#....",
          "...###...",
          "..#####.."],
    "s": ["....#....",
          "...###...",
          "..#####..",
          ".#######.",
          "#########",
          "####.####",
          "....#....",
          "...###...",
          ".#######."],
}

# ---- the court cards' figures: 7 wide, 14 tall, column 8, row 1; the ink is the figure ----

FIGURE = {
    "k": ["#.#.#.#",
          "#######",
          "#.....#",
          "#.#.#.#",
          "#.....#",
          "#.###.#",
          ".#####.",
          "..###..",
          "#######",
          "#.#.#.#",
          "##.#.##",
          "#.#.#.#",
          "##.#.##",
          "#######"],
    "q": ["..#.#..",
          ".#####.",
          "#.....#",
          "#.#.#.#",
          "#.....#",
          "#..#..#",
          "##...##",
          ".#####.",
          "...#...",
          ".#####.",
          "##...##",
          "#.#.#.#",
          "##.#.##",
          "#######"],
    "j": [".####..",
          "######.",
          ".#...#.",
          ".#.#.#.",
          ".#...#.",
          ".#.#.#.",
          "..###..",
          "...#...",
          ".#####.",
          "##.#.##",
          "#.###.#",
          "##.#.##",
          "#.###.#",
          "#######"],
}

SUITS = "hdcs"          # the client's order: hearts, diamonds, clubs, spades
RANK_ORDER = "23456789tjqka"

# ---- other pieces, 8x8 ------------------------------------------------------------------

PIECES = {
    "blank": ["........"] * 8,
    "block": ["########"] * 8,
    # the caps: the card's top (or bottom) 4 rows, the outer corner rounded
    "cap_tl": ["........", "........", "........", "........",
               "..######", ".#######", "########", "########"],
    "cap_tr": ["........", "........", "........", "........",
               "######..", "#######.", "########", "########"],
    "cap_bl": ["########", "########", ".#######", "..######",
               "........", "........", "........", "........"],
    "cap_br": ["########", "########", "#######.", "######..",
               "........", "........", "........", "........"],
    # a chip: round, its edge notched
    "chip": ["..####..",
             ".#.##.#.",
             "##.##.##",
             "#.####.#",
             "#.####.#",
             "##.##.##",
             ".#.##.#.",
             "..####.."],
    # frames: a 2-pixel line through the middle of the cell
    "frm_tl": ["........", "........", "........", "....####",
               "...#####", "...##...", "...##...", "...##..."],
    "frm_tr": ["........", "........", "........", "####....",
               "#####...", "...##...", "...##...", "...##..."],
    "frm_bl": ["...##...", "...##...", "...##...", "...#####",
               "....####", "........", "........", "........"],
    "frm_br": ["...##...", "...##...", "...##...", "#####...",
               "####....", "........", "........", "........"],
    "frm_h": ["........", "........", "........", "########",
              "########", "........", "........", "........"],
    "frm_v": ["...##..."] * 8,
    "rule": ["........", "........", "........", "........",
             "........", "........", "########", "........"],
    # the felt's corners, in green ink on the black around it
    "felt_tl": ["....####", "..######", ".#######", ".#######",
                "########", "########", "########", "########"],
    "felt_tr": ["####....", "######..", "#######.", "#######.",
                "########", "########", "########", "########"],
    "felt_bl": ["########", "########", "########", "########",
                ".#######", ".#######", "..######", "....####"],
    "felt_br": ["########", "########", "########", "########",
                "#######.", "#######.", "######..", "####...."],
}
PIECE_ORDER = ["blank", "block", "cap_tl", "cap_tr", "cap_bl", "cap_br",
               "chip", "frm_tl", "frm_tr", "frm_bl", "frm_br", "frm_h", "frm_v", "rule",
               "felt_tl", "felt_tr", "felt_bl", "felt_br"]


def back_face():
    """The back's 16x16 face, white ink on its color: a 2-pixel white margin at the sides,
    1 at the top and bottom, then a lattice of diamonds."""
    rows = []
    for row in range(16):
        line = []
        for col in range(16):
            edge = col < 2 or col > 13 or row < 1 or row > 14
            lattice = (col + row) % 4 == 0 or (col - row) % 4 == 0
            line.append(1 if edge or lattice else 0)
        rows.append(line)
    return rows


def blank_face():
    return [[0] * 16 for _row in range(16)]


def stamp(face, art, left, top):
    for drow, line in enumerate(art):
        for dcol, cell in enumerate(line):
            if cell == "#":
                face[top + drow][left + dcol] = 1


def card_face(rank, suit):
    face = blank_face()
    stamp(face, RANKS[rank], 2, 1)
    if rank in FIGURE:
        stamp(face, SMALL[suit], 2, 9)
        stamp(face, FIGURE[rank], 8, 1)
    elif rank == "a":
        stamp(face, ACE[suit], 6, 6)
    else:
        stamp(face, SMALL[suit], 2, 9)
        stamp(face, PIP[suit], 8, 5)
    return face


def face_cells(face):
    """16x16 -> the four cells' bytes: top left, top right, bottom left, bottom right."""
    out = []
    for top, left in ((0, 0), (0, 8), (8, 0), (8, 8)):
        for row in range(8):
            byte = 0
            for col in range(8):
                if face[top + row][left + col]:
                    byte |= 0x80 >> col
            out.append(byte)
    return out


def piece_bytes(rows):
    return [sum(0x80 >> idx for idx, cell in enumerate(line) if cell == "#") for line in rows]


# The lower case drawn for the Namco font in fujinet-rss-ticker's tools/adamfont.py: 7 columns
# (the 8th is the gap) on the capitals' baseline, x-height rows 2-6, ascenders from row 0,
# descenders folded into row 7. Rows not given are blank.
LOWER = {
    "a": {2: ".####..", 3: ".....##", 4: ".######", 5: "##...##", 6: ".######"},
    "b": {0: "##.....", 1: "##.....", 2: "######.", 3: "##...##", 4: "##...##", 5: "##...##",
          6: "######."},
    "c": {2: ".#####.", 3: "##.....", 4: "##.....", 5: "##.....", 6: ".#####."},
    "d": {0: ".....##", 1: ".....##", 2: ".######", 3: "##...##", 4: "##...##", 5: "##...##",
          6: ".######"},
    "e": {2: ".#####.", 3: "##...##", 4: "#######", 5: "##.....", 6: ".#####."},
    "f": {0: "...###.", 1: "..##...", 2: "######.", 3: "..##...", 4: "..##...", 5: "..##...",
          6: "..##..."},
    "g": {2: ".######", 3: "##...##", 4: "##...##", 5: ".######", 6: ".....##", 7: ".#####."},
    "h": {0: "##.....", 1: "##.....", 2: "######.", 3: "##...##", 4: "##...##", 5: "##...##",
          6: "##...##"},
    "i": {0: "..##...", 2: ".###...", 3: "..##...", 4: "..##...", 5: "..##...", 6: ".####.."},
    "j": {0: "....##.", 2: "...###.", 3: "....##.", 4: "....##.", 5: "....##.", 6: "##..##.",
          7: ".####.."},
    "k": {0: "##.....", 1: "##.....", 2: "##..##.", 3: "##.##..", 4: "####...", 5: "##.##..",
          6: "##..##."},
    "l": {0: ".###...", 1: "..##...", 2: "..##...", 3: "..##...", 4: "..##...", 5: "..##...",
          6: ".####.."},
    "m": {2: "###.##.", 3: "##.#.##", 4: "##.#.##", 5: "##.#.##", 6: "##...##"},
    "n": {2: "######.", 3: "##...##", 4: "##...##", 5: "##...##", 6: "##...##"},
    "o": {2: ".#####.", 3: "##...##", 4: "##...##", 5: "##...##", 6: ".#####."},
    "p": {2: "######.", 3: "##...##", 4: "##...##", 5: "######.", 6: "##.....", 7: "##....."},
    "q": {2: ".######", 3: "##...##", 4: "##...##", 5: ".######", 6: ".....##", 7: ".....##"},
    "r": {2: "##.###.", 3: "###..##", 4: "##.....", 5: "##.....", 6: "##....."},
    "s": {2: ".######", 3: "##.....", 4: ".#####.", 5: ".....##", 6: "######."},
    "t": {0: "..##...", 1: "..##...", 2: "######.", 3: "..##...", 4: "..##...", 5: "..##...",
          6: "...###."},
    "u": {2: "##...##", 3: "##...##", 4: "##...##", 5: "##...##", 6: ".######"},
    "v": {2: "##...##", 3: "##...##", 4: "##...##", 5: ".##.##.", 6: "..###.."},
    "w": {2: "##...##", 3: "##.#.##", 4: "##.#.##", 5: "#######", 6: ".##.##."},
    "x": {2: "##...##", 3: ".##.##.", 4: "..###..", 5: ".##.##.", 6: "##...##"},
    "y": {2: "##...##", 3: "##...##", 4: "##...##", 5: ".######", 6: ".....##", 7: ".#####."},
    "z": {2: "#######", 3: "....##.", 4: "..###..", 5: ".##....", 6: "#######"},
}


def namco_font():
    """Characters 20h-7Fh, 8 bytes each: src/adam/font.bin, its a-z (copies of A-Z) drawn anew."""
    data = list(open(os.path.join(REPO, "src", "adam", "font.bin"), "rb").read())
    assert len(data) == 96 * 8
    for char, rows in LOWER.items():
        base = (ord(char) - 0x20) * 8
        for line in range(8):
            cells = rows.get(line, ".......")
            data[base + line] = sum(0x80 >> idx for idx, cell in enumerate(cells) if cell == "#")
    return data


def c_array(name, data, per_line=16, comment=None):
    out = []
    if comment:
        out.append("/* %s */" % comment)
    out.append("const uint8_t %s[%d] = {" % (name, len(data)))
    for start in range(0, len(data), per_line):
        out.append("  " + ", ".join("0x%02X" % byte for byte in data[start:start + per_line]) + ",")
    out.append("};")
    return "\n".join(out)


def write_sources():
    font = namco_font()
    faces = []
    for suit in SUITS:
        for rank in RANK_ORDER:
            faces += face_cells(card_face(rank, suit))
    pieces = []
    for name in PIECE_ORDER:
        pieces += piece_bytes(PIECES[name])
    back = face_cells(back_face())

    header = ["/* art.h -- written by support/zxspectrum/mkart.py: edit that, not this. */",
              "#ifndef ART_H", "#define ART_H", "", "#include <stdint.h>", "",
              "/* 8 bytes a cell, top row first. font: characters 20h-7Fh. faces: 52 cards, suit",
              "   by suit (hearts, diamonds, clubs, spades) from the two to the ace, each its four",
              "   cells top left, top right, bottom left, bottom right; back: the same for a back. */",
              "extern const uint8_t font[%d];" % len(font),
              "extern const uint8_t faces[%d];" % len(faces),
              "extern const uint8_t back[%d];" % len(back),
              "extern const uint8_t pieces[%d];" % len(pieces), ""]
    for idx, name in enumerate(PIECE_ORDER):
        header.append("#define ART_%s (pieces + %d)" % (name.upper(), idx * 8))
    header += ["", "#endif /* ART_H */", ""]
    with open(os.path.join(SRC, "art.h"), "w") as out:
        out.write("\n".join(header))

    body = ["#ifdef BUILD_ZXSPECTRUM", "",
            "/* art.c -- written by support/zxspectrum/mkart.py: edit that, not this. */", "",
            "#include \"art.h\"", "",
            c_array("font", font, comment="the Namco font (src/adam/font.bin) with lower case"), "",
            c_array("faces", faces), "", c_array("back", back), "",
            c_array("pieces", pieces, per_line=8), "", "#endif /* BUILD_ZXSPECTRUM */", ""]
    with open(os.path.join(SRC, "art.c"), "w") as out:
        out.write("\n".join(body))
    with open(os.path.join(HERE, "font.bin"), "wb") as out:
        out.write(bytes(font))
    return font, faces, back, pieces


# ---- preview -----------------------------------------------------------------------------

PALETTE = [(0, 0, 0), (0, 0, 0xD7), (0xD7, 0, 0), (0xD7, 0, 0xD7),
           (0, 0xD7, 0), (0, 0xD7, 0xD7), (0xD7, 0xD7, 0), (0xD7, 0xD7, 0xD7)]
GREEN, WHITE, RED, BLACK, BLUE, YELLOW = 4, 7, 2, 0, 1, 6


class Screen:
    def __init__(self):
        self.bits = [[0] * 256 for _row in range(192)]
        self.attr = [[(GREEN, WHITE)] * 32 for _row in range(24)]   # (paper, ink)

    def cell(self, col, row, data, paper, ink, orl=False):
        if not (0 <= col < 32 and 0 <= row < 24):
            return
        for line in range(8):
            for bit in range(8):
                val = (data[line] >> (7 - bit)) & 1
                if orl:
                    self.bits[row * 8 + line][col * 8 + bit] |= val
                else:
                    self.bits[row * 8 + line][col * 8 + bit] = val
        self.attr[row][col] = (paper, ink)

    def text(self, col, row, string, font, paper=GREEN, ink=WHITE):
        for idx, char in enumerate(string):
            code = ord(char) - 0x20
            self.cell(col + idx, row, font[code * 8:code * 8 + 8], paper, ink)

    def png(self, path, scale=3):
        from PIL import Image
        img = Image.new("RGB", (256 * scale + 64 * scale, 192 * scale + 48 * scale), (0, 0, 0))
        pix = img.load()
        for ypos in range(192):
            for xpos in range(256):
                paper, ink = self.attr[ypos // 8][xpos // 8]
                color = PALETTE[ink if self.bits[ypos][xpos] else paper]
                for yoff in range(scale):
                    for xoff in range(scale):
                        pix[(xpos + 32) * scale + xoff, (ypos + 24) * scale + yoff] = color
        img.save(path)


def preview(path, font, faces, back, pieces):
    def piece(name):
        idx = PIECE_ORDER.index(name)
        return pieces[idx * 8:idx * 8 + 8]

    scr = Screen()
    for row in range(24):
        for col in range(32):
            scr.cell(col, row, piece("blank"), BLACK if row >= 22 else GREEN, WHITE)

    def card(col, row, rank, suit, lifted=False, divider=False):
        idx = SUITS.index(suit) * 13 + RANK_ORDER.index(rank)
        cells = faces[idx * 32:idx * 32 + 32]
        ink = RED if suit in "hd" else BLACK
        if lifted:                      # the whole card a cell higher, the felt below it
            scr.cell(col, row + 3, piece("blank"), GREEN, WHITE)
            scr.cell(col + 1, row + 3, piece("blank"), GREEN, WHITE)
            row -= 1
        scr.cell(col, row, piece("cap_tl"), GREEN, WHITE)
        scr.cell(col + 1, row, piece("cap_tr"), GREEN, WHITE)
        scr.cell(col, row + 3, piece("cap_bl"), GREEN, WHITE)
        scr.cell(col + 1, row + 3, piece("cap_br"), GREEN, WHITE)
        for quad, (dcol, drow) in enumerate(((0, 1), (1, 1), (0, 2), (1, 2))):
            data = list(cells[quad * 8:quad * 8 + 8])
            if divider and dcol == 0:
                data = [byte | 0x80 for byte in data]
            scr.cell(col + dcol, row + drow, data, WHITE, ink)

    def back_card(col, row, cols=(0, 1)):
        for dcol in cols:
            scr.cell(col + dcol, row, piece("cap_tl" if dcol == 0 else "cap_tr"), GREEN, WHITE)
            scr.cell(col + dcol, row + 3, piece("cap_bl" if dcol == 0 else "cap_br"), GREEN, WHITE)
            for drow in (1, 2):
                quad = (drow - 1) * 2 + dcol
                scr.cell(col + dcol, row + drow, back[quad * 8:quad * 8 + 8], BLUE, WHITE)

    # every card: four rows of 13
    for sidx, suit in enumerate(SUITS):
        for ridx, rank in enumerate(RANK_ORDER):
            card(ridx * 2 + 3, sidx * 4, rank, suit, divider=ridx > 0)
    # a hand: the lifted hole card, then four up cards; another seat's hand with its sliver
    card(1, 17, "q", "s", lifted=True)
    card(3, 17, "t", "h", divider=True)
    card(5, 17, "q", "d", divider=True)
    card(7, 17, "7", "c", divider=True)
    card(9, 17, "a", "h", divider=True)
    back_card(13, 17, cols=(0,))
    card(14, 17, "k", "c")
    card(16, 17, "3", "s", divider=True)
    back_card(20, 17)
    scr.cell(24, 18, piece("chip"), GREEN, YELLOW)
    scr.text(25, 18, "120", font, GREEN, BLACK)
    scr.text(1, 15, "Jim Bot  Kirk Bot  Rig", font, GREEN, BLACK)
    scr.text(1, 13, "The quick brown fox jumps", font, GREEN, BLACK)
    scr.cell(24, 20, piece("frm_tl"), GREEN, YELLOW)
    scr.cell(25, 20, piece("frm_h"), GREEN, YELLOW)
    scr.cell(26, 20, piece("frm_tr"), GREEN, YELLOW)
    scr.cell(24, 21, piece("frm_bl"), GREEN, YELLOW)
    scr.cell(25, 21, piece("frm_h"), GREEN, YELLOW)
    scr.cell(26, 21, piece("frm_br"), GREEN, YELLOW)
    scr.text(0, 22, "Thom won with a pair of Queens", font, BLACK, WHITE)
    scr.text(0, 23, " Fold ", font, YELLOW, BLACK)
    scr.text(6, 23, " Check  Bet 5  Raise 10", font, BLACK, WHITE)
    scr.png(path)


def main():
    font, faces, back, pieces = write_sources()
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1], font, faces, back, pieces)


if __name__ == "__main__":
    main()
