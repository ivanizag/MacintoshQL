package tests

/*
The hardware layer running alone, started from a disk without Minerva: it takes
the machine over, keeps the 50Hz tick, counts the vertical blankings and the
one second interrupts, and frames the screen. What it does is read from its
status block, src/inc/hal.
*/

import (
	"testing"

	"github.com/ivanizag/izmac"
)

const (
	halBase = 0x3c0000

	// the status block, as src/inc/hal lays it out
	hsMagic = 4
	hsSize  = 8
	hsVers  = 12
	hsQlrom = 16
	hsQllen = 20
	hsTick  = 24
	hsVbl   = 28
	hsSecs  = 32
	hsSpur  = 36
	hsXvec  = 40
	hsXsr   = 42
	hsXpc   = 44
	hsXreg  = 48
	hsIpcn  = 112
	hsLines = 116
	hsKeys  = 120
	hsGaps  = 124
	hsScid  = 128
	hsMdpar = 132
	hsScblk = 136
	hsScerr = 140
	hsKbd   = 144

	halMagic   = 0x4d514c48 // 'MQLH'
	halVersion = 6

	scrMain = 0x3fa700
	scrLine = 64
	scrRows = 342

	// a 50Hz tick is 15667.2 cycles of the VIA's E clock, ten processor
	// cycles each
	cyclesPerTick = 156672
	// the screen is 370 lines of 352 processor cycles, 60.15Hz
	cyclesPerField = 370 * 352
)

// bootHal starts the disk without Minerva and runs until the hardware
// layer is up
func bootHal(t *testing.T) *izmac.Mac {
	t.Helper()
	return bootFrom(t, diskCopy(t, halDisk))
}

// bootFrom starts the Mac on a disk image, the file itself, and runs until
// the hardware layer is up
func bootFrom(t *testing.T, disk string) *izmac.Mac {
	t.Helper()
	m := macOn(t, disk)
	// the ROM tests the 4MB before it reads the boot blocks, about 27
	// seconds of the machine's time
	for frame := 0; frame < 3000; frame++ {
		m.RunFrames(1)
		if m.PeekLong(halBase+hsMagic) == halMagic && m.PeekLong(halBase+hsTick) > 0 {
			return m
		}
	}
	t.Fatalf("the hardware layer did not start: PC %06x\n%v", m.GetPC(), m.DumpRegisters())
	return nil
}

func noException(t *testing.T, m *izmac.Mac) {
	t.Helper()
	if v := m.PeekWord(halBase + hsXvec); v != 0 {
		t.Fatalf("exception %v at %06x, SR %04x", v,
			m.PeekLong(halBase+hsXpc), m.PeekWord(halBase+hsXsr))
	}
}

func TestTheHardwareLayerTakesTheMachineOver(t *testing.T) {
	m := bootHal(t)
	noException(t, m)
	if v := m.PeekLong(halBase + hsVers); v != halVersion {
		t.Errorf("status block version %v, wanted %v", v, halVersion)
	}
	if size := m.PeekLong(halBase + hsSize); size == 0 || size > 0x30000 {
		t.Errorf("the hardware layer says it is %v bytes", size)
	}
	// Running from its own copy, not from the stage
	if pc := m.GetPC(); pc < halBase || pc >= halBase+m.PeekLong(halBase+hsSize) {
		t.Errorf("the processor is at %06x, outside the hardware layer", pc)
	}
}

func TestTheTickIsFiftyHertzToTheCycle(t *testing.T) {
	m := bootHal(t)
	ticks0, cycles0 := m.PeekLong(halBase+hsTick), m.GetCycles()
	m.RunFrames(60 * 20) // twenty seconds
	noException(t, m)
	ticks := int64(m.PeekLong(halBase+hsTick) - ticks0)
	want := int64((m.GetCycles() - cycles0) / cyclesPerTick)
	if ticks < want-1 || ticks > want+1 {
		t.Errorf("%v ticks in %v cycles, wanted %v", ticks, m.GetCycles()-cycles0, want)
	}
	if ticks < 990 || ticks > 1010 {
		t.Errorf("%v ticks in twenty seconds", ticks)
	}
}

func TestTheVerticalBlankingAndTheSecondsAreCounted(t *testing.T) {
	m := bootHal(t)
	vbl0, secs0, cycles0 := m.PeekLong(halBase+hsVbl), m.PeekLong(halBase+hsSecs), m.GetCycles()
	m.RunFrames(600)
	noException(t, m)
	vbls := int64(m.PeekLong(halBase+hsVbl) - vbl0)
	fields := int64((m.GetCycles() - cycles0) / cyclesPerField)
	if vbls < fields-1 || vbls > fields+1 {
		t.Errorf("%v vertical blankings in %v fields", vbls, fields)
	}
	if secs := m.PeekLong(halBase+hsSecs) - secs0; secs < 9 || secs > 11 {
		t.Errorf("%v one second interrupts in ten seconds", secs)
	}
	if spur := m.PeekLong(halBase + hsSpur); spur != 0 {
		t.Errorf("%v interrupts nobody asked for", spur)
	}
}

// The QL's part of the screen white, and the bars above and below it black
func TestTheScreenIsClearedWithBlackBars(t *testing.T) {
	m := bootHal(t)
	for y := uint32(0); y < scrRows; y++ {
		bar := y < qlYtop || y >= qlYtop+qlRows
		for x := uint32(0); x < scrLine; x++ {
			b := m.Peek(scrMain + y*scrLine + x)
			if bar && b != 0xff {
				t.Fatalf("byte %v of line %v, in a bar, is %02x", x, y, b)
			}
			if !bar && (x == 0 || x == scrLine-1) && b != 0 {
				t.Fatalf("byte %v of line %v, at the edge of the QL's part, is %02x", x, y, b)
			}
		}
	}
}
