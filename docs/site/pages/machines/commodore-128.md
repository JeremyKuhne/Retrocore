---
title: Commodore 128
maker: Commodore
group: Commodore
order: 4
years: 1985
machines: c128
search: c128
border: #9ad284
ink: #14240d
screen: commodore-128.png
ready: It is ready when you see **READY.**
end: When the picture is finished, press any key to get back to your program.
change: For twice as many curves, type this line:
line: 20 FOR R=4 TO 96 STEP 2
summary: Three computers in one: a 128 with a far better BASIC, a whole Commodore 64, and a CP/M machine.
guide: C128.md
---
```listing
10 GRAPHIC 1,1
20 FOR R=4 TO 96 STEP 4
30 CIRCLE 1,160,100,R,100-R
40 NEXT
50 GETKEY A$: GRAPHIC 0
RUN
```

## Its other two modes

Type `GO64`, and `Y` to its question, and the 128 becomes a [Commodore 64](commodore-64.md). Started with a CP/M disk in its drive, it runs CP/M on its second
processor.

## Keys that differ

**Esc** is the 128's Run/Stop, which stops a program. Its own ESC key, and the others that a PC lacks, are buttons under the keyboard icon.
The button with the display's name shows the 80-column screen.
