---
title: Atari 400, 800, XL and XE
homeName: Atari 800
homeYear: 1979
short: 400, 800, XL and XE
maker: Atari
group: Atari
order: 1
home: 4
years: 1979 to 1985
machines: atari800, atari400, atari800xl, atari600xl, atari1200xl, atari65xe, atari130xe
search: atari 800
border: #0a0a0a
screen: atari-8-bit.png
ready: It is ready when you see **READY**.
end: When the picture is finished, press any key to get back to your program.
change: For sixteen shades of one color, type this line:
line: 10 GRAPHICS 9
summary: Home computers from a maker of games, with chips of their own for pictures and sound.
guide: Atari800.md
---
```listing
10 GRAPHICS 11
20 FOR X=0 TO 79
30 COLOR 1+INT(X/6)
40 PLOT X,0
50 DRAWTO 79-X,191
60 NEXT X
70 OPEN #1,4,0,"K:"
80 GET #1,K
RUN
```

## Keys that differ

| Yours | The Atari's |
| --- | --- |
| F2, F3 and F4 | Start, Select and Option |
| Pause | Break, which stops a BASIC program. Without that key, use **System Reset** under the keyboard icon, which keeps the program |
| Arrow keys and Ctrl | A joystick and its button, once you turn it on with **Joystick** at the bottom of the window |

## Games

Drop a cartridge (`.car` or `.rom`), a disk (`.atr`) or a program (`.xex`) on the window. Retrocore starts it without BASIC, because most need that.
[Using disks and tapes](../disks-and-tapes.md)
