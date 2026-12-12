#!/usr/bin/env python3
"""Make the MacintoshQL disk, a SCSI disk image the Mac Plus starts the QL from.

    tools/mqlhd.py new DISK --boot BOOT.BIN --driver HDBOOT.BIN --hal HAL.BIN
                       [--rom ROM.BIN] [--toolkit ROM] [--shelf N] [--mdv N=SOURCE ...]
                       [--add SOURCE ...] [--keyboard NAME]
                                    a new disk with a shelf of N cartridges,
                                    and Toolkit II in the ROM port if given,
                                    16 if not said: some in drives N, some
                                    only on the shelf
    tools/mqlhd.py add DISK SOURCE ...
                                    cartridges onto the shelf
    tools/mqlhd.py insert DISK N CARTRIDGE
                                    a cartridge of the shelf into drive N
    tools/mqlhd.py eject DISK N     drive N empty, its cartridge on the shelf
    tools/mqlhd.py put DISK N SOURCE
                                    a cartridge onto the shelf and into drive N
    tools/mqlhd.py get DISK CARTRIDGE OUT.mdv
                                    a copy of a cartridge, as a QLay image
    tools/mqlhd.py extract DISK CARTRIDGE [DIR]
                                    the files of a cartridge, into a new
                                    directory, its name if not said
    tools/mqlhd.py remove DISK CARTRIDGE [--force]
                                    a cartridge off the shelf, for good; one
                                    the QL changed only with --force
    tools/mqlhd.py list DISK        the drives, the shelf and the keyboard
    tools/mqlhd.py files SOURCE     the files of a cartridge
    tools/mqlhd.py files DISK CARTRIDGE
                                    the files of a cartridge on the shelf
    tools/mqlhd.py keyboard DISK NAME
                                    the keyboard layout the keys type

A CARTRIDGE of the shelf is its medium name, or #N for the Nth place on the
shelf. The keypad's 7 shows the drives and the shelf on the Mac, to change
what is in the drives there (src/hal/drives.asm).

What the QL writes to a cartridge goes to the disk at once, and the first
time it does, the cartridge is marked as changed: list and the keypad's 7
say so; a cartridge put on the shelf from here starts without the mark.
To take the work back, list the disk, and get or extract the cartridges
changed. extract writes each file as it is, but one of type 1 or more, a
program, with
the Q-emulator header "]!QDOS File Header" in front, to keep its type and
data space: the directory is a cartridge again for add and put.

The keyboard layouts are those of keyboards/: us, uk, es, de and fr, the
United States, British, Spanish, German and French keyboards of the Plus.
The keycaps say what the keys type, and the keypad's 0 shows a diagram of
them (src/hal/kbd.asm). The layout is a byte of the hardware layer's.

A cartridge, SOURCE, is one of:

    IMAGE.mdv     a QLay microdrive image, 255 sectors of 686 bytes
    ARCHIVE.zip   the files of a zip made on QDOS, with the QDOS headers
                  executables need, on a new cartridge named after the zip;
                  with no boot file and only one executable, a boot that
                  starts it, EXEC_W
    DIRECTORY     the files of a directory, the same: the ones with the
                  Q-emulator header "]!QDOS File Header" keep their type and
                  data space
    blank:NAME    a formatted cartridge with nothing on it

The disk is what a BlueSCSI takes, for example as HD00_512.hda on its SD card:

    block 0       the driver descriptor map, with 'MQLBOOT!', the first block
                  and the size of the MQLBOOT partition at $60
    1-63          the Apple partition map
    Apple_Driver  src/hdboot: the driver the Mac ROM loads from the disk, which
                  makes a drive of the MQLBOOT partition
    MQLBOOT       the boot blocks (src/loader), then the hardware layer
                  (src/hal) and Minerva, which they load
    MacintoshQL_MDV  the shelf of cartridges and the eight drives:
                  9 blocks that say what is where, then 344 blocks a
                  cartridge, its QLay image in the first 342. The first of
                  the 9: 'MQLMDV02', how many places the shelf has (a word),
                  6 bytes, then a byte a drive, the place on the shelf of
                  its cartridge plus one, 0 for none. The other 8: 16 bytes
                  a place, its medium name in 10, a byte not 0 if the
                  place has a cartridge, and a byte not 0 if the QL has
                  written to it since it was put there.

The hardware layer reads the cartridges at the start and writes every sector
the QL writes back to the disk at once (src/hal/scsi.asm).
"""
import argparse, os, random, struct, sys, zipfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qdoszip

