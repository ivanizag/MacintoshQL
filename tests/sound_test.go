package tests

/*
BEEP on the Mac's sound: the IPC's square wave written into the Mac's sound
buffer, the high byte of each of its 370 words, at each vertical blanking.
*/

import (
	"fmt"
	"testing"

	"github.com/ivanizag/izmac"
)

const (
	sndMain    = 0x3ffd00
	sndLen     = 370
	sndSilence = 0x80
)

// soundBuffer is the samples of the Mac's sound buffer
func soundBuffer(m *izmac.Mac) []uint8 {
	samples := make([]uint8, sndLen)
	for i := range samples {
		samples[i] = m.Peek(sndMain + uint32(2*i))
	}
	return samples
}

// halfPeriods counts the changes of level in the buffer
func halfPeriods(samples []uint8) int {
	n := 0
	for i := 1; i < len(samples); i++ {
		if samples[i] != samples[i-1] {
			n++
		}
	}
	return n
}

func silent(samples []uint8) bool {
	for _, s := range samples {
		if s != sndSilence {
			return false
		}
	}
	return true
}

// basic types a line of SuperBASIC and gives it time to run
func basic(t *testing.T, m *izmac.Mac, line string) {
	t.Helper()
	typeText(t, m, line+"\n")
	m.RunFrames(20)
}

func TestTheMacIsSilentAtFirst(t *testing.T) {
	m := bootBasic(t)
	if !silent(soundBuffer(m)) {
		t.Errorf("the sound buffer is not silent: % x", soundBuffer(m)[:16])
	}
}

func TestBeepPlaysASquareWave(t *testing.T) {
	m := bootBasic(t)
	basic(t, m, "BEEP 0,30")
	basic(t, m, "POKE 98563,BEEPING")
	samples := soundBuffer(m)
	for _, s := range samples {
		if s != 0xc0 && s != 0x40 {
			t.Fatalf("a sample is %02x, not one of the two levels", s)
		}
	}
	// 11447/(10.6+31) Hz is 275Hz, 40.5 samples a half period
	if n := halfPeriods(samples); n < 8 || n > 10 {
		t.Errorf("%v half periods in the buffer, wanted 9", n)
	}
	if v := m.Peek(pokeArea + 3); v == 0 {
		t.Errorf("BEEPING says no beep")
	}
}

func TestAHigherPitchIsALowerNote(t *testing.T) {
	m := bootBasic(t)
	counts := []int{}
	for _, pitch := range []int{2, 20, 60} {
		basic(t, m, fmt.Sprintf("BEEP 0,%v", pitch))
		counts = append(counts, halfPeriods(soundBuffer(m)))
	}
	if !(counts[0] > counts[1] && counts[1] > counts[2]) {
		t.Errorf("half periods for pitches 2, 20 and 60: %v", counts)
	}
}

func TestBeepStops(t *testing.T) {
	m := bootBasic(t)
	basic(t, m, "BEEP 0,30")
	if silent(soundBuffer(m)) {
		t.Fatal("no beep")
	}
	basic(t, m, "BEEP")
	// BEEPING is what the IPC said at the last poll
	basic(t, m, "POKE 98563,BEEPING")
	if !silent(soundBuffer(m)) {
		t.Errorf("still beeping")
	}
	if v := m.Peek(pokeArea + 3); v != 0 {
		t.Errorf("BEEPING says %v", v)
	}
}

func TestABeepLastsItsDuration(t *testing.T) {
	m := bootBasic(t)
	// 10000 units of 72 microseconds, 0.72 seconds
	typeText(t, m, "BEEP 10000,30\n")
	m.RunFrames(20)
	if silent(soundBuffer(m)) {
		t.Fatal("no beep")
	}
	m.RunFrames(60)
	if !silent(soundBuffer(m)) {
		t.Errorf("still beeping after a second and a half")
	}
	basic(t, m, "POKE 98563,BEEPING")
	if v := m.Peek(pokeArea + 3); v != 0 {
		t.Errorf("BEEPING says %v", v)
	}
}
