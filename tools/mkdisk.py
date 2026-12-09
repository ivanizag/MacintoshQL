#!/usr/bin/env python3
"""Make the MacintoshQL boot diskette.

    tools/mkdisk.py [--mdv N=IMAGE ...] BOOT.BIN HAL.BIN [ROM.BIN] OUT.DSK

BOOT.BIN is the boot blocks (src/loader), HAL.BIN the hardware layer
(src/hal), ROM.BIN our Minerva. OUT.DSK is a raw 800K image: the 1K of boot
blocks, with the length of what follows them patched in, then the hardware
layer, with its own length patched into its status block, then Minerva, with
where it is and its length in the status block too, then the microdrive
images, QLay .mdv files of 255 sectors of 686 bytes, for drives N from 1 to
8, with where each is in the status block. The boot blocks read what follows
them to the stage and jump to it. Without ROM.BIN, the hardware layer runs
alone.
"""
import argparse, struct, sys

DISK = 819200
PAYLEN = 0x96           # paylen in src/loader/boot.asm
# the status block, src/inc/hal
HS_MAGIC, HS_SIZE, HS_QLROM, HS_QLLEN, HS_MDV = 4, 8, 16, 20, 128
MAGIC = b'MQLH'
DRIVES = 8
MDV_LEN = 255 * 686


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--mdv', action='append', default=[], metavar='N=IMAGE')
    ap.add_argument('files', nargs='+')
    args = ap.parse_args()
    if len(args.files) not in (3, 4):
        sys.exit(__doc__)
    boot = bytearray(open(args.files[0], 'rb').read())
    hal = bytearray(open(args.files[1], 'rb').read())
    rom = open(args.files[2], 'rb').read() if len(args.files) == 4 else b''
    out = args.files[-1]
    images = {}
    for m in args.mdv:
        n, _, path = m.partition('=')
        if not n.isdigit() or not 1 <= int(n) <= DRIVES:
            sys.exit(f'--mdv {m}: the drive is 1 to {DRIVES}')
        data = open(path, 'rb').read()
        if len(data) != MDV_LEN:
            sys.exit(f'{path}: {len(data)} bytes, not a QLay image of {MDV_LEN}')
        images[int(n)] = data
    if images and not rom:
        sys.exit('microdrive images need Minerva')

    if len(boot) > 1024:
        sys.exit(f'the boot blocks are {len(boot)} bytes, more than 1K')
    if hal[HS_MAGIC:HS_MAGIC + 4] != MAGIC:
        sys.exit('the hardware layer has no status block')
    hal += bytes(-len(hal) % 4)
    struct.pack_into('>I', hal, HS_SIZE, len(hal))
    payload = bytearray(hal)
    if rom:
        struct.pack_into('>II', hal, HS_QLROM, len(hal), len(rom))
        payload = bytearray(hal) + rom
    for n in sorted(images):
        struct.pack_into('>I', payload, HS_MDV + 4 * (n - 1), len(payload))
        payload += images[n]
    payload += bytes(-len(payload) % 512)

    boot += bytes(1024 - len(boot))
    struct.pack_into('>I', boot, PAYLEN, len(payload))
    image = bytes(boot) + bytes(payload)
    if len(image) > DISK:
        sys.exit(f'{len(image)} bytes do not fit the diskette')
    open(out, 'wb').write(image + bytes(DISK - len(image)))
    drives = ', '.join(f'mdv{n}_' for n in sorted(images)) or 'none'
    print(f'{out}: hardware layer {len(hal)} bytes, Minerva {len(rom)} bytes, '
          f'microdrives {drives}')


if __name__ == '__main__':
    main()
