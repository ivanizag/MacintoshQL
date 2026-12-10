package activities

import (
	"path/filepath"
	"testing"

	"github.com/ivanizag/izmac"
	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

/*
firstStepsScreenshots is the QL as it starts on the Plus: switched on, the
memory test, the splash screen and Minerva's start screen, its colours made
black and white with the keypad's 6, F1 into SuperBASIC, and a program typed,
run, changed and run again
*/
func firstStepsScreenshots(t *testing.T) {
	const page = "first-steps"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := plusWith(t, basicDisk)

	// Switched on, recorded from the first frame to Minerva's start
	// screen: the ROM's memory test, the happy Mac, and the splash
	starting := mac.Record(operator.New(m), "")
	starting.Capture(10)
	starting.Run(32*60, 6)
	must(t, album.SaveRecording(starting, "switching-on", 300))
	must(t, album.Screenshot(m, "start-greys"))

	// The keypad's 6 three times: red black and green white
	mapColours(t, m, 3)
	must(t, album.Screenshot(m, "start"))

	// F1, the monitor
	press(t, m, "Keypad1")
	m.RunFrames(180)
	must(t, album.Screenshot(m, "basic"))

	// The program, typed a line at a time
	typeIn(t, m, "10 input \"What is your name? \";n$\n"+
		"20 print \"Hello, \";n$\n"+
		"30 for r=5 to 45 step 5\n"+
		"40 circle 48,50,r\n"+
		"50 end for r\n")
	m.RunFrames(60)
	must(t, album.Screenshot(m, "program"))

	// Run, recorded: the question, the name typed and the circles
	running := mac.Record(operator.New(m), "")
	running.Capture(100)
	typeAndRecord(t, m, running, "run\n")
	running.Run(60, 6)
	typeAndRecord(t, m, running, "Ada\n")
	running.Run(300, 6)
	must(t, album.SaveRecording(running, "running", 300))

	// A line added before the others, to clear the window, and a line
	// changed, typed again with its number, and run again
	typeIn(t, m, "5 cls\n")
	m.RunFrames(30)
	typeIn(t, m, "30 for r=5 to 45 step 10\n")
	m.RunFrames(60)
	typeIn(t, m, "run\n")
	m.RunFrames(60)
	typeIn(t, m, "Ada\n")
	m.RunFrames(300)
	must(t, album.Screenshot(m, "changed"))
}

// typeAndRecord types a text a key at a time with a picture after each key
func typeAndRecord(t *testing.T, m *izmac.Mac, r *mac.Recording, text string) {
	t.Helper()
	for _, c := range text {
		typeIn(t, m, string(c))
		r.Capture(33)
	}
}
