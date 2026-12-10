package activities

import (
	"path/filepath"
	"testing"

	mac "github.com/ivanizag/izmac/activities"
	"github.com/ivanizag/izmac/operator"
)

/*
chessScreenshots is a game of Psion Chess begun: the board, the king's pawn
moved with the cursor and the computer's answer, the help, and the board
in 3D in greys
*/
func chessScreenshots(t *testing.T) {
	const page = "chess"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := startClassic(t, placeChess, 4, "Keypad1")
	m.RunFrames(1200)
	must(t, album.Screenshot(m, "board"))

	// E2 to E4, recorded: the cursor taken to the pawn, ENTER, up two
	// squares, ENTER, and the computer thinking and answering
	moving := mac.Record(operator.New(m), "")
	moving.Capture(100)
	for _, key := range []string{"Right", "Right", "Right", "Right", "Return", "Up", "Up", "Return"} {
		press(t, m, key)
		moving.Run(18, 6)
	}
	moving.Run(420, 6)
	must(t, album.SaveRecording(moving, "moving", 300))

	// The help, F1, and any key back
	press(t, m, "Keypad1")
	m.RunFrames(300)
	must(t, album.Screenshot(m, "help"))
	press(t, m, "Return")
	m.RunFrames(300)

	// The board in 3D, F2, in greys: the keypad's 6 once more from the
	// map of the text
	mapColours(t, m, 1)
	press(t, m, "Keypad2")
	m.RunFrames(300)
	must(t, album.Screenshot(m, "3d"))
}
