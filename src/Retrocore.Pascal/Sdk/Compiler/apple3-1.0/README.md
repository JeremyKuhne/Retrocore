# Apple III Pascal 1.0's Compiler

The source of `SYSTEM.COMPILER`, Apple III Pascal 1.0's Compiler, which compiles with that Compiler to the same
segments as Apple's. It is written to the SDK's [Pascal style](../../../../../docs/PascalStyle.md);
[its conversion log](../../../../../docs/conversions/PascalCompilerIII10.md) says how it was made.

It is [Apple III Pascal 1.1's Compiler](../apple3-1.1) without what 1.1 added, and with a few differences of its own
that the conversion log lists; it has 1.1's names, and 1.1's docs where the code is the same. 1.1 added the listing
file's prompt, STRTONUM and NUMTOSTR, p-code version 4, room for more routines and code in a segment, error 277 for a
string over 80 characters, `$E+` for a unit a used unit's interface uses, and EXTFILEM's device names; 1.0 has none of
these, and uses no unit.

Start with `COMPILER.TEXT`: its doc says what the Compiler is and how its files are laid out, and it includes the
others in order. `SYSGLOBALS.TEXT`, the system's globals and procedure headings, is in
[`System/apple3-1.0`](../../System/apple3-1.0).

## Rebuilding it

The source is too long for a floppy disk, so it is compiled from a hard disk: Retrocore's `compile` puts the files on
an emulated ProFile, as /WORK, and names it in the include directives. `R` is `retrocore --pascal` (or
`dotnet Retrocore.Debug.dll --pascal`) and `D` the folder of Apple III Pascal 1.0's disks:

```sh
R compile COMPILER.TEXT "$D/Apple3Pascal1.0Disk1BadFiler.dsk" "$D/Apple3Pascal1.0Disk2.dsk" COMPILED.CODE --includes . --includes ../../System/apple3-1.0
R extract "$D/Apple3Pascal1.0Disk2.dsk" SYSTEM.COMPILER COMPILER.CODE --raw
R compare COMPILER.CODE COMPILED.CODE
```

`compare` reports that the code files' segments are the same.

`PascalCompilerSourceTests.CompilerIII10RebuildsSystemCompiler` does the same with `RETROCORE_APPLE3_DISKS` set, in
about two minutes. Without the disks, `CompilerIII10KeepsItsCode` checks the code's shape: names and comments may
change, the code may not.

## Editing it

Each file opens in Apple's Editor: keep a file under about 15,000 bytes as the Editor stores it, leading blanks packed
(the lint reports one over 16,348) and its lines within 80 columns. A new name follows the style's rules, distinct from
the names around it in its first 8 letters; the round trip checks. A name 1.1's source shares is best changed in both.
