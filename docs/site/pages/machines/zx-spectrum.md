---
title: ZX Spectrum
homeName: ZX Spectrum 128
homeYear: 1986
maker: Sinclair
group: Britain
order: 2
home: 6
years: 1982 to 1987
machines: spectrum, spectrum16, spectrum128, spectrumplus2, spectrumplus2a, spectrumplus3
search: spectrum 128
pick: ZX Spectrum 128
border: #000
screen: zx-spectrum.png
ready: It shows a menu. Press the down arrow and then Enter, for **128 BASIC**.
end: When the picture is finished, press Enter to get back to your program.
change: For twice as many circles, type this line:
line: 20 FOR r=4 TO 84 STEP 2
summary: The computer that Britain learned on and played on, with rubber keys and eight colors.
guide: Spectrum.md
---
```listing
10 BORDER 0: PAPER 0: CLS
20 FOR r=4 TO 84 STEP 4
30 INK 2+INT (r/17)
40 CIRCLE 128,88,r
50 NEXT r
RUN
```

## The 48K and 16K

Their keys type whole words, as the ZX81's do: **P** is PRINT, **B** is BORDER. Words are printed on the real machine's keys, above and below them, and **Tab** is EXTEND MODE, which reaches those. The 128 and the later ones
take words letter by letter, so they are easier to start with.

## Keys that differ

**Esc** is BREAK, **Home** is EDIT, and **Insert** is GRAPHICS.

## Tapes

Drop a `.tap` or `.tzx` tape, or a `.z80` or `.sna` snapshot, on the window to start it. [Using disks and tapes](../disks-and-tapes.md)
