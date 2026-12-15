PRODUCT = fcs
PLATFORMS = apple2 c64 coco msdos adam msxrom model2 h89-cpm h89-hdos nes coleco
# Cannot currently build against fujinet-lib main.
#PLATFORMS += atari5200 atari7800 sms plus4
# Needs getPlatformKey() and platformNameEntry() in src/lynx.
#PLATFORMS += lynx
# Builds, but untested: no Dragon DWLOAD ROM for xroar yet.
#PLATFORMS += dragon

# You can run 'make <platform>' to build for a specific platform,
# or 'make <platform>/<target>' for a platform-specific target.
# Example shortcuts:
#   make coco        → build for coco
#   make apple2/disk → build the 'disk' target for apple2

# SRC_DIRS may use the literal %PLATFORM% token.
# It expands to the chosen PLATFORM plus any of its combos.
SRC_DIRS = src src/%PLATFORM%

# FUJINET_LIB can be
# - a version number such as 4.7.6
# - a directory which contains the libs for each platform
# - a zip file with an archived fujinet-lib
# - a URL to a git repo
# - empty which will use whatever is the latest
# - undefined, no fujinet-lib will be used
FUJINET_LIB = https://github.com/FujiNetWIFI/fujinet-lib.git

# Define extra dirs ("combos") that expand with a platform.
# Format: platform+=combo1,combo2
PLATFORM_COMBOS = \
  c64+=commodore \
  atarixe+=atari \
  msxrom+=msx \
  msxdos+=msx \
  adam_cpm+=adam \
  dragon+=coco

CFLAGS_EXTRA_MSDOS = -q -otexan

CFLAGS_EXTRA_MSXROM = -DBUILD_MSX
# Do not add -lmsxbios here: it displaces routines --generic-console relies on
# and the SCREEN 2 display comes up garbled. src/msx/joyread.asm calls the two
# BIOS entries it needs directly instead.
LDFLAGS_EXTRA_MSXROM += --generic-console -pragma-redirect:CRT_FONT=_font -create-app

CFLAGS_EXTRA_MSX = -DBUILD_MSX
LDFLAGS_EXTRA_MSX += --generic-console -pragma-redirect:CRT_FONT=_font

# z88dk's +coleco -subtype=adam doesn't define an Adam-specific macro, so
# supply the one all of src/adam is guarded by.
CFLAGS_EXTRA_ADAM = -D__ADAM__
LDFLAGS_EXTRA_ADAM += --generic-console -pragma-redirect:CRT_FONT=_font

# ColecoVision cartridge. z88dk puts -D__COLECO__ in the target-wide OPTIONS
# line, so the Adam subtype defines it too -- __COLECO__ alone does not mean
# ColecoVision. src/coleco is therefore guarded by BUILD_COLECO, the same way
# src/msx is, and src/platform-specific/input.h can keep including every
# platform's vars.h unconditionally.
CFLAGS_EXTRA_COLECO = -DBUILD_COLECO
# The console has 1K of RAM and the BIOS owns both ends of it. These two are
# the layout fujinet-firmware/pico/coleco/build.sh proved out: $7000-$702B is
# the cartridge header's own tables, $73B9-$73FF is BIOS scratch, and what is
# left -- 908 bytes -- has to hold BSS, DATA and the C stack. -m leaves a map
# next to the image so that total can actually be read off.
LDFLAGS_EXTRA_COLECO += --generic-console -pragma-redirect:CRT_FONT=_font -m \
  -pragma-define:CRT_ORG_BSS=0x702C \
  -pragma-define:REGISTER_SP=0x73B8 \
  -pragma-define:CLIB_FOPEN_MAX=0

LDFLAGS_EXTRA_APPLE2 = -C src/apple2/apple2-hgr.cfg

# CCP refuses a .COM that reaches past the TPA; the startup zeroes BSS anyway
LDFLAGS_EXTRA_MODEL2 = -pragma-define:CRT_TRIM_BSS=1

