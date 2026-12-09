package tests

/*
The machine the tests run on: izmac, a Macintosh Plus with 4MB and no floppy,
started from the MacintoshQL SCSI disk that ./dmake builds.

The Plus ROM is Apple's and is not part of this project. It is taken from
MACPLUS_ROM if set, or from the cache, $XDG_CACHE_HOME/macql/macplus.rom
(~/.cache/macql by default). When it is in neither, it is downloaded into the
cache from the Macintosh ROM archive at the Internet Archive, the same file
izmac fetches itself, and checked against its SHA-256.
*/

import (
	"crypto/sha256"
	"encoding/hex"
	"io"
	"os"
	"path/filepath"
	"sync"
	"testing"
	"time"

	"github.com/ivanizag/izmac"
	"github.com/ivanizag/izmac/storage"
)

const (
	romURL = "https://archive.org/download/mac_rom_archive_-_as_of_8-19-2011/" +
		"mac_rom_archive_-_as_of_8-19-2011.zip/4D1F8172%20-%20MacPlus%20v3.ROM"
	romSHA256 = "dd908e2b65772a6b1f0c859c24e9a0d3dcde17b1c6a24f4abd8955846d7895e7"

	// bootDisk is the disk ./dmake makes, from the tests directory
	bootDisk = "../build/macql.hda"
	// halDisk has the hardware layer alone
	halDisk = "../build/halonly.hda"
)

var (
	romOnce sync.Once
	romPath string
	romErr  error
)

// macPlusRom returns the path of the Plus ROM, fetching it the first time
func macPlusRom(t *testing.T) string {
	t.Helper()
	romOnce.Do(func() {
		if p := os.Getenv("MACPLUS_ROM"); p != "" {
			romPath = p
			return
		}
		cache := os.Getenv("XDG_CACHE_HOME")
		if cache == "" {
			home, _ := os.UserHomeDir()
			cache = filepath.Join(home, ".cache")
		}
		romPath = filepath.Join(cache, "macql", "macplus.rom")
		if romIsGood(romPath) {
			return
		}
		if romErr = os.MkdirAll(filepath.Dir(romPath), 0o755); romErr != nil {
			return
		}
		if _, romErr = storage.DownloadRom(romPath, romURL); romErr == nil && !romIsGood(romPath) {
			romErr = os.ErrInvalid
		}
	})
	if romErr != nil {
		t.Fatalf("no Macintosh Plus ROM: %v", romErr)
	}
	return romPath
}

func romIsGood(path string) bool {
	data, err := os.ReadFile(path)
	if err != nil {
		return false
	}
	sum := sha256.Sum256(data)
	return hex.EncodeToString(sum[:]) == romSHA256
}

// diskCopy copies a disk image to the test's own directory, so that nothing
// a test does reaches the build
func diskCopy(t *testing.T, disk string) string {
	t.Helper()
	data, err := os.ReadFile(disk)
	if err != nil {
		t.Skipf("no %v: build it first with ./dmake (%v)", disk, err)
	}
	copyOf := filepath.Join(t.TempDir(), filepath.Base(disk))
	if err := os.WriteFile(copyOf, data, 0o644); err != nil {
		t.Fatal(err)
	}
	return copyOf
}

/*
macOn makes a Plus with the disk image itself on its SCSI bus: what the QL
writes goes into the file. The run is repeatable: the clock starts at the
same time every time.
*/
func macOn(t *testing.T, disk string) *izmac.Mac {
	t.Helper()
	config := izmac.NewConfiguration()
	config.RomFile = macPlusRom(t)
	config.RamSizeKb = 4096
	config.DiskFiles = []string{disk}
	config.PramFile = filepath.Join(t.TempDir(), "pram.bin")
	config.Printer = izmac.PrinterNone
	config.Clipboard = false
	config.Messages = io.Discard
	if os.Getenv("MQL_TRACE") != "" {
		config.Messages = os.Stderr
	}
	config.Trace = os.Getenv("MQL_TRACE")
	config.StartTime = time.Date(1984, 1, 12, 10, 0, 0, 0, time.UTC)
	if err := config.Validate(); err != nil {
		t.Fatal(err)
	}
	m, err := izmac.NewMac(config)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { m.Close() })
	return m
}
