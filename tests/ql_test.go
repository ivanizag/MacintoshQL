package tests

/*
Minerva on the Mac, started from the boot diskette: it runs on the 50Hz frame
interrupt, gets the RAM the hardware layer leaves it and the Mac's clock,
polls the emulated IPC, and reaches its start screen, which the hardware
layer shows on the Mac's.
*/

import (
	"image/png"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/ivanizag/izmac"
)

const (
	// what Minerva uses of the hardware layer's, src/inc/hal
	halClock = halBase + 0xf8
	qlTop    = 0x228000
	qlYtop   = 43

	// the QL
	qlScreen0 = 0x20000
	qlScreen1 = 0x28000
	qlLine    = 128
	qlRows    = 256
	mcStat    = 0x18063

	// Minerva's system variables, its inc/sv
	sysvars = 0x28000
	svIdent = 0x00
	svRamt  = 0x20
	svIdOK  = 0xd254

	// the processor's clock
	cyclesPerSecond = 7833600

	// seconds from 1904, the Mac's epoch, to 1961, the QL's
	qlEpoch = 1798848000
)

// bootQL starts the diskette with Minerva and runs until its start screen
// has been on the Mac's for a while: the QL's lines are compared and
// converted a band at a time, in eight vertical blankings
func bootQL(t *testing.T) *izmac.Mac {
	t.Helper()
	m := bootFrom(t, diskCopy(t, bootDisk))
	if m.PeekLong(halBase+hsQllen) == 0 {
		t.Fatal("the diskette has no Minerva")
	}
	m.RunFrames(120)
	noException(t, m)
	return m
}

func TestMinervaStarts(t *testing.T) {
	m := bootQL(t)
	if id := m.PeekWord(sysvars + svIdent); id != svIdOK {
		t.Fatalf("no system variables: their identification is %04x\n%v", id, m.DumpRegisters())
	}
	if top := m.PeekLong(sysvars + svRamt); top != qlTop {
		t.Errorf("Minerva has its RAM up to %06x, wanted %06x", top, qlTop)
	}
	// it waits for F1 or F2, running in its own ROM (Toolkit II in the slot
	// after it, if the disk has it) with the hardware layer's interrupts in
	// between: a whole frame of it, as one moment may be in an interrupt
	romEnd := m.PeekLong(halBase + hsQllen)
	inROM, elsewhere := 0, uint32(0)
	m.SetStepHook(func(pc uint32) bool {
		switch {
		case pc < 0xc000:
			inROM++
		case pc < romEnd:
		case pc < halBase || pc >= halBase+0x20000:
			elsewhere = pc
		}
		return false
	})
	m.RunFrames(1)
	m.SetStepHook(nil)
	if inROM == 0 {
		t.Errorf("the processor was never in Minerva's ROM in a frame")
	}
	if elsewhere != 0 {
		t.Errorf("the processor was at %06x, outside the ROM and the hardware layer", elsewhere)
	}
}

func TestMinervaPollsTheIPCEveryFrame(t *testing.T) {
	m := bootQL(t)
	ticks0, ipc0 := m.PeekLong(halBase+hsTick), m.PeekLong(halBase+hsIpcn)
	m.RunFrames(300)
	noException(t, m)
	ticks := m.PeekLong(halBase+hsTick) - ticks0
	commands := m.PeekLong(halBase+hsIpcn) - ipc0
	if ticks < 245 || ticks > 255 {
		t.Errorf("%v ticks in five seconds", ticks)
	}
	// a status command each frame, at least
	if commands < ticks-2 {
		t.Errorf("%v IPC commands in %v frames", commands, ticks)
	}
}

func TestTheQLClockIsTheMacs(t *testing.T) {
	m := bootQL(t)
	start := time.Date(1984, 1, 12, 10, 0, 0, 0, time.UTC)
	mac := start.Unix() - time.Date(1904, 1, 1, 0, 0, 0, 0, time.UTC).Unix()
	clock := int64(m.PeekLong(halClock))
	elapsed := int64(m.GetCycles() / cyclesPerSecond) // since power on
	if want := mac - qlEpoch + elapsed; clock < want-2 || clock > want+2 {
		t.Errorf("the QL's clock is %v, wanted %v (frames %v cycles %v)", clock, want, m.GetFrames(), m.GetCycles())
	}
	m.RunFrames(600)
	if s := int64(m.PeekLong(halClock)) - clock; s < 9 || s > 11 {
		t.Errorf("the QL's clock went on %v seconds in ten", s)
	}
}

// lit says whether a Mac pixel shows light for a grey level, 0 to 4, of
// the 2x2 dither in src/hal/screen.asm
func lit(level int, x, y int) bool {
	even := y%2 == 0
	left := x%2 == 0
	switch level {
	case 0:
		return false
	case 1:
		return even && left
	case 2:
		return even == left
	case 3:
		return even || !left
	}
	return true
}

