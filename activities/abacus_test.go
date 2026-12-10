package activities

import (
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
)

/*
abacusScreenshots is a small budget in Abacus: labels, numbers, a total that
adds them up, a number changed and the total after it, and the sheet saved
on a blank cartridge
*/
func abacusScreenshots(t *testing.T) {
	const page = "abacus"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := plusWith(t, classicsDisk)
	switchOn(t, m)
	mapColours(t, m, 4)
	withBlank(t, m, placeAbacus, nil)
	press(t, m, "Keypad1")
	m.RunFrames(1200)
	must(t, album.Screenshot(m, "abacus"))

	// The labels down column A, text starting with "
	for _, label := range []string{"Rent", "Food", "Books", "Total"} {
		typeIn(t, m, "\""+label+"\n")
		press(t, m, "Down")
	}
	// The numbers down column B, and the total
	press(t, m, "Right", "Up", "Up", "Up", "Up")
	for _, n := range []string{"300", "120", "45"} {
		typeIn(t, m, n+"\n")
		press(t, m, "Down")
	}
	typeIn(t, m, "sum(b1:b3)\n")
	press(t, m, "Down")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "budget"))

	// Food changed, and the total with it
	press(t, m, "Up", "Up", "Up")
	typeIn(t, m, "150\n")
	press(t, m, "Down", "Down", "Down")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "changed"))

	// Saved, from the commands
	press(t, m, "Keypad3")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "commands"))
	typeIn(t, m, "s")
	m.RunFrames(60)
	typeIn(t, m, "mdv2_budget\n")
	m.RunFrames(600)

	// The files of mdv2_: Save again, ? and mdv2_ for the device
	press(t, m, "Keypad3")
	typeIn(t, m, "s")
	m.RunFrames(60)
	typeIn(t, m, "?")
	m.RunFrames(120)
	press(t, m, "Right", "Right", "Right", "Command+Right")
	typeIn(t, m, "2\n")
	m.RunFrames(300)
	must(t, album.Screenshot(m, "files"))
	press(t, m, "Clear")
	m.RunFrames(120)
}
