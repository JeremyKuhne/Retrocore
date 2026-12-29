# The Jupiter Ace's ROM: conversion log

`src/Retrocore.Machines.JupiterAce/Roms/JupiterAce.asm`: the 8K ROM of Jupiter Cantab's Jupiter Ace, FORTH with the
keyboard, the screen and the tape. It includes the constants, the system variables and the ROM's parts, one file each,
and its header lists their addresses. It assembles byte for byte to `rom-a.z1` and `rom-b.z2` of MAME's `jupace` set
(`JupiterAceRomSourceTests`).

## Sources and citations

- **ACEMAN**, Steven Vickers's manual (1982): what FORTH's words do, the system variables with their names, the parts of
  a word and of the memory, and the numbers of the errors. The names of the variables are in `Also:`.
- **ACEUSER**, a magazine: two more names of the variables.
- Our own reading of the code, for everything else: how it works, all the comments and the names.
- Not used: any disassembly of the ROM.

## How it was done

A script followed the words' headers from the last one back to the first, and from each code field the machine code or
the list of words. The code was then read word by word, and a script wrote the first text from the names and comments.
From here all of it is maintained by hand.

## Decisions

The IDs are JA. The [Spectrum's](Spectrum.md#decisions) decisions 1, 2, 4 and 6 are this source's too.

- JA-1. A word's routine has a name that says what it does, such as `Minimum`, and its comment starts with FORTH's own
  name and its stack effect, `( n1 n2 -- n3 )`.
- JA-2. A label of a word is its code field's address, as that is what the lists of words have. Machine code that other
  code jumps to is the label `Code` in it.
- JA-3. The macro `Header` writes a word's name, its link and its length. Its second operand is the word before it. The
  words that only the ROM uses have no header, and so no name in FORTH.
- JA-4. The macros `Number`, `Byte` and `Jump` write the words that take what follows them from the list.
  `Text` writes a text whose last character has bit 7 set.
- JA-5. The characters are drawn in the source with the macros `GLYPH` and `ROW`. The ROM leaves out their rows that
  are always 0, and so does the source.

## What was found

These are in the code as it is, and the comments at their places say so.

- **A word that nothing uses** puts the address of `Flags` on the stack. It has no header, so a program can't name it.
- **Finishing a word when there is none** writes the dictionary's end to address 0, which is ROM.
- **`VLIST` leaves a 0 on the stack**, as it ends in `FIND`'s code for a word that isn't there.
- **`MAX` jumps into `MIN`**, as only the comparison before is different.
