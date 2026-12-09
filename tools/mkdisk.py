#!/usr/bin/env python3
"""Make the MacintoshQL boot diskette.

    tools/mkdisk.py BOOT.BIN HAL.BIN [ROM.BIN] OUT.DSK

BOOT.BIN is the boot blocks (src/loader), HAL.BIN the hardware layer
(src/hal), ROM.BIN our Minerva. OUT.DSK is a raw 800K image: the 1K of boot
blocks, with the length of what follows them patched in, then the hardware
layer, with its own length patched into its status block, then Minerva, with
where it is and its length in the status block too. The boot blocks read what
follows them to the stage and jump to it. Without ROM.BIN, the hardware layer
runs alone.
"""
import struct, sys

DISK = 819200
PAYLEN = 0x96           # paylen in src/loader/boot.asm
HS_MAGIC, HS_SIZE, HS_QLROM, HS_QLLEN = 4, 8, 16, 20  # status block, src/inc/hal
MAGIC = b'MQLH'


def main():
    if len(sys.argv) not in (4, 5):
        sys.exit(__doc__)
    boot = bytearray(open(sys.argv[1], 'rb').read())
    hal = bytearray(open(sys.argv[2], 'rb').read())
    rom = open(sys.argv[3], 'rb').read() if len(sys.argv) == 5 else b''
    out = sys.argv[-1]
    if len(boot) > 1024:
        sys.exit(f'the boot blocks are {len(boot)} bytes, more than 1K')
    if hal[HS_MAGIC:HS_MAGIC + 4] != MAGIC:
        sys.exit('the hardware layer has no status block')
    hal += bytes(-len(hal) % 4)
    struct.pack_into('>I', hal, HS_SIZE, len(hal))
    if rom:
        struct.pack_into('>II', hal, HS_QLROM, len(hal), len(rom))

    payload = hal + rom
    payload += bytes(-len(payload) % 512)
    boot += bytes(1024 - len(boot))
    struct.pack_into('>I', boot, PAYLEN, len(payload))

    image = bytes(boot) + bytes(payload)
    if len(image) > DISK:
        sys.exit(f'{len(image)} bytes do not fit the diskette')
    open(out, 'wb').write(image + bytes(DISK - len(image)))
    print(f'{out}: hardware layer {len(hal)} bytes, Minerva {len(rom)} bytes')


if __name__ == '__main__':
    main()
