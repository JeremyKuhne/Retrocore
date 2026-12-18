# Apple Pascal 1.0's Compiler

The source of `SYSTEM.COMPILER`, Apple Pascal 1.0's Compiler, which compiles with 1.0's Compiler to the same segments
as Apple's. It is written to the SDK's [Pascal style](../../../../../docs/PascalStyle.md);
[its conversion log](../../../../../docs/conversions/PascalCompiler10.md) says how it was made.

It is [1.1's Compiler](../apple2-1.1) with fewer segments: six of its own, numbered 7 to 12 after the FORWARD segments
SEG2 to SEG6, as 1.0 has no `NS` option. What 1.1 makes segments of their own (the statements, a body's start and
end, the options, numbers and strings, the end) are procedures here. 1.0 also compiles `SEPARATE UNIT`, keeps a list
of the libraries its units are used from, and has no option `E`. What the two have in common has 1.1's names and
docs.

Start with `COMPILER.TEXT`: its doc says what the Compiler is and how its files are laid out, and it includes the
others in order. `SYSGLOBALS.TEXT`, the system's globals, is in [`System/apple2-1.0`](../../System/apple2-1.0).

## Rebuilding it

1.0's 64K system runs out of room, and 1.0 has no 128K system, so it compiles on an emulated 128K IIe with 1.2's: `R`
is `retrocore --pascal` (or `dotnet Retrocore.Debug.dll --pascal`), `D` the disks' folder, `APPLE1-128K.dsk` 1.2's
APPLE1 (`UCSD Pascal 1.2_1.DSK`) with its APPLE3's 128K system (`128K.APPLE` and `128K.PASCAL` as `SYSTEM.APPLE` and
`SYSTEM.PASCAL`), and `TOOLS10.dsk` a copy of 1.2's APPLE2 (`UCSD Pascal 1.2_2.DSK`) with 1.0's `SYSTEM.COMPILER` in
place of 1.2's, each of its segments marked version 5 (bits 13 to 15 of the segment's information word, at bytes 256
to 287 of the file), as for [1.1's](../apple2-1.1/README.md). The code the Compiler writes is its own, version 1.

```sh
R compile COMPILER.TEXT APPLE1-128K.dsk TOOLS10.dsk COMPILED.CODE --includes . --includes ../../System/apple2-1.0 --iie
R extract "$D/UCSD Pascal 1.0_2.DSK" SYSTEM.COMPILER COMPILER.CODE --raw
R compare COMPILER.CODE COMPILED.CODE
```

`compare` reports that the code files' segments are the same.

`PascalCompilerSourceTests.Compiler10RebuildsSystemCompiler` does the same with `RETROCORE_APPLE2_PASCAL_DISKS` set,
in a few minutes. Without the disks, `Compiler10KeepsItsCode` checks the code's shape: names and comments may change,
the code may not. `PascalCompilerRoundTripTests.ApplePascal10CompilerRebuildsItself` compiles 1.0's decompiled source,
in one file, on Apple III Pascal instead.

## Editing it

Each file opens in Apple's Editor on any version: keep a file under about 15,000 bytes (the lint reports one over
16,348) and its lines within 80 columns. A new name follows the style's rules, distinct from the names around it
in its first 8 letters; the lint and the round trip check. A name 1.1's source shares is best changed in both.
