# MacintoshQL

Unmodified Sinclair QL software running natively on a Macintosh Plus with
4 MB, on a Minerva ROM adapted to the Mac's hardware. Work in progress: see
[doc/DESIGN.md](doc/DESIGN.md) for the design and the phases.

<a href="doc/activities/first-steps.md"><img src="doc/activities/images/first-steps/changed.png" width="400" alt="A SuperBASIC program drawing circles"></a>
<a href="doc/activities/chess.md"><img src="doc/activities/images/chess/3d.png" width="400" alt="Psion Chess's board in 3D"></a>

## Downloading

Each [release](https://github.com/ivanizag/MacintoshQL/releases) has the
disks ready to use, each with eight blank cartridges on its shelf to save
to:

- `macql-basic.hda`: Minerva and Toolkit II with empty drives, to start
  SuperBASIC
- `macql-classics.hda`: 17 well known QL programs
- `macql-library.hda`: the whole library of QL software that works
- `mqlhd.py`, with `qdoszip.py` beside it: the script to work with the
  disks, to put cartridges on the shelf and in the drives, take them off
  and change the keyboard layout (`python3 mqlhd.py -h` for its help)

## Activities

[Things to do with Macintosh QL](doc/activities/README.md):
step by step pages, with pictures, from switching on to the programs of the
classics disk.

## Building

You need Docker. `./dmake` builds the build container the first time and
runs `make` in it:

```
./dmake                    # build/macql.hda, the SCSI disk, and Minerva
                           # (build/halonly.hda has the hardware layer alone)
./dmake verify-minerva     # rebuild Minerva 1.98j4 and compare it with the release
```

The splash screen shows the version: `git describe`, or `VERSION=` if given
(`./dmake VERSION=v1.0`).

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
drive that is running is not changed. The keypad's 1 to 4, F1 to F4, restart
the QL as that key does at Minerva's start screen, and so boot the cartridge
in `mdv1_`.

Every disk the Makefile makes, but `halonly.hda`, comes with eight blank
formatted cartridges on the shelf, Blank1 to Blank8, to save to: put one in
a drive with the keypad's 7, then for example `SAVE mdv2_myprog`. `BLANKS=N`
makes N of them, `BLANKS=0` none.

Cartridges go onto the shelf on the PC, with [tools/mqlhd.py](tools/mqlhd.py):

```
tools/mqlhd.py put build/macql.hda 1 chess.zip      # a zip made on QDOS, in mdv1_
tools/mqlhd.py put build/macql.hda 2 blank:Data     # a formatted, empty one
tools/mqlhd.py add build/macql.hda game.mdv         # a QLay image, on the shelf
tools/mqlhd.py insert build/macql.hda 3 Game        # from the shelf into mdv3_
tools/mqlhd.py eject build/macql.hda 3
tools/mqlhd.py list build/macql.hda
tools/mqlhd.py get build/macql.hda Data backup.mdv
tools/mqlhd.py extract build/macql.hda Data         # its files, into a directory Data
tools/mqlhd.py keyboard build/macql.hda es          # us, uk, es, de or fr
```

What the QL writes to a cartridge goes to the disk at once, and the
cartridges it wrote to are marked `changed` in `list` and in the keypad's 7:
those are the ones to `get` or `extract` back.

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
`build/classics.hda`, a smaller disk with 17 of the best known, on 18 cartridges (Trek takes two): the Psion
suite (Quill, Archive, Abacus, Easel), Psion Chess, Sinclair's games
cartridge, QPAC2's desktop, and the games the list marks `classic`.

What does not work, and why when the reason is known, is in
[doc/unsupported.md](doc/unsupported.md).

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

GitHub Actions run the tests on every push (`.github/workflows/tests.yml`).
Pushing a version tag, `v1.0` for example, builds the disks of a release and
puts them in a draft release named after the tag
(`.github/workflows/release.yml`), to be checked and published by hand.

## References

Documentation:

- *Inside Macintosh* Volume III, chapter 2, the Mac's hardware: the VIA,
  the SCC, the mouse, the keyboard and the clock
  ([PDF at vintageapple.org](https://www.vintageapple.org/inside_o/pdf/Inside_Macintosh_Volume_III_1985.pdf)).
- *Guide to the Macintosh Family Hardware*, 2nd edition
  ([PDF at vintageapple.org](https://vintageapple.org/inside_o/pdf/Guide_to_Macintosh_Family_Hardware_2nd_Edition_1990.pdf)).
- The QMAC and QLINK manuals, with the assembler and the linker, on
  [Dilwyn Jones's assembler page](https://www.sinclairql.net/djw/asm/index.html).

Programs and sources:

- [Minerva](https://github.com/SinclairQL/Minerva), the QL ROM MacintoshQL
  adapts, built from its sources.
- [sQLux](https://github.com/SinclairQL/sQLux), the QL emulator the build
  runs QMAC and QLINK in; its QIMI emulation (`qimi.c`) was a reference for
  the mouse.
- [SMSQ/E](https://github.com/SinclairQL/SMSQE), whose sources have the
  pointer environment's `ptr_gen` (`ee/ptr/gen_asm`): how it finds and
  drives a QIMI.
- [Toolkit II](https://www.kilgus.net/2017/03/19/toolkit-ii-the-sequel/), the
  2.36 ROM from Marcel Kilgus.
- The pointer environment, `ptr_gen` and `wman`, from
  [Dilwyn Jones's page](https://sinclairql.net/djw/pe/index.html).
- The software of the library, from Dilwyn Jones's QL pages
  ([mirror at sinclairql.net](https://www.sinclairql.net/djw/)): the
  [games](https://www.sinclairql.net/djw/games/index.html), the
  [Psion suite](https://www.sinclairql.net/djw/psions/index.html) and more.
- [izmac](https://github.com/ivanizag/izmac), the Mac Plus emulator the
  tests run on, and [cpm68kmac](https://github.com/ivanizag/cpm68kmac), CP/M-68K
  on the Mac, whose boot path and tests MacintoshQL follows.
- [BlueSCSI](https://bluescsi.com/), the SCSI disk emulator the disks are
  made for.
- The Mac Plus ROM the tests use, from the
  [Macintosh ROM archive](https://archive.org/details/mac_rom_archive_-_as_of_8-19-2011)
  at the Internet Archive.
- The keyboard layouts, from Apple's System 6 for each country, at the
  Internet Archive:
  [all-mac-os-system-6-disk-images](https://archive.org/details/all-mac-os-system-6-disk-images)
  and
  [apple-mac-os-6-italiano-raccolta-di-mrgass](https://archive.org/details/apple-mac-os-6-italiano-raccolta-di-mrgass).

## Sources

Minerva is GPL v2 (`third_party/minerva`, a submodule). QMAC and QLINK,
which build it, are downloaded into the build container and are not part of
this repository.

## Licence

MacintoshQL is free software under the GNU General Public License, version 2
([LICENSE](LICENSE)), the licence of Minerva, which it changes and carries
inside its disk.
