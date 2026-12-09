package tests

/*
The microdrives, images in RAM in the QLay format: formatted, written and
read by SuperBASIC through Minerva's own microdrive code, the hardware layer
being the tape. An image loaded from the boot diskette is a cartridge in its
drive from the start.
*/

import (
	"encoding/binary"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/ivanizag/izmac"
)

const (
	mdBase    = 0x22a570
	mdLen     = 255 * 686
	mdSlot    = 686
	mdHeader  = 12
	hsMdv     = 128
	payLength = 0x96 // in the boot blocks, src/loader/boot.asm
)

// mdvImage is the image of a drive, 1 to 8, as it is in RAM
func mdvImage(m *izmac.Mac, drive int) []byte {
	image := make([]byte, mdLen)
	base := uint32(mdBase + (drive-1)*mdLen)
	for i := range image {
		image[i] = m.Peek(base + uint32(i))
	}
	return image
}

// withMdv makes a copy of the boot diskette with an image for a drive, as
// tools/mkdisk.py would
func withMdv(t *testing.T, drive int, image []byte) string {
	t.Helper()
	disk, err := os.ReadFile(bootDisk)
	if err != nil {
		t.Skipf("no %v: %v", bootDisk, err)
	}
	payload := binary.BigEndian.Uint32(disk[payLength:])
	binary.BigEndian.PutUint32(disk[1024+hsMdv+4*(drive-1):], payload)
	copy(disk[1024+payload:], image)
	payload += uint32(len(image))
	payload += -payload % 512
	binary.BigEndian.PutUint32(disk[payLength:], payload)
	path := filepath.Join(t.TempDir(), "mdv.dsk")
	if err := os.WriteFile(path, disk, 0o644); err != nil {
		t.Fatal(err)
	}
	return path
}

// basicWait types a line of SuperBASIC and gives the microdrive time
func basicWait(t *testing.T, m *izmac.Mac, line string) {
	t.Helper()
	typeText(t, m, line+"\n")
	m.RunFrames(250)
	noException(t, m)
}

func TestFormatMakesACartridge(t *testing.T) {
	m := bootBasic(t)
	basicWait(t, m, "FORMAT mdv1_Mac")
	image := mdvImage(m, 1)
	sectors := 0
	for s := 0; s < 255; s++ {
		slot := image[s*mdSlot:]
		if slot[10] == 0xff && slot[11] == 0xff {
			sectors++
			if name := string(slot[mdHeader+2 : mdHeader+12]); name != "Mac       " {
				t.Fatalf("sector in slot %v is of medium %q", s, name)
			}
		}
	}
	if sectors < 200 {
		t.Errorf("%v sectors on the cartridge", sectors)
	}
}

func TestAFileIsWrittenAndReadBack(t *testing.T) {
	m := bootBasic(t)
	basicWait(t, m, "FORMAT mdv1_Mac")
	basicWait(t, m, "OPEN_NEW #4,mdv1_note: PRINT #4,\"Plus\": CLOSE #4")
	basicWait(t, m, "OPEN_IN #4,mdv1_note: INPUT #4,a$: CLOSE #4: POKE 98560,CODE(a$)")
	if v := m.Peek(pokeArea); v != 'P' {
		t.Errorf("read back %v from the file", v)
	}
}

func TestAProgramIsSavedAndLoaded(t *testing.T) {
	m := bootBasic(t)
	basicWait(t, m, "FORMAT mdv1_Mac")
	basic(t, m, "10 POKE 98561,42")
	basicWait(t, m, "SAVE mdv1_prog")
	basic(t, m, "NEW")
	basicWait(t, m, "LOAD mdv1_prog")
	basic(t, m, "RUN")
	if v := m.Peek(pokeArea + 1); v != 42 {
		t.Errorf("the loaded program poked %v", v)
	}
}

func TestADriveWithNoCartridgeSaysSo(t *testing.T) {
	m := bootBasic(t)
	basicWait(t, m, "POKE 98560,1: OPEN_IN #4,mdv2_none: POKE 98560,2")
	if v := m.Peek(pokeArea); v != 1 {
		t.Errorf("opening a file on an empty drive went on to poke %v", v)
	}
	basic(t, m, "POKE 98561,3")
	if v := m.Peek(pokeArea + 1); v != 3 {
		t.Errorf("SuperBASIC did not go on after the error")
	}
}

func TestACartridgeFromTheDisketteBoots(t *testing.T) {
	// make a cartridge with a boot program in one run
	m := bootBasic(t)
	basicWait(t, m, "FORMAT mdv1_Boot")
	basic(t, m, "10 POKE 98562,77")
	basicWait(t, m, "SAVE mdv1_boot")
	image := mdvImage(m, 1)
	if !strings.Contains(string(image), "POKE 98562,77") {
		t.Fatal("the program is not in the image")
	}

	// and start another QL with it in mdv1_
	m = bootDiskette(t, withMdv(t, 1, image))
	m.RunFrames(120)
	key(t, m, "Keypad1")
	m.RunFrames(400)
	noException(t, m)
	if v := m.Peek(pokeArea + 2); v != 77 {
		t.Errorf("mdv1_boot did not run: %v", v)
	}
}
