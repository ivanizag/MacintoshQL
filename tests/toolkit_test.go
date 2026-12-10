package tests

import "testing"

// Toolkit II is in the ROM port, at $C000, and Minerva finds it: its
// keywords are there, those the library's programs wanted most
func TestToolkitIIIsThere(t *testing.T) {
	m := bootBasic(t)
	if v := m.PeekLong(0xc000); v != 0x4afb0001 {
		t.Fatalf("the ROM port has %08x, not a ROM", v)
	}
	basicWait(t, m, "FORMAT mdv1_Mac")
	basicWait(t, m, "OPEN_NEW #4,mdv1_note: PRINT #4,\"Plus\": CLOSE #4")
	basicWait(t, m, "OPEN_IN #4,mdv1_note: POKE 98560,FLEN(#4): CLOSE #4")
	basicWait(t, m, "a=ALCHP(1000): POKE 98561,1+(a=0): RECHP a")
	basicWait(t, m, "CURSEN: CURDIS: POKE 98562,42")
	for i, want := range []byte{5, 1, 42} {
		if v := m.Peek(pokeArea + uint32(i)); v != want {
			t.Errorf("line %d poked %d, not %d", i+1, v, want)
		}
	}
}
