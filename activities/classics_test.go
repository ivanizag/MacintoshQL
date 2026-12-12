package activities

import (
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

/*
classicsScreenshots is the classics disk: its catalogue, the drives and the
shelf with the keypad's 7, a cartridge put in mdv1_, and its program
started with LRUN
*/
func classicsScreenshots(t *testing.T) {
	const page = "classics"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := plusWith(t, classicsDisk)
	switchOn(t, m)
	mapColours(t, m, 4)

	// F1 runs the catalogue, the cartridge in mdv1_
	press(t, m, "Keypad1")
	m.RunFrames(300)
	must(t, album.Screenshot(m, "catalogue"))

	// The drives and the shelf
	press(t, m, "Keypad7")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "drives"))

	// QL Games put in mdv1_, recorded: Tab to the shelf, down to it, 1
	choosing := mac.Record(operator.New(m), "")
	choosing.Capture(100)
	for _, key := range []string{"Tab", "Down", "Down", "Down", "Down", "Down", "1"} {
		press(t, m, key)
		choosing.Run(18, 6)
	}
	choosing.Run(60, 6)
	must(t, album.SaveRecording(choosing, "choosing", 200))
	press(t, m, "Keypad7")
	m.RunFrames(60)

	// And run with LRUN
	typeIn(t, m, "lrun mdv1_boot\n")
	m.RunFrames(900)
	must(t, album.Screenshot(m, "qlgames"))

	// Mines put in mdv1_, and the QL restarted from the drives with F1,
	// which boots it
	press(t, m, "Keypad7")
	for i := placeQLGames; i < placeMines; i++ {
		press(t, m, "Down")
	}
	press(t, m, "1")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "restart"))
	press(t, m, "Keypad1")
	m.RunFrames(1500)
	must(t, album.Screenshot(m, "restarted"))
}
