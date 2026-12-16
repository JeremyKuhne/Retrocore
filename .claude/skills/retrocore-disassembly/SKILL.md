---
name: retrocore-disassembly
description: Turn an Apple II program into annotated native assembly source that assembles back to the same bytes, naming what it uses of the Monitor, firmware, BASIC and DOS by the SDK sources' names. Use when asked to disassemble, decompile, reverse engineer, list or annotate a binary file, a program on a DOS 3.3 or 3.2 disk image (such as one on a System Master), or a memory image, or to list or extract the files on an Apple II disk image.
license: MIT
compatibility: Requires the .NET SDK. The commands are in Retrocore.Debug; docs/NativeAssembly.md is the syntax reference.
metadata:
   portability: repository
   applicability: retrocore
   risk: local-write
   maturity: canary
   requires: retrocore-native-assembly
---

# Disassembling Apple II programs

Don't write scripts to read disks, decode sectors or disassemble. The debug host has commands for all three, and
they already know the machine's names. Your work is the part they can't do: deciding what each piece of code is
for, and saying so in names and `;;` documentation.

[Procedure.md](Procedure.md) is the same work as numbered steps, each ending in a check, for an agent that should
follow a fixed path; this file is the reference behind it. Both hold the standard below.

## The commands

Build once, then run the host:

```powershell
dotnet build src/Retrocore.Debug -c Release
$host = "artifacts/AnyCPU/Release/Retrocore.Debug/net11.0/Retrocore.Debug.dll"
```

| Step | Command |
| --- | --- |
| List a disk's files | `dotnet $host --dos catalog disk.dsk` (add `--json` to parse it) |
| Copy a file out | `dotnet $host --dos extract disk.dsk "NAME" out.bin` |
| Disassemble a file on a disk | `dotnet $host --disassemble --disk disk.dsk --file "NAME" out.asm` |
| Disassemble a plain binary | `dotnet $host --disassemble in.bin out.asm --origin $0800` |
| List a BASIC program as text | `--dos extract` it, then `dotnet $host --basic list out.bin --dialect applesoft` (or `integer`) |
| Check an edited source | `dotnet $host --check-disassembly out.asm in.bin --origin $0800` (or `--disk disk.dsk --file "NAME"`) |

- **Disk images:** the commands read `.dsk`, `.do`, `.po` (ProDOS sector order) and `.d13` (13 sectors) images, but not
  `.woz`.
- **Names:** `--machine ii|iiplus|iie|iie-enhanced` (default `iiplus`) and `--dos 3.3|3.3-1980|3.2|none` (default
  `3.3`) choose whose names the output uses. Match the disk: a 1980 System Master's program runs under the 1980 DOS.
- **What the command does:** it follows the code from the first byte, names the addresses it uses from the SDK
  sources, and writes native source. It then assembles that source and reports:
  - whether the bytes match, with exit code 0 when they do;
  - the ranges it left as `.byte`, because no code it followed reached them.

## The loop

1. Catalog the disk, and disassemble the file with the right `--machine` and `--dos`.
2. Read the "Bytes left as .byte" report against the source. Each range is one of:
   - **Data** (text, tables, buffers): leave it as data. Optionally mark it in the hints, so code following never
     wanders into it.
   - **Code reached in a way flow analysis can't follow:** a jump table, a pushed address and `RTS`, a routine called
     only from outside, or code after a `JSR` that never returns or takes inline bytes. Add an entry point,
     `noReturn` or `inline` hint.
3. Write a hints file (see below), give it with `--hints`, and rerun until every range is explained.
4. Name things in the hints as you work out what they do. A name inside the program becomes a label, and one
   outside becomes an equate.

The hints file is JSON. Each address is a string such as `"$0812"`, or a number:

```json
{
  "entries": ["$0A10"],
  "data": [{ "start": "$09E2", "end": "$0EFE" }],
  "names": { "$0812": "ReadImage", "$F0": "Pointer", "$03D9": "DOS_RWTS" },
  "comments": { "$0812": "Reads the master image." },
  "noReturn": ["$0900"],
  "inline": { "$0950": 2, "$0960": "zero" }
}
```

The output is a correct starting point, not a finished source. The generated labels are only addresses (`L_0905`,
`D_0E50`), data is hex bytes, and the mnemonics are uppercase unless `--case lower` is given.

