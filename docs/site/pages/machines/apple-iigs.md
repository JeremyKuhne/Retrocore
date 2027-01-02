---
title: Apple IIgs
maker: Apple
group: Apple
order: 3
years: 1986
machines: apple2gs, apple2gs-rom03
search: iigs
border: #2222ff
screen: apple-iigs.png
ready: It looks for a disk, and then says **Check startup device!** Press **Ctrl+F12** (Control+F12 on a Mac) for BASIC. It is ready when you see **]**.
end: When the picture is finished, press any key to get back to your program.
change: For twice as many rays, type this line again with a 2 at the end:
line: 20 FOR X = 0 TO 279 STEP 2
summary: The last of the Apple IIs: a faster processor, thousands of colors and a synthesizer, and it still runs the old programs.
guide: AppleIIgs.md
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

## Its own system

The program above is an Apple II's, which every IIgs runs too. For its own desktop it needs a disk with GS/OS or ProDOS 16, which
Retrocore doesn't have. Drop the disk's file on the window to start it. [Using disks and tapes](../disks-and-tapes.md)
