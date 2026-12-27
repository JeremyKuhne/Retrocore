# The IBM PC's Cassette BASIC: conversion log

`src/Retrocore.Machines.Pc/Roms/Basic/CassetteBasic.asm`: the 32K of BASIC in the IBM PC's ROM, at `$F6000`, in three
versions. `VERSION`, 1, 2 or 3, says which one it assembles to:

| `VERSION` | BASIC | MAME's dumps |
| --- | --- | --- |
| 1 | C1.00 | `ibm5150`'s `5700019.u29`, `5700027.u30`, `5700035.u31`, `5700043.u32` |
| 2, the usual one | C1.10 | `ibm5150`'s `5000019.u29`, `5000021.u30`, `5000022.u31`, `5000023.u32` |
| 3 | The PCjr's | `ibmpcjr`'s `bios.rom`, the 32K at `$F6000` |

It includes the variables and constants, `BasicData.asm`, and BASIC's parts, one file each, in the order of the ROM. Each
version assembles byte for byte to its ROMs (`PcRomSourceTests`).

## Sources and citations

- **GWBAS**, Microsoft's GW-BASIC source of 1983, under the MIT license. It is a later version of the same program, so
  most of Cassette BASIC's routines are in it with the same instructions. Its names are in `Also:`, and it helped to
  understand the code. Its comments aren't used, and it isn't in the repository.
- The SDK's own MBASIC source, for the Kaypro, whose program is GW-BASIC's ancestor for the 8080. The names of the same
  routines, and the first text of many comments, come from there.
- **PCTR83**, IBM's *Technical Reference*, for the BIOS's services and the hardware.
- Our own reading of the code, for everything else: the screen editor, the graphics, the devices, the light pen, the
  events and the cassette, which GW-BASIC's source doesn't have.
- Not used: any disassembly of the ROM by others.

## How it was done

A script disassembled the ROM from its tables of addresses and compared the instructions with those of GW-BASIC's source,
which found the place of 60 of each 100 instructions in it. A second one wrote the first source for all three versions
from that and from the names and comments of our MBASIC. Then each part was read routine by routine, and its names and
comments were written or corrected against the 8088's code. From here all of it is maintained by hand.

A debugging session then ran programs through BASIC's statements, functions, screens and files with `checkContracts`, which
checks at each return that a routine kept the registers its comment says it keeps. A shorter one is a test
(`CassetteBasicsRoutinesKeepWhatTheySay`).

## Decisions

The IDs are PCBASIC.

- PCBASIC-1. The names are the SDK's, after what each routine or variable does. A name that MBASIC's source has for the same
  routine is used here too, where it fits.
- PCBASIC-2. An address is the 8088's, with 20 bits, and an offset in the ROM is an address less `ROM_BASE`, as in the BIOS.
  The variables are offsets in BASIC's own segment.
- PCBASIC-3. Where the versions differ, the code is in `.if VERSION` blocks. A block has whole routines where the versions
  start their routines at different places, and otherwise only the lines that differ.
- PCBASIC-4. An instruction that hides the next one in its operand, as BASIC's `CMP` and `MOV` do to skip it, is written as a
  `.byte` with a comment, so that the hidden one can be read.
- PCBASIC-5. Interrupts `$86` to `$FF` are calls that Disk and Advanced BASIC can take over. BASIC points them all at an
  `IRET` when it starts. Each place says that it is such a hook.

## What was found

The comments at their places say these too. Those marked with a star were also seen on the running machine.

- **C1.00 stores `GO  TO` with two spaces as `GOSUB`.** \*
- **C1.00 stops working on `PRINT USING "#.########";.00001`**: it takes two words off the stack that it never put there. \*
- C1.10 and the PCjr's version forget the rest of the statement after a number as small as `1.23E-99999`. \*
- C1.10 and the PCjr's version give no syntax error for `ERROR 5 X`, but go back to the last error's statement. \*
- `RND` reads the wrong byte in both: the seed's high byte from the ROM instead of the variables since C1.10, and a byte of
  its multiplier from the variables instead of the ROM in C1.00.
- C1.00 has the powers of ten from 10^-38 in double precision. C1.10 divides by the positive powers instead, which are more
  exact, and has its patches in the room of the others.
- The right edge for clipping lines is that of 640 dots in the 320 dot mode too, as the code tests a variable where it
  means a number.
- `WIDTH`, when it changes the width with the function keys' line off, sets the last print zone wrong. The commas of `PRINT`
  then never start a new line. \*
- `PRINT USING` gives .001 in a field with 12 places too many zeros, from C1.10 on. \*
- `WEND` in C1.00 does not find its `WHILE` if the program has left a `FOR` loop between them before its `NEXT` ended it.
- The PCjr's version looks for Cartridge BASIC's mark in the cartridge, at `$E800:$001A`, but nothing in this ROM calls that
  code.
