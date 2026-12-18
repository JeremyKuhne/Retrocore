# Apple III Pascal 1.0's Compiler: conversion log

`src/Retrocore.Pascal/Sdk/Compiler/apple3-1.0/`, shipped as `Sdk/Pascal/Compiler/apple3-1.0/`: `SYSTEM.COMPILER`,
Apple III Pascal 1.0's Compiler, in the SDK's [Pascal style](../PascalStyle.md), made from Apple III Pascal 1.1's
conversion ([PascalCompilerIII11.md](PascalCompilerIII11.md)), whose decisions it follows. A main file, `COMPILER.TEXT`,
includes 38 others in order, one of them, `SYSGLOBALS.TEXT`, from `src/Retrocore.Pascal/Sdk/System/apple3-1.0/`. One
build:

| Build | How | Tests |
| --- | --- | --- |
| `SYSTEM.COMPILER` on Apple III Pascal 1.0's /PASCAL2 (`Apple3Pascal1.0Disk2.dsk`), 40,960 bytes | This source with that Compiler on an emulated Apple III, the files on a ProFile | `PascalCompilerSourceTests.CompilerIII10KeepsItsCode` (the code's shape, without disks); `CompilerIII10RebuildsSystemCompiler` (with Apple III Pascal 1.0's disks: the same segments) |

[The folder's README](../../src/Retrocore.Pascal/Sdk/Compiler/apple3-1.0/README.md) has the commands.

## Decisions

- **PCIII10-1. The source.** Retrocore's decompilation of III 1.0's `SYSTEM.COMPILER`, named privately with III 1.1's
  names, as III 1.1's was with 1.3's (PCIII11-1). Both have the same 15 code segments and, by their procedure
  dictionaries, 156 routines each; III 1.0's writes p-code version 3, III 1.1's 4. With their numbers left out, 18 of
  the decompilation's 8,955 lines that aren't blank have no match in III 1.1's. Of the 1,127 keys III 1.0's source uses,
  1,125 took a III 1.1 name by script, with an override for 9 of the main segment's globals, which are 105 or 107 words
  lower than III 1.1's, for the system's powers of ten, and for one view of a standard procedure's parameter; the other
  2, the variant labels of the information word's record, have no names in either. The comments where its code differs
  were changed by hand. The named source compiles to the same segments as Apple's.
- **PCIII10-2. What III 1.1 added.** III 1.0 has none of it: the listing file's prompt at the start, with EXTFILEM's
  device names (so no `USES` and no unit); STRTONUM and NUMTOSTR; p-code version 4 (III 1.0 writes `TargetApple`); room
  for 255 routines and 2,000 bytes of code in a segment (III 1.0: 150 and 1,300); error 277 for a string over 80
  characters; `$E+` for a unit a used unit's interface uses; error 400 left out in source `$IFC` skips; and EscapeKey to
  stop the Compiler at an error, where III 1.0 tests for CHR(27). A `$IFC` met in a part being skipped is tested in III
  1.0, its part or its `$ELSEC` part compiled by the result; III 1.1 skips it whole. The code differs in a few places
  too. `EXIT` notes its Linker reference after both its constants, at the same byte. A program's body ends its used
  units and libraries before its resident segments, and starts them after, where III 1.1 does the resident segments
  first and last; and in any body that keeps segments resident, their Linker references are at the operand of their CSP,
  where III 1.1's are at their segment's constant. The system's information file is `*SYSTEM.INFO[*]`, III 1.1's
  `%SYSTEM.INFO[*]`.
- **PCIII10-3. The round trip.** As III 1.1's (PCIII11-2), with no unit: the files go on an emulated ProFile, as /WORK,
  and the source compiles with III 1.0's Compiler, booted from `Apple3Pascal1.0Disk1BadFiler.dsk`, to the same
  segments as Apple's, in about two minutes. `Apple3PascalCompilerRoundTripTests.CompilerRebuildsItself("1.0")` shows
  the same from the plain decompilation.
- **PCIII10-4. The conversion.** III 1.1's scripts, but for the folders: each declaration takes III 1.1's SDK name,
  found by its kind and its name in the named source with the routines it is in. All 1,432 of III 1.0's declarations
  have one, and none of III 1.0's own is new, so there is no table of renames: every name is III 1.1's
  ([PascalCompilerIII11Renames.md](PascalCompilerIII11Renames.md) and
  [PascalCompiler13Renames.md](PascalCompiler13Renames.md)). III 1.1's fixes by hand apply where III 1.0 has the same
  text. The code's shape is the same before and after, and the files are III 1.1's, split by size.
- **PCIII10-5. The docs.** A doc is III 1.1's where the code is the same: 1,188 of the 1,202 declarations' doc
  comments, counted by Retrocore's model of the source, are word for word III 1.1's. The other 14 say what III 1.0's
  code does, checked against it, or name III 1.0 where III 1.1's named III 1.1.
- **PCIII10-6. The system's globals.** III 1.0's own `System/apple3-1.0/SYSGLOBALS.TEXT`, III 1.1's but for two docs:
  `EscapeKey`'s says the Compiler stops for CHR(27), and `PrepareTitle`'s that the Compiler calls it for `$I` and `$L`
  alone.
