package activities

import (
	"crypto/sha256"
	"encoding/hex"
	"io"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

// The two programs the page downloads, from Dilwyn Jones's games page
const (
	gomukuURL   = "https://www.sinclairql.net/djw/games/Gomuku.zip"
	gomukuSHA   = "a3f9cf6e326edc474b5a1633868532af2fa73632cd58ff80e04ed0642390df82"
	game2048URL = "https://www.sinclairql.net/djw/games/2048.zip"
	game2048SHA = "fee35f1ce2df4c3e1a7b45e9c67570b72deb95897f03ab96c5e379509b7cf64a"
)

/*
download is a file of the Internet, in a directory as its last name: the copy
in the cache, $XDG_CACHE_HOME/macql, when it is the one wanted, else the one
downloaded there, checked against its SHA-256
*/
func download(t *testing.T, url, sha, dir string) string {
	t.Helper()
	cache := os.Getenv("XDG_CACHE_HOME")
	if cache == "" {
		home, _ := os.UserHomeDir()
		cache = filepath.Join(home, ".cache")
	}
	name := filepath.Base(url)
	cached := filepath.Join(cache, "macql", name)
	data, err := os.ReadFile(cached)
	if err != nil || sum(data) != sha {
		resp, err := http.Get(url)
		must(t, err)
		defer resp.Body.Close()
		data, err = io.ReadAll(resp.Body)
		must(t, err)
		if sum(data) != sha {
			t.Fatalf("%v is not the file it was", url)
		}
		must(t, os.MkdirAll(filepath.Dir(cached), 0o755))
		must(t, os.WriteFile(cached, data, 0o644))
	}
	path := filepath.Join(dir, name)
	must(t, os.WriteFile(path, data, 0o644))
	return path
}

func sum(data []byte) string {
	s := sha256.Sum256(data)
	return hex.EncodeToString(s[:])
}

// mqlhd runs tools/mqlhd.py, as the page has the reader run it
func mqlhd(t *testing.T, dir string, args ...string) string {
	t.Helper()
	tool, err := filepath.Abs("../tools/mqlhd.py")
	must(t, err)
	cmd := exec.Command("python3", append([]string{tool}, args...)...)
	cmd.Dir = dir
	out, err := cmd.CombinedOutput()
	if err != nil {
		t.Fatalf("mqlhd.py %v: %v\n%s", args, err, out)
	}
	t.Logf("mqlhd.py %v\n%s", args, out)
	return string(out)
}

/*
cartridgesScreenshots is the basic disk with two programs downloaded put on
it with tools/mqlhd.py: Gomuku in mdv1_, which starts by itself, and 2048
on the shelf, put in mdv2_ with the drives overlay and run from SuperBASIC
*/
func cartridgesScreenshots(t *testing.T) {
	const page = "cartridges"
	album := mac.NewAlbum(filepath.Join(activityImages, page))

	dir := t.TempDir()
	data, err := os.ReadFile(basicDisk)
	if err != nil {
		t.Skipf("no %v: build it first with ./dmake (%v)", basicDisk, err)
	}
	disk := filepath.Join(dir, "macql-basic.hda")
	must(t, os.WriteFile(disk, data, 0o644))
	download(t, gomukuURL, gomukuSHA, dir)
	download(t, game2048URL, game2048SHA, dir)
	mqlhd(t, dir, "list", "macql-basic.hda")
	mqlhd(t, dir, "files", "Gomuku.zip")
	mqlhd(t, dir, "put", "macql-basic.hda", "1", "Gomuku.zip")
	mqlhd(t, dir, "add", "macql-basic.hda", "2048.zip")
	mqlhd(t, dir, "list", "macql-basic.hda")

	// The Plus on that disk, in the map of the text: F1 starts the QL, and
	// Minerva runs mdv1_boot, which starts Gomuku. Recorded.
	m := plusOn(t, disk)
	switchOn(t, m)
	mapColours(t, m, 4)
	booting := mac.Record(operator.New(m), "")
	press(t, m, "Keypad1")
	booting.Run(900, 6)
	must(t, album.SaveRecording(booting, "booting", 300))

	// A move: D4, and the computer's answer
	typeIn(t, m, "d4\n")
	m.RunFrames(600)
	must(t, album.Screenshot(m, "moved"))

	// 2048 put in mdv1_ in Gomuku's place, with the drives overlay
	press(t, m, "Keypad7")
	m.RunFrames(30)
	press(t, m, "Tab")
	for i := 1; i < 10; i++ {
		press(t, m, "Down")
	}
	press(t, m, "1")
	m.RunFrames(30)
	must(t, album.Screenshot(m, "drives"))

	// F1 restarts the QL, to SuperBASIC: 2048 has no boot
	press(t, m, "Keypad1")
	m.RunFrames(1500)
	must(t, album.Screenshot(m, "restarted"))

	// LRUN, and four moves with the arrows. Recorded.
	playing := mac.Record(operator.New(m), "")
	typeIn(t, m, "lrun mdv1_2048_bas\n")
	playing.Run(600, 6)
	for _, key := range []string{"Left", "Up", "Right", "Down"} {
		press(t, m, key)
		playing.Run(120, 6)
	}
	playing.Run(60, 6)
	must(t, album.SaveRecording(playing, "playing", 300))

	// Command-Space, the QL's CTRL-SPACE, breaks it, and WMON puts the
	// windows back as they were at the start; Blank1 in mdv2_,
	// formatted as Games, and 2048 saved on it
	press(t, m, "Command+Space")
	m.RunFrames(60)
	typeIn(t, m, "wmon\n")
	m.RunFrames(60)
	press(t, m, "Keypad7")
	m.RunFrames(30)
	for i := 10; i > 1; i-- {
		press(t, m, "Up")
	}
	press(t, m, "2")
	press(t, m, "Keypad7")
	m.RunFrames(30)
	typeIn(t, m, "format mdv2_Games\n")
	m.RunFrames(600)
	typeIn(t, m, "save mdv2_2048_bas\n")
	m.RunFrames(900)
	must(t, album.Screenshot(m, "saved"))

	// The shelf says what the QL has changed
	press(t, m, "Keypad7")
	m.RunFrames(30)
	must(t, album.Screenshot(m, "changed"))

	// Switched off, and the disk on the computer again
	m.Close()
	mqlhd(t, dir, "list", "macql-basic.hda")
	mqlhd(t, dir, "extract", "macql-basic.hda", "Games")
}
