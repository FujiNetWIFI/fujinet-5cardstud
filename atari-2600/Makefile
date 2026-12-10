# Makefile -- a convenience wrapper. build.sh is the real build.
#
# The root build (mekkogx) drives the cc65/cmoc-family C toolchains; this port
# is 6502 assembly under Macroassembler AS, which is a different toolchain
# entirely, so it stands alone next to intv/, arcadia/, astrocade/, o2/ and
# channelf/ rather than being forced through machinery it would only
# complicate.

ENDPOINT ?= https://5card.carr-designs.com/
FUJI_FIRMWARE ?= $(HOME)/Workspace/fujinet-firmware
MAME_DIR ?= $(HOME)/Workspace/mame-a2600
SECS ?= 200

SRC := $(wildcard src/*.asm src/*.inc)

.PHONY: all run drive smoke frames resettest resetleave shots probe \
        hosttest emu clean

all: build/5card.bin

build/5card.bin: $(SRC) build.sh tools/checkbanks.py tools/mktail.py
	ENDPOINT="$(ENDPOINT)" FUJI_FIRMWARE="$(FUJI_FIRMWARE)" ./build.sh

# Interactive, in a window.
run: all
	MAME=$(MAME_DIR) ./run.sh 5card

# Headless. `drive` plays a hand against the live server and snapshots it;
# `resettest` proves the cartridge's sequence survives the RESET switch.
#
# NOT -nothrottle. The server's start countdown and its move clock are WALL
# CLOCK, so an unthrottled run sits at "starting in 2" forever and never gets
# a turn. FAST=1 is only for screens that wait on nothing.
drive: all
	MAME=$(MAME_DIR) SECS=$(SECS) ./run.sh 5card drive
smoke: drive
# Every picture on line 40 of a 262-line frame, through every network call:
# the display jump test. Needs the same server and fujinet-pc as drive, and
# wants them PRIVATE (a netns): it holds ACKSEQ back to look like a real cart.
frames: all
	MAME=$(MAME_DIR) SECS=$(SECS) ./run.sh 5card frames
resettest: all
	MAME=$(MAME_DIR) SECS=90 ./run.sh 5card resettest
# The RESET SWITCH, which is a different thing from resettest's soft_reset():
# it must give the seat up rather than abandon it.
resetleave: all
	MAME=$(MAME_DIR) DRIVE_LUA=$(PWD)/emu/drive.lua SECS=$(SECS) \
	    ./run.sh 5card resetleave
probe: all
	MAME=$(MAME_DIR) SECS=$(SECS) ./run.sh 5card probe
# A snapshot of every screen, for the eye: the keyboard, the list, the table,
# the move menu, the banner, the menu and its help.
shots: all
	MAME=$(MAME_DIR) SECS=$(SECS) ./run.sh 5card shots

# The cartridge half: the 36-column kernel's generator, its colours and its
# suit glyphs are checked here.
hosttest:
	$(MAKE) -C $(FUJI_FIRMWARE)/pico/atari-2600/firmware/host_test

# Re-graft the cartridge device into MAME. Needed after ANY edit to a shared
# firmware source -- MAME compiles its own copies.
emu:
	$(FUJI_FIRMWARE)/pico/atari-2600/emu/apply.sh $(MAME_DIR)
	$(MAKE) -C $(MAME_DIR) SUBTARGET=a2600 SOURCES=src/mame/atari/a2600.cpp \
	    -j$$(nproc) NOWERROR=1 REGENIE=1

clean:
	rm -rf build
