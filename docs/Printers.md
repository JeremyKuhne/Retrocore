# Dot matrix printers

The `printer` option of a launch, or **Printer** among the machine's choices, connects a printer to a computer's
parallel port, and what it prints comes out as pages. The Macintosh's own printer, on its serial port, is in the
[Macintosh guide](Macintosh.md#printing).

| Printer | Option | Machines |
| --- | --- | --- |
| Epson MX-80 with Graftrax Plus | `mx80` | TRS-80 Model I with the Expansion Interface, Kaypro II and 4, Atari ST family |

Without a printer, the port writes the characters a program sends to a file as they come ([Devices](Devices.md)).

**Record** on the printer names a `.pdf` file. It has every page so far each time a sheet comes out, and the sheets
that came out before it was named go into it too. The dots are where the print head put them, round and as large as its
pins, and the text behind them can be searched and copied.

**The last sheet** comes out about a second after the paper has moved past it. A program that ends without a form feed
leaves it in the printer: `LPRINT CHR$(12)` in BASIC brings it out.

**The speed.** The printer takes the time that Epson's did, 80 characters a second and a fifth of a second for a line
feed, and the computer waits for it. With `printerSpeed` set to `full` it takes characters as fast as they come.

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
