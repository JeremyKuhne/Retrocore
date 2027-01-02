---
title: IBM PCjr
maker: IBM
group: IBM
order: 3
years: 1984
machines: pcjr
search: pcjr
border: #000
screen: pcjr.png
ready: It shows a colorful IBM and tests its memory. It is ready when you see **Ok**.
end: When the picture is finished, press any key to get back to your program.
change: For patterns instead of blocks, type this line:
line: 40 PRINT CHR$(176+INT(4*RND));
summary: IBM's computer for the home, with color and sound, which didn't last long.
guide: Pcjr.md
---
```listing
10 WIDTH 40:KEY OFF:CLS
20 COLOR 1+INT(15*RND)
30 LOCATE 1+INT(24*RND),1+INT(39*RND)
40 PRINT CHR$(219);
50 IF INKEY$="" THEN 20
RUN
```

## DOS and cartridges

It starts cartridges, and PC DOS 2.10 from a disk. Drop the file on the window. If the PCjr is on already and you put a disk in its drive, press **Ctrl+F12** to start from it. [Using disks and tapes](../disks-and-tapes.md)

The real keyboard had no function keys, and made them with Fn and a digit. Here **F1** to **F10** do it, and **Ctrl+Pause** is Break.
