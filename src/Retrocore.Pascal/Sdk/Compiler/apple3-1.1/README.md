# Apple III Pascal 1.1's Compiler

The source of `SYSTEM.COMPILER`, Apple III Pascal 1.1's Compiler, which compiles with that Compiler to the same
segments as Apple's. It is written to the SDK's [Pascal style](../../../../../docs/PascalStyle.md);
[its conversion log](../../../../../docs/conversions/PascalCompilerIII11.md) says how it was made.

It is [Apple Pascal 1.3's Compiler](../apple2-1.3) with what Apple III Pascal changed: conditional compilation (`$SETC`,
`$IFC`, `$ELSEC`, `$ENDC`), options by name (`$RANGECHECK-`), code for an Apple III or, with the compile-time variable
APPLE set to 2, an Apple II, the used units' checks in the segment dictionary, and NUMBER, a segment for numbers alone
(strings are `NextToken`'s own `ScanString`). It calls IDSEARCH and TREESEARCH as standard procedures, where 1.3 has
them in 6502 code. What the two have in common has 1.3's names, and 1.3's docs where the code is the same.

Start with `COMPILER.TEXT`: its doc says what the Compiler is and how its files are laid out, and it includes the
others in order. `SYSGLOBALS.TEXT`, the system's globals and procedure headings, is in
[`System/apple3-1.1`](../../System/apple3-1.1), with `EXTFILEM.TEXT`, the interface of the system's unit EXTFILEM,
which the Compiler uses.

## Rebuilding it

The source is too long for a floppy disk, so it is compiled from a hard disk: Retrocore's `compile` puts the files on
an emulated ProFile, as /WORK, and names it in the include directives. `R` is `retrocore --pascal` (or
`dotnet Retrocore.Debug.dll --pascal`) and `D` the folder of Apple III Pascal 1.1's disks. EXTFILEM's interface is
compiled first, for the Compiler's `USES`:

```sh
R compile ../../System/apple3-1.1/EXTFILEM.TEXT "$D/Apple3Pascal1.1Disk1.dsk" "$D/Apple3Pascal1.1Disk2.dsk" EXTFILEM.CODE
R compile COMPILER.TEXT "$D/Apple3Pascal1.1Disk1.dsk" "$D/Apple3Pascal1.1Disk2.dsk" COMPILED.CODE --includes . --includes ../../System/apple3-1.1 --unit EXTFILEM.CODE
R extract "$D/Apple3Pascal1.1Disk2.dsk" SYSTEM.COMPILER COMPILER.CODE --raw
R compare COMPILER.CODE COMPILED.CODE
```

`compare` reports that the code files' segments are the same.

`PascalCompilerSourceTests.CompilerIII11RebuildsSystemCompiler` does the same with `RETROCORE_APPLE3_DISKS` set, in
about two minutes. Without the disks, `CompilerIII11KeepsItsCode` checks the code's shape: names and comments may
change, the code may not.

## Editing it

Each file opens in Apple's Editor: keep a file under about 15,000 bytes as the Editor stores it, leading blanks packed
(the lint reports one over 16,348) and its lines within 80 columns. A new name follows the style's rules, distinct from
the names around it in its first 8 letters, EXTFILEM's among them, which the Compiler sees through `USES` and the lint
doesn't; the round trip checks. A name 1.3's source shares is best changed in both.
