# Apple III Pascal 1.2's Compiler: conversion log

`src/Retrocore.Pascal/Sdk/Compiler/apple3-1.2/`, shipped as `Sdk/Pascal/Compiler/apple3-1.2/`: `SYSTEM.COMPILER`,
Apple III Pascal 1.2's Compiler, in the SDK's [Pascal style](../PascalStyle.md), made from Apple III Pascal 1.1's
conversion ([PascalCompilerIII11.md](PascalCompilerIII11.md)), whose decisions it follows. A main file, `COMPILER.TEXT`,
includes 39 others in order, one of them, `SYSGLOBALS.TEXT`, from `src/Retrocore.Pascal/Sdk/System/apple3-1.2/`,
where `EXTFILEM.TEXT` and `DIRSTUFF.TEXT`, the interfaces of two system units it uses, are too. One build:

| Build | How | Tests |
| --- | --- | --- |
| `SYSTEM.COMPILER` on Apple III Pascal 1.2's second update disk, /UPDATE2 (`Apple3Pascal1.2UpdateDisk2.dsk`), 44,032 bytes | `EXTFILEM.TEXT` and `DIRSTUFF.TEXT` compiled, then this source with that Compiler on an emulated Apple III, booted from 1.2's disks built from 1.1's and the update's, the files on a ProFile | `PascalCompilerSourceTests.CompilerIII12KeepsItsCode` (the code's shape, without disks); `CompilerIII12RebuildsSystemCompiler` (with Apple III Pascal 1.1's disks and the update's: the same segments) |

[The folder's README](../../src/Retrocore.Pascal/Sdk/Compiler/apple3-1.2/README.md) has the commands.

## Decisions

- **PCIII12-1. The source.** Retrocore's decompilation of III 1.2's `SYSTEM.COMPILER`, named privately with III 1.1's
  names, as III 1.0's was (PCIII10-1). Both have the same 15 code segments, but for their order: III 1.2's `FINISHUP` is
  segment 18, before `COMPOPTI` and `NUMBER`, where III 1.1's is 20. By their procedure dictionaries III 1.2 has 158
  routines to III 1.1's 156, and writes p-code version 6 to III 1.1's 4. With their numbers left out, 984 of the
  decompilation's 9,301 lines that aren't blank are not in the longest common run of III 1.1's lines (Python's
  `difflib`), most of them moved rather than changed: III 1.2 declares its globals in another order. Of the 1,290 keys
  III 1.2's source uses, 1,152 took a III 1.1 name by script, with every type paired by a table, and overrides where
  the globals moved; the other 138, III 1.2's own, were named by hand, as were the comments where its code differs. The
  named source compiles to the same segments as Apple's.
- **PCIII12-2. What III 1.2 changed.** It asks for its files itself: `AskForFiles` asks for the text and the code file
  with DIRSTUFF, opens them, and shows SOS's message for one that won't open (`Opened`); `QuitCompile` stops the
  Compiler; COMPINIT asks for the listing file the same way. Unless the work code file is SYSTEM.WRK.CODE, it sets the
  work code file to the code file it writes (`CodeVolume`, `CodeName`, `CodeDirectories`). So the system's globals it
  declares are II.0's SYSCOM, GFILES and USERINFO's fields one by one, and `FileLevel`, SOS's file level, at which it
  opens its files; PASCALCO's parameters are two words it doesn't use, and its buffers are globals. A unit whose
  initialization is empty (`EmptyStartup`) is marked `N` after its interface text in the code file, beside P and L;
  `UseUnit` reads the mark back and takes the unit's segment (`StartSegment`) out of `UnitsToStart`, so a program that
  uses it doesn't call it. COMPOPTI keeps `TokenValue` and `TokenConstant` over a part `$IFC` leaves out (`SavedValue`,
  `SavedConstant`, `Skipping`), and its routines nest. It takes no time: III 1.1's `StartTime` and `CompileProgram`,
  which took it, are gone, and `KeepPartsResident`, its nested procedures and PASCALCO's body call `CompileBlock`
  themselves. It has no routine view; the `$T` option is set but not read; `CompileSimpleExpression` keeps the sign
  (`HasSign`) apart from its being minus (`Negated`); and `LibraryName` is a STRING.