# NES cartridge. src/nes is guarded
# by BUILD_NES the way src/coleco is. The linker config is the lib's FujiNet
# layout with the CHR-ROM split so the game's own pattern table sits at $1000
# beside the cc65 font the runtime insists on (see src/nes/nes.cfg).
CFLAGS_EXTRA_NES = -DBUILD_NES
NES_CFG = src/nes/nes.cfg

# Sega Master System cartridge.
# src/sms is guarded by BUILD_SMS the way src/coleco is. -m leaves a map next
# to the image; the client has to end below $7FD8 to stay a 32K image.
CFLAGS_EXTRA_SMS = -DBUILD_SMS
LDFLAGS_EXTRA_SMS += -m -pragma-define:CRT_ENABLE_STDIO=0 \
  -pragma-define:CLIB_FOPEN_MAX=0

# Heathkit H89 (z88dk +hdos / +cpm, the H89 FujiNet card on the 8255 at 0xD0).
# Both builds share src/h89 through the combos below, guarded by __H89__ (which
# both platform .mk files define; the lib keys on it too). The game draws on
# the H19 terminal with its graphics characters and escape codes; each
# r2r-post packs the program onto a 100K H17 disk:
#   r2r/h89-hdos/fcs.h8d: MOUNT SY1: then RUN SY1:FCS.ABS
#   r2r/h89-cpm/fcs.h8d: B:FCS
PLATFORM_COMBOS += h89-cpm+=h89 h89-hdos+=h89
CFLAGS_EXTRA_H89-CPM = -O3
CFLAGS_EXTRA_H89-HDOS = -O3
# No stdio or file handles: the game talks to the console itself
# (src/h89/console.c). -m leaves the map beside the program so the end of BSS
# can be checked against the OS's top of memory.
H89_LDFLAGS = -m \
  -pragma-define:CRT_ENABLE_STDIO=0 \
  -pragma-define:CLIB_FOPEN_MAX=0 \
  -pragma-define:CLIB_OPEN_MAX=0 \
  -pragma-define:CLIB_EXIT_STACK_SIZE=0 \
  -pragma-define:CRT_ENABLE_COMMANDLINE=0
LDFLAGS_EXTRA_H89-CPM = $(H89_LDFLAGS)
LDFLAGS_EXTRA_H89-HDOS = $(H89_LDFLAGS)
H89_APPMAKE ?= z88dk-appmake
PRODUCT_UPPER = FCS

# Atari 7800 cartridge.
# src/atari7800 is guarded by BUILD_ATARI7800 the way src/nes is. The screen is
# the shared MARIA engine (src/atari7800/maria.s); r2r/atari7800 gets fcs.bin
# for the cart and fcs.a78 for MAME.
CFLAGS_EXTRA_ATARI7800 = -DBUILD_ATARI7800

# Atari 5200 cartridge.
# src/atari5200 is guarded by BUILD_ATARI5200 the way src/atari7800 is. The
# screen is the 8-bit client's ANTIC one (src/atari5200/antic.s), whose two
# screens and player/missile memory take the top 4K of the console's RAM.
# r2r/atari5200 gets fcs.bin, for the cart and for MAME alike.
CFLAGS_EXTRA_ATARI5200 = -DBUILD_ATARI5200
LDFLAGS_EXTRA_ATARI5200 = -Wl -D,__RESERVED_MEMORY__=0x1000

# Ohio Scientific Challenger 1P (and Superboard II), with the C1P FujiNet card.
# src/osic1p is guarded by BUILD_OSIC1P the way src/nes is. One source, two
# programs: OSI_LAYOUT is the screen the program draws for, 24 (the stock 24x24)
# or 48 (the C1P Series 2's 48x12), and a build makes r2r/osic1p/fcs.bin for it.
# osic1p-dist builds both and packs them with a boot track that picks one from
# the layout CONFIG saved on the card. The program loads at $1000 and the
# card's RAM at $2000-$7FFF must be on, so it wants an 8K C1P; -m leaves a map
# so the size can be read off.
#   make FUJINET_LIB=<fujinet-lib checkout> PLATFORMS=osic1p OSI_LAYOUT=48 osic1p
OSI_LAYOUT ?= 24
CFLAGS_EXTRA_OSIC1P = -DBUILD_OSIC1P -DOSI_LAYOUT=$(OSI_LAYOUT)
LDFLAGS_EXTRA_OSIC1P = --start-addr 0x1000 -Wl -D,__STACKSIZE__=0x300 \
  -m $(CURDIR)/build/osic1p-$(OSI_LAYOUT).map
