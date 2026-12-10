# Writing a letter in Quill

[Back to the activities](README.md)

Every QL came with four programs by Psion, on four Microdrive cartridges in
the box: Quill, a word processor, Archive, a database, Abacus, a spreadsheet,
and Easel, for charts. They were what made the QL a computer for work rather
than for games, at a price no business computer came near.

Quill shows the text as it will be printed, with its margins and its
underlining, and keeps its commands in a panel at the top. This page writes a
short letter, underlines two words, saves it to a blank cartridge and finds
it there.

## What you need

**`macql-classics.hda`**, as in [The classics disk](classics.md).

## Start Quill

1. **Switch the Plus on, and press the keypad's 6 four times**, for red and
   green both white, which suits Quill's text.

2. **Put Quill in `mdv1_` and Blank1 in `mdv2_`**: press the keypad's 7, Tab,
   Down eight times to Quill, and 1; then Down eleven times to Blank1, and 2.

   ![Quill in mdv1_ and Blank1 in mdv2_](images/quill/drives.png)

   Both go in during one visit to the overlay. Press the keypad's 7 again to
   take it away.

3. **Press F1**, the keypad's 1. After a few seconds Quill is ready
   for typing.

   ![Quill](images/quill/quill.png)

   The panel at the top has the keys: F1 for help, F2 to hide the panel, F3
   for the commands and F4 for the typeface. The ruler under it marks the
   margins; the line at the bottom counts the words, the line and the page.

## Write

4. **Type the letter**, with Return at the end of each paragraph. To
   underline "it works", **press F4 and U** before the words, and F4 and U
   again after them.

   ```text
   Dear Ada,
   Thank you for your letter. The QL arrived today, and it works.
   ```

   ![The letter](images/quill/letter.png)

   Quill wraps the lines at the margin by itself; Return starts a new
   paragraph. F4 opens the typefaces: B for bold, U for underline, H and L
   for superscript and subscript. Bold is drawn in another colour, which no
   map tells apart from ordinary text; the underline shows in all of them.

## Save

5. **Press F3** for the commands.

   ![The commands](images/quill/commands.png)

   Each command is chosen by its first letter.

6. **Press S, type `mdv2_letter`, and press Return.**

   ![Same document?](images/quill/same-document.png)

   The letter goes to the cartridge in `mdv2_`. Without a drive in the name
   it would go to `mdv1_`, Quill's own cartridge. Quill then asks whether
   to go on with the same document.

7. **Press Return.** The line at the bottom now names the document,
   "letter".

## Look on the cartridge

8. **Press F3, S, and ?** for the list of files. Quill asks for the device,
   with `mdv1_` already there: **press Right three times, Command and Right
   to delete the 1, type 2, and press Return.**

   ![The files of mdv2_](images/quill/files.png)

   The cartridge is called Blank1, and has the letter, as `letter_doc`:
   Quill adds `_doc` to the names of its documents. **Press Clear**, for
   ESC, to go back to the letter.

## Help

9. **Press F1.**

   ![Quill's help](images/quill/help.png)

   The help is a set of pages on each part of Quill: type the first letter
   of one to read it.

## What next

[Archive](archive.md) keeps a file of records on the same blank cartridge.
