# Dot matrix printers

The `printer` option of a launch, or **Printer** among the machine's choices, connects a printer to a computer's
parallel port, to its serial port or to Commodore's serial bus, and what it prints comes out as pages. The Macintosh's
own printer, on its serial port, is in the [Macintosh guide](Macintosh.md#printing). An Apple II, II Plus or IIe has its
printer on a [Grappler+](Apple2.md) card, which **Add Card** has with each of Epson's.

| Printer | Option |
| --- | --- |
| [Epson MX-80](#the-mx-80) with Graftrax Plus, 1982 | `mx80` |
| [Epson FX-80](#the-fx-80), 1983 | `fx80` |
| [Epson FX-850](#the-fx-850), 1988, with near letter quality | `fx850` |
| [Commodore MPS-801](#the-mps-801-and-the-mps-803) | `mps801` |
| [Commodore MPS-802](#the-mps-802), sold as the 1526 before | `mps802` |
| [Commodore MPS-803](#the-mps-801-and-the-mps-803) | `mps803` |

[The machines](#the-machines) that take one of Epson's are the TRS-80 Models I, II, 12, 16, III, 4, 4P and 100, the
Color Computers and Dragons, the Atari 8-bit computers, the Atari ST, the BBC Micro Model B, the Kaypros, the Apple II,
the Apple IIgs, the IMSAI 8080 and the TI-99/4A. The VIC-20, the 64 and the 128 take Commodore's.

Most programs that print on an Epson work with any of them. The FX-80 suits those that ask for one, or for an "Epson
FX" or "IBM/Epson" printer; the FX-850 prints the best letters. Programs for the 64 and the VIC-20 that
draw pictures on the printer want an MPS-801 or MPS-803; the MPS-802 can't print them.

Without a printer, the port writes the characters a program sends to a file as they come ([Devices](Devices.md)).
On Commodore's serial bus there is then nothing at the printer's address, and BASIC says `?DEVICE NOT PRESENT`.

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
after it. On an Epson, a form feed, such as `LPRINT CHR$(12)` in BASIC, brings a sheet out too.
Commodore's printers have none.

**Seeing it print.** In Retrocore Desktop, **Show the Paper** on the printer's row opens a window with the paper as it
is printed on, line by line. A mark at the edge shows where the head is, and the window follows it until you scroll
away.

**The speed.** The printer takes the time that the real one did, 80 characters a second and a fifth of a second for a
line feed on the MX-80, and the computer waits for it. With `printerSpeed` set to `full` it takes characters as fast as they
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
retrocore --print letter.prn letter.docx [--printer mx80|mps801|...] [--layout flowing|printed] [--auto-lf]
retrocore --print font roman.ttf [--printer fx850] [--face roman] [--bold] [--italic]
```

The output is a `.pdf`, `.docx` or `.txt` file. `--auto-lf` feeds the paper after each carriage return, as a file from a
Model I needs. The printer is an MX-80 unless `--printer` names another by its option. The second form writes the printer's characters as a TrueType font. The FX printers' faces are `draft`,
`roman` and `sans-serif`, and with `-ps` after it each is proportionally spaced.

## The machines

A computer that leaves line feeds to the printer has the printer's switch for them on: a line feed after each carriage
return.

| Machine | Where the printer is | Line feeds |
| --- | --- | --- |
| TRS-80 Model I | The Expansion Interface's port | the printer's |
| TRS-80 Models II, 12, 16, III, 4, 4P and 100, Tandy 102 | The parallel port | the printer's |
| Color Computer 1, 2 and 3 and their clones | The serial I/O port, at `serialBaud`, with `serialCable` `printer` | the printer's |
| Dragons | The parallel port | the printer's |
| Atari 400, 800, XL and XE | The 850 Interface Module's parallel port, `P:` | the printer's |
| BBC Micro Model B | The printer port | the printer's |
| Atari ST family | The parallel port | the computer's |
| Kaypro II and 4 | The parallel port | the computer's |
| Apple II, II Plus and IIe | A [Grappler+](Apple2.md) card, with its own `printer`; the launch's goes on the first that names none, or on one it puts in slot 1 | the card's |
| Apple IIgs | Port 1, the printer port | the computer's |
| | A Grappler+ card with its own `printer`, as on the Apple II | the card's |
| IMSAI 8080 | The LIF, which `printer` fits | the computer's |
| TI-99/4A | The RS232 card's first port, `RS232`, which `printer` fits | the computer's |
| VIC-20, 64 and 128 | The serial bus, as device 4, or 5 with `printerUnit` | the printer's |

A printer on a serial port has a serial interface board, such as Epson made for theirs: 2K of characters wait in it, and
its busy line stops the computer before it is full. Without the option, the port writes what is sent to a file as it
comes.

What prints from each:

- **TRS-80s.** `LPRINT` and `LLIST` print from BASIC. TRSDOS on the Model II prints a directory with `DIR {PRT}`, LS-DOS
  with `DIR (P)`.
- **Color Computer and Dragon.** `LLIST` and `PRINT #-2`. A Color Computer sends about 60 characters a second at first:
  `POKE 150,41` has it send 120, with `"serialBaud": 1200` in the launch.
- **Atari 8-bit.** `LPRINT` and `LIST "P:"`.
- **BBC Micro.** Ctrl-B prints what the screen shows until Ctrl-C.
- **Apple II.** `PR#1` from BASIC, and Control-I for the Grappler+'s commands: `PRINT CHR$(9);"G"` prints the hi-res
  screen, and `PRINT CHR$(9);"S"` the text one. The card sends text with the eighth bit clear.
- **Apple IIgs.** `PR#1` from AppleSoft. Its characters have the eighth bit set, which is italics on an Epson:
  `PRINT CHR$(27);"="` has the printer clear the bit.
- **IMSAI.** CP/M's list device, as after Ctrl-P. CP/M 1.31 takes its printer from the switches as it boots, so it needs
  `"switches": 32768` too.
- **TI-99/4A.** `LIST "RS232"`, and `OPEN #1:"RS232"` with `PRINT #1:`. The ROM sends 300 baud unless the name says
  more, such as `RS232.BA=9600`. The card's parallel port takes no printer, as its handshake isn't documented.
- **Kaypro.** CP/M's list device: `PIP LST:=FILE.TXT`, Ctrl-P at the prompt, and `LPRINT` and `LLIST` in MBASIC.
- **Atari ST.** TOS prints for Atari's own printer until it is told otherwise. For Alternate-Help's picture of the
  screen, set 960 pixels per line, which is TOS's word for an Epson, in the *Install Printer* accessory. TOS sends about
  800 characters a second, so a picture takes a minute even at full speed.

- **VIC-20, 64 and 128.** `OPEN 4,4` and `PRINT#4,"HELLO"`. `OPEN 4,4:CMD 4:LIST` lists the program, and
  `PRINT#4:CLOSE 4` ends it. `OPEN 4,4,7` prints upper and lower case instead of upper case and graphics.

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

Its switches are as Epson set them, but for the line feed after a carriage return ([The machines](#the-machines)). The
bell is silent, and paper never runs out.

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

## The MPS-801 and the MPS-803

Both have the commands of the *MPS-801 Dot Matrix Printer User's Manual*:

- Characters of 6 dots by 7, 80 to a line, in PETSCII's two sets: upper case and graphics, or upper and lower case with
  secondary address 7 or `CHR$(17)`. `CHR$(145)` goes back to the first.
- Double width (`CHR$(14)`, off with `CHR$(15)`) and white on black (`CHR$(18)`, off with `CHR$(146)`).
- After a quotation mark, codes that do something print as reversed characters, as a listing on the screen shows them.
- Pictures of 60 dots to the inch, seven high (`CHR$(8)`), with a repeated column (`CHR$(26)`).
- Places to go to on a line, by character (`CHR$(16)`) or by dot (`CHR$(27)CHR$(16)`).

The MPS-801 prints 50 characters a second in one direction. The MPS-803 prints 60 in both, and its dots are a little
closer from top to bottom, so a picture is an eighth shorter.

## The MPS-802

From the *MPS-802 Dot Matrix Printer User's Guide*. Its characters have 8 dots by 8, in the same two sets. It has no
command for pictures, and these secondary addresses, each opened as a file of its own:

| Address | What it does |
| --- | --- |
| 0, 7 | Prints upper case and graphics, or upper and lower case. |
| 1, 2 | Prints data by a format, and stores the format: `$$$$.99` for money, `999` and `ZZZ` for numbers, `AAAA` for text. `CHR$(29)` stands between one field's data and the next's. |
| 3 | Sets the lines of a page. |
| 4, 9 | Prints a message, such as `*PE:M*`, for what it can't take, or doesn't, which is the default. |
| 5 | Stores a character of the program's own, eight columns, that `CHR$(254)` prints. |
| 6 | Sets the space between lines, in 1/144 inch. |
| 10 | Resets the printer. |

`CHR$(147)` leaves three blank lines at the top and the bottom of each page, and `CHR$(19)` goes to the next page and
stops that. Each `CHR$(14)` makes characters one usual width wider.

**Text and Word.** The graphics characters of Commodore's three printers come out as Unicode's, mostly its box
drawing, block and *Symbols for Legacy Computing* characters. Word has reversed ones white on black, and text has them
as usual ones. The characters were drawn from the manuals'
charts and prints. A `.prn` file has `CHR$(31)`, which none of the printers uses, before each change of the secondary
address, so that it prints the same again.
