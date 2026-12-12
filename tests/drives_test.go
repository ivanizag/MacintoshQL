package tests

/*
The drives overlay (src/hal/drives.asm): the keypad's 7 shows what is in
each drive and the shelf of cartridges on the disk, over the QL's screen,
and changes what is in the drives while the QL goes on.
*/

import (
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"testing"

	"github.com/ivanizag/izmac"
)

const (
	drvX, shfX = 16, 196  // the columns, dx.drv and dx.shf
	drvRows    = 44       // the first row under the top of the QL's lines
	drvRow     = 12       // dh.row
	shHead     = 0x3ec000 // sh_head: what is where on the shelf
)

// textWrong counts the pixels of the characters of s, drawn from x, y in
// the QL's font on white, that are not as they should be
func textWrong(t *testing.T, m *izmac.Mac, x, y int, s string) int {
	t.Helper()
	font := qlFont(t)
	wrong := 0
	for i, c := range s {
		for row, bits := range font[c-0x20] {
			for col := 0; col < 6; col++ {
				px := x + i*6 + col
				want := bits&(0x80>>col) != 0
				b := m.Peek(scrMain + uint32((y+row)*scrLine+px/8))
				if black := (b>>(7-px%8))&1 == 1; black != want {
					wrong++
				}
			}
		}
	}
	return wrong
}

// checkRow fails if a row of a column does not say what it should
func checkRow(t *testing.T, m *izmac.Mac, x, row int, s string) {
	t.Helper()
	if w := textWrong(t, m, x, qlYtop+drvRows+row*drvRow, s); w > 0 {
		t.Errorf("row %v at x %v is not %q: %v pixels wrong", row, x, s, w)
	}
}

// hostCartridge makes a directory with one file, a cartridge for mqlhd
func hostCartridge(t *testing.T, medium, file string, data []byte) string {
	t.Helper()
	dir := filepath.Join(t.TempDir(), medium)
	if err := os.Mkdir(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(dir, file), data, 0o644); err != nil {
		t.Fatal(err)
	}
	return dir
}

func TestTheDrivesOverlayChangesTheCartridges(t *testing.T) {
	disk := emptyShelf(t)
	mqlhd(t, "put", disk, "1", hostCartridge(t, "One", "a", []byte("Apple\n")))
	mqlhd(t, "add", disk, hostCartridge(t, "Two", "b", []byte("Banana\n")))
	m := startBoot(t, disk)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()

	key(t, m, "Keypad7")
	m.RunFrames(5)
	checkRow(t, m, drvX, 1, "mdv2_  -         ")
	checkRow(t, m, shfX, 1, "  2  Two       ")
	checkRow(t, m, shfX, 2, "  3  -         ")

	// to the shelf, down to Two, into drive 2
	key(t, m, "Tab")
	key(t, m, "Down")
	key(t, m, "2")
	m.RunFrames(60) // a cartridge from the disk takes most of a second
	noException(t, m)
	checkRow(t, m, drvX, 1, "mdv2_  Two       ")
	checkRow(t, m, shfX, 0, "  1  One         in mdv1_")
	if v := m.Peek(shHead + 16 + 1); v != 2 {
		t.Errorf("drive 2 has place %v", v)
	}

	// the keys are the overlay's: nothing reached SuperBASIC
	key(t, m, "Keypad7")
	m.RunFrames(5)
	basicWait(t, m, "OPEN_IN #4,mdv2_b: INPUT #4,a$: CLOSE #4: POKE 98560,CODE(a$)")
	if v := m.Peek(pokeArea); v != 'B' {
		t.Errorf("read %v from the cartridge put in drive 2", v)
	}
	if has, image := onDisk(t, disk, 2); !has || medium(image) != "Two" {
		t.Errorf("the disk does not have Two in drive 2")
	}

	// an empty place gives a blank cartridge, which FORMAT names
	key(t, m, "Keypad7")
	key(t, m, "Down")
	key(t, m, "3")
	m.RunFrames(60)
	checkRow(t, m, drvX, 2, "mdv3_  (blank)   ")
	key(t, m, "Keypad7")
	m.RunFrames(5)
	basicWait(t, m, "FORMAT mdv3_Fresh")
	if has, image := onDisk(t, disk, 3); !has || medium(image) != "Fresh" {
		t.Errorf("the disk does not have Fresh in drive 3")
	}

	// Del takes the cartridge of the drive chosen out
	key(t, m, "Keypad7")
	key(t, m, "Tab")
	key(t, m, "Backspace")
	m.RunFrames(60)
	if v := m.Peek(shHead + 16 + 2); v != 0 {
		t.Errorf("drive 3 has place %v", v)
	}
	checkRow(t, m, shfX, 2, "  3  Fresh     ")
	if has, _ := onDisk(t, disk, 3); has {
		t.Errorf("drive 3 still has a cartridge on the disk")
	}
	noException(t, m)
}

