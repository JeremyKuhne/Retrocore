# Apple III Pascal 1.1's Compiler: conversion log

`src/Retrocore.Pascal/Sdk/Compiler/apple3-1.1/`, shipped as `Sdk/Pascal/Compiler/apple3-1.1/`: `SYSTEM.COMPILER`,
Apple III Pascal 1.1's Compiler, in the SDK's [Pascal style](../PascalStyle.md), made from Apple Pascal 1.3's
conversion ([PascalCompiler13.md](PascalCompiler13.md)), whose decisions it follows. A main file, `COMPILER.TEXT`,
includes 38 others in order, one of them, `SYSGLOBALS.TEXT`, from `src/Retrocore.Pascal/Sdk/System/apple3-1.1/`,
where `EXTFILEM.TEXT`, the interface of a system unit it uses, is too. One build:

| Build | How | Tests |
| --- | --- | --- |
| `SYSTEM.COMPILER` on Apple III Pascal 1.1's /PASCAL2 (`Apple3Pascal1.1Disk2.dsk`), 41,472 bytes | `EXTFILEM.TEXT` compiled, then this source with that Compiler on an emulated Apple III, the files on a ProFile | `PascalCompilerSourceTests.CompilerIII11KeepsItsCode` (the code's shape, without disks); `CompilerIII11RebuildsSystemCompiler` (with Apple III Pascal 1.1's disks: the same segments) |

[The folder's README](../../src/Retrocore.Pascal/Sdk/Compiler/apple3-1.1/README.md) has the commands.

## Decisions

- **PCIII11-1. The source.** Retrocore's decompilation of III 1.1's `SYSTEM.COMPILER`, named privately with 1.3's
  names, as Apple Pascal 1.0's was with 1.1's (PC10-1). Both have 15 code segments, III 1.1's `NUMBER` where 1.3 has
  `NUMSTRIN`; by their procedure dictionaries III 1.1 has 156 routines to 1.3's 147, 2 of them 1.3's 6502 code. With
  their numbers left out, 288 of the decompilation's 9,083 lines that aren't blank have no match in 1.3's. The script
  that carried 1.1's names to 1.0 does the same here, with every type paired by a table, not by the shapes of their
  declarations. Of the 1,166 keys III 1.1's source uses, 1,017 took a 1.3 name by script, some with an override where
  the votes went to the wrong routine; the other 149, III 1.1's own, were named by hand, as were the comments where its
  code differs. The named source compiles to the same segments as Apple's.
- **PCIII11-2. The round trip.** The source is too long for a floppy disk, so it is compiled from a ProFile: Retrocore
  puts the files on an emulated one, as /WORK, and names it in each include directive (`/WORK/DECLARAT1.TEXT`), as
  `--includes` does for Apple III Pascal. EXTFILEM's interface is compiled first and given to the Compiler as
  `EXTFILEM.CODE`, which the source's `USES` names. The result has the same segments as Apple's, in about two minutes.
  `Apple3PascalCompilerRoundTripTests.CompilerRebuildsItself("1.1")` shows the same from the plain decompilation, in
  one file split in two.
- **PCIII11-3. EXTFILEM.** The system's unit in segments 62 and 63 of `SYSTEM.PASCAL`, in 6502 code, with no interface
  text; the Compiler calls its procedure 3 on the listing file's name. `EXTFILEM.TEXT` declares its data word and its
  procedures 2 and 3, by which the Compiler numbers them; it is compiled only for `USES` and never linked. What
  procedure 3, `TranslateDevice`, does was seen on an emulated Apple III 1.1: it rewrites a title that starts with a
  SOS device's name as the device's Pascal unit, `.D1/X.TEXT` as `#4:X.TEXT` and `.CONSOLE` as `#1:!`, and leaves
  others, `.PROFILE` among them, as they are. A program reads 1 in the data word; procedure 2 was not called.
- **PCIII11-4. The conversion.** 1.3's scripts, as 1.2's conversion adapted them, but for the folders: each
  declaration that 1.3's source has takes 1.3's new name, found by its kind and its name in the named source with the
  routines it is in; for a routine that moved, by the routines it is in in 1.3 (`NUMBER`'s are 1.3's `ScanNumber`'s,
  and `ScanString`, which `NextToken` holds, is `NUMSTRIN`'s). 1.3's fixes by hand apply where III 1.1 has the same
  text, and 1.2's own about 1.2's code don't. The code's shape is the same before and after but for the name of
  `TranslateDevice`, whose call the shape reads by its text, as it can't see into the unit; the round trip gives the
  same result. The files are 1.3's where the same code is in them, split by size; `NUMBER.TEXT` has `NUMBER`, and
  `COMPOPTI` is in two parts.
- **PCIII11-5. III 1.1's own names.** The conditional compilation (`CondTree`, `CondStates`, `SetVariable`,
  `CondExpression` and the routines under it), the option words (`ReadOptionWord`), the target (`TargetApple`,
  `FileWords`, `UntypedWords`), the unit checks (`UnitSums`), `SwapLess`, `PutNumber`, and the views of identifiers the
  decompiler made for III 1.1's code (`RoutineView`, NUMTOSTR's parameters). Five of 1.3's names change: the segment
  dictionary's three records' `Number` is `NumberOfSegment`, a label's `Number` is `LabelNumber`, and `ScanString`'s
  buffer `Characters` is `ScannedChars`. The segment `NUMBER`, whose name the code file keeps, is `Number` to the
  Compiler, and Retrocore's model of the source read the fields as it. 1.3's `Characters` shares its first 8 letters
  with `Character`, a name that `NextToken`, which holds the buffer here, declares. A name a used unit declares is in
  the program's scope too, so EXTFILEM's are distinct from the Compiler's in 8 letters (`FirstDataWord`, not
  `UnitDataWord`, whose first 8 letters are `UnitDataSegment`'s); the lint can't see them, and the round trip checks.
  [PascalCompilerIII11Renames.md](PascalCompilerIII11Renames.md) has them; every other name is 1.3's.
- **PCIII11-6. The docs.** A doc is 1.3's where the code is the same: 1,034 of the 1,224 declarations' doc comments,
  counted by Retrocore's model of the source, are word for word one of 1.3's. The others say what III 1.1's code does,
  checked against it; two say how 1.3 differs (`NUMBER`, `PrepareTitle`).
- **PCIII11-7. The system's globals.** III 1.1's own `System/apple3-1.1/SYSGLOBALS.TEXT`. Its system's first
  procedures take the same parameters as II.0's, so they have II.0's names; procedure 9 takes those of 1.3's 43, so it
  is `PrepareTitle`. The Compiler reads two more globals than 1.3's: `EscapeKey`, 1.2's name for II.0's ALTMODE, and
  `PowersOfTen`, II.0's IPOT, with the 215 words between them as `SystemGap`.
