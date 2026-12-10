package activities

import (
	"fmt"
	"path/filepath"
	"slices"
	"testing"

	"github.com/ivanizag/izmac"
	mac "github.com/ivanizag/izmac/activities"
)

/*
colourMapsScreenshots is the five ways the keypad's 6 turns the QL's colours
into the Plus's black and white: a bar of each colour painted by a program in
SuperBASIC, the four of mode 4 and then the eight of mode 8, and a picture of
them in each map
*/
func colourMapsScreenshots(t *testing.T) {
	const page = "colour-maps"
	album := mac.NewAlbum(filepath.Join(activityImages, page))
	m := plusWith(t, basicDisk)
	m.RunFrames(32 * 60)
	press(t, m, "Keypad1")
	m.RunFrames(180)

	// The bars of mode 4, its colours 0, 2, 4 and 7, with their numbers
	typeIn(t, m, "10 mode 4\n"+
		"20 window 512,256,0,0: paper 0: cls\n"+
		"30 for c=0,2,4,7\n"+
		"40 block 48,180,c*64+8,20,c\n"+
		"50 cursor c*64+28,210: ink 7: print c\n"+
		"60 end for c\n"+
		"70 pause\n")
	typeIn(t, m, "run\n")
	m.RunFrames(300)
	mapsOf(t, m, album, "mode4", 0, 1, 2, 3, 4)
	press(t, m, "Space")
	m.RunFrames(120)

	// The eight of mode 8
	typeIn(t, m, "10 mode 8\n30 for c=0 to 7\n")
	typeIn(t, m, "run\n")
	m.RunFrames(300)
	mapsOf(t, m, album, "mode8", 0, 3)
}

// mapsOf goes through the five maps, the keypad's 6 pressed between them,
// back to the one it started in, and takes a picture in those asked for,
// by the presses to them
func mapsOf(t *testing.T, m *izmac.Mac, album *mac.Album, name string, pictures ...int) {
	t.Helper()
	for i := 0; i < 5; i++ {
		if slices.Contains(pictures, i) {
			must(t, album.Screenshot(m, fmt.Sprintf("%s-%d", name, i)))
		}
		mapColours(t, m, 1)
	}
}
