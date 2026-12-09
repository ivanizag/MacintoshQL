package tests

/*
The keyboard layouts: what each key types is what its keycap says on the
Plus keyboard of each country, Option and dead keys included, and the
keypad has the keys the QL has and the Plus hasn't.

SuperBASIC reads the keys with INKEY$ and pokes their codes. The program is
typed on the United States layout; the layout is then changed underneath it,
in the hardware layer's status block, as mqlhd.py sets it on the disk.
*/

import (
	"bytes"
	"image/png"
	"os"
	"path/filepath"
	"testing"

	"github.com/ivanizag/izmac"
)

// the layouts, as hs_kbd numbers them (LAYOUTS in tools/mqlhd.py)
var layouts = map[string]uint8{"us": 0, "uk": 1, "es": 2, "de": 3, "fr": 4}

// a key, with the modifiers held around it, and the codes INKEY$ gives
type stroke struct {
	keys []string
	want []byte
}

func k(want []byte, keys ...string) stroke { return stroke{keys, want} }

// press holds the modifiers, all the keys but the last, around the last
func press(t *testing.T, m *izmac.Mac, keys []string) {
	t.Helper()
	for _, mod := range keys[:len(keys)-1] {
		keyDown(t, m, mod)
	}
	key(t, m, keys[len(keys)-1])
	for i := len(keys) - 2; i >= 0; i-- {
		keyUp(t, m, keys[i])
	}
}

// typed boots SuperBASIC with a program that pokes the codes of the keys
// read, changes the layout, types the strokes and returns what was poked
func typed(t *testing.T, layout string, strokes []stroke) ([]byte, []byte) {
	t.Helper()
	m := bootBasic(t)
	var want []byte
	for _, s := range strokes {
		want = append(want, s.want...)
	}
	typeText(t, m, "FOR i=0 TO 31: POKE 98560+i,CODE(INKEY$(-1))\n")
	m.RunFrames(30)
	m.LoadAt(halBase+hsKbd, []byte{0, 0, 0, layouts[layout]})
	for _, s := range strokes {
		press(t, m, s.keys)
		m.RunFrames(5)
	}
	m.RunFrames(30)
	noException(t, m)
	got := make([]byte, len(want))
	for i := range got {
		got[i] = m.Peek(pokeArea + uint32(i))
	}
	return got, want
}

func checkLayout(t *testing.T, layout string, strokes []stroke) {
	t.Helper()
	got, want := typed(t, layout, strokes)
	if !bytes.Equal(got, want) {
		t.Errorf("%v typed % x, not % x", layout, got, want)
	}
}

func TestTheUSLayout(t *testing.T) {
	checkLayout(t, "us", []stroke{
		k([]byte{'#'}, "Shift", "3"),
		k([]byte{0x82}, "Option", "A"),      // å, with Option
		k([]byte{0x60}, "Option", "3"),      // £
		k([]byte{0xff, 'w'}, "Option", "W"), // ∑, which the QL hasn't got: ALT w
		k([]byte{1}, "Command", "A"),        // CTRL a
		k([]byte{0x9f}, "Backquote"),        // the QL's backquote, not its £
	})
}

func TestTheBritishLayout(t *testing.T) {
	checkLayout(t, "uk", []stroke{
		k([]byte{0x60}, "Shift", "3"),
		k([]byte{'#'}, "Option", "3"),
	})
}

func TestTheSpanishLayout(t *testing.T) {
	checkLayout(t, "es", []stroke{
		k([]byte{0x89}, "Semicolon"),          // ñ
		k([]byte{0xa9}, "Shift", "Semicolon"), // Ñ
		k([]byte{'@'}, "Option", "G"),
		k([]byte{'|'}, "Option", "7"),
		k([]byte{0xb3}, "Shift", "1"),               // ¡
		k(nil, "LeftBracket"), k([]byte{0x83}, "E"), // ´ then e: é
		k(nil, "LeftBracket"), k([]byte{0xa3}, "Shift", "E"),
		k(nil, "LeftBracket"), k([]byte{'k'}, "K"), // no accent on k
		k(nil, "LeftBracket"), k(nil, "Space"), // ´ alone, which the QL hasn't got
		k([]byte{'z'}, "Z"),
	})
}

