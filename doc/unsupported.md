# Known unsupported software

[Back to the README](../README.md)

Most QL software runs on MacintoshQL unchanged. Some does not, and
[tools/library.txt](../tools/library.txt) gives the reason for each one of
the library that fails, as the survey of `tests/software_test.go` finds it.
This page goes deeper into the cases whose cause is known and lies in a
difference between the QL and the Macintosh Plus that MacintoshQL cannot
hide.

## Writes to the ROM

On a QL, the first 48K of the address space, `$0` to `$BFFF`, is Minerva's
ROM, and the next 16K the ROM port. A program that writes there by mistake
loses the write and goes on; many did, and nobody noticed.

The Plus has its own ROM, at `$400000`, and no way to make RAM read-only: it
has no memory management. MacintoshQL runs Minerva from RAM at `$0`, where
QL software expects it (see [DESIGN.md](DESIGN.md)). A stray write there
changes Minerva: its exception vectors, the trap vectors among them, or its
code. What happens next depends on what was hit, but it is usually a crash
the next time the program calls the system.

There is no general cure. The writes cannot be stopped, and putting things
back afterwards would come too late: the program calls the system right
after. A program with this fault has to be patched.

### Sector X

Sector X, a shooting game by H. Spierling from 1990, starts, shows its title
and its GET READY, and then stops: nothing moves again, whatever the keys.

Each of the three ships of the player's squadron keeps the screen address
where it was last drawn, to erase it before drawing it again. Before a ship
is first drawn that address is 0, and the game erases the three ships first
anyway: its erase routine writes 20 lines of 10 bytes, 128 bytes apart, from
address 0, `$0` to `$989`. On a QL that is ROM. On MacintoshQL the writes
clear, among other things, the vectors of TRAP #0 and TRAP #1, and the next
TRAP #1 of the game, an IPC command for its sound, jumps to address 0. From
there the processor runs the exception vectors as code: each is an
exception, whose handler returns to the same place, for ever. The screen
stays as it was, at GET READY.

The game was checked by running it on izmac with a step hook: watching the
writes to the vectors found the erase routine (`$220C3E` with the game
loaded where `RESPR` put it on the classics disk) and its three callers.
With the three addresses changed, as they were read, to plain RAM away from
Minerva, the game plays: the planet's surface, the squadron and the enemies.

It is marked as not working in the library, and is not on the classics
disk.
