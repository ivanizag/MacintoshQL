package tests

import (
	"image"
	"os"
	"os/exec"
	"path/filepath"
	"testing"
)

const (
	qimiButtons = 0x1bf9c // QIMI's buttons, 0 while pressed: bit 5 HIT, bit 4 DO
	qimiSteps   = 0x1bfbc // the step it interrupted for
)

// The Mac's mouse is a QIMI to the QL, which the pointer environment's
// ptr_gen drives by itself: the buttons at $1BF9C, and each step an external
// interrupt, with what it was at $1BFBC
func TestTheMouseIsAQIMI(t *testing.T) {
	m := bootBasic(t)
	if v := m.Peek(qimiButtons); v != 0x30 {
		t.Errorf("the buttons are %02x with none pressed, not 30", v)
	}
	m.SetMouseButton(true)
	m.RunFrames(3)
	if v := m.Peek(qimiButtons); v != 0x10 {
		t.Errorf("the buttons are %02x with the button down, not 10 (HIT)", v)
	}
	m.SetMouseButton(false)
	m.PutKey(keyCode(t, "Option"), true)
	m.RunFrames(3)
	m.SetMouseButton(true)
	m.RunFrames(3)
	if v := m.Peek(qimiButtons); v != 0x20 {
		t.Errorf("the buttons are %02x with Option and the button, not 20 (DO)", v)
	}
	m.SetMouseButton(false)
	m.PutKey(keyCode(t, "Option"), false)
	m.RunFrames(3)

	for _, c := range []struct {
		what   string
		dx, dy int
		want   uint8
	}{
		{"right", 5, 0, 0x14}, {"left", -5, 0, 0x04},
		{"down", 0, 5, 0x20}, {"up", 0, -5, 0x21},
	} {
		m.MoveMouse(c.dx, c.dy)
		m.RunFrames(10)
		if v := m.Peek(qimiSteps); v != c.want {
			t.Errorf("a step %s is %02x, not %02x", c.what, v, c.want)
		}
	}
	noException(t, m)
}

// With the pointer environment, the mouse moves the pointer and clicks: in
// Same, which takes the group of balls under the pointer away. The cartridge
// is made by getsoft.py from what it has downloaded, and the test is skipped
// without it
func TestTheMouseMovesThePointer(t *testing.T) {
	dir := t.TempDir()
	cmd := exec.Command("python3", "../tools/getsoft.py", "survey", dir, "Same")
	if out, err := cmd.CombinedOutput(); err != nil {
		t.Skipf("no cartridge for Same (tools/getsoft.py fetch): %v\n%s", err, out)
	}
	cart := filepath.Join(dir, "Same.mdv")
	if _, err := os.Stat(cart); err != nil {
		t.Skip("no cartridge for Same: tools/getsoft.py fetch")
	}
	disk := diskCopy(t, bootDisk)
	mqlhd(t, "put", disk, "1", cart)
	m := bootFrom(t, disk)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	m.RunFrames(120)
	key(t, m, "Keypad1")
	m.RunFrames(1500)

	before := m.Screenshot()
	for i := 0; i < 12; i++ { // slowly, a step a poll, to the right
		m.MoveMouse(1, 0)
		m.RunFrames(2)
	}
	m.RunFrames(30)
	moved := m.Screenshot()
	changed := changedArea(before, moved)
	if changed.Empty() || changed.Dx() > 40 || changed.Dy() > 40 {
		t.Errorf("moving the mouse changed %v, not just the pointer", changed)
	}

	m.SetMouseButton(true)
	m.RunFrames(10)
	m.SetMouseButton(false)
	m.RunFrames(200)
	if c := changedArea(moved, m.Screenshot()); c.Dx() < 20 || c.Dy() < 20 {
		t.Errorf("a click changed only %v: no balls taken away", c)
	}
	noException(t, m)
}

// The smallest rectangle around the pixels that differ
func changedArea(a, b image.Image) image.Rectangle {
	r := image.Rectangle{}
	bounds := a.Bounds()
	for y := bounds.Min.Y; y < bounds.Max.Y; y++ {
		for x := bounds.Min.X; x < bounds.Max.X; x++ {
			ar, ag, ab, _ := a.At(x, y).RGBA()
			br, bg, bb, _ := b.At(x, y).RGBA()
			if ar != br || ag != bg || ab != bb {
				r = r.Union(image.Rect(x, y, x+1, y+1))
			}
		}
	}
	return r
}

/*
The SCC on a Plus wants 2.2 microseconds between accesses, and nothing makes
the processor wait for them: the HAL leaves the time itself, setting the chip
up for the mouse and taking its interrupts. izmac counts the accesses that
come too soon, which a real machine may get wrong.
*/
func TestTheSCCIsGivenItsTime(t *testing.T) {
	m := bootBasic(t)
	for i := 0; i < 20; i++ {
		m.MoveMouse(2, 1)
		m.RunFrames(2)
	}
	m.SetMouseButton(true)
	m.RunFrames(5)
	m.SetMouseButton(false)
	m.RunFrames(5)

	if got := m.SCCRecoveryViolations(); got != 0 {
		t.Errorf("the SCC was reached too soon %v times", got)
	}
}
