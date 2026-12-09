#!/usr/bin/env python3
"""Make the hardware layer's keyboard tables from keyboards/*.txt.

    tools/mkkeys.py keyboards/us.txt ... > src/hal/layouts.asm

Each layout file (tools/kchr.py) says what each key of the Plus keyboard
types, as Unicode. Here that becomes the QL's character set and QMAC source:

    lay_tab     a word, how many layouts; then a word a layout, the offset of
                its table from lay_tab, in the order of the files
    a layout    the name the diagram shows, 12 bytes, length first; six layers of 64 bytes, a
                character by key code: plain, Shift, Caps Lock, Caps Lock and
                Shift, Option, Option and Shift; 0 for none, 1 to 5 for the
                dead keys ´ ` ^ ¨ ~. Then what each dead key types alone, 5
                bytes and a pad; what the diagram shows for it, the same;
                then (dead key, letter, result) triples, ended by a 0.

and, for the keycaps diagram (src/hal/kcaps.asm), where each key of the Plus
keyboard is (kc_keys), ended by -1, and the names on the keys that are not
characters (kc_lbls). The sizes of these are in src/inc/hal too, lay.* and
kc.*: change them there along with this. What the QL can't show is left out: a dead key whose accent the
QL has no character for types nothing alone, and a letter it can't make with
an accent comes out without one.
"""
import sys

# The QL's character set above ASCII, from Minerva's font (tb/f1.asm); $60
# is the pound and $7f the copyright
QL_HIGH = ('äãåéöõøüçñæœáàâë'
           'èêïíìîóòôúùûß¢¥`'
           'ÄÃÅÉÖÕØÜÇÑÆŒαδθλ'
           'µπφ¡¿\0§¤«»º÷←→↑↓')
QL = {chr(c): c for c in range(0x20, 0x7f) if c not in (0x60,)}
QL.update({'£': 0x60, '©': 0x7f})
QL.update({ch: 0x80 + i for i, ch in enumerate(QL_HIGH) if ch != '\0'})
QL['`'] = 0x9f

TITLES = {'us': 'U.S.', 'uk': 'British', 'es': 'Español', 'de': 'Deutsch',
          'fr': 'Français'}
DEAD = '´`^¨~'                  # the dead keys, 1 to 5
LAYERS = 6
KEYS = 64

# The Plus keyboard, as Key Caps draws it (its KCAP 11), in units of a key:
# rows of (key code, width), None for a gap. The Return key is two pieces,
# both code $24. The keypad's + * / = send the arrows with Shift: the
# hardware layer gives them the codes $7a to $7d.
U = 26                          # pixels a unit
ROWS = [
    [(0x32, 1), (0x12, 1), (0x13, 1), (0x14, 1), (0x15, 1), (0x17, 1), (0x16, 1), (0x1a, 1),
     (0x1c, 1), (0x19, 1), (0x1d, 1), (0x1b, 1), (0x18, 1), (0x33, 1.5), (None, .5),
     (0x47, 1), (0x7d, 1), (0x7c, 1), (0x7b, 1)],
    [(0x30, 1.5), (0x0c, 1), (0x0d, 1), (0x0e, 1), (0x0f, 1), (0x11, 1), (0x10, 1), (0x20, 1),
     (0x22, 1), (0x1f, 1), (0x23, 1), (0x21, 1), (0x1e, 1), (0x24, 1), (None, .5),
     (0x59, 1), (0x5b, 1), (0x5c, 1), (0x4e, 1)],
    [(0x39, 1.75), (0x00, 1), (0x01, 1), (0x02, 1), (0x03, 1), (0x05, 1), (0x04, 1), (0x26, 1),
     (0x28, 1), (0x25, 1), (0x29, 1), (0x27, 1), (0x24, 1.75), (None, .5),
     (0x56, 1), (0x57, 1), (0x58, 1), (0x7a, 1)],
    [(0x38, 2.25), (0x06, 1), (0x07, 1), (0x08, 1), (0x09, 1), (0x0b, 1), (0x2d, 1), (0x2e, 1),
     (0x2b, 1), (0x2f, 1), (0x2c, 1), (0x38, 1.25), (0x4d, 1), (None, .5),
     (0x53, 1), (0x54, 1), (0x55, 1), (0x4c, 1, 2)],
    [(0x3a, 1.5), (0x37, 2), (0x31, 7), (0x2a, 1), (0x46, 1), (0x42, 1), (0x48, 1), (None, .5),
     (0x52, 2), (0x41, 1)],
]

