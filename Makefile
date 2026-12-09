# MacintoshQL.  Run through ./dmake, which runs this inside the build
# container (docker/Dockerfile): QMAC and QLINK under sQLux.

MINERVA_SRC = third_party/minerva
MINERVA_VER = 1.98j4
B           = build

all: minerva

# Minerva as released, rebuilt from its sources
minerva: $(B)/minerva/Minerva_$(MINERVA_VER).bin

$(B)/minerva/Minerva_$(MINERVA_VER).bin: tools/qlmake.py $(shell find $(MINERVA_SRC) -type f -not -path '*/.git/*')
	python3 tools/qlmake.py --src $(MINERVA_SRC) --work $(B)/minerva --lang english --out $@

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
