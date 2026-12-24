# Dot matrix printers

The `printer` option of a launch, or **Printer** among the machine's choices, connects a printer to a computer's
parallel port, and what it prints comes out as pages. The Macintosh's own printer, on its serial port, is in the
[Macintosh guide](Macintosh.md#printing).

| Printer | Option | Machines |
| --- | --- | --- |
| [Epson MX-80](#the-mx-80) with Graftrax Plus, 1982 | `mx80` | TRS-80 Model I with the Expansion Interface, Kaypro II and 4, Atari ST family |
| [Epson FX-80](#the-fx-80), 1983 | `fx80` | the same |
| [Epson FX-850](#the-fx-850), 1988, with near letter quality | `fx850` | the same |

Most programs that print on an Epson work with any of them. The FX-80 suits those that ask for one, or for an "Epson
FX" or "IBM/Epson" printer; the FX-850 prints the best letters.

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
feed on the MX-80, and the computer waits for it. With `printerSpeed` set to `full` it takes characters as fast as they
come.

## Word documents

The document has text, not a picture of it: the printer's modes become bold, italic, underlined, small, wide and tall
text, in fonts with the printer's own characters that are stored in the file. A program that prints over what it has
printed is understood: the same characters again are bold, `_` underlines, `-` or `/` strikes out, and an accent goes
on its letter. Pictures are pictures, behind the text if there is some on them.

`printerLayout` says how the text is laid out:

- **`flowing`**, the default, is for editing. A printer isn't told what a paragraph is, so Retrocore works it out: a
  line goes on in the next one if the next one's first word wouldn't have fit on it. Blanks that a word processor put
  between words for a straight margin are taken out, and the paragraph is justified. Centred lines, indents, space
  between paragraphs, columns at tabs and page breaks are kept, and listings, tables and short lines stay as they are.
- **`printed`** keeps every line at its place on the page.

The whole document is written again after each sheet. If another program has changed it, or holds it open on Windows,
as Word does, it is left alone, the printer shows a warning, and the next sheet or closing the file tries again.

## Printing a saved file

The `retrocore` host prints a file of what a program sent, such as one that Record saved as `.prn`:

```
retrocore --print letter.prn letter.docx [--printer mx80|fx80|fx850] [--layout flowing|printed] [--auto-lf]
retrocore --print font roman.ttf [--printer fx850] [--face roman] [--bold] [--italic]
```

The output is a `.pdf`, `.docx` or `.txt` file. `--auto-lf` feeds the paper after each carriage return, as a file from a
Model I needs. The second form writes the printer's characters as a TrueType font. The FX printers' faces are `draft`,
`roman` and `sans-serif`, and with `-ps` after it each is proportionally spaced.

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

## The FX-80

It has the commands that later printers and programs call ESC/P, from the *FX Series Printer User's Manual*. Beyond the
MX-80's:

- 12 characters to the inch, and proportional letters, each as wide as it needs. Every mix of modes that the manual
  allows, also by one number after `ESC !`.
- The characters of nine countries (`ESC R`), and characters that a program defines (`ESC &`).
- Margins, up to 32 tabs and vertical tabs in eight channels, and paper that can be turned back (`ESC j`).
- Pictures of 60, 72, 80, 90, 120 or 240 dots to the inch (`ESC *`), and with the ninth pin (`ESC ^`).
- 160 characters a second.

Like the MX-80's, its characters were drawn again from the manual's charts.

## The FX-850

It has the FX-80's commands but for turning the paper back, and those of the *FX-850 User's Manual*:

- Near letter quality (`ESC x`), in Roman or Sans Serif (`ESC k`): each line is printed in two passes, the second
  between the dots of the first. The letters are Retrocore's own, as the manual has no charts of their dots.
- Characters twice as high (`ESC w`), 20 characters to the inch, and space between letters (`ESC SP`).
- Lines centred, at the right or at both margins (`ESC a`), and places to go to on a line (`ESC $`, `ESC \`).
- The IBM PC's accents, lines and symbols from 128 (`ESC t 1`; those from 128 to 159 after `ESC 6`), and four more
  countries.
- 220 characters a second, or 45 in near letter quality.

Its panel, its sheet feeder and its mode for IBM's commands are left out.
