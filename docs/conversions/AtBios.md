# The IBM PC AT's BIOS: conversion log

`src/Retrocore.Machines.Pc/Roms/AtBios/AtBios.asm`: the BIOS of the IBM PC AT, the 5170, in its three versions, MAME's
`6181028.u27` and `6181029.u47` (January 10, 1984), `6480090.u27` and `6480091.u47` (June 10, 1985), and `62x0820.u27` and
`62x0821.u47` (November 15, 1985). `VERSION`, 1, 2 or 3, says which one it assembles to; 3 is the usual one. It includes the
variables, the ports and the BIOS's parts, one file each, and its header lists their addresses.

It assembles byte for byte to the ROMs' first 24K and last 8K (`PcRomSourceTests`). The 32K between them are Cassette BASIC
C1.10, [another source's](CassetteBasic.md), and the build of both is byte for byte the two chips.

## Sources and citations

- **PCAT86**, IBM's *Technical Reference* for the PC AT, whose BIOS listing is that of November 1985: the names of the
  routines, labels and variables, which are in `Also:`, and the hardware.
- **PCAT84**, its first edition, with the BIOS of January 1984: the names that only that version has. The names of both were
  matched to the addresses with the texts of the versions' listings at <https://github.com/gawlas/IBM-PC-BIOS>.
- The [PC's BIOS](PcBios.md), whose services the AT's grew from, for the SDK's names of what both have, and for the
  characters, which are the same: the source includes the PC's `Font.asm`.
- Our own reading of the code, for everything else: how it works, all the comments and the SDK's names. The listing's
  comments aren't used, and the listings aren't in the repository.
- Not used: any disassembly of the ROMs by others. The repository above has one of a part of the AT's ROM that the listings
  lack, and it wasn't read, but the page that describes the repository shows a few lines of it, at `$FFF5A`. The four routines
  there have their names from the ROMs' bytes: each is a call to one of the BIOS's routines, or a jump.

## How it was done

As for [the PC's BIOS](PcBios.md#how-it-was-done): a script went through each ROM with its listing beside it, the code was read
routine by routine, and a second script joined the three versions and wrote the first text from the SDK's names and comments.
From here all of it is maintained by hand.

## Decisions

The IDs are ATBIOS.

- ATBIOS-1. The names are the SDK's, after what each routine or variable does, and the PC's where it has the same thing. The
  listing's are in `Also:`. The listing is of several modules, which use some names again; then only one of the two has it.
- ATBIOS-2. An address is one of the first megabyte's, with 20 bits, though the 80286 starts at the ROM's other place, below
  16 MB. An offset is written as an address less `ROM_BASE`.
- ATBIOS-3. Where the versions differ, the code is in `.if VERSION` blocks. IBM wrote some parts anew, and those have a file
  for each: the startup and the diskettes of 1984 (`Startup1984.asm`, `StartupSystem1984.asm`, `Diskette1984.asm`), and the
  keyboard before November 1985 (`KeyboardEarly.asm`). The version of 1984 also has its modules in another order.
- ATBIOS-4. `BiosData.asm` comes last, as the ROMs have a displacement of a word wherever a register is added to one of its
  variables, and the SDK's assembler does that for a name it meets after its use.
- ATBIOS-5. `jmps *+2`, a jump to the next instruction, is written as it is, wherever IBM waits between two accesses to a chip.
- ATBIOS-6. The ROM's last byte makes the sum of all 64K 0, Cassette BASIC's among them. The source has IBM's, which
  is right with Cassette BASIC C1.10 in its place. A ROM built without BASIC needs another one, or the startup halts.
- ATBIOS-7. `ANY_SPEED` 1 (2026-12-31) isn't a ROM of IBM's. It is version 3 for the
  [286 clone](../IbmPcAt.md#the-286-clone) with `"bios": "ibm"`: the test of the speed passes at any, by its two limits. The waits whose
  time is mostly the processor's own count four times as many loops (`WAIT_SCALE`), as at 25 MHz IBM's end before a diskette's drive is
  done. The wait for the clock's update, once a second, gets an outer count in
  `SetTimeOfDay`, as IBM's reads take less than a second from 12 MHz up, and the time of day would stay 0. That moves the code
  after it by eight bytes. The last byte is changed to match.

## What was found

These are in the code as it is, and the comments at their places say so.

- **The version of 1984 wants 512K below the memory over 1 MB.** Its test of the memory goes on at 1 MB only after 512K or
  640K, so a machine with 256K and such memory gets error 201.
- The version of 1984 has the second half of the Enhanced Graphics Adapter's memory at `$C0000` in its tests' descriptors,
  where the adapter's own ROM is.
- A test of the factory's jumpers compares the whole byte with 1, which no jumper makes, so what it asks for never comes.
- The versions of 1985 ask the settings whether the clock has a good time, but that of June 10 loses the answer before it
  looks at it.
- The version of June 10, 1985 has a gap between sectors for 300,000 bits a second that it never uses: it looks for the
  rate in bits 0 and 1, and it is in bits 6 and 7.
- The test of a block of memory leaves its loop when a pattern is 0, and none is.
