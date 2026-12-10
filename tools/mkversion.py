#!/usr/bin/env python3
"""Write the version the splash screen shows, as the line of assembler that
src/hal/splash.asm includes:

    tools/mkversion.py VERSION OUT

Only the characters a version has are kept, at most 40, which fit the splash
screen at scale 2. OUT is written only when it changes, so that the hardware
layer is not built again for nothing."""

import re, sys


def main():
    version, out = sys.argv[1:]
    version = re.sub(r'[^A-Za-z0-9._+-]', '', version)[:40] or 'dev'
    line = f"        dc.b    '{version}',0\n"
    try:
        if open(out).read() == line:
            return
    except OSError:
        pass
    open(out, 'w').write(line)
    print(f'{out}: {version}')


if __name__ == '__main__':
    main()
