# The IBM PCjr's BIOS: conversion log

`src/Retrocore.Machines.Pc/Roms/Pcjr/PcjrBios.asm`: the ROM of the IBM PCjr, MAME's `ibmpcjr` set's `bios.rom`, but for the
Cassette BASIC in its middle (`$F6000`–`$FDFFF`), where the source has zeros. It includes the ports, the variables and the
BIOS's parts, one file each, and its header lists their addresses. The first half of the shapes of the graphics modes'
characters is the PC's `../Bios/Font.asm`.

The characters of the text modes need no source of their own. They are the last of the three sets in the PC's
`Characters/CharacterRom.asm`, the color/graphics adapter's.

It assembles byte for byte to the ROM (`PcRomSourceTests`).

## Sources and citations

- **PCJR83**, IBM's *PCjr Technical Reference*, whose appendix A lists the BIOS: the names of the routines, labels and
  variables, which are in `Also:`, and the hardware. The names were matched to the addresses with the text of the listing
  at <https://archive.org/details/pcjr-bios-transcription>.
- Our own reading of the code, for everything else: how it works, all the comments and the SDK's names. The listing's
  comments aren't used, and the listing isn't in the repository.
- Not used: any disassembly of the ROM by others.

## How it was done

As with the [PC's BIOS](PcBios.md): a script disassembled the ROM and went through the listing beside it, and a second one
wrote the first text from the SDK's names and comments. From here all of it is maintained by hand. The debugger then ran a
program that calls the services, the display's in several modes, and checked that the routines
keep the registers that their comments say.

## Decisions

The IDs are PCJR.

- PCJR-1. The names are the SDK's, after what each routine or variable does, and the PC's where the code does the same.
  The listing's are in `Also:`.
- PCJR-2. An address is the 8088's, with 20 bits. The BIOS runs with `CS` `$F000`, so an offset is written as an address
  less `ROM_BASE`.
- PCJR-3. Some displacements take a word where a byte would do, as IBM's assembler hadn't seen their variables' values
  yet. The source defines those variables at its end, since the SDK's assembler does the same.
- PCJR-4. Cassette BASIC is another ROM's source, which the PC has too. The BIOS starts it, but takes nothing from it.
  A build of the machine's ROMs puts `../Basic/CassetteBasic.asm` with `VERSION` 3 in place of the zeros.

## What was found

- `INT $10` with `AH` 16 and `AL` 2 takes the palette's table from `DS:DX`, though the manual says `ES:DX`.
- The machine's first instructions are to silence the sound chip's four voices, but leave the third one out, as each value
  keeps the bits of the one before it.
- The cassette's read tests for errors that can't be, with a mask of `$90`, so that jump is never taken. The PC's BIOS of
  1982 does the same.
