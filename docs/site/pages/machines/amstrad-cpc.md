---
title: Amstrad CPC
maker: Amstrad
group: Britain
order: 4
years: 1984 and 1985
machines: cpc464, cpc664, cpc6128
search: cpc 464
border: #000080
screen: amstrad-cpc.png
ready: It is ready when you see **Ready**.
end: When the picture is finished, press any key to get back to your program.
change: For more rays, type this line:
line: 20 FOR x=0 TO 639 STEP 4
summary: One plug for the computer, its recorder and a color monitor, all in one box from the shop.
guide: AmstradCpc.md
---
```listing
10 MODE 0
20 FOR x=0 TO 639 STEP 8
30 MOVE 320,200
40 DRAW x,399,1+(x/8) MOD 15
50 MOVE 320,200
60 DRAW 639-x,0
70 NEXT
80 WHILE INKEY$="":WEND
RUN
```

## Keys that differ

**Esc** pauses a BASIC program, and a second Esc stops it. The function keys are **F1** to **F10**, the last one for f0.

## Disks and tapes

The 664 and 6128 have a disk drive inside, and the 6128 runs CP/M Plus from its disk. The 464 has a cassette recorder.
