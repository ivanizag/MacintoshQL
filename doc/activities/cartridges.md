# Your own cartridges, from the Internet

[Back to the activities](README.md)

The QL kept its programs on microdrive cartridges: a loop of tape in a
small plastic case, about 100K each, in the two drives at the front of the
machine. Software was sold on them, and the QL's own SuperBASIC programs
were saved on them. A cartridge with a file named `boot` in the first drive
started by itself when the QL was switched on.

The software of those years, and much written since, is still collected on
the Internet, most of it at [Dilwyn Jones's QL pages](https://www.sinclairql.net/):
as zip files of the program's files, or as images of whole cartridges. On
MacintoshQL the cartridges live on the Plus's disk, on a shelf, and
`mqlhd.py` is the script that puts them there. This page downloads two games
from there, puts them on a copy of the basic disk, and plays each on the
Plus: Gomuku, which starts by itself, and 2048, a SuperBASIC program run
with `LRUN`. Then it saves 2048 on a cartridge of its own, and takes that
back to the computer as files.

## What you need

**`macql-basic.hda`**, **`mqlhd.py`** and **`qdoszip.py`**, from the
[latest release](https://github.com/ivanizag/MacintoshQL/releases), in one
folder of a computer with Python 3 and a reader of SD cards. The disk has
Minerva and Toolkit II, with empty drives and eight blank cartridges on its
shelf. Run the commands below in that folder.

## Look at the disk

1. **List what is on the disk:**

   ```bash
   python3 mqlhd.py list macql-basic.hda
   ```

   ```
   keyboard us
   mdv1_ -
   mdv2_ -
   mdv3_ -
   mdv4_ -
   mdv5_ -
   mdv6_ -
   mdv7_ -
   mdv8_ -
   shelf, 16 places:
     #1   Blank1
     #2   Blank2
     #3   Blank3
     #4   Blank4
     #5   Blank5
     #6   Blank6
     #7   Blank7
     #8   Blank8
   ```

   The disk has the QL's eight drives, `mdv1_` to `mdv8_`, all empty, and a
   shelf of 16 places for cartridges, eight of them with blank ones. A QL
   had two drives and could add six more; on MacintoshQL all eight are
   there. Only the cartridges on the shelf can go into a drive, and the
   keypad's 7 shows both on the Plus.

## Download the programs

2. **Download Gomuku and 2048** from Dilwyn Jones's games, with a browser
   or with:

   ```bash
   curl -O https://www.sinclairql.net/djw/games/Gomuku.zip
   curl -O https://www.sinclairql.net/djw/games/2048.zip
   ```

3. **Look inside Gomuku's zip:**

   ```bash
   python3 mqlhd.py files Gomuku.zip
   ```

   ```
   Gomuku: no boot file, made one that starts GOMOKU_exe
   Gomuku
     GOMOKU_bas                             14097 type 0
     GOMOKU_exe                             42332 type 1 data 24576
     boot                                      27 type 0
   ```

   This is the cartridge the zip makes, named after it: its files, their
   sizes and their types. `GOMOKU_exe` is of type 1, a program to run with
   `EXEC`, with 24576 bytes of data space. A zip made on QDOS keeps that in
   the file's header, which the QL needs to run it and which a zip made
   elsewhere loses; `mqlhd.py` reads it. The zip has no `boot`, and has only
   one program, so the script makes a `boot` of one line that starts it:
   `EXEC_W mdv1_GOMOKU_exe`.

## Put them on the disk

4. **Put Gomuku in `mdv1_`:**

   ```bash
   python3 mqlhd.py put macql-basic.hda 1 Gomuku.zip
   ```

   ```
   Gomuku: no boot file, made one that starts GOMOKU_exe
   ```

   `put` makes a cartridge of the zip, puts it on the shelf and in the
   drive of that number.

5. **Add 2048 to the shelf:**

   ```bash
   python3 mqlhd.py add macql-basic.hda 2048.zip
   ```

   ```
   2048: no boot file; mdv1_ will not start anything by itself
   #10 2048
   ```

   2048 is a SuperBASIC program, `2048.bas` in the zip, with no program to
   `EXEC`: the script says it will not start by itself from `mdv1_`. On the
   cartridge the dot of its name is an underscore, as QDOS names files:
   `2048_bas`. `add` puts it on the shelf only, at place 10.

6. **List the disk again:**

   ```bash
   python3 mqlhd.py list macql-basic.hda
   ```

   ```
   keyboard us
   mdv1_ Gomuku (#9)
   mdv2_ -
   mdv3_ -
   mdv4_ -
   mdv5_ -
   mdv6_ -
   mdv7_ -
   mdv8_ -
   shelf, 16 places:
     #1   Blank1
     #2   Blank2
     #3   Blank3
     #4   Blank4
     #5   Blank5
     #6   Blank6
     #7   Blank7
     #8   Blank8
     #9   Gomuku  in mdv1_
     #10  2048
   ```

7. **Copy `macql-basic.hda` to the SD card** of a
   [BlueSCSI](https://bluescsi.com/) as `HD00_512.hda`, the disk at SCSI ID
   0, and plug the BlueSCSI into the SCSI port at the back of the Plus. The
   Plus needs 4MB of memory. Take any floppy out of its drive.

## Gomuku starts by itself

8. **Switch the Plus on, press the keypad's 6 four times** for the map of
   the text, **and press F1**, the keypad's 1, once Minerva's start screen
   shows.

   ![Gomuku starting](images/cartridges/booting.gif)

   Minerva finds `boot` in `mdv1_` and runs it, and Gomuku starts: its
   title, by Sergio Montoro, version 1.0 of 1990, and then its board, about
   fifteen seconds after F1. The recording is faster. The game is in
   Spanish: the computer, ORDENADOR, has played its first piece, and the
   box asks CASILLA A MOVER?, the square to move to.

9. **Type `d4` and press Return.**

   ![A move in Gomuku](images/cartridges/moved.png)

   Your piece goes on D4, row D, column 4, and the computer answers.

## 2048 with the drives

10. **Press the keypad's 7, Tab, Down nine times to 2048, and 1.**

    ![2048 in mdv1_](images/cartridges/drives.png)

    The drives and the shelf, as `mqlhd.py list` showed them on the
    computer. 2048 goes into `mdv1_`, and Gomuku back to the shelf. The
    disk keeps what the overlay changes: the next `mqlhd.py list` shows
    2048 in `mdv1_`.

11. **Press the keypad's 1**, F1.

    ![SuperBASIC again](images/cartridges/restarted.png)

    With the drives shown, the keypad's 1 restarts the QL as F1 does at
    Minerva's start screen, and the QL boots the cartridge in `mdv1_`. 2048
    has no `boot`, so this time the QL stops at SuperBASIC, with its
    windows empty.

12. **Type `lrun mdv1_2048_bas`, press Return, and play with the arrows.**

    ![2048](images/cartridges/playing.gif)

    `LRUN` loads the program from the cartridge and runs it. The arrows
    slide every tile to one side, two tiles of the same number that meet
    become one of their sum, and a new 2 or 4 appears after each move. The
    score counts the sums. 2048 is won with a tile of 2048. The program
    shades the tiles in colours; in the map of the text they are white, the
    numbers readable.

## Take your work back

13. **Press Command-Space**, the QL's CTRL-SPACE, which breaks into the
    program, **and type `wmon`**, Toolkit II's command that puts the
    windows back as they were at the start.

14. **Press the keypad's 7, Up nine times to Blank1, 2, and the keypad's 7
    again.** Blank1 is in `mdv2_`. **Then type:**

    ```
    format mdv2_Games
    save mdv2_2048_bas
    ```

    ![2048 saved](images/cartridges/saved.png)

    `FORMAT` gives the cartridge in `mdv2_` a name, Games, and says how
    many of its sectors are good, here all 254. `SAVE` writes the program
    in memory to it. What the QL writes goes to the disk at once: switching
    off loses none of it.

15. **Press the keypad's 7.**

    ![Games changed](images/cartridges/changed.png)

    The shelf says `changed` by Games: the QL has written to it since it
    was put on the disk. A cartridge put on the shelf from the computer
    starts without the mark.

16. **Switch the Plus off, put the SD card in the computer, and list the
    disk** (on the card, or copied back to the folder):

    ```bash
    python3 mqlhd.py list macql-basic.hda
    ```

    ```
    keyboard us
    mdv1_ 2048 (#10)
    mdv2_ Games (#1)
    mdv3_ -
    mdv4_ -
    mdv5_ -
    mdv6_ -
    mdv7_ -
    mdv8_ -
    shelf, 16 places:
      #1   Games  in mdv2_  changed
      #2   Blank2
      #3   Blank3
      #4   Blank4
      #5   Blank5
      #6   Blank6
      #7   Blank7
      #8   Blank8
      #9   Gomuku
      #10  2048  in mdv1_
    ```

    The cartridges marked `changed` are the ones with work to take back.

17. **Extract Games:**

    ```bash
    python3 mqlhd.py extract macql-basic.hda Games
    ```

    ```
    Games into Games
      2048_bas                                2983
    ```

    Its files are in a new folder, `Games`, each as it is on the
    cartridge: `2048_bas` is the program as text, to read or change with
    any editor. A program to `EXEC`, of type 1, would have a header of 30
    bytes in front, the Q-emulator's, which keeps its type and data space.
    The folder is a cartridge again for `put` and `add`, as the zips were.

## Other things the script does

Each with the disk switched off, out of the Plus:

```bash
python3 mqlhd.py insert macql-basic.hda 2 Blank1        # a cartridge of the shelf into mdv2_
python3 mqlhd.py eject macql-basic.hda 2                # mdv2_ empty, its cartridge on the shelf
python3 mqlhd.py add macql-basic.hda blank:Letters      # a new blank cartridge, named Letters
python3 mqlhd.py add macql-basic.hda Game.mdv           # an image of a whole cartridge
python3 mqlhd.py files macql-basic.hda Letters         # the files of a cartridge on the shelf
python3 mqlhd.py get macql-basic.hda Letters letters.mdv  # a copy of a cartridge, as an image
python3 mqlhd.py remove macql-basic.hda 2048            # a cartridge off the shelf, for good
```

A cartridge is named by its name on the shelf, or by its place, as `#10`.
A folder of files can be a cartridge too, as a zip is. The images of whole
cartridges, `.mdv`, are the ones of the QLay emulator, which many
collections use. `get` is how a cartridge the QL wrote on comes back to the
computer whole, to keep or to give to an emulator. `remove` refuses a
cartridge marked `changed`, unless told `--force`. `python3 mqlhd.py -h`
lists them all.

A cartridge formatted in an empty drive takes a free place on the shelf.
With none free, it stays in the Plus's memory only, and the keypad's 7
shows it in its drive as `unsaved`: it is lost when the Plus is switched
off. Remove a cartridge from the shelf with `mqlhd.py` to make room.

## What next

Most of the programs at Dilwyn Jones's pages go onto a cartridge this way.
Some need more: a program for the pointer environment wants it loaded first,
and some want more room than a cartridge has. The classics disk has
seventeen well known ones already on its shelf: see
[the classics disk](classics.md), or back to [the activities](README.md).
