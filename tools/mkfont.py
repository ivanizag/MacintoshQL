#!/usr/bin/env python3
"""Make the hardware layer's font from Minerva's primary one.

    tools/mkfont.py third_party/minerva/tb/f0.asm > src/hal/font.asm

The splash screen (src/hal/splash.asm) is drawn before Minerva runs, so it
carries its own copy of the QL's characters $20 to $7f: hal_font, laid out as
a font of Minerva's, the first character and how many less one, then 9 bytes
a character, a row a byte, the 5 pixels of a row in bits 6 to 2.

Minerva's tb/f0.asm gives its rows with names made of . and O for the bits,
after two bytes: the first character, $1f, and how many there are less one.
"""
import re
import sys

FIRST, LAST = 0x20, 0x7f
ROWS = 9


def glyphs(path):
    names, rows, started = {}, [], False
    for line in open(path, encoding='latin-1'):
        m = re.match(r'([.O]{5})\s+equ\s+%([01]+)', line)
        if m:
            names[m.group(1)] = int(m.group(2), 2)
            continue
        if line.startswith('tb_f0x'):
            break
        if line.startswith('tb_f0'):
            started = True
            continue
        m = re.match(r'\s+dc\.b\s+(\S+)', line)
        if started and m:
            rows.append(m.group(1))
    first = int(rows[0].lstrip('$').split(',')[0], 16)
    data = [names[r] for r in rows[1:]]
    assert first == 0x1f, first
    return {first + i: data[i * ROWS:(i + 1) * ROWS] for i in range(len(data) // ROWS)}


def main():
    g = glyphs(sys.argv[1])
    print('* The QL\'s characters $20 to $7f, from Minerva\'s primary font')
    print('* (tb/f0.asm): made by tools/mkfont.py, don\'t change it here.')
    print()
    print('        xdef    hal_font')
    print()
    print('        section hal')
    print()
    print('hal_font')
    print(f'        dc.b    ${FIRST:02x},${LAST - FIRST:02x}')
    for c in range(FIRST, LAST + 1):
        print('        dc.b    ' + ','.join(f'${b:02x}' for b in g[c]) + f'  ${c:02x}')
    print('        ds.w    0')
    print()
    print('        end')


if __name__ == '__main__':
    main()
