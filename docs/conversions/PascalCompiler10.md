# Apple Pascal 1.0's Compiler: conversion log

`src/Retrocore.Pascal/Sdk/Compiler/apple2-1.0/`, shipped as `Sdk/Pascal/Compiler/apple2-1.0/`: `SYSTEM.COMPILER`,
Apple Pascal 1.0's Compiler, in the SDK's [Pascal style](../PascalStyle.md), made from 1.1's conversion
([PascalCompiler11.md](PascalCompiler11.md)), whose decisions it follows. A main file, `COMPILER.TEXT`, includes 31
others in order, one of them, `SYSGLOBALS.TEXT`, from `src/Retrocore.Pascal/Sdk/System/apple2-1.0/`. One build:

| Build | How | Tests |
| --- | --- | --- |
| `SYSTEM.COMPILER` on Apple Pascal 1.0's APPLE2 (`UCSD Pascal 1.0_2.DSK`), 36,352 bytes | compiled with that Compiler, its segments marked version 5, on a 128K IIe with 1.2's 128K system | `PascalCompilerSourceTests.Compiler10KeepsItsCode` (the code's shape, without disks); `Compiler10RebuildsSystemCompiler` (with 1.0's and 1.2's disks: the same segments) |

[The folder's README](../../src/Retrocore.Pascal/Sdk/Compiler/apple2-1.0/README.md) has the commands.

## Decisions

- **PC10-1. The source.** Retrocore's decompilation of 1.0's `SYSTEM.COMPILER`, named privately with 1.1's names, as
  1.1's was with 1.2's (PC11-1). 1.0 has 7 code segments (PASCALCO and its six, 7 to 12) to 1.1's 15, and, by their
  procedure dictionaries, 131 routines to 1.1's 142; with their numbers left out, 1,857 of the decompilation's 8,330
  lines have no match in 1.1's. 1.1's segments `STATEMEN`, `CASESTAT`, `FORSTATE`, `BODY1`, `BODY3`, `COMPOPTI`,
  `NUMSTRIN` and `FINISHUP` are procedures here, or parts of one. The script that carried 1.2's names to 1.1 does the
  same here, with two additions: a second pass pairs the routines that moved (each with the 1.1 routine it is most like,
  and aligns their tokens), and the types the alignment of their declarations' shapes paired wrongly (most after the
  52nd, one or two off) are paired by a table. Of the 983 keys 1.0's source uses, 969 took a 1.1 name by script, some of
  them with an override where the votes went to the wrong routine (checked by a report of each local carried from a
  routine other than its own's); the other 14, 1.0's own, were named by hand, as were the comments where 1.0's code
  differs. The named source compiles to the same segments as Apple's.
- **PC10-2. The round trip.** 1.0's 64K system runs out of memory in COMPINIT, and 1.0 has no 128K system. As for 1.1's
  (PC11-2), 1.2's 128K system runs 1.0's Compiler with its segments marked version 5; the code it writes is still its
  own, version 1. There it reads include files too, so the source can be in many, and every segment is the same as
  Apple's. `PascalCompilerRoundTripTests.ApplePascal10CompilerRebuildsItself` shows the same from the plain
  decompilation, in one file, on Apple III Pascal.
- **PC10-3. The conversion.** 1.1's scripts, unchanged but for the folders: each declaration that 1.1's source has
  takes 1.1's new name, found by its kind and its name in the named source with the routines it is in; for a routine
  that moved, by the routines it is in in 1.1 (`Statement`'s are 1.1's `STATEMEN`'s, `SkipComment`'s are `COMPOPTI`'s,
  `ScanNumber` and `ScanString` are `NUMSTRIN`'s, `EmitUnitCode` is `BODY3`'s). 1.1's fixes by hand apply where 1.0
  has the same text. The code's shape is the same before and after, and the round trip gives the same result. The
  files are 1.1's where the same code is in them, split by size: `STATEMEN1` and `STATEMEN2` have `Statement`, with
  `CaseStatement` and `ForStatement`, and the other parts of `BODYPART` are numbered in order, `BODYPART1` to
  `BODYPART4`; there are no `CASESTAT`, `FORSTATE`, `BODY1`, `BODY3`, `COMPOPTI`, `NUMSTRIN` or `FINISHUP` files.
- **PC10-4. 1.0's own names.** `Statement`, `CaseStatement` and `ForStatement`, which 1.1 makes segments; `NoSwapping`,
  which is 1.1's `Swapping` the other way round (`$S-` sets it, and enough memory, MEMAVAIL over 9950); the separate
  units (`InSeparateUnit`, `UsesSeparate`, and token 54, `KeywordSeparateToken`, as `SEPARATE`'s first eight letters are
  a reserved word); the list of libraries the units are used from (`Libraries`, `LibraryItem`, `LibraryReference`,
  `LibraryTitle`, `EnterLibrary`); `SymbolEntry`'s word 10 as a BOOLEAN, `OffsetFlag`; the system's globals as files,
  `SystemFiles`; `TypeEntry`'s view of a record's first field with the last constant, `TypeListView`, as 1.0 pairs word
  2's meanings the other way from 1.1. 1.0 has no option `E`, so no `AllowUnitFiles`.
  [PascalCompiler10Renames.md](PascalCompiler10Renames.md) has them; every other name is 1.1's.
- **PC10-5. The docs.** A doc is 1.1's where the code is the same: 1,010 of the 1,060 declarations' doc comments are
  word for word one of 1.1's. The others say what 1.0's code does, checked against it: the segments numbered 7 to 12
  after the FORWARD segments `SEG2` to `SEG6`, 1.0 having no `NS` option; a segment's slot its number MOD 16, without
  1.1's `SlotTable`; `CompileProgram` writing the segment dictionary itself, with `Libraries`; `CompileRoutineBody`'s
  start and end in it, with `EmitUnitCode`; a unit's data segment in `RoutineNumber` and `CodeSegment`, one word before
  1.1's; `UnitFile` never 1; and the version, 1.
- **PC10-6. The system's globals.** 1.0's own `System/apple2-1.0/SYSGLOBALS.TEXT`, beside 1.1's. 1.0's Compiler
  declares none of the system's procedures, so it has the globals only, and `SystemFiles` for their head.