# ENDPOINT=http://127.0.0.1:8097/ builds for a private server, for the rig in
# support/osic1p; without it the program plays the live one
ifneq ($(ENDPOINT),)
  CFLAGS_EXTRA_OSIC1P += -DDEFAULT_SERVER_ENDPOINT=$(DSTRING_OPEN)$(ENDPOINT)$(DSTRING_CLOSE)
endif

# The C1P disk, both layouts and the boot track that picks one: build/osic1p/fcs.65d
# (see support/osic1p/build.sh). osic1p-rig makes it for the private server of
# support/osic1p/run.sh, which plays a scenario on it in MAME's c1pfn:
#   make osic1p-rig && support/osic1p/run.sh play build/osic1p/fcs.65d
.PHONY: osic1p-dist osic1p-rig

osic1p-dist:
	FUJINET_LIB=$(FUJINET_LIB) support/osic1p/build.sh

osic1p-rig:
	FUJINET_LIB=$(FUJINET_LIB) support/osic1p/build.sh rig

# ZX Spectrum (48K or more) with the FujiNet card, and fujinet-lib's zxspectrum
# target (not in a release yet: point FUJINET_LIB at a checkout that has it).
# src/zxspectrum is guarded by BUILD_ZXSPECTRUM the way src/nes is. The
# program is a tape, r2r/zxspectrum/fcs.tap: a BASIC loader and the code at
# 32768, which the card boots from slot 1. It draws on the screen itself and
# reads the keyboard itself, so no stdio. The stack starts at FF58h, under
# the UDGs at the top of RAM, out of the contended RAM below 8000h; -m leaves
# a map: the end of BSS has to stay well under it.
#   make FUJINET_LIB=<fujinet-lib checkout> PLATFORMS=zxspectrum zxspectrum
# make zxspectrum-rig builds build/zxspectrum/fcs-rig.tap for the private
# server of the rig in support/zxspectrum (ENDPOINT=http://127.0.0.1:8097/),
# and leaves no objects behind: they don't rebuild when ENDPOINT changes.
CFLAGS_EXTRA_ZXSPECTRUM = -DBUILD_ZXSPECTRUM
LDFLAGS_EXTRA_ZXSPECTRUM = -m -pragma-define:REGISTER_SP=0xFF58 \
  -pragma-define:CRT_ENABLE_STDIO=0 \
  -pragma-define:CLIB_FOPEN_MAX=0 \
  -pragma-define:CLIB_OPEN_MAX=0
ifneq ($(ENDPOINT),)
  CFLAGS_EXTRA_ZXSPECTRUM += -DDEFAULT_SERVER_ENDPOINT=$(DSTRING_OPEN)$(ENDPOINT)$(DSTRING_CLOSE)
endif

.PHONY: zxspectrum-rig

zxspectrum-rig:
	rm -rf build/fcs/zxspectrum
	$(MAKE) PLATFORMS=zxspectrum ENDPOINT=http://127.0.0.1:8097/ zxspectrum
	mkdir -p build/zxspectrum
	mv r2r/zxspectrum/fcs.tap build/zxspectrum/fcs-rig.tap
	rm -rf build/fcs/zxspectrum r2r/zxspectrum

# CoCo 3 build: same sources as CoCo 1/2, compiled with -DCOCO3 for the
# standard 320x200x16 GIME mode. Framebuffer lives at $8000 via MMU
# Task 1, so the program can occupy more low memory than the CoCo 1/2
# build, but must still leave room for the C stack at the top of
# $6000-$7FFF (cmoc's default stack lives ~$7Fxx).
COCO_ORG = 1000
ifeq ($(MAKE_COCO3),COCO3)
  CFLAGS_EXTRA_COCO += -DCOCO3
  LDFLAGS_EXTRA_COCO += --org=$(COCO_ORG) --limit=7000
  COCO_CHARSET_SRC := support/coco/pmode3_coco3.fnt
