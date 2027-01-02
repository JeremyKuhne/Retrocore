# The Videoterm's firmware and character generator: conversion log

`src/Retrocore.Machines.Apple2/Roms/Videoterm/`: version 2.4 of the 1 KB firmware of Videx's Videoterm, for 60 hertz, and its
normal character generator, 2 KB. Both assemble byte-identically to dumps of the chips (SHA-256 `3DAA885E...903F` and
`AD873CA4...199C`). They were written in the maintained style from the start, from a disassembly of the dumps.

## Sources

- **The manual**, VTERM82, describes what the firmware does, and prints a listing of it, whose names are in `Also:` where
  a routine or a place has one. The archive's copy is typed again from the original, with mistakes, so the dumps decide.
- **What the code talks to** came from the manual's chapters 5 and 6, and the card's schematic.

## Decisions

- VT1. **The page is assembled for where the firmware runs it.** The card answers with the last 256 bytes at $C300 and at
  $CB00. `VideotermPage.asm` is assembled at $C300 with `.logicalorg`, as its jumps go there. Two tables in it are read at
  their $CB00 address, which `SHARED_COPY` gives.
- VT2. **The registers' table is the dump's**, not the one that the manual prints, which has other values for some of them.
  A dump for 50 hertz has four other bytes, which are not in the source, as the machines here are all 60 hertz.
- VT3. **Only the normal character set is a source.** Videx's inverse chip has the same characters with every dot changed,
  but for a byte that no character shows, so `Apple2VideotermCard` makes them from it.
- VT4. **The characters** are drawn with a macro for each line, a dot to a letter, so the source shows their shapes. Each has
  16 lines, of which the firmware's registers show 9. The ninth dot across is the eighth again, by the card's wiring.
