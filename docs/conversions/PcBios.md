# The IBM PC's BIOS and characters: conversion log

`src/Retrocore.Machines.Pc/Roms/Bios/PcBios.asm`: the 8K BIOS of the IBM PC, the 5150, in its three versions, MAME's
`5700051.u33` (April 24, 1981), `5700671.u33` (October 19, 1981) and `1501476.u33` (October 27, 1982). `VERSION`, 1, 2 or 3,
says which one it assembles to; 3 is the usual one. It includes the variables, the ports and the BIOS's parts, one file
each, and its header lists their addresses.

`src/Retrocore.Machines.Pc/Roms/Characters/CharacterRom.asm`: the 8K character generator of the Monochrome Display and
Printer Adapter and of the Color/Graphics Adapter, MAME's `5788005.u33`, with one file for each of its three sets.

Both assemble byte for byte to the ROMs (`PcRomSourceTests`).

## Sources and citations

- **PCTR83**, IBM's *Technical Reference* for the PC, whose appendix A lists the BIOS of October 1982: the names of the
  routines, labels and variables, which are in `Also:`, and the hardware.
- **PCTR81**, its first edition, with the BIOS of April 1981: the names in the startup of 1981, and of what only the versions
  of 1981 have. The names of both were matched to the addresses with the texts of the three versions' listings at
  <https://github.com/gawlas/IBM-PC-BIOS>.
- Our own reading of the code, for everything else: how it works, all the comments and the SDK's names. The listing's
  comments aren't used, and the listings aren't in the repository.
- Not used: any disassembly of the ROMs by others.

## How it was done

A script disassembled each ROM and went through its listing beside it, so that each of the listing's labels and operands had
its address in the ROM, and each misread character showed. The code was then read routine by routine, and a second script
joined the three versions, routine by routine, and wrote the first text from the SDK's names and comments. From here all of
it is maintained by hand.

## Decisions

The IDs are PCBIOS.

- PCBIOS-1. The names are the SDK's, after what each routine or variable does. The listing's are in `Also:`.
- PCBIOS-2. An address is the 8088's, with 20 bits. The BIOS runs with `CS` `$F000`, so an offset is written as an address
  less `ROM_BASE`.
- PCBIOS-3. Where the versions differ, the code is in `.if VERSION` blocks. The startup was written anew for 1982, so it has
  a file for each: `Startup.asm` for version 3 and `Startup1981.asm` for 1 and 2. The serial services have both in
  `Serial.asm`.
- PCBIOS-4. The versions of 1981 have a displacement of a word at 13 places where a byte would do, all with one of three
  variables, as IBM's assembler hadn't seen their values yet. The source defines those three at its end for these versions,
  since the SDK's assembler does the same.
- PCBIOS-5. The fonts are drawn in rows of `#` and `.`, as the SDK's others are. The character generator's are eight
  characters side by side, and macros put the rows where the adapters look for them.

## What was found

Most of these are in the code as it is, and the comments at their places say so.

- **The first version loses a time out.** Its serial services set `80` for a modem that isn't ready, a decimal number, where
  `$80` was meant.
- **The first version's diamond has a stray dot**, in the graphics modes' font.
- The light pen's address is right only for page 0 in the versions of 1981: they take a page's start in bytes from an
  address in words.
- The versions of 1981 were to test the DMA controller's registers with ones and then zeros. The zeros never come: the
  jump back tests a flag that `NOT` doesn't set.
- The versions of 1981 wait for a character from a serial adapter without a time out, until Ctrl and Break.
- `INT $10` with `AH` 3 gives `$0067` as the cursor's shape until a program sets one, in the versions of 1981, where 6 and 7
  were meant to be a byte each.
- The startup of 1982 leaves interrupt `$1F`, the font for characters 128 to 255, at `$F000:$0000`, not at 0.
- The cassette's read of 1982 tests for errors that can't be, with a mask of `$90`, so that jump is never taken. The
  versions of 1981 test with 3, which works.
- The diskette services always return `AL` = 0, not the number of sectors that IBM's listing promises, as the last read of
  the diskette's table clears it.
