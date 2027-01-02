---
title: VIC-20
maker: Commodore
group: Commodore
order: 2
years: 1981
machines: vic20
search: vic-20
border: #35f9f6
ink: #10212c
screen: vic-20.png
ready: It is ready when you see **READY.**
end: Press **Esc**, the VIC's Run/Stop key, to stop it.
change: For shapes instead of blocks, type this line:
line: 40 POKE 7680+X,64+32*RND(1)
summary: The first computer to sell a million: 22 letters to a line, eight colors and 5 KB of memory.
guide: Vic20.md
---
```listing
10 PRINT CHR$(147)
20 X=INT(506*RND(1))
30 POKE 38400+X,8*RND(1)
40 POKE 7680+X,160
50 GOTO 20
RUN
```

## Cartridges and tapes

Most of what was sold for the VIC-20 came on cartridges and cassettes. Drop the file of a cartridge or tape on the window to start it.
[Using disks and tapes](../disks-and-tapes.md)
