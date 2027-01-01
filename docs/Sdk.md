# The Retrocore SDK

The SDK builds one project for several machines. A project in assembly, or assembly and BASIC, names its targets, each a
machine and what the program runs under on it. Retrocore gives each target its headers and defines, places the program
in that target's free memory, writes the tape or disk that the machine loads, and debugs the active target with F5.

This page describes a project, its commands and what the SDK promises. Beside it are:

- [The SDK's headers and memory maps](../sdk/1/README.md): every header, define, macro, memory map and environment, and
  the boot media each needs.
- [Project templates](../sdk/1/templates/README.md): what `retrocore new` and `retrocore init` write.
- [Projects in VS Code](VSCode.md#projects).
- [The adventure sample](../sample/adventure/README.md), a Scott Adams interpreter for five machines and the first
  project built with the SDK, and the smaller [samples](../sample).
- [The backlog](backlog/Sdk.md), what is still to do.

On this page:

- [Setting up a repository](#setting-up-a-repository)
- [The project](#the-project)
- [Targets](#targets)
- [Headers and defines](#headers-and-defines)
- [Building](#building)
- [BASIC sources](#basic-sources)
- [Testing under emulation](#testing-under-emulation)
- [Versions of the SDK](#versions-of-the-sdk)
- [Adding a machine](#adding-a-machine)

## Setting up a repository

1. **Create it.** Run *Retrocore: New Project* in VS Code, or:

   ```text
   dotnet new tool-manifest
   dotnet tool install KlutzyNinja.Retrocore
   dotnet retrocore new 6502 adventure --machines apple1,apple2,apple3,pet,bbc
   ```

   Each machine becomes a target with its usual environment. `retrocore init` adds a project to a repository that is
   already there. [Project templates](../sdk/1/templates/README.md) has the templates, their machines and the files they
   write: the project, a hello world that builds for every target, a transcript of what each screen shows, the pinned
   tool, a CI workflow and a README.

2. **Build.** `dotnet retrocore build --all` builds every target into `artifacts/<target>/`, and `--target apple2-dos`
   builds one.

3. **Debug.** Open the folder in VS Code and pick the target in the status bar. F5 builds it, starts its machine and
   stops at the entry point, with no launch.json.

4. **CI.** The workflow restores the tool, builds every target, plays the transcripts and keeps the disk and tape
   images.

`retrocore` is a .NET tool, the package `KlutzyNinja.Retrocore`, that carries the SDK. A repository pins its version in
`.config/dotnet-tools.json`, so everyone, CI included, builds with the same headers. The extension runs that pinned tool
once it is restored, and until then its own host, with a warning and a Restore button when their versions differ.

The tool is on [NuGet.org](https://www.nuget.org/packages/KlutzyNinja.Retrocore), so a restore needs no other source.
Builds between releases aren't: [`tools/Publish-LocalFeed.ps1`](../tools/Publish-LocalFeed.ps1) packs one into a feed on
your own machine, and each push to main leaves a preview of the tool and the extension among the artifacts of
[`preview.yml`](../.github/workflows/preview.yml). A project's workflow on GitHub reaches neither, so pin a released
version in what you push.

## The project

A repository has one `retrocore.json` at its root. It is either a single project, or it lists the folders of its
projects, each with its own `retrocore.json`. The language server, the debugger and `retrocore build` all read it, and
its JSON schema gives completion and validation in VS Code.

```jsonc
// retrocore.json at the root of a repository with several projects
{ "projects": ["interpreter", "tools/editor"] }
```

```jsonc
// a project
{
  "sdk": "1",
  "name": "adventure",
  "cpu": "6502",
  "sources": ["src/core/*.s"],
  "steps": [
    { "tool": "tools/packer.cs", "args": ["pack", "${in}", "${out}"], "in": "games/pirate.dat", "out": "${obj}/pirate.bin" }
  ],
  "targets": {
    "apple1-wozmon": { "machine": "apple1", "environment": "wozmon", "options": { "ramKilobytes": 32 },
                       "defines": { "GAME_LINKED": 1 } },
    "apple2-dos":    { "machine": "apple2-iiplus", "environment": "dos33" },
    "apple3-sos":    { "machine": "apple3", "environment": "sos" },
    "pet-basic":     { "machine": "pet4032", "environment": "basic", "defines": { "GAME_LINKED": 1 } },
    "bbc-dfs":       { "machine": "bbcb", "environment": "dfs" }
  }
}
```

| Field | Meaning |
| --- | --- |
| `projects` | In a root file only: the folders of the repository's projects. |
| `sdk` | The SDK's major version the project is written against ([versions](#versions-of-the-sdk)). |
| `cpu` | The baseline the code must keep to. A target can raise it (`65c02` on an enhanced IIe, or `6309` on a Color Computer, which then runs with a 6309), never lower it. |
| `sources` | Files or globs. An entry can be an object with `path`, `dialect` and `kind` ([BASIC sources](#basic-sources)). |
| `steps` | Host-side build steps that run before assembly ([building](#building)). |
| `defines` | Project-wide symbols, added to the SDK's own. |
| `targets` | Named targets: `machine` (as Start Machine lists it), `environment`, and optionally `cpu`, `options` (the machine's launch options), `cards`, `defines`, `sources` added for this target only, `linkerConfiguration`, `memoryMap` overrides, `files` (data files put beside the program on its disk), `bootImage`, `image`, and `machineFile`, a [machine file](MachineFiles.md) the target's launches run on. |
| `entry` | The entry point's label; defaults to the first byte the project's own sources emit, after the platform folders' code. Or a `basic` source, which the environment runs instead ([BASIC sources](#basic-sources)). |

A target's `machine` is a machine as Start Machine and machine files name it
([`machines.ts`](../extension/src/machines.ts)), such as `apple1`, `apple2-iiplus` or `bbcb`.

**Sources for each target.** Besides `sources`, every target gets its family's folder `src/platform/<family>/`, then its
model's folder `src/platform/<model>/`, then its environment's folder `src/platform/<environment>/`. A later folder's
file replaces an earlier one's of the same name, so `platform/apple2-iie/console.s` replaces `platform/apple2/console.s`
on IIe targets, and `platform/dos33/` can add the code that loads a game's data from the disk. The platform folders
assemble first, then `sources`, then a target's own `sources`: the shared code builds on the platform, whose constants
(a screen's width for a `.res`) and zero-page locations must be known before it. Most projects need no per-target lists.

Each target's output goes to `artifacts/<target>/`, or to its folder in the one that `output` names. What steps make
goes to `obj/` (`${obj}`), and what the build keeps for a target to `obj/<target>/`.

## Targets

A target is a **machine × environment**. The machine decides the hardware and its ROMs. The environment decides how the
program is loaded and started, the file and image it is built as, which memory it may use and which system calls it may
make. [Environments](../sdk/1/README.md#environments) says all of that for each:

| Environment | Machines |
| --- | --- |
| `bare` | every machine a project can target |
| `wozmon` | the Apple-1 |
| `dos33` | the Apple II, II Plus, IIe, IIc and IIc Plus |
| `prodos` | the Apple II Plus with 64K, the IIe, IIc and IIc Plus |
| `sos` | the Apple III and III Plus |
| `basic` | the PETs, the Commodore 64 and the VIC-20 |
| `dfs` | the BBC Micro models A and B |
| `level2` | the TRS-80 Model I and III |
| `trsdos` | the TRS-80 Model III, 4 and 4P |
| `cpm` | the Apple II Plus and IIe with a SoftCard, the Model 4, the Altair, the IMSAI and the Kaypro II |
| `colorbasic`, `diskbasic` | the Color Computer 1, 2 and 3 |
| `msdos` | the IBM PC, PC XT, PC AT, 286 clone and PCjr, and the Tandy 1000 and 1000 SX |
| `solos` | the Sol-20 and Sol-10 |

The project file also takes `trsdos` for the Model I, and `cpm` for the Model 4P and the Apple II without its Plus, but
those don't build yet.

**CPUs follow supersets.** A `6502` project can target 65C02 machines, and an `8080` project the Altair and the Z80
machines. A project cannot target a machine whose CPU lacks its instructions, and a `.cpu` in a source that names a CPU
the target lacks is an error.

**Boot media.** DOS 3.3, SOS, DFS and the ROM environments boot from the SDK's own sources, or DOS 3.3 and SOS from the
user's own disk, when `bootImage` names its folder or Retrocore has no source of them. ProDOS, CP/M, the TRS-80
DOSes and PC DOS or MS-DOS are the user's own disks, which the build and a launch find by their hashes, in the target's
`bootImage` and `RETROCORE_CACHE` among other places ([boot media](../sdk/1/README.md#environments)).

**ROMs.** A target whose `kind` is `rom` has no machine or environment: it builds a ROM for [the ROM
library](Roms.md#building-a-rom), from the SDK's sources with the project's changes. `retrocore build` leaves it out, as a
machine that has the ROM builds it when it starts.

## Headers and defines

A target's angle-bracket includes search its own folders first, so the same three lines resolve to that target's files:

```asm
.include <cpu.inc>          ; the CPU family's names
.include <machine.inc>      ; the machine's hardware and ROM entry points
.include <environment.inc>  ; the environment's calls and conventions
```

The `RC_` defines (`RC_MACHINE_APPLE2`, `RC_ENV_DOS33`, `RC_SCREEN_COLUMNS` and others) let `.if` choose code by target,
and `<rc.inc>` has a few macros for a console that work on many of them. The build, a launch and the language server all
give a target the same ones.

- The headers are written once, in native, and any dialect can include them. Where a dialect cannot call native macros,
  the constants and labels still work.
- ROM entry points come from the SDK's ROM sources and inherit their documentation and their historical names, so hover
  shows the ROM's own words.
- The headers follow the [style guide](AssemblyStyle.md) and its strict lint. The `RC_` defines are
  [build switches](ConvertingSources.md#builds-and-their-switches), so a header asserts the values it accepts, and a
  build for a target it does not support fails at once.

A target's memory map says which RAM is free. The build places the program there, or checks the project's own linker
configuration against it, and names the section, the area and the target when they overlap ([memory
maps](../sdk/1/README.md#memory-maps)).

## Building

`retrocore build [--target <name>|--all] [--project <path>] [--warnings-as-errors] [--allow-missing-media]` runs the
project's steps, assembles each target and writes its file and image. F5 builds through the same code, so both produce
the same bytes. It prints each target's warnings: [the assembler's and the static
analyses'](StaticAnalysis.md#the-assemblers-warnings), uses of deprecated names, and those of BASIC sources.

- **A target the file gets wrong fails alone.** The project's other targets still load, build and debug.
- **A machine the SDK has no map or header for** builds with a `note:` line that says so.
- **A target whose boot media is not found** fails and names it. `--allow-missing-media` builds the program without the
  image, as CI does.

**Steps** run a host-side tool before assembly: a C# file-based app (`.cs`) or a small project (`.csproj`), which needs
only the .NET SDK. Paths start from the project's folder, and `${obj}` is its `obj/`. An argument that is exactly
`${in}` or `${out}` stands for every input or output; without `args` the tool gets the inputs, then the outputs. A step
is skipped when the hashes of its tool, inputs and outputs are what they were, and one that fails stops the build with
what it printed. Its output goes in through `.incbin` or a target's `files`.

```text
artifacts/apple2-dos/
  adventure.bin     the program
  adventure.dbg     its source map
  adventure.map     where each section and symbol landed
  adventure.dsk     a DOS 3.3 disk with HELLO, ADVENTURE and PIRATE.DAT
```

## BASIC sources

A source with `"kind": "basic"` is a program in the machine's own BASIC, which goes on the target's disk or tape beside
the routines that the same project assembles. As the project's `entry` it runs first, and loads and calls them:

```jsonc
"sources": [
  { "path": "src/*.s" },
  { "path": "menu.applesoft.bas", "kind": "basic" }
],
"entry": "menu.applesoft.bas"
```

`dos33`, `level2`, `colorbasic`, `diskbasic` and `dfs` take them, `prodos` where its image boots BASIC.SYSTEM, and
`basic` where it boots the disk; [Environments](../sdk/1/README.md#environments) says how each names, loads and starts
them. The samples are [`basic-menu`](../sample/basic-menu) and its `-commodore`, `-trs80`, `-coco` and `-bbc` siblings.

Nothing keeps BASIC's variables and strings off the assembled routines except under `level2`, whose launch answers
`MEMORY SIZE?` with the address below them. The build checks where the program loads, not how far BASIC's memory grows,
so place the routines clear of it.

## Testing under emulation

`retrocore test [--target <name>] [--project <path>] [--allow-missing-media]` builds each target a transcript plays on,
as `retrocore build` does, and plays the project's transcripts on it with no window. A transcript is a text file in the
project's `tests/` folder, `<name>.transcript`:

```text
# The greeting, then BASIC still answers.
targets: apple2-dos pet-basic
HELLO, WORLD!
> PRINT 2+3
5
```

Each line is a step, its trailing spaces dropped. A line that starts `> `, or is `>` alone, is typed, with Return; any
other line is text a row of the screen must show before the next step. Blank lines and `#` lines are left out, and a
leading `\` is dropped, so `\>` expects that character, and a first step that looks like a header does not read as one.
Before the first step, `targets:` names the targets it plays on (every target without it), `timeout:` gives the seconds
of the machine's time each step has, 1 to 3600 and 60 by default, `input: keys` types every line as keys, and `case:
any` matches expected lines' letters in either case, for a transcript shared by machines that show only capitals and
machines that show lowercase. `--target` plays one target's.

Each play is a launch of its own through the debug adapter, in the host's process: the machine boots the target's image
as F5 does, stops at the program's entry, and runs unthrottled from there, through `retro/runUntil`
([DebugAdapter.md](DebugAdapter.md)). An expected line runs until the screen's text shows it; text already on the
screen counts, so a transcript expects what the new output brings. Where the debugger has an input profile for the
machine (the Apple-1's Woz Monitor and BASIC, the Apple II and III, the PET and the BBC Micro), a typed line goes in as
the machine asks for it, and the step ends when it asks again. A program that reads the keyboard itself is not
recognized, and is not detected, so its transcript says `input: keys`. Elsewhere (the TRS-80s, the CoCo, the Kaypro and
the rest), or with `input: keys`, a typed line is typed as keys, which go in as the machine runs for the expected line
after it. That line must be there, and must be new output (the line's echo will do): a typed line with no expected line
after it, or one already on the screen, fails the play, as it could not say when the keys were read. The screen's text
is the machine's text page where the debugger reads one, and otherwise the rows the display panel shows. A step that
runs out of time fails the play at its line, showing the screen. Missing boot media fails the target's plays, as for
`retrocore build`, and `--allow-missing-media` skips them. The command prints each play that passed, each failure on
standard error, and `N passed, N failed, N skipped.`, counting plays (a transcript that cannot be read counts as one
failure), and exits 1 when anything failed.

Each of `retrocore new`'s templates has `tests/hello.transcript`, which its workflow plays, and the adventure has its
games' openings in `tests/`, which Retrocore's CI plays. A play does not fail on the memory guard's warnings.

## Versions of the SDK

- **A project pins a major version** with `"sdk": "1"`. Its files live under `sdk/1/` in the tool and beside the
  debug host. The tool's own version is pinned in `.config/dotnet-tools.json`.
- **Within a major version the SDK only adds**: new names, new targets, more free memory in a map only when it is
  shown to be safe.
- **A removal or rename waits for the next major.** That major keeps the old name with the mechanisms the SDK's
  sources already use: `;; Also:` makes the old name assemble as an alias, and a `Deprecated:` section makes each use
  a warning. Moving up is therefore a warning rather than a broken build. The editor and `retrocore build` both
  warn. A renamed `RC_` define is the exception: `Also:` does not reach `.ifdef`, so it
  gets the build switches' `.assert`.
- A bug fix that changes a header's value, such as a wrong soft-switch address, goes into the current major and is
  listed in the SDK's change log, [`sdk/1/CHANGELOG.md`](../sdk/1/CHANGELOG.md).
- **A test holds the major to it.** `SdkCompatibilityTests.SdkOneOnlyAdds` compares, on each machine every environment
  runs on (but those that don't build yet) and bare on each machine a `machine.inc` is for, every value a target's build
  names (but the linker's `__BSS_` names): the tool's `RC_` defines and the equates and labels its headers define, those
  they include from the ROM sources too, with the historical names their `;; Also:` sections give. It compares each
  map's load and high addresses, free memory and zero page too, with `tests/Retrocore.Tests/Baselines/Sdk1.txt`. A
  removed or changed name, a changed address or less free memory or zero page fails it; an addition fails it until the
  baseline records it (`RETROCORE_UPDATE_SDK_BASELINE=1` rewrites it and fails the run, for review in the diff). So a
  renamed ROM label that a header reaches is caught too, and keeps its old name with `;; Also:`. Each macro a target's
  headers define (`MliCall`, `SosCall`, `Svc`) is recorded with its parameters, which it keeps; its body may change.

## Adding a machine

The host's copy of the catalog, [`CatalogMachine`](../src/Retrocore.Hosting/Project/CatalogMachine.cs), is also where
the SDK's facts about a machine live: its CPU, its default RAM and its text screen (`RC_RAM_KB`, `RC_SCREEN_*`), the
environments a target may pair it with besides `bare`, and whether it has a `machine.inc`. Adding a machine to the SDK
is one entry there, then its files: `ProjectCatalogTests` holds the extension's catalog (`machines.ts`, the launch
options), the schema's machine list and the SDK's headers to the entries, and `SdkCompatibilityTests` records what the
new machine's targets define. Two copies stay apart: the catalog that the Desktop and `retrocore library` start machines
from (`MachineCatalog`, with the Desktop's rows in `MachineDirectory`), and the template families, which name machines
and their `LOWERCASE` define.
