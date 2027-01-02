---
title: IBM PC AT and 286 clone
short: PC AT and 286 clone
maker: IBM
group: IBM
order: 4
years: 1984
machines: ibmpcat, clone286
search: ibm pc at
border: #000
screen: ibm-pc.png
ready: It tests its memory first, with only a cursor to see. It is ready when you see **Ok**.
end: When the picture is finished, press any key to get back to your program.
change: For lines instead of boxes, type this line:
line: 40 LINE (X,X\2)-(319-X,199-X\2),C
summary: IBM's faster PC, which the whole industry copied.
guide: IbmPcAt.md
---
```listing
10 SCREEN 1: KEY OFF: CLS
20 FOR X=0 TO 192 STEP 6
30 C=1+(X\6) MOD 3
40 LINE (X,X\2)-(319-X,199-X\2),C,B
50 NEXT X
60 A$=INPUT$(1)
RUN
```

## The 286 clone

It is a faster AT of about 1990, as many makers sold, and starts in a second. It has no BASIC inside, so **it needs a system disk** with PC DOS or MS-DOS, as a file.
Without one it says **No disk to start from**. Drop the disk's file on the window, choose drive A if Retrocore asks, and press **Ctrl+F12** to reset a machine that is on. [Using disks and tapes](../disks-and-tapes.md)
