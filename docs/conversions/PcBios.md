# The IBM PC's and PC XT's BIOS and characters: conversion log

`src/Retrocore.Machines.Pc/Roms/Bios/PcBios.asm`: the 8K BIOS of the IBM PC, the 5150, in its three versions, MAME's
`5700051.u33` (April 24, 1981), `5700671.u33` (October 19, 1981) and `1501476.u33` (October 27, 1982), and that of the PC XT, the
5160, in its two of 1982, the last 8K of MAME's `5000026.u18` (August 16, 1982) and `1501512.u18` (November 8, 1982).
`VERSION`, 1 to 5 in that order, says which one it assembles to; 3 is the usual one, and the XT's is 5. It includes the variables, the ports and the BIOS's parts, one file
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
- **XTTR83**, the XT's *Technical Reference*, whose appendix A lists its BIOS of November 1982: the names in the XT's startup, and the
  XT's hardware.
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

- PCBIOS-6. The XT's are versions of the PC's, not a source of their own: most of their services are version 3's at the same
  addresses. The startup and its helpers were written anew for the XT, so they have files, `StartupXt.asm` and
  `HelpersXt.asm`. Two parts that are only in another order share a file under `.if`, as `Boot.asm` does.
- PCBIOS-7. A name that the PC's listing and the XT's both have is cited to the PC's (PCTR83) where the code is shared.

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
- The cassette's read in the PC's BIOS of 1982 tests for errors that can't be, with a mask of `$90`, so that jump is never taken. The
  versions of 1981 test with 3, which works.
- The diskette services always return `AL` = 0, not the number of sectors that IBM's listing promises, as the last read of
  the diskette's table clears it.

In the XT's:

- The two versions differ only in the part's number and the year at the start, the date, the checksum, the number at `$FFFFE` that tells programs which machine it is, and the
  vector for the factory's light. August's number is `$FF`, as a PC's, so a program can't tell the first XTs from a PC by it. November's is
  `$FE`. August puts the light's routine at the timer's own interrupt, and November at `$1C`.
- The startup writes a number to port `$60` before each of its first tests, and keeps the later ones', which go there when a fault
  halts the machine, for the factory's equipment.
- On a fault of the display, the number for the factory goes to a wrong place, as `DS` has a value that was pushed for
  something else.
- After a fault the XT waits for F1. With the first switch on, which has the tests go round, the routine that prints the
  message halts first.
- A parity error's interrupt finds the block of memory and prints its address with `(S)` for the system board or `(E)` for the
  expansion.
- Interrupt `$15`, the cassette's, is carry set and `$86` in `AH`, which the AT's has too.
- The vectors of interrupts that nothing uses point to the `IRET` at the end of the routine for unexpected ones, while the one
  that was kept for it at `$FFF53` is there too.
