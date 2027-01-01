---
title: IBM PC XT
maker: IBM
group: IBM
order: 2
years: 1983 and 1986
machines: ibmpcxt
search: pc xt
border: #000
screen: ibm-pc.png
ready: It counts its memory on the screen first, up to **640 KB OK**, which takes about a minute, as it did then. It is ready when you see **Ok**.
end: When the picture is finished, press any key to get back to your program.
change: For lines instead of boxes, type this line:
line: 40 LINE (X,X\2)-(319-X,199-X\2),C
summary: The PC with room for more cards, and the first with a hard disk.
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

With a PC DOS disk it starts DOS instead of BASIC. You need the disk's file, mostly `.img` or `.ima`. Drop it on the window, and choose drive A if Retrocore asks. If the XT is
on already, press **Ctrl+F12** (Control+F12 on a Mac) to reset it, and it starts from the disk. The drives take 360K disks. For 720K disks, see [the XT of 1986](#the-xt-of-1986).
[Using disks and tapes](../disks-and-tapes.md)

## A hard disk

The hard disk is what made an XT. To set one up, you need a PC DOS disk, 2.00 or later.

1. With the machine off, select **+** beside **Expansions** in its pane, and choose **IBM Fixed Disk Adapter**. [Set up a machine](../set-up-a-machine.md)
2. In the first hard disk's row, under **Disks, Tapes and Cartridges**, make a new disk of 10 MB, the size that the XT came with. It also takes 5, 16 and 26 MB.
3. Put the DOS disk in drive A, start the machine, and type `FDISK`. Take its first choice, and the machine restarts.
4. Type `FORMAT C: /S`. Then take the DOS disk out, and the XT starts from its hard disk.

With the adapter and no hard disk in it, the XT shows **1701**. Press **F1** to continue.

## The XT of 1986

IBM sold a last XT with a new BIOS, the 101-key keyboard, and drives for 3½-inch disks. To have that one, open **Built In** in the pane with the machine off, and set **BIOS** to **1986**.

- For 720K disks, also set **Diskette drives** to **5.25-inch and 3.5-inch**. Drive B then takes them. PC DOS can use them from 3.20 on.
- A new hard disk for it is 10 or 20 MB.

## What differs from the PC

It counts its memory where the PC shows only a cursor, and it has no cassette port. So the BASIC that it starts in can't save a program, but the BASIC on a DOS disk can.

**Ctrl+Pause** is Break, which stops a program. For a shorter memory test, open **Built In** in the pane, and change **Memory**.
