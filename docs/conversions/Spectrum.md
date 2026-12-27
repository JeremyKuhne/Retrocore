# The ZX Spectrums' ROMs: conversion log

`src/Retrocore.Machines.Spectrum/Roms/Spectrum.asm`: the 16K ROM of the ZX Spectrum with 16K and 48K, MAME's
`spectrum.rom`, with Sinclair BASIC. It includes the constants, the system variables and the ROM's parts, one file each,
and its header lists their addresses. With `MODEL` it assembles to the later machines' ROM with 48 BASIC in it too. Their
other ROMs have a source each, which take modules from each other:

| Source | `MODEL` | ROM | MAME's file |
| --- | --- | --- | --- |
| `Spectrum.asm` | 0 | The 16K's and 48K's | `spectrum.rom` |
| | 1 | The 128's ROM 1 | `zx128_1.rom` |
| | 2 | The +2's ROM 1 | `zxp2_1.rom` |
| | 3 | The +2A's and +3's ROM 3 | `40093.ic8`, second half |
| `Spectrum128.asm` | 1 | The 128's ROM 0: the menu, the screen editor and 128 BASIC | `zx128_0.rom` |
| | 2 | The +2's ROM 0 | `zxp2_0.rom` |
| `Plus3Editor.asm` | 3 | The +2A's and +3's ROM 0: the menu, the editor and the factory's tests | `40092.ic7`, first half |
| `Plus3Syntax.asm` | 3 | ROM 1: +3 BASIC | `40092.ic7`, second half |
| `Plus3Dos.asm` | 3 | ROM 2: +3DOS | `40093.ic8`, first half |

Each assembles byte for byte to its ROM (`SpectrumRomSourceTests`).

Amstrad has the copyright of the ROM. Its Cliff Lawson wrote in 1999, on `comp.sys.sinclair`, that emulators may carry the
Spectrum's ROMs, changed ones too, if the copyright messages stay as they are, and asked for this note: Amstrad have kindly
given their permission for the redistribution of their copyrighted material but retain that copyright.

## Sources and citations

- **SPECROM**, Ian Logan and Frank O'Hara's *The Complete Spectrum ROM Disassembly* (1983): the names of the routines, labels
  and system variables, with their addresses, which are in `Also:`. The names of the variables are the manual's.
- Our own reading of the code, for everything else: how it works, all the comments and the names. The book's comments
  aren't used.
- **SPECP2** and **SPECP3**, Amstrad's manuals of the +2 and the +3: the names of the 128's and the +3's system variables,
  and those of +3DOS's calls and errors, with what the calls take and give. They are in `Also:` too.
- The service manual of the 128, for the keypad's signals.
- Not used: any other disassembly of the ROMs.

## How it was done

A script followed the code from the restarts, the interrupt and the tables of statements, characters and calculator
operations, and read the calculator's operations after each `RST $28`. The book's names came from its text, which was
read from a scan; each name was put at its address, and names that the scan had wrong were corrected by hand. The code was
then read routine by routine, and a script wrote the first text from the names and comments. The later ROMs were done the same way: the parts that they share
with the 48K's, or with each other, were found by comparing the code, and the rest was read. From here all of it is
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
- SPECTRUM-8. What a ROM calls in another one has a scope with that ROM's name (`Basic48`, `EditorRom`, `SyntaxRom`, `Dos`),
  whose names are those of the other ROM's source, without the `::` of a label in a routine. A test compares the
  addresses. The macros `CallBasic`, `CallEditor`, `CallSyntax` and `CallDos` make the calls.
- SPECTRUM-9. A character that a name of the manuals has and a name can't, such as the spaces in `DOS SET 1346`, is written
  `_` in `Also:`.
- SPECTRUM-10. The +3's factory test of the disk drive is at the end of +3DOS's ROM and runs at `$6000`, so its labels
  have the addresses there (`.logicalorg`).
- SPECTRUM-11. Routines that nothing calls have `Stale` at the end of their names where another one has the plain name.

## What was found in the 48K's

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

## What was found in the later ones

- **ROM 1 of the 128 and +2 is the 48K's with additions**: the keypad, `SPECTRUM` and `PLAY` in the listings, and a table at
  `$3C01`. It has the test picture that SPACE and CAPS SHIFT bring at a reset. The +2A's and +3's ROM 3 has neither the
  keypad's work nor that picture, only its text, but the way to the printer's routines in ROM 1.
- The 128's ROM 0 has routines that print a whole screen from a text of rows, with color codes, which nothing calls.
- An unused routine of ROM 0 for the keypad calls the middle of `GetKeypadCharacter` in ROM 1, so an older ROM may have had
  another routine there.
- **The +3's factory tests are still in ROM 0.** Q, A, Z, P, L and M together start them from the test picture. The sum
  that they make of the ROMs takes ROM 2 twice and never ROM 3.
- `COPY RANDOMIZE` shows a picture in +3 BASIC, which the manual doesn't mention, and ROM 0 has the names of those who
  made the machine twice, in a code.
- **`CAT` never shows more than 63 files**: its test for a full list expects one more than +3DOS's count, so it never
  reads on.
- **An error in writing a directory entry gets lost**: +3DOS sets carry, for success, after it whatever happened.
- **+3DOS's search for time stamps never finds any**: it looks behind the entry that it has read.
- **Clearing a new file's block clears one byte too many**, the next block's first.
- **A file without a header can get the wrong length**: when +3DOS works it out from the directory, it doesn't clear
  the low byte of `HighestRecord`, but the highest of its three bytes twice.
- The factory's test of the disk drive means to check every sector of a track, but has no loop for them, and checks
  only the first one, once.
- **A file with the attribute `P` can be opened for writing**: +3DOS tests the attribute at the wrong address, in the
  block of the open file instead of its entry in the directory.
- **`LPRINT PAPER 1` ends in `End of file`**: the printer's routine drops the colors, but returns with the flags that
  mean the end of the input.
- **`INPUT` from the printer's channel can't get back on the +2A and +3**: the way back was made for the 128's port,
  and leaves ROM 1 in place.
- **Typing in a line can crash the editor**: when a character needs a new row on the screen and the buffer below it is
  full, `InsertInLine` returns with a word too many on the stack.
