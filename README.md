# MacintoshQL

Unmodified Sinclair QL software running natively on a Macintosh Plus with
4 MB, on a Minerva ROM adapted to the Mac's hardware. Work in progress: see
[DESIGN.md](DESIGN.md) for the design and the phases.

## Downloading

Each [release](https://github.com/ivanizag/MacintoshQL/releases) has the
disks ready to use:

- `macql-basic.hda`: Minerva and Toolkit II with empty drives, to start
  SuperBASIC
- `macql-classics.hda`: the 16 best known QL programs
- `macql-library.hda`: the whole library of QL software that works
- `mqlhd.py`, with `qdoszip.py` beside it: the script to work with the
  disks, to put cartridges on the shelf and in the drives, take them off
  and change the keyboard layout (`python3 mqlhd.py -h` for its help)

## Building

You need Docker. `./dmake` builds the build container the first time and
runs `make` in it:

```
./dmake                    # build/macql.hda, the SCSI disk, and Minerva
                           # (build/halonly.hda has the hardware layer alone)
./dmake verify-minerva     # rebuild Minerva 1.98j4 and compare it with the release
```

## Using it

Copy `build/macql.hda` to a BlueSCSI's SD card, for example as
`HD00_512.hda`, and switch the Plus on with no floppy in the drive. The QL
starts; F1 or F2 runs `mdv1_boot` if mdv1 has a cartridge. What the QL writes
to a cartridge is saved on the disk at once.

The disk has a shelf of cartridges, 16 unless `new --shelf N` says more,
and eight drives that hold cartridges of the shelf. On the Mac, the keypad's
7 shows the drives and the shelf: the arrows and Tab choose, 1 to 8 or
Return put the cartridge chosen in a drive, Del takes it out, and the
keypad's 7 again goes back to the QL, which goes on running meanwhile. A
drive that is running is not changed.

Cartridges go onto the shelf on the PC, with [tools/mqlhd.py](tools/mqlhd.py):

```
tools/mqlhd.py put build/macql.hda 1 chess.zip      # a zip made on QDOS, in mdv1_
tools/mqlhd.py put build/macql.hda 2 blank:Data     # a formatted, empty one
tools/mqlhd.py add build/macql.hda game.mdv         # a QLay image, on the shelf
tools/mqlhd.py insert build/macql.hda 3 Game        # from the shelf into mdv3_
tools/mqlhd.py eject build/macql.hda 3
tools/mqlhd.py list build/macql.hda
tools/mqlhd.py get build/macql.hda Data backup.mdv
tools/mqlhd.py keyboard build/macql.hda es          # us, uk, es, de or fr
```

### A library of QL software

`./dmake library` makes `build/library.hda`: a disk with the QL programs
that were found to work on MacintoshQL, 175 of them, each on its cartridge
of the shelf, and a catalogue in mdv1_ that lists them. The programs are
freeware from Dilwyn Jones's QL pages; [tools/getsoft.py](tools/getsoft.py)
downloads them into `build/soft/cache` (or `MQL_CACHE`), checking each
download's SHA-256, and [tools/library.txt](tools/library.txt) says what
each is and whether it works, or why not. Nothing downloaded is in this
repository. `tools/getsoft.py library DISK --all` puts in all that can be
started, working or not; `survey` makes the cartridges for the test that
tries them all (`tests/software_test.go`). `./dmake classics` makes
`build/classics.hda`, a smaller disk with the 16 best known: the Psion
suite (Quill, Archive, Abacus, Easel), Psion Chess, Sinclair's games
cartridge, and the games the list marks `classic`.

### Toolkit II

The disks have Toolkit II, version 2.36, in the QL's ROM port, at `$C000`,
as most QLs had it: the keywords most QL software of later years takes for
granted (ALCHP, FLEN, CURSEN, WCOPY, EX, DATA_USE and many more). The build
downloads it from Marcel Kilgus's release into `build/soft/cache`: it is
free to use, but not part of this repository. `TOOLKIT= ./dmake` builds a
disk with Minerva alone.

### The pointer environment

The programs that want the pointer environment (overlapping windows, the
pointer, menus) have it on their cartridge: `ptr_gen` and `wman`, from
Dilwyn Jones's page, which their boot loads first. The catalogue marks them
`PE`. Once loaded it stays until the QL is reset, and loading it again does
no harm. The Mac's mouse moves its pointer: a click is HIT, and Option with a
click is DO. The arrows, Space (HIT) and ENTER (DO) work too.

The keys type what their keycaps say, on the Plus keyboard of the layout
chosen: Option types the third character a key has (@ on the Spanish G) and
is ALT on the others; Command is CTRL. The keypad has the QL's keys: Clear is
ESC, 1 to 5 are F1 to F5, Enter is ENTER. Its 0 shows a diagram of what each
key types, and takes it away. Its 7 shows the drives (above). Its 6 changes how the QL's colours
become black and white: dithered greys, or with no dither each of the two
greys black or white (red and green in mode 4), and round again.

## Testing

The tests run the SCSI disk on the [izmac](https://github.com/ivanizag/izmac)
emulator, which they expect beside this repository (`../izmac`). You need Go:

```
go test ./tests/
```

The Macintosh Plus ROM is Apple's and is not part of this project: the tests
use `MACPLUS_ROM`, or `~/.cache/macql/macplus.rom`, downloaded there the
first time.

GitHub Actions run the tests on every push (`.github/workflows/tests.yml`).
Pushing a version tag, `v1.0` for example, builds the disks of a release and
puts them in a draft release named after the tag
(`.github/workflows/release.yml`), to be checked and published by hand.

## Sources

Minerva is GPL v2 (`third_party/minerva`, a submodule). QMAC and QLINK,
which build it, are downloaded into the build container and are not part of
this repository.

## Licence

MacintoshQL is free software under the GNU General Public License, version 2
([LICENSE](LICENSE)), the licence of Minerva, which it changes and carries
inside its disk.