# What the keys that do not type a layout's characters show: a name, or a
# character of the QL's
LABELS = {
    0x33: 'DEL', 0x30: 'TAB', 0x24: 'ENTER', 0x39: 'CAPS', 0x38: 'SHIFT',
    0x3a: 'ALT', 0x37: 'CTRL', 0x31: 'SPACE', 0x4c: 'ENTER',
    0x47: 'ESC', 0x53: 'F1', 0x54: 'F2', 0x55: 'F3', 0x56: 'F4', 0x57: 'F5',
    0x52: 'KEYS', 0x58: 'B/W', 0x59: 'MDV',
}
# the keypad's Enter is a key wide: its name doesn't fit
NARROW = {0x4c: 'ENT'}
# what the diagram shows for a dead key whose accent the QL has no character for
SHOWN = {'´': "'", '¨': '"'}
CHARS = {
    0x46: '←', 0x42: '→', 0x4d: '↑', 0x48: '↓',
    0x7a: '+', 0x7b: '*', 0x7c: '/', 0x7d: '=', 0x4e: '-', 0x41: '.',
    0x5b: '8', 0x5c: '9',
}


def ql(ch):
    return QL.get(ch, 0)


def load(path):
    name, keys, dead = None, {}, {}
    for line in open(path, encoding='utf-8'):
        f = line.split()
        if not f or f[0].startswith('#'):
            continue
        if f[0] == 'name':
            name = f[1]
        elif f[0] == 'key':
            keys[int(f[1], 16)] = f[2:2 + LAYERS]
        elif f[0] == 'dead':
            dead[f[1]] = (f[2], [(p[0], p[1]) for p in f[3:]])
    return name, keys, dead


def char(c):
    """a layout's character as a byte of ours"""
    if c == '--':
        return 0
    if len(c) == 2 and c[1] == '*':
        return DEAD.index(c[0]) + 1 if c[0] in DEAD else 0
    return ql(c)


def layout(path):
    name, keys, dead = load(path)
    tab = bytearray(LAYERS * KEYS)
    for code, chars in keys.items():
        for layer, c in enumerate(chars):
            tab[layer * KEYS + code] = char(c)
    alone = bytearray(6)
    shown = bytearray(6)
    triples = bytearray()
    for i, accent in enumerate(DEAD):
        shown[i] = ql(accent) or ql(SHOWN.get(accent, ''))
        if accent not in dead:
            continue
        alone[i] = ql(dead[accent][0])
        for letter, result in dead[accent][1]:
            if ql(letter) and ql(result):
                triples += bytes([i + 1, ql(letter), ql(result)])
    label = bytes(ql(c) for c in TITLES.get(name, name.upper()))[:11]
    return bytes([len(label)]) + label.ljust(11, b'\0') + bytes(tab) + bytes(alone) + bytes(shown) + bytes(triples) + b'\0'


def dc(data, indent='        '):
    out = []
    for i in range(0, len(data), 16):
        out.append(indent + 'dc.b    ' + ','.join(f'${b:02x}' for b in data[i:i + 16]))
    return '\n'.join(out)


def main():
    files = sys.argv[1:]
    print('* Keyboard layouts and the keycaps diagram: made by tools/mkkeys.py from')
    print('* keyboards/*.txt. Do not change it here.')
    print()
    print('        xdef    lay_tab,kc_keys,kc_lbls')
    print()
    print('        section hal')
    print()
    print('lay_tab')
    print(f'        dc.w    {len(files)}')
    for i in range(len(files)):
        print(f'        dc.w    lay_{i}-lay_tab')
    for i, path in enumerate(files):
        data = layout(path)
        print(f'* {path}')
        print(f'lay_{i}')
        print(dc(data))
        print('        ds.w    0')
    # the diagram: x, y, width, height in pixels, code, and what the key
    # shows: 0 the layout's character, $01 to $7f a label, $80 then a
    # character of ours in the next byte
    print('* the keys of the Plus keyboard: x, y, width, height, code, label')
    print('kc_keys')
    labels = sorted(set(LABELS.values()) | set(NARROW.values()))
    first = set()
    for r, row in enumerate(ROWS):
        x = 0.0
        for k in row:
            code, w = k[0], k[1]
            h = k[2] if len(k) > 2 else 1
            if code is not None:
                if code == 0x24 and code not in first:
                    show, ch = 0xff, 0          # the top of Return
                elif code in NARROW:
                    show, ch = labels.index(NARROW[code]) + 1, 0
                elif code in LABELS:
                    show, ch = labels.index(LABELS[code]) + 1, 0
                elif code in CHARS:
                    show, ch = 0x80, ql(CHARS[code])
                else:
                    show, ch = 0, 0
                first.add(code)
                y0, hh = r * U, int(h * U)
                print(f'        dc.w    {int(x * U)},{y0},{int(w * U)},{hh}')
                print(f'        dc.b    ${code:02x},${show:02x},${ch:02x},0')
            x += w
    print('        dc.w    -1')
    print('* the names on the keys, length first')
    print('kc_lbls')
    for lb in labels:
        print(f"        dc.b    {len(lb)},'{lb}'")
    print('        ds.w    0')
    print()
    print('        end')


if __name__ == '__main__':
    main()
