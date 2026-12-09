# MacintoshQL

Unmodified Sinclair QL software running natively on a Macintosh Plus with
4 MB, on a Minerva ROM adapted to the Mac's hardware. Work in progress: see
[DESIGN.md](DESIGN.md) for the design and the phases.

## Building

You need Docker. `./dmake` builds the build container the first time and
runs `make` in it:

```
./dmake                    # build/macql.dsk, the boot diskette, and Minerva
                           # (build/halonly.dsk has the hardware layer alone)
./dmake verify-minerva     # rebuild Minerva 1.98j4 and compare it with the release
```

## Testing

The tests run the boot diskette on the [izmac](https://github.com/ivanizag/izmac)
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
