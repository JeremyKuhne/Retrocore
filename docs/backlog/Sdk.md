# Backlog: the Retrocore SDK for writing retro software

A project written for one CPU family that builds for, and debugs on, every machine of that family that Retrocore
emulates. Retrocore gives each target its headers and defines, places the program in that target's free memory, and
F5 in VS Code debugs whichever target is active. A repository that develops with Retrocore is set up, built and run in
CI the same way every time.

The first project built this way is an assembly-language interpreter for Scott Adams adventures, with Pirate Adventure
as its game. It builds for the Apple-1, the Apple II, the Apple III, the Commodore PET and the BBC Micro.

**Status:** proposed 2026-11-16 and revised the same day after walking through its open questions. Revised again
2026-11-25 against main, once the PET and BBC Micro had landed. [Phases](#phases) 1 to 5 are built, phases 7 and 10 in
part; phases 6, 8 and 9 are not started; [the order from here](#order-from-here-2026-12-18) was proposed on 2026-12-18.
Since 2026-12-06 the PET's 4040 and 2040 drives' ROMs are SDK sources too, so a PET target's disk boots from their build
when MAME's dumps are not found and the target names no `bootImage` (`BasicEnvironment`). The
[decisions](#decisions-agreed-2026-11-16) were agreed on 2026-11-16, with [corrections](#revised-2026-11-25) on
2026-11-25.

**What it builds on:** the [Commodore PET](../Pet.md) and the [BBC Micro](../BbcMicro.md) are Retrocore machines now,
and every ROM they run is an SDK source, the PET's 4040 and 2040 disk drives included since 2026-12-06. Phases
1 to 3 can start on main as it is. The starting environments need the [media writers](#media-writers) first.

- [What there is](#what-there-is)
- [Setting up a repository](#setting-up-a-repository)
- [The project](#the-project)
- [Targets](#targets)
- [Headers and defines](#headers-and-defines)
- [Memory maps](#memory-maps)
- [Building](#building)
- [Testing under emulation](#testing-under-emulation)
- [Debugging in VS Code](#debugging-in-vs-code)
- [The first sample: a Scott Adams interpreter](#the-first-sample-a-scott-adams-interpreter)
- [Dialects](#dialects)
- [Languages](#languages)
- [Versions of the SDK](#versions-of-the-sdk)
- [Tests](#tests)
- [Phases](#phases)
- [Decisions](#decisions-agreed-2026-11-16)
- [Open questions](#open-questions)

## What there is

| Piece | What it does today |
| --- | --- |
| [`.include <file>`](../NativeAssembly.md#includes) | Looks only in the host's SDK paths; `.include "file"` looks beside the source, then in the include paths. |
| [Predefined symbols](../NativeAssembly.md#symbols) | A host sets constants before the source runs; the SDK's ROM sources already pick variants with `.ifndef ENHANCED`. |
| [`AssemblyProject`](../../src/Retrocore.Assembler/Assembler/AssemblyProject.cs) and ld65-style linker configurations | Several sources, sections placed by memory region, BSS. |
| A launch's `source`, `dialect`, `linkerConfiguration`, `loadAddress` | Assembles one source in the debug host for one `machine` and debugs it from its source map. |
| [`AssembleCommand`](../../src/Retrocore.Debug/AssembleCommand.cs) | `Retrocore.Debug --assemble` writes a binary and a cc65 `.dbg` outside a debug session, with `--dialect`, `--cpu`, `--origin`, `--config` and `--define NAME=value`. It knows no machine or target. |
| `.cpu` and ca65's `.setcpu` | A 65C02-only opcode under `.cpu Mos6502` is an error. A source launch rejects CPUs its machine lacks, while allowing macro-only sets and installed coprocessors. |
| The linker | ld65's `MEMORY`, `SEGMENTS`, `SYMBOLS` and `FEATURES`, with `define` and `fill`. A segment that overflows its region and sections that overlap are errors. Nothing knows a machine's reserved areas. |
| `.incbin` | Inserts a file's bytes, from a resolver that reads binary files. |
| The SDK's ROM sources | Every ROM of every machine except the PET's disk drives: the Apple-1's, the Apple II's and IIe's, the Apple III's boot ROM and SOS 1.3, the PET's BASIC, editor and Kernal, the BBC Micro's MOS, BASIC II and DNFS, the TRS-80s', the Color Computer's, the Atari's, all with labels and `;;` contracts in the [maintained style](../AssemblyStyle.md). |
| Entries and equates files | Already most of a header: [`MonitorEntries.asm`](../../src/Retrocore.Machines.Apple2/Roms/System/MonitorEntries.asm), [`IIeEquates.asm`](../../src/Retrocore.Machines.Apple2/Roms/System/IIeEquates.asm), [`FirmwareEquates.asm`](../../src/Retrocore.Machines.Apple2/Roms/System/FirmwareEquates.asm), [`Apple3Equates.asm`](../../src/Retrocore.Machines.Apple3/Roms/Apple3Equates.asm), [`BfmEquates.asm`](../../src/Retrocore.Machines.Apple3/Roms/Sos/Kernel/BfmEquates.asm), [`PetEquates.asm`](../../src/Retrocore.Machines.Commodore/Roms/PetEquates.asm), [`MosEntries.asm`](../../src/Retrocore.Machines.Acorn/Roms/MosEntries.asm) and [`MosEquates.asm`](../../src/Retrocore.Machines.Acorn/Roms/MosEquates.asm). An entries file's names inherit the ROM's documentation and repeat its `Also:` names ([ConvertingSources.md](../ConvertingSources.md)). They ship in the host's `Sdk/` folder. |
| Historical and deprecated names | `;; Also:` lets an old name assemble as an alias of the new one, and a `Deprecated:` section makes the editor and `retrocore build` warn at each use. |
| [`SdkModules`](../../src/Retrocore.Hosting/SdkModules.cs) and the other SDK module classes | Assemble those sources in either host, the debug host or Retrocore Desktop (`Retrocore.Hosting`), and map them onto whatever ROM is running. |
| [`SdkIndex`](../../src/Retrocore.Debug/Language/SdkIndex.cs) | The language server's analysis of every SDK source, behind hover, completion and go to definition. It is global: one `Sdk/` root, with no per-target view. |
| A launch's `dos: "3.3"` | On the Apple II, builds DOS 3.3 from its SDK source and puts the program on a fresh disk as a B file with a `HELLO` that BRUNs it ([`Apple2DebugTarget.cs`](../../src/Retrocore.Hosting/Apple2DebugTarget.cs)). |
| Media writers | [`DosDisk.Create`](../../src/Retrocore.Media/Apple/DosDisk.cs) with any list of files; [`SosVolumeBuilder`](../../src/Retrocore.Media/Apple/SosVolumeBuilder.cs) for SOS volumes and their files; [`Apple1Tape`](../../src/Retrocore.Machines.Apple1/Apple1Tape.cs) to ACI WAV; [`WozMonitorHex`](../../src/Retrocore.Machines.Apple1/WozMonitorHex.cs) for the Woz Monitor's typed-in hex; [`CommodoreTapeBuilder`](../../src/Retrocore.Media/Commodore/CommodoreTapeBuilder.cs) and `TapFormat` for PET tapes; [`AcornDfsDisk`](../../src/Retrocore.Media/Acorn/AcornDfsDisk.cs) for DFS `.ssd` disks, their files, title, boot option and `!BOOT`; [`AcornTapeBuilder.BuildUef`](../../src/Retrocore.Media/Acorn/AcornTapeBuilder.cs) for UEF tapes of files. |

What is missing:

- a project that names its targets, and a build of it that runs outside the editor;
- a published `retrocore` .NET tool: the debug host packs as one, and preview builds of it and the extension are
  workflow artifacts ([below](#setting-up-a-repository)), but no feed or release publishes them;
- per-target SDK roots: every host searches the one `Sdk/` folder;
- headers that describe each target to the program, and `RC_` defines;
- user-set symbols outside `--assemble`: the debug launch and the language server pass none;
- a check that a source's `.cpu` stays within its target's CPU, and a language server that knows the target's CPU
  (it starts every file at the 6502);
- memory maps of each machine's reserved areas;
- a way to choose the target in VS Code: there is no status-bar item, F5 with no launch.json opens VS Code's own
  debugger picker, and the language server has no channel for a target's settings;
- the [media writers](#media-writers) four of the five starting targets need;
- a documented way to start a repository.

Each launch configuration is written by hand today, one machine at a time, or saved from Start Machine.

## Setting up a repository

The workflow a developer follows, and the one this plan's sample is built with:

1. **Create it.** Run *Retrocore: New Project* in VS Code, or:

   ```text
   dotnet new tool-manifest
   dotnet tool install retrocore
   dotnet retrocore new 6502 adventure --machines apple1,apple2,apple3,pet,bbc
   ```

   Both use the same templates. You pick a CPU family and tick its machines, and each machine becomes a target with
   its usual environment ([targets](#targets)). `retrocore init` adds a project to an existing repository instead.

2. **What it writes:**

   ```text
   adventure/
     retrocore.json                 the project, its targets and steps
     src/main.s                     a hello world that builds for every target
     src/platform/<family>/         each family's console layer, started for you
     src/platform/<environment>/    how a program ends in each environment, and bare's
     tests/hello.transcript         what every target's screen shows, for retrocore test
     .config/dotnet-tools.json      retrocore, pinned
     .vscode/extensions.json        recommends the Retrocore extension
     .gitignore                     artifacts/ and obj/
     .github/workflows/build.yml    restores the tool, builds every target and plays the transcript
     README.md                      how to build, debug and add a target
   ```

3. **Build.** `dotnet retrocore build --all` builds every target into `artifacts/<target>/`, and
   `--target apple2-dos` builds just one.

4. **Debug.** Open the folder in VS Code and pick the target in the status bar (`adventure · apple2-dos ▾`). F5
   builds it, starts its machine and stops at the entry point. No launch.json is needed.

5. **CI.** The generated workflow sets up .NET, runs `dotnet tool restore` and `dotnet retrocore build --all`, and keeps
   each target's disk or tape image as a build artifact. It then runs `dotnet retrocore test`, which plays the project's
   transcripts on its targets under emulation ([Testing under emulation](#testing-under-emulation)).

**Delivery.** `retrocore` is a .NET tool carrying the SDK majors it supports. A repository pins its version in
`.config/dotnet-tools.json`, so everyone, CI included, builds with the same tool and headers. The VS Code extension
uses the repository's pinned tool when there is one and its own bundled copy otherwise, and it says so when the two
differ. Retrocore is not published to a feed yet; its preview builds are workflow artifacts (below), and a project's
workflow restores the tool only once it is given a source for them.

**As built so far (phase 5).** `retrocore new <template> <name> [--machines list] [--output folder]` and
`retrocore init <template> [--name name] [--machines list] [--output folder]`, from the templates in
[`sdk/1/templates/`](../../sdk/1/templates/README.md), which is their contract. Phase 5 built the `6502` template: the
Apple-1 (`wozmon`), the Apple II (`dos33`), the Apple III (`sos`), the PET (`basic`) and the BBC Micro (`dfs`), any of
their machines by catalog id, with a family's console in `src/platform/<family>/` (SOS's in `src/platform/sos/`,
as SOS owns the screen), each environment's `Exit` in `src/platform/<environment>/`, and a `LOWERCASE` build switch
that the machines showing lowercase set. `init` adds to the repository's tool manifest, extension recommendations and
root `projects`, and the `.gitignore` beside the project, rather than replacing them, and gives a project below the
root a workflow of its own. `retrocore --version` prints the version `new` pins.

A fresh clone builds every target with `dotnet tool restore` and `dotnet retrocore build --all`, with the tool from a
local pack until a feed exists: [`tools/Test-FreshClone.mjs`](../../tools/Test-FreshClone.mjs) commits and clones a
project `retrocore new` makes and the adventure sample's files alone, and builds each. It ran on Linux, Windows and
macOS in CI when phase 5 was built, and now runs there when started by hand
([`fresh-clone.yml`](../../.github/workflows/fresh-clone.yml)), not on every change. The sample is ready to move to
its own repository: it pins the tool, recommends the extension, ignores its output and has its own workflow, which
builds every target and plays the transcripts once the tool is on a source it
can restore from. Its README lists what else changes on the move.

In phase 7 a template's family gained environments beyond its first: `--machines apple2:prodos` (or
`apple2-iie:prodos`) gives a target under ProDOS, whose `Exit` is its QUIT call, and a machine named alone gets the
family's first environment that builds for it. A project with a target built on the user's own boot media
(`prodos`, `trsdos`, `cpm`, `msdos`), or for a machine that needs dumps of its ROMs, gets a workflow and README that build
with `--allow-missing-media`, as CI has neither.
The `z80` template builds the TRS-80 under Level II (`level2`, the Model I), TRSDOS (`trsdos`, the Model III) and
CP/M (`cpm`, the Model 4), the Kaypro II and the Apple II's SoftCard under CP/M, and the `6809` template the Color
Computer under Color BASIC and Disk BASIC (`colorbasic`, `diskbasic`). Their sources are the Z80 and 6809 samples',
which `ProjectScaffoldTests` keeps them equal to. The `8088` template builds the IBM PC, the PC AT, the PCjr and the Tandy 1000 and 1000 SX
in `bare` and `msdos`. A template gives the README's layout notes and its example target.

In VS Code, *Retrocore: New Project* asks for the machines, a name and a folder and runs the host's `retrocore new`;
a family's other environments follow its first, unticked.
The extension runs a repository's pinned tool once it is restored; until then it runs its own host, with a warning
and a Restore button when its version differs ([open questions](#open-questions)).

Preview builds: [`.github/workflows/preview.yml`](../../.github/workflows/preview.yml), on each push to main or by
hand, packs the tool as `0.1.0-preview.<run>` (checking that it installs from its package alone, says its version and
makes a project that pins it) and the extension's VSIX with a host of that same version, and keeps both as the run's
artifacts. They are published nowhere. The tool goes on a NuGet feed only when the rest of the project is published
with it, the extension included, not ahead of it.

## The project

A repository has one `retrocore.json` at its root. It is either a single project, or it lists the folders of its
projects, each with its own `retrocore.json`. VS Code finds the root by this file, and the active target is chosen per
project. The language server, the debug host and `retrocore build` all read it, and its JSON schema gives completion
and validation in VS Code.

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
| `sources` | Files or globs. An entry can be an object with `path`, `dialect` and `kind` ([languages](#languages)). |
| `steps` | Host-side build steps that run before assembly ([building](#building)). |
| `defines` | Project-wide symbols, added to the SDK's own. |
| `targets` | Named targets: `machine` (as Start Machine lists it), `environment`, and optionally `cpu`, `options` (the machine's launch options), `cards`, `defines`, `sources` added for this target only, `linkerConfiguration`, `memoryMap` overrides, `files` (data files put beside the program on its disk), `bootImage`, `image`, and `machineFile`, a [machine file](../MachineFiles.md) the target's launches run on. |
| `entry` | The entry point's label; defaults to the first byte the project's own sources emit, after the platform folders' code. Or a `basic` source, which the environment runs instead ([languages](#languages)). |

A target's `machine` is a machine as the extension's catalog names it ([`machines.ts`](../../extension/src/machines.ts)),
the same names Start Machine and machine files use: `apple1`, `apple2-iiplus`, `apple3`, `pet2001-basic2`, `pet4032`,
`bbcb` and the rest. The build maps it to the launch's `machine` and `model`, as `startFlow.ts` does today.

**One descriptor per machine.** The host's copy of the catalog,
[`CatalogMachine`](../../src/Retrocore.Hosting/Project/CatalogMachine.cs), is also where the SDK's facts about a machine
live (since 2026-12-18): its CPU, its default RAM and its text screen (`RC_RAM_KB`, `RC_SCREEN_*`), the environments a
target may pair it with besides `bare`, and whether it has a `machine.inc`. Adding a machine to the SDK is one entry
there, then its files: `ProjectCatalogTests` holds the extension's catalog (`machines.ts`, the launch options), the
schema's machine list and the SDK's headers to the entries, and `SdkCompatibilityTests` records what the new machine's
targets define. Two copies stay apart: the catalog that the Desktop and `retrocore library` start
machines from (`MachineCatalog`, with the Desktop's rows in `MachineDirectory`), and the template families, which name machines and their `LOWERCASE` define.

**Sources for each target.** Besides `sources`, every target gets its family's folder `src/platform/<family>/`,
then its model's folder `src/platform/<model>/`, then its environment's folder `src/platform/<environment>/`. A later
folder's file replaces an earlier one's of the same name, so `platform/apple2-iie/console.s` replaces
`platform/apple2/console.s` on IIe targets, and `platform/dos33/` can add the code that loads a game's data from the
disk. The platform folders assemble
first, then `sources`, then a target's own `sources`: the shared code builds on the platform, whose constants (a
screen's width for a `.res`) and zero-page locations must be known before it. Most projects need no per-target
lists.

Build output goes to `artifacts/<target>/` and intermediate files to `obj/<target>/` (`${obj}`), unless `output` says
otherwise.

## Targets

A target is a **machine × environment**. The machine decides the hardware and its ROMs. The environment decides how
the program is loaded and started, the file it is built as, which memory it may use, and which system calls it may
make.

| Environment | Machines | System calls | Built as |
| --- | --- | --- | --- |
| `bare` | all | the ROM's routines only | a raw binary, loaded straight into RAM |
| `wozmon` | the Apple-1 | the Woz Monitor | Woz Monitor hex text to type in, and an ACI tape (WAV) |
| `dos33` | the Apple II, II Plus and IIe | DOS 3.3's file manager and RWTS, and the Monitor | a B file on a DOS 3.3 disk whose `HELLO` BRUNs it |
| `prodos` | the Apple II Plus with 64K, and the IIe | the ProDOS MLI | a SYS file at `$2000`, or a BIN file with its aux type |
| `sos` | the Apple III | SOS calls (`BRK`, a call number, its parameters) | a `SOS.INTERP` on a boot disk with the SDK's SOS 1.3 kernel and drivers |
| `basic` | the PET, the Commodore 64 and the VIC-20 | the Kernal and BASIC | a PRG with a BASIC `SYS` line, on a TAP tape and a 4040 disk (the 64's and VIC-20's 1541) |
| `dfs` | the BBC Micro | the MOS (`OSWRCH`, `OSRDCH`, `OSFILE`, …) | a `*RUN` file on a DFS disk (`.ssd`) whose `!BOOT` runs it, and a UEF tape of the same files |
| `cpm` | the Apple II and IIe with a SoftCard, the Model 4, the Altair, the IMSAI, the Kaypro II | the BDOS at `$0005` | a `.COM` file at `$0100` |
| `level2` | the Model I and III | Level II's routines | a SYSTEM tape (CAS) |
| `trsdos` | the Model I, III, 4 and 4P | TRSDOS, LDOS and LS-DOS SVCs | a `/CMD` load module |
| `msdos` | the IBM PC, the PC AT, the PCjr, the Tandy 1000 and 1000 SX | DOS's functions, through interrupt `$21` | a `.COM` file, on a disk with the user's own DOS |
| `colorbasic`, `diskbasic` | the Color Computer 1, 2 and 3 | Color BASIC's and Disk BASIC's routines | a DECB `.BIN` for `LOADM`, on a CAS tape or a JVC disk |

The first five starting targets use `wozmon`, `dos33`, `sos`, `basic` and `dfs`. The rest follow.

**CPU compatibility** follows supersets. A `6502` project can target 65C02 machines, and an `8080` project can target
the Altair and Z80 machines (the Model 4, the Kaypro II, or a SoftCard under CP/M). A `z80` or `65c02` project cannot
target a machine whose CPU lacks its instructions. Each build starts at the target's CPU, as a launch does today. The
assembler already rejects a 65C02 opcode under `.cpu Mos6502`. What is new is that a `.cpu` in the source naming a CPU
the target lacks is an error naming the target, where today it silently replaces the launch's CPU.

**Boot media.** An environment whose system is an SDK source boots with nothing external: DOS 3.3, SOS, DFS, and the ROM
environments. The SDK lists the known images of every other environment (title, source, SHA-1) in
`sdk/1/boot-media.json`: ProDOS 2.4.3's disk, CP/M's, LDOS's, TRSDOS's, LS-DOS's, PC DOS's and MS-DOS's disks, and the dumps a device may
use, MAME's 4040 ROMs, which a PET target's disk uses when they are found and otherwise boots from the SDK's build of
the drive's ROMs; only a launch looks for those, and fails without them only when the target names a `bootImage`. The
build and F5 look for the disks by hash in the target's `bootImage`, the folder the set's variable names (such as
`RETROCORE_KAYPRO`) and `RETROCORE_CACHE` (the user's [libraries](../Devices.md#libraries) are not searched yet). When
a disk is not found, the build fails (`--allow-missing-media` builds the program without the image) and the error names
the image, its hash, where it looked and where it comes from, such as `Fetch-M1Dependencies.ps1` for ProDOS 2.4.3.

## Headers and defines

Each build adds its target's folder of headers to the SDK paths, before the shared `Sdk/` root the hosts search today,
so the same includes resolve to that target's files:

```asm
.include <cpu.inc>          ; the CPU family's macros
.include <machine.inc>      ; the machine's hardware and ROM entry points
.include <environment.inc>  ; the environment's calls and conventions
```

Each header includes its family's common header first (the IIe's includes the Apple II's), so a name means the same
thing on every machine that has it.

**What comes from where.**

- **ROM entry points come from the entries files the SDK already has.** At first a machine's header includes them:
  `MonitorEntries.asm` and `IIeEquates.asm` on the Apple II, `MosEntries.asm` and `MosEquates.asm` on the BBC Micro,
  `PetEquates.asm` on the PET, `Apple3Equates.asm` on the Apple III. Their names inherit the ROMs'
  documentation, so hover in a project shows the Monitor's own documentation of `COUT`, and their `Also:` names
  keep the period names working.
- **Generated headers come later**, where a machine has no entries file or its file covers too little. They reuse
  the source generator's walk of a ROM's exports and their documentation
  ([`RomAssemblyGenerator`](../../src/Retrocore.Generators/RomAssemblyGenerator.cs), `ExportDocumentation`) to emit
  native `.inc` text instead of C#. Either way the names cannot drift from the ROMs, because they come from the same
  sources.
- **A header includes only what a program may use.** An entries file can name workspace a ROM keeps to itself. The
  header leaves that out, or marks it, rather than including the ROM's whole equates.
- **Hardware equates are written by hand** where no equates file has them, such as the PET's VIA. Tests check them
  against the emulator's device maps.
- **Environment headers are written by hand**: the SOS call macro and its parameter lists (from `BfmEquates.asm` and
  the SOS sources), the MLI call macro, the BDOS function numbers, the DOS 3.3 vectors at `$03D0`.
- **The headers follow the [style guide](../AssemblyStyle.md)** and its strict lint, as every SDK source does, and
  `SdkDocumentationTests` covers them as it covers the rest.

**Defines.** Every build predefines these, so `.if` and `.ifdef` can choose code by target:

| Symbol | Example | Value |
| --- | --- | --- |
| `RC_SDK` | `RC_SDK = 1` | the SDK's major version |
| `RC_CPU_<cpu>` | `RC_CPU_65C02` | 1 for the target's CPU and every CPU it is a superset of |
| `RC_MACHINE_<family>` | `RC_MACHINE_APPLE2` | 1 for the machine's family |
| `RC_MODEL_<machine>` | `RC_MODEL_APPLE2_IIE_ENHANCED` | 1 for the exact machine, by its catalog id |
| `RC_ENV_<environment>` | `RC_ENV_SOS` | 1 for the environment |
| `RC_RAM_KB` | `RC_RAM_KB = 32` | the target's RAM |
| `RC_SCREEN_COLUMNS`, `RC_SCREEN_ROWS` | `RC_SCREEN_COLUMNS = 40` | the text screen the environment starts in |
| `RC_TARGET` | `.define RC_TARGET "apple2-dos"` | the target's name, as a textual definition |

Names a program defines itself may not start with `RC_`; the build reports any that do. [sdk/1/README.md](../../sdk/1/README.md)
has the headers and defines as built, and where a target's includes are found.

The `RC_` defines are build switches, so they follow
[Builds and their switches](../ConvertingSources.md#builds-and-their-switches): a header that depends on one asserts
the values it accepts, so a build for a target it does not support fails at once. `Also:` does not reach `.ifdef` and
`.ifndef`, so a renamed define keeps an `.assert .not .defined(...)` that names its new name.

Every host gets the same symbols. The build passes them as `PredefinedSymbols`, which today only `--assemble`'s
`--define` and the SDK's own ROM builds set. The `project` launch builds through the same code, and the language
server gets the active target's symbols with its SDK paths and CPU. The `rc_` namespace is
also used by the portable macros, `<rc.inc>` ([phase 8](#phases)).

## Memory maps

Each machine × environment ships a memory map with RAM size variants: the free RAM regions, the zero-page bytes a
program may use, and the reserved areas with the reason for each. (The design; the bare maps as built follow it.)

```jsonc
// sdk/1/environments/dos33/apple2-48k.map.json
{
  "free":     [{ "start": "$0800", "end": "$95FF" }],
  "zeroPage": ["$06-$09", "$EB-$EF", "$FA-$FD"],
  "reserved": [
    { "start": "$0400", "end": "$07FF", "why": "text and lo-res page 1" },
    { "start": "$9600", "end": "$BFFF", "why": "DOS 3.3 and its buffers" }
  ]
}
```

- **With no linker configuration**, the build makes one from the map. `CODE`, `DATA` and `BSS` go in free RAM from the
  environment's load address, and `ZEROPAGE` goes in the free zero-page bytes.
- **With a linker configuration**, the build checks every section against the map. A section that overlaps a reserved
  area is an error, unless the target's `memoryMap` override frees that area. A game that uses hi-res page 1 frees it
  this way.
- The error names the section, the area and the target: *section CODE ($9000-$9800) overlaps DOS 3.3 and its
  buffers ($9600-$BFFF) on target apple2-dos*.
- **When a build doesn't fit**, the error gives each section's size and the free space left, so the Apple-1 target
  shows how far over it is.
- **At run time**, the debugger warns on the program's writes into reserved areas, as the `;; Keeps:` contracts warn
  (built 2026-12-18, the memory guard: [the SDK's README](../../sdk/1/README.md)). A map marks the areas a program
  writes, the stack, the screen and the I/O, `writable`; the launch option `memoryGuard` is `warn`, `stop` or `off`.

**The Apple-1's expansion RAM.** Retrocore's Apple-1 takes `ramKilobytes` 16 and 32 as well as 4 and 8, for the
expansion RAM period owners added and modern replicas ship with: RAM contiguous from `$0000`, with the 4K bank at
`$E000` where it was ([Apple1.md](../Apple1.md#the-machine)). The adventure's Apple-1 target asks for 32K.

The linker already reports a segment that overflows its region and sections that overlap. A memory map adds what
the linker cannot know, the machine's reserved areas, and turns those errors into messages that name the target.

**As built (phase 3).** The `bare` maps for the five machines are in `sdk/1/environments/bare/`, one file per RAM size,
and [sdk/1/README.md](../../sdk/1/README.md#memory-maps) is their contract. A map also gives `load`, the address a
program loads at, which is the launch's own at a machine's default RAM. The zero page is given only as the bytes a
program may use, and every other address is free or reserved. The made configuration's RAM region runs to `$FFFF`, so
the map's check, not the linker, reports a program that is too big, with how far over it is. The adventure gives no
linker configuration: its five machines link by their maps. The run-time warning is still for later.

## Building

`retrocore build [--target <name>|--all] [--project <path>] [--warnings-as-errors] [--allow-missing-media]` reads
`retrocore.json`, runs its steps, assembles each target, and writes its output. It is the .NET tool's command, grown
from the debug host's `--assemble`, which already takes a dialect, a CPU, an origin, a linker configuration and defines.
The debugger builds through the same code, so CI and F5 always produce the same bytes. The command also prints each
target's warnings, the assembler's, the static analyses'
([StaticAnalysis.md](StaticAnalysis.md#the-assemblers-warnings)), each use of a deprecated definition, and its BASIC
sources' warnings (rule `basic`: a line out of order, a `GOTO` to no line, a line too long to type), by the
editor's analysis in the dialect the target reads them in.
A target the file gets wrong, such as one naming an environment its machine does not run, fails alone: the project's
other targets still load, build with `--all`, and build or debug when named. A target whose machine the SDK has no
memory map or machine header for yet builds with a `note:` line saying so, as it links at the machine's load address
with no check against the memory the machine keeps. A target whose image needs boot media that is not found fails,
naming it (decided by the owner on 2026-12-18); `--allow-missing-media` builds the program alone.

The debug host packs as the tool (`dotnet pack src/Retrocore.Debug`, package `retrocore`, command `retrocore`), which
CI installs from its own package folder and builds and debugs the project sample with. Its `Sdk/` and `Schemas/`
folders go in the package, as they go beside the host. The host is already AOT-compatible, but a tool runs on the .NET
runtime the C# steps need anyway.

**Steps.** A step runs a host-side tool before assembly, with declared inputs and outputs. The build skips it when the
hashes of its inputs and its tool are unchanged. As built: a step gives `tool` (a `.cs` file-based app, run as
`dotnet run <file> -- <args>`, or a `.csproj`, run with `--project`), `in` and `out` (a path or a list), and `args`.
Paths start from the project's folder, `${obj}` in an input, output or argument is its `obj/`, and an argument that is exactly `${in}` or `${out}` stands for every input or
output; without `args` the tool gets the inputs, then the outputs. The tool starts in the project's folder. Its
record in `obj/steps/` holds the SHA-256 of what it read (the tool, the files its `#:include` and `#:project`
directives bring in, or a project's folder, and the inputs) and of what it wrote, so a changed output runs it again
too. A failing tool fails the build with what it printed. Either kind of tool needs only the .NET SDK, which the tool
already needs. A tool can reference
`Retrocore.Sdk.Tools`, which carries the media layer for disk and tape images and the assembler's symbols. A step's
output is used by `.incbin` or by a target's `files`.

```text
artifacts/apple2-dos/
  ADVENTURE         the B file
  PIRATE.DAT        the packed game, from the target's files
  adventure.dbg     the source map
  adventure.map     where each section and symbol landed
  adventure.dsk     a DOS 3.3 disk: HELLO, ADVENTURE, PIRATE.DAT
```

**Images.** Disk and tape targets build their image by default, through the [media layer](../Devices.md#saving). A target
can set `"image": false`, or give a template disk to start from.

### Media writers

What each starting environment's image needs, and what is there:

| Environment | Image | There | To add |
| --- | --- | --- | --- |
| `wozmon` | ACI tape (WAV) and hex text | `Apple1Tape.FromData` and `ToWave`; `WozMonitorHex.ToText` for the hex text (`0300: A9 C1 …` lines, then `0300R`) | |
| `dos33` | DOS 3.3 disk | `DosDisk.Create` takes any files, and the launch's `dos: "3.3"` builds the disk with `HELLO` and a B file | more files than `HELLO` and the program, such as `PIRATE.DAT`. The launch's disk is documented for the IIe, so a test should show it boots a II Plus. |
| `sos` | SOS boot disk | `Apple3SdkModules.BuildSosBootDisk`, in the debug host, where the build runs, builds a bootable disk from the SDK's sources around a program at a fixed address: the boot block, SOS.KERNEL, SOS.DRIVER (`SosDriverFile.Write`, the console by default) and the program as SOS.INTERP (`SosInterpreterFile.Write`). `SosVolumeBuilder` adds the other files. A test boots it under emulation | |
| `basic` | PET or 64 TAP tape and a 4040 or 1541 disk | [`PetSysProgram`](../../src/Retrocore.Media/Commodore/PetSysProgram.cs) builds the PRG with its `SYS` line and its TAP tape (through `CommodoreTapeBuilder.FromPrg` and `TapFormat.Write`); [`CbmDosDisk`](../../src/Retrocore.Media/Commodore/CbmDosDisk.cs) formats a DOS 2 disk and adds PRG and SEQ files; a `.prg` already loads and RUNs from a launch | |
| `dfs` | DFS `.ssd` | `AcornDfsDisk` writes the files with their load and exec addresses, the title, `!BOOT` and the `*OPT 4` boot option, and boots under DNFS; `AcornTapeBuilder.BuildUef` writes the tape | nothing |

Each writer reads back through the existing readers in its tests, and boots under emulation.

**How F5 loads the program:**

- `bare`: loads the binary into RAM and starts it at its entry point, as today.
- `wozmon`: loads the binary as if its hex had been typed in, and starts it at its entry point as `R` would.
- A disk or tape target: boots its image and lets the environment start the program, as a user would.
- `"image": false`: boots the environment to its ready point, then loads the file as that environment's loader would
  and starts it the way the environment starts programs.

**As built (phase 4).** The environments are classes of the host's build (`TargetEnvironment`), each writing its file
and image beside the binary and saying which of `files`, `image` and `bootImage` it takes; a target that gives one its
environment does not take fails naming it. [sdk/1/README.md](../../sdk/1/README.md#environments) is the contract.
`wozmon` writes `<name>.hex` and the ACI tape `<name>.wav` (`"image": false` leaves the tape out), and its maps are the
bare Apple-1's. The adventure's `apple1-wozmon` target plays Pirate Adventure's win under the debugger, and the test
checks that its hex stores the bytes the launch loaded. `dos33` writes `<name>.dsk`: DOS 3.3 from the SDK's sources,
`HELLO` (AppleSoft, or Integer BASIC on the II), the program as a B file, and the target's `files` as B files; a launch
boots it in slot 6, after the saved machine's and the journal's media, and runs to the program's entry (for a BASIC
entry, it stops at power-on). It boots the II
Plus, the enhanced IIe, and the II with the Autostart ROM. The adventure's `apple2-dos` target loads `PIRATE.DAT` from
its disk with `BLOAD`, printed through `COUT`, and plays both of Pirate Adventure's transcripts. `dfs` writes
`<name>.ssd`, the program as a `*RUN` file with the target's `files` and a `!BOOT` that runs it, and a UEF tape of the
same files; a launch fits the disk interface, puts the disk in drive 0 and boots it holding SHIFT, on the model B and on
a model A. The adventure's `bbc-dfs` target loads `$.PIRATE` with OSFILE and plays both transcripts. `basic` writes
`<name>.prg` (its `SYS` line, then the program from `$0410`), its TAP tape and a 4040 disk; a launch puts the tape in
with PLAY down, types `LOAD` and then `RUN`, on BASIC 4, 2 and 1. A target whose image boots the disk (BASIC 2 and 4:
BASIC 1's IEEE-488 bug stops disk drives) runs the 4040 on MAME's dumps where the launch finds them by hash: the SDK's
first [boot media](../../sdk/1/README.md#environments) lookup, by the SHA-1s MAME publishes (the plan said SHA-256;
MAME's sets give SHA-1), in `bootImage`, the launch's `romDirectory`, `RETROCORE_PET_ROMS` and `RETROCORE_CACHE`.
Without them, and with no `bootImage`, the drive runs the SDK's build of its ROMs (since 2026-12-06). Since 2026-12-18
`basic` builds for the Commodore 64 too: its PRG at `$0801` with the program from `$0810`, a TAP tape that names the
64, and a 1541 disk, which a launch boots the same way, the disk in a 1541 on MAME's `c1541` set or the SDK's build;
and for the VIC-20, whose PRG loads at BASIC's start for its RAM expansion, `$1001`, `$0401` or `$1201`. The adventure's
`pet-basic` target plays both Pirate transcripts from its tape, and `pet-disk` plays from the disk. `sos` writes the
program as SOS.INTERP, placed at the top of the interpreter's bank to end at or below `$9FFF` (the map's `high`), and a
SOS 1.3 boot disk built from the SDK's sources (`Apple3SdkModules.BuildSosBootDisk`), with the target's `files` as BIN
files; SOS starts the interpreter at its first byte, which is the entry or a `JMP`. A launch boots the disk in `.D1`,
and maps the program's lines in the memory SOS runs it in, the switched bank below `$A000` and the system RAM above, not
bank 0. SOS leaves bits set in the interpreter's X-bytes (`$1600`), so a program clears those of its pointers before
using them. The adventure's `apple3-sos` target, with a console of its own over `.CONSOLE` (new-line mode; Return and
line feed, as the console's automatic line feed is off), reads `PIRATE.DAT` from the disk and plays both transcripts:
the Apple III is played at last. A target's `bootImage` names the folder its boot media is looked for in first, by hash,
as the `basic` environment's 4040 disk, above, uses it.

**As built so far (phase 7).** `prodos` writes `<name>.po`, a ProDOS disk named for the project: ProDOS 2.4.3's boot
blocks and `PRODOS`, from its release disk found by hash (`sdk/1/boot-media.json`; `tools/Fetch-M1Dependencies.ps1`
fetches it from prodos8.com, a legal source), then the program as its system file, `<NAME>.SYSTEM` (the name cut to 8),
a SYS file at `$2000`, and the target's `files` as BIN files. ProDOS runs the volume's first system file whose name ends
`.SYSTEM` at its first byte, so a program starts with its entry or a `JMP`, which the made linker configuration's new
`STARTUP` section puts first. Without ProDOS 2.4.3 the build fails saying what it needs, and with
`--allow-missing-media` writes the binary alone, and the launch fails naming the disk. A launch boots the disk in slot 6
on the II Plus with its language card and on both IIe models. The BIN-file form the targets table names is a target
whose image boots `basic` (`"image": { "boot": "basic" }`): the disk has ProDOS's own `BASIC.SYSTEM` as its system file,
whose `STARTUP`, an AppleSoft line, runs the program, a BIN file whose aux type is its load address: as DOS 3.3's
`HELLO` does, it `BRUN`s it, or `BLOAD`s it and `CALL`s its entry where that is not its first byte; and its map,
BASIC.SYSTEM's, ends free RAM at HIMEM, `$9600`, where BASIC.SYSTEM's file buffer starts; once the program returns,
BASIC.SYSTEM's prompt shows. The map's areas are read from BASIC.SYSTEM running, as the ProDOS 8 manuals are not yet in
the plans repository, and its zero page, the system form's, is not yet checked against AppleSoft's. The adventure's
`apple2-prodos` target reads `PIRATE.DAT` through the MLI and plays both transcripts. Two bugs this found are fixed: the
SOS and ProDOS volume reader missed the files in a directory's later blocks, and a routine's `Keeps:` contract was
checked wherever its module's memory was mapped, so Integer BASIC's, mapped in a language card, fired on ProDOS's code
there; a routine's contract from a source map, as the SDK's ROM sources and a project's are, now holds only where memory
holds the routine's first instruction (for a whole image, every statement's), as its source lines do, so a routine whose
first instruction a program patches is no longer checked.

`level2` writes `<name>.cas`, a 500 baud SYSTEM tape (`SystemTape` in the media layer, which also reads one back,
more strictly than Level II's loader): the bytes from the load address in blocks of 256, under the project's name cut to 6, and the entry.
A launch plays it fast with no disk controller (or, with `tapeSpeed` skip where it is supported, completes the transfer once the
ROM has matched the name: [media speed](../Devices.md#media-speed)), answers `MEMORY SIZE?` and the Model III's `Cass?`, types `SYSTEM`,
the name and `/`, on the Model I with Level II 1.3 or 1.2 and on the Model III. The TRS-80 has its first headers,
`<cpu.inc>` for the Z80 and `<machine.inc>` over Level II's documented calls, and the maps gain a form for a CPU with no
zero page, which accounts for every address from `$0000`. The Z80 sample, `sample/z80`, builds a hello world for both
machines; `ProjectLaunchTests` boots each and reads its screen. The adventure's engine is 6502, so no Pirate
Adventure plays here.

`colorbasic` writes `<name>.cas`, a cassette of one machine-language file (`CocoTape`): the name block, then the bytes
from `$1F00` in blocks of 255, which `CLOADM` loads and `EXEC` starts. A launch plays it with no disk controller, types
`CLOADM"<NAME>"` at `OK` and `EXEC` once it has loaded, on the Color Computer 1, 2 and 3. The CoCo has its first
headers, `<cpu.inc>` for the 6809 and `<machine.inc>` over Color BASIC's table of calls at `$A000`, and its maps have no
zero page. The 6809 sample, `sample/6809`, prints a hello world on the CoCo 2 and 3 and goes back to `OK`.

`diskbasic` writes `<name>.dsk`, a JVC image of an RS-DOS disk (`RsDosDisk`, which also reads one back): the program
as `<NAME>.BIN` in Disk BASIC's binary format, loading at `$2700`, and the target's `files` as binary data files. A
launch fits the disk controller with Disk BASIC, from the SDK's sources or a ROM folder's dumps, puts the disk in drive
0, and types `LOADM` and `EXEC` (a failed `LOADM` fails the launch with the screen's error), on the CoCo 1, 2 and 3;
the 6809 sample has `diskbasic` targets for the CoCo 2 and 3.

`cpm` writes `<name>.com` from `$0100` and, on the Kaypro II, `<name>.img`: the Kaypro's CP/M 2.2 system disk, the
user's own, found by hash in `RETROCORE_KAYPRO` and the cache, with the program added (`CpmDisk`, the CP/M 2.2 file
system of a disk with no skew: 1K blocks from track 1, a 64-entry directory, an entry for each 16K). A launch boots it
in drive A and types the program's name at `A>`. The Model 4 and the Altair followed once their disks were in the cache
(below), then the Apple II with the SoftCard; the Model 4P does not build yet. The Z80 sample has a `kaypro-cpm`
target, with its console in `src/platform/cpm/`, as CP/M owns the console. CI has no Kaypro CP/M disk, so there the
boot tests (`CpmLaunchBootsItsDisk`, `Z80SampleRunsUnderCpm`) are inconclusive, not passed, and the build writes the
`.COM` alone, as CI passes `--allow-missing-media`; they passed locally with the disk.

`cpm` on the other three machines starts with their disks' media, ahead of the environment. `CpmDisk` writes 2K blocks
and entries of more than one 16K extent (EXM), and [`CpmSectorOrder`](../../src/Retrocore.Media/Floppy/CpmSectorOrder.cs)
reads each machine's CP/M disk into CP/M's record order and writes the sectors that change back:
- the SoftCard's 35-track DOS-order disks, CP/M's 256-byte sector n at physical sector 3n (`CpmGeometry.SoftCard`:
  three reserved tracks, 128 1K blocks, 48 entries);
- the Model 4's CP/M 2.2 disk (Montezuma Micro's BIOS 2.32), every other one of a track's eighteen sectors
  (`CpmGeometry.Model4`: two reserved tracks, 85 2K blocks, 128 entries, EXM 1, as the DPB on the disk gives it);
- the Altair's CP/M 2.2b 8-inch disk, as its BIOS listing gives it: its translate table, the data tracks' swap of odd
  sectors, the record at offset 3 or 7 of the 137-byte sector, and a written sector made as the BIOS makes one
  (`CpmGeometry.Altair`: two reserved tracks, 150 2K blocks, 64 entries, EXM 0).

The environment then builds on the Model 4 and the Altair: `CpmEnvironment` keeps each machine's system disk (its boot
media set, geometry, the disk it writes and how), writing the Model 4's as DMK. Their maps were read from the BDOS's and
warm boot's jumps once each had booted (the Model 4's CCP at `$D400`, the Altair's at `$B100`). A launch fits the disk
controller and boots drive 0: on the Model 4 it waits for `A>` as it waits for a DOS's `Ready`, in the machine's time,
and on the Altair, which the launch starts at DBL, for `A>` on the terminal's last line. The Z80 sample has a
`trs80-model4-cpm` target. `CpmLaunchBootsItsDiskOnTheModel4AltairAndImsai` and `Z80SampleRunsUnderCpm` are inconclusive
in CI, which has none of the disks, and `CpmWritesItsCommandAndDisk` checks there only the note naming each disk, not the
disk the build writes; with the disks they passed locally.

On the Apple II Plus and IIe the environment builds on the SoftCard's CP/M disk, Microsoft's 2.20B, which shows 44K;
its map, in the Z80's addresses, was read the same way (the CCP at `$9400`). A launch fits the card in slot 4 and the
Disk II in slot 6, waits for `A>` on the text screen, reading the II Plus's flashing cursor as a space, and types the
program's name. The program runs on the card's Z80, so the launch runs to the entry on the Z80: its steps are the
Z80's own while it has the bus, a T-state each, as the machine's Apple cycles, two T-states each, can pass its
instruction boundary, and the program's lines map in the Z80's memory. The stop is on the Z80's thread. The Z80 sample
has an `apple2-cpm` target, on the enhanced IIe. `CpmLaunchBootsItsDiskOnTheSoftCard` covers the II Plus and both IIe
models; it is inconclusive in CI, which has no SoftCard disk, and passed locally.

The orders were read off the user's own disks, in the cache since the user's yes (`softcard-disks`, `model4-cpm`,
`altair-disk`), where they make every directory entry CP/M's and one text file on each disk read clean, which the tests check.

`trsdos` starts with its media, ahead of the environment. [`LoadModule`](../../src/Retrocore.Media/Trs80/LoadModule.cs)
writes and reads a `/CMD` load module: a name record, load records of up to 253 bytes with their addresses, and the
transfer record with the entry. [`LdosDisk`](../../src/Retrocore.Media/Trs80/LdosDisk.cs) adds files to, and reads
them from, a single-sided disk in the file system LDOS 5, TRSDOS 6 and LS-DOS 6 share: the GAT and HIT on the
directory's cylinder, which the boot sector names, entries with up to four extents of granules, names hashed into the
HIT. It works on the disk an image reads into, whatever its format; the tests use JV3, DMK and IMD images. TRSDOS
1.3's file system, on the Model III, is different and is not written yet, and no Model I DOS disk is in the cache to test
with.

The environment, `TrsdosEnvironment`, writes `<name>.cmd` and, with the machine's DOS disk found by its hash,
`<name>.dmk`: the disk with the program added as `<NAME>/CMD` and the target's `files`. The Model III's disk is LDOS
5.1.3's; the Model 4's the first found of TRSDOS 6.0's (as DMK, then IMD), 6.2's and LS-DOS 6.3's, and the 4P's the
first found of 6.2's and LS-DOS 6.3's, as 6.0's does not show its date prompt within 20 seconds of the machine's time on
Retrocore's 4P, booted as `BootsItsDos` boots the others (`Model4PDoesNotBootTrsdos60`; no document the plans repository
has says whether a real 4P boots it). Its maps load a program at `$5200` on the Model III and `$3000` on the Model 4 and
4P (whose map is the Model 4's), each with free RAM to `$FFFF` (TRSDOS 6's `@HIGH$` gives `$FFFF` with nothing loaded
high). Its header gives LDOS 5's exit and display routines at their fixed addresses on the Model III, and TRSDOS 6's
SVCs, with an `Svc` macro, on the Model 4 and 4P, and `TRSDOS6` says which. A launch fits the disk controller, puts the
disk in drive 0, answers the DOS's date and time half a second after each prompt shows (TRSDOS 6 clears keys typed ahead
of its line input), and at its `Ready` types the program's name, reading the screen from the video RAM, as the Model 4's
80 columns are not in the address space under TRSDOS 6. The Z80 sample has `trs80-model3-trsdos`, `trs80-model4-trsdos`
and `trs80-model4p-trsdos` targets, with a console in `src/platform/trsdos/` that writes through the ROM on the Model
III and the `@DSP` SVC on the Model 4 and 4P, where it leaves out `machine.inc`, as the 4P has none. CI has none of the
DOS disks, so there the launch tests (`TrsdosLaunchBootsItsDisk`, `Z80SampleRunsUnderTrsdos`) are inconclusive; they
passed locally.

## Testing under emulation

`retrocore test [--target <name>] [--project <path>] [--allow-missing-media]` builds each target a transcript plays on,
as `retrocore build` does, and plays the project's transcripts on it with no window (built 2026-12-18; phase 10's first
part). A transcript is a text file in the project's `tests/` folder, `<name>.transcript`:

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
([DebugAdapter.md](../DebugAdapter.md)). An expected line runs until the screen's text shows it; text already on the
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
games' openings in `tests/`, which Retrocore's CI plays. Not yet: a transcript matched character for character against a
console (only the Apple-1 has a console sink). A play does not fail on the memory guard's warnings.

## Debugging in VS Code

- **The active target** shows in the status bar (`adventure · apple2-dos ▾`) and in the Retrocore view. It is the
  extension's first status-bar item. Clicking it lists the project's targets, grouped by project when a repository
  has several, with the same quick picks Start Machine uses. The choice is kept in workspace state, and
  `retrocore.activeTarget` returns it for launch configurations.
- **F5 with no launch.json** in a folder with a `retrocore.json` builds the active target and starts its machine.
  A `resolveDebugConfiguration` (`extension/src/activeTarget.ts`) takes the empty configuration F5 sends without a
  launch.json and makes it a `project` launch of the active target, and `workspaceContains` activation events (a
  `retrocore.json` at the root or below) start the extension for it. VS Code gives that configuration to the
  debugger the editor's language picks, so F5 does this from a Retrocore source. The launch resolves the target's
  machine through the catalog, so it gets a saved machine and recovery journal of its own, as any other launch does.
- **The project file has a schema**, contributed through `jsonValidation`, and the extension watches it.
- **One launch configuration** covers every target when you want one:

  ```jsonc
  {
    "type": "retrocore",
    "request": "launch",
    "name": "Debug project",
    "project": "${workspaceFolder}",
    "target": "${command:retrocore.activeTarget}"
  }
  ```

  `project` replaces `source`, `program` and `debugFile`. The target supplies `machine`, its options and its cards.
  Breakpoints, `stopOnEntry`, `checkContracts` and `memoryGuard` stay launch options.
- **Stopping on entry** stops at the program's entry point, not at the boot, even when F5 boots a disk.
- **The language server follows the active target.** It uses that target's SDK paths, defines, CPU and platform
  folders for completion, hover and diagnostics. Changing the target re-checks the open files. Today the server's only
  inputs are `--sdk-roms`, `.cfg` files and the lint words. The extension sends the active target in a
  `retrocore/activeTarget` notification, `{ "project": "<retrocore.json path>", "target": "<name>" }` (both null
  without one), at the server's start and whenever the active target or what its file gives it changes. Every change
  to a `retrocore.json` also reaches the server as a watched-file event. The server's side, in phase 2, loads the target's
  settings from the file itself, and without a target uses each source's first target that assembles it.
- **Inactive `.if` blocks are dimmed** with the `Unnecessary` diagnostic tag the server already uses for an unused
  `.using`.
- **A build error** fails the launch, and its diagnostics name the target.

## The first sample: a Scott Adams interpreter

The sample is the first real project the SDK is built against. Each phase is done when the sample builds and runs on
more targets.

**What it is.** An interpreter for Scott Adams adventures, written in native 6502 assembly. It plays games in the
ScottFree `.dat` format, the text form the classic games are distributed in. Pirate Adventure is the included game,
along with a small test adventure of our own. The interpreter is our own code; the game is Scott and Alexis Adams'.

**Layout.**

```text
sample/adventure/
  retrocore.json
  src/core/            the engine: the parser, word lookup, conditions and actions, the light timer, inventory
  src/platform/
    apple1/            console.s: the Woz Monitor's ECHO and the keyboard PIA
    apple2/            console.s: COUT and GETLN; load.s: DOS 3.3's file manager
    apple3/            console.s and load.s: SOS's console driver and file calls
    pet/               console.s: the Kernal's CHROUT and GETIN; load.s: LOAD, for a disk
    bbc/               console.s and load.s: OSWRCH, OSRDCH and OSFILE
  tools/packer.cs      .dat → packed binary
  games/pirate.dat     Pirate Adventure
  games/README.md      where the game comes from and where it is normally hosted
  games/test.dat       a three-room test adventure of our own, MIT
```

**The packer** reads the `.dat` and writes a compact binary: tokenized words, packed condition and action tables, and
messages compressed with a common-substring dictionary. Its format is the interpreter's own, documented in the sample.
The packer also holds a C# reference engine for the same format, which the [tests](#tests) play transcripts against.

**Linked or loaded.**

- **The tape targets** link the packed game into the program (`GAME_LINKED`, `.incbin "${obj}/pirate.bin"`): the
  Apple-1 in its 32K, and the PET 4032 in its 32K, since its tape was the image that needed no dumps (before 2026-12-06,
  when the 4040's ROMs became SDK sources).
- **The disk targets** put `PIRATE.DAT` beside the interpreter (the target's `files`) and load it at start, so another
  game runs without rebuilding.

**Wrapping** follows `RC_SCREEN_COLUMNS`: 40 on the Apple-1, the Apple II, the PET 4032 and the BBC Micro's MODE 7,
and 80 on the Apple III's SOS console.

**Style.** The sample is a repository source like any other, so it follows the [style guide](../AssemblyStyle.md)
(`style=strict`), and its folder goes in `SdkDocumentationTests`' list of samples and their machines.

**Pirate Adventure** is checked in as `games/pirate.dat`. `games/README.md` names the site where Scott Adams' classic
adventures are normally hosted and the terms given there. Recording the exact page and terms is part of adding the
file.

**Where it lives.** The sample starts in this repository, in `sample/adventure/`, so it can change with the SDK. It is
ready to move to a repository of its own, keeping its history (phase 5). Its own CI builds it once the tool is
published, which waits until the rest of the project, the extension included, is published with it. This
repository's tests then build it at a pinned commit.

## Dialects

The SDK's headers are written once, in native. A ca65 or Merlin source includes them (`.include <machine.inc>`,
or Merlin's `PUT`), and the assembler reads the header as native whatever the including file's dialect, because SDK
includes default to `dialect=native`. Constants and labels work in every dialect. A macro works where the including
dialect can call native macros. Where it cannot, the header also gives the call as a constant: `MLI` and the call
numbers, besides the `rc_mli` macro.

## Languages

The first version built assembly only. Source entries take a `kind` from the start (`asm` by default), and `basic`
followed: a BASIC program that BLOADs the routines the same project assembles, a common pattern of the time, with the
BASIC file as the `entry`:

```jsonc
"sources": [
  { "path": "src/*.s" },
  { "path": "menu.applesoft.bas", "kind": "basic" }
],
"entry": "menu.applesoft.bas"
```

As built on 2026-12-19, `dos33` takes `basic` sources: each is read as the machine's BASIC (Applesoft, or Integer BASIC
on the Apple II), as `retrocore`'s BASIC tools read text (line numbers optional, labels, a pragma or a dialect extension
that must name that BASIC; errors fail the build, and the build prints its warnings), and goes on the disk as an A or I file
named for its file up to the first dot. With a BASIC `entry`, `HELLO` `RUN`s it, and a launch stops at power-on, or runs
on from there, as the program starts only when BASIC calls it. The BASIC program finds the routines at the addresses the
memory map gives (`sample/basic-menu` CALLs the load address, where `STARTUP` jumps on); the map does not yet keep the
BASIC program's own room, its program, variables and strings from `$0801` up and down from HIMEM, which a large program
or its strings can grow into the routines over, unwatched. `prodos` takes them too where its image boots `basic`
(BASIC.SYSTEM): each is a BAS file, named as under `dos33` but cut to 15, and with a BASIC `entry` `STARTUP` `RUN`s it;
the system form, which has no BASIC, refuses them. `basic` on the PET, the 64 and the VIC-20 takes them where the
image boots the disk: each is a PRG in the machine's BASIC at BASIC's start, the program's own PRG then has no `SYS`
line and must load clear of them, and the BASIC `entry` they need is what the launch `LOAD`s and `RUN`s
(`sample/basic-menu-commodore`). As on the Apple II, nothing keeps BASIC's variables, from the program's end, and its
strings, down from the top of BASIC's RAM, off routines loaded inside that RAM (the sample's `$6000` on all three); on
the 64, `$C000` is above it. `level2` takes them on its tape after the program, each under its first letter, with a
BASIC `entry`: the launch answers `MEMORY SIZE?` below the program, so BASIC keeps clear of it, loads it with `SYSTEM`,
leaves with BREAK (which restarts the Model III, whose BASIC starts at `$43E9`, not `$42E9`), then `CLOAD`s and `RUN`s
the entry, which calls the program through `USR` (`sample/basic-menu-trs80`). `colorbasic` and `diskbasic` take them
crunched as `CSAVE` and `SAVE` write them, under their files' names cut to eight, with a BASIC `entry`: on the tape it
goes first, then the program, which it `CLOADM`s as the tape's next file, and the launch `CLOAD`s and `RUN`s it; on
the disk each is a `.BAS` file, and the launch types `RUN"<NAME>"`, which loads it, and it `LOADM`s the program; it
calls the program with `EXEC`, whose address, with none given, is the file's entry, the program's first byte
(`sample/basic-menu-coco`). The program must load at least 256 bytes above the end of the BASIC programs, from
`$1E01` under Color BASIC and `$2601` under Disk BASIC, for their variables, which grow up from there; the build checks
only where the program loads, not how far they grow. `dfs` puts them on its disk and tape as `$.<NAME>`, tokenized as
`SAVE` writes BBC BASIC, loading at PAGE, `&1900`, and running at `&8023`, as `SAVE` records them; with a BASIC
`entry`, `!BOOT` is `CHAIN "<NAME>"`, the launch stops at power-on, as under `dos33`, and the program `*LOAD`s the
routines and `CALL`s them, 256 bytes or more above its end, TOP, where its variables start (`sample/basic-menu-bbc`).
The other environments, `bare`, `wozmon`, `sos`, `trsdos` and `cpm`, refuse a `basic` source.

Apple Pascal, which has its own [guide](../Pascal.md), comes after BASIC.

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
- **The tool and the extension ship the current and previous majors.** A project on the previous one builds, with a
  warning that names the next.
- A bug fix that changes a header's value, such as a wrong soft-switch address, goes into the current major and is
  listed in the SDK's change log, [`sdk/1/CHANGELOG.md`](../../sdk/1/CHANGELOG.md).
- **A test holds the major to it.** `SdkCompatibilityTests.SdkOneOnlyAdds` compares, on each machine every
  environment runs on (but `trsdos` on the Model I and `cpm` on the Model 4P, which have no memory
  map yet) and bare on each machine a `machine.inc` is for, every value a target's build names (but the linker's
  `__BSS_` names): the tool's `RC_` defines and the equates and labels its headers define, those they include from the
  ROM sources too, with the historical names their `;; Also:` sections give. It compares each map's load and high
  addresses, free memory and zero page too, with `tests/Retrocore.Tests/Baselines/Sdk1.txt`. A removed or changed
  name, a changed address or less free memory or zero page fails it; an addition fails it until the baseline records
  it (`RETROCORE_UPDATE_SDK_BASELINE=1` rewrites it and fails the run, for review in the diff). So a renamed ROM label
  that a header reaches is caught too, and keeps its old name with `;; Also:`. Each macro a target's headers define
  (`MliCall`, `SosCall`, `Svc`) is recorded with its parameters, which it keeps; its body may change.

## Tests

| What | How |
| --- | --- |
| The manifest | Schema tests: every field, root files with projects, bad targets, CPU lowering, unknown machines and environments. |
| Repository setup | `retrocore new` with every template and machine set builds at once, and its generated CI workflow passes. As built in phase 7: every environment of every family builds (`ProjectScaffoldTests.EachMachineBuildsAlone` and `EachEnvironmentBuilds`, those on the user's own disk without it), and a target of each template's environments boots, shows its greeting and goes back to its environment: the II Plus under ProDOS to Bitsy Bye, the TRS-80 to Level II's, LDOS's and CP/M's prompts, the Kaypro and the SoftCard to CP/M's, the Color Computer to BASIC's, and the IBM PC and the Tandy 1000 to DOS's (`Test-NewProjectDap.mjs`, each on the user's own disk or ROMs skipped without them). |
| Platform folders | A model's file replaces its family's; a target's own sources add after both. |
| Steps | A step reruns only when its inputs or tool change, and its output feeds `.incbin` and `files`. |
| Generated headers | Regenerating them changes nothing (checked by digest), and every entry point matches its ROM source's address. |
| Hardware equates | Each one matches the emulator's device map for its machine. |
| CPU checks | A 65C02 opcode fails the 6502 targets and builds for the enhanced IIe; a Z80 opcode fails an 8080 project. |
| Memory maps | A section in a reserved area fails with the target's name; a `memoryMap` override frees it; the generated linker configuration places a sample in free RAM on every target. As built in phase 7: the `level2`, `colorbasic`, `diskbasic` and `cpm` maps have no zero page and check a section from `$0000`. |
| Boot media | A missing image fails with its name and hash; a library image with the right hash is found; a PET target builds its tape and its 4040 disk, which boots on the SDK's drive ROMs without the dumps. As built in phase 7: a `prodos` target without ProDOS 2.4.3's disk fails its build naming the disk, or with `--allow-missing-media` builds its binary and no disk, and its launch fails naming the disk; with it, the disk boots on the II Plus and both IIe models, and a target whose image boots `basic` boots BASIC.SYSTEM, whose `STARTUP` `BRUN`s the program, which returns to BASIC.SYSTEM's prompt (`ProdosBasicLaunchBrunsTheProgram`). A `cpm` target does the same with the Kaypro II's CP/M disk, the Model 4's and the Altair's, and on each the launch stops at `$0100` and the program writes its line through the BDOS. |
| Media writers | Each writer's image reads back through the existing readers (`DosDisk`, `SosVolume`, the D64 and DFS readers, `TapFormat`, `UefFormat`) and boots under emulation: the DOS 3.3 disk on a II Plus as well as a IIe, the SOS disk with SOS 1.3 built from source, the DFS disk with `!BOOT`. As built in phase 7: the ProDOS disk reads back through `SosVolume` and boots on the II Plus and both IIe models; the SYSTEM tape reads back through `SystemTape.Read` and `CassetteFormat`, and loads with `SYSTEM` on the Model I (Level II 1.2 and 1.3) and the Model III; the Color Computer's cassette reads back through `CocoTape.Read` and loads with `CLOADM` on the CoCo 1, 2 and 3; the RS-DOS disk reads back through `RsDosDisk.Read` and loads with `LOADM` under Disk BASIC on the CoCo 1, 2 and 3; a file added to the Kaypro's CP/M disk reads back through `CpmDisk.Read`, which this phase adds with the writer, so the independent check is the CCP running it on the Kaypro II; a program added to the four SoftCard CP/M disks, the Model 4's and the Altair's CP/M 2.2b disk reads back, leaves every other file as it read, and runs when its name is typed under the machine's CP/M, which on the Model 4 also lists it in the directory it shows at boot (`CpmSystemDiskTests`, inconclusive without the disks); on LDOS 5.1.3's, TRSDOS 6.0's and 6.2's and LS-DOS 6.3's own disks, a file added reads back through `LdosDisk.Read` and every other file but the directory reads as before, each `/CMD` load module on them has its transfer record in the last sector its entry gives, and a `/CMD` load module added runs when its name is typed at the DOS's prompt, on the Model III under LDOS and the Model 4 under the others (`TrsdosMediaTests`, inconclusive without the disks); a `trsdos` target's disk boots on the 4P too, under TRSDOS 6.2 or LS-DOS 6.3, and its program runs (`TrsdosLaunchBootsItsDisk`, `Z80SampleRunsUnderTrsdos`). |
| The Apple-1's RAM | 16K and 32K boot the Woz Monitor and run a program above `$1FFF`; other sizes are still rejected. |
| Dialects | ca65 and Merlin samples include the native headers and build byte-identically to their native twin. |
| The adventure | It builds for all five targets. A scripted walkthrough of the test adventure, and an opening of Pirate Adventure, run on each target under the debug adapter, in the style of the `tools/Test-*Dap.mjs` scripts, and each transcript must match the packer's reference engine. As built in phase 3: Pirate Adventure's win, from start to finish, and its death play on the bare Apple-1, PET, Apple II and BBC Micro, and the test game's three transcripts on a second Apple II target; the Apple III builds but is not played until it has a character set. As built in phase 4: both play on each machine's own environment too, from its disk or tape, or its hex as typed in (`apple1-wozmon`, `apple2-dos`, `apple3-sos`, `pet-basic`, `bbc-dfs`), loading the game from the disk on the Apple II, the Apple III and the BBC Micro; the bare Apple III is still not played, and `pet-disk` plays from its disk, on the SDK's 4040 ROMs without the dumps. As built in phase 7: both play on `apple2-prodos`, from its ProDOS disk, reading the game through the MLI; reported as skipped without ProDOS 2.4.3, as in CI. |
| VS Code | The active target picker, F5 without a launch.json, the `project` launch, and the language server switching targets. |
| Versions | A project on the previous major builds with its deprecation warnings; a removed name fails on the current major. |

## Phases

Each phase ends with the adventure doing more. Phases 1 to 3 need nothing main lacks beyond what they build. Phase 4's
media writers can go alongside them, each in its own change.

1. **The project, the build and the active target.** `retrocore.json` (with root files listing projects) and its
   schema, platform folders, `retrocore build` grown from `--assemble` and packed as a .NET tool (run locally until
   it has a preview build), the `project` launch, the status-bar target, F5 without a launch.json, the language
   server's target notification, and `sdk/1/`. Done when the adventure's engine plays the test adventure on a `bare`
   Apple II target from the picker.
2. **Headers, defines and CPU checks.** `<machine.inc>` for the Apple-1, the Apple II family, the Apple III, the PET
   and the BBC Micro over their entries and equates files, with hand-written equates where those lack them. Also the
   `RC_` defines and their asserts, symbols in every host, the target CPU check, and dimming inactive blocks. Done
   when the engine's core builds unchanged for all five machines as `bare` targets with a platform folder each.
3. **Steps and memory maps.** C# tool steps with caching, the packer, memory maps for the five starting environments,
   the generated linker configuration, the reserved-area errors, and the Apple-1's expansion RAM. Done when Pirate
   Adventure, linked in, plays on the Apple-1 with 32K and on a bare PET 4032.
4. **The media writers and the starting environments.** First the [media writers](#media-writers): Woz Monitor hex,
   more files on the DOS 3.3 disk, the PET's `SYS` stub, the DFS catalogue with `!BOOT`, and the SOS boot disk
   (boot blocks, `SOS.DRIVER`, the `SOS.INTERP` header), the largest of them. The CBM DOS writer is needed only for the
   PET's optional disk and can follow. Then `wozmon`, `dos33`, `sos`, `basic` and `dfs`, each with its header, its
   file format, its image and how F5 loads it, and boot media lookup by hash. Done when Pirate Adventure plays on all
   five targets from their disks and tapes, loading `PIRATE.DAT` where there is a disk.
5. **The repository workflow.** `retrocore new` and `retrocore init` with their templates, *Retrocore: New Project*,
   the generated CI workflow, and preview builds of the tool and the extension. Then the sample is ready to move to its
   own repository, which it does once the tool is published. Done when a fresh clone builds every target with
   `dotnet tool restore` and `dotnet retrocore build --all` on Windows, macOS and Linux (`fresh-clone.yml`, run by
   hand).
6. **Deprecation.** Deprecation warnings from `retrocore build`, and the previous-major support, needed before the
   SDK's first breaking change. As built on 2026-12-19: `retrocore build` warns at each use of a definition with a
   `Deprecated:` section (rule `deprecated`, which `ignore=` turns off), through the editor's own check. The
   previous-major support waits for a second major: until one exists there is nothing to build against.
7. **More environments.** `prodos`, `cpm`, `level2`, `trsdos`, `colorbasic` and `diskbasic`, and SOS interpreters that
   relocate. Built so far: `prodos`, `level2`, `colorbasic`, `diskbasic`, `cpm` on the Kaypro II, `trsdos` on the
   Model III, 4 and 4P, and `cpm` on the Model 4, the Altair, the IMSAI and the Apple II's SoftCard (as built under
   [media writers](#media-writers)), and `msdos` on the IBM PC, the PC AT, the PCjr and the Tandy 1000 and 1000 SX. `retrocore new`'s 6502 template offers `prodos` for the Apple II, its Z80
   template `level2`, `trsdos` and `cpm` (on the TRS-80, the Kaypro II and the SoftCard), its 6809 template
   `colorbasic` and `diskbasic`, and its 8088 template `msdos` ([setting up a repository](#setting-up-a-repository)).
   SOS never relocates an interpreter: its loader loads SOS.INTERP at the address in its header, ending at or below
   the kernel, and relocates only the drivers, into the memory below it. So the build places it: the `sos` map's
   `high` links a program again at the top of the interpreter's bank, ending at or below `$9FFF`, leaving the memory
   below it to the drivers. It stops at the bank's top, not the kernel's `$B800`, because SOS takes a buffer in
   `$2000-$9FFF` as the bank, so one crossing `$A000` is read into the next bank (Pirate Adventure's game was); the
   system RAM above is `SYSTEM_RAM`, the program's by address.
8. **Portable macros.** A small `rc_` set (`rc_putchar`, `rc_getkey`, `rc_getline`, `rc_cls`, `rc_exit`) for every
   target, grown out of the adventure's console layer. As built on 2026-12-19: `<rc.inc>` on the 6502 machines (the
   Apple-1, the Apple II family, the Apple III under SOS, the PET, the 64, the VIC-20 and the BBC Micro), through each
   one's ROM or system console ([the SDK's README](../../sdk/1/README.md#portable-macros)), with `sample/portable`
   building and testing one program on thirteen targets; on the Z80 machines, the TRS-80 under Level II, LDOS and
   TRSDOS 6 and CP/M on the Z80 machines, with `sample/portable-z80`; and on the Color Computer under Color BASIC and
   Disk BASIC, with `sample/portable-6809`. Since 2026-12-22, on the TI-99/4A with the memory expansion too, with
   `sample/portable-tms9900`, and since 2026-12-25 on the IBM PC and the Tandy 1000 and 1000 SX, 2026-12-26 on the PCjr and 2026-12-27 on the PC AT, with `sample/portable-8088`.
9. **BASIC sources**, which load routines the same project assembles. As built on 2026-12-19: `dos33`, `prodos`
   under BASIC.SYSTEM, the Commodores' `basic` from disk, `level2`, `colorbasic`, `diskbasic` and `dfs`
   ([languages](#languages)), with `sample/basic-menu`, `sample/basic-menu-commodore`, `sample/basic-menu-trs80`,
   `sample/basic-menu-coco` and `sample/basic-menu-bbc`; the build prints the sources' warnings, by the editor's
   analysis in the target's dialect.
10. **Run-time memory guard and `retrocore test`.** The debugger warns on writes into reserved areas, and CI can run a
    project's scripted transcripts under emulation. As built on 2026-12-18: `retrocore test` plays `tests/*.transcript`
    ([Testing under emulation](#testing-under-emulation)); the memory guard reports the program's writes into what its
    map keeps (launch option `memoryGuard`).

### Order from here (2026-12-18)

The tool is not published to NuGet.org, or any public feed, until the whole flow has been tried locally from end to end
and works well; until then `tools/Publish-LocalFeed.ps1` packs it into a local folder feed. Done on 2026-12-17 and 18:
the local feed, load errors that name their target, missing boot media failing the build (`--allow-missing-media` opts
out), `retrocore test`, which the template's workflow and the adventure's run, and the change log for `sdk/1/` with the
test that holds it to adding only ([Versions of the SDK](#versions-of-the-sdk)), and one descriptor per machine: each
catalog machine carries its RAM, screen, environments and whether the SDK has its header, where three tables kept them
before. The maps stay in their environments' folders, since each is for a machine in one environment. Then the
Commodore 64's `basic` target: its `<machine.inc>`, the `c64` map, and its PRG at `$0801` on a tape and a 1541 disk,
which a launch boots, and the VIC-20's: its `<machine.inc>`, whose screen follows its RAM, and a map for each RAM
expansion, with BASIC at `$1001`, `$0401` or `$1201`; the 6502 template's `c64` and `vic20` families, whose consoles
write with the kernal's CHROUT; and the run-time memory guard, the rest of phase 10, with the maps marking the areas a
program writes. Then the portable macros of phase 8 on the 6502, Z80 and 6809 machines. Proposed next: phases 6 and
9, and publishing the tool and extension once the local flow is right.

## Decisions (agreed 2026-11-16)

- **A target is a machine × environment.** `<machine.inc>` describes the hardware and `<environment.inc>` the system
  calls, so a CP/M program can target several machines.
- **Headers and defines first.** Entry points are generated from the SDK's ROM sources. The `rc_` namespace is
  kept for a thin portable macro set later, and a full runtime library is out of scope.
- **The project is a JSON manifest**, `retrocore.json` with a schema, read by the language server, the debug host and
  `retrocore build`.
- **Each environment's own file** is the build output: a B file, a SYS file, a `.COM`, a `/CMD`, a DECB `.BIN` or Woz
  Monitor hex. A bootable image can be built for each target.
- **Headers are native only.** Sources in any dialect include them.
- **Assembly in the first version.** Sources take a `kind` so BASIC can follow, with Pascal after it.
- **Each target ships a memory map** of free RAM, usable zero-page bytes and reserved areas. The linker checks
  against it, and a target can override it.
- **A project pins the SDK's major version.** Within a major the SDK only adds. Renames keep a deprecated alias for one
  major, and the tool and the extension ship the current and previous majors.
- **The active target is chosen in the status bar.** One generic `project` launch configuration, or none at all,
  debugs it with F5.

From walking through the open questions:

- **Boot media that is not an SDK source is found by hash** in the user's libraries and `RETROCORE_CACHE`. If it is
  missing, the error names it and offers a Fetch command where a legal source exists. A target can name one with
  `bootImage`.
- **One `retrocore.json` at a repository's root**, which is a project or lists its projects' folders.
- **Repositories are created by *Retrocore: New Project* and `retrocore new`** from the same templates. The scaffold
  includes the pinned tool, the extension recommendation, `.gitignore`, a CI workflow and a README.
- **Targets add sources, and platform folders are picked up by family and model**, a model's file replacing its
  family's.
- **The Apple III starts with SOS**: a `SOS.INTERP` at a fixed address on a boot disk built from the SDK's SOS 1.3
  sources. (SOS relocates only drivers; the build places an interpreter high instead, under phase 7.)
- **The PET and BBC Micro are added before this plan begins**, in plans of their own. (Both have since landed.)
- **The starting targets use each machine's usual way**: `wozmon` hex and tape on the Apple-1, a DOS 3.3 disk on the
  Apple II, a SOS disk on the Apple III, a PRG with a `SYS` line on the PET, and a DFS disk with `!BOOT` on the BBC
  Micro.
- **The first sample is a Scott Adams interpreter in 6502 assembly**, playing Pirate Adventure on the Apple-1, the
  Apple II, the Apple III, the PET and the BBC Micro.
- **Game data is packed at build time.** The Apple-1 links it in, and disk targets load it as a file.
- **The Apple-1 gains expansion RAM** (16K and 32K), and the adventure's Apple-1 target uses 32K.
- **Pirate Adventure's `.dat` is checked in**, with a README naming the site where the games are normally hosted.
- **The sample starts in `sample/adventure/`** and moves to its own repository once the tool has a preview build.
- **Build steps are C# file-based apps** (or small projects), cached by the hashes of their inputs.
- **`retrocore` is a .NET tool pinned in each repository's `.config/dotnet-tools.json`.** The extension uses the
  pinned tool when there is one.

### Revised 2026-11-25

Checked against main once the PET and BBC Micro had landed:

- **Targets name machines by the extension's catalog**: `pet4032` and `bbcb` for the adventure, not placeholders.
- **The first headers include the SDK's entries and equates files**, including the PET's and BBC's, which are SDK
  sources. Generating headers comes later, from the source generator's export walk.
- **Deprecated names use `Also:` and `Deprecated:`**, which exist, not a new directive. `retrocore build` prints
  their warnings.
- **The `RC_` defines are build switches** and follow the style guide's asserts.
- **A PET target builds a tape by default**, which needs no dumps. A 4040 disk is added when the drive's dumps are
  found. (As built, the disk is always written instead; since 2026-12-06 it boots on the SDK's drive ROMs without the
  dumps.) The PET links the game in, like the Apple-1.
- **The media writers are their own work** ahead of the starting environments: Woz Monitor hex, more DOS 3.3 files,
  the PET's `SYS` stub, the DFS catalogue, the SOS boot disk, and later CBM DOS.
- **The Apple II target reuses the launch's `dos: "3.3"` disk**, extended to more files.
- **The SOS boot disk's `SOS.DRIVER` carries the console alone by default**, from the SDK's source. The built-in
  disk's driver, `.D1` to `.D4`, is part of SOS.KERNEL, so the disk needs no entry. `SosDriverFile.Write` writes any
  drivers it is given: it rewrites Apple's own files byte for byte, and the SDK builds every Apple driver it has a
  source for (console, RS-232, printer, graphics, audio, Silentype, ProFile, formatter and RAM disk). A target can
  add those by name. The drivers are relocated, because `SOS.DRIVER` has no fixed-address form: SOS's loader puts
  each driver wherever it finds room below the interpreter and adds that address to the words its relocation table
  lists. The build finds those words by assembling each driver at two origins. The header's character set and
  keyboard layout come from a new SDK source, `Sos/SosDriverHeader.asm`: Apple's STANDARD set and SHOLES layout.

## Open questions

- **The packed format's budget.** How small Pirate Adventure packs, and so whether the Apple-1 could fit in 16K.
  Measured in phase 3: it packs to 5,894 bytes, and the Apple-1's whole program, the game linked in, is 10,141 bytes
  from `$0300` with about 0.5K of engine state after it, so it would fit in 16K. The target keeps 32K.
- **Saving the game.** A save to disk on the disk targets, and to tape or nothing on the Apple-1. Is this in the first
  sample, or after it?
- **Where the extension and tool disagree.** Should the extension refuse to build when the repository pins a tool it
  cannot run, or fall back to its own copy with a warning? Answered in phase 5: it falls back with a warning. A
  restored pinned tool that runs as its version runs, as language server and debugger. One not restored, or that does
  not run, gives way to the extension's own host, with a warning naming the pinned version, and the one that runs
  when it can be read, and a Restore button; there is none when the versions are the same. The fallback refuses only
  what it cannot build: a project on an SDK major it does not carry fails with the host's own message.
  `retrocore.languageServer.host` and a launch's `debugHost` each choose their own process's host over the pin.
