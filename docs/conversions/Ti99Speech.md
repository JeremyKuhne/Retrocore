# The Speech Synthesizer's vocabulary: conversion log

`src/Retrocore.Machines.Ti99/Roms/Ti99Speech.asm`: the resident vocabulary of TI's Solid State Speech Synthesizer,
32K in two TMS 6100 speech ROMs. It assembles byte for byte to MAME's `ti99_speech` set, `cd2325a.u2a` and
then `cd2326a.u2b` (`Ti99RomSourceTests`).

## Sources and citations

- **TIEA81**, the Editor/Assembler manual ([Bibliography](../Bibliography.md)): section 22's description of the table of
  words, a tree in the order of the alphabet, and of an entry in it.
- TI's data manual for the TMS 5220, the synthesizer chip ([the machine's guide](../Ti99.md) lists it): the
  frames of the speech's stream of bits, and their fields.
- The dump itself for the words.

## How it was done

A script followed the tree from address 1, decoded each word's speech frame by frame, and wrote both. There is no code.

## Decisions

The IDs are TISP.

- TISP-1. A word's name in the table is the word itself, and its speech has the word with `Say`, a sign or a digit by
  its name (`SayPoint`). Words that sound the same share one: BY, BYE and BUY have `SayBuy`.
- TISP-2. A frame is a line of a macro with the numbers of its fields: the indexes in the chip's tables, as they are in
  the stream.
- TISP-3. The dumps have each byte's bits in the opposite order to the console's. The macro `ChipByte` turns them, so
  the source is in the console's order.