else
  # CoCo 1/2 hires screen lives at $6000 (src/coco/hires.h). cmoc's
  # default org of $2800 would place code/data straight through it, so
  # the program corrupts itself the moment the screen is cleared.
  LDFLAGS_EXTRA_COCO += --org=$(COCO_ORG) --limit=6000
  COCO_CHARSET_SRC := support/coco/pmode3.fnt
endif

## Dragon specific flags (cmoc)
CFLAGS_EXTRA_DRAGON = \
	-Wno-assign-in-condition \
	--no-relocate \
	--intermediate \
	-DDRAGON \
	--dragon
LDFLAGS_EXTRA_DRAGON = --limit=7b00 --org=$(COCO_ORG) --dragon

# Otherwise the charset rule below is the default goal.
.DEFAULT_GOAL := all

# Stage the active charset .fnt in build/ so src/coco/charset.s can
# INCLUDEBIN a fixed path; the source it's copied from depends on
# whether MAKE_COCO3 was set. charset.o is rebuilt whenever the source
# .fnt or its destination changes.
build/charset_active.fnt: $(COCO_CHARSET_SRC) | build
	cp $< $@

build:
	mkdir -p $@

EXTRA_S_DEPS_COCO = build/charset_active.fnt
EXTRA_S_DEPS_DRAGON = build/charset_active.fnt

include mekkogx/toplevel-rules.mk

# If you need to add extra platform-specific steps, do it below:
#   coco/r2r:: coco/custom-step1
#   coco/r2r:: coco/custom-step2
# or
#   apple2/disk: apple2/custom-step1 apple2/custom-step2

msdos/disk-post::
	mcopy -t -i $(DISK) src/msdos/AUTOEXEC.BAT "::AUTOEXEC.BAT"

# H89: pack the program onto a 100K H17 data disk.
# HDOS: appmake +hdos wants the bare program (the .abs less its 8-byte
# header: FF 00, load, length, entry) and the load address, and names the
# file after -o -- hence the cd.
h89-hdos/r2r-post::
	tail -c +9 $(EXECUTABLE) > $(R2R_PD)/$(PRODUCT).bin
	cd $(R2R_PD) && $(H89_APPMAKE) +hdos -b $(PRODUCT).bin \
	  --org $$(od -An -tu2 -j2 -N2 $(PRODUCT).abs | tr -d ' ') -o $(PRODUCT_UPPER)
	rm -f $(R2R_PD)/$(PRODUCT).bin
	@echo "$(R2R_PD)/$(PRODUCT).h8d: MOUNT SY1: then RUN SY1:$(PRODUCT_UPPER).ABS"

# CP/M: the hz89 format (H17, 40 tracks, 3 boot tracks), then mark the empty
# directory entries appmake leaves zeroed as erased (support/h89).
h89-cpm/r2r-post::
	cd $(R2R_PD) && $(H89_APPMAKE) +cpmdisk -f hz89 --container raw --no-com-file \
	  -b $(PRODUCT).com -o $(PRODUCT).h8d
	python3 -I support/h89/cpm-dir-fixup.py $(R2R_PD)/$(PRODUCT).h8d
	@echo "$(R2R_PD)/$(PRODUCT).h8d: B:$(PRODUCT_UPPER)"

