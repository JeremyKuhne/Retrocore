# The ZX Spectrum's ROM: conversion log

`src/Retrocore.Machines.Spectrum/Roms/Spectrum.asm`: the 16K ROM of the ZX Spectrum with 16K and 48K, MAME's
`spectrum.rom`, with Sinclair BASIC. It includes the constants, the system variables and the ROM's parts, one file each,
and its header lists their addresses. It assembles byte for byte to the ROM (`SpectrumRomSourceTests`).

Amstrad has the copyright of the ROM. Its Cliff Lawson wrote in 1999, on `comp.sys.sinclair`, that emulators may carry the
Spectrum's ROMs, changed ones too, if the copyright messages stay as they are, and asked for this note: Amstrad have kindly
given their permission for the redistribution of their copyrighted material but retain that copyright.

## Sources and citations

- **SPECROM**, Ian Logan and Frank O'Hara's *The Complete Spectrum ROM Disassembly* (1983): the names of the routines, labels
  and system variables, with their addresses, which are in `Also:`. The names of the variables are the manual's.
- Our own reading of the code, for everything else: how it works, all the comments and the names. The book's comments
  aren't used.
- Not used: any other disassembly of the ROM.

## How it was done

A script followed the code from the restarts, the interrupt and the tables of statements, characters and calculator
operations, and read the calculator's operations after each `RST $28`. The book's names came from its text, which was
read from a scan; each name was put at its address, and names that the scan had wrong were corrected by hand. The code was
then read routine by routine, and a script wrote the first text from the names and comments. From here all of it is
maintained by hand.

## Decisions

The IDs are SPECTRUM.

- SPECTRUM-1. The names are the SDK's, after what each routine or variable does. The book's are in `Also:`. A character that a
  name can't have, such as the `-` in `STMT-LOOP`, is written `_`, an `@` is written `AT`, and a `$` is written `_S`. An error's report that the ROM makes in
  more than one place has its name, such as `REPORT_C`, only at one of them.
- SPECTRUM-2. A restart stays `RST` with its address. `Restart08` to `Restart30` are the routines there.
- SPECTRUM-3. The calculator's operations are `.byte` with a name of `CalcOp`, one to a line, and its jumps are the macros
  `CalcJump`, `CalcJumpTrue` and `CalcLoop`. The comments at the end of the lines say what is on the calculator's stack
  after it, the last one at the right. A number in the short form has its value after it.
- SPECTRUM-4. A bit of a flag byte is named by its number, as `BIT` wants it: `BIT RUNNING,[IY+Flags-ErrorNumber]`.
- SPECTRUM-5. The words of BASIC and the messages are text with the macro `Word`, which sets bit 7 of the last character.
- SPECTRUM-6. The font is drawn in rows of `#` and `.`, as the SDK's others are.
- SPECTRUM-7. A part of `CalculatorCells` in which `PrintNumber` collects the digits has names of its own, `DigitBuffer`,
  `DigitCount` and `PointPlace`.

## What was found

Most of these are in the book too. They are in the code as it is, and the comments at their places say so.

- **A non-maskable interrupt can't be used.** The routine at `$0066` goes to the address in `NmiRoutine` only if it is 0.
- **`STR$` of a number between -1 and 1 leaves a 0 on the calculator's stack**, so `"2"+STR$ 0.5` isn't right.
- **`SCREEN$` puts its string on the stack twice**, so `a$+SCREEN$ (0,0)` is the character twice, without `a$`.
- **The last bit of a division is always 0**: the step that makes the 34th one doesn't double the remainder first.
- **-65536** as the sum of two whole numbers, or made whole by `INT`, has a form that is no number.
- `CLOSE #` looks a stream's channel up in a table without an end, and a stream from 4 on that isn't open isn't checked.
- Printing a cursor-left goes past the top left of the screen: its test for that is one line off.
- `RND` is the seed's next value, `(seed+1)*75` mod 65537 less 1, over 65536.
- `$386E` to `$3CFF` are `$FF`, which nothing uses. `$04AA` has a routine that nothing calls, which reads a name as the
  ZX81 does, and `$1988` and `$16D4` have more bytes that nothing uses.
