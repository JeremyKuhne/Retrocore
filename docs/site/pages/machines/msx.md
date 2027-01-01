---
title: MSX
maker: Spectravideo, Yamaha, Philips and Panasonic
group: More home computers
order: 2
years: 1984 to 1990
machines: msx, cx5m, nms8250, fsa1wx, fsa1st
search: svi-728
pick: Spectravideo SVI-728
border: #5455ed
screen: msx.png
ready: It is ready when you see **Ok**.
end: When the picture is finished, press any key to get back to your program.
change: For many more circles, type this line:
line: 20 FOR R=4 TO 92 STEP 2
summary: The home computer of Japan, the Netherlands, Spain and Brazil, from a dozen makers.
guide: Msx.md
---
```listing
10 SCREEN 2
20 FOR R=4 TO 92 STEP 4
30 CIRCLE(128,96),R,2+(R/4) MOD 14
40 NEXT R
50 A$=INPUT$(1)
RUN
```

## One standard, many makers

MSX was a standard that many makers built to, each with the same BASIC and the same cartridges. Retrocore has one of each generation, and Yamaha's computer
for music. The Philips is an MSX2, the two Panasonics are a Japanese MSX2+ and a turbo R, and this program runs on all of them.

## Keys that differ

**Ctrl+C** stops a program, **Pause** is STOP, and **End** is SELECT.
