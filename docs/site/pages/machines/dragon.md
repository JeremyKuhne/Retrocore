---
title: Dragon
maker: Dragon Data
group: Britain
order: 6
years: 1982 to 1985
machines: dragon32, dragon64, tano64, dragon200, dragon200e
search: dragon 32
border: #bfc8ad
ink: #1b2012
screen: dragon.png
ready: It is ready when you see **OK**.
end: When the picture is finished, press any key to get back to your program.
change: For rounder ovals, type this line:
line: 40 CIRCLE(128,96),R,1,.7
summary: A Welsh computer with a good keyboard and the BASIC of the Color Computer.
guide: Dragon.md
---
```listing
10 PMODE 4,1:PCLS:SCREEN 1,1
20 FOR R=6 TO 90 STEP 6
30 CIRCLE(128,96),R
40 CIRCLE(128,96),R,1,.4
50 NEXT R
60 IF INKEY$="" THEN 60
RUN
```

Tano sold it in the United States, and Eurohard in Spain made the Dragon 200 and 200-E.

The Dragon is close to Radio Shack's [Color Computer](color-computer.md), and most BASIC programs run on both.

**Esc** is BREAK, which stops a program, and **Home** is CLEAR.
