# MacintoshQL.  Run through ./dmake, which runs this inside the build
# container (docker/Dockerfile): QMAC and QLINK under sQLux.

MINERVA_SRC = third_party/minerva
MINERVA_VER = 1.98j4
B           = build

all: minerva $(B)/macql.hda $(B)/halonly.hda

MQL_ROM = $(B)/mqlrom/mqlrom.bin

QLMAKE = python3 tools/qlmake.py
SRC    = $(shell find src -type f)

# our own code: the boot driver, the boot blocks and the hardware layer
$(B)/hdboot/hdboot.bin: tools/qlmake.py $(SRC)
	$(QLMAKE) --tree mql=src --link dev7_mql_hdboot_link --pic --work $(B)/hdboot --out $@

$(B)/loader/boot.bin: tools/qlmake.py $(SRC)
	$(QLMAKE) --tree mql=src --link dev7_mql_loader_link --pic --work $(B)/loader --out $@

# the keyboard layouts, in the order of LAYOUTS in tools/mqlhd.py
KEYBOARDS = $(foreach k,us uk es de fr,keyboards/$(k).txt)

src/hal/layouts.asm: tools/mkkeys.py $(KEYBOARDS)
	python3 tools/mkkeys.py $(KEYBOARDS) > $@

# the QL's characters for the splash screen, from Minerva's font
src/hal/font.asm: tools/mkfont.py $(MINERVA_SRC)/tb/f0.asm
	python3 tools/mkfont.py $(MINERVA_SRC)/tb/f0.asm > $@

# the version the splash screen shows: VERSION=v1.0, git describe if not said
VERSION ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)

# written only when it changes, so that the hardware layer is not built again
# for nothing: tools/mkversion.py
src/inc/version: FORCE
	@python3 tools/mkversion.py '$(subst ','',$(VERSION))' $@

$(B)/hal/hal.bin: tools/qlmake.py $(SRC) src/hal/layouts.asm src/hal/font.asm src/inc/version
	$(QLMAKE) --tree mql=src --link dev7_mql_hal_link --pic --work $(B)/hal --out $@

# Minerva for the Mac: its sources with our patches (minerva/patches)
# and whole files of ours in place of some of theirs (minerva/replace)
PATCHES  = $(sort $(wildcard minerva/patches/*.diff))
REPLACED = $(shell find minerva/replace -type f)

$(MQL_ROM): tools/qlmake.py $(PATCHES) $(REPLACED) $(shell find $(MINERVA_SRC) -type f -not -path '*/.git/*')
	rm -rf $(B)/mqlrom/src
	mkdir -p $(B)/mqlrom/src
	cp -r $(MINERVA_SRC)/. $(B)/mqlrom/src
	rm -rf $(B)/mqlrom/src/.git
	for p in $(PATCHES); do patch -s -p1 -d $(B)/mqlrom/src < $$p || exit 1; done
	cp -r minerva/replace/. $(B)/mqlrom/src
	$(QLMAKE) --tree m=$(B)/mqlrom/src --link dev7_m_rom_link \
	    --param english --pad 0xc000 --work $(B)/mqlrom/work --out $@

# the MacintoshQL disk, for a BlueSCSI: tools/mqlhd.py
# MDV = 1=game.zip 2=blank:Data 3=image.mdv ... puts cartridges in the drives
BOOTFILES = $(B)/loader/boot.bin $(B)/hdboot/hdboot.bin $(B)/hal/hal.bin
KEYBOARD ?= us
MQLHD     = python3 tools/mqlhd.py new $@ --boot $(B)/loader/boot.bin \
            --driver $(B)/hdboot/hdboot.bin --hal $(B)/hal/hal.bin --keyboard $(KEYBOARD)

# blank cartridges on the shelf of every disk but halonly, Blank1 and on, to
# save to: BLANKS=0 for none
BLANKS ?= 8
BLANKSPEC = $(foreach n,$(shell seq 1 $(BLANKS)),--add blank:Blank$(n))

# Toolkit II in the ROM port, downloaded (tools/getsoft.py): TOOLKIT= for none
TOOLKIT ?= $(B)/toolkit/tk2.rom

$(B)/toolkit/tk2.rom: tools/getsoft.py
	python3 tools/getsoft.py toolkit $@

$(B)/macql.hda: tools/mqlhd.py tools/qdoszip.py $(BOOTFILES) $(MQL_ROM) $(TOOLKIT) $(foreach m,$(MDV),$(wildcard $(word 2,$(subst =, ,$(m)))))
	$(MQLHD) --rom $(MQL_ROM) $(if $(TOOLKIT),--toolkit $(TOOLKIT)) $(foreach m,$(MDV),--mdv $(m)) $(BLANKSPEC)

# the disk with the hardware layer alone, no QL
$(B)/halonly.hda: tools/mqlhd.py $(BOOTFILES)
	$(MQLHD)

# the disk with the library of QL software: tools/getsoft.py downloads it
# into build/soft/cache, or MQL_CACHE
library: $(B)/macql.hda $(TOOLKIT) tools/getsoft.py tools/library.txt
	python3 tools/getsoft.py library $(B)/library.hda --toolkit "$(TOOLKIT)" --blanks $(BLANKS)

# a smaller disk with the classics only, 17 of the best known, Trek on two cartridges (classic in the list)
classics: $(B)/macql.hda $(TOOLKIT) tools/getsoft.py tools/library.txt
	python3 tools/getsoft.py library $(B)/classics.hda --classics --shelf 32 --toolkit "$(TOOLKIT)" --blanks $(BLANKS)

# Minerva as released, rebuilt from its sources
minerva: $(B)/minerva/Minerva_$(MINERVA_VER).bin

$(B)/minerva/Minerva_$(MINERVA_VER).bin: tools/qlmake.py $(shell find $(MINERVA_SRC) -type f -not -path '*/.git/*')
	$(QLMAKE) --tree m=$(MINERVA_SRC) --link dev7_m_rom_link \
	    --param english --pad 0xc000 --work $(B)/minerva --out $@

# the released image, out of the zip in the Minerva repository
$(B)/reference/Minerva_$(MINERVA_VER).bin: $(MINERVA_SRC)/Min198j4.zip
	mkdir -p $(dir $@)
	unzip -o -p $< Minerva_$(MINERVA_VER).bin > $@

# the rebuilt Minerva must be the released one, byte for byte
verify-minerva: $(B)/minerva/Minerva_$(MINERVA_VER).bin $(B)/reference/Minerva_$(MINERVA_VER).bin
	cmp $^ && echo "Minerva $(MINERVA_VER) rebuilt identical to the release"

clean:
	rm -rf $(B)

FORCE:

.PHONY: all library classics minerva verify-minerva clean FORCE
