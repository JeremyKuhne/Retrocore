---
title: Jupiter Ace
maker: Jupiter Cantab
group: Britain
order: 5
years: 1982
machines: jupiterace
search: jupiter ace
border: #000
screen: jupiter-ace.png
ready: The screen stays black, with a small white square at the bottom. It is ready.
enter: Type the first line, all of it, and press Enter. It answers **OK**. Then type <code>TREE</code> and press Enter.
change: For a smaller tree, type the line again and change both 16s to 10.
summary: A small computer from two of the Spectrum's designers, which speaks FORTH and not BASIC.
guide: JupiterAce.md
---
```listing
: TREE 16 1 DO CR 16 I - SPACES I 0 DO ." * " LOOP LOOP ;
TREE
```

## FORTH in a minute

The Ace has FORTH where the others have BASIC. The line that starts with a colon teaches it a new word, `TREE`, which then works like any word that it came
with. Type `VLIST` to see them all.

Numbers come before what uses them: `2 3 + .` prints 5.

**Esc** is BREAK, and **Home** clears the line you are typing.
