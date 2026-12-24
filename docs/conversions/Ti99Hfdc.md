# Myarc's Hard and Floppy Disk Controller's ROM: conversion log

`src/Retrocore.Machines.Ti99/Roms/Ti99Hfdc.asm`, with `Ti99Utilities.asm`: the 16K device service routine of Myarc's
Hard and Floppy Disk Controller for the TI-99/4A, four banks at `$4000`-`$4FBF`. It assembles byte for byte to MAME's
`ti99_hfdc` set, `hfdc_dsr.u34` (`Ti99RomSourceTests`).

## Sources and citations

- **MYHFDC**, Myarc's manual, fourth edition ([Bibliography](../Bibliography.md)): the CRU bits, the memory map, a hard
  disk's data structures, the subprograms, the `CALL` statements and the device `TIME`.
- **HDC9234**, Standard Microsystems' data sheet: the controller's registers and commands.
- **TIDISKSW** and **TIDISKGPL**, TI's specifications of its floppy disk controller's software.
- **TIEA81**, the Editor/Assembler manual: the peripheral access block, and the loader and utilities.
- Our own reading of the code for the rest. No published disassembly was used.

## How it was done

As [the DDCC-1's](Ti99Myarc.md), whose names it has for the same routines and variables.

## Decisions

The IDs are TIHF.

- TIHF-1. The names are ours, and those of blocks on a disk are the manual's words for them.
- TIHF-2. The banks are one image in order, which `.logicalorg` puts at the same addresses. The 64 bytes at the end of
  each, where the card's registers are, can't be read.
- TIHF-3. The code that goes from one bank to another runs in the card's RAM. It is assembled at its address there, and
  `BankCodeInRom` is its place in the ROM. A routine for calls from another bank has that bank's number at the end of
  its name.
- TIHF-4. A constant that is a byte of another instruction, which the code compares or copies to save space, is written
  as that instruction's address, with its value in the comment.

## Errors in the ROM

These are from reading the code.

- `CopyName`, in the first bank, reads through R5 where it must mean R1, one bit away, which has the name's address. R5
  has what the caller left in it.
- `Delete` frees too many of the units of a floppy disk's file that is in more than one piece. It gives `FreeUnits` the
  number of units for the second piece, not of those after its first one, and keeps that number in place of the piece's
  end in the file.
- `NewFdr` puts the time of the last change where the date goes, and the date where the time goes. A file that is opened
  for output and closed without a write has them so on the disk.
- When the loader finds an error in a file itself, such as a wrong checksum, the caller gets another number (see
  [the DDCC-1's log](Ti99Myarc.md)).
- `CALL LR` and `CALL LLR` look for their text in the wrong place when the utilities aren't in the memory expansion yet:
  putting them there loses the place.

## Open questions

- What the bytes named `Unused0` to `Unused2` are.