The assembled-byte comparison proves that the edited output reconstructs the same bytes; it does not prove that a
routine name, side-effect description, or inferred entry-point contract is correct. Trace each claimed entry and
exit against the selected machine/ROM source or an independent runtime observation. Mark uncertain behavior as an
inference instead of turning it into a factual `In:`, `Out:`, or `Keeps:` claim. See
[retrocore-conformance](../retrocore-conformance/SKILL.md) for choosing an oracle and stating coverage limits.

## Finishing the source

Edit the output by hand into a source someone can maintain: the goal is a disassembly a developer new to the old
machine can follow, naming what it uses of the ROMs and DOS by the SDK sources' names. Follow the
retrocore-native-assembly skill throughout (its syntax rules and its section on converting a source),
[the style guide](../../../docs/AssemblyStyle.md) and [ConvertingSources.md](../../../docs/ConvertingSources.md).
Then:

- **Labels:** put each routine in a `.proc` and rename every generated label after what the code does, as a local
  label of its routine. No name may be only an address. A documented name (from a manual or listing) that you
  change goes in the definition's `;; Also:` section.
- **Equates:** `.include` the SDK's equates instead of repeating their values, for example
  `../Roms/Dos/Equates.asm` and `../Roms/System/FirmwareEquates.asm`. Define only what they lack. DOS's page-3
  entries (`$03D0`-`$03EF`, such as `DosWarmStartJump`) are in `../Roms/Dos/DosInit.asm`, and the vectors from
  `$03F0` up in `../Roms/System/IIeEquates.asm`.
- **Data:** write text as `.byte "TEXT", $0D`, and tables with macros. Name the constants a table or message
  number stands for.
- **Mnemonics:** use lowercase, as the SDK sources do; `--case lower` writes them so.
- **Documentation:** give every definition a `;;` block above it, and each routine `In:` and `Out:` as they apply,
  with links to the definitions it names. After editing comments, check them as the native-assembly skill says.
- **Placement:** work in `artifacts/disassembly/<Name>/`, which git ignores, and include the SDK's equates as
  `.include <Roms/Dos/Equates.asm>`. Only a program from a System Master moves into
  `src/Retrocore.Machines.Apple2/Software/`, once the owner has reviewed it, with its includes made relative
  (`../Roms/Dos/Equates.asm`) and a test that assembles it and pins its SHA-256, as
  `SystemMasterBasicTests.MasterCreateSourceMatchesThe1980Master` does for `MasterCreate.asm`. Other programs stay
  out of the repository.
- **Hints:** keep the hints file beside the source as `<Name>.hints.json`, and commit it with a `Software/` program:
  it records how the code was found. The source is what's maintained.
- **Wording:** in the source and docs, say it assembles byte-identically to the original. Don't say it was
  disassembled or generated.

## The standard

The owner settled these (2026-12-16) for every disassembly, whoever makes it. `--check-disassembly` checks the first
three mechanically.

- **Done** is `RESULT: PASS` from `--check-disassembly` and the review questions at the end of
  [Procedure.md](Procedure.md) answered. A source that passes with weak names is *correct but unfinished*, and says
  so.
- **`Keeps:`** goes only on a routine whose promise the static analysis verifies. The check fails a `Keeps:` it
  refutes (in `LINT`, as `keeps`) and one it cannot verify (in `KEEPS`), as after a call it can't follow: remove
  those rather than argue.
- **Historical names** in a disassembly are copied exactly from the SDK definition of the same thing (or the
  definition uses `Inherit:`); a disassembly never cites a document anew. The check's `ALSO` line compares each.
- **Inferences** are written in `;;` prose as `Inferred from <evidence>: <claim>.`, never as an `In:`, `Out:` or
  `Keeps:` fact. The check lists them under `INFERRED` for the reviewer.
- **A range no code was found to reach**, after two hint attempts, stays as `.byte` under a `;;` block that says
  `Not reached by any code found; purpose unknown.` and what was tried. The check lists them under `UNKNOWN`.

## Pitfalls

- **Page-zero names:** only the Monitor's and the hardware's names are used there. Programs reuse BASIC's and
  DOS's page-zero storage for their own purposes, so name those locations after what this program keeps in them.
- **Machine and DOS:** the wrong `--machine` or `--dos` names addresses by another version's layout. Check that a
  named DOS address really is that routine for the disk's DOS.
- **Wrong entry points:** an entry point in the middle of an instruction or in data makes nonsense. If the source
  stops assembling to the same bytes, the last hint you added is the first suspect.
- **Machine code inside a BASIC program:** a BASIC program that holds machine code among its lines, as
  APPLEVISION does, is not a binary file. Copy it out with `--dos extract`, find the code's address, and disassemble
  that part with `--origin`.