- **PCIII12-3. The round trip.** As III 1.1's (PCIII11-2), with two units: the interfaces of EXTFILEM and DIRSTUFF are
  compiled first and given to the Compiler as `EXTFILEM.CODE` and `DIRSTUFF.CODE`, which the source's `USES` names. The
  Compiler boots from 1.2's two disks, built as 1.2's update disks say ([Pascal.md](../Pascal.md#apple-iii-pascal-12)).
  The result has the same segments as Apple's, in about two minutes.
  `Apple3PascalCompilerRoundTripTests.CompilerRebuildsItself("1.2")` shows the same from the plain decompilation.
- **PCIII12-4. DIRSTUFF and EXTFILEM.** The system's units in segments 60 and 61, and 62 and 63, of `SYSTEM.PASCAL`,
  with no interface text. `DIRSTUFF.TEXT` and `EXTFILEM.TEXT` declare the data and procedures the Compiler uses, and
  number the others (`Dir4`, `Ext5`...) so that the used ones keep the system's numbers; they are compiled only for
  `USES` and never linked. DIRSTUFF's are named from `SYSTEM.PASCAL`'s p-code, decompiled: `GetCursor` (2), `ShowBox`
  (3), `ReadFileName` (12), `IoErrorMessage` (14), `StartDirStuff` (16), `LastFileName` and `ForCodeFile`. What
  EXTFILEM's do was seen on an emulated Apple III 1.2: `SosToPascal` (3) rewrites `.D1/X.TEXT` as `#4:X.TEXT` and
  `/WORK/A.TEXT` as `WORK:A.TEXT`; `PascalToSos` (4) the other way, `WORK:X` as `/WORK/X`, `#4:X` as `.D1/X` and `*X`
  as `/PASCAL1/X`; and `SetFileLevel` (22) calls SOS's SET_LEVEL, with IORESULT from SOS's error. A program reads 1
  in EXTFILEM's data word.
- **PCIII12-5. The conversion.** III 1.1's scripts, but for the folders: each declaration takes III 1.1's SDK name,
  found by its kind and its name in the named source with the routines it is in; for a routine that moved, by the
  routines it is in in III 1.1 (`EmitReferences` is in `EmitEntries`, and `CondSimple`, `CondTerm`, `CondFactor` and
  `ValueOfVariable` nest in `CondExpression`). Of III 1.2's 1,533 declarations, 1,434 have III 1.1's name; two of
  those changed, as their code did (`HasSign`, `UnusedWord`), and the other 99 are III 1.2's own
  ([PascalCompilerIII12Renames.md](PascalCompilerIII12Renames.md)). The units' names are the SDK's in the Compiler too,
  distinct from its own in 8 letters, as a used unit's are in the program's scope. III 1.1's fixes by hand apply where
  III 1.2 has the same text, and one about code III 1.2 changed doesn't. The code's shape is the same before and after
  but for the units' names, whose uses the shape reads by their text, as it can't see into a unit; the round trip gives
  the same result. The files are III 1.1's, split by size.
- **PCIII12-6. The docs.** A doc is III 1.1's where the code is the same: of the 1,256 declarations in the Compiler's
  folder with a doc comment, counted by Retrocore's model of the source, 1,170 have word for word III 1.1's doc for the
  declaration of the same name in the same routines. The others say what III 1.2's code does, checked against it, or
  name III 1.2 where III 1.1's named III 1.1.
- **PCIII12-7. The system's globals.** III 1.2's own `System/apple3-1.2/SYSGLOBALS.TEXT`. Its globals are II.0's SYSCOM,
  GFILES and USERINFO's fields, with II.0's names in their docs where the Compiler's use matches, from `SystemArea` to
  `PowersOfTen`, then `FileLevel`; the words the Compiler doesn't read are arrays. Its procedures 1 to 9 are III 1.1's,
  `OpenFile` with II.0's parameters, `OpenOld` an INTEGER where II.0's is a BOOLEAN; 10 to 30, which the Compiler
  doesn't call, are declared for the number of 31, `ScanTitle`, Apple III's form of II.0's SCANTITLE.
