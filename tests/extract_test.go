package tests

/*
The QL's work taken back to the host: what the QL writes to a cartridge
marks it as changed on the shelf, which tools/mqlhd.py lists and the drives
overlay shows, and mqlhd.py extract writes its files out as a directory that
is a cartridge again.
*/

import (
	"bytes"
	"encoding/binary"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
	"testing"
)

// mqlhdOut runs tools/mqlhd.py and gives what it said
func mqlhdOut(t *testing.T, args ...string) string {
	t.Helper()
	out, err := exec.Command("python3", append([]string{"../tools/mqlhd.py"}, args...)...).CombinedOutput()
	if err != nil {
		t.Fatalf("mqlhd.py %v: %v\n%s", args, err, out)
	}
	return string(out)
}

func TestTheQLsWorkComesBack(t *testing.T) {
	disk := emptyShelf(t)
	mqlhd(t, "put", disk, "1", hostCartridge(t, "Kept", "a", []byte("Apple\n")))
	mqlhd(t, "put", disk, "2", "blank:Work")
	m := startBoot(t, disk)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	basic(t, m, "10 PRINT \"hello\"")
	basicWait(t, m, "SAVE mdv2_boot")
	basicWait(t, m, "OPEN_NEW #4,mdv2_note_txt: PRINT #4,\"Plus\": CLOSE #4")
	basicWait(t, m, "SBYTES mdv2_code,131072,300")
	basicWait(t, m, "SEXEC mdv2_job,131072,300,4096")

	// the overlay says which the QL wrote to
	key(t, m, "Keypad7")
	m.RunFrames(5)
	checkRow(t, m, shfX, 0, "  1  Kept        in mdv1_         ")
	checkRow(t, m, shfX, 1, "  2  Work        in mdv2_  changed")
	key(t, m, "Keypad7")
	m.RunFrames(5)
	m.Close()

	// and so does the list
	list := mqlhdOut(t, "list", disk)
	if !strings.Contains(list, "#2   Work  in mdv2_  changed\n") ||
		!strings.Contains(list, "#1   Kept  in mdv1_\n") {
		t.Errorf("the list is\n%s", list)
	}

	// the files, a program with its header
	dir := filepath.Join(t.TempDir(), "Work")
	mqlhd(t, "extract", disk, "Work", dir)
	read := func(name string) []byte {
		data, err := os.ReadFile(filepath.Join(dir, name))
		if err != nil {
			t.Fatal(err)
		}
		return data
	}
	if b := read("boot"); !bytes.Contains(b, []byte("PRINT \"hello\"")) {
		t.Errorf("boot is %q", b)
	}
	if b := read("note_txt"); string(b) != "Plus\n" {
		t.Errorf("note_txt is %q", b)
	}
	if b := read("code"); len(b) != 300 {
		t.Errorf("code is %v bytes", len(b))
	}
	job := read("job")
	if len(job) != 330 || string(job[:18]) != "]!QDOS File Header" || job[21] != 1 ||
		binary.BigEndian.Uint32(job[22:]) != 4096 || !bytes.Equal(job[30:], read("code")) {
		t.Errorf("job is %v bytes, header %q", len(job), job[:30])
	}

	// the directory is the same cartridge again, not marked
	mqlhd(t, "add", disk, dir)
	files := func(place string) string {
		lines := strings.Split(mqlhdOut(t, "files", disk, place), "\n")[1:]
		sort.Strings(lines) // a directory has its files in order of name
		return strings.Join(lines, "\n")
	}
	if a, b := files("#2"), files("#3"); a != b {
		t.Errorf("the files of Work are\n%s\nand of its copy\n%s", a, b)
	}
	if list := mqlhdOut(t, "list", disk); !strings.Contains(list, "#3   Work\n") {
		t.Errorf("the copy is not on the shelf as it was put there:\n%s", list)
	}

	// a cartridge the QL changed is not removed by mistake
	if out, err := exec.Command("python3", "../tools/mqlhd.py", "remove", disk, "#2").CombinedOutput(); err == nil {
		t.Errorf("Work was removed: %s", out)
	}
	mqlhd(t, "remove", disk, "#2", "--force")
}

func TestACartridgeTheShelfHasNoRoomForIsUnsaved(t *testing.T) {
	disk := emptyShelf(t)
	for i := 0; i < 16; i++ {
		mqlhd(t, "add", disk, "blank:B"+string(rune('a'+i)))
	}
	m := startBoot(t, disk)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	basicWait(t, m, "FORMAT mdv3_Lost")
	key(t, m, "Keypad7")
	m.RunFrames(5)
	checkRow(t, m, drvX, 2, "mdv3_  Lost       unsaved")
	checkRow(t, m, drvX, 3, "mdv4_  -                 ")
}
