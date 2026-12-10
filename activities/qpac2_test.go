package activities

import (
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

/*
qpac2Screenshots is QPAC2's desktop, worked with the mouse: its buttons, the
Files menu, and a program of QPAC1 started from it and used. The
places are in the pixels of a screenshot. The pointer environment moves the
pointer into each window it opens, so the pointer goes home, to the top left
corner, before it goes somewhere new.
*/
func qpac2Screenshots(t *testing.T) {
	const page = "qpac2"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := startClassic(t, placeQPAC2, 3, "Keypad1")
	m.RunFrames(2400)
	p := &pointer{t: t, m: m}
	p.home()
	p.to(200, 160)
	must(t, album.Screenshot(m, "desktop"))

	// Files, with an Option-click: DO
	p.to(40, 65)
	p.optionClick()
	p.run(200)
	must(t, album.Screenshot(m, "files"))

	// The calculator, started from Files: an Option-click on it, Execute in
	// the Command menu, Yes, and OK
	p.rec = mac.Record(operator.New(m), "")
	p.rec.Capture(60)
	p.home()
	p.to(75, 116)
	p.optionClick()
	p.run(200)
	p.home()
	p.to(128, 108)
	p.click()
	p.run(200)
	p.home()
	p.to(370, 120)
	p.click()
	p.run(200)
	p.home()
	p.to(461, 100)
	p.click()
	p.run(300)
	must(t, album.SaveRecording(p.rec, "starting", 300))

	// 6 × 7 on its keys
	p.rec = mac.Record(operator.New(m), "")
	p.rec.Capture(60)
	p.home()
	for _, key := range [][2]int{{283, 153}, {305, 141}, {238, 141}, {305, 177}} {
		p.to(key[0], key[1])
		p.click()
	}
	p.run(60)
	must(t, album.SaveRecording(p.rec, "sum", 300))
	must(t, album.Screenshot(m, "calculator"))
}
