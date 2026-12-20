# Apple Pascal 1.2's Compiler: conversion log

`src/Retrocore.Pascal/Sdk/Compiler/apple2-1.2/`, shipped as `Sdk/Pascal/Compiler/apple2-1.2/`: `SYSTEM.COMPILER`,
Apple Pascal 1.2's Compiler, in the SDK's [Pascal style](../PascalStyle.md), made from 1.3's conversion
([PascalCompiler13.md](PascalCompiler13.md)), whose decisions it follows. A main file, `COMPILER.TEXT`, includes 36
others in order, one of them, `SYSGLOBALS.TEXT`, from `src/Retrocore.Pascal/Sdk/System/apple2-1.2/`. One build:

| Build | How | Tests |
| --- | --- | --- |
| `SYSTEM.COMPILER` on Apple Pascal 1.2's APPLE2 (`UCSD Pascal 1.2_2.DSK`), 38,912 bytes | compiled with APPLE2's Compiler on a 128K IIe | `PascalCompilerSourceTests.Compiler12KeepsItsCode` (the code's shape, without disks); `Compiler12RebuildsSystemCompilerButForOneJumpTableEntry` (with the disks: Apple's p-code in every procedure, and its bytes but for one jump table entry) |

[The folder's README](../../src/Retrocore.Pascal/Sdk/Compiler/apple2-1.2/README.md) has the commands.

## Decisions

- **PC12-1. The source.** Retrocore's decompilation of 1.2's `SYSTEM.COMPILER`, named privately with 1.3's names. 1.2's
  Compiler is 1.3's but for what 1.3 added: the two decompilations have the same 15 segments in the same order and the
  same routines but for 1.3's two (by their procedure dictionaries, 145 to 1.3's 147), and with their numbers left out,
  differ in 345 lines of about 8,500. A script carried 1.3's names over: both were decompiled with every name the
  decompiler could give replaced by a tag for its key (a routine, a variable by its word, a type, a field), their tokens
  aligned, and each of 1.2's keys took the 1.3 key it lined up with most; where the votes were thin, rules decided (the
  system's globals and the types by their numbers, checked against the types' declarations). All but two of the 1,052
  keys 1.2's source uses took a 1.3 name. The named source compiles as the SDK's does.
- **PC12-2. The round trip.** Compiled with 1.2's own Compiler, the source gives Apple's p-code in every procedure,
  and every segment but PASCALCO is byte-identical. PASCALCO is 2 bytes shorter: in PASCALCO.6, the scanner, Apple's
  code has two jump table entries for the end of its big CASE, one for the out-of-range jump and one for the arms'
  jumps, where 1.2's Compiler gives both one label. 1.3's Compiler, which would write the two, stops at the source's
  IDSEARCH and TREESEARCH (error 124), and the Apple III's lay files out larger; so the Compiler Apple built 1.2's
  with is none of those on the disks. `PascalCompilerRoundTripTests.ApplePascal12CompilerRebuildsItselfButForOneJumpTableEntry`
  shows the same from the plain decompilation, and the source's test shares its check.
- **PC12-3. The conversion.** 1.3's scripts, unchanged but for the folders: each declaration has 1.3's new name,
  found by its name in the named source and the routines and records it is in, and its comment becomes its doc as in
  1.3's. 1.3's fixes by hand apply where 1.2 has the same text; 15 are for what only 1.3 has. The code's shape is the
  same before and after, and the round trip gives the same result. The files split by size as 1.3's do, so the types
  are in two files, not three.
- **PC12-4. 1.2's own names.** Two things 1.3 doesn't have: `FileTitle`, the `STRING[40]` type of a file's title
  (`$I`, `$L`), and `EscapeKey`, the system's global that ends `Error`'s wait for a key, where 1.3 uses `CHR(27)`:
  II.0's `USERINFO.ALTMODE`, which follows `SLOWTERM` and `STUPID` in the listing (UCSD20). Both versions then stop
  the Compiler for `CHR(27)`, or for an error above 400 whatever key ends the wait.
  [PascalCompiler12Renames.md](PascalCompiler12Renames.md) has the two; every other name is 1.3's, in
  [PascalCompiler13Renames.md](PascalCompiler13Renames.md).
- **PC12-5. The docs.** A doc is 1.3's where the code is the same; all but 19 are word for word. The others say what
  1.2's code does, checked against it: the version checks (`CheckSystemVersion` wants the system's byte at `$BF21` to
  be 3, and the segments' version is 5), the scanner calling `IDSEARCH` and `TREESEARCH`, `CASESTAT`'s `EndJump`
  without OTHERWISE, `COMPINIT` and `MakeStandardTypes` without the listing prompt and the streams, and `PrepareTitle`
  called only with 40. The type's views are the ones 1.2's code uses: 1.2 reads a variant's own variant part (II.0's
  SUBVAR) in `NewCall` through `ComponentType`, the same word, and has no `IndexRange` or `NestedVariant`.
- **PC12-6. The system's globals.** `System/apple2-1.2/SYSGLOBALS.TEXT` is 1.2's own, beside 1.3's, which
  `PascalIncludeFolders` finds from `Compiler/apple2-1.2`: 1.2's has `EscapeKey`, and its `PrepareTitle` takes a
  `FileTitle`.
