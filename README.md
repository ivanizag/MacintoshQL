# MacintoshQL

Unmodified Sinclair QL software running natively on a Macintosh Plus with
4 MB, on a Minerva ROM adapted to the Mac's hardware. Work in progress: see
[DESIGN.md](DESIGN.md) for the design and the phases.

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

Cartridges go in on the PC, with [tools/mqlhd.py](tools/mqlhd.py):

```
tools/mqlhd.py put build/macql.hda 1 chess.zip      # a zip made on QDOS
tools/mqlhd.py put build/macql.hda 2 blank:Data     # a formatted, empty one
tools/mqlhd.py put build/macql.hda 3 game.mdv       # a QLay image
tools/mqlhd.py list build/macql.hda
tools/mqlhd.py get build/macql.hda 2 backup.mdv
tools/mqlhd.py keyboard build/macql.hda es          # us, uk, es, de or fr
```

The keys type what their keycaps say, on the Plus keyboard of the layout
chosen: Option types the third character a key has (@ on the Spanish G) and
is ALT on the others; Command is CTRL. The keypad has the QL's keys: Clear is
ESC, 1 to 5 are F1 to F5, Enter is ENTER. Its 0 shows a diagram of what each
key types, and takes it away. Its 6 changes how the QL's colours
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

## Sources

Minerva is GPL v2 (`third_party/minerva`, a submodule). QMAC and QLINK,
which build it, are downloaded into the build container and are not part of
this repository.

## Licence

MacintoshQL is free software under the GNU General Public License, version 2
([LICENSE](LICENSE)), the licence of Minerva, which it changes and carries
inside its disk.