// qlLevel is the grey level of the QL pixel under Mac pixel x, from the
// QL's screen
func qlLevel(m *izmac.Mac, screen uint32, mode8 bool, x, row int) int {
	word := m.PeekWord(screen + uint32(row*qlLine+x/8*2))
	high, low := int(word>>8), int(word&0xff)
	bit := func(b, n int) int { return (b >> n) & 1 }
	if !mode8 {
		n := 7 - x%8
		g, r := bit(high, n), bit(low, n)
		return [4]int{0, 1, 2, 4}[g*2+r]
	}
	n := 7 - (x%8)/2*2
	g, r, b := bit(high, n), bit(low, n), bit(low, n-1)
	return 2*g + r + b
}

// mapLit is lit for map n, 1 to 4, of keypad 6: no dither, grey level 1
// lit when bit 0 of n-1 is set, level 2 when bit 1 is, 3 and 4 always
func mapLit(n int) func(level, x, y int) bool {
	return func(level, x, y int) bool {
		switch level {
		case 0:
			return false
		case 1:
			return (n-1)&1 != 0
		case 2:
			return (n-1)&2 != 0
		}
		return true
	}
}

// checkScreen says whether the QL's lines from 0 to rows are on the Mac's
// screen as shown says
func checkScreen(t *testing.T, m *izmac.Mac, rows int, shown func(level, x, y int) bool) {
	t.Helper()
	mc := m.Peek(mcStat)
	screen := uint32(qlScreen0)
	if mc&0x80 != 0 {
		screen = qlScreen1
	}
	mode8 := mc&0x08 != 0
	wrong := 0
	for row := 0; row < rows; row++ {
		y := qlYtop + row
		for x := 0; x < 512; x++ {
			b := m.Peek(scrMain + uint32(y*scrLine+x/8))
			black := (b>>(7-x%8))&1 == 1
			if want := !shown(qlLevel(m, screen, mode8, x, row), x, y); black != want {
				if wrong < 5 {
					t.Errorf("QL line %v, pixel %v: black is %v", row, x, black)
				}
				wrong++
			}
		}
	}
	if wrong > 0 {
		t.Errorf("%v pixels wrong", wrong)
	}
}

func TestTheQLScreenIsOnTheMacs(t *testing.T) {
	m := bootQL(t)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	checkScreen(t, m, qlRows, lit)
	mc := m.Peek(mcStat)
	screen := uint32(qlScreen0)
	if mc&0x80 != 0 {
		screen = qlScreen1
	}
	// and there is something on the screen to see
	lines := 0
	for row := 0; row < qlRows; row++ {
		for x := uint32(0); x < qlLine; x += 4 {
			if m.PeekLong(screen+uint32(row*qlLine)+x) != 0 {
				lines++
				break
			}
		}
	}
	if lines < 40 {
		t.Errorf("only %v QL lines have anything on them", lines)
	}
}

// saveScreen keeps the Mac's screen where a failed test can be looked at
func saveScreen(t *testing.T, m *izmac.Mac) {
	path := filepath.Join(os.TempDir(), t.Name()+".png")
	f, err := os.Create(path)
	if err != nil {
		return
	}
	defer f.Close()
	png.Encode(f, m.Screenshot())
	t.Logf("the screen is in %v", path)
}

// Keypad 6 goes through the ways to make the colours black and white: the
// dithered greys, then the two greys each black or white, and round again.
// The top of the QL's screen, where SuperBASIC writes nothing, has every
// pattern of pixels, in mode 4 and in mode 8.
func TestKeypad6MapsTheColours(t *testing.T) {
	m := bootBasic(t)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	const rows = 128
	pattern := make([]byte, rows*qlLine)
	for i := range pattern {
		pattern[i] = byte(i*7 + i/256*13) // all 65536 words over the lines
	}
	for _, mc := range []byte{0x00, 0x08} {
		m.LoadAt(mcStat, []byte{mc})
		m.LoadAt(qlScreen0, pattern)
		for n := 0; n <= 5; n++ {
			if n > 0 {
				ticks := m.PeekLong(halBase + hsTick)
				key(t, m, "Keypad6")
				m.RunFrames(100)
				t.Logf("mode %v, map %v: %v ticks in 100 frames", 4+mc/2, n%5, m.PeekLong(halBase+hsTick)-ticks)
			} else {
				m.RunFrames(20)
			}
			if n%5 == 0 {
				checkScreen(t, m, rows, lit)
			} else {
				checkScreen(t, m, rows, mapLit(n))
			}
			if t.Failed() {
				t.Fatalf("mode %v, map %v", 4+mc/2, n%5)
			}
		}
	}
}
