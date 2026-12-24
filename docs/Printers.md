# Dot matrix printers

The `printer` option of a launch, or **Printer** among the machine's choices, connects a printer to a computer's
parallel port, and what it prints comes out as pages. The Macintosh's own printer, on its serial port, is in the
[Macintosh guide](Macintosh.md#printing).

| Printer | Option | Machines |
| --- | --- | --- |
| Epson MX-80 with Graftrax Plus | `mx80` | TRS-80 Model I with the Expansion Interface, Kaypro II and 4, Atari ST family |

Without a printer, the port writes the characters a program sends to a file as they come ([Devices](Devices.md)).

**Record** on the printer names a file, and its extension says what goes into it:

| File | What it has |
| --- | --- |
| `.pdf` | The pages as they look on paper. The dots are where the print head put them, round and as large as its pins, and the text behind them can be searched and copied. |
| `.docx` | A [Word document](#word-documents) to edit. |
| `.txt` | The text alone, in UTF-8, each line where it was printed, with a form feed after each page. |
| `.prn`, or any other | The characters as the computer sent them. |

The file has every page so far each time a sheet comes out. Everything that was printed since the paper was last taken
out goes into it, also what came before it was named, so a page can be had in another form after it has been printed:
**Record** again, with another name.

**The last sheet** comes out about a second after the paper has moved past it. Closing the file adds the sheet that is
still in the printer, as **Eject** does, which also takes the paper out: the next file starts with what is printed
after it. A form feed, such as `LPRINT CHR$(12)` in BASIC, brings a sheet out too.

**The speed.** The printer takes the time that Epson's did, 80 characters a second and a fifth of a second for a line
feed, and the computer waits for it. With `printerSpeed` set to `full` it takes characters as fast as they come.

## Word documents

The document has text, not a picture of it: the printer's modes become bold, italic, underlined, small and wide text,
in a font with the printer's own characters that is stored in the file. A program that prints over what it has printed
is understood: the same characters again are bold, `_` underlines, `-` or `/` strikes out, and an accent goes on its
letter. Pictures are pictures, behind the text if there is some on them.

`printerLayout` says how the text is laid out:

- **`flowing`**, the default, is for editing. A printer isn't told what a paragraph is, so Retrocore works it out: a
  line goes on in the next one if the next one's first word wouldn't have fit on it. Blanks that a word processor put
  between words for a straight margin are taken out, and the paragraph is justified. Centred lines, indents, space
  between paragraphs, columns at tabs and page breaks are kept, and listings, tables and short lines stay as they are.
- **`printed`** keeps every line at its place on the page.

The whole document is written again after each sheet. If another program has changed it, or holds it open on Windows, as Word
does, it is left alone, the printer shows a warning, and the next sheet or closing the file tries again.

## Printing a saved file

The `retrocore` host prints a file of what a program sent, such as one that Record saved as `.prn`:

```
retrocore --print letter.prn letter.docx [--printer mx80] [--layout flowing|printed] [--auto-lf]
retrocore --print font mx80.ttf [--printer mx80] [--bold] [--italic]
```

The output is a `.pdf`, `.docx` or `.txt` file. `--auto-lf` feeds the paper after each carriage return, as a file from a
Model I needs. The second form writes the printer's characters as a TrueType font.

## The machines

- **TRS-80 Model I.** Its software ends a line with a carriage return alone, so the printer's switch for a line feed
  after each one is on. `LPRINT` and `LLIST` print from BASIC.
- **Kaypro.** CP/M's list device: `PIP LST:=FILE.TXT`, Ctrl-P at the prompt, and `LPRINT` and `LLIST` in MBASIC.
- **Atari ST.** TOS prints for Atari's own printer until it is told otherwise. For Alternate-Help's picture of the
  screen, set 960 pixels per line, which is TOS's word for an Epson, in the *Install Printer* accessory. TOS sends about
  800 characters a second, so a picture takes a minute even at full speed.

## The MX-80

It has the commands and characters of Graftrax Plus, from the *MX Printer Manual*:

- 10 characters to the inch or 17 compressed, either in double width; emphasized, double strike, italics, underlining,
  superscripts and subscripts, and their mixtures.
- Line feeds in steps of 1/216 inch, form lengths, skipping the perforation, and tabs.
- Pictures of 60 or 120 dots to the inch, on 8 of its 9 pins.
- The manual's character charts: ASCII, the same in italics from 160, and symbols and line-drawing characters between
  129 and 159. The characters were drawn again from the charts, not taken from a ROM.

The paper is 8.5 by 11 inches, with the head's 8 inches in the middle of it and the first line half an inch from the
top.

Its switches are as Epson set them, but for the line feed after a carriage return on the Model I. The bell is silent,
and paper never runs out.
