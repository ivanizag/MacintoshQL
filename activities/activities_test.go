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
	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
	"github.com/ivanizag/izmac/storage"
)

func TestActivityScreenshots(t *testing.T) {
	if os.Getenv("MQL_ACTIVITY_SCREENSHOTS") == "" {
		t.Skip("this makes the pictures of doc/activities")
	}
	t.Run("first-steps", firstStepsScreenshots)
	t.Run("colour-maps", colourMapsScreenshots)
	t.Run("classics", classicsScreenshots)
	t.Run("quill", quillScreenshots)
	t.Run("archive", archiveScreenshots)
	t.Run("abacus", abacusScreenshots)
	t.Run("easel", easelScreenshots)
	t.Run("chess", chessScreenshots)
	t.Run("games", gamesScreenshots)
	t.Run("mines", minesScreenshots)
	t.Run("qpac2", qpac2Screenshots)
	t.Run("cartridges", cartridgesScreenshots)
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
	return plusOn(t, copyOf)
}

// plusOn is the same with the disk itself: what the QL writes goes into it
func plusOn(t *testing.T, disk string) *izmac.Mac {
	t.Helper()
	config := izmac.NewConfiguration()
	config.RomFile = macPlusRom(t)
	config.RamSizeKb = 4096
	config.DiskFiles = []string{disk}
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

// The places of the cartridges on the shelf of the classics disk
const (
	placeAssault   = 2
	placeCavern    = 3
	placeMetropol  = 4
	placeQbert     = 5
	placeQLGames   = 6
	placeSpeed     = 7
	placeChess     = 8
	placeQuill     = 9
	placeArchive   = 10
	placeAbacus    = 11
	placeEasel     = 12
	placeFullhouse = 13
	placeMcrunch   = 14
	placeMines     = 15
	placeRockfall  = 16
	placeTrek1     = 17
	placeTrek2     = 18
	placeQPAC2     = 19
	placeBlank1    = 20
)

// switchOn runs a Plus from switching on to Minerva's start screen, the
// ROM's memory test and the splash on the way
func switchOn(t *testing.T, m *izmac.Mac) {
	t.Helper()
	m.RunFrames(32 * 60)
}

/*
toDrive puts a cartridge of the shelf in a drive, as the drives overlay does
it: the keypad's 7 shows it, Tab goes to the shelf the first time, Up and
Down go to the cartridge, its drive's number puts it there, and the keypad's
7 takes the overlay away. from is the place the shelf's cursor is at, the
first one the first time, and fromShelf whether the cursor is already on
the shelf: the overlay remembers both.
*/
func toDrive(t *testing.T, m *izmac.Mac, place, from int, fromShelf bool, drive string) {
	t.Helper()
	press(t, m, "Keypad7")
	m.RunFrames(30)
	if !fromShelf {
		press(t, m, "Tab")
	}
	for ; from < place; from++ {
		press(t, m, "Down")
	}
	for ; from > place; from-- {
		press(t, m, "Up")
	}
	press(t, m, drive)
	press(t, m, "Keypad7")
	m.RunFrames(30)
}

/*
startClassic is what each page of the classics has the reader do: switch
on, choose the colour map, put the program's cartridge in mdv1_ and start
the QL with the key it wants, F1 unless it says otherwise
*/
func startClassic(t *testing.T, place int, presses int, key string) *izmac.Mac {
	t.Helper()
	m := plusWith(t, classicsDisk)
	switchOn(t, m)
	mapColours(t, m, presses)
	toDrive(t, m, place, 1, false, "1")
	press(t, m, key)
	return m
}

/*
withBlank puts a program's cartridge in mdv1_ and the first blank cartridge
in mdv2_, for it to save to, in one visit to the drives, and takes a
picture of them when given an album
*/
func withBlank(t *testing.T, m *izmac.Mac, place int, album *mac.Album) {
	t.Helper()
	press(t, m, "Keypad7")
	m.RunFrames(30)
	press(t, m, "Tab")
	for i := 1; i < place; i++ {
		press(t, m, "Down")
	}
	press(t, m, "1")
	for i := place; i < placeBlank1; i++ {
		press(t, m, "Down")
	}
	press(t, m, "2")
	m.RunFrames(30)
	if album != nil {
		must(t, album.Screenshot(m, "drives"))
	}
	press(t, m, "Keypad7")
	m.RunFrames(30)
}