# ColecoVision: headless smoke test in MAME's coleco driver, against a live
# fujinet-pc (the cartridge device dials its BoIP listener on 127.0.0.1:9995).
# MAME resolves rompath, pluginspath and its Lua search path against its OWN
# working directory, so it is run from the MAME tree and everything handed to
# it is absolute -- run it from anywhere else and -autoboot_script is ignored
# silently. That tree needs fujinet-firmware/pico/coleco/emu/apply.sh run
# against it once for -cartslot fujinet to exist.
#
#   make coleco-smoke                        print the screen
#   make coleco-smoke EXPECT="5 CARD STUD"   and assert on it
#   make coleco-smoke SCRIPT="fire,fire"     drive the controller first
#   make coleco-smoke AT=20                  settle longer before sampling
#   make coleco-smoke SETTLE=12 SCRIPT=fire  wait longer before the first press
MAME_DIR    ?= $(HOME)/Workspace/mame
COLECO_ROM  := $(CURDIR)/r2r/coleco/$(PRODUCT).rom
AT          ?= 8
EXPECT      ?=
SCRIPT      ?=
# Each scripted press costs a hold plus a gap; 3s of settle before the first.
SETTLE      ?= 8
SECS        ?= $(shell echo $$(( $(AT) + $(SETTLE) + 2 + $(words $(subst $(comma), ,$(SCRIPT))) )))
comma       := ,

.PHONY: coleco-smoke

coleco-smoke: $(COLECO_ROM)
	cd $(MAME_DIR) && \
	FCS_FONT=$(CURDIR)/src/coleco/font.bin FCS_AT=$(AT) FCS_EXPECT="$(EXPECT)" \
	FCS_SCRIPT="$(SCRIPT)" FCS_SETTLE=$(SETTLE) \
	./mame coleco -cartslot fujinet -cart $(COLECO_ROM) \
	    -video none -sound none -nothrottle -seconds_to_run $(SECS) \
	    -autoboot_script $(CURDIR)/support/coleco/smoke.lua

# NES: headless smoke test in MAME's nes driver, against a live fujinet-pc,
# the same shape as coleco-smoke. The MAME tree needs
# fujinet-firmware/pico/nes/emu/apply.sh run against it once for
# -nes_slot fujinet to exist.
#
#   make nes-smoke                           print the screen
#   make nes-smoke EXPECT="5 CARD STUD"      and assert on it
#   make nes-smoke SCRIPT="a,wait5,a"        drive the joypad first
#                                            (a b select start up down left right waitN)
#   make nes-play                            play it in a window, with sound
NES_ROM := $(CURDIR)/r2r/nes/$(PRODUCT).nes

.PHONY: nes-smoke

nes-smoke: $(NES_ROM)
	cd $(MAME_DIR) && \
	FCS_TILEMAP=$(CURDIR)/support/nes/tilemap.lua FCS_AT=$(AT) FCS_EXPECT="$(EXPECT)" \
	FCS_SCRIPT="$(SCRIPT)" FCS_SETTLE=$(SETTLE) \
	./mame nes -nes_slot fujinet -cart $(NES_ROM) \
	    -video none -sound none -nothrottle -seconds_to_run $(SECS) \
	    -autoboot_script $(CURDIR)/support/nes/smoke.lua

.PHONY: nes-play

nes-play: $(NES_ROM)
	cd $(MAME_DIR) && ./mame nes -nes_slot fujinet -cart $(NES_ROM) -window

# Sega Master System: headless smoke test in MAME's sms1 driver, against a live
# fujinet-pc, the same shape as nes-smoke. The MAME tree needs
# fujinet-firmware/pico/sms/emu/apply.sh run against it once for -slot fujinet
# to exist. Snapshots land in SNAP_DIR.
#
#   make sms-smoke                           print the screen
#   make sms-smoke EXPECT="5 CARD STUD"      and assert on it
#   make sms-smoke SCRIPT="b2,wait5,shot"    drive the joypad first
#                                            (b1 b2 pause up down left right, b2+b1, waitN, shot)
#   make sms-play                            play it in a window, with sound
SMS_ROM  := $(CURDIR)/r2r/sms/$(PRODUCT).sms
SNAP_DIR ?= $(CURDIR)/build/sms/snap

.PHONY: sms-smoke sms-play

sms-smoke: $(SMS_ROM)
	mkdir -p $(SNAP_DIR)
	cd $(MAME_DIR) && \
	FCS_TILEMAP=$(CURDIR)/support/sms/tilemap.lua FCS_AT=$(AT) FCS_EXPECT="$(EXPECT)" \
	FCS_SCRIPT="$(SCRIPT)" FCS_SETTLE=$(SETTLE) \
	./mame sms1 -slot fujinet -cart $(SMS_ROM) -snapshot_directory $(SNAP_DIR) \
	    -video none -sound none -nothrottle -seconds_to_run $(SECS) \
	    -autoboot_script $(CURDIR)/support/sms/smoke.lua