func TestTheGermanLayout(t *testing.T) {
	checkLayout(t, "de", []stroke{
		k([]byte{'z'}, "Y"),
		k([]byte{0x9c}, "Minus"),       // ß
		k([]byte{0x87}, "LeftBracket"), // ü
		k([]byte{0xb6}, "Shift", "3"),  // §
		k([]byte{'@'}, "Option", "Shift", "1"),
	})
}

func TestTheFrenchLayout(t *testing.T) {
	checkLayout(t, "fr", []stroke{
		k([]byte{'a'}, "Q"),
		k([]byte{'&'}, "1"),
		k([]byte{'1'}, "Shift", "1"),
		k(nil, "LeftBracket"), k([]byte{0x91}, "E"), // ^ then e: ê
		k(nil, "Shift", "LeftBracket"), k([]byte{0x87}, "U"), // ¨ then u: ü
	})
}

func TestTheKeypadHasTheQLsKeys(t *testing.T) {
	checkLayout(t, "us", []stroke{
		k([]byte{'+'}, "KeypadPlus"), // the arrows, with Shift put around them
		k([]byte{'='}, "KeypadEquals"),
		k([]byte{'7'}, "Keypad7"),
		k([]byte{0xd0}, "Up"),
		k([]byte{0xd4}, "Shift", "Up"), // a real Shift is held longer
		k([]byte{0x1b}, "Clear"),       // ESC
		k([]byte{0xe8}, "Keypad1"),     // F1
		k([]byte{0xf8}, "Keypad5"),     // F5
		k(nil, "Keypad6"),              // the colours, not a key for the QL
		k([]byte{'7'}, "Keypad7"),
	})
}

func TestTheKeycapsDiagramTakesTheKeys(t *testing.T) {
	checkLayout(t, "us", []stroke{
		k(nil, "Keypad0"), k(nil, "A"), k(nil, "Keypad0"),
		k([]byte{'b'}, "B"),
	})
}

func TestMqlhdChoosesTheLayout(t *testing.T) {
	disk := diskCopy(t, bootDisk)
	mqlhd(t, "keyboard", disk, "es")
	m := bootFrom(t, disk)
	m.RunFrames(120)
	if n := m.PeekLong(halBase + hsKbd); n != 2 {
		t.Fatalf("the layout is %v", n)
	}
}

// macScreen is the Mac's screen buffer, lines from top to bottom
func macScreen(m *izmac.Mac, top, lines int) []byte {
	b := make([]byte, lines*64)
	for i := range b {
		b[i] = m.Peek(0x3fa700 + uint32(top*64+i))
	}
	return b
}

// The diagram is drawn over the QL's screen, which comes back after it. It
// is left in the temporary directory, Spanish, plain and with Option held,
// for a look.
func TestTheKeycapsDiagramIsDrawn(t *testing.T) {
	m := bootBasic(t)
	m.LoadAt(halBase+hsKbd, []byte{0, 0, 0, layouts["es"]})
	before := macScreen(m, 43, 256)
	shot := func(name string) {
		path := filepath.Join(os.TempDir(), t.Name()+name+".png")
		f, err := os.Create(path)
		if err != nil {
			t.Fatal(err)
		}
		defer f.Close()
		png.Encode(f, m.Screenshot())
		t.Logf("the diagram is in %v", path)
	}
	key(t, m, "Keypad0")
	m.RunFrames(10)
	shot("")
	black := 0
	for _, b := range macScreen(m, 103, 130) {
		for ; b != 0; b &= b - 1 {
			black++
		}
	}
	if black < 2000 {
		t.Errorf("%v black pixels where the keys are", black)
	}
	keyDown(t, m, "Option")
	m.RunFrames(10)
	shot("Option")
	keyUp(t, m, "Option")
	key(t, m, "Keypad0")
	m.RunFrames(20)
	noException(t, m)
	// all of it but the cursor, which may have flashed meanwhile
	diff := 0
	for i, b := range macScreen(m, 43, 256) {
		if b != before[i] {
			diff++
		}
	}
	if diff > 32 {
		t.Errorf("%v bytes of the QL's screen did not come back", diff)
	}
}
