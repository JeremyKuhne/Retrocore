# The Tandy 1000's and 1000 SX's BIOSes and characters: conversion log

`src/Retrocore.Machines.Tandy1000/Roms/Bios/Tandy1000Bios.asm`: the 16K BIOS that Phoenix wrote for Tandy, in two versions,
the ends of MAME's `v010100.f0` (01.01.00 of March 5, 1985, the 1000's) and `8040328.u41` (01.02.00 of July 14, 1986, the
SX's). `VERSION`, 1 or 2, says which one it assembles to; 2 is the usual one. It includes the variables, the ports and the
BIOS's parts, one file each, and its header lists their addresses.

`src/Retrocore.Machines.Tandy1000/Roms/Characters/Tandy1000Characters.asm`: the 16K of characters inside the video array,
MAME's `video-array.chr` and `bigblue.chr`, which have the same bytes: two sets of 9 rows and two of 14.

Both assemble byte for byte to the ROMs, and `Tandy1000SdkModules` builds the whole chips, with what fills them before the
BIOS (`Tandy1000RomSourceTests`).

## Sources and citations

There is no listing of these BIOSes, so nothing in them has an `Also:` name.

- The *Tandy 1000 SX Technical Reference Manual* and the *Tandy 1000 Service Manual*, in the plans repository: the hardware.
- The SDK's IBM PC and PCjr sources: the names of what does the same there.
- Our own reading of the code, for everything else.
- Not used: any disassembly of the ROMs by others.

## How it was done

A script disassembled both ROMs from their entries, and joined them routine by routine. The code was then read, and a second
script wrote the first text from the SDK's names and comments. All comments were read again beside the code of both versions.
From here all of it is maintained by hand. The debugger then ran a program that calls the services, the display's in several modes,
and checked that the routines keep the registers that their comments say.

The characters were drawn from the ROM by a script.

## Decisions

The IDs are TANDYBIOS.

- TANDYBIOS-1. An address is the 8088's, with 20 bits. The BIOS runs with `CS` `$F000`, so an offset is written as an
  address less `ROM_BASE`.
- TANDYBIOS-2. Where the versions differ, the code is in `.if VERSION` blocks. The tests at the start have a file for each,
  `Startup1000.asm` and `StartupSx.asm`.
- TANDYBIOS-3. Some displacements take a word where a byte would do. The source defines their variables at its end, since the
  SDK's assembler does the same for a name that it meets after its use.
- TANDYBIOS-4. The fonts are drawn in rows of `#` and `.`, as the SDK's others are. A character of the video array's that is
  in more than one set is drawn once.

## What was found

Most of these are in the code as it is, and the comments at their places say so.

- `INT $10`'s functions 5 and 16 set the carry for a number that they don't have, but the caller's flags come back, so no
  program sees it.
- The diskette's table has 25 for the milliseconds that the head shakes, but each takes about 4 at 4.77 MHz.
- The 1000 refuses mode 7, as it looks for no monochrome adapter.
- A diskette transfer without DMA of nearly 64K, which doesn't fit in a segment, ends with the status of the transfer before it.
- When the search for the memory's end finds a bad word, it counts the wrong bits, but then tests for less than 0 of them, so
  any number ends the search.
- The SX's BIOS can read a PC's keyboard, and has a flag that chooses it, but never sets the flag.
