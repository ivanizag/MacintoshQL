# First steps: SuperBASIC on a Macintosh Plus

[Back to the activities](README.md)

The Sinclair QL came out in 1984, the same year as the Macintosh. Inside,
the two were close: the Macintosh had a Motorola 68000, and the QL a 68008,
the same processor on an eight bit bus. Outside, they were as different as
two computers of that year could be. The QL had no mouse, no icons and no
windows to drag: switched on, it asked one question, monitor or television,
and then waited in **SuperBASIC**, a BASIC with procedures, long names and
loops that end with the name of their variable. Its operating system, QDOS,
did more than it let on, running several programs at once in windows of the
screen.

MacintoshQL makes a Macintosh Plus with 4MB start as a QL, with Minerva, a
later and improved version of the QL's ROM. This page switches it on, turns
the colours into black and white the reader can read, and types, runs and
changes a program in SuperBASIC.

## What you need

**`macql-basic.hda`**, from the
[latest release](https://github.com/ivanizag/MacintoshQL/releases): Minerva
and Toolkit II, with empty drives.

### On a Macintosh Plus

Copy `macql-basic.hda` to the SD card of a
[BlueSCSI](https://bluescsi.com/) as `HD00_512.hda`, the disk at SCSI ID 0,
and plug the BlueSCSI into the SCSI port at the back of the Plus. The Plus
needs 4MB of memory. Take any floppy out of its drive.

The disk is set for the US keyboard. For the keyboard of another country,
change it with `mqlhd.py`, which is in the release too, before copying:

```bash
python3 mqlhd.py keyboard macql-basic.hda uk
```

The layouts are `us`, `uk`, `es`, `de` and `fr`.

## Switch it on

1. **Switch the Plus on.** For about half a minute the screen is grey: the
   ROM of the Plus is testing its 4MB. Then the happy Mac, for a moment,
   while it reads the disk, and MacintoshQL's splash screen, with its
   version. Then the QL starts, and Minerva shows its start screen. The
   recording is faster than the real thing: the grey screen lasts much
   longer.

   ![Switching on](images/first-steps/switching-on.gif)

   The QL's screen is as wide as the Plus's, 512 dots, and 256 lines tall
   of its 342, so it sits in the middle with black bars above and below.
   Minerva's start screen says how much memory it found, 2080K, and the date
   and time from the clock of the Plus, and which keys do what. The line at
   the top is Toolkit II, the QL's best known extension of SuperBASIC, sold
   on a ROM cartridge for the QL's ROM port; the disk has it in its place.

2. **Look at the text.** Most of it can barely be read.

   ![Minerva's start screen in greys](images/first-steps/start-greys.png)

   The QL has colour, and the Plus has black and white. MacintoshQL starts
   by showing the colours as patterns of dots, greys, which keep a picture
   recognisable, but text in a colour other than white becomes a blur.

3. **Press the 6 of the keypad three times.** The text is sharp.

   ![Minerva's start screen in black and white](images/first-steps/start.png)

   Each press of the 6 changes how the colours become black and white; three
   presses make red black and green white, which suits SuperBASIC. The
   Minerva logo, drawn in red, has gone black. [The colour
   maps](colour-maps.md) has them all.

## SuperBASIC

4. **Press F1, the 1 of the keypad.** F1 is for a monitor, F2 for a
   television. The screen is SuperBASIC's: three windows.

   ![SuperBASIC's windows](images/first-steps/basic.png)

   The window on the left is where SuperBASIC lists the program, the one on
   the right is where it prints and draws, and the strip at the bottom is
   where what is typed goes. On a QL the window on the right is red; with
   three presses of the 6, red is black.

5. **Type the program**, each line ended with Return, which is the QL's
   ENTER:

   ```basic
   10 input "What is your name? ";n$
   20 print "Hello, ";n$
   30 for r=5 to 45 step 5
   40 circle 48,50,r
   50 end for r
   ```

   Each line goes into the list on the left as it is entered, with its
   keywords in capitals.

   ![The program](images/first-steps/program.png)

   A line with a number is kept as part of the program; the numbers say in
   which order the lines go. SuperBASIC checks each one as it is entered and
   shows it back the way it understood it. The loop ends with `END FOR r`,
   naming its variable, where most BASICs of the time had `NEXT`.

6. **Type `run`**, and Return. The program asks for a name: type one, and
   Return.

   ![The program running](images/first-steps/running.gif)

   `CIRCLE` draws in the window's own scale, where its height is 100 whatever
   its size in dots: nine circles round the same centre, from radius 5 to 45.

## Change it

7. **Add a line and change another**, and run it again:

   ```basic
   5 cls
   30 for r=5 to 45 step 10
   run
   ```

   ![The program changed](images/first-steps/changed.png)

   A line typed with a number that is not in the program goes in its place
   by its number: `5` goes before `10`, which is why programs were numbered
   in tens. A line typed with a number that is already there takes its
   place. Line 5 clears the window before anything is printed, and line 30
   now goes in steps of 10: five circles.

## What next

[The colour maps](colour-maps.md) shows the five ways the keypad's 6 turns
the QL's colours into black and white, and which one suits what.
