package activities

import (
	"path/filepath"
	"testing"

	"github.com/ivanizag/izmac"
	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

// A game's page: started as every classic is, then its own steps
type game struct {
	page    string
	place   int
	presses int    // the colour map, presses of the keypad's 6
	key     string // F1 or F4, the key the QL is started with
	steps   func(g *gameRun)
}

// gameRun is what a game's steps use: the Mac, its pictures, and a
// recording of the play
type gameRun struct {
	t     *testing.T
	m     *izmac.Mac
	album *mac.Album
	rec   *mac.Recording
}

func (g *gameRun) wait(frames int)        { g.m.RunFrames(uint64(frames)) }
func (g *gameRun) press(keys ...string)   { press(g.t, g.m, keys...) }
func (g *gameRun) typeIn(text string)     { typeIn(g.t, g.m, text) }
func (g *gameRun) picture(name string)    { must(g.t, g.album.Screenshot(g.m, name)) }
func (g *gameRun) startRecording()        { g.rec = mac.Record(operator.New(g.m), ""); g.rec.Capture(100) }
func (g *gameRun) record(frames int)      { g.rec.Run(frames, 6) }
func (g *gameRun) saveRecording(n string) { must(g.t, g.album.SaveRecording(g.rec, n, 300)) }

// hold keeps keys down for some frames, recording if a recording is on
func (g *gameRun) hold(frames int, keys ...string) {
	op := operator.New(g.m)
	for _, k := range keys {
		must(g.t, op.HoldKey(k))
	}
	if g.rec != nil {
		g.record(frames)
	} else {
		g.wait(frames)
	}
	for _, k := range keys {
		must(g.t, op.ReleaseKey(k))
	}
}

// tap presses keys while recording
func (g *gameRun) tap(keys ...string) {
	for _, k := range keys {
		g.press(k)
		g.record(12)
	}
}

var games = []game{
	{"assault", placeAssault, 0, "Keypad4", func(g *gameRun) {
		g.wait(1500)
		g.picture("title")
		g.press("Space")
		g.wait(300)
		g.startRecording()
		g.hold(60, "Left", "Space")
		g.hold(60, "Up", "Space")
		g.hold(90, "Right", "Space")
		g.hold(60, "Down")
		g.record(60)
		g.saveRecording("playing")
	}},
	{"speed", placeSpeed, 1, "Keypad4", func(g *gameRun) {
		g.wait(1500)
		g.picture("title")
		g.press("Space")
		g.wait(300)
		g.picture("ready")
		g.wait(300)
		g.startRecording()
		g.hold(160, "Up")
		g.hold(40, "Up", "Left")
		g.hold(100, "Up")
		g.saveRecording("racing")
	}},
	{"cavern", placeCavern, 3, "Keypad1", func(g *gameRun) {
		g.wait(900)
		g.picture("title")
		g.press("Space")
		g.wait(300)
		g.picture("features")
		// Down leaves the features for the menu, with its arrow at GAME
		g.press("Down")
		g.wait(120)
		g.picture("menu")
		g.startRecording()
		g.tap("Space")
		g.record(300)
		g.hold(90, "Right")
		g.hold(90, "Left")
		g.saveRecording("playing")
	}},
	{"metropolis", placeMetropol, 1, "Keypad1", func(g *gameRun) {
		g.wait(900)
		g.picture("title")
		g.press("Space")
		g.wait(300)
		g.press("Down", "Space")
		g.wait(300)
		g.picture("instructions")
		g.press("Space")
		g.wait(300)
		g.startRecording()
		g.tap("Down", "Space")
		g.record(300)
		g.hold(60, "Up")
		g.hold(30, "Left")
		g.hold(60, "Up")
		g.hold(30, "Space")
		g.record(60)
		g.saveRecording("flying")
	}},
	{"qbert", placeQbert, 1, "Keypad1", func(g *gameRun) {
		g.wait(300)
		g.typeIn("mdv1\n")
		g.wait(600)
		g.picture("gamespeed")
		g.typeIn("5\n")
		g.wait(300)
		g.startRecording()
		g.record(60)
		for _, k := range []string{"Up", "Right", "Down", "Left", "Down", "Right"} {
			g.hold(20, k)
			g.record(40)
		}
		g.saveRecording("jumping")
	}},
	{"ql-games", placeQLGames, 1, "Keypad1", func(g *gameRun) {
		g.wait(900)
		g.picture("menu")
		g.press("Space")
		g.wait(600)
		g.startRecording()
		g.hold(60, "Right")
		g.hold(40, "Space")
		g.hold(60, "Left")
		g.hold(40, "Up")
		g.record(60)
		g.saveRecording("pirate")
	}},
	{"sector-x", placeSectorX, 3, "Keypad1", func(g *gameRun) {
		g.wait(900)
		g.picture("title")
		g.press("Space")
		g.wait(600)
		g.picture("get-ready")
	}},
	{"full-house", placeFullhouse, 2, "Keypad1", func(g *gameRun) {
		g.wait(900)
		g.picture("title")
		g.hold(120, "Space")
		g.wait(300)
		g.startRecording()
		g.hold(60, "Right")
		g.record(30)
		g.hold(20, "Down")
		g.record(240)
		g.saveRecording("dealing")
	}},
	{"m-cruncher", placeMcrunch, 1, "Keypad1", func(g *gameRun) {
		g.wait(900)
		g.picture("title")
		g.press("Space")
		g.wait(300)
		g.startRecording()
		g.hold(60, "Left")
		g.hold(60, "Up")
		g.hold(60, "Right")
		g.hold(60, "Down")
		g.saveRecording("crunching")
	}},
	{"rockfall", placeRockfall, 2, "Keypad1", func(g *gameRun) {
		g.wait(900)
		g.picture("title")
		g.press("Space")
		g.wait(300)
		g.picture("ready")
		g.press("Space")
		g.wait(300)
		g.startRecording()
		g.hold(60, "Right")
		g.hold(60, "Down")
		g.hold(60, "Left")
		g.hold(60, "Down")
		g.record(60)
		g.saveRecording("digging")
	}},
	{"trek", placeTrek1, 3, "Keypad1", func(g *gameRun) {
		g.wait(600)
		g.picture("title")
		// Trek2 in mdv1_, in place of Trek1, and F2 for the game
		toDrive(g.t, g.m, placeTrek2, placeTrek1, true, "1")
		g.press("Keypad2")
		g.wait(1200)
		g.picture("welcome")
		g.typeIn("s\n")
		g.wait(300)
		g.typeIn("b\n")
		g.wait(900)
		g.picture("mission")
		g.press("Return")
		g.wait(300)
		g.typeIn("srscan\n")
		g.wait(600)
		g.picture("srscan")
		g.typeIn("lrscan\n")
		g.wait(600)
		g.picture("lrscan")
	}},
}

func gamesScreenshots(t *testing.T) {
	for _, gm := range games {
		gm := gm
		t.Run(gm.page, func(t *testing.T) {
			t.Parallel()
			g := &gameRun{t: t, album: mac.NewAlbum(filepath.Join(activityImages, gm.page))}
			g.m = startClassic(t, gm.place, gm.presses, gm.key)
			gm.steps(g)
		})
	}
}
