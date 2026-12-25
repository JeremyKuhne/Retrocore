# The Print Shop in color, on a JX-80

A demo: The Print Shop Color on an Apple IIe, printing in color on an [Epson JX-80](../../../docs/Printers.md#the-jx-80).
It needs Windows, PowerShell 7 and the .NET SDK that builds Retrocore ([Development.md](../../../docs/Development.md)).

```powershell
.\sample\iie\print-shop\Start-PrintShop.ps1
```

[`Start-PrintShop.ps1`](Start-PrintShop.ps1) builds Retrocore, fetches the disk, makes the machine and starts it in
Retrocore Desktop. Run it again to go back to the same machine. `-Reset` makes the machine and its disk again, and
`-RealSpeed` has the printer print as fast as a JX-80 did.

## The machine

| Slot | Card |
| --- | --- |
| 1 | Grappler+, with an Epson JX-80 on it |
| 6 | Disk II controller, with The Print Shop Color in drive 1; drive 2 is empty, for a data disk |
| 7 | Disk II controller, with a disk that turns the paper to the top of a page |

The computer is an original IIe (6502, 128 KB). The machine is `Documents\Retrocore\Machines\Print Shop Color`, with its
own copy of The Print Shop's disk.

**The paper.** The Print Shop wants the print head at the paper's perforation, and Retrocore's paper starts half an inch
further on, so a sign would run onto a second sheet. The machine starts from slot 7, whose disk
([`PaperAlignment.asm`](PaperAlignment.asm)) feeds 10.5 inches and goes on to The Print Shop. So the first sheet is
blank, and every page after it is in place. **Eject** puts new paper in half an inch down again, so restart the machine
after it. Restart with Retrocore's button, which puts in new paper too, not with Control-Reset, which doesn't.

## The disk

*The Print Shop Color* (Broderbund, 1986, by David Balsam and Martin Kahn of Pixellite Software) is the first Print Shop
for the Apple II that prints in color; the one from 1984 has you change the ribbon for each color. The script fetches the
Internet Archive's copy, [The Print Shop Color (woz-a-day collection)](https://archive.org/details/wozaday_The_Print_Shop_Color),
and checks it. It is not part of Retrocore and has its owners' copyright.

A disk fresh from there has to be told of the ribbon once. Choose **SETUP**:

| Question | Answer |
| --- | --- |
| Which printer do you have? | `EPSON, PANASONIC, CITIZEN, JUKI 5510` |
| What type of ribbon? | `FOUR COLOR` |
| Which printer interface do you have? | `GRAPPLER +` |
| Printer interface in what slot? | `1` |
| How many disk drives? | `2` |

It then prints a line in color as a test, which moves the paper. Save the disk from its drive in
Retrocore, which keeps the answers in its file, and restart the machine before printing a page.

## A color sign

1. Choose **Record** on the printer, and a `.pdf` file. What was printed before is in it too.
2. **SIGN**, **DESIGN YOUR OWN**, and a border, such as **STARS**.
3. **BY PICTURE**, **XMAS TREE**, **MEDIUM**, **CUSTOM LAYOUT**: Return on 1, 2, 4 and 5, then on **DONE**.
4. The font **BLOCK**. Return to the sixth line, Control-S for large letters, `HAPPY`, Return, Control-S, `HOLIDAYS`, and
   Return until it asks to center the text: **YES**.
5. **CHOOSE COLORS**: the arrows go to an item, and Space changes its color: black, red, orange, yellow, green, blue,
   purple, rainbow and clear. Try a red border, green graphics and a rainbow font, then Return.
6. **PRINT**. The page is in the PDF about a second after it is done, behind the blank first sheet.

The Apple works out the page for a few minutes at its own speed; a faster machine speed in Retrocore shortens it.
