package activities

import (
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
)

/*
archiveScreenshots is a file of three people made in Archive on a blank
cartridge: created with its fields, the records inserted, and gone through
with first, next and find
*/
func archiveScreenshots(t *testing.T) {
	const page = "archive"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := plusWith(t, classicsDisk)
	switchOn(t, m)
	mapColours(t, m, 4)
	withBlank(t, m, placeArchive, nil)
	press(t, m, "Keypad1")
	m.RunFrames(1200)
	must(t, album.Screenshot(m, "archive"))

	// The file, and its fields: text ones end in $
	typeIn(t, m, "create \"mdv2_people\"\nname$\ntown$\nborn\n")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "create"))
	press(t, m, "Return")
	m.RunFrames(300)

	// Three records, Tab from field to field and F5 to keep each
	typeIn(t, m, "insert\n")
	m.RunFrames(300)
	for i, person := range [][3]string{
		{"Clive Sinclair", "Richmond", "1940"},
		{"Ada Lovelace", "London", "1815"},
		{"Alan Turing", "London", "1912"},
	} {
		typeIn(t, m, person[0])
		press(t, m, "Tab")
		typeIn(t, m, person[1])
		press(t, m, "Tab")
		typeIn(t, m, person[2])
		m.RunFrames(30)
		if i == 0 {
			must(t, album.Screenshot(m, "insert"))
		}
		press(t, m, "Keypad5")
		m.RunFrames(120)
	}
	press(t, m, "Keypad4")
	m.RunFrames(120)

	typeIn(t, m, "first\n")
	m.RunFrames(120)
	must(t, album.Screenshot(m, "first"))
	typeIn(t, m, "find \"Turing\"\n")
	m.RunFrames(120)
	must(t, album.Screenshot(m, "find"))
	typeIn(t, m, "close\n")
	m.RunFrames(300)
}
