package tests

/*
Real software: QL programs off the internet, each put in mdv1 of a disk of
its own with mqlhd.py and started as a QL starts them, F1 running mdv1_boot.
The screen is saved as it goes, for a person to look at: this is a survey,
not a check, and it only fails if the machine takes an exception.

It runs only when MQL_SOFTWARE names a file of lines

    NAME | SOURCE [| START [| LINE ...]]

SOURCE being what mqlhd.py takes (a QLay .mdv, a QDOS zip, a directory),
relative to the file; START the key that starts the QL, by its izmac name,
Keypad1 (F1) if none; and the LINEs typed in, 3 seconds apart, starting 3
seconds after it, for programs that do not start from mdv1_boot or ask
something first. The screenshots go to MQL_SHOTS, or the temporary
directory, as NAME-1.png and on, and a line a program to report.txt there.
*/

import (
	"bufio"
	"fmt"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"

	"github.com/ivanizag/izmac"
)

// when the screen is saved: frames from F1, and what is pressed before
var moments = []struct {
	press  []string
	frames uint64
	what   string
}{
	{nil, 15 * 60, "15 s after F1"},
	{nil, 45 * 60, "60 s after F1"},
	{[]string{"Space"}, 10 * 60, "10 s after space"},
	{[]string{"Return"}, 10 * 60, "10 s after ENTER"},
}

func TestSoftware(t *testing.T) {
	list := os.Getenv("MQL_SOFTWARE")
	if list == "" {
		t.Skip("MQL_SOFTWARE names no list of programs")
	}
	out := os.Getenv("MQL_SHOTS")
	if out == "" {
		out = os.TempDir()
	}
	f, err := os.Open(list)
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	var mu sync.Mutex
	report := map[string]string{}
	var names []string
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		fields := strings.Split(sc.Text(), "|")
		for i := range fields {
			fields[i] = strings.TrimSpace(fields[i])
		}
		if len(fields) < 2 || strings.HasPrefix(fields[0], "#") {
			continue
		}
		name, src := fields[0], filepath.Join(filepath.Dir(list), fields[1])
		start, lines := "Keypad1", []string(nil)
		if len(fields) > 2 && fields[2] != "" {
			start = fields[2]
		}
		if len(fields) > 3 {
			lines = fields[3:]
		}
		names = append(names, name)
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			line := runProgram(t, name, src, out, start, lines)
			mu.Lock()
			report[name] = line
			mu.Unlock()
		})
	}
	t.Cleanup(func() {
		var b strings.Builder
		for _, n := range names {
			fmt.Fprintf(&b, "%s\t%s\n", n, report[n])
		}
		os.WriteFile(filepath.Join(out, "report.txt"), []byte(b.String()), 0o644)
	})
}

// runProgram starts the program in mdv1 and saves the screen at each moment
func runProgram(t *testing.T, name, src, out, start string, lines []string) string {
	disk := diskCopy(t, bootDisk)
	mqlhd(t, "put", disk, "1", src)
	m := bootFrom(t, disk)
	m.RunFrames(120)
	key(t, m, start)
	for _, l := range lines {
		m.RunFrames(180)
		typeText(t, m, l+"\n")
	}
	for i, mo := range moments {
		for _, k := range mo.press {
			key(t, m, k)
		}
		m.RunFrames(mo.frames)
		save(t, m, filepath.Join(out, fmt.Sprintf("%s-%d.png", name, i+1)))
		if v := m.PeekWord(halBase + hsXvec); v != 0 {
			pc := m.PeekLong(halBase + hsXpc)
			t.Errorf("exception vector %v at pc %06x, %s", v, pc, mo.what)
			return fmt.Sprintf("exception vector %d at pc $%06x, %s", v, pc, mo.what)
		}
	}
	return fmt.Sprintf("no exception; %d blocks written, %d SCSI errors",
		m.PeekLong(halBase+hsScblk), m.PeekLong(halBase+hsScerr))
}

func save(t *testing.T, m *izmac.Mac, path string) {
	t.Helper()
	f, err := os.Create(path)
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	png.Encode(f, m.Screenshot())
}
