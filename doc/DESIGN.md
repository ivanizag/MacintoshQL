# MacintoshQL: design

Unmodified Sinclair QL software running natively on a Macintosh Plus, on a
Minerva ROM adapted to the Mac's hardware. No CPU emulation: the QL's 68008
and the Plus's 68000 run the same code. The work is in giving that code the
machine it expects.

Target: a **Macintosh Plus with 4 MB**. Development and tests run on
[izmac](https://github.com/ivanizag/izmac) (`-ram 4096`), and the real
machine is checked from time to time.

## Why it can work

| | Sinclair QL | Macintosh Plus |
|---|---|---|
| CPU | 68008, 7.5 MHz, 8-bit bus, 20 address lines | 68000, 7.83 MHz, 16-bit bus, 24 address lines |
| Address 0 | ROM | RAM, once the boot overlay is off |
| Video | 32K at `$20000`, 512×256×4 or 256×256×8 | 512×342×1 at `$3FA700` (4 MB) |
| Peripherals | ZX8301/ZX8302 at `$18000`, IPC (8049) | VIA, SCC, IWM, NCR 5380 |

The QL's map from `$00000` to `$FFFFF` is plain RAM on a 4 MB Plus, so
Minerva can sit at address 0 and every QL address can mean what QL software
expects. QL software reaches the ROM through absolute addresses: the
exception vectors, the vectored utilities from `$C0` upwards, and the system
variables at `$28000`. Because of that, the Mac OS can't stay resident: its
globals live where the QL's vectors are. **We take the machine over
completely.** The Mac ROM is used only while loading.

## Memory map

```
$000000-$00BFFF  Minerva, patched (could grow up to $17FFF if the ROM port is left unused)
$00C000-$00FFFF  the ROM port: Toolkit II, found by Minerva's ROM scan ($4AFB0001)
$018000-$01BFFF  QL I/O area, now plain RAM. Minerva's writes land there harmlessly;
                   $18063 display control is read at each VBL (mode 4/8, screen 0/1)
                   $1BF9C and $1BFBC: the mouse, as a QIMI (mouse.asm)
$020000-$227FFF  QL screen 0/1, system variables, then RAM (2080K; a 640K setting
                 for old software that misbehaves above 1 MB)
$22A570-$37FFFF  the eight microdrive images, QLay format, 174 930 bytes each
$210000-$2D7FFF  the stage: what the boot blocks load, before it moves to its place
$380000-$3BFFFF  screen conversion tables (mode 4 and 8, two dither phases, 64K each)
$3C0000-$3CFFFF  our hardware layer; its status block and the words Minerva uses at
                 the start ($3C00F8 the clock, $3C00FC pending interrupts, from
                 $3C0100 the entries Minerva jumps to); private variables at $3C7000
$3D0000-$3DFFFF  pristine copy of Minerva, and of Toolkit II after it
$3E0000-$3E7FFF  shadow of the QL screen; $3EC000 our stack before Minerva runs,
                 below it, and above it the shelf's first blocks (sh_head)
$3F2700/$3FA700  Mac screen buffers (alternate/main); $3FFD00 sound buffer
```

Minerva's RAM sizing is clamped to `$228000` by a patch. It probes only up
to there, so it never reaches the hardware layer, the Mac's screen, or the
ROM above 4MB. The "take the upper limit as gospel" reset flag stays free for
its QL use (the 128K mode).

## Components

### The disk and the loader
MacintoshQL starts from a SCSI disk, with no floppy: the usual setup is a
BlueSCSI with the disk image on its SD card.
[tools/mqlhd.py](../tools/mqlhd.py) makes the image, as
[cpm68kmac](https://github.com/ivanizag/cpm68kmac) does its bootable disks:

| Where | What |
|---|---|
| block 0 | driver descriptor map; `MQLBOOT!`, then the boot partition's first block and size, at `$60` |
| 1–63 | Apple partition map |
| `Apple_Driver` | [src/hdboot](../src/hdboot/hdboot.asm), cpm68kmac's boot driver in QMAC: the ROM loads and calls it, and it makes a read-only drive of the boot partition |
| `MQLBOOT` | our boot blocks, then the hardware layer and Minerva |
| `MacintoshQL_MDV` | the eight microdrives: a block saying which drives have a cartridge, then 344 blocks a drive |

The boot blocks have version byte `$44`, so the ROM runs them before
mounting anything. On a 4MB Plus it loads them at `$200000` (half of MemTop),
with its stack just below. They read what follows them, through the driver
the ROM booted with, to the stage at `$210000`. Then they mask interrupts and
jump to the first word read, the hardware layer's entry. They never return to
the Mac ROM. The hardware layer copies itself to `$3C0000`, where it runs,
and later puts Minerva at `$0`. From there on the SCSI disk is ours, through
our own 5380 driver.

### Our hardware layer
Code of our own, resident at the top of RAM, in QMAC like Minerva
([src/hal](../src/hal)). Its code is position independent (QMAC defaults to
PC-relative addressing). Its variables are at fixed addresses, `hal_base`
plus offsets from [src/inc/hal](../src/inc/hal), the way QDOS keeps its system
variables. The start of that block is a status block that tests and
debuggers read: the counters, and the record of any unexpected exception.
Nothing refers to a label by its absolute address. QLINK would put a run-time
relocation table over the start of the image, and `qlmake.py --pic` fails
the build on QMAC's warning 5F to keep it from happening.

- **Interrupts.** We own the vectors. VIA = level 1, SCC = level 2, the
  programmer's switch = level 4 (a monitor). VIA Timer 1 gives QDOS its
  **50 Hz** frame interrupt: 783 360 Hz / 50 = 15 667.2 counts, with the
  fraction spread over ticks. The 60.15 Hz VBL paces the screen refresh.
- **Splash screen.** As soon as it starts, the hardware layer draws what
  MacintoshQL is on the Mac's screen: the name, the version, a line on what
  it does, the repository's address ([src/hal/splash.asm](../src/hal/splash.asm)).
  The version is the Makefile's `VERSION`, `git describe` if not given and
  the tag in a release, which `tools/mkversion.py` writes to
  `src/inc/version` for the splash to include. The bars above and below
  the QL's screen are black. It
  stays while the microdrives are read and the tables built, about four
  seconds, until the QL's screen covers it; it is drawn within the QL's
  256 lines for that. The characters are the QL's: `tools/mkfont.py` copies
  Minerva's primary font (`tb/f0.asm`) into `src/hal/font.asm`, since
  Minerva isn't running yet. A version number goes there once there is a
  release build.
- **Screen.** Every 16-bit QL screen word becomes one Mac byte: mode 4 gives
  8 pixels, mode 8 gives 4 pixels at double width. A 64K lookup table per
  mode and per dither phase does the conversion,
  `move.w (a0)+,d0 / move.b (a1,d0.w),(a2)+`, about 26 cycles a word. The
  colours become 2×2 dither levels: in mode 4 black, red 25%, green 50%,
  white; in mode 8 the level is 2G+R+B.
  The keypad's 6 cycles through that and four maps with no dither, each of
  the two greys black or white: red and green in mode 4; in mode 8 level 1
  (blue, red) and level 2 (magenta, green), level 3 always white. A map's
  table serves even and odd lines alike, so it is built, when the screen
  in that mode first shows it, in the place of the odd lines' dither table,
  which is built again when the greys come back. Memory has no room for
  all of them: the microdrive images reach up to the tables. Mode 8 builds
  16 green rows and copies the rest (the flash bits don't change a grey),
  so its tables come at once; a mode 4 table holds the VBL about 0.2 s.
  The QL's 256 lines sit **centred**, 1:1, with 43 blank lines above and
  below (room for a status line later). With no MMU, writes can't be
  trapped. Changes are found two ways: the patched Minerva screen driver
  marks dirty rows, and a background scan compares a band of lines against
  a shadow copy at each VBL, for programs that write to `$20000` directly.
  The band size is tunable (32 lines costs about 15% of the CPU and covers
  the whole screen about 7 times a second).
- **Keyboard.** The Plus keyboard protocol over the VIA shift register
  (Model Number, then Inquiry over and over, Instant after the keypad's
  `$79` prefix), driven by the shift register interrupt, with a watchdog
  that starts over with Model Number. It reports releases too, so we keep
  the QL's key matrix for `KEYROW`, and queue key presses, as the Mac key
  code and the Mac modifiers held, for the IPC's read-keyboard command.
  - `KEYROW` is **positional**: each Mac key is the QL key in its place,
    whatever its keycap says, so games' keys stay where they were.
  - What a key **types** is what its keycap says, in one of five layouts:
    the United States, British, Spanish, German and French keyboards of the
    Plus, chosen on the disk (`mqlhd.py keyboard`). They were taken from
    each country's System 6 (its `KCHR`, with the `itlk` remapping for the
    Plus keyboard, kind 11) by [tools/kchr.py](../tools/kchr.py) into
    [keyboards](../keyboards), and made into tables by
    [tools/mkkeys.py](../tools/mkkeys.py), mapped to the QL's character set.
    Shift and Caps Lock work as on the Mac. Option types the layout's
    third character on the key if it has one (@ on the Spanish G), and is
    ALT on the others; Command is CTRL. Dead keys put their accent on the
    next letter. What the QL has no character for is left out.
  - The keys that aren't characters go to Minerva's own encoder as QL keys:
    the arrows, TAB, ENTER, space, Backspace → CTRL+←, Clear → ESC, keypad
    1–5 → F1–F5 (the keypad's 6 is the colour map). Caps Lock, a locking key, toggles the QL's caps on each
    transition. The keypad's other keys type their characters; its +, *, /
    and = come from the keyboard as arrows with Shift around them, and an
    arrow within a tick of Shift going down is taken as one of them.
  - The keypad's **0 shows a diagram of the keyboard** over the QL's screen,
    Key Caps style ([src/hal/kcaps.asm](../src/hal/kcaps.asm)): what each key
    types, in Minerva's fonts, with the layers of Shift, Caps Lock and
    Option as they are held. Characters typed with Option are inverted, dead
    keys underlined. While it is shown, keys other than the modifiers do
    nothing; 0 again puts the QL's screen back.
- **Sound.** QL `BEEP` (pitch, pitch 2, interval, duration, step, wrap,
  randomness, fuzziness) generated as a square wave into the Mac's sound
  buffer (the high bytes of 370 words) at each VBL.
- **Clock.** The QL's clock is a longword of ours, set from the Mac's RTC
  chip (read through the VIA) at the start and moved on at each one-second
  interrupt by what the chip moved on, so seconds missed while interrupts
  are masked are made up. It can't live at `$18000`: on the QL `$18002` and
  `$18003` are write-only registers, and Minerva's writes to them would land
  on the clock.
- **Serial.** SER1/SER2 on the SCC's modem and printer ports.
- **Interrupts masked.** Some games run in supervisor mode at `$2700` and
  read the keyboard through MT.IPCOM. On a QL the screen shows all the same;
  here the screen, the sound and the Mac's keyboard come with the VIA's
  interrupts. So when the IPC is called with interrupts masked, it polls the
  VIA first (`hal_poll`), leaving what is for Minerva pending in our byte.
  A program that masks interrupts and never calls the IPC shows nothing.
- **Two screens.** F3/F4, or `CALL 390` with bit 7, put Minerva's system
  variables at `$30000`. Our reset works out where they go from the reset
  flags, as Minerva does, keeps that in `hv_sv` for everything of ours that
  reads them, and clears them first: Minerva's first trap reads them before
  it does, and there our old slave block table would give it `$ffffffff`.
- **SCSI.** A polled NCR 5380 driver ([src/hal/scsi.asm](../src/hal/scsi.asm)):
  arbitration and selection, the command, status and messages by hand, and
  the data through the pseudo DMA addresses, blind within a block once the
  chip asks for it, as Apple's SCSI Manager does on the Plus. READ(10) and
  WRITE(10), three tries, a bus reset if a target stops answering.
- **Later:** the mouse.

### Toolkit II

`mqlhd.py new --toolkit ROM` puts a 16K ROM after Minerva, padded to
`$C000`, and the hardware layer copies the two to address zero at each reset
as one. Minerva's scan of the ROM port finds it there, as on a QL with the
cartridge in, and links in its keywords. It is plain RAM, as Minerva is.
Toolkit II 2.36, from Marcel Kilgus, is the ROM version without the network
code (the QL's network has no hardware here). `tools/getsoft.py toolkit`
downloads it, checking its SHA-256.

With it, some programs read their files differently: Toolkit II's LRUN loads
only files of type 0, and a few zips have BASIC programs marked otherwise,
which `getsoft.py` puts right; its OPEN takes a third parameter Minerva's
ignored (Wordwise has one, changed by its line in the list).

### The pointer environment

Loaded by the programs that want it, not at boot: it changes how every
program's windows behave, and some of the older ones mind. `getsoft.py`'s
`pe` option puts `ptr_gen` 2.06 and `wman` 2.08 (a row of Dilwyn Jones's
table, for Minerva) on the cartridge, and LRESPRs them in lines 1 and 2 of
its boot. `hot_rext` is left out: hotkeys, which nothing here needs, and
13K that some cartridges have not to spare. It is downloaded into the cache
as Toolkit II is.

### The mouse

The Mac's mouse is a QIMI, the QL mouse interface the pointer environment's
ptr_gen drives by itself (`ee/ptr/gen_asm` in the SMSQ/E sources), in
[src/hal/mouse.asm](../src/hal/mouse.asm). ptr_gen takes a QIMI to be there if
the word at `$1BF9C` is not zero (on a QL without one it reads the clock,
which ptr_gen has just set to zero), reads the buttons there at each poll,
bit 5 HIT and bit 4 DO, 0 while pressed, and counts a step of the pointer
at each external interrupt, from `$1BFBC`: bit 2 a step in x, bit 4 to the
right, bit 5 a step in y, bit 0 up. Those are plain RAM here, with the
buttons in them from the start. Programs that know nothing of a QIMI never
look there.

The edges of the Mac mouse's X1 and Y1 interrupt on level 2, through the
carrier detect inputs of the SCC's two channels; the handler reads RR0,
then X2 or Y2 on the VIA's port B, which give the direction, then resets
the external status, and adds the step to those waiting. A QIMI's
interrupt is acknowledged by a read of `$1BFBE`, which RAM doesn't notice,
so the steps go to Minerva at each frame instead, before the frame
interrupt, up to 32 of them: for each, the step goes in `$1BFBC`, the
external bit up in `hal_intr`, and Minerva's level 2 entry is called with a
frame for its `rte` to come back by. Its `exint` runs the external interrupt
list, ptr_gen's server in it, and clears the bit (`02-int2.diff`). The
button is HIT, or DO with Option held.

### Minerva patches
Minerva's QL-specific hardware access all goes through `inc/pc` (ZX8302)
and `inc/mc` (`mc_stat`). Every file that uses them is listed below:

| Area | Files | Change |
|---|---|---|
| Reset, RAM test | `ss/ramt.asm`, `ss/init.asm` | RAM top clamped to `$228000`, so the reset flags keep their QL meaning (SuperBASIC compares them after F1/F2 and resets when they differ); the random seed from our clock. `ss/init.asm`'s ZX8302 writes land in RAM, harmlessly |
| Level-2 interrupt | `ss/int2.asm` | Pending interrupts read from our byte, not `pc_intr` (plain RAM, which Minerva's clearing writes would fill). Our VIA Timer 1 handler raises the frame bit and goes on into `ss_int2` with the processor's frame |
| IPC | `ip/int.asm` | `ip_rdwr` jumps to our IPC emulation, which talks the 8049's bit protocol, so every caller (`MT.IPCOM` included) gets what a real IPC answers. Keys are queued on our side and read by Minerva's own `ip_kbrd` |
| Keyboard | `ip/kbrd.asm` | `ip_kbrd` calls our encoder, which makes a key a character of the layout, or a QL key for the encoder installed (`sx_kbenc`), which it then calls |
| Serial | `ss/iser.asm`, `od/ser.asm`, `mt/baud.asm` | SCC |
| Microdrives | `md/read.asm`, `md/write.asm`, `md/formt.asm` | Replaced whole (`minerva/replace`): jumps to our tape primitives, see below. The gap interrupt is cleared in our byte (`ss/int2.asm`) |
| Network | `nd/phys.asm`, `od/net.asm` | Removed |
| Display mode | `mt/dmode.asm` | Writes land in RAM; our VBL code reads `$18063` |
| Clock | `mt/rclck.asm` | Reads and sets our clock longword |
| Reset | `ss/base.asm` | The `reset` instruction at 390 would reset the VIA and bring the Mac ROM back at 0: it jumps to our reset entry, which puts a pristine Minerva back and re-enters it with `d1` |

`ss_int2` finds the system variables by computing `a7 & $8000`, so our
handlers stay on QDOS's supervisor stack. In our copy of the vector table,
autovector 1 points at our VIA handler and autovector 2 at our SCC handler.
QL programs never write vectors, which are in ROM on a QL.

Our patches are unified diffs in [minerva/patches](../minerva/patches),
applied to a copy of the pinned upstream sources at build time. Upstream
stays untouched, and `./dmake verify-minerva` still rebuilds the release.

### Microdrives backed by RAM
The directory driver (`dd/`) and `md_serve`, the server that runs as
sectors pass under the head, stay as they are. They keep the map, medium
names and slave blocks. Only the tape primitives (`md_sectr`, `md_read`,
`md_verin`, `md_write`, `md_formt`) are replaced
([src/hal/mdv.asm](../src/hal/mdv.asm)). They work on an image in RAM, in the
QLay `.mdv` format MAME also reads: 255 slots of 686 bytes, each with its
preambles, header, block and checksums as on tape. Each drive's head is a
slot number, plus whether it sits between a header and its block. While
Minerva has gap interrupts enabled (`sv_pcint`), VIA timer 2 gives one every
10 ms, a sector each, so a revolution takes 2.5 seconds instead of seven. It
can't be much faster: Minerva runs a drive down after 13 idle gaps, and its
scatter load of files over 4K only reads once a retry, at the next scheduler
tick, finds the drive still running (at 2 ms it never did).
All eight drives have a place; a drive whose tape has no sectors is a drive
with no cartridge. FORMAT writes a whole tape at once: sector 0 (the map),
then 253 down to 1, and one empty slot for the splice.

The images live in the disk's `MacintoshQL_MDV` partition. The hardware
layer finds it at the start (the first disk, ID 0 to 6, with one in its
partition map) and reads the drives that have a cartridge into their places.
Then it writes through: each sector Minerva writes goes to the disk at once,
the two or three blocks it lies on, a few milliseconds; FORMAT writes the
whole image and marks the drive as having a cartridge. Nothing waits in RAM,
so a reset or switching off loses nothing.

#### The shelf

The partition is a shelf of cartridges, 16 places unless `mqlhd.py new
--shelf N` says otherwise, and the eight drives hold places of it. Its first
9 blocks say what is where: `MQLMDV02`, the number of places, a byte a
drive (its place plus one, or 0), and from byte 512 an entry of 16 bytes a
place, the medium name, whether the place has a cartridge, and whether
the QL has written to it since `mqlhd.py` put it there. Then 344
blocks a place, its QLay image. The hardware layer keeps the 9 blocks in RAM
(`sh_head`), reads each drive's place at the start, and writes each sector
through to the place of its drive; a FORMAT in an empty drive takes a free
place. The first write to a place sets its changed byte and writes that
entry's block too, once; it is how the PC knows which cartridges have work
to take back. With no free place, a FORMAT in an empty drive stays in RAM,
and the overlay shows the drive's medium name with `unsaved`. A disk with
no shelf gets one at the start, empty.

The keypad's 7 shows the drives and the shelf over the QL's screen
([src/hal/drives.asm](../src/hal/drives.asm)), while the QL goes on running
under it; keys go to it and not to the QL. Putting a cartridge in a drive
reads its place into the drive's image (`hal_mdput`), and Minerva sees a new
medium as it would after a swap on a real QL. A drive that is running
(`sv_mdrun`) is not changed. The keypad's 1 to 4, F1 to F4, restart the QL
(`hal_reset`, Minerva's reset type in `d1`) with the flags the key would
leave at the start screen and the bit that skips it, so Minerva goes on to
`mdv1_boot`; not while a drive runs, as a sector could be cut half written.
The cartridges are the hardware layer's, and stay in the drives. A whole drawing of it takes the time of eight
frames, the characters drawn a pixel row at a time; a move draws only the
two rows that change, and a scroll only the shelf, so that keys repeating
are not lost.

#### On the PC

On the PC, `mqlhd.py put DISK N SOURCE` puts a cartridge in drive N: a QLay
`.mdv`, a zip made on QDOS (its files on a new cartridge, with the QDOS
headers that executables need), a directory of files, or `blank:NAME`.
Without a `boot` file and with only one program, it adds a `boot` that
starts it, so it runs at F1/F2 like a cartridge in mdv1 of a real QL.
`add` puts cartridges only on the shelf, `insert` and `eject` move them
between the shelf and the drives, `get` takes a copy as a `.mdv`, and `list`
shows the drives and the shelf, the cartridges the QL wrote to marked
`changed`. `extract` writes a cartridge's files into a new directory, a
file of type 1 or more with the Q-emulator header (`]!QDOS File Header`)
that the directory source reads back, so that the QL's work comes back as
files and goes on again as a cartridge. `remove` refuses a changed
cartridge without `--force`. Files are laid on a new cartridge 12 slots
apart, as FORMAT and the QL's own SAVE do: one after another, the scatter
load of a file over 8K missed the next block and waited a revolution for
each.
`MDV="1=game.zip 2=blank:Data" ./dmake` builds the disk with them.

## Building

`./dmake` runs `make` in the build container
([docker/Dockerfile](../docker/Dockerfile)). Minerva is built with the tools
it was written for: Quanta's **QMAC** 1.06 and **QLINK**, QDOS programs
run in **sQLux** with no window. QMake is replaced by
[tools/qlmake.py](../tools/qlmake.py), which reads `ROM/link` and the `cct`
files and does three things:
- assembles the sources in sQLux runs side by side, one a processor, each
  with its share, the biggest sources first (`EW dev8_QMAC,#3;...`, with
  each run's report going to its log file): QMAC takes about a second a
  source, and one sQLux keeps one processor busy;
- concatenates the libraries on the host;
- links in a second run.

QMAC and QLINK are freeware for non-commercial use. They are downloaded
when the image is built, checked against a SHA-256, and kept out of the
repository. [tools/qdoszip.py](../tools/qdoszip.py) unpacks them with their
QDOS headers (the data space of a job), which a plain unzip loses.

`./dmake verify-minerva` rebuilds the unmodified 1.98j4 and compares it
with the released `Minerva_1.98j4.bin`. They are identical. Its 201
sources take about 12 seconds with 24 processors and under a minute with
the 4 of GitHub's runners, against 3½ minutes in a single run. Assembling
only the sources that changed is a later improvement.

Things learnt on the way:
- sQLux needs `SDL_RENDER_DRIVER=software` to run on SDL's dummy video
  driver.
- QMAC writes its object files as type 2. On a host folder, sQLux keeps
  that type as a Q-emulator header in front of the file, which must be
  removed before concatenating libraries.
- QMAC and QLINK wait for a key when they find errors. qlmake watches the
  log and stops sQLux as soon as it reports errors.
- QLINK's `OFFSET` links at an address other than 0. QMAC's default is
  PC-relative, so code assembles position independent unless asked
  otherwise.

## Testing

Go tests import izmac as a package (`replace ../izmac`), in
[tests](../tests): `go test ./tests/` after `./dmake`. They take the Plus ROM
from `MACPLUS_ROM` or `~/.cache/macql/macplus.rom`, downloading it there the
first time. Its CPU is cycle
exact, but it doesn't model the bus contention of video and sound, so the
timings it gives are optimistic. Keep margins.

1. **Our hardware layer, without Minerva.**
   - Screen converter: compare the Mac buffer with a Go version of the
     conversion.
   - 50 Hz tick: over N frames, expect 50/60.15 per frame, with no drift.
   - Keyboard: `PutKey` sequences checked against the matrix image and the
     key queue.
   - RTC mailbox: with `-starttime`.
   - SCSI: what the QL writes, read back from the disk image file.
   - Sound buffer contents.
2. **Minerva boots.** F1/F2 screen, then SuperBASIC. Checks on the system
   variables and on the QL screen memory, read as text with Minerva's own
   font.
3. **QL programs.** SuperBASIC typed in, reporting through `SER1`, which
   goes out of the SCC modem port to izmac's capture. The same programs run
   on sQLux or a real QL for comparison.
4. **Real software.** `tests/software_test.go` starts each cartridge that
   `tools/getsoft.py survey DIR` made (`MQL_SOFTWARE=DIR/list.txt`), checks
   that nothing goes wrong underneath, and saves screenshots 15 and 60
   seconds after F1, and 10 seconds after Space and after ENTER
   (`MQL_SHOTS`), which were looked at, one by one, to say what
   works in `tools/library.txt`. Occasional runs on a real Plus.

izmac pull requests expected:
- `Poke`/`LoadAt` and `SetPC`/registers, for tests that skip the disk;
- a PC breakpoint and step hook, and CPU traces that use symbols (from QLINK
  maps);
- the serial output readable from the Go API.

Bus contention will not be modelled.

## Compatibility to expect

- **Works:** programs that use traps and vectors, programs that read system
  variables at `$28000` (or `$30000` with two screens), programs that write the screen directly (caught by
  the background scan), and programs that write `$18063` directly.
- **Doesn't work:** direct IPC or microdrive hardware access (copy
  protection, some loaders), and floppies: the Plus's GCR drive can't read
  the QL's MFM disks, and MacintoshQL doesn't use the floppy drive at all.
- **Risky:**
  - Null-pointer writes, harmless on a QL, land in our in-RAM ROM. The
    vector page is checked every frame and restored from the pristine copy.
  - Flags kept in address bits 20–23.
  - Timing loops: the Plus is roughly twice as fast.

## Phases

1. ✅ Toolchain: build container, unmodified Minerva rebuilt byte for byte.
2. ✅ Bare metal on izmac: boot blocks, takeover, vectors, the Mac screen,
   the 50 Hz timer; the Go test harness (`go test ./tests/`); izmac
   [#55](https://github.com/ivanizag/izmac/pull/55) (LoadAt, StartAt, step
   hook).
3. ✅ Minerva boots to the F1/F2 screen: the IPC emulated at its bit
   protocol, the frame interrupt, the clock from the RTC chip, the screen
   converted with a dithered table per mode and line parity.
4. ✅ Keyboard → SuperBASIC; KEYROW, RTC, BEEP. Then the keyboard layouts
   of five countries, and the keycaps diagram.
5. ✅ Microdrive images in RAM, written through to the SCSI disk; the QL
   starts from SCSI with no floppy; cartridges made on the PC.
6. ✅ Real software: the shelf of cartridges and the keypad's 7 to change
   them; Toolkit II in the ROM port; the pointer environment on the
   cartridges of the programs that want it; the library of 175 programs that
   work, out of 295 tried, and what keeps the others out
   (`tools/library.txt`).

### ToDo, later

- **Serial:** SER1/SER2 on the SCC's modem and printer ports, interrupt
  driven, into Minerva's queues, `BAUD` included. Minerva's `ss_wser` waits
  on bit 7 of `pc_intr`, which on the Mac is plain RAM: it needs the same
  treatment as the other interrupts. izmac's serial capture would then give
  the tests a channel better than POKEs.
- **Protection of the ROM area:** no MMU, so check the vector page every
  frame and restore it from the pristine copy; a checksum of the rest of
  Minerva in the status block, to see when a program writes over it.
- **The mouse's speed on a real Plus:** ptr_gen accelerates by the steps
  that come in a poll, and a Mac mouse's step need not be a QIMI mouse's;
  to be tried by hand, and scaled in mouse.asm if it feels wrong. And later,
  if wanted, the pointer environment loaded at boot, for everything, rather
  than by the programs that want it.
- **Supercharge:** programs compiled with it halt with "bad parameter" at
  their first WINDOW or OPEN; to be looked at, whether it is Minerva's or
  ours.
- **Mouse:** a QIMI for the pointer environment: see "The mouse" above.

## Sources

- Minerva: <https://github.com/SinclairQL/Minerva> (GPL v2), pinned as
  `third_party/minerva`.
- sQLux: <https://github.com/SinclairQL/sQLux>, and its QIMI, `qimi.c`.
- SMSQ/E: <https://github.com/SinclairQL/SMSQE>, the pointer environment's
  `ee/ptr/gen_asm`.
- QMAC, QLINK and their manuals:
  <https://www.sinclairql.net/djw/asm/index.html>, mirror of
  <https://dilwyn.theqlforum.com/asm/index.html>.
- *Inside Macintosh* III, chapter 2, and the *Guide to the Macintosh Family
  Hardware*.
- cpm68kmac: <https://github.com/ivanizag/cpm68kmac>, the boot path and the
  izmac test patterns.
- The keyboard layouts: Apple's System 6 for each country, from the
  archive.org items `all-mac-os-system-6-disk-images` (US 6.0.7, British
  and Spanish 6.0.5) and `apple-mac-os-6-italiano-raccolta-di-mrgass`
  (German 6.0.5, French 6.0.4). Only what we took from them is here, in
  [keyboards](../keyboards).
