# Writing activities

How the pages in this folder are made, and what makes them good. This is
mainly for the language models that write new activities, and for whoever
reviews their work. Nothing links here on purpose: it is not documentation
for MacintoshQL's users. It follows the ones of izmac and izpet.

## What an activity is

An activity is one thing to do with a Sinclair QL running on a Macintosh
Plus, walked through step by step, with what the screen shows on the way. It
is written for someone with a Macintosh Plus and a BlueSCSI; the pictures are made
on izmac, which shows what the Plus would. Its parts are:

- a page, `doc/activities/<name>.md`;
- an entry on [README.md](README.md), with a title, a picture that links to
  the page, and a paragraph;
- its images, in `doc/activities/images/<name>/`. They are made by running the
  machine, never drawn or edited by hand.

## How to make one

1. **Propose before writing.** List candidate activities with a line each, and
   let the user choose. Write only the ones chosen.
2. **Do the activity on the emulator first**, in the `activities` package,
   and look at every image it makes. Write the text from what the machine
   really does, not from memory of what a QL did.
3. **Add a function to the generator**: `<name>Screenshots(t *testing.T)` in
   a file of its own, `activities/<name>_test.go`, run from
   `TestActivityScreenshots` in `activities/activities_test.go` with
   `t.Run`. It starts its machine with `plusWith` on one of the disks of a
   release, `basicDisk` or `classicsDisk`, and drives it with `press` for
   keys by their names (`Keypad1` is F1), `typeIn` for text, `mapColours`
   for the keypad's 6, and `RunFrames`. Each failure is stopped with `must`.

   It takes its pictures with izmac's
   [activities](https://github.com/ivanizag/izmac/tree/main/activities)
   package: an `Album` of the page, its `Screenshot`, and a `Record(...)`
   recording saved with `SaveRecording`.
4. **Build the disks of the release the pages are for, and generate the
   images:**

   ```bash
   ./dmake VERSION=v0.1 build/macql.hda classics
   MQL_ACTIVITY_SCREENSHOTS=1 go test -count=1 -run 'TestActivityScreenshots/<name>' ./activities
   ```

   Without the variable the test skips itself. It overwrites the images of
   the activities it runs.
5. **Look at every image and every GIF before committing**, every frame of
   the GIFs included. A contact sheet of the frames is the quickest way to
   check. Then delete any image the pages no longer use, and check that every
   image a page names exists.
6. **Commit the generator, the pages and the images together.**

## Colours

The QL has colour and the Plus has black and white. MacintoshQL starts with
the colours as dithered greys, which keep pictures but make text in colour
unreadable. The keypad's 6 changes to a map with no dither: see
[colour-maps.md](colour-maps.md). **Every activity picks the map that suits
what it shows**, text above all, tells the reader how many times to press
the 6, and takes all its pictures in it. Check the choice on every screen the
activity shows, not just the first: a program can draw different screens in
different colours.

## The page

- **Start with the history.** One or two paragraphs on what this was in its
  day, and why people did it. Then a paragraph on what this page does.
- **"What you need"** says which disk of the release to download and how it
  gets to the Plus.
- **Number the steps once for the whole page.** The numbering continues
  across the `##` sections; it does not restart in each one.
- **Each step starts with the action in bold**, such as "**Press F1.**". Then
  comes what happens, then the picture, then the explanation of what the
  picture shows and why it mattered then.
- **Write for someone who has never seen a QL.** Name a QL key by its name,
  and say which key of the Plus it is: F1 is the keypad's 1, ENTER is Return,
  ESC is the keypad's Clear.
- **Write what is typed as it is typed**, in a code block, and say what the
  QL does with it (SuperBASIC shows its keywords in capitals in the listing).
- **Dates, prices and names are claims too.** Say only what is sure, or leave
  it out.
- **Every claim must be true of what the emulator shows.** Check versions,
  messages, numbers and timings on the machine.
- **Give the real time of anything slow**, such as the Plus's memory test,
  especially when a recording shows it faster.
- **End with "What next"**, linking to the next activity.
- **Start each page with a link back**, `[Back to the activities](README.md)`.

## Screenshots

- **Every picture is made by the generator.** Never use anything local and
  uncommitted.
- **The frame is part of the picture.** izmac's `Frame` draws a black border
  with rounded corners, like the glass of the screen. No label: there is only
  ever one machine.
- **The whole screen of the Plus**, the black bars above and below the QL's
  included: that is what the reader sees.
- **Every run makes the same pictures.** The emulator is deterministic and
  its clock starts at the same time; the pictures change only when
  MacintoshQL, izmac or the steps do.
- **Show the result of each important step**, not every step.
- **One picture of one thing.** A GIF that ends on what the next screenshot
  shows makes the screenshot redundant, unless it is used as a thumbnail.
