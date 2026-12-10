# Minesweeper with the mouse

[Back to the activities](README.md)

The QL had no mouse in the box. Its owners added one later, through
interfaces such as the QIMI, and with it came the pointer environment:
windows that overlap, with buttons and menus, worked with the pointer as
much as with the keys. Its two mouse buttons are HIT, the left one, and DO,
the right one, which SPACE and ENTER stand in for from the keyboard.

MacintoshQL makes the Plus's mouse a QIMI. Its one button is HIT; with
Option held down it is DO. Mines, a QL version of the Minesweeper of the PC,
signed F.D., uses both: this page opens a corner of its minefield with a
click, finds a mine by reasoning and marks it with an Option-click.

## What you need

**`macql-classics.hda`**, as in [The classics disk](classics.md).

## Start

1. **Switch the Plus on, press the keypad's 6 four times, and put Mines in
   `mdv1_`**: the keypad's 7, Tab, Down fourteen times to Mines, 1, and the
   keypad's 7.

   Four presses make red and green both white, which keeps the counters of
   the game readable.

2. **Press F1**, the keypad's 1. The cartridge loads the pointer
   environment first, then the game: it takes about twenty seconds.

   ![Minesweeper](images/mines/mines.png)

   A window of the pointer environment, with its name and an ESC button at
   the top, and the arrow of the pointer over it. Under them, the mines
   still to find, ten, the smiley that starts a new game, the seconds the
   game has run, and the minefield, eight cells by eight.

## A click

3. **Move the mouse to the second cell from the right in the second row, and
   click.**

   ![A corner opened](images/mines/opened.png)

   A click is HIT, and opens a cell. This one had no mine, and no mine
   around it either, so the game opened its neighbours too, and theirs,
   as far as the cells with mines around them. Each number is how many of
   the eight cells around it have a mine.

## An Option-click

4. **Look at the 1 at the right of the third row.** Of the cells around it,
   only one is still closed: the one down and to its left. That one has the
   mine. **Hold Option, and click it.**

5. **The 1 to the left of it now has its mine**, so the cell under that 1 is
   safe. **Click it.**

   ![The mine marked and the safe cell opened](images/mines/marking.gif)

   Option and the button together are DO, which marks a cell as a mine: it
   gets a flag, and the count of mines to find goes down to 9. The cell
   opened next to it has a 3.

## What next

There are nine mines more to find; the smiley starts a new field. ESC asks
whether to quit. [Rock-Fall](rockfall.md) is the next program on the shelf.
