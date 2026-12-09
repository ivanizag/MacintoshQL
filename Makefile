# MacintoshQL.  Run through ./dmake, which runs this inside the build
# container (docker/Dockerfile): QMAC and QLINK under sQLux.

MINERVA_SRC = third_party/minerva
MINERVA_VER = 1.98j4
B           = build

all: minerva $(B)/macql.dsk

QLMAKE = python3 tools/qlmake.py
SRC    = $(shell find src -type f)

# our own code: the boot blocks and the hardware layer
$(B)/loader/boot.bin: tools/qlmake.py $(SRC)
	$(QLMAKE) --tree mql=src --link dev7_mql_loader_link --pic --work $(B)/loader --out $@

$(B)/hal/hal.bin: tools/qlmake.py $(SRC)
	$(QLMAKE) --tree mql=src --link dev7_mql_hal_link --pic --work $(B)/hal --out $@

# the boot diskette
$(B)/macql.dsk: tools/mkdisk.py $(B)/loader/boot.bin $(B)/hal/hal.bin
	python3 tools/mkdisk.py $(B)/loader/boot.bin $(B)/hal/hal.bin $@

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

.PHONY: all minerva verify-minerva clean
