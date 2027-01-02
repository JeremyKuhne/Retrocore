---
title: IBM PC
maker: IBM
group: IBM
order: 1
home: 7
years: 1981
machines: ibmpc
search: ibm pc
border: #000
screen: ibm-pc.png
ready: It tests its memory for about a minute, as it did then, with only a cursor to see. It is ready when you see **Ok**.
end: When the picture is finished, press any key to get back to your program.
change: For lines instead of boxes, type this line:
line: 40 LINE (X,X\2)-(319-X,199-X\2),C
summary: The one that became the standard, with the BASIC it had before you bought DOS.
guide: IbmPc.md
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

## DOS

With a PC DOS disk it starts DOS instead of BASIC. Retrocore has no DOS. Drop your disk's file, mostly `.img` or `.ima`, on the window, and choose drive A if Retrocore asks. If the PC is
on already, press **Ctrl+F12** (Control+F12 on a Mac) to reset it, and it starts from the disk.
[Using disks and tapes](../disks-and-tapes.md)

## Keys that differ

**Ctrl+Pause** is Break, which stops a program.

To spend less time on the memory test, give it less memory: open **Built In** in the machine's pane, and change **Memory**. With 64 KB it is ready
in about 20 seconds.
