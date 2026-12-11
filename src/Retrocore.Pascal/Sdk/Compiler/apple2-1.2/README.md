# Apple Pascal 1.2's Compiler

The source of `SYSTEM.COMPILER`, Apple Pascal 1.2's Compiler, which compiles with 1.2's Compiler to Apple's p-code in
every procedure and to its bytes but for one jump table entry. It is written to the SDK's
[Pascal style](../../../../../docs/PascalStyle.md);
[its conversion log](../../../../../docs/conversions/PascalCompiler12.md) says how it was made.

It is [1.3's Compiler](../apple2-1.3) without what 1.3 added, such as OTHERWISE, the byte and word streams, the listing
file prompt, and `ScanIdentifier` and `SearchTree` in 6502 code, and with smaller limits (a code buffer of 1,300 bytes,
routine numbers up to 148 a segment, 149 for an external). 1.2 calls the standard procedures `IDSEARCH` and `TREESEARCH`
instead of the 6502 code, so there is no `ASSEMBLED.TEXT`, and no Assembler or Linker step. What the two have in common
has 1.3's names and docs.

Start with `COMPILER.TEXT`: its doc says what the Compiler is and how its files are laid out, and it includes the
others in order. `SYSGLOBALS.TEXT`, the system's globals and procedure headings, is in
[`System/apple2-1.2`](../../System/apple2-1.2).

## Rebuilding it

On an emulated 128K IIe with Apple Pascal 1.2's disks, where `R` is `retrocore --pascal` (or
`dotnet Retrocore.Debug.dll --pascal`), `D` the disks' folder, and `APPLE1-128K.dsk` APPLE1 (`UCSD Pascal 1.2_1.DSK`)
with APPLE3's 128K system (`128K.APPLE` and `128K.PASCAL` as `SYSTEM.APPLE` and `SYSTEM.PASCAL`; the 64K system runs
out of room):

```sh
R compile COMPILER.TEXT APPLE1-128K.dsk "$D/UCSD Pascal 1.2_2.DSK" COMPILED.CODE --includes . --includes ../../System/apple2-1.2 --iie
R extract "$D/UCSD Pascal 1.2_2.DSK" SYSTEM.COMPILER COMPILER.CODE --raw
R compare COMPILER.CODE COMPILED.CODE
```

`compare` reports one difference: PASCALCO is 2 bytes shorter. In Apple's PASCALCO.6, the scanner's big CASE has two
jump table entries for its end, one for the out-of-range jump and one for the arms' jumps; 1.2's Compiler gives both
one label, so one word. The jumps go to the same places. The Compiler Apple built 1.2's with gave the out-of-range jump
a label of its own, as 1.3's does.

`PascalCompilerSourceTests.Compiler12RebuildsSystemCompilerButForOneJumpTableEntry` does the same with
`RETROCORE_APPLE2_PASCAL_DISKS` set, in about two minutes, and checks that every procedure's p-code is Apple's. Without
the disks, `Compiler12KeepsItsCode` checks the code's shape: names and comments may change, the code may not.

## Editing it

Each file opens in Apple's Editor on any version: keep a file under about 15,000 bytes (the lint reports one over
16,348) and its lines within 80 columns. A new name follows the style's rules, distinct from the names around it
in its first 8 letters; the lint and the round trip check. A name 1.3's source shares is best changed in both.
