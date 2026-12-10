# A budget in Abacus

[Back to the activities](README.md)

Abacus was the spreadsheet of the four Psion programs that came with every
QL: a grid of cells, each with a number, some text or a formula, and the
formulas worked out again whenever a number changes. Spreadsheets were what
sold small computers to offices.

This page adds up a small budget, changes one number to watch the total
follow, and saves it.

## What you need

**`macql-classics.hda`**, as in [The classics disk](classics.md).

## Start Abacus

1. **Switch the Plus on, and press the keypad's 6 four times**, for red and
   green both white.

2. **Put Abacus in `mdv1_` and Blank1 in `mdv2_`**: press the keypad's 7,
   Tab, Down ten times to Abacus, and 1; then Down eight times to Blank1, 2,
   and the keypad's 7.

3. **Press F1**, the keypad's 1.

   ![Abacus](images/abacus/abacus.png)

   The cell cursor is on A1. Its colours, white on red, are both white in
   this map, so it shows as a white block; the line at the bottom says which
   cell it is on.

## The budget

4. **Type the labels down column A**: a `"` and the text, Return, and Down
   to the next cell.

   ```text
   "Rent
   "Food
   "Books
   "Total
   ```

   The `"` makes it text.

5. **Go to B1, with Right and Up, and type the numbers down column B**, each
   followed by Return and Down: 300, 120 and 45. **In B4, type
   `sum(b1:b3)`** and Return, and go Down.

   ![The budget](images/abacus/budget.png)

   B4 shows the sum of B1 to B3, 465.

6. **Go up to B2, type `150` and Return.**

   ![The total follows](images/abacus/changed.png)

   The total is 495 at once.

## Save

7. **Press F3** for the commands.

   ![The commands](images/abacus/commands.png)

8. **Press S, type `mdv2_budget`, and press Return.**

9. **To see it there, press F3, S and ?.** Abacus asks for the device, with
   `mdv1_` there: **press Right three times, Command and Right, type 2, and
   press Return.**

   ![The files of mdv2_](images/abacus/files.png)

   The budget is on Blank1, as `budget_aba`. **Press Clear**, for ESC, to
   go back.

## What next

[Easel](easel.md) makes a chart from a few numbers.
