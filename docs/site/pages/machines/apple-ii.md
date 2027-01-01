---
title: Apple II family
short: Apple II family
homeName: Apple IIe
homeYear: 1983
maker: Apple
group: Apple
order: 2
home: 1
years: 1977 to 1993
machines: apple2-iie-enhanced, apple2-iie, apple2-iic, apple2-iic-plus, apple2-iiplus, apple2-ii
search: apple iie
border: #000
screen: apple-ii.png
ready: It is ready when you see **]**. Is yours a IIc, or the first Apple II? [Read this first](#the-iic-and-the-first-apple-ii). On an Apple II or II Plus, type in capitals. They have no lowercase.
end: When the picture is finished, press any key to get back to your program.
change: For twice as many rays, type this line again with a 2 at the end:
line: 20 FOR X = 0 TO 279 STEP 2
summary: The II, II Plus, IIe, IIc and IIc Plus, with color graphics and BASIC built in.
guide: Apple2.md
---
```listing
10 HGR2
20 FOR X = 0 TO 279 STEP 4
30 HCOLOR= 1 + INT (X / 40)
40 HPLOT 140,96 TO X,0
50 HPLOT 140,96 TO 279 - X,191
60 NEXT
70 GET A$: TEXT
RUN
```

## The IIc and the first Apple II

**Apple IIc and IIc Plus:** they have a disk drive inside, and wait for a disk. Press **Ctrl+F12** (Control+F12 on a Mac) for BASIC instead.

**Apple II:** the first one starts with a screen of @ signs and a **\***, its monitor. Press **Ctrl+B** and then Enter for BASIC, whose **>** says that it is Integer BASIC. It
has whole numbers only, and can't run this program.

## Disks

The Apple II's disks come as `.dsk`, `.do`, `.po`, `.nib` and `.woz` files. An Apple IIe starts without drives here, so that BASIC is
there at once. When a disk needs one, Retrocore offers to add them. [Using disks and tapes](../disks-and-tapes.md)
