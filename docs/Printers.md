# Dot matrix printers

The `printer` option of a launch, or **Printer** among the machine's choices, connects a printer to a computer's
parallel port, to its serial port, to Commodore's serial bus or to Sinclair's expansion port, and what it prints comes out as pages. An Apple II, II
Plus or IIe has its printer on a [Grappler+](Apple2.md) card, which comes with each that **Printer** in **Add Card**
or **Add an Expansion** lists on it. Apple's come on a Super Serial Card.

| Printer | Option |
| --- | --- |
| [Epson MX-80](#the-mx-80) with Graftrax Plus, 1982 | `mx80` |
| [Epson FX-80](#the-fx-80), 1983 | `fx80` |
| [Epson JX-80](#the-jx-80), 1983, an FX-80 with color | `jx80` |
| [Epson FX-850](#the-fx-850), 1988, with near letter quality | `fx850` |
| [Star Gemini-10X](#the-gemini-10x), 1983 | `gemini10x` |
| [Okidata Microline 80](#the-microline-80), 1980 | `ml80` |
| [Okidata Microline 82A](#the-microline-82a-and-83a) | `ml82a` |
| [Okidata Microline 83A](#the-microline-82a-and-83a), for wide paper | `ml83a` |
| [Centronics 779](#the-centronics-779), which Radio Shack sold as the first TRS-80 Line Printer | `centronics779` |
| [Radio Shack DMP-100](#the-dmp-100), 1982, for programs of the TRS-80s and Color Computers | `dmp100` |
| [Apple ImageWriter](#the-imagewriter), 1983 | `imagewriter` |
| [Apple ImageWriter II](#the-imagewriter-ii), 1985, with near letter quality and color | `imagewriter2` |
| [Commodore MPS-801](#the-mps-801-and-the-mps-803) | `mps801` |
| [Commodore MPS-802](#the-mps-802), sold as the 1526 before | `mps802` |
| [Commodore MPS-803](#the-mps-801-and-the-mps-803) | `mps803` |
| [Sinclair ZX Printer](#the-zx-printer), 1981 | `zxprinter` |

[The machines](#the-machines) that take one are the TRS-80 Models I, II, 12, 16, III, 4, 4P and 100, the Color Computers
and Dragons, the Atari 8-bit computers, the Atari ST, the BBC Micro Model B, the Kaypros, the Apple II, the Apple IIgs,
the IMSAI 8080, the Altair 8800, the TI-99/4A, the MSX, the ZX Spectrums, the Amstrad CPC, the IBM PC, PC XT, PC AT, 286 clone and PCjr and the Tandy 1000s. The ImageWriters are
for Apple's serial ports: the Macintosh takes only them, and the Apple IIgs any but Commodore's and Sinclair's. Both
also go on an Apple II's or IIgs's Super Serial Card ([Apple II guide](Apple2.md)). The VIC-20, the 64 and the 128 take only
Commodore's, and the ZX81 only Sinclair's ZX Printer.

Most programs that print on an Epson work with any of Epson's. The FX-80 suits those that ask for one, or for an "Epson
FX" or "IBM/Epson" printer; the JX-80 those that print in color on an Epson; the FX-850 prints the best letters. The
Gemini-10X is for programs that ask for a Star or a Gemini. The Microlines have commands of their own, and suit programs
that ask for an Okidata. The Centronics 779 is for plain text in capitals, as a TRS-80 Model I's owner had it in 1978.
The DMP-100 is for programs that ask for a Radio Shack printer: its codes are others than Epson's. Programs for the 64
and the VIC-20 that draw pictures on the printer want an MPS-801 or MPS-803; the MPS-802 can't print them.

Without a printer, the port writes the characters a program sends to a file as they come ([Devices](Devices.md)).
On Commodore's serial bus there is then nothing at the printer's address, and BASIC says `?DEVICE NOT PRESENT`.

**Record** on the printer names a file, and its extension says what goes into it:

| File | What it has |
| --- | --- |
| `.pdf` | The pages as they look on paper. The dots are where the print head put them, with the size and shape that it prints them, and the text behind them can be searched and copied. A color ribbon's colors are there. |
| `.docx` | A [Word document](#word-documents) to edit. |
| `.txt` | The text alone, in UTF-8, each line where it was printed, with a form feed after each page. |
| `.prn`, or any other | The characters as the computer sent them. |

As soon as it is saved, the file has everything printed so far, also a page that isn't full yet. It is kept up to date
as each later sheet comes out. Everything that was printed since the paper was last taken out goes into it, also what
came before it was named, so a page can be had in another form after it has been printed: **Record** again, with another
name.

**The last sheet** comes out about a second after the paper has moved past it. Closing the file adds the sheet that is
still in the printer, as **Eject** does, which also takes the paper out: the next file starts with what is printed
after it. A form feed, such as `LPRINT CHR$(12)` in BASIC, brings a sheet out too, but on the
[Centronics 779](#the-centronics-779) and the [DMP-100](#the-dmp-100) only from a TRS-80 Model I, III or 4.
Commodore's printers have none.

**Where pages start.** The paper is loaded with the head half an inch below the sheet's top edge (an inch on the
ImageWriter II), so a program that prints 60 lines and a form feed has them in the middle of the page. Some programs leave
the margin at the top themselves, and want the head at the perforation: The Print Shop does, and its pages run onto a
second sheet otherwise. `printerPaper` set to `perforation`, **Pages start** among Retrocore Desktop's settings, or
**Start pages at the perforation** on a Grappler+'s row, has pages start there. The last
pin of a byte's eight is then at the perforation, or as near it as the paper's steps allow, where The Print Shop's own
**Test Paper Position** wants it, so its pages have even margins; a line of text printed there is cut off by the sheet's edge.
Paper at the start of a sheet that nothing is on moves at once. Anywhere else it stays, and **Form Feed** takes it to the new
start.

**Form feed.** **Form Feed** on the printer's row turns the paper to the start of the next page, as the knob
does, and makes that the top of the page for the printer too. It goes to the first sheet that nothing is printed on: when
that is the one at the head, the paper goes back to its start, so no sheet is wasted. Use it after a program that leaves the
paper somewhere on a page. A line that wasn't ended is printed first. The files that **Record** names have the pages as
they came out, but a `.prn` has only the characters, and nothing of how the paper was moved.

**Seeing it print.** In Retrocore Desktop, **Show the Paper** on the printer's row, or the printer below the drives in
the activity bar, opens a window with the paper as it is printed on, line by line. A mark at the edge shows where the
head is, and the window follows it until you scroll away. With more than one printer, the window goes to the one whose
row was asked last.

The window's toolbar has **Form Feed**, **Save Pages As...** and **Close the File**, as the printer's row does, and
**Scroll with printing**, which goes back to the page being printed and keeps it in view. **Tractor feed edges** shows the paper with the strips of
holes that a tractor pulls it by, half an inch at each side, which tear off. They are only for looking at: the files have
the pages without them. The status bar has the page, how far down it the head is, and what the printer's file has.

**The speed.** Each printer takes the time that its original did, on the MX-80 80 characters a second and a fifth of a
second for a line feed, and the computer waits for it. With `printerSpeed` set to `full` it takes characters as fast as they
come.

## Word documents

The document has text, not a picture of it: the printer's modes become bold, italic, underlined, small, wide, tall and
colored text, in fonts with the printer's own characters that are stored in the file. A program that prints over what it has
printed is understood: the same characters again are bold, `_` underlines, `-` or `/` strikes out, and an accent goes
on its letter. Pictures are pictures, behind the text if there is some on them.

`printerLayout` says how the text is laid out:

- **`flowing`**, the default, is for editing. A printer isn't told what a paragraph is, so Retrocore works it out: a
  line goes on in the next one if the next one's first word wouldn't have fit on it. Blanks that a word processor put
  between words for a straight margin are taken out, and the paragraph is justified. Centred lines, indents, space
  between paragraphs, columns at tabs and page breaks are kept, and listings, tables and short lines stay as they are.
- **`printed`** keeps every line at its place on the page.

`printerFonts` says what the document has of the printer's fonts:

- **`used`**, the default, is the styles and modes that its text is in, so the file stays small. What you add to the
  document can be in others only where the fonts are installed.
- **`complete`** is all of every style and mode, to edit the document on another computer. An MX-80's four files take
  about 100 KB.

It is **Fonts in documents** among the settings, **Complete fonts in Word documents** on a Grappler+'s row, and `--fonts`
[for a saved file](#printing-a-saved-file). Word uses an installed font before the document's own of the same name.

**The modes in Word.** Text in one of the printer's modes, but for those that the printer's font doesn't have, has a
style named after it, such as MX-80 Compressed or FX-80 Elite. The styles are in Word's gallery and Styles pane to
give other text the mode too, each with a second one for the printer's own underline, if it has one: MX-80 Compressed
Underline, for example. A paragraph style, MX-80 Text, is the plain text. Bold and italic are Word's own buttons. In
justified paragraphs the underline is Word's, as the font's dots don't reach across blanks that Word has widened.

The whole document is written again after each sheet. If another program has changed it, or holds it open on Windows,
as Word does, it is left alone, the printer shows a warning, and the next sheet or closing the file tries again.

## Printing a saved file

The `retrocore` host prints a file of what a program sent, such as one that Record saved as `.prn`:

```
retrocore --print letter.prn letter.docx [--printer NAME] [--layout flowing|printed]
    [--fonts used|complete] [--paper margin|perforation] [--density 16.5] [--auto-lf]
retrocore --print font roman.ttf [--printer fx850] [--face roman] [--bold] [--italic]
retrocore --print fonts FOLDER [--since fonts.json] [--download name.zip]
```

The printer is one of the [options](#dot-matrix-printers) above, and `mx80` without it. The output is a `.pdf`, `.docx`
or `.txt` file. `--auto-lf` feeds the paper after each carriage return, as a file from a Model I needs; the DMP-100
always does. `--density` is for the Centronics 779. The second form writes the printer's characters as a TrueType font. The ZX Printer has none, and its rows go only
into a PDF.
The FX printers' face is `draft`, the FX-850 also has `roman` and `sans-serif`, and with `-prop` after it each is
proportionally spaced.
The ImageWriter's are `imagewriter` and `imagewriter-prop`, and the ImageWriter II's `draft`, `correspondence`,
`correspondence-prop`, `nlq` and `nlq-prop`.

The third form writes every printer's fonts into the folder: regular and bold, and italic where the printer's own
slanted characters differ. `index.html` there shows them in a browser, with every character, its dots and the font's
measures. `fonts.json` is for [the next release](#releasing-the-fonts), which `--since` checks against it, and
`--download` has the page link a file beside it.

A font is called by the printer, the face if the printer has several, and the natural size: MX-80 12pt or FX-850 Roman
12pt. One that has a width for each character has Prop before the size, such as FX-80 Prop 12pt. Word takes no more
than 31 characters, so the ImageWriter II is ImageWriter 2 and its correspondence quality is Corr. The font's details
have the words in full, such as FX-80 Proportional 12pt. Each has its printer's modes. The natural size of all of them
is 12 points: they are then as large as the printer prints them, with 6 lines and, unless they are proportional, 10
characters to the inch. A font's own description says so too.

### The MX-80's modes

MX-80 12pt has four files. Regular, Bold, Italic and Bold Italic are what an app's own bold and italic buttons pick; bold
is the printer's emphasized. Each has the other modes as stylistic sets, one for each mixture, as Word turns on one at a
time. In Word they are under Font, Advanced, and in CSS `font-feature-settings: "ss04"` is the fourth.

| Set | Mode | Set | Mode |
| --- | --- | --- | --- |
| 1 | Double Strike | 7 | Compressed Wide Double Strike |
| 2 | Wide | 8 | Superscript |
| 3 | Wide Double Strike | 9 | Subscript |
| 4 | Compressed | 10 | Compressed Superscript |
| 5 | Compressed Double Strike | 11 | Compressed Subscript |
| 6 | Compressed Wide | 12 | Slashed Zero |

The printer doesn't compress emphasized characters or make them small, so the bold files' sets 4 to 11 don't either.
The printer's underline, a row of dots by its ninth pin, is the font's discretionary ligatures: in Word, Ligatures:
Historical and Discretionary, and in CSS `"dlig"`. An app's own underline is a plain line. Word's Save As PDF keeps
text in a mode or underlined this way as text that can be copied; Print to PDF doesn't.

The font has the printer's 95 characters of ASCII, its symbols and its lines, and the letters that its own three accents
fit over: a, e, o, u and y. Dots are 0.32 mm across: a wire's 0.29 and 0.03 that the ink spreads.

### The FX-80's modes

FX-80 12pt has the same files, and the MX-80's sets under the same numbers, so text stays in its mode when its font is
changed from one to the other. It has six more, for 12 characters to the inch:

| Set | Mode | Set | Mode |
| --- | --- | --- | --- |
| 13 | Elite | 16 | Elite Wide Double Strike |
| 14 | Elite Double Strike | 17 | Elite Superscript |
| 15 | Elite Wide | 18 | Elite Subscript |

The FX-80 has small characters that are emphasized, and so has the bold file. It doesn't emphasize elite ones, so these are
the same in the bold file, and compressed ones are as wide as others there. Its superscripts and subscripts can also be
wide, which the font leaves out: Word has 20 sets, and these would need 24.

FX-80 Prop 12pt has the proportional characters. The printer always emphasizes them, so bold is as regular, and strikes them
once and in one size, so it has only sets 2, Wide, and 12, Slashed Zero.

The fonts have the FX-80's characters of other languages too, and the small letters that its accents ´, ` and ¨ fit over.
The underline is a row of dots below the head's nine. The JX-80 12pt fonts are the same but for the name.

### The FX-850's modes

Its faces are FX-850 Draft 12pt, FX-850 Roman 12pt and FX-850 Sans Serif 12pt, each also with Prop. The sets have the
FX-80's numbers, and there is one more: 19, Elite Compressed, 20 characters to the inch. What a font has of them is what
the printer mixes:

| Font | Sets |
| --- | --- |
| Draft | 1 to 19 |
| Roman and Sans Serif, which the printer doesn't strike twice | 2, 4, 6, 8 to 13, 15 and 17 to 19 |
| Draft Prop | 1, 2, 3, 8, 9 and 12 |
| Roman Prop and Sans Serif Prop | 2, 8, 9 and 12 |

The FX-850 emphasizes everything, so the bold files have every mode in bold, at its own width. Left out are wide
characters that are small too, elite compressed ones in any other mode as well, and those twice as high, which a larger
font size does. The fonts have the printer's 227 characters, with the accents, lines and signs of the IBM PC, and no letters
made with an accent. Its underline is the ninth pin's row.

### The Gemini-10X's modes

Gemini-10X 12pt has the FX-80's sets under the same numbers but for 12, as the printer has no zero with a slash: 1 to 11 and
13 to 18. It emphasizes only characters of the usual pitch, so all compressed and elite ones are the same in the bold file,
where the MX-80's compressed ones become as wide as others. Superscripts and subscripts of the usual pitch have their full
height in the bold file, struck twice, as on the MX-80.

The font has the printer's 95 characters of ASCII, its symbols and blocks, and the characters of its eight countries. Those
that aren't ASCII are upright in the italic files too, as the printer prints them. It has à, é, ü and others of its own;
only ë and ÿ are made, with its accent ¨. The x, N and n with a bar above and the T with a small x are at U+E000 to U+E003, as
Unicode has none.

### The Microlines' modes

Microline 80 12pt, Microline 82A 12pt and Microline 83A 12pt have the printers' pitches as the MX-80's sets: 2 is wide, 5 to
the inch, 4 is compressed, 16.5, and 6 is compressed wide, 8.3, which the Microline 80 doesn't have. The printers have no
emphasized, double-struck, slanted or small characters. The bold files are for programs that want one, and strike each dot
twice as an MX-80 does.

They have no underline either: a program prints a line of `_` over the text. So that is what the fonts' underline is, with
the gaps between the characters. The Microline 80's is the seventh pin's row, its last, and touches the letters.

The fonts have ASCII, with the Microline 80's arrows and overline as its own characters, and the 63 block graphics where Unicode
has them, U+1FB00 to U+1FB3B and ▌, ▐ and █, for 6 lines to the inch. à, è, ò, ù and ỳ are made with the printers' accent
`` ` ``. Left out is what the printers change at 8 lines to the inch: the shorter tails of eight characters, and lower
blocks. PDF pages have both.

### The Centronics 779's font

Centronics 779 12pt has set 4, compressed: the 16.5 characters to the inch at one end of the printer's density knob.
The font itself is the other end, 10, and Word narrows its characters for what is between. The printer has 64
characters, all capitals, and nothing else: no accents to print over them, no bold, and an underline only as a line of
`_`, in the seventh pin's row.

### The DMP-100's font

DMP-100 12pt has set 2, wide, and the printer's underline, right below the seventh dot. The bold files are for
programs that want one. à, è, ò, ù and ỳ are made with the printer's `` ` ``. A dot is 0.33 mm: seven tenths of the
space between two in the manual's figures, and the ink's spread. It is square there, and round in the font.

### The ImageWriters' modes

The ImageWriter has two fonts, ImageWriter 12pt and ImageWriter Prop 12pt, and the ImageWriter II five: Draft, Corr,
Corr Prop, NLQ and NLQ Prop. Their sets have the MX-80's numbers where the MX-80 has the mode, and the FX-80's for
elite:

| Set | What it is | Which fonts have it |
| --- | --- | --- |
| 2 | Wide | all but Draft |
| 4, 6 | Compressed, 17 to the inch, and compressed wide | the fixed ones, Draft without 6 |
| 8, 9 | Superscript and subscript | Corr and Corr Prop |
| 10, 11 | Compressed superscript and subscript | Corr |
| 12 | Slashed zero | all |
| 13, 15 | Elite, 12 to the inch, or the proportional elite, and elite wide | all, Draft without 15 |
| 17, 18 | Elite superscript and subscript | Corr and Corr Prop |
| 20 | 15 pitch, 15 to the inch, which other printers' fonts don't have | the fixed ones |

What Draft and NLQ don't have the printer doesn't either: it prints that in correspondence quality, and so do Word
documents, with Corr. Draft's bold files are for programs that want one. The other pitches, 9 and 13.4 to the inch,
and characters half as high are left to Word, which stretches the font's own for them. The underline has a dot in each
column, but in every other one in the draft, and bold strikes each dot again half a dot to the right, or a whole one
in the proportional fonts.

All the languages' letters are in each font, and only ë, ÿ and ỳ are made, with the accents where the printer has them
over its u. ImageWriter Prop has the dot of space that the printer leaves after each character, which wide ones don't
have twice. The dots are 0.38 mm on the ImageWriter and 0.33 on the ImageWriter II, whose wires are 0.35 and 0.3
(*Apple Technical Procedures: ImageWriter II*).

### Commodore's fonts

MPS-801 12pt, MPS-802 12pt and MPS-803 12pt have set 2, wide. The MPS-802's wider characters are left to Word, which
stretches the font's own. The printers have no bold and no underline, so the fonts have no dots for one; Word's own
line works. Reversed characters are white on black in Word. The fonts have both of the printers' character sets. Dots
are 0.33 mm, from the MPS-803's 0.3 mm wires. The other two printers' manuals don't say how large theirs are.

### Releasing the fonts

The fonts are released apart from Retrocore, as `retrocore-printer-fonts-<number>.zip` under the tag `fonts-<number>`, by
[`printer-fonts.yml`](../.github/workflows/printer-fonts.yml), which is run by hand from the Actions tab. As it comes it
only keeps the zip among the run's artifacts, to try; with **publish** checked, on main, it makes the release. The numbers
count the releases: 1, 2, 3.

It also puts the page that shows every font, with the downloads, on <https://jeremykuhne.github.io/Retrocore/printer-fonts/>,
by [`site.yml`](../.github/workflows/site.yml), which publishes the whole [web site](site/README.md).
The repository's Pages have to be on for that, once, with GitHub Actions as the source (Settings, Pages).

Each font has a version of its own, the same in its files, which goes up only when that font changes. Its name says that it
prints what the printer does, so whatever makes it more like the printer keeps the name:

| A change | What it takes |
| --- | --- |
| Any fix toward the printer: dots, widths, line height, the underline's place, a character that the printer never had. More characters, or a mode at the next free set | The next version, 1.1 after 1.0 |
| What isn't the printer's, but documents count on: a set's number or name, the natural size. A mode, the underline or a file taken away | A font with a new name, such as MX-80 12pt v2, and version 2.0. The old one stays in the release |

Word uses the font that is installed under the name, also for a document that was made with an older version. So a fix
to widths or to the line height, or a character less, can move line breaks, and the release's notes list the fonts that
have one.

The version is `Version` of the printer's `PrinterFont`, 1.0 where it isn't set. The release has `fonts.json`, with what
documents count on, and the next one is checked against it: it stops when a font has changed without a new version, or in a
way that needs a new name.

## The machines

A computer that leaves line feeds to the printer has the printer's switch for them on: a line feed after each carriage
return. The DMP-100 has no such switch, and feeds the paper after both, so from a computer that sends line feeds its
lines are twice as far apart.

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
| Apple IIc, Apple IIc Plus | Serial port 1 | the computer's |
| Apple IIgs | Port 1, the printer port | the computer's |
| | A Grappler+ card with its own `printer`, as on the Apple II | the card's |
| Macintosh 128K, 512K, Plus, SE and Classic | The printer port, for an ImageWriter | the computer's |
| IMSAI 8080 | The LIF, which `printer` fits | the computer's |
| Altair 8800 | The 88-C700, which `printer` fits | the printer's, or the computer's with `printerLineFeeds` `computer`, for CP/M |
| TI-99/4A | The RS232 card's first port, `RS232`, which `printer` fits | the computer's |
| MSX | The parallel port | the computer's |
| ZX Spectrum +2A and +3 | The printer port | the computer's |
| ZX Spectrum 16K, 48K, 128 and +2 | The ZX Interface 1's serial port, at `serialBaud`, which `printer` fits | the computer's |
| Amstrad CPC | The printer port, of seven bits | the computer's |
| IBM PC, PC XT, PC AT and 286 clone | The parallel port, `LPT1:`: the monochrome adapter's, or a Printer Adapter's with another | the computer's |
| IBM PCjr | The Parallel Printer Attachment, `LPT1:` | the computer's |
| Tandy 1000 and 1000 SX | The parallel port | the computer's |
| VIC-20, 64 and 128 | The serial bus, as device 4, or 5 with `printerUnit` | the printer's |
| ZX81, ZX80, Timex Sinclair 1000 and 1500, ZX Spectrum 16K, 48K, 128 and +2 | The expansion port, for a ZX Printer | none: it is sent dots |

An Epson or a Centronics on a serial port has a serial interface board, such as Epson made for theirs: 2K of characters
wait in it, and its busy line stops the computer before it is full. The DMP-100 has a serial port of its own, without a
buffer: the computer waits while it prints each line. The real one takes 600 or 1200 baud; Retrocore's takes the rate
that the machine sends at. Without the option, the port writes what is sent to a file as it comes.

What prints from each:

- **TRS-80s.** `LPRINT` and `LLIST` print from BASIC. TRSDOS on the Model II prints a directory with `DIR {PRT}`, LS-DOS
  with `DIR (P)`.
- **Color Computer and Dragon.** `LLIST` and `PRINT #-2`. A Color Computer sends about 60 characters a second at first:
  `POKE 150,41` has it send 120, with `"serialBaud": 1200` in the launch.
- **Atari 8-bit.** `LPRINT` and `LIST "P:"`.
- **BBC Micro.** Ctrl-B prints what the screen shows until Ctrl-C.
- **Apple II.** `PR#1` from BASIC, and Control-I for the Grappler+'s commands: `PRINT CHR$(9);"G"` prints the hi-res
  screen, and `PRINT CHR$(9);"S"` the text one. The card sends text with the eighth bit clear.
  With a DMP-100, `PRINT CHR$(9);"K";` leaves out the card's line feeds after the lines that a program prints, though
  not after the text screen's.
- **Apple IIgs.** `PR#1` from Applesoft. Its characters have the eighth bit set, which is italics on an Epson
  and symbols on the Gemini-10X: `PRINT CHR$(27);"="` has the printer clear the bit. An ImageWriter ignores it, the
  DMP-100 passes over such characters, and the Microlines print block graphics for them.
- **Macintosh.** Every program that prints, with Apple's ImageWriter driver ([Macintosh guide](Macintosh.md#printing)).
- **IMSAI.** CP/M's list device, as after Ctrl-P. CP/M 1.31 takes its printer from the switches as it boots, so it needs
  `"switches": 32768` too.
- **Altair.** `LPRINT` and `LLIST` in Extended and Disk BASIC, after `C` at `LINEPRINTER?`, and CP/M's list device
  ([Altair 8800](Altair8800.md#printing)).
- **TI-99/4A.** `LIST "RS232"`, and `OPEN #1:"RS232"` with `PRINT #1:`. The ROM sends 300 baud unless the name says
  more, such as `RS232.BA=9600`. The card's parallel port takes no printer, as its handshake isn't documented.
- **MSX.** `LPRINT` and `LLIST` in BASIC.
- **ZX Spectrum +2A and +3.** `LPRINT` and `LLIST` in +3 BASIC.
- **Earlier ZX Spectrums, on the ZX Interface 1.** `OPEN #3;"t"`, then `LPRINT` and `LLIST`
  ([ZX Spectrum](Spectrum.md#printing)).
- **ZX81, Timex Sinclairs and the earlier ZX Spectrums, on a ZX Printer.** `LPRINT`, `LLIST` and `COPY` in
  BASIC. A 128 or +2 does it in 48 BASIC, as its 128 BASIC prints on the serial port.
- **Amstrad CPC.** `PRINT #8` and `LIST #8` in BASIC. The port has no eighth bit, so codes from 128 up can't be sent.
- **IBM PC, PC XT, PC AT and 286 clone.** `COPY FILE.TXT LPT1:` in PC DOS, Ctrl+Print Screen at its prompt, Shift+Print Screen for the
  text on the screen, and `LPRINT` and `LLIST` in BASIC.
- **IBM PCjr.** The same, with Fn+E and Fn+P for the last two of DOS's keys.
- **Tandy 1000.** `COPY FILE.TXT LPT1:` in MS-DOS, and `LPRINT` and `LLIST` in GW-BASIC.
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

Its characters are those of the printer's ROM, which the manual's charts show too.

## The JX-80

It is an FX-80 with a color ribbon, from its *Quick Reference* card and Epson's *ESC/P Reference Manual*. Beyond the
FX-80's commands:

- Seven colors, with `ESC r` and a number, for text and pictures: 0 black, 1 magenta, 2 blue, 3 violet, 4 yellow, 5
  orange and 6 green. In BASIC, `LPRINT CHR$(27);"r";CHR$(1);"MAGENTA"`.
- The characters of two more countries: Norway, and a second set for Denmark.

The ribbon has black, magenta, blue and yellow. The other colors are two of them on top of each other, and so are
others that a program makes by printing over a line, which the manual says to do with the yellow first. The head
passes over a line once for each of the ribbon's colors in it, so a line in green takes twice as long as one in black.

## The FX-850

It has the FX-80's commands but for turning the paper back, and those of the *FX-850 User's Manual*:

- Near letter quality (`ESC x`), in Roman or Sans Serif (`ESC k`): each line is printed in two passes, the second
  between the dots of the first.
- Its characters, in draft too, are what the LX-810, Epson's smaller printer of the same time, prints with its ROM, as no
  FX-850's is known. The FX-850's manuals show the same shapes.
- Lines and blocks reach those of the next line, 1/6 inch lower, and keep their height as superscripts and subscripts.
- Characters twice as high (`ESC w`), 20 characters to the inch, and space between letters (`ESC SP`).
- Lines centred, at the right or at both margins (`ESC a`), and places to go to on a line (`ESC $`, `ESC \`).
- The IBM PC's accents, lines and symbols from 128 (`ESC t 1`; those from 128 to 159 after `ESC 6`), and four more
  countries.
- 220 characters a second, or 45 in near letter quality.

Its panel, its sheet feeder and its mode for IBM's commands are left out.

## The Gemini-10X

It has the commands and characters of the *Gemini-10X/15X User's Manual*. Many commands are the MX-80's, but not all, so
a program should be set up for a Star:

- 10, 12 or 17 characters to the inch (`ESC B`), either in double width; emphasized at 10 to the inch only, double
  strike, italics, underlining, superscripts and subscripts.
- Line feeds in steps of 1/144 inch, form lengths, a first line further down the page (`ESC R`), skipping the
  perforation, margins (`ESC M`, `ESC Q`), and tabs both ways, which count columns and lines from 1.
- Pictures of 60, 120 or 240 dots to the inch (`ESC K`, `ESC L`, `ESC y`, `ESC z`).
- Symbols and accents from 160, and blocks, lines and triangles to draw with from 224. The codes from 128 to 159 are the
  control codes again, not lines or italics.
- The characters of eight countries (`ESC 7`), characters that a program defines (`ESC *`, `ESC $`), and a macro of up
  to 16 codes (`ESC +`, `ESC !`).
- 120 characters a second, and moves the paper ten lines a second.

Its characters were drawn again from the manual's charts, and from those of its successor, the SG-10, for the letters of
other countries that the Gemini's manual names but doesn't chart. The countries' letters are upright in italics too. A Word document has
its x, N and n with a bar above, and its T with a small x, but Unicode has no characters for them, so a text file has
codes for private use there. The text behind a PDF's dots has only Latin-1 and the lines: the other symbols are
in the picture, but can't be searched.

## The Microline 80

It has the commands of the *Microline 80 Maintenance Manual*:

| Code | What it does |
| --- | --- |
| `CHR$(30)`, `CHR$(29)`, `CHR$(31)` | 10, 16.5 or 5 characters to the inch, for the whole line |
| `ESC 6`, `ESC 8` | 6 or 8 lines to the inch |
| `ESC A`, `ESC B` | long lines of 80, 132 or 40 characters, or short ones of 64, 105 or 32 in the middle of the paper |
| 128 to 255 | block graphics, two blocks by three, one for each of the lower six bits, as on a TRS-80's screen |

- Its head has seven pins, so no letter hangs below the line. The codes of `[`, `\`, `]` and `^` print arrows, up, down,
  left and right.
- 80 characters a second, from left to right only, and the computer waits until the head is back.
- It has no form feed. **Eject** takes the paper out.

The manual shows no character's dots. The capital letters and digits were drawn from a page that a Microline 80 printed
in 1980, and the others from Oki's charts for the 82A's character generator. Those show no `,`, `;`, `_` or overline for seven pins,
so these are the 82A's, moved up.

## The Microline 82A and 83A

They have the commands of their maintenance manuals, the same for both. Beyond the Microline 80's:

- Wide characters anywhere in a line (`CHR$(31)`, until `CHR$(30)` or `CHR$(29)`), 5 or 8.3 to the inch.
- Form feeds, pages of up to 99 lines (`ESC F` and two digits) that start where the paper is (`ESC 5`), and lines to
  skip (`ESC`, `CHR$(11)` and two digits).
- A vertical format: `CHR$(20)`, a space for each line, a channel from `1` to `<` after the spaces that lead to it, and
  `?` at the end. `CHR$(11)` and a channel then go to its next line.
- `CHR$(24)` clears the line, and `CHR$(19)` takes the printer off line until `CHR$(17)`. While it is off line, what
  comes is lost, unless the program looks at the printer's select line and waits; **Eject** selects it again.
- Nine pins, letters that hang below the line, and brackets instead of the arrows. The characters were drawn from the
  manuals' charts.
- 120 characters a second in both directions, and the next line is taken while one is printed.

The 83A prints on paper 14 7/8 inches wide, which comes out without its holes as pages of 13 7/8 by 11 inches: 136
characters to the line, or 224 at 16.5 to the inch. Its short lines have 80 or 132.

A line of block graphics moves the paper on by itself, on all three printers. The line feed after its carriage return
does nothing more, but a program that ends graphics with a carriage return alone needs no line feed.

The switches are as for the USA: a slash through the zero and pages of 11 inches. The other languages' characters are
left out.

## The Centronics 779

Radio Shack sold it as the TRS-80 Line Printer, 26-1150 with a roll of paper and 26-1152 with a tractor. It is built from
their operator's and service manuals, with the schematic in the second:

- 64 characters of 5 by 7 dots, drawn again from the operator's manual's chart: capitals, digits and signs. Small letters
  print as capitals.
- No commands. A carriage return prints the line. A line feed moves the paper, and characters before it that no carriage
  return has printed are lost. Every other control code is ignored.
- From 10 to 16.5 characters to the inch, by a knob at its rear: `printerDensity` in a launch, or **Print density** among
  the machine's choices. The head goes 8 inches, 80 characters at 10 to the inch and 132 at 16.5, and what is left of a
  line there is lost.
- 60 characters a second at 10 to the inch and 99 at 16.5, 21 full lines a minute.

Two of its ways surprise programs:

- **Blank lines.** A carriage return with nothing before it does nothing. On a Model I, `LPRINT` alone leaves no blank
  line, and `LPRINT " "` does. The Models III and 4 send a line feed instead.
- **The top of the page.** It has no form feed. A Model I's ROM sends line feeds instead for `LPRINT CHR$(11)` and
  `CHR$(12)`, by its own count of the lines on the page, and a Model III's or 4's does for `CHR$(12)`. Other computers'
  form feeds do nothing.

The paper is 8.5 by 11 inches, with the first line half an inch from the top. The manuals don't say how large the pins are
or how far apart, so they are as Epson's.

## The DMP-100

Radio Shack sold it (26-1253) for the TRS-80s and the Color Computer, and Seikosha made it. A single hammer strikes
the dots, one by one, against a platen with ridges that turns behind the paper. It has the commands of the *DMP-100
Operation Manual*, in `CHR$` codes:

| Code | What it does |
| --- | --- |
| 13 or 10 | Prints the line and feeds the paper |
| 26 | Prints the line without a feed |
| 30, 31 | Characters, 10 to the inch, or twice as wide |
| 15, 14 | Underlines, and stops |
| 18 | Pictures: each code from 128 is a column of seven dots, the lowest bit the top one |
| 28, *n*, *code* | Repeats a column *n* times, 0 for 256 |
| 16, two digits | Goes to a character's position on the line, `"00"` to `"79"` |
| 27, 16, *h*, *l* | Goes to a dot's position, 256 × *h* + *l*, 0 to 479 |

- Its letters are five dots wide and seven high, and none hangs below the line. The manual shows the dots of three. The
  rest are drawn from the charts in the manual of Seikosha's own GP-100, whose three are the same.
- Pictures have 60 dots to the inch across and 63 down. In that mode lines are 1/9 inch apart, so that they join.
- A full line prints at once, so 80 characters and a carriage return leave a blank line, and there is no form feed.
- It prints 50 characters a second, but always from the left, with a start and a way back for each line: 27 full lines a
  minute. An underlined line takes twice as long.
- Where its manuals leave something open, such as what `CHR$(26)` does with an underline, the choice is in the comments
  of [`Dmp100Printer`](../src/Retrocore.Machines.Chips/RadioShack/Dmp100Printer.cs).

## The ImageWriter

Apple's first, from the *Apple ImageWriter User's Manual, Part I: Reference*:

- Six pitches from 9 to 17 characters to the inch and two proportional ones, in double width, bold and underlined.
- The characters of seven languages, drawn again from the manual's charts, and up to 175 that a program defines.
- Line feeds in steps of 1/144 inch, up or down, forms with vertical tabs, up to 32 tabs, and a margin.
- Pictures of 72 to 160 dots to the inch, as its pitches are.
- 120 characters a second.

The first line is half an inch from the top of the paper.

## The ImageWriter II

It has the ImageWriter's commands but for the forms with vertical tabs, and more, from the *Apple ImageWriter II
Technical Reference Manual*:

- Three qualities (`ESC a`): draft at 250 characters a second, which it starts with, correspondence at 180, whose
  letters are the first ImageWriter's, and near letter quality at 45, in two passes. What draft or near letter quality
  don't have, such as bold in draft, prints in correspondence quality.
- **Color** (`ESC K`), from a ribbon with yellow, magenta, cyan and black, which mix to orange, green and purple. Text
  and pictures are colored in the PDF, in the Word document and on the paper's window.
- Superscripts, subscripts (`ESC x`, `ESC y`) and letters of half the height (`ESC w`).
- MouseText (`ESC &`), the Apple II's symbols for drawing windows and menus, and Danish.
- Forms of any length (`ESC H`), and skipping the perforation.
- It says what it is when a program asks (`ESC ?`), by which the Macintosh's driver knows it.

The first line is an inch from the top, as with the paper under its bail, and the Macintosh turns the paper back by
about half an inch before it prints. From Applesoft on an Apple IIgs, this prints in near letter quality and orange:

```
PR#1
PRINT CHR$(27);"M";CHR$(27);"K4";"HELLO"
```

Its switches are as they left the factory. The sheet feeder, the 32K buffer and the AppleTalk card are left out, and so
are the buttons on its panel.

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

`CHR$(147)` starts paging, with three blank lines at the top and the bottom of each page, and `CHR$(19)` goes to the
next page and stops it. Each `CHR$(14)` makes characters one usual width wider.

**Text and Word.** The graphics characters of Commodore's three printers come out as Unicode's, mostly its box
drawing, block and *Symbols for Legacy Computing* characters. Word has reversed ones white on black, and text has them
as usual ones. The characters are from the manuals'
charts and prints, and the MPS-802's from its ROM. A `.prn` file has `CHR$(31)`, which none of the printers uses, before each change of the secondary
address, so that it prints the same again.

## The ZX Printer

Sinclair's printer for the ZX81 and the Spectrum, on black paper with a coat of aluminium. A belt carries two styluses
across the paper, and the computer has a spark burn the coat away for each black dot: 256 to a row, as many as the
screen has. It knows no characters. The computer's ROM draws each row from its own font, or from the screen for `COPY`,
while the belt runs, and waits for every dot.

It is made from Ferranti's drawings of its chip, the circuit diagram, the *Service Manual* and the technical appendix of
Sinclair's *Operating Instructions*, whose times it keeps: 32 ms for a row and 16 ms until the next stylus, but the
ROMs slow the motor for the last two rows of what they print, so a line of text takes 0.8 seconds and a `COPY` just under 9.

- **The paper** is 100 mm wide, with the dots in 92 mm of it. The file shows it white with black dots. The real one comes on a
  roll: here it is cut every 8 inches, 71 lines of text, about a second after the printer has moved on to the next sheet and stopped.
  The first line is about a quarter of an inch down, or at the edge with `printerPaper` `perforation` in a launch.
  **Form Feed** goes to the next sheet, where the real one's feed button runs the paper on for as long as it is held. No
  document gives the space between rows; the dots here are as high as they are wide.
- **Files.** It is sent only dots, so there is no text for Word or a `.txt` file: **Record** makes a PDF of a `.pdf`, and any other name,
  such as a `.prn`, gets the rows, 32 bytes each, the first dot in the first byte's highest bit. `retrocore --print` makes a PDF of that, with
  `--printer zxprinter`.
- **`printerSpeed` `full`** has each dot due as soon as the computer asks, so the ROM prints as fast as it can.
