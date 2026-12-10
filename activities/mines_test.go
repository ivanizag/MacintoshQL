package activities

import (
	"path/filepath"
	"testing"

	"github.com/ivanizag/izmac"
	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

/*
pointer moves the QL's pointer, the mouse's, in steps of one: slowly, so that
the pointer environment does not speed it up, and a step is a dot. It keeps
where the pointer is, in the pixels of a screenshot.
*/
type pointer struct {
	t    *testing.T
	m    *izmac.Mac
	rec  *mac.Recording
	h, v int
}

func (p *pointer) run(frames int) {
	if p.rec != nil {
		p.rec.Run(frames, 6)
	} else {
		p.m.RunFrames(uint64(frames))
	}
}

func (p *pointer) to(h, v int) {
	sign := func(d int) int {
		switch {
		case d > 0:
			return 1
		case d < 0:
			return -1
		}
		return 0
	}
	for p.h != h || p.v != v {
		dh, dv := sign(h-p.h), sign(v-p.v)
		p.m.MoveMouse(dh, dv)
		p.h += dh
		p.v += dv
		if p.rec != nil && (p.h+p.v)%4 == 0 {
			p.rec.Run(2, 2)
		} else {
			p.m.RunFrames(2)
		}
	}
	p.run(20)
}

// home pushes the pointer into the top left corner, where it stops whatever
// the speed: a place known again after a program moved the pointer itself
func (p *pointer) home() {
	for i := 0; i < 40; i++ {
		p.m.MoveMouse(-30, -30)
		p.run(2)
	}
	p.h, p.v = homeH, homeV
	p.run(20)
}

// click is the pointer environment's HIT
func (p *pointer) click() {
	p.m.SetMouseButton(true)
	p.run(10)
	p.m.SetMouseButton(false)
	p.run(60)
}

// optionClick is its DO
func (p *pointer) optionClick() {
	op := operator.New(p.m)
	must(p.t, op.HoldKey("Option"))
	p.run(30)
	p.click()
	must(p.t, op.ReleaseKey("Option"))
	p.run(30)
}

// Where the tip of the pointer is in the top left corner, in the pixels of
// a screenshot
const homeH, homeV = 20, 60

// The cells of Mines' grid, in the pixels of a screenshot
func cell(col, row int) (int, int) {
	return 203 + col*183/10, 150 + row*14
}

/*
minesScreenshots is a game of Minesweeper in the pointer environment, with
the mouse: a cell opened with a click, and a mine marked with an Option-click
*/
func minesScreenshots(t *testing.T) {
	const page = "mines"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := startClassic(t, placeMines, 4, "Keypad1")
	m.RunFrames(1500)
	must(t, album.Screenshot(m, "mines"))

	p := &pointer{t: t, m: m, h: 271, v: 185}
	p.to(cell(6, 1))
	p.click()
	must(t, album.Screenshot(m, "opened"))

	// The 1 under the opened area, in column 7 counted from 1, touches one
	// cell still closed: the one to its left, below, has the mine. An
	// Option-click marks it. The 1 beside it has its mine now, and the cell
	// under that 1 is safe: a click opens it.
	p.rec = mac.Record(operator.New(m), "")
	p.rec.Capture(100)
	p.to(cell(5, 3))
	p.optionClick()
	p.to(cell(4, 3))
	p.click()
	p.run(60)
	must(t, album.SaveRecording(p.rec, "marking", 300))
}
