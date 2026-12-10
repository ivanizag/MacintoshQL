package activities

import (
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

/*
easelScreenshots is a chart in Easel: six months of figures typed, the bars
growing as they go in, a line of text, and the bars changed to a line
*/
func easelScreenshots(t *testing.T) {
	const page = "easel"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := plusWith(t, classicsDisk)
	switchOn(t, m)
	mapColours(t, m, 4)
	withBlank(t, m, placeEasel, nil)
	press(t, m, "Keypad1")
	m.RunFrames(1200)
	must(t, album.Screenshot(m, "easel"))

	// The figures, recorded: each typed and entered with Return
	figures := mac.Record(operator.New(m), "")
	figures.Capture(100)
	for _, n := range []string{"12", "15", "20", "18", "25", "30"} {
		typeIn(t, m, n+"\n")
		figures.Run(30, 6)
	}
	figures.Run(60, 6)
	must(t, album.SaveRecording(figures, "figures", 300))

	// A line of text, moved up with the arrows and put down with ENTER
	typeIn(t, m, "\"Rain in Cambridge\n")
	m.RunFrames(60)
	for i := 0; i < 16; i++ {
		press(t, m, "Up")
	}
	for i := 0; i < 8; i++ {
		press(t, m, "Left")
	}
	press(t, m, "Return")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "text"))

	// The bars changed to a line: Change, Line, and the first of the lines
	press(t, m, "Keypad3")
	m.RunFrames(60)
	typeIn(t, m, "c")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "change"))
	typeIn(t, m, "l\n")
	m.RunFrames(120)
	must(t, album.Screenshot(m, "lines"))
	press(t, m, "Return")
	m.RunFrames(200)
	must(t, album.Screenshot(m, "line"))
}
