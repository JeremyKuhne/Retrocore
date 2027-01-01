---
title: TRS-80 Models I, III and 4
homeName: TRS-80 Model I
homeYear: 1977
maker: Radio Shack
group: Tandy and Radio Shack
order: 1
home: 3
years: 1977 to 1983
machines: trs80-model1-level2, trs80-model1-level1, trs80-model3, trs80-model3-level1, trs80-model4, trs80-model4p
search: trs-80 model 1
border: #101010
screen: trs-80.png
ready: It asks **MEM SIZE?** Press Enter, and it is ready when you see **READY**.
end: When the picture is finished, press any key to get back to your program.
change: For twice as many waves, type these two lines:
line: 30 SET(X,24-20*SIN(X/5))|40 SET(X,24-20*COS(X/5))
summary: Radio Shack's black-and-white home computers, sold in thousands of its own shops.
guide: Trs80ModelI.md
---
```listing
10 CLS
20 FOR X=0 TO 127
30 SET(X,24-20*SIN(X/10))
40 SET(X,24-20*COS(X/10))
50 NEXT X
60 IF INKEY$="" THEN 60
RUN
```

## The Model III

It asks **Cass?** before **Memory Size?** Press Enter for each. The same program runs on it.

## The Model 4 and 4P

They wait for a system disk, such as TRSDOS 6, and show **Diskette?** until they have one. Drop its file on the window.
[Using disks and tapes](../disks-and-tapes.md)

## Level I

The first Model I had a smaller BASIC, Level I, which has no `SIN` or `INKEY$`. Change lines 30, 40 and 60 to `SET(X,X/3)`, `SET(127-X,X/3)` and `GOTO 60`.

## Keys that differ

**Esc** is BREAK, which stops a program, and **Home** is CLEAR.
