package activities

import (
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
)

/*
quillScreenshots is a letter written in Quill, a word underlined, the
commands, the letter saved on a blank cartridge in mdv2_ and listed there,
and the help
*/
func quillScreenshots(t *testing.T) {
	const page = "quill"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := plusWith(t, classicsDisk)
	switchOn(t, m)
	mapColours(t, m, 4)

	withBlank(t, m, placeQuill, album)

	press(t, m, "Keypad1")
	m.RunFrames(900)
	must(t, album.Screenshot(m, "quill"))

	// The letter, with two words underlined: F4, then U, before and after
	typeIn(t, m, "Dear Ada,\nThank you for your letter. The QL arrived today, and ")
	press(t, m, "Keypad4")
	typeIn(t, m, "u")
	typeIn(t, m, "it works")
	press(t, m, "Keypad4")
	typeIn(t, m, "u")
	typeIn(t, m, ".\n")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "letter"))

	// The commands
	press(t, m, "Keypad3")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "commands"))

	// Save, with the name of the file on the blank cartridge, and on
	// with the same document
	typeIn(t, m, "s")
	m.RunFrames(60)
	typeIn(t, m, "mdv2_letter\n")
	m.RunFrames(900)
	must(t, album.Screenshot(m, "same-document"))
	press(t, m, "Return")
	m.RunFrames(300)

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

	// The help
	press(t, m, "Keypad1")
	m.RunFrames(600)
	must(t, album.Screenshot(m, "help"))
}
