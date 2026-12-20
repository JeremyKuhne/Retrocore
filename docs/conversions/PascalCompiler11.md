# Apple Pascal 1.1's Compiler: conversion log

`src/Retrocore.Pascal/Sdk/Compiler/apple2-1.1/`, shipped as `Sdk/Pascal/Compiler/apple2-1.1/`: `SYSTEM.COMPILER`,
Apple Pascal 1.1's Compiler, in the SDK's [Pascal style](../PascalStyle.md), made from 1.2's conversion
([PascalCompiler12.md](PascalCompiler12.md)), whose decisions it follows. A main file, `COMPILER.TEXT`, includes 36
others in order, one of them, `SYSGLOBALS.TEXT`, from `src/Retrocore.Pascal/Sdk/System/apple2-1.1/`. One build:

| Build | How | Tests |
| --- | --- | --- |
| `SYSTEM.COMPILER` on Apple Pascal 1.1's APPLE2 (`UCSD Pascal 1.1_2.dsk`), 38,400 bytes | compiled with that Compiler, its segments marked version 5, on a 128K IIe with 1.2's 128K system | `PascalCompilerSourceTests.Compiler11KeepsItsCode` (the code's shape, without disks); `Compiler11RebuildsSystemCompiler` (with 1.1's and 1.2's disks: the same segments) |

[The folder's README](../../src/Retrocore.Pascal/Sdk/Compiler/apple2-1.1/README.md) has the commands.

## Decisions

- **PC11-1. The source.** Retrocore's decompilation of 1.1's `SYSTEM.COMPILER`, named privately with 1.2's names, as
  1.2's was with 1.3's (PC12-1). The two decompilations have the same 15 segments in the same order and, by their
  procedure dictionaries, 142 routines to 1.2's 145, and with their numbers left out, differ in 387 lines of about
  8,400. The same script carried 1.2's names over, by the tokens' alignment, with the types matched by their
  declarations' shapes; the six types whose declarations 1.1 changed took only their own name by rule, and their fields
  by the alignment. Of the 1,044 keys 1.1's source uses, 1,024 took a 1.2 name by script; the other 20, the types and
  variants 1.2 doesn't have or has in another order, and their fields, were named by hand, some with 1.2's names
  (PC11-4), as were the comments where 1.1's code differs. The named source compiles as the SDK's does.
- **PC11-2. The round trip.** 1.1's 64K system stops the Compiler with a stack overflow, and 1.1 has no 128K system.
  1.2's 128K system refuses 1.1's Compiler, version 2, but runs it with its segments marked version 5, 1.2's; the code
  it writes is still its own, version 2. So the round trip runs there, and every segment is the same as Apple's.
  `PascalCompilerRoundTripTests.ApplePascal11CompilerRebuildsItself` shows the same from the plain decompilation.
- **PC11-3. The conversion.** 1.2's scripts, unchanged but for the folders: each declaration that 1.2's source has takes
  1.2's new name, found by its kind and its name in the named source with the routines and records it is in, and its
  comment becomes its doc as in 1.2's. 1.2's fixes by hand apply where 1.1 has the same text. The code's shape is the
  same before and after, and the round trip gives the same result. The files are 1.2's, split by size, so PASCALCO2's
  parts break at other routines.
- **PC11-4. 1.1's own names.** `ValueEntry`'s variants are in 1.1's order: `ValueFields` is 1.1's real and long integer
  variant, not 1.2's string variant, and `ValueStringView` is the string's; `ValueSetView` and `ValueMembersView` are
  1.2's. New are the lexical stack's view of its procedure as `BODYPART` takes it (`LexicalFields`, `LexicalRoutineView`
  and its `BodyRoutine`), the identifier's words `BODYPART` reads through it (`RoutineView` and its eight fields,
  `ViewedRoutine`, `ViewSpelling`, `SizePointer`), and `WordAsArray`. Two words 1.2 calls `Unused`, `DECLARAT`'s and
  `WithStatement`'s, 1.1 uses: `BaseWord`, for its address, and `AddressWords`, the words `WithStatement` takes for the
  records' addresses. `NewEntry` is `MakeResident`'s, as 1.1 has no `AddResident`.
  [PascalCompiler11Renames.md](PascalCompiler11Renames.md) has them; every other name is 1.2's.
- **PC11-5. The docs.** A doc is 1.2's where the code is the same: 1,099 of the 1,139 doc comments are word for word,
  line breaks included, in the same 1.2 file. The others say what 1.1's code does, checked against it: no check of the
  system's version (`CheckSystemVersion`, `UnitsWithoutSwapping` and the memory views are 1.2's only); segments 0 to 31
  (`SegmentNumbers`, `SlotTable`, `KindSet`, the `$NS` option); `MakeResident` making each entry itself, without
  `AddResident`; `ForwardUndefined` a procedure that sets `ErrorNumber` to 117, not a function; `CompileProgram` calling
  `FINISHUP`; `DECLARAT` writing the 35 bytes 3,200 below `BaseWord` to unit 3 unless `$Q+`; and the version, 2.
- **PC11-6. The system's globals.** 1.1's own `System/apple2-1.1/SYSGLOBALS.TEXT`, beside 1.2's, is the folder
  `PascalIncludeFolders` finds from `Compiler/apple2-1.1`. It is 1.2's but for the four docs that name the version; a
  folder of its own keeps each Compiler's build to its own folders.