sms-play: $(SMS_ROM)
	cd $(MAME_DIR) && ./mame sms1 -slot fujinet -cart $(SMS_ROM) -window

# Heathkit H89: headless smoke test in FujiNet Go H89's session runner (the
# emulated H89 and H19 with the in-process FujiNet; ~/Workspace/
# fujinet-go-h89-desktop, built), booting 64K CP/M or HDOS 2.0 with the
# game's disk in drive 2. It waits for EXPECT and prints the screen as text;
# STEPS are more session runner steps. --type drops control characters, so
# ESC is --key f1. See support/h89/smoke.sh.
#
#   make h89-smoke                                   CP/M, the title screen
#   make h89-smoke H89_OS=hdos                       the same under HDOS
#   make h89-smoke EXPECT="PLAYERS" STEPS="--wait 6000"
#   make h89-smoke STEPS="--type '\r' --wait 30000" SHOT=/tmp/table.ppm
H89_OS ?= cpm
STEPS  ?=

.PHONY: h89-smoke

h89-smoke:
	EXPECT="$(EXPECT)" SHOT="$(SHOT)" PROGRAM=$(PRODUCT_UPPER) \
	  support/h89/smoke.sh $(H89_OS) $(CURDIR)/r2r/h89-$(H89_OS)/$(PRODUCT).h8d $(STEPS)

# Atari 7800: headless smoke test in MAME's a7800 driver, against a live
# fujinet-pc, the same shape as nes-smoke. The MAME tree needs
# fujinet-firmware/pico/atari-7800/emu/apply.sh run against it once for
# -cartslot fujinet to exist; FUJINET_TCP in the environment moves the BoIP
# address. Snapshots, MAME's nvram and cfg land in A7800_OUT.
#
#   make atari7800-smoke                        print the screen
#   make atari7800-smoke EXPECT="5 CARD STUD"   and assert on it
#   make atari7800-smoke SCRIPT="fire,wait5,shot"  drive the controls first
#       (fire b2 reset select pause up down left right select+pause, waitN,
#        ?TEXT to wait for TEXT on screen, shot)
#   make atari7800-smoke A7800_SYSTEM=a7800p    a PAL console
#   make atari7800-play                         play it in a window, with sound
A7800_MAME_DIR ?= $(HOME)/Workspace/mame-a7800
A7800_MAME     ?= ./a7800
A7800_ROMPATH  ?= $(HOME)/Workspace/mame/roms
A7800_SYSTEM   ?= a7800
A7800_SECS     ?= 300
A7800_ROM      := $(CURDIR)/r2r/atari7800/$(PRODUCT).a78
A7800_OUT      ?= $(CURDIR)/build/atari7800/mame
A7800_ARGS      = $(A7800_SYSTEM) -rompath $(A7800_ROMPATH) -cartslot fujinet -cart $(A7800_ROM) \
                  -snapshot_directory $(A7800_OUT)/snap -nvram_directory $(A7800_OUT)/nvram \
                  -cfg_directory $(A7800_OUT)/cfg

.PHONY: atari7800-smoke atari7800-play

atari7800-smoke: $(A7800_ROM)
	mkdir -p $(A7800_OUT)
	cd $(A7800_MAME_DIR) && \
	FCS_TILEMAP=$(CURDIR)/support/atari7800/tilemap.lua FCS_AT=$(AT) FCS_EXPECT="$(EXPECT)" \
	FCS_SCRIPT="$(SCRIPT)" FCS_SETTLE=$(SETTLE) \
	$(A7800_MAME) $(A7800_ARGS) -video none -sound none -nothrottle -seconds_to_run $(A7800_SECS) \
	    -autoboot_script $(CURDIR)/support/atari7800/smoke.lua

