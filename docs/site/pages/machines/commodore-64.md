---
title: Commodore 64
maker: Commodore
group: Commodore
order: 3
home: 2
years: 1982
machines: c64
search: c64
border: #6c5eb5
screen: commodore-64.png
ready: It is ready when you see **READY.**
end: Press **Esc** to stop it.
change: To make the maze lean to one side, type this line:
line: 10 PRINT CHR$(205.3+RND(1));
summary: 64 KB, sixteen colors, sprites and a sound chip that people still write music for.
guide: C64.md
---
```listing
10 PRINT CHR$(205.5+RND(1));
20 GOTO 10
RUN
```

## Keys that differ

| Yours | The Commodore 64's |
| --- | --- |
| Esc | Run/Stop, which stops a BASIC program |
| Home, and Shift+Home | Home, and clear the screen |
| Insert and Backspace | Inst and Del |
| Arrow keys and Ctrl | A joystick and its button, once you turn it on with **Joystick** at the bottom of the window |

Restore is a button, as is the Commodore key together with Shift (**C= Shift**), under the keyboard icon at the bottom right of the window.

## Disks, tapes and cartridges

The 64's files are mostly `.d64` and `.g64` disks, `.t64` and `.tap` tapes, `.prg` programs and `.crt` cartridges. Drop one on the
window, and Retrocore types what loads and starts it. [Using disks and tapes](../disks-and-tapes.md)