BLOCK = 512
MAP_BLOCKS = 63
FIRST = 1 + MAP_BLOCKS
DRIVER_BLOCKS = 16
BOOT_BLOCKS = 512               # the boot partition: 256K
DRIVES = 8
SLOT_BLOCKS = 344               # mp.slot in src/inc/hal
HEAD_BLOCKS = 9                 # mp.head
SHELF, SHELF_MAX = 16, 255
MDV_TYPE = b'MacintoshQL_MDV'
MDV_MAGIC = b'MQLMDV02'
HD_COUNT, HD_DRIVES, HD_NAMES = 8, 16, 512
NAME_LEN, ENTRY = 10, 16
CHANGED = NAME_LEN + 1          # the byte of an entry the hardware layer sets

PAYLEN = 0x96                   # paylen in src/loader/boot.asm
HS_MAGIC, HS_SIZE, HS_QLROM, HS_QLLEN = 4, 8, 16, 20    # src/inc/hal
HS_KBD = 144
# the layouts in src/hal/layouts.asm, in this order (Makefile)
LAYOUTS = ('us', 'uk', 'es', 'de', 'fr')
HAL_MAGIC = b'MQLH'

# the QLay image of a cartridge, as in src/hal/mdv.asm
SLOTS = 255
SLOT = 686
MDV_LEN = SLOTS * SLOT
SECTORS = 254                   # sectors 0 to 253, on slots 0 to 253
DIR_SECTOR = 245
MAP_FREE, MAP_MAP, MAP_NONE = 0xfd00, 0xf800, 0xff00
HDR = 64                        # a QDOS file header
NAME_MAX = 36
GAP = 12                        # slots between the blocks of a file


# The disk

def entry(count, start, nblk, name, ptype, status=0x37):
    e = bytearray(BLOCK)
    e[0:2] = b'PM'
    struct.pack_into('>III', e, 4, count, start, nblk)
    e[16:16 + len(name)] = name
    e[48:48 + len(ptype)] = ptype
    struct.pack_into('>III', e, 80, 0, nblk, status)
    return e


def payload(boot, hal, rom):
    """the boot partition: the boot blocks with the length of what follows
    them, the hardware layer with its length and Minerva's in its status
    block, then Minerva"""
    boot, hal = bytearray(boot), bytearray(hal)
    if len(boot) > 1024:
        sys.exit(f'the boot blocks are {len(boot)} bytes, more than 1K')
    if hal[HS_MAGIC:HS_MAGIC + 4] != HAL_MAGIC:
        sys.exit('the hardware layer has no status block')
    hal += bytes(-len(hal) % 4)
    struct.pack_into('>I', hal, HS_SIZE, len(hal))
    if rom:
        struct.pack_into('>II', hal, HS_QLROM, len(hal), len(rom))
    body = bytes(hal) + rom
    body += bytes(-len(body) % BLOCK)
    boot += bytes(1024 - len(boot))
    struct.pack_into('>I', boot, PAYLEN, len(body))
    area = bytes(boot) + body
    if len(area) > BOOT_BLOCKS * BLOCK:
        sys.exit(f'{len(area)} bytes do not fit the boot partition')
    return area + bytes(BOOT_BLOCKS * BLOCK - len(area))


ROM_PORT = 0xC000              # where the QL's ROM port is, after Minerva


def with_toolkit(rom, toolkit):
    """Minerva with a ROM for the ROM port after it, as Toolkit II"""
    if len(rom) > ROM_PORT:
        sys.exit(f'Minerva is {len(rom)} bytes, more than the {ROM_PORT} below the ROM port')
    if len(toolkit) > 0x4000 or toolkit[:4] != b'\x4a\xfb\x00\x01':
        sys.exit('the ROM for the ROM port is not a QL ROM of 16K at most')
    return rom + bytes(ROM_PORT - len(rom)) + toolkit


