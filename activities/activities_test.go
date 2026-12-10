package activities

/*
The pictures of the activities in doc/activities, made by taking a machine
through what each page tells its reader to do. It is not a test: it does
nothing unless asked for with MQL_ACTIVITY_SCREENSHOTS, and then writes the
images of each page in doc/activities/images, so that they can be made again
when MacintoshQL or the instructions change.

	MQL_ACTIVITY_SCREENSHOTS=1 go test -count=1 -run TestActivityScreenshots ./activities

The machine is izmac, a Macintosh Plus with 4MB, on the disks ./dmake makes,
which are the disks of a release: build/macql.hda is macql-basic.hda and
build/classics.hda is macql-classics.hda. The pages are written for a
Macintosh Plus, and the pictures are what one shows.
*/

import (
	"crypto/sha256"
	"encoding/hex"
	"io"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/ivanizag/izmac"
	"github.com/ivanizag/izmac/operator"
	"github.com/ivanizag/izmac/storage"
)

func TestActivityScreenshots(t *testing.T) {
	if os.Getenv("MQL_ACTIVITY_SCREENSHOTS") == "" {
		t.Skip("this makes the pictures of doc/activities")
	}
	t.Run("first-steps", firstStepsScreenshots)
	t.Run("colour-maps", colourMapsScreenshots)
}

const (
	// where the pictures go, from the activities directory
	activityImages = "../doc/activities/images"

	// the disks of a release, as ./dmake makes them
	basicDisk    = "../build/macql.hda"
	classicsDisk = "../build/classics.hda"

	romURL = "https://archive.org/download/mac_rom_archive_-_as_of_8-19-2011/" +
		"mac_rom_archive_-_as_of_8-19-2011.zip/4D1F8172%20-%20MacPlus%20v3.ROM"
	romSHA256 = "dd908e2b65772a6b1f0c859c24e9a0d3dcde17b1c6a24f4abd8955846d7895e7"
)

func must(t *testing.T, err error) {
	t.Helper()
	if err != nil {
		t.Fatal(err)
	}
}

/*
macPlusRom is the Plus ROM the tests use: MACPLUS_ROM if set, or the one in
the cache, $XDG_CACHE_HOME/macql/macplus.rom, downloaded there from the
Internet Archive when it is not
*/
func macPlusRom(t *testing.T) string {
	t.Helper()
	if p := os.Getenv("MACPLUS_ROM"); p != "" {
		return p
	}
	cache := os.Getenv("XDG_CACHE_HOME")
	if cache == "" {
		home, _ := os.UserHomeDir()
		cache = filepath.Join(home, ".cache")
	}
	path := filepath.Join(cache, "macql", "macplus.rom")
	if !romIsGood(path) {
		must(t, os.MkdirAll(filepath.Dir(path), 0o755))
		_, err := storage.DownloadRom(path, romURL)
		must(t, err)
		if !romIsGood(path) {
			t.Fatalf("%v is not the Macintosh Plus ROM", path)
		}
	}
	return path
}

func romIsGood(path string) bool {
	data, err := os.ReadFile(path)
	if err != nil {
		return false
	}
	sum := sha256.Sum256(data)
	return hex.EncodeToString(sum[:]) == romSHA256
}

/*
plusWith is a Macintosh Plus with 4MB and a copy of a disk on its SCSI bus,
switched on: what the QL writes stays out of the build. Its clock starts at
the same time every run, so that every run makes the same pictures.
*/
func plusWith(t *testing.T, disk string) *izmac.Mac {
	t.Helper()
	data, err := os.ReadFile(disk)
	if err != nil {
		t.Skipf("no %v: build it first with ./dmake (%v)", disk, err)
	}
	copyOf := filepath.Join(t.TempDir(), filepath.Base(disk))
	must(t, os.WriteFile(copyOf, data, 0o644))

	config := izmac.NewConfiguration()
	config.RomFile = macPlusRom(t)
	config.RamSizeKb = 4096
	config.DiskFiles = []string{copyOf}
	config.PramFile = filepath.Join(t.TempDir(), "pram.bin")
	config.Printer = izmac.PrinterNone
	config.Clipboard = false
	config.Messages = io.Discard
	config.StartTime = time.Date(1986, 5, 12, 10, 0, 0, 0, time.UTC)
	must(t, config.Validate())
	m, err := izmac.NewMac(config)
	must(t, err)
	t.Cleanup(func() { m.Close() })
	return m
}

// press taps keys of the Plus by their names in izmac.KeyCodes, the keypad's
// as "Keypad1"
func press(t *testing.T, m *izmac.Mac, keys ...string) {
	t.Helper()
	must(t, operator.New(m).TypeKeys(keys...))
}

// typeIn types a text on the Plus's keyboard, the US one the disks are set
// for
func typeIn(t *testing.T, m *izmac.Mac, text string) {
	t.Helper()
	must(t, operator.New(m).TypeString(text))
}

/*
mapColours presses the keypad's 6 as many times as needed to go from the
dithered greys the QL starts with to a map of black and white
*/
func mapColours(t *testing.T, m *izmac.Mac, presses int) {
	t.Helper()
	for i := 0; i < presses; i++ {
		press(t, m, "Keypad6")
		m.RunFrames(30)
	}
}
