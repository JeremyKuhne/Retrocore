# The TI-99/4A's P-Code card: conversion log

TI's P-Code card (PHP1270) for the TI-99/4A, which starts the UCSD p-System IV.0:

- `src/Retrocore.Machines.Ti99/Roms/Ti99PcodeInterpreter.asm`: the 4K ROM at `$4000`, the two halves of the 8K ROM at
  `$5000`, and what the interpreter copies from the last GROM to the memory expansion, in TMS 9900 code.
- `Ti99PcodeSystem.asm`: the eight GROMs, of 6K each, a volume of the p-System with its operating system in p-code. It
  includes the macros for version IV.0's p-codes (`Ti99Pcode.asm`), the records and constants (`Ti99PcodeEquates.asm`)
  and the segments:

| File | Segments |
| --- | --- |
| `Ti99PcodeKernel.asm` | `KERNEL`, `PRINTERR`, `INITIALI` |
| `Ti99PcodeGetCommand.asm` | `GETCMD` |
| `Ti99PcodeFiles.asm` | `FILEOPS` |
| `Ti99PcodeInputOutput.asm` | `PASCALIO`, `EXTRAIO`, `SOFTOPS` |
| `Ti99PcodeHeap.asm` | `HEAPOPS`, `EXTRAHEA`, `PERMHEAP` |
| `Ti99PcodeScreen.asm` | `SCREENOP`, `SEGSCINI`, `CONCURRE`, `OSUTIL` |
| `Ti99PcodeUser.asm` | `USERPROG` |
| `Ti99PcodeStrings.asm` | `STRINGOP`, `GOTOXY`, `SMALLCOM`, `COMMANDI` |
| `Ti99PcodeReals.asm` | `REALOPS` |
| `Ti99PcodeLongIntegers.asm` | `LONGOPS` |

They assemble byte for byte to the card's ten chips (`Ti99PcodeSourceTests`).

## Sources and citations

- **PSYSIA83**, SofTech's guide to the p-System's internal architecture ([Bibliography](../Bibliography.md)): the
  p-codes, the code files' format, the p-machine's registers and records, the segments' names and what they do, the
  calls for units, segments, tasks and the heap, and the errors.
- **TIPCODE82**, the card's manual: the commands, what `REDIRECT` takes, the units and the console's characters.
- The names of the intrinsics' procedures that programs call, such as `FOPEN` and `FWRITELN`, are Apple Pascal's, an
  earlier version, as in our `Pascal/Pcode.asm`, where the guide has none.
- Our own reading of the code, for everything else. SofTech didn't publish the operating system's source, and no
  disassembly or source of it or of another version was used.

## How it was done

The interpreter's code was found from its header, its table of p-codes and its table of units, and read routine by
routine. For the operating system, each procedure's p-code was read back into Pascal statements, whose names were
worked out from the records and calls, and both were written out together. From here all of it is maintained by hand.

## Decisions

The IDs are TIPC.

- TIPC-1. The eight GROMs are one image from G`$0000`, since segments go on from one GROM to the next. The 2K after each
  GROM, where it has no memory, are zeros, and `NextGrom` marks the place.
- TIPC-2. The interpreter's part of the last GROM is assembled with the interpreter, for the addresses it runs at. The
  GROMs' source leaves room for it, and the SDK's build puts it there.
- TIPC-3. The ROMs are one image of 12K: the second half of the 8K ROM follows the first one, and `.logicalorg` puts it
  at the first one's address. The debugger shows the source of the half that is selected.
- TIPC-4. Each statement of a procedure has a comment in Pascal above its p-code. These are ours: the original's
  variables and most of its procedures have no published names.
- TIPC-5. A procedure that the guide or Apple Pascal names has that name in capitals before what it does. It isn't an
  `Also:` name, as it is the call's name in Pascal and not a label's, and many, such as `NEW` and
  `START`, are common words.
- TIPC-6. The macros take the short form of a p-code where the value allows it, as the compiler does. Some calls of the
  kernel have the long form all the same, and the macro `CXGL`.
- TIPC-7. The p-code for rounding, `RND` in the guide, is the macro `ROUND`, so that the name isn't taken for BASIC's
  function.
- TIPC-8. The debugger adds the interpreter's source, for the ROMs and for the parts in the memory expansion. The
  operating system's is for reading: the Pascal thread shows its p-code with the names in the p-System's own records.

## What was found

- The compiler ends a statement with a jump that goes nowhere, or leaves one that nothing reaches, in many places.
- In LONGOPS, making a long integer shorter checks that the words that go are the sign, but not that the next word has
  the same sign: 32768 in two words becomes -32768 in one.
- The settings file SYSTEM.MISCINFO sets a bit in the flags that neither the guide nor the system knows.
- The procedure of REALOPS that converts a segment's real constants (`ConvertReals`) divides a small one by powers of
  ten. For one of several words, it adds 4 to a variable that has no value yet, and then sets it before it uses it.
- LONGOPS's division moves the divisor in front of zeros, up to the dividend's length, but only as many of its words as it
  gets zeros. A longer divisor gets the zeros between its words, and the quotient is wrong.
- The message of an execution error subtracts an address from a place in the segment, so the offset that it shows is less
  by the segment's address.
- When only the sprites 16 to 31 have a motion, the interpreter takes their bits for 0 to 15, and moves those.
- Reading a long integer has room for a text of 50 characters, and gets one of up to 80.
