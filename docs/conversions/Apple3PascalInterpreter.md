# Apple III Pascal's interpreter: conversion log

`src/Retrocore.Pascal/Sdk/Interpreter/apple3/`, shipped as `Sdk/Pascal/Interpreter/apple3/`: `SOS.INTERP`, the 6502
interpreter of Apple III Pascal and of the SOS System Utilities. One root, `SOS.INTERP.asm`, and six builds:

| Build | Switches | Disk | Header and code |
| --- | --- | --- | --- |
| Apple III Pascal 1.0 | `VERSION = 100` | `Apple3Pascal1.0Disk1BadFiler.dsk` | 16,896 bytes |
| Apple III Pascal 1.1 | none, or `VERSION = 110` | `Apple3Pascal1.1Disk1.dsk` | 16,959 bytes |
| Apple III Pascal 1.2 | `VERSION = 120` | `Apple3Pascal1.2UpdateDisk1.dsk` | 17,314 bytes |
| SOS 1.1's System Utilities | `VERSION = 100`, `SYSTEM_UTILITIES = 1` | `Apple3SOS1.1SysUtils.dsk` | 13,568 bytes |
| SOS 1.3's System Utilities | `VERSION = 110`, `SYSTEM_UTILITIES = 1` | `Apple3SOS1.3SysUtils.dsk` | 13,360 bytes |
| SOS 1.0's System Utilities | `VERSION = 90` | `Apple3SOS1.0SysUtils.dsk` | 15,121 bytes |

`Apple3PascalInterpreterSourceTests` pins each build by digest and compares it with its disk. The size is the header's
14 bytes and the length the header gives. The file on the disk is a whole number of blocks, and what fills the last one
is not in the source.

SOS 1.0's System Utilities have an interpreter older than Pascal 1.0's, and a whole one, with real numbers and the
Compiler's searches. Apple gives it no number; 90 is this source's.

## Where it came from

The files were disassembled from the disks and compared with each other and with Apple Pascal 1.1's interpreter,
whose source, [`Interpreter/1.1`](PascalInterpreter.md), was already in the SDK. The p-machine's core comes from the
same original: where a routine does the same in both, this source has the same name and structure as that one. What
only the Apple III has was written from the code and the manual: the BIOS on SOS, the X-bytes, memory from SOS, segments
in banks, relocation, and IEEE real numbers.

The interpreter on SOS 1.0's System Utilities disk shares most of its code with Pascal 1.0's. Its BIOS shares only its
vectors, so that is in files of its own, in `Sos10`. Its floating point is Apple Pascal 1.1's, instruction for
instruction but for one check, so the build includes `Interpreter/1.1`'s `RealMath.asm`.

## Sources and citations

196 definitions carry 249 old names:

- **A3PTRM** (170): Apple's *Apple III Pascal Technical Reference Manual* (1983), from the scan's OCR text. The p-codes
  and standard procedures by number, the p-machine's registers, SYSCOM's fields, the mark stack, the procedure
  attributes and the execution errors. Where the manual prints a name as words (`PROCEDURE NUMBER`), the old name is the
  words together.
- **UCSD20** (155) and **UCSD20IO** (19): UCSD's II.0 listings, for the names the manual keeps or leaves out, as
  [PascalInterpreter.md](PascalInterpreter.md) cites them.

Kusche's disassembly (WK11) and Apple's documents for the Apple II (A2POSRM, A2PBIOS) are not cited: they describe the
Apple II's interpreter. The one file shared with the Apple II's cites them.

The Compiler's reserved words are in `IdSearch.asm` with the Compiler's token numbers.

## What differs between the releases

- **Before 1.0**, in SOS 1.0's System Utilities, the BIOS gives SOS's own error numbers as I/O results and has one
  parameter list for every call. The disks are the devices named `.D1` to `.D6`, and the graphics screen one named
  `.GRFX`, whose commands it collects before it writes them. Segments are read from files that it opens by name each
  time: SYSTEM.PASCAL, SYSTEM.LIBRARY or the program, whose name standard procedure 25 sets, and it asks for the disk
  when the file is not there. Real numbers have no infinities or NaNs, a stack overflow is an execution error like the
  others, and `OTHERWISE` is not a reserved word.
- **The BIOS.** Before 1.1 the interpreter calls its routines through vectors; from 1.1 the vectors are still there, and
  the calls go straight to the routines. The `Bios` scope has a name for each that is one or the other.
- **Speed.** From 1.2 the steps past a p-code of one, two or three bytes fetch and run the next themselves, integers are
  added and subtracted in place on the stack, and a call builds its frame and the words below it at once.
- **The language.** 1.2 adds the p-codes EFJ and NFJ, which compare and jump, `CYCLE` and `LEAVE` (reserved words only
  once standard procedure 16 says so), and four other standard procedures: 14 reports a language error, 15 duplicates
  the top word, and 17 and 18 push a static link and call with one, for procedures passed as parameters.
- **Real numbers.** 1.1 mended several of 1.0's faults, below.
- **The System Utilities.** From SOS 1.1, their opcodes and standard procedures for real numbers, and the Compiler's
  identifier and tree searches, are execution error 11.

## Found in the conversion

Each is described where it happens:

- 1.0 never returns from converting -32768 to a real.
- 1.0 tests the wrong bit for a signaling NaN, so none signals.
- 1.0's comparison of reals takes the reals' signs as their addresses, so it misses NaNs.
- 1.0's shift of a denormalized mantissa stops one step too soon.
- 1.0's break key handler clears a byte one past the X-byte it means to.
- Before 1.2, a letter with no reserved words makes the identifier search compare 256 entries that are not the table's,
  as Apple Pascal 1.1's does.
- When there is no room on the heap for a disk read's last partial block, the read ends without those bytes and reports
  no error.
- Pascal 1.0's and SOS 1.1's builds end at `$B800`, where SOS starts, and the last bytes are left over from an older
  build.

And in SOS 1.0's:

- `UNITSTATUS` for unit 0 leaves 20 as its I/O result when it has done what was asked.
- Setting the console's keyboard mode with `UNITSTATUS` keeps the wrong byte of the list as the mode.
- The table of attached devices never gets its 20th device, and the count of them goes on past it: with 20 or more,
  the last unit is device 0, and units beyond the table's end are taken from what follows it.
- When a call of an assembled procedure is its segment's only use, memory that SOS gave for the segment is never given
  back.
- Two routines that show each call and each return on the console are still there, and nothing calls them.

## Verification

- **Bytes:** `InterpreterMatchesItsDigest`, with no disk, and `InterpreterMatchesTheDisk` with Apple's disks in
  `RETROCORE_APPLE3_DISKS` (Inconclusive without them), for all six builds.
- **Lint:** `InterpreterDocumentationIsClean` for all six builds, and `EveryRepositorySourceIsCleanInTheEditor`.
- **Contracts:** the `Keeps:` were worked out from the code and not checked in a debugger run: the debugger finds the
  interpreter in memory by its fetch loop and loads none of this source's symbols.
