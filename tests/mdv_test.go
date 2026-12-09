package tests

/*
The microdrives, images in RAM in the QLay format: formatted, written and
read by SuperBASIC through Minerva's own microdrive code, the hardware layer
being the tape. They live on the SCSI disk: what is in a drive's place there
is a cartridge in the drive from the start, and what the QL writes goes to
the disk at once, so another QL started from the same disk finds it.
*/

import (
	"bytes"
	"encoding/binary"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"

	"github.com/ivanizag/izmac"
)

const (
	mdBase   = 0x22a570
	mdLen    = 255 * 686
	mdSlot   = 686
	mdHeader = 12

	// the microdrives' partition on the disk, as tools/mqlhd.py makes it
	mpSlot   = 344
	mpHead   = 9  // the blocks of what is where, before the first cartridge
	mpDrives = 16 // a byte a drive in them: its cartridge's place plus one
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

// mdvPartition is the first block of the microdrives' partition of a disk
func mdvPartition(t *testing.T, disk []byte) int {
	t.Helper()
	count := int(binary.BigEndian.Uint32(disk[512+4:]))
	for i := 1; i <= count; i++ {
		e := disk[i*512:]
		if string(e[48:63]) == "MacintoshQL_MDV" {
			return int(binary.BigEndian.Uint32(e[8:]))
		}
	}
	t.Fatal("no microdrives on the disk")
	return 0
}

// onDisk is what the disk says of a drive, 1 to 8: whether it has a
// cartridge, and its image, from its place on the shelf
func onDisk(t *testing.T, path string, drive int) (bool, []byte) {
	t.Helper()
	disk, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	start := mdvPartition(t, disk) * 512
	if string(disk[start:start+8]) != "MQLMDV02" {
		t.Fatalf("the shelf's magic is %q", disk[start:start+8])
	}
	place := int(disk[start+mpDrives+drive-1]) - 1
	if place < 0 {
		return false, nil
	}
	at := start + (mpHead+place*mpSlot)*512
	return true, disk[at : at+mdLen]
}

// mqlhd runs tools/mqlhd.py on a disk
func mqlhd(t *testing.T, args ...string) {
	t.Helper()
	out, err := exec.Command("python3", append([]string{"../tools/mqlhd.py"}, args...)...).CombinedOutput()
	if err != nil {
		t.Fatalf("mqlhd.py %v: %v\n%s", args, err, out)
	}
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

// startBoot starts the QL on a disk and lets it run mdv1_boot
func startBoot(t *testing.T, disk string) *izmac.Mac {
	t.Helper()
	m := bootFrom(t, disk)
	m.RunFrames(120)
	key(t, m, "Keypad1")
	m.RunFrames(1000) // a revolution of the tape takes 2.5 s
	noException(t, m)
	return m
}

func TestWhatIsWrittenIsOnTheDisk(t *testing.T) {
	disk := diskCopy(t, bootDisk)
	m := bootFrom(t, disk)
	m.RunFrames(120)
	key(t, m, "Keypad1")
	m.RunFrames(180)
	if has, _ := onDisk(t, disk, 1); has {
		t.Fatal("a cartridge on the disk before FORMAT")
	}
	basicWait(t, m, "FORMAT mdv1_Mac")
	basicWait(t, m, "OPEN_NEW #4,mdv1_note: PRINT #4,\"Plus\": CLOSE #4")
	has, image := onDisk(t, disk, 1)
	if !has {
		t.Fatal("FORMAT left no cartridge on the disk")
	}
	if !bytes.Equal(image, mdvImage(m, 1)) {
		t.Error("the image on the disk is not the one in RAM")
	}
	if !strings.Contains(string(image), "Plus") {
		t.Error("the file is not on the disk")
	}
	if e := m.PeekLong(halBase + hsScerr); e != 0 {
		t.Errorf("%v SCSI errors", e)
	}
}

func TestACartridgeIsThereAfterARestart(t *testing.T) {
	// make a cartridge with a boot program in one run
	disk := diskCopy(t, bootDisk)
	m := bootFrom(t, disk)
	m.RunFrames(120)
	key(t, m, "Keypad1")
	m.RunFrames(180)
	basicWait(t, m, "FORMAT mdv1_Boot")
	basic(t, m, "10 POKE 98562,77")
	basicWait(t, m, "SAVE mdv1_boot")
	m.Close()

	// and start another QL from the same disk: it runs mdv1_boot
	m = startBoot(t, disk)
	if v := m.Peek(pokeArea + 2); v != 77 {
		t.Errorf("mdv1_boot did not run: %v", v)
	}
}

func TestACartridgeMadeOnTheHostBoots(t *testing.T) {
	// a directory with a program for QDOS, a job that pokes and ends, and
	// no boot: mqlhd.py makes one that starts it
	dir := filepath.Join(t.TempDir(), "Poker")
	if err := os.Mkdir(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	code := []byte{
		0x13, 0xfc, 0x00, 0x4d, 0x00, 0x01, 0x81, 0x03, // move.b #77,$18103
		0x72, 0xff, // moveq #-1,d1
		0x76, 0x00, // moveq #0,d3
		0x70, 0x05, // moveq #mt.frjob,d0
		0x4e, 0x41, // trap #1
	}
	header := append([]byte("]!QDOS File Header"), 0, 15, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0)
	if err := os.WriteFile(filepath.Join(dir, "poke"), append(header, code...), 0o644); err != nil {
		t.Fatal(err)
	}
	disk := diskCopy(t, bootDisk)
	mqlhd(t, "put", disk, "1", dir)
	mqlhd(t, "put", disk, "2", "blank:Data")

	m := startBoot(t, disk)
	if v := m.Peek(pokeArea + 3); v != 77 {
		t.Errorf("the program on the cartridge did not run: %v", v)
	}
	// and the blank one takes a file
	basicWait(t, m, "OPEN_NEW #4,mdv2_note: PRINT #4,\"Plus\": CLOSE #4")
	basicWait(t, m, "OPEN_IN #4,mdv2_note: INPUT #4,a$: CLOSE #4: POKE 98564,CODE(a$)")
	if v := m.Peek(pokeArea + 4); v != 'P' {
		t.Errorf("read back %v from the blank cartridge", v)
	}
}

func TestABigFileIsLoaded(t *testing.T) {
	// a file of 80 sectors, made on the host, read whole into memory
	dir := filepath.Join(t.TempDir(), "Big")
	if err := os.Mkdir(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	data := make([]byte, 40000)
	for i := range data {
		data[i] = byte(i % 251)
	}
	if err := os.WriteFile(filepath.Join(dir, "big"), data, 0o644); err != nil {
		t.Fatal(err)
	}
	disk := diskCopy(t, bootDisk)
	mqlhd(t, "put", disk, "1", dir)
	m := bootFrom(t, disk)
	m.RunFrames(120)
	key(t, m, "Keypad1")
	m.RunFrames(180)
	typeText(t, m, "a=RESPR(40000): LBYTES mdv1_big,a: POKE 98560,PEEK(a+39999): POKE 98561,PEEK(a+20000)\n")
	for i := 0; i < 30 && m.Peek(pokeArea) == 0xff; i++ {
		m.RunFrames(300)
		t.Logf("%d s: gaps %d", 5*(i+1), m.PeekLong(halBase+hsGaps))
	}
	noException(t, m)
	saveScreen(t, m)
	if v := m.Peek(pokeArea); v != byte(39999%251) {
		t.Errorf("the last byte read is %v", v)
	}
	if v := m.Peek(pokeArea + 1); v != byte(20000%251) {
		t.Errorf("a byte in the middle is %v", v)
	}
}

func TestTheDrivesWorkWithTwoScreens(t *testing.T) {
	// F4: TV mode and two screens, Minerva's system variables at $30000,
	// where the hardware layer has to find them too
	m := bootFrom(t, diskCopy(t, bootDisk))
	m.RunFrames(120)
	key(t, m, "Keypad4")
	m.RunFrames(300)
	noException(t, m)
	if v := m.PeekWord(0x30000); v != 0xd254 {
		t.Fatalf("no system variables at $30000: %04x", v)
	}
	basicWait(t, m, "FORMAT mdv1_Mac")
	basicWait(t, m, "OPEN_NEW #4,mdv1_note: PRINT #4,\"Plus\": CLOSE #4")
	basicWait(t, m, "OPEN_IN #4,mdv1_note: INPUT #4,a$: CLOSE #4: POKE 98560,CODE(a$)")
	if v := m.Peek(pokeArea); v != 'P' {
		t.Errorf("read back %v from the file", v)
	}
}
