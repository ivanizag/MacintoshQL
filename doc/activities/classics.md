# The classics disk

[Back to the activities](README.md)

The QL kept its programs on Microdrives: two little drives built into its
case, which took cartridges of an endless loop of tape, about a hundred
kilobytes each. A program came on a cartridge, and you started it by putting
the cartridge in the first drive, `mdv1_`, and switching on or pressing
reset: the QL ran the program called `BOOT` on it by itself.

The classics disk has seventeen well known QL programs on eighteen
cartridges, with a catalogue and eight blank cartridges, all kept on the
Plus's disk. A drives overlay plays the part of the hands: it shows the
eight drives and the shelf of cartridges, and puts a cartridge from one into
the other. This page shows how; the page of each program starts from here.

## What you need

**`macql-classics.hda`**, from the
[latest release](https://github.com/ivanizag/MacintoshQL/releases), copied to
the BlueSCSI as in [First steps](first-steps.md), with the keyboard set the
same way if yours is not the US one.

## The catalogue

1. **Switch the Plus on, press the keypad's 6 four times, and press F1**, the
   keypad's 1, once Minerva's start screen is up.

   Four presses of the 6 make red and green both white, so that the text of
   the catalogue is readable: see [The colour maps](colour-maps.md). The
   catalogue's cartridge is already in `mdv1_`, and F1 starts the QL, which
   runs its `BOOT`.

   ![The catalogue](images/classics/catalogue.png)

   It lists the programs by their place on the shelf. Two of them, Assault
   and Speed, are started with F4 rather than F1, one of Minerva's other
   starts.

## The drives

2. **Press the keypad's 7.** The drives overlay comes up over the QL, which
   goes on running underneath.

   ![The drives and the shelf](images/classics/drives.png)

   On the left are the eight drives, `mdv1_` to `mdv8_`, and what is in each;
   on the right is the shelf, with the drive each cartridge is in. The bar
   at the bottom has the keys: Up and Down choose, Tab goes from the drives
   to the shelf and back, a number from 1 to 8 puts the chosen cartridge in
   that drive, and Del takes it out.

3. **Press Tab, Down five times to QLGames, and 1.**

   ![Choosing QLGames for mdv1_](images/classics/choosing.gif)

   QLGames goes into `mdv1_`, and the catalogue comes out of it. The overlay
   remembers where it was: the next time it comes up, it is still on the
   shelf, at QLGames.

4. **Press the keypad's 7** to take the overlay away.

## Start a program

5. **Type `lrun mdv1_boot`, and press Return** for ENTER.

   ```basic
   lrun mdv1_boot
   ```

   ![The games cartridge](images/classics/qlgames.png)

   `LRUN` loads a SuperBASIC program and runs it: the `BOOT` of the
   cartridge, as switching on would. The pages of the programs do it the
   other way, by putting the cartridge in `mdv1_` at Minerva's start screen
   and pressing F1 (or F4).

## The blank cartridges

The last eight places of the shelf, Blank1 to Blank8, are empty cartridges
for the programs to save to. The pages of Quill, Archive, Abacus and Easel
put Blank1 in `mdv2_` next to the program. What is saved stays on the Plus's
disk when it is switched off.

## What next

Each program of the disk has its page: [Quill](quill.md) to write a letter,
or [Rock-Fall](rockfall.md) to dig for diamonds. They are all on the
[list of activities](README.md).
