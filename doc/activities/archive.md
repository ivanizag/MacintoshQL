# A file of people in Archive

[Back to the activities](README.md)

Archive was the database of the four Psion programs that came with every QL.
It keeps files of records, each record with the same fields, and has a
language of its own, close to BASIC, to look through them, which made it
more of a programming tool than the others.

This page makes a file of three people, with their names, towns and years of
birth, on a blank cartridge, and finds one of them.

## What you need

**`macql-classics.hda`**, as in [The classics disk](classics.md).

## Start Archive

1. **Switch the Plus on, and press the keypad's 6 four times**, for red and
   green both white.

2. **Put Archive in `mdv1_` and Blank1 in `mdv2_`**: press the keypad's 7,
   Tab, Down nine times to Archive, and 1; then Down eight times to Blank1, 2,
   and the keypad's 7.

3. **Press F1**, the keypad's 1.

   ![Archive](images/archive/archive.png)

   The panel at the top lists the commands. They are typed in full at the
   `>` at the bottom, and ENTER, Return, runs them.

## Make the file

4. **Type `create "mdv2_people"`, Return, and the names of the fields, each
   followed by Return.** A name that ends in `$` is a field of text; the
   others are numbers.

   ```text
   create "mdv2_people"
   name$
   town$
   born
   ```

   ![The fields](images/archive/create.png)

5. **Press Return** once more, on an empty line, to finish.

## Fill it in

6. **Type `insert` and Return. Type a name, press Tab, a town, Tab, and a
   year.**

   ![A record](images/archive/insert.png)

   The panel says what the keys do: Tab goes to the next field, and F5
   keeps the record. **Press F5**, the keypad's 5, and put in two more:

   ```text
   Ada Lovelace   London   1815
   Alan Turing    London   1912
   ```

   **Press F4** when they are in.

## Look through it

7. **Type `first` and Return.**

   ![The first record](images/archive/first.png)

   `first` shows the first record, and `next` and `back` the ones after and
   before it.

8. **Type `find "Turing"` and Return.**

   ![The record found](images/archive/find.png)

   `find` looks through the text of every record for the words. Type
   `close` and Return when you are done, to finish writing the file to the
   cartridge.

## What next

[Abacus](abacus.md) adds up a budget on the same cartridge.
