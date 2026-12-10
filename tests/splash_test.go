package tests

/*
The splash screen, drawn by the hardware layer as it starts, while it loads:
what MacintoshQL is, in the QL's characters. Without a Minerva on the disk
it stays.
*/

import (
	"os"
	"regexp"
	"strconv"
	"testing"
)

// splashLines are those of src/hal/splash.asm: the Mac line at the top,
// the scale and the text, centred
var splashLines = []struct {
	y, scale int
	text     string
}{
	{qlYtop + 50, 4, "Macintosh QL"},
	{qlYtop + 92, 2, ""}, // the version: splashVersion
	{qlYtop + 120, 2, "Run QL software on a Macintosh Plus,"},
	{qlYtop + 142, 2, "based on the Minerva ROM"},
	{qlYtop + 200, 2, "https://github.com/ivanizag/MacintoshQL"},
}

// qlFont is the hardware layer's copy of the QL's characters $20 to $7f
func qlFont(t *testing.T) [][]byte {
	src, err := os.ReadFile("../src/hal/font.asm")
	if err != nil {
		t.Fatal(err)
	}
	var font [][]byte
	for _, m := range regexp.MustCompile(`dc\.b\s+(\S+)  \$`).FindAllStringSubmatch(string(src), -1) {
		var rows []byte
		for _, h := range regexp.MustCompile(`\$([0-9a-f]{2})`).FindAllStringSubmatch(m[1], -1) {
			v, _ := strconv.ParseUint(h[1], 16, 8)
			rows = append(rows, byte(v))
		}
		font = append(font, rows)
	}
	if len(font) != 0x60 {
		t.Fatalf("%v characters in the font", len(font))
	}
	return font
}

// splashVersion is the version the Makefile wrote for the splash screen
func splashVersion(t *testing.T) string {
	src, err := os.ReadFile("../src/inc/version")
	if err != nil {
		t.Fatal(err)
	}
	m := regexp.MustCompile(`dc\.b\s+'([^']*)'`).FindSubmatch(src)
	if m == nil {
		t.Fatalf("no version in src/inc/version: %q", src)
	}
	return string(m[1])
}

func TestTheSplashScreenSaysWhatThisIs(t *testing.T) {
	m := bootHal(t)
	defer func() {
		if t.Failed() {
			saveScreen(t, m)
		}
	}()
	font := qlFont(t)
	want := make([]bool, 512*scrRows)
	for _, l := range splashLines {
		if l.text == "" {
			l.text = splashVersion(t)
		}
		x0 := (512 - len(l.text)*6*l.scale) / 2
		for i, c := range l.text {
			for row, bits := range font[c-0x20] {
				for col := 0; col < 5; col++ {
					if bits&(0x40>>col) == 0 {
						continue
					}
					for dy := 0; dy < l.scale; dy++ {
						for dx := 0; dx < l.scale; dx++ {
							x := x0 + (i*6+col)*l.scale + dx
							want[(l.y+row*l.scale+dy)*512+x] = true
						}
					}
				}
			}
		}
	}
	wrong := 0
	for y := qlYtop; y < qlYtop+qlRows; y++ {
		for x := 0; x < 512; x++ {
			b := m.Peek(scrMain + uint32(y*scrLine+x/8))
			if black := (b>>(7-x%8))&1 == 1; black != want[y*512+x] {
				if wrong < 5 {
					t.Errorf("pixel %v of line %v: black is %v", x, y, black)
				}
				wrong++
			}
		}
	}
	if wrong > 0 {
		t.Errorf("%v pixels wrong", wrong)
	}
}