atari7800-play: $(A7800_ROM)
	mkdir -p $(A7800_OUT)
	cd $(A7800_MAME_DIR) && $(A7800_MAME) $(A7800_ARGS) -window

# Atari 5200: headless smoke test in MAME's a5200 driver, against a live
# fujinet-pc, the same shape as atari7800-smoke. The MAME tree needs
# fujinet-firmware/pico/atari-5200/emu/apply.sh run against it once for
# -cartslot fujinet to exist; FUJINET_TCP in the environment moves the BoIP
# address. Snapshots, MAME's nvram and cfg land in A5200_OUT.
#
#   make atari5200-smoke                        print the screen
#   make atari5200-smoke EXPECT="5 CARD STUD"   and assert on it
#   make atari5200-smoke SCRIPT="fire,wait5,shot"  drive the controller first
#       (fire b2 up down left right, k0-k9 star hash start pause reset, waitN,
#        ?TEXT to wait for TEXT on screen, shot)
#   make atari5200-play                         play it in a window, with sound
A5200_MAME_DIR ?= $(HOME)/Workspace/mame-a5200
A5200_MAME     ?= ./a5200
A5200_ROMPATH  ?= $(HOME)/Workspace/mame/roms
A5200_SECS     ?= 300
A5200_ROM      := $(CURDIR)/r2r/atari5200/$(PRODUCT).bin
A5200_OUT      ?= $(CURDIR)/build/atari5200/mame
A5200_ARGS      = a5200 -rompath $(A5200_ROMPATH) -skip_gameinfo -cartslot fujinet \
                  -cart $(A5200_ROM) -snapshot_directory $(A5200_OUT)/snap \
                  -nvram_directory $(A5200_OUT)/nvram -cfg_directory $(A5200_OUT)/cfg

.PHONY: atari5200-smoke atari5200-play

atari5200-smoke: $(A5200_ROM)
	mkdir -p $(A5200_OUT)
	cd $(A5200_MAME_DIR) && \
	FCS_AT=$(AT) FCS_EXPECT="$(EXPECT)" FCS_SCRIPT="$(SCRIPT)" FCS_SETTLE=$(SETTLE) \
	$(A5200_MAME) $(A5200_ARGS) -video none -sound none -nothrottle -seconds_to_run $(A5200_SECS) \
	    -autoboot_script $(CURDIR)/support/atari5200/smoke.lua

atari5200-play: $(A5200_ROM)
	mkdir -p $(A5200_OUT)
	cd $(A5200_MAME_DIR) && $(A5200_MAME) $(A5200_ARGS) -window

# CoCo targets:
#   make coco        → CoCo 1/2 build
#   make coco3       → CoCo 3 build (40-column hires layout)
#   make coco-dist   → combined disk with loader + both CoCo binaries

.PHONY: coco3 coco-dist

coco3:
	$(MAKE) coco MAKE_COCO3=COCO3

# Combined CoCo 1/2 + CoCo 3 disk. The loader (support/coco/loader.c)
# auto-detects the model and runs FCS12 or FCS3.
R2R_PRODUCT = r2r/coco/$(PRODUCT)
COCO_DISK   = $(R2R_PRODUCT).dsk

coco-dist:
	$(MAKE) clean
	rm -rf build
	$(MAKE) coco
	mv $(R2R_PRODUCT).bin $(R2R_PRODUCT)12.bin

	rm -rf build
	$(MAKE) coco3
	mv $(R2R_PRODUCT).bin $(R2R_PRODUCT)3.bin

	cmoc -o $(R2R_PRODUCT).bin support/coco/loader.c

	$(RM) $(COCO_DISK)
	decb dskini $(COCO_DISK)
	decb copy -t -0 support/coco/autoexec.bas $(COCO_DISK),AUTOEXEC.BAS
	decb copy -b -2 $(R2R_PRODUCT).bin   $(COCO_DISK),FCS.BIN
	decb copy -b -2 $(R2R_PRODUCT)12.bin $(COCO_DISK),FCS12.BIN
	decb copy -b -2 $(R2R_PRODUCT)3.bin  $(COCO_DISK),FCS3.BIN