def new(disk, boot, driver, hal, rom, cartridges, keyboard='us', shelf=SHELF, extra=()):
    driver += bytes(-len(driver) % BLOCK)
    if len(driver) > DRIVER_BLOCKS * BLOCK:
        sys.exit(f'the boot driver is bigger than {DRIVER_BLOCKS} blocks')
    bstart = FIRST + DRIVER_BLOCKS
    mstart = bstart + BOOT_BLOCKS
    if not DRIVES <= shelf <= SHELF_MAX:
        sys.exit(f'the shelf takes {DRIVES} to {SHELF_MAX} cartridges')
    mdv_blocks = HEAD_BLOCKS + shelf * SLOT_BLOCKS
    total = mstart + mdv_blocks
    d = bytearray(BLOCK)
    struct.pack_into('>2sHI', d, 0, b'ER', BLOCK, total)
    # sbDevType, sbDevId, sbData, sbDrvrCount, then ddBlock, ddSize, ddType
    struct.pack_into('>HHIHIHH', d, 8, 1, 1, 0, 1, FIRST, len(driver) // BLOCK, 1)
    struct.pack_into('>8sII', d, 0x60, b'MQLBOOT!', bstart, BOOT_BLOCKS)
    entries = [entry(4, 1, MAP_BLOCKS, b'Apple', b'Apple_partition_map', 0x3),
               entry(4, FIRST, DRIVER_BLOCKS, b'MacintoshQL boot driver', b'Apple_Driver'),
               entry(4, bstart, BOOT_BLOCKS, b'MacintoshQL', b'MQLBOOT'),
               entry(4, mstart, mdv_blocks, b'Microdrives', MDV_TYPE)]
    with open(disk, 'wb') as f:
        f.write(d)
        for e in entries:
            f.write(e)
        f.write(bytes(BLOCK * (MAP_BLOCKS - len(entries))))
        f.write(driver + bytes(DRIVER_BLOCKS * BLOCK - len(driver)))
        f.write(payload(boot, hal, rom))
        head = bytearray(HEAD_BLOCKS * BLOCK)
        head[:8] = MDV_MAGIC
        struct.pack_into('>H', head, HD_COUNT, shelf)
        f.write(head)
        f.truncate(total * BLOCK)
    for n, image in sorted(cartridges.items()):
        put(disk, n, image)
    for image in extra:
        add(disk, image)
    set_keyboard(disk, keyboard)


def hal_offset(f):
    """where the hardware layer is, in an open disk: after the boot blocks,
    at the start of the boot partition"""
    f.seek(0x60)
    magic, start = struct.unpack('>8sI', f.read(12))
    if magic != b'MQLBOOT!':
        sys.exit('not a MacintoshQL disk')
    at = start * BLOCK + 1024
    f.seek(at + HS_MAGIC)
    if f.read(4) != HAL_MAGIC:
        sys.exit('no hardware layer on the disk')
    return at


def keyboard_of(disk):
    with open(disk, 'rb') as f:
        f.seek(hal_offset(f) + HS_KBD)
        n = struct.unpack('>I', f.read(4))[0]
    return LAYOUTS[n] if n < len(LAYOUTS) else LAYOUTS[0]


def set_keyboard(disk, name):
    if name not in LAYOUTS:
        sys.exit(f'the keyboards are {", ".join(LAYOUTS)}')
    with open(disk, 'r+b') as f:
        f.seek(hal_offset(f) + HS_KBD)
        f.write(struct.pack('>I', LAYOUTS.index(name)))


def mdv_partition(f):
    """the first block of the microdrives' partition of an open disk"""
    f.seek(BLOCK)
    b = f.read(BLOCK)
    count = struct.unpack('>I', b[4:8])[0] if b[:2] == b'PM' else 0
    for i in range(1, count + 1):
        f.seek(i * BLOCK)
        b = f.read(BLOCK)
        if b[:2] == b'PM' and b[48:80].split(b'\0')[0] == MDV_TYPE:
            return struct.unpack('>I', b[8:12])[0]
    sys.exit('no MacintoshQL_MDV partition on the disk')


def drive(n):
    if not 1 <= n <= DRIVES:
        sys.exit(f'the drives are 1 to {DRIVES}')
    return n - 1


class Shelf:
    """the microdrives' partition of a disk: the shelf, and what is in each
    drive"""

    def __init__(self, disk, write=False):
        self.f = open(disk, 'r+b' if write else 'rb')
        self.start = mdv_partition(self.f)
        self.f.seek(self.start * BLOCK)
        self.head = bytearray(self.f.read(HEAD_BLOCKS * BLOCK))
        if self.head[:8] != MDV_MAGIC:
            sys.exit('the microdrives of this disk are of an older MacintoshQL: '
                     'make the disk again')
        self.count = struct.unpack_from('>H', self.head, HD_COUNT)[0]

    def close(self):
        self.f.close()

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.close()

    def save(self):
        self.f.seek(self.start * BLOCK)
        self.f.write(self.head)

    def drive(self, d):
        """the place of the cartridge in drive d, from 0, or None"""
        v = self.head[HD_DRIVES + d]
        return v - 1 if v else None

    def set_drive(self, d, place):
        self.head[HD_DRIVES + d] = 0 if place is None else place + 1

    def used(self, place):
        return self.head[HD_NAMES + place * ENTRY + NAME_LEN] != 0

    def changed(self, place):
        return self.head[HD_NAMES + place * ENTRY + CHANGED] != 0

    def name(self, place):
        e = HD_NAMES + place * ENTRY
        return self.head[e:e + NAME_LEN].decode('latin-1').rstrip()

    def set_entry(self, place, image):
        e = HD_NAMES + place * ENTRY
        self.head[e:e + ENTRY] = bytes(ENTRY)
        if image is not None:
            name = (medium(image) or '').encode('latin-1')[:NAME_LEN]
            self.head[e:e + NAME_LEN] = name.ljust(NAME_LEN)
            self.head[e + NAME_LEN] = 1

    def at(self, place):
        return (self.start + HEAD_BLOCKS + place * SLOT_BLOCKS) * BLOCK

    def image(self, place):
        self.f.seek(self.at(place))
        return self.f.read(MDV_LEN)

    def put_image(self, place, image):
        self.f.seek(self.at(place))
        self.f.write(image + bytes(SLOT_BLOCKS * BLOCK - MDV_LEN))
        self.set_entry(place, image)

    def free(self):
        for p in range(self.count):
            if not self.used(p):
                return p
        sys.exit(f'the shelf is full: its {self.count} places all have a cartridge')

    def find(self, what):
        """the place of a cartridge, by medium name or #N"""
        if what.startswith('#') and what[1:].isdigit():
            p = int(what[1:]) - 1
            if 0 <= p < self.count and self.used(p):
                return p
            sys.exit(f'no cartridge at {what} on the shelf')
        found = [p for p in range(self.count)
                 if self.used(p) and self.name(p).lower() == what.lower()]
        if not found:
            sys.exit(f'no cartridge {what!r} on the shelf')
        if len(found) > 1:
            sys.exit(f'{len(found)} cartridges are {what!r}: say which with '
                     + ', '.join(f'#{p + 1}' for p in found))
        return found[0]


def add(disk, image):
    """a cartridge onto the shelf: its place"""
    with Shelf(disk, True) as sh:
        p = sh.free()
        sh.put_image(p, image)
        sh.save()
        return p


def insert(disk, n, place):
    """the cartridge at a place of the shelf into drive n, out of any other"""
    d = drive(n)
    with Shelf(disk, True) as sh:
        for e in range(DRIVES):
            if sh.drive(e) == place:
                sh.set_drive(e, None)
        sh.set_drive(d, place)
        sh.save()


def put(disk, n, image):
    """the image of a cartridge onto the shelf and into drive n, or None to
    empty the drive"""
    if image is None:
        with Shelf(disk, True) as sh:
            sh.set_drive(drive(n), None)
            sh.save()
        return
    insert(disk, n, add(disk, image))


def get(disk, n):
    """the image in drive n, or None"""
    with Shelf(disk) as sh:
        p = sh.drive(drive(n))
        return None if p is None else sh.image(p)


# Cartridges

def checksum(data):
    return struct.pack('<H', (0x0f0f + sum(data)) & 0xffff)


def slot_of(sector):
    """the slot of a sector, as FORMAT lays them: 0 first, then 253 down"""
    return 0 if sector == 0 else SECTORS - sector


def medium(image):
    """the name of the medium of a QLay image, or None if it has no sectors"""
    for s in range(SLOTS):
        b = image[s * SLOT:(s + 1) * SLOT]
        if b[10:12] == b'\xff\xff':
            return b[14:24].decode('latin-1').rstrip()
    return None


def renamed(image, name):
    """a QLay image with another medium name, in every sector's header"""
    image = bytearray(image)
    label = name.encode('latin-1')[:10].ljust(10)
    for s in range(SLOTS):
        b = s * SLOT
        if image[b + 10:b + 12] == b'\xff\xff':
            image[b + 14:b + 24] = label
            image[b + 26:b + 28] = checksum(image[b + 12:b + 26])
    return bytes(image)


def qdos_name(name):
    """a host name as a QDOS one: no extension dot, no directories"""
    name = name.replace('/', '_').replace('\\', '_').replace('.', '_')
    if not name or len(name) > NAME_MAX:
        sys.exit(f'{name!r}: a QDOS file name is 1 to {NAME_MAX} characters')
    return name


def header(name, length, ftype=0, datas=0, xtra=0):
    """a QDOS file header, its length counting the header itself"""
    h = bytearray(HDR)
    raw = name.encode('latin-1')
    struct.pack_into('>IBBII', h, 0, length, 0, ftype, datas, xtra)
    struct.pack_into('>H', h, 14, len(raw))
    h[16:16 + len(raw)] = raw
    return bytes(h)


def cartridge(name, files, keep=False):
    """a QLay image of a cartridge called name with files, each (name, data,
    type, data space), as FORMAT would leave it and then SAVE and SBYTES
    fill it: the map in sector 0, the directory in sector 245 on. With keep
    the names are QDOS ones already, left as they are."""
    blocks = {}                         # sector: (file, block, data)
    free = {s for s in range(1, SECTORS) if s != DIR_SECTOR}
    at = [0]                            # the slot of the last block placed

    def place():
        """a sector for the next block: the first free one at least GAP
        slots on along the tape from the last, so that a QL reading a file
        a block at a time has the next one coming as it asks for it"""
        if not free:
            sys.exit(f'{name}: the files do not fit a cartridge')
        for d in range(GAP, GAP + SLOTS):
            s = SECTORS - (at[0] + d) % SLOTS     # the sector of that slot
            if s in free:
                free.discard(s)
                at[0] = slot_of(s)
                return s
        raise AssertionError
    contents = [b'']                    # the directory, file 0, comes later
    for fname, data, ftype, datas in files:
        if not keep:
            fname = qdos_name(fname)
        elif not 0 < len(fname) <= NAME_MAX:
            sys.exit(f'{fname!r}: a QDOS file name is 1 to {NAME_MAX} characters')
        contents.append(header(fname, HDR + len(data), ftype, datas) + data)
    directory = bytearray(header('', HDR * len(contents)))
    for c in contents[1:]:
        directory += c[:HDR]
    contents[0] = bytes(directory)
    for number, body in enumerate(contents):
        for block in range(max(1, -(-len(body) // BLOCK))):
            if number == 0 and block == 0:
                sector = DIR_SECTOR
            else:
                sector = place()
            chunk = body[block * BLOCK:(block + 1) * BLOCK]
            blocks[sector] = (number, block, chunk + bytes(BLOCK - len(chunk)))
    cmap = bytearray(BLOCK)
    last = DIR_SECTOR
    for s in range(SECTORS + 1):
        if s == 0:
            word = MAP_MAP
        elif s == SECTORS:
            word = MAP_NONE
        elif s in blocks:
            word = blocks[s][0] << 8 | blocks[s][1]
            last = s if s != DIR_SECTOR else last
        else:
            word = MAP_FREE
        struct.pack_into('>H', cmap, 2 * s, word)
    struct.pack_into('>H', cmap, 2 * SECTORS + 2, 2 * last)
    blocks[0] = (0xf8, 0, bytes(cmap))
    label = name.encode('latin-1')[:10].ljust(10)
    rand = bytes([random.randrange(256), random.randrange(256)])
    image = bytearray(MDV_LEN)
    for s in range(SECTORS):
        f, b, data = blocks.get(s, (0xfd, 0, bytes(BLOCK)))
        hdr = bytes([0xff, s]) + label + rand
        blk = bytes([f, b])
        part = (bytes(10) + b'\xff\xff' + hdr + checksum(hdr) +
                bytes(10) + b'\xff\xff' + blk + checksum(blk) +
                bytes(6) + b'\xff\xff' + data + checksum(data))
        at = slot_of(s) * SLOT
        image[at:at + len(part)] = part
    return bytes(image)


def files_of(image):
    """the files of a QLay image, each (name, data, type, data space), as
    cartridge takes them: by the map in sector 0 and the directory, each
    file's type and length from its own header, its first 64 bytes, which is
    what QDOS reads (the directory's copy is not always the same)"""
    sectors = {}
    for s in range(SLOTS):
        b = image[s * SLOT:(s + 1) * SLOT]
        if b[10:12] == b'\xff\xff' and b[12] == 0xff:
            sectors.setdefault(b[13], b[52:52 + BLOCK])
    if 0 not in sectors:
        return []
    cmap, blocks = sectors[0], {}
    for s in range(SECTORS):
        f, n = cmap[2 * s], cmap[2 * s + 1]
        if f < 0xf8 and s in sectors:
            blocks.setdefault(f, {})[n] = sectors[s]
    def body(f):
        parts = blocks.get(f, {})
        return b''.join(parts.get(n, bytes(BLOCK)) for n in range(max(parts, default=-1) + 1))
    directory = body(0)
    files = []
    for i in range(1, struct.unpack('>I', directory[:4])[0] // HDR if directory else 0):
        e = directory[i * HDR:(i + 1) * HDR]
        length = struct.unpack('>I', e[:4])[0]
        nlen = struct.unpack('>H', e[14:16])[0]
        if not nlen or length < HDR:
            continue                    # a file deleted
        name = e[16:16 + nlen].decode('latin-1')
        data = body(i)
        own = data[:HDR]
        if struct.unpack('>I', own[:4])[0] >= HDR:
            e = own
            length = struct.unpack('>I', e[:4])[0]
        files.append((name, data[HDR:length], e[5], struct.unpack('>I', e[6:10])[0]))
    return files


def with_boot(name, files):
    """a boot that starts the program, if there is no boot and one program"""
    names = [qdos_name(f[0]) for f in files]
    if 'boot' in (n.lower() for n in names):
        return files
    programs = [n for n, f in zip(names, files) if f[2] == 1]
    if len(programs) != 1:
        print(f'{name}: no boot file; mdv1_ will not start anything by itself')
        return files
    print(f'{name}: no boot file, made one that starts {programs[0]}')
    boot = f'100 EXEC_W mdv1_{programs[0]}\n'.encode('latin-1')
    return files + [('boot', boot, 0, 0)]


def zip_files(path):
    files = []
    with zipfile.ZipFile(path) as z:
        for info in z.infolist():
            if info.is_dir():
                continue
            h = qdoszip.qdos_header(info)
            ftype = h[5] if h else 0
            datas = struct.unpack('>I', h[6:10])[0] if h else 0
            files.append((info.filename, z.read(info), ftype, datas))
    return files


def dir_files(path):
    files = []
    for n in sorted(os.listdir(path)):
        p = os.path.join(path, n)
        if not os.path.isfile(p):
            continue
        data = open(p, 'rb').read()
        ftype = datas = 0
        if data[:18] == b']!QDOS File Header':
            ftype = data[21]
            datas = struct.unpack('>I', data[22:26])[0]
            data = data[2 * data[19]:] if data[19] else data[30:]
        files.append((n, data, ftype, datas))
    return files


def source(spec):
    """the image of a cartridge from what the command line says"""
    if spec.startswith('blank:'):
        return cartridge(spec[6:], [])
    if os.path.isdir(spec):
        name = os.path.basename(os.path.normpath(spec))
        return cartridge(name, with_boot(name, dir_files(spec)))
    if spec.lower().endswith('.zip'):
        name = os.path.splitext(os.path.basename(spec))[0]
        return cartridge(name, with_boot(name, zip_files(spec)))
    data = open(spec, 'rb').read()
    if len(data) != MDV_LEN:
        sys.exit(f'{spec}: {len(data)} bytes, not a QLay image of {MDV_LEN}')
    return repaired(spec, data)


def extract(image, out):
    """the files of a cartridge into a new directory, out: a file of type 0
    as it is, a program with a Q-emulator header, as dir_files reads it"""
    if os.path.exists(out) and (not os.path.isdir(out) or os.listdir(out)):
        sys.exit(f'{out} is there already: say another directory')
    os.makedirs(out, exist_ok=True)
    files = files_of(image)
    for name, data, ftype, datas in files:
        host = ''.join('_' if c in '/\\:*?"<>|\0' else c for c in name)
        if ftype:
            data = (b']!QDOS File Header' + bytes([0, 15, 0, ftype])
                    + struct.pack('>II', datas, 0) + data)
        with open(os.path.join(out, host), 'wb') as f:
            f.write(data)
        print(f'  {host:<36} {len(data):>7}' + (f' type {ftype}, with its header' if ftype else ''))
    return files


def repaired(spec, image):
    """a QLay image with the checksums of its sector and block headers made
    right. Images made by some tools have files written into them with the
    block headers changed and their checksums not: Minerva, as a QL, checks
    them and won't read those blocks. A bad data checksum is only reported:
    that is the data damaged."""
    image = bytearray(image)
    fixed = damaged = 0
    for s in range(SLOTS):
        b = s * SLOT
        if image[b + 10:b + 12] != b'\xff\xff':
            continue
        for start, end in ((12, 26), (40, 42)):
            if start == 40 and image[b + 38:b + 40] != b'\xff\xff':
                continue
            good = checksum(image[b + start:b + end])
            if image[b + end:b + end + 2] != good:
                image[b + end:b + end + 2] = good
                fixed += 1
        if image[b + 38:b + 40] == b'\xff\xff' and \
                image[b + 564:b + 566] != checksum(image[b + 52:b + 564]):
            damaged += 1
    if fixed:
        print(f'{spec}: {fixed} header checksums put right', file=sys.stderr)
    if damaged:
        print(f'{spec}: {damaged} blocks with bad data checksums', file=sys.stderr)
    return bytes(image)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    sub = ap.add_subparsers(dest='cmd', required=True)
    p = sub.add_parser('new')
    p.add_argument('disk')
    p.add_argument('--boot', required=True)
    p.add_argument('--driver', required=True)
    p.add_argument('--hal', required=True)
    p.add_argument('--rom')
    p.add_argument('--toolkit', metavar='ROM', help='a ROM for the ROM port, as Toolkit II')
    p.add_argument('--shelf', type=int, default=SHELF)
    p.add_argument('--mdv', action='append', default=[], metavar='N=SOURCE')
    p.add_argument('--add', action='append', default=[], metavar='SOURCE')
    p.add_argument('--keyboard', default='us', choices=LAYOUTS)
    p = sub.add_parser('keyboard')
    p.add_argument('disk')
    p.add_argument('name', choices=LAYOUTS)
    p = sub.add_parser('add')
    p.add_argument('disk')
    p.add_argument('sources', nargs='+')
    p = sub.add_parser('insert')
    p.add_argument('disk')
    p.add_argument('n', type=int)
    p.add_argument('cartridge')
    p = sub.add_parser('eject')
    p.add_argument('disk')
    p.add_argument('n', type=int)
    p = sub.add_parser('put')
    p.add_argument('disk')
    p.add_argument('n', type=int)
    p.add_argument('source')
    p = sub.add_parser('get')
    p.add_argument('disk')
    p.add_argument('cartridge')
    p.add_argument('out')
    p = sub.add_parser('extract')
    p.add_argument('disk')
    p.add_argument('cartridge')
    p.add_argument('dir', nargs='?')
    p = sub.add_parser('remove')
    p.add_argument('disk')
    p.add_argument('cartridge')
    p.add_argument('--force', action='store_true',
                   help='even if the QL has changed it')
    p = sub.add_parser('list')
    p.add_argument('disk')
    p = sub.add_parser('files')
    p.add_argument('source')
    p.add_argument('cartridge', nargs='?')
    a = ap.parse_args()

    if a.cmd == 'new':
        carts = {}
        for m in a.mdv:
            n, _, spec = m.partition('=')
            if not n.isdigit():
                sys.exit(f'--mdv {m}: N=SOURCE')
            drive(int(n))
            carts[int(n)] = source(spec)
        extra = [source(spec) for spec in a.add]
        rd = lambda p: open(p, 'rb').read()
        rom = rd(a.rom) if a.rom else b''
        if a.toolkit:
            if not rom:
                sys.exit('--toolkit goes with --rom')
            rom = with_toolkit(rom, rd(a.toolkit))
        new(a.disk, rd(a.boot), rd(a.driver), rd(a.hal), rom, carts,
            a.keyboard, a.shelf, extra)
        names = ', '.join(f'mdv{n}_ {medium(i)}' for n, i in sorted(carts.items())) or 'none'
        print(f'{a.disk}: {"Minerva" if a.rom else "no Minerva"}{" and Toolkit II" if a.toolkit else ""}, keyboard {a.keyboard}, '
              f'shelf of {a.shelf}, {len(carts) + len(extra)} on it; in the drives: {names}')
    elif a.cmd == 'keyboard':
        set_keyboard(a.disk, a.name)
    elif a.cmd == 'add':
        for spec in a.sources:
            image = source(spec)
            p = add(a.disk, image)
            print(f'#{p + 1} {medium(image) or "(blank)"}')
    elif a.cmd == 'insert':
        with Shelf(a.disk) as sh:
            p = sh.find(a.cartridge)
        insert(a.disk, a.n, p)
    elif a.cmd == 'eject':
        put(a.disk, a.n, None)
    elif a.cmd == 'put':
        put(a.disk, a.n, source(a.source))
    elif a.cmd == 'get':
        with Shelf(a.disk) as sh:
            image = sh.image(sh.find(a.cartridge))
        open(a.out, 'wb').write(image)
    elif a.cmd == 'extract':
        with Shelf(a.disk) as sh:
            image = sh.image(sh.find(a.cartridge))
        name = medium(image)
        out = a.dir or (name or a.cartridge.lstrip('#'))
        print(f'{name or "(blank)"} into {out}')
        extract(image, out)
    elif a.cmd == 'remove':
        with Shelf(a.disk, True) as sh:
            p = sh.find(a.cartridge)
            if sh.changed(p) and not a.force:
                sys.exit(f'{sh.name(p) or "(blank)"} has been changed by the QL: '
                         'get or extract it first, or remove it with --force')
            for d in range(DRIVES):
                if sh.drive(d) == p:
                    sh.set_drive(d, None)
            sh.set_entry(p, None)
            sh.save()
    elif a.cmd == 'files':
        if a.cartridge:
            with Shelf(a.source) as sh:
                image = sh.image(sh.find(a.cartridge))
        else:
            image = source(a.source)
        print(medium(image))
        for name, data, ftype, datas in files_of(image):
            print(f'  {name:<36} {len(data):>7} type {ftype}' + (f' data {datas}' if ftype == 1 else ''))
    else:
        print('keyboard', keyboard_of(a.disk))
        with Shelf(a.disk) as sh:
            where = {sh.drive(d): d for d in range(DRIVES) if sh.drive(d) is not None}
            for d in range(DRIVES):
                p = sh.drive(d)
                print(f'mdv{d + 1}_', '-' if p is None else f'{sh.name(p) or "(blank)"} (#{p + 1})')
            print(f'shelf, {sh.count} places:')
            for p in range(sh.count):
                if sh.used(p):
                    inn = f'  in mdv{where[p] + 1}_' if p in where else ''
                    chg = '  changed' if sh.changed(p) else ''
                    print(f'  #{p + 1:<3} {sh.name(p) or "(blank)"}{inn}{chg}')


if __name__ == '__main__':
    main()