// medium is the name of the medium of a QLay image
func medium(image []byte) string {
	for s := 0; s < 255; s++ {
		slot := image[s*mdSlot:]
		if slot[10] == 0xff && slot[11] == 0xff {
			name := string(slot[mdHeader+2 : mdHeader+12])
			for len(name) > 0 && name[len(name)-1] == ' ' {
				name = name[:len(name)-1]
			}
			return name
		}
	}
	return ""
}

func TestARunningDriveIsNotChanged(t *testing.T) {
	data := make([]byte, 40000)
	for i := range data {
		data[i] = byte(i % 251)
	}
	disk := emptyShelf(t)
	mqlhd(t, "put", disk, "1", hostCartridge(t, "Big", "big", data))
	m := bootFrom(t, disk)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	m.RunFrames(120)
	key(t, m, "Keypad1")
	m.RunFrames(180)
	typeText(t, m, "a=RESPR(40000): LBYTES mdv1_big,a: POKE 98560,PEEK(a+39999)\n")
	m.RunFrames(25)
	key(t, m, "Keypad7")
	key(t, m, "Backspace") // drive 1, chosen, is running
	m.RunFrames(5)
	checkRow(t, m, drvX, 1, "mdv2_  -         ")
	if w := textWrong(t, m, shfX+300-36*6, qlYtop+6, "mdv1_ is running: wait till it stops"); w > 0 {
		t.Errorf("no message: %v pixels wrong", w)
	}
	if v := m.Peek(shHead + 16); v != 1 {
		t.Errorf("drive 1 has place %v", v)
	}
	key(t, m, "Keypad7")
	for i := 0; i < 30 && m.Peek(pokeArea) == 0xff; i++ {
		m.RunFrames(300)
	}
	if v := m.Peek(pokeArea); v != byte(39999%251) {
		t.Errorf("the file read while the drives were shown ends in %v", v)
	}
	noException(t, m)
}

// F1 to F4 in the overlay restart the QL as at Minerva's start screen, and
// the cartridge put in mdv1_ boots
func TestTheDrivesOverlayRestartsTheQL(t *testing.T) {
	disk := emptyShelf(t)
	mqlhd(t, "put", disk, "1", hostCartridge(t, "One", "boot", []byte("POKE 98560,1\n")))
	mqlhd(t, "add", disk, hostCartridge(t, "Two", "boot", []byte("POKE 98560,2\n")))
	m := startBoot(t, disk)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	if v := m.Peek(pokeArea); v != 1 {
		t.Fatalf("One's boot did not run: %v", v)
	}

	key(t, m, "Keypad7")
	key(t, m, "Tab")
	key(t, m, "Down")
	key(t, m, "1")
	m.RunFrames(60)
	key(t, m, "Keypad1")
	m.RunFrames(1500)
	noException(t, m)
	if v := m.Peek(pokeArea); v != 2 {
		t.Errorf("Two's boot did not run after the restart: %v", v)
	}

	// the overlay has gone, and the keyboard goes to SuperBASIC again
	basicWait(t, m, "POKE 98560,7")
	if v := m.Peek(pokeArea); v != 7 {
		t.Errorf("SuperBASIC did not get the keys after the restart: %v", v)
	}
}

// A move draws only the rows that change, and a scroll only the shelf: a
// whole drawing takes several frames, and keys pressed quickly would be lost
func TestTheShelfScrollsWithEveryKey(t *testing.T) {
	disk := emptyShelf(t)
	m := startBoot(t, disk)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	key(t, m, "Keypad7")
	m.RunFrames(10)
	key(t, m, "Tab")
	for i := 0; i < 15; i++ { // the last place, 16, below the 15 shown
		key(t, m, "Down")
	}
	m.RunFrames(10)
	checkRow(t, m, shfX, 0, "  2  -         ")
	checkRow(t, m, shfX, 13, " 15  -         ")
	checkRow(t, m, drvX, 1, "mdv2_  -         ")
}

// emptyShelf is a copy of the boot disk with nothing on its shelf: the
// blank cartridges the Makefile puts there taken off, so that the places of
// the cartridges a test adds are known
func emptyShelf(t *testing.T) string {
	t.Helper()
	disk := diskCopy(t, bootDisk)
	out, err := exec.Command("python3", "../tools/mqlhd.py", "list", disk).CombinedOutput()
	if err != nil {
		t.Fatalf("mqlhd.py list: %v\n%s", err, out)
	}
	for _, m := range regexp.MustCompile(`(?m)^  #\d+\s+(\S+)`).FindAllStringSubmatch(string(out), -1) {
		mqlhd(t, "remove", disk, m[1])
	}
	return disk
}
