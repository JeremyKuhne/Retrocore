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
| 1 | Grappler+, with an Epson JX-80 on it, whose pages start at the perforation |
| 6 | Disk II controller, with The Print Shop Color in drive 1; drive 2 is empty, for a data disk |

The computer is an original IIe (6502, 128 KB). The machine is `Documents\Retrocore\Machines\Print Shop Color`, with its
own copy of The Print Shop's disk.

**The paper.** The Print Shop wants the print head at the paper's perforation, and Retrocore's paper is usually loaded half an
inch further on, where a sign would run onto a second sheet. So **Start pages at the perforation** is on for the printer, on
the Grappler+'s row. If something else moved the paper, such as SETUP's test, **Form Feed** on the printer's row
puts it right.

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

It then prints a line in color as a test, which moves the paper: choose **Form Feed** on the printer's row. Save
the disk from its drive in Retrocore, which keeps the answers in its file. A copy of that file named `The Print Shop Color side A,
set up for the JX-80.woz`, beside the script's download in `Retrocore\print-shop-color\disks`, is what `-Reset` starts from, so
the answers are kept then too.

## A color sign

1. Choose **Save Pages As...** on the printer's row, and a `.pdf` file. What was printed before is in it too.
2. **SIGN**, **DESIGN YOUR OWN**, and a border, such as **STARS**.
3. **BY PICTURE**, **XMAS TREE**, **MEDIUM**, **CUSTOM LAYOUT**: Return on 1, 2, 4 and 5, then on **DONE**.
4. The font **BLOCK**. Return to the sixth line, Control-S for large letters, `HAPPY`, Return, Control-S, `HOLIDAYS`, and
   Return until it asks to center the text: **YES**.
5. **CHOOSE COLORS**: the arrows go to an item, and Space changes its color: black, red, orange, yellow, green, blue,
   purple, rainbow and clear. Try a red border, green graphics and a rainbow font, then Return.
6. **PRINT**. The page is in the PDF about a second after it is done.

The Apple works out the page for a few minutes at its own speed; a faster machine speed in Retrocore shortens it.
