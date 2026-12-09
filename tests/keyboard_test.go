package tests

/*
The Mac's keyboard as the QL's: keys typed on izmac's keyboard reach
Minerva through the hardware layer's keyboard driver and its IPC, as
characters in SuperBASIC and as the key matrix KEYROW reads.

What SuperBASIC does is seen through POKEs to the QL's I/O area, which on
the Mac is RAM that nothing else uses at $18100.
*/

import (
	"testing"

	"github.com/ivanizag/izmac"
)

const (
	// where the SuperBASIC of the tests leaves its results
	pokeArea = 0x18100
)

// key presses and releases a key of izmac's keyboard, by its name in
// izmac.KeyCodes, holding it for a few frames
func key(t *testing.T, m *izmac.Mac, name string) {
	t.Helper()
	keyDown(t, m, name)
	keyUp(t, m, name)
}

func keyDown(t *testing.T, m *izmac.Mac, name string) {
	t.Helper()
	m.PutKey(keyCode(t, name), true)
	m.RunFrames(3)
}

func keyUp(t *testing.T, m *izmac.Mac, name string) {
	t.Helper()
	m.PutKey(keyCode(t, name), false)
	m.RunFrames(3)
}

func keyCode(t *testing.T, name string) uint8 {
	t.Helper()
	code, ok := izmac.KeyCodes()[name]
	if !ok {
		t.Fatalf("no key %q", name)
	}
	return code
}

// keyNames are the keys that type each character, on the US keyboard
var keyNames = map[rune][]string{
	' ': {"Space"}, '\n': {"Return"}, ',': {"Comma"}, '.': {"Period"},
	'(': {"Shift", "9"}, ')': {"Shift", "0"}, '"': {"Shift", "Quote"},
	'=': {"Equal"}, '+': {"Shift", "Equal"}, '-': {"Minus"}, ':': {"Shift", "Semicolon"},
	'_': {"Shift", "Minus"}, '$': {"Shift", "4"}, '*': {"Shift", "8"},
	'#': {"Shift", "3"}, ';': {"Semicolon"}, '!': {"Shift", "1"},
}

// typeText types text on the keyboard, a key at a time
func typeText(t *testing.T, m *izmac.Mac, text string) {
	t.Helper()
	for _, r := range text {
		names, ok := keyNames[r]
		switch {
		case ok:
		case r >= 'a' && r <= 'z':
			names = []string{string(r - 'a' + 'A')}
		case r >= 'A' && r <= 'Z':
			names = []string{"Shift", string(r)}
		case r >= '0' && r <= '9':
			names = []string{string(r)}
		default:
			t.Fatalf("no key types %q", r)
		}
		if len(names) == 2 {
			keyDown(t, m, names[0])
			key(t, m, names[1])
			keyUp(t, m, names[0])
		} else {
			key(t, m, names[0])
		}
	}
}

// bootBasic starts the QL and presses F1, keypad 1 on the Mac, for
// SuperBASIC with the monitor's screen
func bootBasic(t *testing.T) *izmac.Mac {
	t.Helper()
	m := bootQL(t)
	key(t, m, "Keypad1")
	m.RunFrames(180)
	noException(t, m)
	return m
}

func TestTheKeyboardIsAnswering(t *testing.T) {
	m := bootQL(t)
	keys := m.PeekLong(halBase + hsKeys)
	key(t, m, "A")
	if n := m.PeekLong(halBase+hsKeys) - keys; n != 2 {
		t.Errorf("%v key transitions for a key pressed and released", n)
	}
}

func TestSuperBASICRunsWhatIsTyped(t *testing.T) {
	m := bootBasic(t)
	typeText(t, m, "POKE 98560,CODE(\"q\")+1\n")
	m.RunFrames(30)
	noException(t, m)
	if v := m.Peek(pokeArea); v != 'q'+1 {
		t.Fatalf("SuperBASIC poked %v", v)
	}
}

func TestShiftTypesCapitals(t *testing.T) {
	m := bootBasic(t)
	typeText(t, m, "POKE 98560,CODE(\"Q\")\n")
	m.RunFrames(30)
	if v := m.Peek(pokeArea); v != 'Q' {
		t.Fatalf("SuperBASIC poked %v", v)
	}
}

func TestKeyrowSeesTheKeysHeld(t *testing.T) {
	m := bootBasic(t)
	// row 1 has ENTER, the arrows, ESC and space; row 7 SHIFT, CTRL and ALT
	typeText(t, m, "REPeat l: POKE 98561,KEYROW(1): POKE 98562,KEYROW(7)\n")
	m.RunFrames(30)
	held := []struct {
		key      string
		row, bit uint32
	}{
		{"Space", 1, 6}, {"Left", 1, 1}, {"Up", 1, 2}, {"Right", 1, 4}, {"Down", 1, 7},
		{"Clear", 1, 3}, {"Shift", 7, 0}, {"Command", 7, 1}, {"Option", 7, 2},
	}
	for _, h := range held {
		addr := uint32(pokeArea + 1)
		if h.row == 7 {
			addr++
		}
		keyDown(t, m, h.key)
		m.RunFrames(10)
		if v := m.Peek(addr); v != 1<<h.bit {
			t.Errorf("%v held: KEYROW(%v) is %08b", h.key, h.row, v)
		}
		keyUp(t, m, h.key)
		m.RunFrames(10)
		if v := m.Peek(addr); v != 0 {
			t.Errorf("%v released: KEYROW(%v) is %08b", h.key, h.row, v)
		}
	}
	noException(t, m)
}
