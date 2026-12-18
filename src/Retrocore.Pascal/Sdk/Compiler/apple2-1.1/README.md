# Apple Pascal 1.1's Compiler

The source of `SYSTEM.COMPILER`, Apple Pascal 1.1's Compiler, which compiles with 1.1's Compiler to the same segments
as Apple's. It is written to the SDK's [Pascal style](../../../../../docs/PascalStyle.md);
[its conversion log](../../../../../docs/conversions/PascalCompiler11.md) says how it was made.

It is [1.2's Compiler](../apple2-1.2) but for what 1.2 changed: 1.1 doesn't check the system's version, numbers
segments 0 to 31, not 0 to 63, and checks less. It has 1.2's limits (a code buffer of 1,300 bytes,
routine numbers up to 148 a segment, 149 for an external). What the two have in common has 1.2's names and docs,
which are mostly 1.3's.

Start with `COMPILER.TEXT`: its doc says what the Compiler is and how its files are laid out, and it includes the
others in order. `SYSGLOBALS.TEXT`, the system's globals and procedure headings, is in
[`System/apple2-1.1`](../../System/apple2-1.1).

## Rebuilding it

1.1's 64K system runs out of room, and 1.1 has no 128K system, so it compiles on an emulated 128K IIe with 1.2's: `R`
is `retrocore --pascal` (or `dotnet Retrocore.Debug.dll --pascal`), `D` the disks' folder, `APPLE1-128K.dsk` 1.2's
APPLE1 (`UCSD Pascal 1.2_1.DSK`) with its APPLE3's 128K system (`128K.APPLE` and `128K.PASCAL` as `SYSTEM.APPLE` and
`SYSTEM.PASCAL`), and `TOOLS11.dsk` a copy of 1.2's APPLE2 (`UCSD Pascal 1.2_2.DSK`) with 1.1's `SYSTEM.COMPILER` in
place of 1.2's, each of its segments marked version 5 (bits 13 to 15 of the segment's information word, at bytes 256
to 287 of the file): 1.2's system runs only its own version, and 1.1's is 2. The code the Compiler writes is its own,
version 2.

```sh
R compile COMPILER.TEXT APPLE1-128K.dsk TOOLS11.dsk COMPILED.CODE --includes . --includes ../../System/apple2-1.1 --iie
R extract "$D/UCSD Pascal 1.1_2.dsk" SYSTEM.COMPILER COMPILER.CODE --raw
R compare COMPILER.CODE COMPILED.CODE
```

`compare` reports that the code files' segments are the same.

`PascalCompilerSourceTests.Compiler11RebuildsSystemCompiler` does the same with `RETROCORE_APPLE2_PASCAL_DISKS` set,
in a few minutes. Without the disks, `Compiler11KeepsItsCode` checks the code's shape: names and comments may change,
the code may not.

## Editing it

Each file opens in Apple's Editor on any version: keep a file under about 15,000 bytes (the lint reports one over
16,348) and its lines within 80 columns. A new name follows the style's rules, distinct from the names around it
in its first 8 letters; the lint and the round trip check. A name 1.2's source shares is best changed in both.
