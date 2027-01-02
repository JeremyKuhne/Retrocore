---
title: Printing
nav: features
summary: Print from an old program, and keep the pages as a PDF, a Word document or text.
---
Connect a printer to a machine and print from its word processor, its BASIC or The Print Shop. You can save what comes out as a file to keep, search or edit.

<img class="wide" src="images/app/printed.png" alt="A printed page in the dots of an Epson FX-80, with a wide heading, bold, italic and underlined words, a table, and a line of small print.">

This is part of a page from an Epson FX-80, saved as a PDF. The dots are where the print head put them.

## Save the pages

The end of the file's name says what you get:

| File | What is in it |
| --- | --- |
| **PDF** (`.pdf`) | The pages as they looked on paper, dots, pictures and ribbon colors included. You can search the text and copy it. |
| **Word** (`.docx`) | A document to edit. Bold, italic, underlined, small and wide text stay that way, in the printer's own letters, and the lines are joined into paragraphs again. |
| **Text** (`.txt`) | Only the text, with each line where it was printed. |
| **What the computer sent** (`.prn`) | Every character and control code, to look into or to print again later. |

**You can choose after printing, and more than once.** Save the same pages as a PDF, and then as a Word document. Each file gets everything printed since the paper was last taken out.

This is also a way to rescue an old word processor's file that nothing opens today. Start the word processor on its machine, print the file, and save the pages as a Word document.

## In Retrocore Desktop

1. With the machine off, open its pane, select **+** beside **Expansions**, select **Printer**, and choose one. On an Apple II the card that it needs comes with it.
2. Print from the program, or [from BASIC](#print-from-basic).
3. Select the printer at the left edge of the window to see the paper as it prints.
4. Select the disk icon above the paper, **Save pages as**, and choose the kind of file. Do it again for each other kind you want.
5. When you have them all, select the eject icon, **Close the file**. It finishes the last sheet, and takes the paper out.

The file has what is printed so far, also a page that isn't full yet, and gets the rest as each page comes out. To start a new page, select the page with a plus, **Form feed**.

**The Print Shop** starts its pages at the paper's perforation. Before you print from it, set **Pages start** under **Built In** to the perforation, or tick **Start pages at the perforation** on an Apple II's card. Otherwise each page runs onto a second sheet.

Pages that print later go into the same files, until you select **Close the file**.

The printer takes as long as the real one did. To speed it up while the machine runs, select the speed at the bottom right of the window, and set **Print / Serial** to **Fast**. To have the pages at once, stop the machine, and change **Printer speed** under **Built In**, or on an Apple II the card's **Print at full speed**.

## Print from BASIC

| On | Type |
| --- | --- |
| TRS-80, MSX, IBM PC, ZX81 and Atari | `LPRINT "HELLO"`. `LLIST` prints the program, and on the Atari `LIST "P:"` |
| Apple II | `PR#1`, and then `PRINT` or `LIST`. `PR#0` goes back to the screen |
| Commodore | `OPEN 4,4:PRINT#4,"HELLO"`. For the program, `OPEN 4,4:CMD 4:LIST`, and then `PRINT#4:CLOSE 4` |
| Color Computer and Dragon | `PRINT #-2,"HELLO"`, and `LLIST` |
| BBC Micro | **Ctrl+B**, which prints what the screen shows until **Ctrl+C** |
| Amstrad CPC | `PRINT #8,"HELLO"`, and `LIST #8` |
| TI-99/4A | `LIST "RS232"` |

## In VS Code

In **Retrocore: Start Machine...**, choose **Options...** and then a printer, or change it under **Settings** in the **Machine** view while the machine is off. On an Apple II, select **Add Card** on a free slot, and then **Printer**. **Record to...** on the printer, in the **Drives** view, saves the pages in the same four kinds of file.

## On the command line

[The `retrocore` command](features.md#the-command-line) turns a `.prn` file into any of the others:

```text
retrocore --print letter.prn letter.docx --printer fx80
```

## The printers

There are sixteen, each with its own characters, control codes and speed: Epson's MX-80, FX-80, JX-80 and FX-850, Star's Gemini-10X, Okidata's Microline 80, 82A and 83A, the Centronics 779, Radio Shack's DMP-100, Apple's ImageWriter and ImageWriter II, Commodore's MPS-801, 802 and 803, and Sinclair's ZX Printer.

The ZX Printer prints only pictures, so its pages can be saved only as a PDF.

If a program asks which printer you have and yours isn't in its list, try **Epson**, and choose the MX-80 or FX-80.

[The guide to printers](../../../docs/Printers.md) lists which machines take which, and explains all of the settings. Their letters are also [fonts to install](printer-fonts/index.html).
