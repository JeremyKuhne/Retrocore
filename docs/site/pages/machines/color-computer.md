---
title: Color Computer
maker: Radio Shack
group: Tandy and Radio Shack
order: 3
years: 1980 to 1991
machines: coco1, coco2, coco3, cp400, mx1600, color64, cd6809, microsep1600, microsep3
search: color computer 2
pick: TRS-80 Color Computer 2
border: #30d200
ink: #082400
screen: color-computer.png
ready: It is ready when you see **OK**.
end: When the picture is finished, press any key to get back to your program.
change: To fill the picture in, type this line:
line: 20 FOR X=0 TO 255 STEP 2
summary: The CoCo: a TRS-80 in name only, with color, a fine processor and a very green screen.
guide: Coco.md
---
```listing
10 PMODE 3,1:PCLS:SCREEN 1,0
20 FOR X=0 TO 255 STEP 5
30 COLOR 2+INT(X/90)
40 LINE(X,0)-(255-X,191),PSET
50 NEXT X
60 IF INKEY$="" THEN 60
RUN
```

## Its relatives

The [Dragon](dragon.md) is the British relative, and the MX-1600, CP 400, Color 64, CD-6809 and Micro-SEP are Brazilian and Mexican ones. They
take the same program.

## Keys that differ

**Esc** is BREAK, which stops a program, and **Home** is CLEAR.
