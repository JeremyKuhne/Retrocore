# Apple III Pascal 1.2's Compiler

The source of `SYSTEM.COMPILER`, Apple III Pascal 1.2's Compiler, which compiles with that Compiler to the same
segments as Apple's. It is written to the SDK's [Pascal style](../../../../../docs/PascalStyle.md);
[its conversion log](../../../../../docs/conversions/PascalCompilerIII12.md) says how it was made.

It is [Apple III Pascal 1.1's Compiler](../apple3-1.1) with what 1.2 changed. It asks for the text and the code file
(`AskForFiles`) and the listing file itself, with the system's units DIRSTUFF and EXTFILEM, and, unless the work code
file is SYSTEM.WRK.CODE already, sets the work code file to the code file it writes. It marks a unit whose
initialization is empty `N` after its interface text, and a program that uses the unit doesn't call it. It keeps
`TokenValue` and `TokenConstant` over a part `$IFC` leaves out. What the two have in common has III 1.1's names, and III
1.1's docs where the code is the same.

Start with `COMPILER.TEXT`: its doc says what the Compiler is and how its files are laid out, and it includes the
others in order. `SYSGLOBALS.TEXT`, the system's globals and procedure headings, is in
[`System/apple3-1.2`](../../System/apple3-1.2), with `EXTFILEM.TEXT` and `DIRSTUFF.TEXT`, the interfaces of the
system's units the Compiler uses.

## Rebuilding it

Apple shipped 1.2 as two update disks, whose files go onto 1.1's:
[docs/Pascal.md](../../../../../docs/Pascal.md#apple-iii-pascal-12) builds 1.2's two disks, `Pascal1.2Disk1.dsk` and
`Pascal1.2Disk2.dsk`, with `--pascal sos`. The source is too long for a floppy disk, so it is compiled from a hard
disk: Retrocore's `compile` puts the files on an emulated ProFile, as /WORK, and names it in the include directives.
`R` is `retrocore --pascal` (or `dotnet Retrocore.Debug.dll --pascal`). The two units' interfaces are compiled first,
for the Compiler's `USES`:

```sh
R compile ../../System/apple3-1.2/EXTFILEM.TEXT Pascal1.2Disk1.dsk Pascal1.2Disk2.dsk EXTFILEM.CODE
R compile ../../System/apple3-1.2/DIRSTUFF.TEXT Pascal1.2Disk1.dsk Pascal1.2Disk2.dsk DIRSTUFF.CODE
R compile COMPILER.TEXT Pascal1.2Disk1.dsk Pascal1.2Disk2.dsk COMPILED.CODE --includes . --includes ../../System/apple3-1.2 --unit EXTFILEM.CODE --unit DIRSTUFF.CODE
R extract Pascal1.2Disk2.dsk SYSTEM.COMPILER COMPILER.CODE --raw
R compare COMPILER.CODE COMPILED.CODE
```

`compare` reports that the code files' segments are the same.

`PascalCompilerSourceTests.CompilerIII12RebuildsSystemCompiler` does the same with `RETROCORE_APPLE3_DISKS` set to a
folder with 1.1's disks and the update's, in about two minutes. Without the disks, `CompilerIII12KeepsItsCode` checks
the code's shape: names and comments may change, the code may not.

## Editing it

Each file opens in Apple's Editor: keep a file under about 15,000 bytes as the Editor stores it, leading blanks packed
(the lint reports one over 16,348) and its lines within 80 columns. A new name follows the style's rules, distinct from
the names around it in its first 8 letters, EXTFILEM's and DIRSTUFF's among them, which the Compiler sees through
`USES` and the lint doesn't; the round trip checks. A name III 1.1's source shares is best changed in both.
