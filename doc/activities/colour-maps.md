# The colour maps

[Back to the activities](README.md)

The QL drew in colour. In its high resolution mode, mode 4, the one for a
monitor and for text, each dot was one of four colours: black, red, green
and white. In its low resolution mode, mode 8, the one for games and for a
television, the dots were twice as wide and had eight colours. The screen of
the Macintosh Plus has two, black and white, and no greys.

MacintoshQL turns the QL's colours into black and white in one of five ways,
and the 6 of the keypad goes from one to the next. This page paints a bar of
each colour of the QL, and shows each of the five ways, the colour maps, so
that you can choose the right one for what is on the screen.

## What you need

**`macql-basic.hda`**, from the
[latest release](https://github.com/ivanizag/MacintoshQL/releases), on the
BlueSCSI as in [First steps](first-steps.md).

## Paint the colours

1. **Switch the Plus on, and press F1**, the 1 of the keypad, once Minerva's
   start screen is up.

2. **Type the program**, and run it:

   ```basic
   10 mode 4
   20 window 512,256,0,0: paper 0: cls
   30 for c=0,2,4,7
   40 block 48,180,c*64+8,20,c
   50 cursor c*64+28,210: ink 7: print c
   60 end for c
   70 pause
   run
   ```

   ![The four colours of mode 4 in greys](images/colour-maps/mode4-0.png)

   `MODE 4` sets the high resolution; `WINDOW` makes the window as big as the
   screen. The loop goes through a list, `0,2,4,7`: black, red, green and
   white, the four colours of mode 4, each painted as a bar with `BLOCK`, and
   numbered underneath in white. `PAUSE` waits for a key.

   This is how MacintoshQL starts: the colours as **greys**, patterns of
   black and white dots, red a quarter of them white and green a half. A
   picture keeps its shades, but a letter is too small for a pattern: text
   in red or green becomes a blur.

## The maps

3. **Press the 6 of the keypad.** Red and green are both black.

   ![Red and green black](images/colour-maps/mode4-1.png)

   From here on there are no patterns: each colour is black or white. White
   is always white and black is always black; what changes from one map to
   the next is red and green.

4. **Press the 6 again.** Red is white, green black.

   ![Red white, green black](images/colour-maps/mode4-2.png)

5. **And again.** Red is black, green white.

   ![Red black, green white](images/colour-maps/mode4-3.png)

   This is the one for SuperBASIC, which writes in white on red, in red on
   white, and in green on black: with red black and green white, all of it
   can be read.

6. **And again.** Red and green are both white.

   ![Red and green white](images/colour-maps/mode4-4.png)

   **Press the 6 once more**, and the greys are back.

## The eight colours of mode 8

7. **Press a key** to end the program, and **change two lines** for mode 8
   and its eight colours, numbered 0 to 7: black, blue, red, magenta, green,
   cyan, yellow and white. Then run it:

   ```basic
   10 mode 8
   30 for c=0 to 7
   run
   ```

   ![The eight colours of mode 8 in greys](images/colour-maps/mode8-0.png)

   The eight colours become three greys, by how bright they are: blue and
   red the darkest, magenta and green the middle one, cyan and yellow the
   lightest. The maps are the same five, with the darkest grey for red and
   the middle one for green, and the lightest always white.

8. **Press the 6 four times**, looking at each.

   | Presses | Blue and red | Magenta and green | Cyan and yellow |
   |---|---|---|---|
   | 1 | black | black | white |
   | 2 | white | black | white |
   | 3 | black | white | white |
   | 4 | white | white | white |

   ![Mode 8 with three presses](images/colour-maps/mode8-3.png)

## Which one

There is no right map for everything: it is the one that makes what matters
on the screen readable. Text wants a map with no greys; a picture may look
better in greys, and a game may want its player white and the walls black.
Programs choose their colours as their authors liked, so try them all: five
presses of the 6 come back to where they started. Each of the activities
says which one suits its program.

The map stays as it is until the 6 is pressed again, or the Plus is switched
off.

## What next

[The classics disk](classics.md) has seventeen QL programs to try, each with
its own page and its own map.
