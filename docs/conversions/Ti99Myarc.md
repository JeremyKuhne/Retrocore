# Myarc's disk controller's ROM: conversion log

`src/Retrocore.Machines.Ti99/Roms/Ti99Myarc.asm`, with `Ti99Utilities.asm`: the 8K device service routine of Myarc's
DDCC-1, a double-density disk controller card for the TI-99/4A, two banks at `$4000`-`$4FFF`. It assembles byte for byte
to MAME's `ti99_ddcc1` set, `ddcc1.u3` (`Ti99RomSourceTests`).

## Sources and citations

- **MYDDCC1**, Myarc's manual ([Bibliography](../Bibliography.md)): the devices, the disks' formats and the
  switches. The text we have names no `CALL` statement: those were found in the code.
- **TIDISKSW** and **TIDISKGPL**, TI's specifications of its own controller's software: the disk's layout, the
  operations, the subprograms and the errors.
- Western Digital's data sheet of the WD177X, and the card's emulation (`Ti99MyarcController`).
- **TIEA81**, the Editor/Assembler manual: the peripheral access block, and the loader and utilities.
- Our own reading of the code for the rest. No published disassembly was used.

## How it was done

The ROM was disassembled and read whole against the manual and the specifications, and a script wrote the source from it
and from the names and comments given by address. From here it is maintained by hand. The code is Myarc's own, not TI's:
it keeps the files' descriptor records and the volume information in the card's RAM. Each file's sector is in VDP RAM.

## Decisions

The IDs are TIMY.

- TIMY-1. The names are ours. `Ti99Utilities.asm` has TI's names for its routines as `Also:` names, by the entries and
  the addresses that the Editor/Assembler manual gives them.
- TIMY-2. The banks are one image, the first and then the second, which `.logicalorg` puts at the same addresses.
- TIMY-3. The loader and the utilities are pieces in the ROM, each with its size and its address in the memory
  expansion. They are assembled at the addresses where they run.

## An error in the ROM

- When the loader finds an error in a file itself, such as a wrong checksum, closing the file loses the error's number.
  The caller gets the high byte of the buffer's address. This is from reading the code; Myarc's hard disk controller has
  the same.

## Open questions

- What the bytes are that the source marks as not used.
