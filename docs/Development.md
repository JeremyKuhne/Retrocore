# Development, testing and repository layout

How to build and test Retrocore from source, publish Native AOT hosts, configure optional external ROM dumps and
reference corpora, and navigate the repository's projects and SDK system sources.

## Building and testing

Prerequisites:

- the [.NET 11 SDK](https://dotnet.microsoft.com/download/dotnet/11.0) (pinned in [`global.json`](../global.json));
- [PowerShell 7](https://learn.microsoft.com/powershell/), for the scripts in `tools`; the commands here are written for
  Windows, and run from the repository root;
- [Node.js](https://nodejs.org) with npm, for the debug-adapter scripts and the VS Code extension.

[CI](../.github/workflows/ci.yml) runs on every push to `main` and every pull request, in parallel jobs:

- `dotnet-build` builds the full solution, checks Desktop benchmark parity, and hands its test build to `dotnet-tests`,
  which runs the .NET suite in four parts. `tools/Select-TestPart.mjs` picks each part's test classes and balances the
  parts by the slowest classes' times; new test classes need no change there.
- `sample-tests` builds and plays the samples, and runs the project debug-adapter scripts, the packaged-tool checks and
  the extension's grammar tests.
- `debug-adapter-tests` runs the other debug-adapter scripts.
- `editor-tests` runs the extension's language-server and editor tests in a downloaded, pinned VS Code.

The required `build-and-test` check passes only when all but the editor job succeed. The last three jobs build only the
debug host and its project dependencies, not the full solution.

To build and test locally:

```powershell
dotnet build Retrocore.slnx -c Release
dotnet test Retrocore.slnx -c Release --no-build

# Assemble the IIe ca65 sample with the in-repo host (or run .\tools\Build-IIeSample.ps1 with cc65)
New-Item -ItemType Directory -Path artifacts\iie-sample -Force | Out-Null
dotnet artifacts\AnyCPU\Release\Retrocore.Debug\net11.0\Retrocore.Debug.dll --assemble sample\iie\main.s artifacts\iie-sample\main.bin --dialect ca65 --config sample\iie\link.cfg

# Build every target of the multi-machine adventure sample (apple2-prodos's disk needs ProDOS 2.4.3, not the SDK's)
dotnet artifacts\AnyCPU\Release\Retrocore.Debug\net11.0\Retrocore.Debug.dll build --all --allow-missing-media --project sample\adventure

# Debug-adapter integration scripts run in CI (need nothing external)
node tools/Test-Trs80Dap.mjs
node tools/Test-Trs80Model3Dap.mjs
node tools/Test-Apple1Dap.mjs
node tools/Test-Apple1BasicDap.mjs
node tools/Test-PetDap.mjs
node tools/Test-PetBasicDap.mjs
node tools/Test-Vic20Dap.mjs
node tools/Test-Vic20BasicDap.mjs
node tools/Test-C64Dap.mjs
node tools/Test-C64BasicDap.mjs
node tools/Test-IntegerBasicDap.mjs
node tools/Test-Breakpoints.mjs
node tools/Test-InterruptHitsDap.mjs
node tools/Test-Memory.mjs
node tools/Test-IIeDap.mjs
node tools/Test-IIPlusDap.mjs
node tools/Test-Apple3Dap.mjs
node tools/Test-BlockMediaDap.mjs
node tools/Test-SoftCardDap.mjs
node tools/Test-SoftCard3Dap.mjs
node tools/Test-BusinessBasicDap.mjs
node tools/Test-CocoDap.mjs
node tools/Test-BbcDap.mjs
node tools/Test-AltairDap.mjs
node tools/Test-ImsaiDap.mjs
node tools/Test-Osi400Dap.mjs
node tools/Test-Trs80Model100Dap.mjs
node tools/Test-Trs80Model100BasicDap.mjs
node tools/Test-AtariDap.mjs
node tools/Test-AdventureDap.mjs
node tools/Test-ProjectDap.mjs
node tools/Test-NewProjectDap.mjs
node tools/Test-OffMachine.mjs
node tools/Test-FreshClone.mjs

# Additional local debug-adapter scripts (need nothing external)
node tools/Test-CycleEvents.mjs
node tools/Test-RecoveryDap.mjs

# VS Code extension grammar, language-server, and full editor + debugger suites
npm --prefix extension ci
npm --prefix extension run compile
npm --prefix extension run test:grammar
npm --prefix extension run test:language
npm --prefix extension test
```

For a cold SDK index benchmark, build `tests\Retrocore.Perf` in Release, then launch
`artifacts\AnyCPU\Release\Retrocore.Perf\net11.0\Retrocore.Perf.exe --sdk-index-cold` once per sample. Unlike the warm
BenchmarkDotNet case, this measures the complete index, including root discovery, in a fresh process.
Use `node tools\Measure-LanguageServer.mjs <server DLL> <SDK ROM directory>` to measure time to first diagnostics
and edit latency both during and after indexing in a fresh language server. Like the extension, it defaults
`DOTNET_TC_CallCountingDelayMs` to `0` for the server child and honors an explicit value in the environment.

Additional debug-adapter scripts exercise optional external media when present, such as `node tools/Test-IIDap.mjs`
(`RETROCORE_II_ROMS` and `RETROCORE_IIPLUS_ROMS`), `node tools/Test-KayproDap.mjs` (boots CP/M and MBASIC when `RETROCORE_KAYPRO` is set),
`node tools/Test-ProDosBasicDap.mjs` (uses ProDOS 2.4.3 from `tools\Fetch-M1Dependencies.ps1`),
`node tools/Test-PascalDap.mjs`, and `node tools/Test-PSystemDap.mjs` (the TI-99/4A's P-Code card, with
`RETROCORE_TI99_ROMS` or the SDK's build).

`tools\Publish-LocalFeed.ps1` packs the `retrocore` tool into a folder feed on this machine and adds it as a NuGet
source of the user, so SDK projects in other repositories restore this build of it with a plain `dotnet tool restore`;
`-Extension` also installs the extension to match, and `-Update <repository>` pins the packed version there, which a
project made by another build of the tool needs.

For working on the VS Code extension itself, `tools\Install-Extension.ps1` packages and installs a VSIX, and
`tools\Start-SelfHost.ps1` launches the in-repo extension in an isolated VS Code profile
([extension guide](VSCode.md#installing-and-self-hosting)).

Test coverage spans:

- **CPUs** against reference suites: Tom Harte's SingleStepTests (per-cycle / per-T-state bus activity), Klaus
  Dormann's 6502 functional tests, ZEXALL (all 67 exerciser groups are individual test cases; the command-line
  suite queues them early to overlap the longest groups with other tests; ZEXDOC is optional), also run under the
  SoftCard's CP/M (its short groups; the rest are optional), FUSE Z80 tests,
  Motorola 6809 tests, Intel 8080/8085 exercisers, and test286.asm for the 80286;
- **Machines** against their ROMs, Apple2TS (for IIe ProDOS boot and double hi-res video), and MAME oracles (for the
  Model I, Model III, Apple III, Color Computer, PET and 4040/2040 drives, VIC-20 and 1540/1541 drives, 64, BBC Micro,
  Atari, and SoftCard);
- **SDK ROM, DOS, and SOS sources** pinned byte for byte by SHA-256 and compared against chip or disk dumps when
  present;
- **BASIC and Pascal** against lines tokenized by the real ROMs, programs on Apple's DOS 3.3 System Master, Business
  BASIC modules, and Apple Pascal code files;
- **Assembler front ends** differentially against `ca65`/`ld65`, Merlin 32, and original Microsoft 6502 BASIC builds.

[`tests/Retrocore.Aot.Tests`](../tests/Retrocore.Aot.Tests) verifies CPU, assembler, disassembler, and machine
execution under Native AOT, and [`tests/Retrocore.Perf`](../tests/Retrocore.Perf) holds BenchmarkDotNet benchmarks.

### W65C816 encoding contract

The [native tooling](NativeAssembly.md#w65c816-tooling) is available in the runtime
CPU catalog, CLI and language server. [`W65C816AssemblerTests`](../tests/Retrocore.Tests/W65C816AssemblerTests.cs)
checks encoding and layout. Internal callers can use [banked load ranges](NativeAssembly.md#layout-and-sections);
the public assembler and raw-file output still require linear loads. W65C816 is not a
build-time ROM generator's CPU; a launch or a project for the [Apple IIgs](AppleIIgs.md) runs it.

The operand forms declare their bank sources according to the
[W65C816S data sheet](https://www.westerndesigncenter.com/wdc/documentation/w65c816s.pdf)
(§3, Table 5-4, and §6.3.2.4). The tests distinguish the following rules:

| Encoded operand | Unqualified value | Bank-qualified value |
| --- | --- | --- |
| PBR word or relative target | A 16-bit offset in the instruction's program bank. Relative displacements count from the end of the instruction within that bank. | Must name the same program bank; `a:` does not override the bank check. |
| Zero-bank indirect word | A 16-bit pointer in bank zero. | Must name bank zero. |
| DBR word | A 16-bit offset in the runtime data bank. | Use a long form where available, or choose `a:` (also `!` or `.w`) to encode the low word. The caller must establish DBR. There is no long Y-indexed form. |
| Direct-page or stack-relative byte | An unsigned encoded offset, not a static address. | Rejected implicitly. `z:` allows a byte-sized value on direct-page forms, including indirect ones, not on stack-relative forms. |
| Encoded long | A zero-extended value or a complete 24-bit operand. | The complete 24-bit operand. `l:` selects this width only if the mnemonic and syntax support it. |

`$` and `0x` hexadecimal literals with up to four digits are scalars; five or more digits qualify a bus
address, even with leading zeroes. A value larger than a 16-bit offset must also satisfy the operand's bank
rule, regardless of spelling. A label or `*` keeps its defining CPU's address arithmetic through an equate,
a variable version, or a linker alias. Adding a scalar to a location (in either order), or subtracting one,
preserves a bank-local location's bank; a linear location or a qualified literal instead advances linearly.
Subtracting two addresses, extracting a byte, and other arithmetic apart from unary `+` produce scalars.
Linker and section placement coordinates, including ld65's `%S` start address, are linear; lengths and file
offsets are scalars.

`JSR` stays a near call with the two-byte `RTS` frame in either layout policy. `JSL` always uses the
three-byte `RTL` frame, even for a same-bank callee. A near call or jump cannot silently become `JSL` or
`JML`. The encoder uses `.a8`/`.a16` and `.i8`/`.i16` to size immediates, rejecting an unknown width
instead of guessing from the operand or CPU instructions. `MVN` and `MVP` take source and destination bank
expressions in source order but encode the destination byte first.

## Frameworks, Native AOT and PGO

Runtime libraries target `.NET 10` and `.NET 11`; applications, tools, and tests target `.NET 11` only. All projects
use C# 15, with the build-only Roslyn source generator kept on `.NET Standard 2.0`.

Release Native AOT publishing favors speed over size. Native x64 binaries require an `x86-64-v3` (AVX2-class) CPU;
ARM64 keeps its own instruction baseline. Set `IlcInstructionSet` explicitly when publishing for a different CPU
baseline. On Windows, Native AOT publish requires Visual Studio's C++ build tools and the Visual Studio Installer
folder on `PATH` for `vswhere`.

`Retrocore.Debug` uses no reflection and publishes ahead of time to a single native executable that starts in about a
quarter of the time:

```powershell
dotnet publish src\Retrocore.Debug -c Release -r win-x64 -p:RetrocoreAot=true -o artifacts\aot
$env:RETROCORE_DAP_HOST = "$PWD\artifacts\aot\Retrocore.Debug.exe"; node tools/Test-Trs80Dap.mjs
```

`Retrocore.Desktop` runs from the repository with the JIT compiler, and publishes ahead of time by default:

```powershell
dotnet run --project src\Retrocore.Desktop -c Release
dotnet publish src\Retrocore.Desktop -c Release -r win-x64 -o artifacts\desktop
```

[`desktop.yml`](../.github/workflows/desktop.yml), started by hand, builds that on GitHub into a zip and an
[installer](Desktop.md#updates) that need no .NET installed, with the [LaunchBox plugin](Desktop.md#launchbox), for
Linux into an AppImage, and for macOS into an installer. It publishes them as a release only when told to.
[`Pack-Desktop.ps1`](../tools/Pack-Desktop.ps1) makes the installer or the AppImage of a published folder, there or
here; a Mac's installer needs a Mac.

The app, the VS Code extension and the `retrocore` tool have one version number, in the [`VERSION`](../VERSION) file. A
release's tag is `v` and that number, on the commit it was built from. Raise the number after each release, as previews
rank below the release of their number. `extension/package.json`, `extension/package-lock.json` and the tool that
`sample/adventure/.config/dotnet-tools.json` pins (with `-dev`) repeat it, and an extension test checks that they agree.
The app's About card and `retrocore --version` add the commit, as in `0.1.0 (90dfa60)`, and a crash report has the full
commit.

A release, step by step:

1. `gh workflow run desktop.yml -f publish=true` builds it all from main and makes the GitHub release.
2. `gh workflow run stores.yml -f nuget=true -f marketplace=true` sends the release's `retrocore` tool to NuGet.org, and
   its extension to the VS Code Marketplace once the tool is there. A version sent to a store can't be replaced or its
   number used again.
3. `gh workflow run site.yml` puts the release's pages on the [web site](site/README.md).
4. Raise `VERSION` and what repeats it.

To fix the latest release without what main has since added:

1. Make the branch `release/0.2` from the tag `v0.2.0`, for 0.2's fixes, unless an earlier fix made it. Bring over each
   fix from main with `git cherry-pick`, and raise `VERSION` and what repeats it there, to 0.2.1.
2. Take main's workflows too, with `git checkout --no-overlay origin/main -- .github/workflows`, and commit them:
   GitHub doesn't let a workflow tag a commit whose workflows aren't main's. Push the branch.
3. `gh workflow run ci.yml --ref release/0.2` tests it, as a push does only on main.
4. `gh workflow run desktop.yml --ref release/0.2 -f publish=true` makes the GitHub release.
5. Send it to the stores and update the web site as above. Both run on main, and take the latest release.

Once a newer version is released, an older one can't be, because the latest release is what installed copies update to.

[`stores.yml`](../.github/workflows/stores.yml) keeps no password or key. Each store trusts it by a policy, made once:

- **GitHub**: in the repository's settings, an environment `stores`, with its variable `NUGET_USER`, the name of the
  NuGet.org account (not its email address). Allow it for the branch `main` only. With a required reviewer, a run waits
  for that person before it sends anything.
- **NuGet.org**: under the account's name, **Trusted Publishing**, a policy with the repository's owner, `JeremyKuhne`,
  its name, `Retrocore`, the workflow file `stores.yml` and the environment `stores`.
- **The Marketplace**: at [Manage](https://marketplace.visualstudio.com/manage), the publisher `KlutzyNinja`, which
  `extension/package.json` names, and under its **Trusted Publishing** a policy with the same four values.

The Windows x64 Desktop AOT publish consumes its checked-in instrumented profile of the IIe, the 64 and the other
machines ([`Apple2-win-x64-net11.mibc`](../src/Retrocore.Desktop/Profiles/Apple2-win-x64-net11.mibc)). Set
`-p:RetrocorePgoProfile=` to measure or publish without it, or set that property to an absolute `.mibc` path to use a
different profile. Other runtime identifiers do not implicitly consume this Windows profile. To refresh it after changes
to hot code (Windows, .NET 11, PowerShell 7.6 or later, Git, and `dotnet-trace` required):

```powershell
.\tools\Build-PgoTool.ps1
.\tools\Update-DesktopPgoCorpus.ps1 -PgoTool .\artifacts\pgo-tool\bin\dotnet-pgo.exe -OutputDirectory .\artifacts\pgo-training-new
```

The converter is built from pinned official runtime sources. Training generates fresh SDK DOS disks for the IIe's
math/string, graphics, active stereo Mockingboard and active Disk II workloads, and assembles the 64's workload
([`tools\PgoWorkloads\C64\Training.asm`](../tools/PgoWorkloads/C64/Training.asm), a cartridge with a disk it loads),
adds the other machines but the CoCo 3, TI-99/4A, IMSAI, Macintosh, Dragon, Atari ST, MSXes, ZX Spectrums, ZX81s, Jupiter Ace, Amstrad CPCs, IBM PCs, PCjr and Tandy 1000 idling as launched, runs the
JIT application with instrumented PGO, and validates nonempty edge/block counts before replacing the profile. The 64 and the
1541 use [the ROM library](Roms.md)'s ROMs, as their launches do; the 64's disk step
needs PowerShell 7.6 or later. The adjacent JSON records provenance. `tools\Update-DesktopPgo.ps1` can also train one
custom disk, or any launch configuration, independently. Recheck normal-speed behavior before accepting a refreshed
profile; training throughput alone is not the acceptance test, and check that every machine starts and runs as fast as
before: the machines share code, so training one can slow another.

## External files

Copyrighted ROM dumps, disk images, and third-party test corpora are never committed to this repository. Tests and
scripts look for them via environment variables or under `%USERPROFILE%\Retrocore`. Where a machine's ROM has an SDK
source, a test that runs the ROM takes the SDK's byte-identical build when the dump is missing, so it still runs; only
tests of the dumps themselves need the dumps, and oracles need MAME (whose own sets they read; the machine they compare
with may run on the SDK's build). Any test missing another external input reports
**inconclusive** rather than failing.

Disks, tapes and cartridges are in a library of their own, `Test Media` in `<cache>` (`<media>` below), an
[archive](Devices.md#archives), so no machine writes to the images that tests compare byte for byte. The tests read
them there ([`TestMedia.cs`](../tests/Retrocore.Tests/TestMedia.cs)), as do the scripts
([`TestMedia.mjs`](../tools/TestMedia.mjs)), or in the folder a variable names. ROM dumps, processor tests, MAME and
what the `Fetch-*.ps1` scripts download are in `<cache>`. `retrocore library create "$HOME\Retrocore\Test Media"` makes
the library.

This folder lives outside `AppData` on purpose: packaged Windows apps virtualize `%LOCALAPPDATA%` into a private
`AppData\Local\Packages\...\LocalCache` folder, so files written by shells they launch are invisible to Explorer, VS
Code, and normal terminals.

| Variable | Holds |
| --- | --- |
| `RETROCORE_CACHE` | Base folder for cached external files (default `%USERPROFILE%\Retrocore`, shown as `<cache>` below). |
| `RETROCORE_IIE_ROMS` | Apple IIe CD, EF, and video ROM dumps (default `<cache>\apple2-roms\APPLE IIe`). The debug host looks there only when a launch's `roms` is `auto` or `dumps`, and otherwise uses [the ROM library](Roms.md); required by the IIe chip/oracle tests; `extension`'s full `npm test` uses the ROM library. |
| `RETROCORE_IIC_ROMS` | MAME's Apple IIc sets, `apple2c`, `apple2c0`, `apple2c3` and `apple2c4`, and the IIc Plus's `apple2cp`, each unzipped in its folder (default `<cache>\apple2c-roms\extract` for the debug host; the plans repository's `RetroCore/assets/apple2c-roms/extract`). Optional for debugging, which otherwise builds from the SDK (`roms` chooses), and for the tests that run a IIc, which do too. |
| `RETROCORE_IIC_DISKS` | Apple's service diagnostics and System Utilities for the IIc and IIc Plus (the plans repository's `RetroCore/assets/apple2c-disks`), for its tests. |
| `RETROCORE_IIPLUS_ROMS`, `RETROCORE_II_ROMS` | Apple II Plus and Apple II 2716 chip dumps (defaults `<cache>\apple2-roms\APPLE II+` and `<cache>\apple2-roms\APPLE II`, where the debug host also looks); optional for debugging, which otherwise builds from the SDK (`roms` chooses). |
| `RETROCORE_DISKII_ROMS` | Disk II P5/P6 chip dumps under their `apple2.org.za` names (default `<cache>\disk2-roms`). |
| `RETROCORE_SUPERDRIVE_ROMS`, `RETROCORE_MOUSE_ROMS` | Apple II 3.5 Disk Controller EPROM and AppleMouse II EPROM dumps for source comparison tests (defaults `<cache>\superdrive-roms` and `<cache>\mouse-roms`). |
| `RETROCORE_SOFTCARD_DISKS`, `RETROCORE_SOFTCARD3` | SoftCard CP/M disks for the Apple II (default `<media>\softcard-disks`), and SoftCard /// CP/M Master disk and `softcard3.rom` for the Apple III (defaults `<media>\softcard3`, and `<cache>\softcard3\extract` for the ROM). |
| `RETROCORE_APPLE1_ROMS` | Apple-1 Monitor, ACI, and BASIC dumps, `wozmon.bin`, `aci.bin`, and `basic.bin` (default `<cache>\apple1-roms`, where the debug host also looks); optional for the ROM source checks and for debugging, whose ROMs are built from the SDK's sources without them (`roms` chooses). |
| `RETROCORE_APPLE3_ROMS` | MAME's `apple3` set unzipped (default `<cache>\apple3-roms\mame\apple3`, where the debug host also looks); optional for debugging, whose boot ROM is built from the SDK's sources without it (`roms` chooses). |
| `RETROCORE_APPLE3_DISKS`, `RETROCORE_APPLE3_UTILITIES`, `RETROCORE_APPLE3_BUSINESS_BASIC` | SOS 1.3 disk images for the Apple III tests and `Test-Apple3Dap.mjs` (defaults `<media>\apple3-disks`, `Apple3SOS1.3SysUtils.dsk`, and `Apple3BusBasic1.23.dsk`). |
| `RETROCORE_TRS80_ROMS` | TRS-80 ROM dumps under MAME's names (default `<cache>\trs80-roms\extract`; the debug host looks there only when a launch's `roms` is `auto` or `dumps` or its `bootRom` names a dump, and otherwise uses [the ROM library](Roms.md)); optional for every TRS-80 Model I/III/4/4P/II, whose ROMs are built from the SDK's sources without them (`roms` chooses). |
| `RETROCORE_TRS80_DOS` | A NEWDOS/80 JV1 disk image for `tools\Test-Trs80Dap.mjs` (default `<media>\trs80-disks\NEWDOS_80sssd_jv1.DSK`). |
| `RETROCORE_SOL_ROMS` | Sol-20 and Sol-10 personality module ROM dumps (`solos.bin` or `4.1_s3.bin`, `consol.bin`, `bootload.bin`, `dpmon.bin`, and optional `6574.bin`/`6575.bin`; default `<cache>\sol-roms`; the debug host looks there only when a launch's `roms` is `auto` or `dumps`, `rom` names a dump or `personality` is a module other than SOLOS, and otherwise uses [the ROM library](Roms.md)). Optional for SOLOS, which builds from `Solos.asm` without dumps (`roms` chooses); `consol.bin`, `bootload.bin`, and `dpmon.bin` require dumps. |
| `RETROCORE_TRS80M100_ROMS` | Model 100 and Tandy 102 ROMs (`m100rom.m12` and `m102rom.m12`, or `m100.bin` and `t102.bin`; default `<cache>\trs80m100-roms`; the debug host looks there only when a launch's `roms` is `auto` or `dumps` or its `rom` names a dump, and otherwise uses [the ROM library](Roms.md)); optional, as the ROM is built from the SDK's source without them (`roms` chooses); the ROM's source tests need them only to name a first difference. |
| `RETROCORE_COCO_ROMS` | Color Computer ROM dumps under MAME's names (default `<cache>\coco-roms\extract`, where the debug host also looks); optional for debugging, whose ROMs are built from the SDK's sources without them (`roms` chooses). |
| `RETROCORE_COCO_CLONE_ROMS` | MAME's `cp400`, `mx1600`, `lzcolor64`, `cd6809`, `ms1600` and `msm3` sets unzipped, each in its folder, or one in the folder itself, with `cp450_fdc` and `cd6809_fdc` for their disk controllers (default `<cache>\coco-clone-roms\extract`, where the debug host also looks). Optional: without them the SDK's sources build the ROMs (`roms` chooses). |
| `RETROCORE_DRAGON_ROMS` | MAME's `dragon32`, `dragon64`, `tanodr64`, `dragon200` and `dragon200e` sets unzipped, each in its folder, or one in the folder itself (default `<cache>\dragon-roms\extract`, where the debug host also looks). Optional: without them the SDK's sources build the ROMs (`roms` chooses), and `dragon_fdc`'s DragonDOS and `sdtandy_fdc`'s SuperDOS. |
| `RETROCORE_BBC_ROMS` | BBC Micro ROM dumps: MAME's `bbcb` set unzipped (default `<cache>\bbc-roms\extract\bbcb` for tests; only when a launch's `roms` is `auto` or `dumps`, the debug host looks in `<cache>\bbc-roms\extract` and its `bbcb`, `bbc_acorn8271` and `saa5050` folders); optional for the BBC Micro, whose ROMs are built from the SDK's sources without them (`roms` chooses). |
| `RETROCORE_PET_ROMS` | MAME's `pet2001`, `pet2001n`, `pet4016`, `pet4032b`, `c4040`, and `c2040` sets unzipped, each in its folder (default `<cache>\pet-roms\extract`, where the debug host also looks); optional for PET machines themselves, whose ROMs are built from the SDK's sources without them (`roms` chooses), while the 4040 and 2040 drives use `c4040` and `c2040`. |
| `RETROCORE_VIC20_ROMS` | MAME's `vic20`, `vic20p`, `c1541`, and `c1540` sets unzipped, each in its folder (default `<cache>\vic20-roms\extract`). The debug host looks there only when a launch's `roms` is `auto`, `sdk` (for the drives) or `dumps` or it has a `driveRomDirectory` without the drive's ROMs, and otherwise uses [the ROM library](Roms.md); needed by the comparisons with the dumps. |
| `RETROCORE_C64_ROMS` | MAME's `c64` set unzipped as `c64` (default `<cache>\c64-roms\extract`). The debug host looks there only when a launch's `roms` is `auto`, `sdk` (for the drives) or `dumps` or it has a `driveRomDirectory` without the drive's ROMs, and otherwise uses [the ROM library](Roms.md); needed by the comparisons with the dumps. The 64's machine tests take the SDK's build without them, and its DAP scripts use the ROM library. |
| `RETROCORE_C128_ROMS` | MAME's `c128` set unzipped as `c128` (default `<cache>\c128-roms\extract`; the plans repository's `RetroCore/assets/c128-roms/extract`), for the 128's machine tests, which without it run on the SDK's byte-identical build of the chips. The debug host looks there only when a launch's `roms` is `auto`, `sdk` (for the drives) or `dumps` or it has a `driveRomDirectory` without the drive's ROMs, and otherwise uses [the ROM library](Roms.md); with MAME, `C128OracleTests` also needs MAME's `c128.zip` in the `mame` folder beside it. |
| `RETROCORE_VICE_T64` | Folder with `autostart-{pet,vic20,c64}-none.t64` and the matching `.prg` files from [VICE's autostart tests](https://github.com/libsidplayfp/VICE-testprogs/tree/e7aa2aab2e5ac4208fcd53acd4bb237902149e4f/testbench/autostart) (default `<media>\vice-t64`). The tests check each file's pinned Git blob ID, then load the tape through the machine's kernal and compare memory with the PRG. |
| `RETROCORE_ATARI_ROMS` | MAME's `a800` set unzipped (default `<cache>\atari8-roms\extract\a800` for tests; the debug host looks in `<cache>\atari8-roms\extract` and its `a800` or `a800pal` folder), with the drives' firmware in `atari810` and `atari1050` folders beside it (a PAL launch finds `a800pal` beside it, or takes the folder holding `a800` and `a800pal`); an XL or XE takes `a1200xl`, `a600xl`, `a800xl`, `a65xe`, `a130xe` or `a800xe` there; optional for the Atari, whose ROMs are built from the SDK's sources without them (`roms` chooses). |
| `RETROCORE_ATARIST_DISKS` | The Atari ST's disks (the plans repository's `RetroCore/assets/atarist-disks`; default `<media>\atarist-disks`): `hard-disk-ahdi-4.02.img.gz`, a hard disk with Atari's driver, for `StHardDiskPortTests`, and `ahdi-4.02.st`, Atari's Hard Disk Utilities floppy, for `StMachineTests`, with `RETROCORE_ATARIST_ROMS`. |
| `RETROCORE_ATARIST_ROMS` | MAME's Atari ST sets unzipped, each in its folder, of which the tests use `st` (`tos099.bin`, `tos100.bin`, `tos102.bin`, `tos104.bin` and the keyboard's `keyboard.u1`), `ste` (`tos106.bin`, `tos162.bin` and `keyboard.u1`) and `megaste` (`tos206.bin`, TOS 2.05's two chips and `keyboard.u1`; the plans repository's `RetroCore/assets/atarist-roms/extract`; default `<cache>\atarist-roms\extract`, where the debug host also looks), for the debugger's launch and the runs of TOS (the SDK's build, as is the boot ROM, without dumps) in `StMachineTests`, `MegaSteTests`, `StHardDiskPortTests`, `StProgramTests` and `StDebugTargetTests` and of the keyboard's firmware in `StKeyboardTests`; with MAME, `Hd6301OracleTests` also needs MAME's `mame` folder of zips beside it. |
| `RETROCORE_ALTAIR_BASIC`, `RETROCORE_ALTAIR_DISK` | SIMH Altair BASIC memory/tape images and 8-inch CP/M, Disk BASIC, and Altair DOS disks, Minidisks of CP/M, Minidisk BASIC and Altair DOS (`minidisk-*.dsk`, as `AltairMinidiskTests` names them), North Star's disks, and PROM dumps for Altair tests and `Test-AltairDap.mjs` (defaults `<media>\altair-basic` and `<media>\altair-disk`, and `<cache>\altair-disk` for the PROM dumps). |
| `RETROCORE_ALTAIR_ROMS` | The Altair's PROM dumps, `dbl.bin`, `mdbl.bin`, `dbl33.bin`, `mbl.bin` and `hdbl.bin`, and North Star's, `mds-a-boot.bin` (default `<cache>\altair-disk`; the debug host looks there only when a launch's `roms` is `auto` or `dumps`, and otherwise uses [the ROM library](Roms.md)); optional for the Altair, whose PROMs are built from the SDK's sources without them (`roms` chooses), and for `AltairDiskTests` and `AltairPromSourceTests`, which compare the sources with them there or in `RETROCORE_ALTAIR_DISK`. |
| `RETROCORE_IMSAI_ROMS` | IMSAI's SCS-1 and 4K, 8K and 9K BASIC as Intel hex, `scs1.hex`, `basic4k.hex`, `basic8k.hex` and `basic9k.hex` (the 8K's source assembled with `LARGE` on) (default `<cache>\imsai-roms`; the plans repository's `RetroCore/assets/imsai-roms`); without them `ImsaiSoftwareTests` runs the SDK's builds. With the second EPROM of the FIF's firmware, `fif-rev3-0400.bin`, `ImsaiFirmwareSourceTests` compares the source with it, and `ImsaiVioSourceTests` the VIO-C's with IMSAI's assembly of it, `viofm1.hex`. |
| `RETROCORE_IMSAI_DISKS` | CP/M and IMDOS disks for the IMSAI, `imsai-cpm13.dsk`, `imdos202.dsk`, `imdos205r0-1.dsk`, `um-cpm13.dsk` and `cpm22.dsk` (default `<media>\imsai-disks`; the plans repository's `RetroCore/assets/imsai-disks`); needed by `ImsaiDiskSoftwareTests`. |
| `RETROCORE_OSI_ROMS` | The Model 400's PROM images, `65A_FE00.bin`, `65V_FE00.bin`, `65V_mod2_FE00.bin`, `65A_boot_FF00.bin` and `68A2.bin` (default the external test data's `osi-roms`): `OsiRomSourceTests` compare the sources' builds with all five, and the debug host, when a launch's `roms` is text, fits `65A_FE00.bin`, `65A_boot_FF00.bin` and `68A2.bin` in place of the SDK's builds (the 65V images are for the tests only); optional. |
| `RETROCORE_IIGS_ROMS` | MAME's Apple IIgs sets unzipped, each in its folder (default `<cache>\apple2gs-roms\extract`), which is also MAME's ROM path: the tests run every ROM from the SDK's source without them; `apple2gsr1`'s ROM 01 for the oracle test (`Apple2gsOracleTests`, with MAME). |
| `RETROCORE_IIGS_DISKS` | The Apple IIgs's system disks (the plans repository's `RetroCore/assets/apple2gs-disks`; default `<media>\apple2gs-disks`): `system-1.0.2mg`, `system-3.2.2mg`, `system-6.0.1.2mg` and `prodos-2.4.dsk`, for `Apple2gsSystemDiskTests`. |
| `RETROCORE_IIGS_SELF_TEST` | Set to any value to run the Apple IIgs ROM's self-test (`Apple2gsSelfTestTests.SelfTestPasses`) on ROM 00, 01 and 03, about a minute. |
| `RETROCORE_LISA_ROMS` | MAME's `lisavideo` and `macxlvideo` sets unzipped, each in its folder (default `<cache>\lisa-roms\extract`), for the Macintosh XL's video test; with MAME, `lisa2` and `lisa2fdc` too, for the COP and floppy disk controller oracle tests; `lisa2`, `lisa2fdc` and `lisavideo` for `LisaDebugTargetTests`' launch from Apple's ROMs and the comparisons with the dumps; with MAME, `lisa2` and `lisa2fdc` for the boot ROM oracle test. The boot ROM runs (`LisaMachineTests`), the floppy disk reads (`RETROCORE_LISA_DISKS`) and the Lisa's video test take the SDK's byte-identical builds without the sets. |
| `RETROCORE_LISA_DISKS` | The TOSEC Apple Lisa set's DiskCopy 4.2 images (`*.image`), for `LisaFloppyDiskTests`, which read them through the Lisa 2's floppy disk controller and compare the sectors, and `LisaMachineTests`, which boots LisaTest and the Office System; a `macworks` folder beside it (the plans repository's `assets/lisa-disks/macworks`) has the MacWorks images that `LisaMachineTests` and `MacDrivesTests` start the Finder with. |
| `RETROCORE_TI99_ROMS` | MAME's `ti99_4a`, `ti99_4qi`, `ti99_4`, `ti99_fdc`, `ti99_rs232`, `ti99_speech`, `ti99_pcode`, `ti99_ccdcc`, `ti99_ccfdc`, `ti99_ddcc1` and `ti99_hfdc` sets unzipped, each in its folder (default `<cache>\ti99-roms\extract`; the debug host looks there only when a launch's `roms` is `auto` or `dumps`, and otherwise uses [the ROM library](Roms.md); the plans repository's `RetroCore/assets/ti99-roms/extract`): the SDK builds the console's, the disk controllers', the RS232 card's, the P-Code card's and the Speech Synthesizer's without them, also for `Ti99RomTests`. |
| `RETROCORE_MAC_ROMS` | MAME's `mac128k`, `mac512k`, `mac512ke`, `macplus`, `macse`, `macsefd` and `macclasc` sets unzipped, each in its folder (the plans repository's `RetroCore/assets/mac-roms/extract`; default `<cache>\mac-roms\extract`), which is also MAME's ROM path: for the debugger's launch and the runs of Apple's ROMs (`MacintoshMachineTests`, `MacDebugTargetTests`, `MacPlusRomSourceTests`, `MacScsiDriverSourceTests`, `Mac64KRomSourceTests`, and with the MacWorks images `MacDrivesTests`), and `mac128k` for the run with the keyboard and mouse (`MacintoshMachineInterfaceTests`) and the oracle test (`MacOracleTests`, with MAME); `mac512ke` and `macplus` for `MacPlusTests`, where the SDK's own build of the Plus's ROM is taken without them, as that of the 128K's and 512K's is elsewhere, and `macse` for `MacSeRomSourceTests`, `MacSETests`, `AdbTransceiverTests`, the hard disk test of `MacPlusTests` and the SE's runs in `MacDebugTargetTests`, which without it take the SDK's build of its ROM and firmware; and `macsefd` for `MacSEFdhdTests` in the same way, and for `MacSeRomSourceTests` too; and `macclasc` for `MacClassicTests` in the same way, but for the start from the disk in its ROM, which the SDK's build doesn't have, and the comparison of that build with it, and for `MacSeRomSourceTests`. |
| `RETROCORE_MAC_DISKS` | The Macintosh's System disks (the plans repository's `RetroCore/assets/mac-disks`; default `<media>\mac-disks`): `system-1.1.img`, `system-tools-2.0.img`, `system-6.0.8-system-tools.img` and `system-6.0.8-utilities-1.img`, for `MacPlusTests`, `MacPlusRomSourceTests`, `MacSeRomSourceTests`, `MacScsiDriverSourceTests`, `MacSETests` and `MacintoshMachineInterfaceTests`, with `RETROCORE_MAC_ROMS`; `system-1.1.img`, `system-tools-2.0.img`, `system-6.0.8-system-tools.img` and `system-6.0.8-utilities-2.img` for `MacVolumeChangeTests`, which changes them, and with `RETROCORE_MAC_ROMS` starts a Macintosh from the first three; seven of its images for `MacVolumeTests`, which reads their files; and `system-6.0.8-1440k.img` for `MacSEFdhdTests`; and that and `system-6.0.8-system-tools.img` for `MacClassicTests`. |
| `RETROCORE_COLECO_ROMS` | MAME's Coleco sets unzipped, each in its folder (the plans repository's `RetroCore/assets/coleco-roms/extract`), which is also MAME's ROM path: `coleco`'s OS7 for the ColecoVision oracle tests (`ColecoVisionOracleTests`, with MAME) and the source's dump comparisons (`ColecoRomSourceTests`, which also need `adam`, `adam_kb`, `adam_prn`, `adam_ddp` and `adam_fdc`, and `adam_kb` for its debugger test), and `adam` and `adam_kb` for the Adam's oracle tests (`AdamOracleTests`, with MAME, with `adam_ddp` for `SmartBasicLoadsAsMame` and `adam_fdc` for `CpmBootsAsMame`, which also need `RETROCORE_COLECO_MEDIA`) and `AdamDebugTargetTests.LaunchTakesMamesDumps`. The Adam's other tests (`AdamTests`, `AdamPrinterTests`, `AdamDataPackSaveTests` and `AdamDiskTests`, the last two with `RETROCORE_COLECO_MEDIA`) take the dumps where all they use are there, and otherwise the SDK's build. |
| `RETROCORE_COLECO_MEDIA` | MAME's Coleco software lists unzipped by list (the plans repository's `RetroCore/assets/coleco-media/extract`), for the cartridge oracle tests, the Adam's Data Pack and disk tests (`adam_cass`'s SmartBASIC, `adam_flop`'s CP/M 2.2), and `ColecoRomSourceTests.SmartBasicSourceMatchesTheDataPack`, which compares SmartBASIC's source with the program on its tape. |
| `RETROCORE_IBMPC_ROMS` | The IBM PC's, PC XT's and PC AT's ROM dumps under MAME's names, each set in its folder (the plans repository's `RetroCore/assets/ibmpc-roms/extract`): `ibm5150`'s and `ibm5160`'s BIOS and BASIC, `ibm_xebec`'s BIOSes of the XT's fixed disk adapter, `ibm5170`'s and `ibm5170a`'s BIOSes for the PC AT, `cga`'s character generator, `ega`'s BIOS and `ibm_vga`'s, for the debugger's launch with `roms` as text, as it otherwise uses [the ROM library](Roms.md), and the tests that start them (`PcMachineTests`, `PcXtMachineTests`, `PcDebugTargetTests`, `AtMachineTests`, `AtDebugTargetTests`) and the sources' comparison with the dumps (`PcRomSourceTests`). The tests take the SDK's build without them |
| `RETROCORE_ROLAND_ROMS` | The firmware and sounds of Roland's MT-32 and CM-32L, as [Mt32.md](Mt32.md#the-roms) names them (the plans repository's `RetroCore/assets/roland-roms/mame-versioned`; the launch's default is `<cache>\roland-roms`), for the debugger's launch and `Mpu401CardTests` |
| `RETROCORE_IBMPC_MEDIA` | Disks for the IBM PC, PC XT and PC AT (the plans repository's `RetroCore/assets/ibmpc-media`): PC DOS, the demo 8088 MPH and a mouse driver, for `PcMachineTests`, `PcXtMachineTests` and `AtMachineTests`, for `Tandy1000BootTests` the driver, and for the builds and tests of `msdos` projects |
| `RETROCORE_MSX_ROMS` | MAME's MSX sets unzipped, each in its folder (the plans repository's `RetroCore/assets/msx-roms/extract`), which is also MAME's ROM path: `svi728`'s BIOS and BASIC, for the debugger's launch when its `roms` is `auto` or `dumps` (as below; it otherwise uses [the ROM library](Roms.md)), the source's comparison with the dump (`MsxRomSourceTests`) and the oracle tests (`MsxOracleTests`, with MAME), while the tests that run them (`MsxRomTests`, `MsxDebugTargetTests`, `MsxDiskTests`, `MsxBasicDialectTests`, `MsxBasicEvaluatorTests`, `MsxBasicDebuggingTests`) take the SDK's build without it; and `fscf351`'s disk interface ROM, for the same comparison and a launch with disks, while the tests that run it take the SDK's build without it; and `nms8250`'s, `fsa1wx`'s and `fsa1st`'s, for a launch with those models, the comparison of their ROMs with the sources (`MsxRomSourceTests`, and `MsxDos2SourceTests` for the FS-A1ST's MSX-DOS2), `Msx2OracleTests`, `FsA1wxOracleTests` and the tests of the Panasonics' built-in programs in `FsA1wxRomTests` and `FsA1stRomTests`, while the others there, `Msx2RomTests` and those of `MsxBasicDebuggingTests` and `MsxDebugTargetTests` take the SDK's builds without them; and `yis503f`'s, `cx5mu`'s and `msx_cart_sfg05`'s, the CX5M's, for a launch with that model, their comparison with the sources and tests of `MsxOracleTests`, while `Cx5mRomTests` and a test of `MsxBasicDebuggingTests` take the SDK's builds without them |
| `RETROCORE_MSX_MEDIA` | MAME's MSX software lists by list, their sets zipped (the plans repository's `RetroCore/assets/msx-media/extract`), for the cartridge and disk oracle tests, `MsxDiskTests` (`msx1_flop`'s MSX-DOS), a tape that BASIC loads, and the programs on `msx1_cass`'s tapes (`MsxBasicDialectTests`) |
| `RETROCORE_PCJR_ROMS` | MAME's IBM PCjr set unzipped in its folder, `ibmpcjr` (the plans repository's `RetroCore/assets/pcjr-roms/extract`), for the debugger's launch, the tests that start it (`PcjrBootTests`, `PcjrDebugTargetTests`) and the source's comparison with the dumps (`PcRomSourceTests`). Without them the tests that start it take the SDK's build |
| `RETROCORE_PCJR_MEDIA` | The PCjr's cartridges and disks (the plans repository's `RetroCore/assets/pcjr-media`), for `PcjrBootTests`: Cartridge BASIC, Pitfall II and PC DOS 2.10 |
| `RETROCORE_TANDY1000_ROMS` | The Tandy 1000's and 1000 SX's ROMs, and their hard disk card's and VGA's (the plans repository's `RetroCore/assets/tandy1000-roms/extract`), for the debugger's launch, their boot tests and the sources' comparison with the dumps (`Tandy1000RomSourceTests`, and `PcRomSourceTests` for the card's). Without them the boot tests take the SDK's build |
| `RETROCORE_TANDY1000_MEDIA` | Images of their MS-DOS and GW-BASIC disks (the plans repository's `RetroCore/assets/tandy1000-media`), for the same tests, those that read MS-DOS disks, and the builds and tests of `msdos` projects |
| `RETROCORE_KAYPRO` | Kaypro dumps and disks for tests and `tools\Test-KayproDap.mjs`: `81-149c.rom`, `81-146a.bin`, `cpm22-rom149.img` (CP/M 2.2), and `MBasic.img`; the Kaypro 4's `81-232.rom` and `kaypro4-cpm22.img`; and a 1984 Kaypro 4's CP/M disk, `kaypro4-cpm22f.img` and `.imd` (defaults `<media>\kaypro` for the disks and `<cache>\kaypro` for the dumps). |
| `RETROCORE_KAYPRO_ROMS` | Kaypro II and 4 chip dumps for debugging in place of the SDK's builds (MAME's `kayproii` and `kayproiv` names, or the names above; default `<cache>\kaypro`; the debug host looks there only when a launch's `roms` is `auto` or `dumps` or its `rom` names a dump, and otherwise uses [the ROM library](Roms.md)); optional (`roms` chooses). |
| `RETROCORE_SPECTRUM_ROMS` | MAME's Spectrum sets unzipped, each in its folder (the plans repository's `RetroCore/assets/spectrum-roms/extract`), which is also MAME's ROM path: `spectrum`'s, `spec128`'s, `specpls2`'s, `specpl2a`'s and `specpls3`'s ROMs, for the oracle tests, and `spectrum_intf1`'s, the ZX Interface 1's, for the sources' comparison with the dumps (`SpectrumRomSourceTests`, `SpectrumInterface1RomSourceTests`) and the tests that run BASIC and the interface, which take the SDK's builds without it |
| `RETROCORE_SPECTRUM_MICRODRIVES` | TOSEC's Microdrive cartridges for the ZX Spectrum (`.mdr`, the plans repository's `RetroCore/assets/spectrum-media/extract/microdrive`; else the cache's `Test Media/spectrum-microdrives`), for the test that the Interface 1's ROM lists five of them |
| `RETROCORE_ZX81_ROMS` | MAME's `zx80`, `zx81`, `ts1000` and `ts1500` sets unzipped, each in its folder (the plans repository's `RetroCore/assets/zx81-roms/extract`), which is also MAME's ROM path, for the oracle tests, the source's comparison with the dumps (`Zx81RomSourceTests`) and the tests that run BASIC, which take the SDK's build without it |
| `RETROCORE_JUPITER_ACE_ROMS` | MAME's `jupace` set unzipped in a folder of that name (the plans repository's `RetroCore/assets/jupiter-ace-roms/extract`), which is also MAME's ROM path, for the oracle tests, the source's comparison with the dump (`JupiterAceRomSourceTests`) and the tests that run FORTH, which take the SDK's build without it |
| `RETROCORE_CPC_ROMS` | MAME's Amstrad CPC sets unzipped, each in its folder (the plans repository's `RetroCore/assets/cpc-roms/extract`), which is also MAME's ROM path: `cpc464`, `cpc664` and `cpc6128`, for the oracle tests, the sources' comparison with the dumps (`CpcRomSourceTests`) and those that run BASIC, AMSDOS and CP/M (`CpcSoftwareTests`, `CpcTapeTests`, `CpcDebugTargetTests`), which take the SDK's build without it |
| `RETROCORE_CPC_MEDIA` | MAME's Amstrad CPC software lists by list, their sets zipped (the plans repository's `RetroCore/assets/cpc-media/extract`), for the tests that start CP/M (`cpc_flop`'s `cpm22uk1` and `cpmplusd`) and the one that reads and changes the files of that whole list |
| `RETROCORE_MAME` | `mame.exe` path for the Model I, Model III, Apple III, Color Computer, PET, 4040, 2040, VIC-20, 1540, 1541, 64, 128, BBC Micro, Atari, SoftCard, ColecoVision, Adam, MSX, Spectrum, ZX80, ZX81, Jupiter Ace, Amstrad CPC, Macintosh, and Lisa COP, floppy disk controller and boot ROM oracle tests (default `<cache>\mame\mame.exe`). |
| `RETROCORE_TEST_CACHE` | Processor test suites: those fetched by `tools\Fetch-ProcessorTests.ps1` (~3 GiB), `tools\Fetch-Z80Tests.ps1` (~1.4 GiB), `tools\Fetch-M6809Tests.ps1`, `tools\Fetch-I8080Tests.ps1`, `tools\Fetch-I8086Tests.ps1` (~27 MiB), `tools\Fetch-I80286Tests.ps1` (~311 MiB), `tools\Fetch-V30Tests.ps1` (~18 MiB), and `tools\Fetch-M68000Tests.ps1` (~132 MiB), all requiring `gh` and `git`; `tools\Fetch-I80286Rom.ps1`, requiring `git` and NASM; and the W65C816 fixtures you supply (below); default `<cache>\processor-tests`. |
| `RETROCORE_ZEXDOC` | Set to any value to run ZEXDOC in addition to ZEXALL. Skipped by default because ZEXALL runs the same instructions and checks all flags; ZEXDOC only isolates whether a ZEXALL failure is in undocumented flags. |
| `RETROCORE_SOFTCARD_ZEX` | Set to any value to run every test of ZEXALL and ZEXDOC under the SoftCard's CP/M on a II Plus, not ZEXALL's short ones alone: about 5 minutes for each program on four cores. |
| `RETROCORE_CC65`, `RETROCORE_CA65_CORPUS`, `RETROCORE_CA65_ASMINC` | Directory containing `ca65` and `ld65`, optional `rom4x` ca65 source corpus, and `cc65`'s `asminc` header directory for the ca65 differential and SDK tests. |
| `RETROCORE_MERLIN32`, `RETROCORE_MERLIN_CORPUS` | Merlin 32 executable and approved source corpus for the Merlin differential tests. |
| `RETROCORE_VSCODE` | VS Code executable (`Code.exe` on Windows) for the extension's editor tests; unset, they download a pinned VS Code. |

The W65C816 fixture reader (`W65C816SingleStepFileTests`) reads fixture bytes only from a cache you supply; nothing in
the repository downloads them. It uses SingleStepTests/65816 at the revision in
[`W65C816Corpus.pin`](../tests/Retrocore.Tests/W65C816Corpus.pin), laid out as
`<test cache>\<pin>\v1\<opcode>.<e|n>.json` (lower-case opcode; `e` emulation, `n` native) with
`<test cache>\<pin>\manifest.json` recording
`{"pin":"<pin>","files":[{"path":"v1/ea.e.json","sha":"<Git blob SHA-1>","size":<bytes>}]}` for each fixture
present. Each `path` is exactly `v1/<opcode>.<e|n>.json`, with a lower-case two-digit hexadecimal opcode, or the
upstream `LICENCE`; any other path is invalid. Take each `sha` and `size` from the checked-in
[`W65C816Corpus.index`](../tests/Retrocore.Tests/W65C816Corpus.index), not from the local copy. Every supplied
manifest row, including unrequested rows, must match the index. The reader checks the requested file's length before
allocating and its Git blob hash over the bytes as stored, both against the trusted index.

To repin, update `W65C816Corpus.pin` and `W65C816Corpus.index` together. Use the official Git commit and its
immutable tree metadata: the index starts with `pin <commit>` and `tree <tree>`, followed by one `path sha size`
row per blob in ordinal path order, including `LICENCE` and both modes for all 256 opcodes. Only metadata belongs
in the index, not fixture contents. Update the representative trust tests if their upstream rows change.

The reader requires an absolute `RETROCORE_TEST_CACHE` override; empty or unset uses `<cache>\processor-tests`,
and other processor suites keep their existing path handling. The reader removes `.` and `..` segments from the cache
path as text before checking or opening anything. Use a directory outside the checkout; on Windows, an ordinary local
drive path. Invalid UTF-8, ill-formed escaped Unicode and duplicate JSON properties fail in both the manifest and
the fixtures, even in ignored names or strings. Directory links, including Windows junctions, must resolve to
directories; links at manifest and fixture paths must resolve to regular files. On Linux and macOS `/bin/sh`'s
`test -f` checks the file type before opening a cache file. With a missing manifest or entry, the reader checks the
requested fixture's type without opening it. Missing data makes the test Inconclusive (not a pass) only if the
checked paths are otherwise valid. Invalid data, mismatched fixture size or hash, relative overrides, dangling
links and wrong entry types fail.

[`W65C816ProcessorTests`](../tests/Retrocore.Tests/W65C816ProcessorTests.cs) runs the supplied NOP, absolute INC,
absolute JSR, BRK, and RTI fixtures in both modes by default. It checks registers, qualified bus addresses and
data, and pins on every clock. To run another bounded group from the supplied cache, set
`RETROCORE_W65C816_OPCODES` to comma-separated hexadecimal opcode bytes such as `02,22,fc` and select
`ExecutionMatchesSuppliedCycles`. Missing fixtures still report Inconclusive.

The indexed indirect JMP/JSR fixture pointer reads use VDA; the comparison expects VPA for those two reads,
as specified by WDC Table 5-7. The WAI/STP fixtures also include a fourth sample with no driven pins. The tests
check that the core remains halted without accessing the bus on that sample. The WDM unqualified skip and the
single-byte PLB carry out of page one in emulation follow the pinned model; WDC's explicit list in section 7.1
describes the multibyte stack exceptions.

For native RTI, the tests expect restored M/X after the status pull on clock 4 (Table 5-7 row 22g and
section 7.4.1.2), rather than at retirement as in the pinned model. The raw read-modify-write address on the
modify clock is the high byte's for a word (Table 5-7 rows 1d, 6b, 10b and 16b); for a byte, whose clocks the table
does not list, it is taken to stay on the byte. The clock still does not qualify a transfer.

Separately, all 256 opcodes are exercised in emulation and all four native width
combinations. Focused clock and state tests cover addressing seams, RDY, stop and wait, reset, interrupts,
and interrupted block moves against the [WDC W65C816S data sheet](https://www.westerndesigncenter.com/wdc/documentation/w65c816s.pdf)
and WDC's *Programming the 65816*. Fixture agreement is software-model evidence, not a hardware trace.

The internal core samples inputs on caller-supplied PHI2 clocks. IRQ is recognized at instruction boundaries
or between block-move bytes; the core latches sampled NMI edges even during RDY holds. An uninterrupted block
move refetches all three program bytes per byte transferred without reporting an instruction boundary.
WAI holds the sequencer and drives RDY low. It holds for two wake clocks starting with the sample that sees
the interrupt request, then completes the final internal clock (Table 5-7 note 9). A masked IRQ wakes without
taking a vector; an unmasked IRQ accepted by WAI stays pending through wake-up. STP requires reset to resume.
Hold RESB low for at least two clocks; the reset sequence on release reads the stack in place of writing it
and then reads the reset vector. This contract does not cover sub-clock interrupt sampling, ABORT or
machine-specific effects of unqualified cycles.

CPU snapshots include the in-flight clock sequence, input and interrupt latches, and the last cycle, but not
bus memory or devices. Restore the matching bus state separately, including any effects of a stalled transfer
that has already been issued. The internal debug view reports a 24-bit program address and a separate 16-bit
PC register; register edits require a running instruction boundary.

The internal [W65C816 stepper](../src/Retrocore.Hosting/W65C816Stepper.cs) distinguishes an instruction start
from an unchanged opcode refetch between block-move bytes and from the discarded fetch on interrupt entry.
Its call tracker records the actual width and physical slots of each saved return address. In emulation it suspends
frames out of reach of page-one pulls or a linear RTL from page one, including stack-built far returns.
A page-local push that wraps forgets older frames; a linear push that only normalizes S leaves reachable
frames live. Entering emulation from the preceding page preserves live slots whose physical pull distances
do not change. Loading S can park a wrapped frame. A load or physical movement can resume it at a known
position, reclaiming only reachable, unowned bytes. A push can reclaim only the bytes it wrote, and a pull
never reclaims bytes it just read. A pull reaching the last byte of multiple saved addresses returns all
of them. This is a debugger integration seam, not a machine launch target.

`tools\Fetch-M1Dependencies.ps1` populates `<cache>\m1-dependencies` with `cc65` (compiled locally with Visual Studio's
C++ tools), ProDOS 2.4.3, Microsoft's 6502 BASIC source and `msbasic` reference binaries, and pinned Apple2TS sources.
`tools\Fetch-Trs80Font.ps1` fetches xtrs's font source to verify
[`CharacterGeneratorKit.asm`](../src/Retrocore.Machines.Trs80/Roms/CharacterGeneratorKit.asm).

### ROMs: dumps or the SDK's build

The machines whose launch takes `roms` as text, which are all but the [OSI 400](Osi400.md), the Xerox Alto and the [IMSAI
8080](Imsai8080.md), choose between dumps and the SDK's build by one rule,
[`LaunchRoms`](../src/Retrocore.Hosting/LaunchRoms.cs), so the debug host, the Desktop, the tests and the DAP scripts
never decide for themselves. The launch's `roms` is `auto` (the default), `sdk` or `dumps`.
Off-machine rebuilds can reuse recent SDK ROM images in the same process. The SDK root and assembly options must
match, and the source and its includes are checked by content, so an edit still takes effect on the next rebuild.

The dumps come from:

1. `romDirectory`, else the machine's `RETROCORE_*_ROMS` variable, which must hold them;
2. else the machine's folder in the cache, the one its tests use (such as `pet-roms/extract`), when they load from it;
3. else the SDK's build is used, which `dumps` refuses.

Under `auto`, a machine's own chip missing from the cache's folder, or one that cannot be read, falls back to the SDK's
build. A machine's tests and DAP scripts pass no `romDirectory` of their own, and `roms` only where they need one kind.

The machines of [the ROM library](Roms.md#in-a-launch), with their cards and drives, take their ROMs from it instead,
unless the launch gives `roms` as one of those three or a `romDirectory`, or for the Commodores' drives a
`driveRomDirectory`, or an option such as `rom` or `bootRom` names a dump. The library doesn't look in the machines' variables, such as `RETROCORE_C64_ROMS`, or the cache.

### Media format oracles

[`FormatOracleTests`](../tests/Retrocore.Tests/FormatOracleTests.cs) builds original 2MG and WOZ vectors from explicit
bytes and pins their SHA-256 or CRC-32, including a ProDOS catalog just above 140K with its allocation bitmap and a
block-aligned WOZ 2.1 FLUX chunk with unknown boot format and a space-padded Creator. The D64 vector is 683
independently patterned 256-byte sectors with unique markers; mounted GCR headers and data are checked directly, and
error-map variants are added explicitly, not by a disk writer.
[`T64Tests`](../tests/Retrocore.Tests/T64Tests.cs) adds a hand-authored three-entry T64 (including a hole, reordered
payloads, padding and CONV64's `$C3C6` end), pins its archive and pulse snapshots, and plays it on the C64's SDK
kernal. The tests do not download media or ROMs.

Format references: [CiderPress II's 2IMG notes](https://ciderpress2.com/formatdoc/TwoIMG-notes.html) (header,
order, flags and creator codes), [ProDOS 8 Technical Reference](https://prodos8.com/docs/techref/file-organization/)
(volume directory and bitmap), [John K. Morris's WOZ 2.1 reference](https://applesaucefdc.com/woz/reference2/)
(chunks, TMAP and CRC), [CiderPress II's WOZ notes](https://ciderpress2.com/formatdoc/Woz-notes.html) (FLUX size
and alignment), and Peter Schepers's [D64](https://ist.uwaterloo.ca/~schepers/formats/D64.TXT) and
[T64](https://ist.uwaterloo.ca/~schepers/formats/T64.TXT) notes (track sizes, error maps and CONV64).
The optional VICE autostart files use Git blob IDs from the pinned revision above, not raw SHA-1: Git hashes
`blob <length>\0` followed by the file bytes. The tests use
[`ExternalTestData`](../tests/Retrocore.Tests/ExternalTestData.cs) to reject a changed file; absent optional files
remain inconclusive. Playback launches from a private copy of the verified tape, never from the mutable cache path.
The VICE C64 files are optional even though the checked-in C64 T64 test runs without them.

## Projects

| Project | What it holds |
| --- | --- |
| [`Retrocore.Core`](../src/Retrocore.Core) | Shared instruction-set (`Isa`), CPU, bus, machine/device abstractions. |
| [`Retrocore.Cpu.Cop400`](../src/Retrocore.Cpu.Cop400) | National Semiconductor's COP421 4-bit microcontroller ([`Cop421Processor`](../src/Retrocore.Cpu.Cop400/Cop421Processor.cs)), one instruction cycle per step, following MAME's core; the Lisa's keyboard, mouse and clock chip runs its 341-0064A firmware on it, which the SDK's `CopRom.asm` builds. |
| [`Retrocore.Cpu.I8080`](../src/Retrocore.Cpu.I8080) | State-exact Intel 8080 and 8085, with the 8085's interrupts, `RIM`/`SIM`, and undocumented instructions and flags ([guide](I8080.md), [instruction set](../src/Retrocore.Cpu.I8080/I8080Isa.txt)). |
| [`Retrocore.Cpu.I8086`](../src/Retrocore.Cpu.I8086) | Intel's 8088 and 8086 ([`I8086Processor`](../src/Retrocore.Cpu.I8086/I8086Processor.cs)), a clock per step: the bus unit with its instruction queue, wait states and segment-tagged bus cycles ([`I8086BusAccess`](../src/Retrocore.Cpu.I8086/I8086BusAccess.cs)), and the execution unit beside it, with every instruction's undocumented encodings and flags, interrupts, `HLT` and `WAIT`. Its [instruction set](../src/Retrocore.Cpu.I8086/I8086Isa.txt) gives the disassembler its syntax, whose operands [`I8086ExtensionCodec`](../src/Retrocore.Cpu.I8086/I8086ExtensionCodec.cs) reads. Its tests hold it to SingleStepTests' minimal captures of both chips clock by clock, apart from four undefined encodings of `FE` on the 8086, and to Acid88 and the CPU test of 8088 MPH with an IBM PC's wait states and memory refresh. |
| [`Retrocore.Cpu.I80186`](../src/Retrocore.Cpu.I80186) | The processor of Intel's 80186 ([`I80186Processor`](../src/Retrocore.Cpu.I80186/I80186Processor.cs)), a clock per step: the bus unit with its instruction queue, wait states, `LOCK` and hold, and the execution unit beside it, on the 8086's bus. The timers, DMA channels, interrupt controller and chip selects on the same chip are left to the machine that has one, and no machine does yet. [`I80186Isa.txt`](../src/Retrocore.Cpu.I80186/I80186Isa.txt) describes its instructions for the assembler and disassembler, whose operands the 8086's codec reads. An instruction takes the clocks of Intel's tables and those it waits for the bus, but where its bus cycles come in them is a guess: no tests recorded from a real 80186 were found. Its tests hold what each instruction does to the 80286's core, which was held to a real chip's, and its clocks to the tables. |
| [`Retrocore.Cpu.I80286`](../src/Retrocore.Cpu.I80286) | Intel's 80286 ([`I80286Processor`](../src/Retrocore.Cpu.I80286/I80286Processor.cs)), a clock per step: the bus unit with its two-clock cycles, prefetch queue, wait states, `LOCK` and `HOLD`; the instruction unit, which decodes ahead; and the execution unit. It runs real mode and protected mode with its descriptors, privilege levels, gates, task switches and exceptions, and has the 80287's instruction and pointer ports but not its data channel. [`I80286Isa.txt`](../src/Retrocore.Cpu.I80286/I80286Isa.txt) describes its instructions for the assembler and disassembler, whose operands the 8086's codec reads. Its tests hold it to all of SingleStepTests' real-mode captures but two that the suite has withdrawn: every register, flag and byte of memory, and the clock of each bus cycle in all but 0.2 percent of them. In protected mode they hold it to the checks and clock counts of Intel's Programmer's Reference Manual, except where a real 80286 was measured to differ. The core also passes test286.asm, a test ROM for both modes that has passed on a real 80C286. |
| [`Retrocore.Cpu.M6502`](../src/Retrocore.Cpu.M6502) | Cycle-exact 6502 family: NMOS 6502, WDC 65C02, Rockwell 65C02, and NCR 65C02 ([opcode tables](../src/Retrocore.Cpu.M6502/OpcodeTables.txt)). |
| [`Retrocore.Cpu.M6800`](../src/Retrocore.Cpu.M6800) | Caller-clocked Motorola MC6800 with documented instructions, interrupts, and `WAI`, with the MC6801 and Hitachi's HD6301V1 as variants, each a processor and a single-chip microcomputer ([instruction set](../src/Retrocore.Cpu.M6800/M6800Isa.txt)). Instruction cycle counts and, for each kind of MC6800 instruction, the address in every cycle, internal ones included, are checked against Motorola's tables, but bus timing has not been verified against hardware traces. The Model 400's 6800 build uses it. |
| [`Retrocore.Cpu.M6809`](../src/Retrocore.Cpu.M6809) | Cycle-exact Motorola MC6809 with indexed postbytes, interrupts, and `SYNC`/`CWAI`, and the Hitachi HD6309 as a variant (instruction sets: [MC6809](../src/Retrocore.Cpu.M6809/M6809Isa.txt), [HD6309](../src/Retrocore.Cpu.M6809/HD6309Isa.txt)). |
| [`Retrocore.Cpu.M68000`](../src/Retrocore.Cpu.M68000) | The Motorola MC68000, and the MC68008 with its 8-bit bus: their bus sideband ([`M68000BusAccess`](../src/Retrocore.Cpu.M68000/M68000BusAccess.cs)), instruction-set description ([`M68000Isa.txt`](../src/Retrocore.Cpu.M68000/M68000Isa.txt)), which the disassembler formats and the native assembler assembles in bracket syntax, and a cycle-exact core ([`M68000Processor`](../src/Retrocore.Cpu.M68000/M68000Processor.cs)) that runs the whole instruction set with its exceptions, address and bus errors, trace, interrupts and reset; what is left is in the [68000 backlog](backlog/M68000-Lisa.md). |
| [`Retrocore.Cpu.M68030`](../src/Retrocore.Cpu.M68030) | The Motorola MC68030 ([guide](M68030.md)): a processor ([`M68030Processor`](../src/Retrocore.Cpu.M68030/M68030Processor.cs)), an instruction per step, with its caches, memory management unit, exceptions, bus error recovery and the manual's clocks; and its instruction-set description ([`M68030Isa.txt`](../src/Retrocore.Cpu.M68030/M68030Isa.txt)), which the disassembler formats and the native assembler assembles. The Macintosh SE/30 has it. |
| [`Retrocore.Cpu.M740`](../src/Retrocore.Cpu.M740) | Mitsubishi's 740-series processor ([`M740Processor`](../src/Retrocore.Cpu.M740/M740Processor.cs)), one cycle of its internal clock per step, and the M50740 microcontroller around it with its RAM, ROM, ports, timers and interrupts ([`M50740`](../src/Retrocore.Cpu.M740/M50740.cs)), for the Apple IIgs's keyboard and mouse. Its [instruction set](../src/Retrocore.Cpu.M740/M740Isa.txt) gives the assembler and the disassembler `.cpu M50740`. |
| [`Retrocore.Cpu.Mcs96`](../src/Retrocore.Cpu.Mcs96) | Intel's 8098 ([`Intel8098`](../src/Retrocore.Cpu.Mcs96/Intel8098.cs)), of the MCS-96 family: an instruction per step with its states, the interrupts, timer 1, the software timers and the serial port. Roland's MT-32 has one. |
| [`Retrocore.Cpu.Pic1650`](../src/Retrocore.Cpu.Pic1650) | General Instrument's PIC1654 microcontroller ([`Pic1654Processor`](../src/Retrocore.Cpu.Pic1650/Pic1654Processor.cs)), an instruction per step: the Macintosh SE's Apple Desktop Bus transceiver, which runs Apple's firmware on it. |
| [`Retrocore.Cpu.Tms9900`](../src/Retrocore.Cpu.Tms9900) | Caller-clocked Texas Instruments TMS 9900 ([`Tms9900Processor`](../src/Retrocore.Cpu.Tms9900/Tms9900Processor.cs)), designed from TI's data manual: one instruction or RESET, LOAD or interrupt sequence per step, the whole instruction set with Table 3's clocks plus the bus's wait states, the CRU ([`ITms9900CruBus`](../src/Retrocore.Cpu.Tms9900/ITms9900CruBus.cs)) and the idle state. Its instruction-set description ([`Tms9900Isa.txt`](../src/Retrocore.Cpu.Tms9900/Tms9900Isa.txt)) gives the disassembler and the native assembler TI's operand forms, and GPL's, the byte code the TI-99/4A interprets, is beside it ([`GplIsa.txt`](../src/Retrocore.Cpu.Tms9900/GplIsa.txt)); [the machine's guide](Ti99.md#debugging) says how they differ from TI's. |
| [`Retrocore.Cpu.V30`](../src/Retrocore.Cpu.V30) | NEC's V30 ([`V30Processor`](../src/Retrocore.Cpu.V30/V30Processor.cs)), a clock per step: the bus unit with its instruction queue, wait states, `LOCK` and hold, and the execution unit beside it, on the 8086's bus. It runs the 8086's and 80186's instructions, NEC's own, and 8080 code between `BRKEM` and `RETEM`. No machine uses it yet. [`V30Isa.txt`](../src/Retrocore.Cpu.V30/V30Isa.txt) describes its instructions for the assembler and disassembler, whose operands the 8086's codec reads. Its tests hold it to SingleStepTests' minimal captures of the chip clock by clock, and its 8080 mode, of which there are no captures, to the 8080 core. |
| [`Retrocore.Cpu.W65C816`](../src/Retrocore.Cpu.W65C816) | WDC 65C816 [instruction-set description](../src/Retrocore.Cpu.W65C816/W65C816Isa.txt) and an internal clocked core. The runtime catalog exposes assembly and disassembly; the Apple IIgs runs it. |
| [`Retrocore.Cpu.Z80`](../src/Retrocore.Cpu.Z80) | T-state-exact Z80 with undocumented flags and MEMPTR ([instruction set](../src/Retrocore.Cpu.Z80/Z80Isa.txt)), and the R800 of the MSX turbo R. |
| [`Retrocore.Assembler`](../src/Retrocore.Assembler) | Multi-dialect assembler (native, ca65, Merlin, MACRO-10), ld65-style linker, disassembler, flow analysis, and `;;` documentation parser. |
| [`Retrocore.Basic`](../src/Retrocore.Basic) | Apple, TRS-80, Color Computer, PET, BBC Micro, Atari, Model 100, TI-99/4A, and CP/M BASICs, plus shared Microsoft 6502 BASIC modules: tokenizers, listings, label-based source compilation, diagnostics, expression evaluation, renumbering, tokenized files, and tapes. |
| [`Retrocore.Pascal`](../src/Retrocore.Pascal) | Apple Pascal p-code, disassembler, decompiler, compiler-listing mapping, p-machine runtime state on the Apple II, the Apple III and TI's P-Code card, and SDK Pascal and interpreter sources ([`Sdk/`](../src/Retrocore.Pascal/Sdk)). |
| [`Retrocore.Media`](../src/Retrocore.Media) | Disk, tape, and block media: WOZ, DOS 3.3 and 3.2 (`.dsk`, `.do`, `.d13`), ProDOS block images, blocks with tags (as a ProFile keeps them), SOS, Apple Pascal and Macintosh (MFS, HFS) volumes, sector floppies (DMK, IMD, Teledisk, raw images, JV1, JV3, JVC, VDK), Commodore D64/D67/D71/D80/D81/D82/G64/G71/TAP, Acorn SSD/DSD/UEF, Atari ATR/XFD/ATX, CHD hard disks, and CAS/WAV tapes. |
| [`Retrocore.Input`](../src/Retrocore.Input) | SDL3 game controller discovery and polling, mapped to emulated joysticks and paddles. |
| [`Retrocore.Machines.Chips`](../src/Retrocore.Machines.Chips) | Off-the-shelf chips: 6845 CRTC, 6560 VIC, 6821 PIA, 6522 VIA, 6526 CIA, 6532 RIOT, 6530 MIOT, 8155 PIO, TMS 9901 PSI, TMC0430 GROM, 6850 and 6551 ACIAs, the 8251 USART, the INS8250 UART, the 8255 PPI (mode 0), the 8237A DMA controller, POKEY, SN76489, AY-3-8910, the TMS9918A, TMS9928A and TMS9929A video display processors, HD44102, uPD1990AC, Western Digital FD1771 and FD179x floppy disk controllers and drives, Z8530 SCC (its registers, character timing, interrupts and local loopback), the IWM and SWIM, Sony's 3.5-inch drives (400K, 800K and SuperDrive), the Ensoniq 5503 sound chip, the Macintosh and Apple IIgs clock chip (with 20 bytes of RAM or 256), the ProFile hard disk drive (its Z8 controller's side of the handshake, shared by the Apple II, Apple III and Lisa), and Z80 PIO, SIO, CTC, and DMA peripherals, with `Z80DaisyChain` for the interrupt protocol they share. |
| [`Retrocore.Machines.Apple1`](../src/Retrocore.Machines.Apple1) | Apple-1: its bus, with the 6821 PIA from `Retrocore.Machines.Chips`, video terminal, keyboard, Apple Cassette Interface, and SDK ROM sources. |
| [`Retrocore.Machines.Apple2`](../src/Retrocore.Machines.Apple2) | Apple II, II Plus, IIe (original and enhanced), IIc and IIc Plus ([documents and findings](Apple2cHardware.md)), peripheral cards (Disk II, Mockingboard, Mouse, SmartPort/3.5, ProFile, Super Serial Card, Grappler+, SCSI, Z80 SoftCard), and SDK ROM and DOS sources. |
| [`Retrocore.Machines.Apple2gs`](../src/Retrocore.Machines.Apple2gs) | Apple IIgs ([guide](AppleIIgs.md), [documents and findings](AppleIIgsHardware.md)), in the extension and Desktop catalogs: its memory and time ([`Apple2gsBus`](../src/Retrocore.Machines.Apple2gs/Apple2gsBus.cs)), designed from Apple's documents: the fast and slow RAM, ROM, shadowing, the Shadow, Speed, State and Slot registers and the cycles each access takes, and the Mega II's IIe switches and video counters ([`MegaII`](../src/Retrocore.Machines.Apple2gs/MegaII.cs)), with the 65C816 running from ROM, its interrupts, the keyboard registers ([`AdbGlu`](../src/Retrocore.Machines.Apple2gs/AdbGlu.cs)), the VGC's ([`Vgc`](../src/Retrocore.Machines.Apple2gs/Vgc.cs)), its keyboard and mouse on the Apple Desktop Bus with Apple's firmware running them ([`AdbMicrocontroller`](../src/Retrocore.Machines.Apple2gs/AdbMicrocontroller.cs)), the IIe's video modes in color and Super Hi-Res with its scan-line interrupt ([`Apple2gsVideo`](../src/Retrocore.Machines.Apple2gs/Apple2gsVideo.cs)), the Ensoniq sound chip behind its registers ([`SoundGlu`](../src/Retrocore.Machines.Apple2gs/SoundGlu.cs)) with the speaker, the disk port with its 5.25-inch and 3.5-inch drives ([`DiskPort`](../src/Retrocore.Machines.Apple2/Disk/DiskPort.cs)), the two serial ports, the game port, and the slots for the Apple II's cards ([`Apple2gsSlots`](../src/Retrocore.Machines.Apple2gs/Apple2gsSlots.cs)). |
| [`Retrocore.Machines.Apple3`](../src/Retrocore.Machines.Apple3) | Apple III: banked bus and extended addressing, video, keyboard, clock, serial, Disk III, ProFile, SoftCard III, and SDK boot ROM, SOS and Business BASIC sources. |
| [`Retrocore.Machines.Trs80`](../src/Retrocore.Machines.Trs80) | TRS-80 Model I (with Expansion Interface and doublers), Model III/4/4P, Model II/12/16 (Z80 side), and SDK ROM sources. |
| [`Retrocore.Machines.Trs80Model100`](../src/Retrocore.Machines.Trs80Model100) | TRS-80 Model 100 and Tandy 102: 80C85 memory and ports, HD44102 LCD drivers, keyboard matrix, uPD1990AC clock, cassette, buzzer, RS-232, printer, TPDD/TPDD-2 disk images and host folders, RAM-image file exchange, and the ROM's SDK source. |
| [`Retrocore.Machines.Coco`](../src/Retrocore.Machines.Coco) | TRS-80 Color Computer 1, 2, and 3: SAM, VDG, GIME, PIAs, cassette, sound, cartridges, disk controller, and SDK ROM sources. |
| [`Retrocore.Machines.Acorn`](../src/Retrocore.Machines.Acorn) | BBC Micro Model B and Model A: paged ROMs, VIAs, video ULA and SAA5050, sound, serial ULA and cassette, Intel 8271, and SDK ROM sources. |
| [`Retrocore.Machines.Commodore`](../src/Retrocore.Machines.Commodore) | Commodore PET 2001 and 4032: PIAs and VIA, video, keyboards, sound, Datasettes, IEEE-488 bus with 4040/2040 dual drives; the VIC-20: VIAs, keyboard, Datasette, cartridges, expansion RAM, and the serial bus with 1540/1541 drives; the C64: VIC-II, SID, CIA, Datasette, cartridges, and 1541 and 1581 serial drives; the C128: MMU, VDC, Z80, C64 and CP/M modes, and 1571, 1541 and 1581 drives, which the debugger launches as `c128` ([`C128DebugTarget`](../src/Retrocore.Hosting/C128DebugTarget.cs), with the 8502's and the Z80's threads); and SDK ROM sources. |
| [`Retrocore.Machines.Atari`](../src/Retrocore.Machines.Atari) | Atari 400, 800, XL and XE: ANTIC, GTIA/CTIA, POKEY, PIA, cartridges, SIO bus with 410 recorder and hardware-level 810 and 1050 drives, and SDK ROM sources. |
| [`Retrocore.Machines.AtariST`](../src/Retrocore.Machines.AtariST) | Atari ST, Mega ST, STacy, STE and Mega STE: the 68000's board with the GLUE, memory controller, Shifter and DMA chips, the 68901, the keyboard with its 6301's own firmware, mouse and joysticks, the sound chip, two floppy drives and the hard disk port, the Mega ST's blitter and clock, the STacy's LCD, the STE's video, sampled sound and controller ports, and the Mega STE's 16 MHz, cache, serial ports and control unit ([guide](AtariST.md)). |
| [`Retrocore.Machines.Altair`](../src/Retrocore.Machines.Altair) | MITS Altair 8800: 88-2SIO/88-SIO serial cards, 88-ACR cassette, front panel, 88-DCDD 8-inch and 88-MDS Minidisk drives, and boot PROM sources (DBL, MDBL, DBL 3.3, MBL and HDBL). |
| [`Retrocore.Machines.Imsai`](../src/Retrocore.Machines.Imsai) | IMSAI 8080: the 8080, RAM, the SIO 2 serial board with its terminal, the CP-A front panel, the FIF floppy system and the VIO-C video board, with the source of their firmware. |
| [`Retrocore.Machines.S100`](../src/Retrocore.Machines.S100) | What S-100 machines share: the Altair's and IMSAI's front panel and cassette recorder, and the interface of a card that is not one machine's own, with North Star's disk controller, which the Altair takes. |
| [`Retrocore.Machines.Msx`](../src/Retrocore.Machines.Msx) | MSX, the Spectravideo SVI-728 and Yamaha CX5M, the MSX2 Philips NMS 8250, the MSX2+ Panasonic FS-A1WX and the MSX turbo R Panasonic FS-A1ST: their slots, 32K to 256K of RAM, behind a mapper on all but the first two, the TMS9918A or TMS9929A, the V9938 or the V9958, AY-3-8910 and 8255, the MSX2s' and later ones' RP5C01 clock, the CX5M's FM unit with its YM2151, music keyboard and MIDI, the Panasonics' YM2413, Kanji ROM and built-in programs, the FS-A1ST's R800, system timer and PCM sound, keyboard, joysticks, cassette (`.cas` and `.wav`), printer port and cartridges, with banks, battery-backed RAM and the SCC sound chip, and a disk interface with two drives, or the Panasonics' one. The ROMs are dumps or the SDK's builds of `Roms`, which has all but the Panasonics' built-in programs. See [Msx.md](Msx.md). |
| [`Retrocore.Machines.Spectrum`](../src/Retrocore.Machines.Spectrum) | Sinclair ZX Spectrum, 16K, 48K, 128, +2, +2A and +3: the ULA's picture, border, interrupt, loudspeaker and keyboard, the Z80's clock stopped while the ULA reads the RAM, the 128's RAM pages and sound chip, the +2A's and +3's ROMs and printer port, the +3's disk drives, tapes (`.tzx`, `.tap` and `.wav`), snapshots, cartridges, joystick interfaces and the ZX Interface 1 with its Microdrives and serial port ([the guide](Spectrum.md)). |
| [`Retrocore.Machines.Zx81`](../src/Retrocore.Machines.Zx81) | Sinclair ZX80 and ZX81, Timex Sinclair 1000 and 1500: the board that makes the picture from the Z80's own fetches, with the ZX80's logic chips' pulses or the ZX81's ULA's and its NMIs, the RAM, the keyboard and tapes (`.tzx`, `.p`, `.p81`, `.o` and `.wav`) ([the guide](Zx81.md)). |
| [`Retrocore.Machines.JupiterAce`](../src/Retrocore.Machines.JupiterAce) | Jupiter Ace: the counters that make its picture of characters and share their RAM with the Z80, by addresses that wait and ones that show on the screen, the interrupt, the loudspeaker, the keyboard, a RAM pack, tapes (`.tap`, `.tzx` and `.wav`) and snapshots (`.ace`) ([the guide](JupiterAce.md)). |
| [`Retrocore.Machines.Cpc`](../src/Retrocore.Machines.Cpc) | Amstrad CPC 464, 664 and 6128: the gate array's and 6845's picture, border and interrupt, its hold on the Z80's WAIT, the 6128's banks, the sound chip in stereo, the keyboard and joysticks, the printer port, the cassette recorder (`.cdt` and `.wav`) and the 3-inch disk drives ([the guide](AmstradCpc.md)). |
| [`Retrocore.Machines.Osi`](../src/Retrocore.Machines.Osi) | Ohio Scientific Model 400 Superboard with a 6502 or 6800: 1 KB RAM, 6850 ACIA and serial terminal, optional PIA, 1702A PROMs, and the 65A, 65V, 68A and H/D/M boot PROM sources. |
| [`Retrocore.Machines.Coleco`](../src/Retrocore.Machines.Coleco) | ColecoVision, in the extension and Desktop catalogs: OS7 (an SDK source, NTSC or PAL, or a MAME dump), RAM, cartridges, hand controllers, the TMS9928A and SN76489A, and the board's wait states. The Coleco Adam, in the extension and Desktop catalogs and the debugger: its board and 64K memory expander, the ADAMnet master, the keyboard with typing, two Digital Data Pack drives, two disk drives and the printer, each device's 6801 running its firmware. The Adam launches from dumps or, without them, from the SDK's build of every chip in `Roms`: OS7's, EOS's and SmartWriter's sources (which the debugger shows) and the ADAMnet master's, keyboard's, printer's, Digital Data Pack's and disk drive's 6801 firmware ([ColecoVision](ColecoVision.md), [Adam](ColecoAdam.md)). |
| [`Retrocore.Machines.Kaypro`](../src/Retrocore.Machines.Kaypro) | Kaypro II and 4: banked memory, Z80 PIO/SIO, serial keyboard, 80x24 video, FD1793 drives, and monitor, font, CP/M 2.2, and MBASIC 5.21 SDK sources. |
| [`Retrocore.Machines.Lisa`](../src/Retrocore.Machines.Lisa) | Apple Lisa 2, in the extension and Desktop catalogs: the machine ([`LisaMachine`](../src/Retrocore.Machines.Lisa/LisaMachine.cs)), which runs the boot ROM's self tests and boots from a floppy; the processor board's bus, the segment MMU with its four contexts and setup mode, main memory, the boot ROM and MMU registers in special I/O, the board's latches and status register, memory parity, the video from its state PROM, and the I/O board's VIAs, serial controller and COPs (the I/O board's and the keyboard's), wired to the keyboard VIA, the power, the mouse and the keys, the speaker, the contrast latch, and the floppy disk controller's 6504 with its shared RAM and latches, its disk state machine and the Lisa 2's Sony 400K drive, reading and writing DiskCopy 4.2 images, and a ProFile on the parallel port, which the boot ROM boots from. All chips have SDK sources for launches without dumps; MAME dumps remain selectable. |
| [`Retrocore.Machines.Macintosh`](../src/Retrocore.Machines.Macintosh) | Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic, in the extension and Desktop catalogs ([documents and findings](MacintoshHardware.md)): the machine ([`MacintoshMachine`](../src/Retrocore.Machines.Macintosh/MacintoshMachine.cs)), which starts the Finder from a System disk, and the logic board ([`MacBus`](../src/Retrocore.Machines.Macintosh/MacBus.cs)): memory and its overlay, the waits its PALs give each cycle, the screen, the sound, the keyboard, the mouse, the interrupts, the 400K drives, the serial ports and the clock; and the Macintosh Plus's, with its SCSI controller, hard disks ([`ScsiHardDiskSlot`](../src/Retrocore.Machines.Chips/Scsi/ScsiHardDiskSlot.cs)) and 800K drives; and the Macintosh SE's, with its gate array's map and waits and the Apple Desktop Bus ([`AdbTransceiver`](../src/Retrocore.Machines.Macintosh/AdbTransceiver.cs)). Also the Macintosh SE/30 ([`MacSe30Machine`](../src/Retrocore.Machines.Macintosh/MacSe30Machine.cs)), with a 68030 and a board of its own ([`MacSe30Bus`](../src/Retrocore.Machines.Macintosh/MacSe30Bus.cs)), which the extension and Desktop don't offer yet. The [guide](Macintosh.md) covers launching them. |
| [`Retrocore.Machines.Pc`](../src/Retrocore.Machines.Pc) | The IBM PC (5150) and PC XT (5160): their board ([`PcBus`](../src/Retrocore.Machines.Pc/PcBus.cs)), whose waits and memory refresh match a capture with an IBM XT's, the keyboard with typing, the speaker, the diskette adapter and the color/graphics ([`Cga`](../src/Retrocore.Machines.Pc/Cga.cs)), enhanced graphics ([`Ega`](../src/Retrocore.Machines.Pc/Ega.cs)) and monochrome ([`Mda`](../src/Retrocore.Machines.Pc/Mda.cs)) adapters, the printer, game control and asynchronous communications adapters, the [Ad Lib card](AdLib.md) and the [MIDI card](Mpu401.md). It starts Cassette BASIC and PC DOS, the XT from a hard disk on its fixed disk adapter ([`XtFixedDiskAdapter`](../src/Retrocore.Machines.Pc/XtFixedDiskAdapter.cs)) too. The PC AT (5170) too: its board ([`AtBus`](../src/Retrocore.Machines.Pc/AtBus.cs)) with the keyboard controller and the battery's clock, and its diskette and fixed disk adapter. See [IbmPc.md](IbmPc.md) and [IbmPcAt.md](IbmPcAt.md). The PCjr (4860) as well: its board ([`PcjrBus`](../src/Retrocore.Machines.Pc/PcjrBus.cs)), the video in its RAM, the sound chip, the cordless keyboard and the cartridges. See [Pcjr.md](Pcjr.md). |
| [`Retrocore.Machines.Roland`](../src/Retrocore.Machines.Roland) | Roland's MT-32 and CM-32L sound modules, which play what a PC's MIDI card sends: the board around the 8098, the LA32 sound chip and the reverb. See [Mt32.md](Mt32.md). |
| [`Retrocore.Machines.Tandy1000`](../src/Retrocore.Machines.Tandy1000) | The Tandy 1000 and 1000 SX: the memory that the video shares with the 8088, the video with its PCjr modes and palette, the keyboard, the sound switching around the SN76489, the joysticks, the floppy drives, the printer port, the serial port, the hard disk card and the PC's Ad Lib and MIDI cards. See [Tandy1000.md](Tandy1000.md). |
| [`Retrocore.Machines.Ti99`](../src/Retrocore.Machines.Ti99) | The [TI-99/4A](Ti99.md): its bus ([`Ti99Bus`](../src/Retrocore.Machines.Ti99/Ti99Bus.cs)), designed from TI's documents and schematic: the ROM and scratchpad on the 16-bit side, the 8-bit side's byte cycles and wait states, the VDP, sound chip, GROM and speech decoding, the cartridge space, the I/O port and the TMS 9901 on the CRU; the keyboard and joysticks on the 9901 ([`Ti99Keyboard`](../src/Retrocore.Machines.Ti99/Ti99Keyboard.cs)), with typing ([`Ti99Typing`](../src/Retrocore.Machines.Ti99/Ti99Typing.cs)); the chips' clocks and interrupts run together ([`Ti99Console`](../src/Retrocore.Machines.Ti99/Ti99Console.cs)); the machine around them ([`Ti99Machine`](../src/Retrocore.Machines.Ti99/Ti99Machine.cs)), with a cartridge on the standard board or one with banks or RAM ([`Ti99Cartridge`](../src/Retrocore.Machines.Ti99/Ti99Cartridge.cs)), which the debugger launches as `ti99-4a` ([`Ti99DebugTarget`](../src/Retrocore.Hosting/Ti99DebugTarget.cs)); the expansion box with the 32K memory expansion, the other memory cards, TI's, CorComp's and Myarc's disk controllers, the RS232 card and the P-Code card ([`Ti99ExpansionBox`](../src/Retrocore.Machines.Ti99/Ti99ExpansionBox.cs)); the Speech Synthesizer ([`Ti99SpeechSynthesizer`](../src/Retrocore.Machines.Ti99/Ti99SpeechSynthesizer.cs)); and the extension and Desktop catalogs start it bare, with a cartridge, with a tape or with a disk. [Its guide](Ti99.md) has the documents its classes cite. |
| [`Retrocore.Debug`](../src/Retrocore.Debug) | Combined debug adapter (DAP), assembly/BASIC/Pascal language server, `retrocore build` / `test` / `new` / `init` project commands, the `media` [disk image](DiskImages.md) command, the `bcpl` command for [the Alto's BCPL programs](AltoBcpl.md), and `--assemble` / `--basic` / `--dos` / `--cpm` / `--print` / `--pascal` / `--model100` / `--disassemble` CLI (packs as the `retrocore` .NET tool). |
| [`Retrocore.Desktop`](../src/Retrocore.Desktop) | Standalone Native AOT Avalonia + SDL3 desktop emulator ([guide](Desktop.md)) for the full machine catalog, offering what the extension's Machine, Drives, and Display & Sound views do. |
| [`Retrocore.Generators`](../src/Retrocore.Generators) | Roslyn source generators that compile instruction-set descriptions and `.rom.asm` sources into C# tables. |
| [`tools/DosDisk`](../tools/DosDisk) | CLI tool that builds bootable DOS 3.3 and 3.2 disk images from the SDK's DOS sources and a folder of files ([Dos.md](Dos.md#building-disks)). |
| [`tools/SdkArchiver`](../tools/SdkArchiver) | Writes the SDK's sources as the archive that Retrocore Desktop is published with, which its publish runs ([Desktop.md](Desktop.md#how-it-is-built)). |
| [`sdk/1`](../sdk/1/README.md) | Target headers (`<cpu.inc>`, `<machine.inc>`, `<environment.inc>`), `RC_*` defines, checked memory maps, and [`templates/`](../sdk/1/templates/README.md) for multi-target `retrocore.json` projects. |
| [`docs/site`](site/README.md) | The pages of the [web site](https://jeremykuhne.github.io/Retrocore/), and the script that builds them. |
| [`extension`](../extension) | VS Code extension: assembly, BASIC, and Pascal language features, debugging, live machine display, and Machine and Drives views. |

## SDK system and ROM sources

[`sdk/RomSources.props`](../sdk/RomSources.props) lists each ROM and program with its files, and what of it ships beside the
hosts: `Ships="source"` or `Ships="symbols"`. Every source has to be in it, or in its list of files that no setting leaves
out, which are our own code and lists of addresses; `RomSourceListTests` checks that.

With `symbols`, a build leaves the source out of the Desktop, the VS Code extension and the `retrocore` tool, and keeps its
[symbol files](Apple2.md#roms-with-symbols-and-no-source). Programs build as before. A machine then needs the ROM's own file, as
Retrocore can't build it: its start says which source isn't there, and for the machine's own ROMs where to put the files. Try
it with its cards and drives too: the Apple-1's character generator, the 286 clone's characters and the OSI 400's 68a monitor
take no file yet. A project's `dos33` or `sos` target takes DOS or SOS from [the user's own
disk](../sdk/1/README.md#environments). To change a ROM, change its line, and the lines of the ROMs whose sources include it,
which the test names. Most tests that fail for want of a source are inconclusive once the repository no longer has it.

`-p:RetrocoreRomSource=source`, or an environment variable of that name, builds with every source that the repository has;
CI does, as its tests run the ROMs. `symbols` leaves out every one: [`tools/Test-SymbolsOnly.mjs`](../tools/Test-SymbolsOnly.mjs)
builds the sample projects that way, and checks what every machine's start says without its ROMs.

All system and ROM sources in the repository are maintained by hand. Automated tests pin every build by SHA-256 so CI
verifies byte identity on every change, and also compare byte for byte against chip or disk dumps when external files
are configured.

| Platform | Sources | Covers |
| --- | --- | --- |
| Apple-1 | [`WozMonitor.asm`](../src/Retrocore.Machines.Apple1/Roms/WozMonitor.asm), [`Aci.asm`](../src/Retrocore.Machines.Apple1/Roms/Aci.asm), [`CharacterGenerator.asm`](../src/Retrocore.Machines.Apple1/Roms/CharacterGenerator.asm), [`Basic/Basic.asm`](../src/Retrocore.Machines.Apple1/Roms/Basic/Basic.asm) | Woz Monitor (`$FF00`–`$FFFF`), Apple Cassette Interface PROM (`$C100`–`$C1FF`), Signetics 2513 character generator, and Apple-1 BASIC (`$E000`–`$EFFF`). |
| Apple II family | [`Monitor.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Monitor.asm), [`Firmware.Original.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Firmware.Original.asm), [`Firmware.Enhanced.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Firmware.Enhanced.asm), [`Apple2cFirmware.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2cFirmware.asm), [`Apple2cSecondBank.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2cSecondBank.asm), [`CharacterGenerator.asm`](../src/Retrocore.Machines.Apple2/Roms/System/CharacterGenerator.asm), [`IIeEquates.asm`](../src/Retrocore.Machines.Apple2/Roms/System/IIeEquates.asm), [`MonitorEntries.asm`](../src/Retrocore.Machines.Apple2/Roms/System/MonitorEntries.asm), [`Apple2gsMonitor.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMonitor.asm), [`Apple2gsFirmware.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFirmware.asm), [`Apple2gsFunctions.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFunctions.asm), [`Apple2gsSamples.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSamples.asm), [`Apple2gsSerial.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSerial.asm), [`Apple2gsDisk35.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDisk35.asm), [`Apple2gsSmartPort.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSmartPort.asm), [`Apple2gsSelfTest.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSelfTest.asm), [`Apple2gsMemory.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMemory.asm), [`Apple2gsAppleTalk.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAppleTalk.asm), [`Apple2gsToolbox.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolbox.asm), [`Apple2gsSound.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSound.asm), [`Apple2gsAdb.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAdb.asm), [`Apple2gsSlots.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSlots.asm), [`Apple2gsLineEdit.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsLineEdit.asm), [`Apple2gsDialogManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsDialogManager.asm), [`Apple2gsScrapManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsScrapManager.asm), [`Apple2gsFontManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsFontManager.asm), [`Apple2gsListManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsListManager.asm), [`Apple2gsWindowManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsWindowManager.asm), [`Apple2gsMenuManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMenuManager.asm), [`Apple2gsControlManager.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsControlManager.asm), [`Apple2gsSane.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSane.asm), [`Apple2gsScheduler.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsScheduler.asm), [`Apple2gsToolCalls.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolCalls.asm), [`Apple2gsToolLocator.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsToolLocator.asm), [`Apple2gsMicrocontroller.asm`](../src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMicrocontroller.asm) | Original, Autostart, IIe, IIc (all four ROMs), IIc Plus, and IIgs (ROM 00, 01, and 03) Monitors (`$F800`–`$FFFF`), IIe `$C100`–`$CFFF` firmware, the IIc's and IIc Plus's `$C100`–`$CFFF` firmware and the second bank of the ROMs that have one (`$C100`–`$FFFF`), IIgs 80-column firmware (`$C300`–`$C3FF` and `$C800`–`$CFFF`), IIgs ROM 01 firmware functions (`$86BB`–`$C0FF`), serial firmware (`$4800`–`$55FF` and `$C100`–`$C2FF`), 3.5-inch disk firmware (`$5600`–`$653F`), SmartPort firmware (`$6540`–`$713F`), self-test (`$7140`–`$7FFF`), Memory Manager, RAM disk and Memory Peeker (`$0000`–`$1BFF`), AppleTalk (`$1C00`–`$3DFF`), sound tools (`$3E00`–`$47FF`), Apple Desktop Bus tools (`$8000`–`$86BA`), slot pages (`$C400`–`$C7FF`) and the rest of the Toolbox (all of bank `$FE`), IIgs ROM 03 LineEdit (`$4765`–`$6655` of bank `$FC`), Dialog (`$6656`–`$9381`), Scrap (`$9382`–`$9E1D`), Font (`$9E1E`–`$CB52`) and List Managers (`$E701`–`$FAEA`), the rest of ROM 03 in banks `$FC` to `$FF`, the IIgs's keyboard microcontroller's firmware (both chips), character/video ROMs (including MouseText), and shared equates/entry headers. |
| Apple II BASICs & utilities | [`AppleSoft.asm`](../src/Retrocore.Machines.Apple2/Roms/AppleSoft/AppleSoft.asm) / [`applesoft.mac`](../src/Retrocore.Machines.Apple2/Roms/AppleSoft/applesoft.mac), [`IntegerBasic.asm`](../src/Retrocore.Machines.Apple2/Roms/IntegerBasic/IntegerBasic.asm), [`ProgrammersAid.asm`](../src/Retrocore.Machines.Apple2/Roms/ProgrammersAid/ProgrammersAid.asm) | Applesoft II (native modules sharing [`Microsoft6502Basic/`](../src/Retrocore.Basic/Roms/Microsoft6502Basic), plus the MACRO-10 overlay over `m6502.asm`), Integer BASIC (with floating-point, Mini-Assembler, and SWEET16), and Programmer's Aid #1. |
| Apple II storage & cards | [`Boot16.asm`](../src/Retrocore.Machines.Apple2/Roms/DiskII/Boot16.asm), [`Sequencer16.asm`](../src/Retrocore.Machines.Apple2/Roms/DiskII/Sequencer16.asm), [`Boot13.asm`](../src/Retrocore.Machines.Apple2/Roms/DiskII/Boot13.asm), [`Sequencer13.asm`](../src/Retrocore.Machines.Apple2/Roms/DiskII/Sequencer13.asm), [`Dos33.asm`](../src/Retrocore.Machines.Apple2/Roms/Dos/Dos33.asm), [`Dos32.asm`](../src/Retrocore.Machines.Apple2/Roms/Dos/Dos32.asm), [`SoftCard/`](../src/Retrocore.Machines.Apple2/Roms/SoftCard), [`BlockController.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/BlockController.rom.asm), [`Disk35.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/Disk35.rom.asm), [`Disk35Controller.asm`](../src/Retrocore.Machines.Apple2/Roms/Disk35/Disk35Controller.asm), [`ProFile.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/ProFile.rom.asm), [`Mouse.rom.asm`](../src/Retrocore.Machines.Apple2/Roms/Mouse.rom.asm), [`SuperSerialCard.asm`](../src/Retrocore.Machines.Apple2/Roms/SuperSerial/SuperSerialCard.asm), [`GrapplerCard.asm`](../src/Retrocore.Machines.Apple2/Roms/Grappler/GrapplerCard.asm), [`Scsi/`](../src/Retrocore.Machines.Apple2/Roms/Scsi), [`Videoterm/`](../src/Retrocore.Machines.Apple2/Roms/Videoterm) | Disk II 16- and 13-sector boot ROMs and state sequencers ([DiskII.md](DiskII.md)), Apple DOS 3.3 and 3.2 ([Dos.md](Dos.md)), the boot sector and BIOS of Microsoft's SoftCard CP/M 2.20 and 2.20B ([SoftCard.md](conversions/SoftCard.md)), the Retrocore Block Controller's slot 7 ROM, Apple II 3.5 Disk Controller slot ROM and 341-0438-A EPROM, ProFile card ROM, Mouse card ROM, the Super Serial Card's ROM, the SDK's own firmware for the Grappler+, the Apple II SCSI Card's ROM ([Scsi.md](conversions/Scsi.md)), and the firmware and character generator of Videx's Videoterm ([Videoterm.md](conversions/Videoterm.md)). |
| Apple III | [`BootRom.asm`](../src/Retrocore.Machines.Apple3/Roms/BootRom.asm), [`SosKernel.asm`](../src/Retrocore.Machines.Apple3/Roms/Sos/SosKernel.asm), [`SosBoot.asm`](../src/Retrocore.Machines.Apple3/Roms/Sos/SosBoot.asm), [`Sos/Drivers/`](../src/Retrocore.Machines.Apple3/Roms/Sos/Drivers), [`BusinessBasic.asm`](../src/Retrocore.Machines.Apple3/Roms/BusinessBasic/BusinessBasic.asm), [`SoftCard3Prom.asm`](../src/Retrocore.Machines.Apple3/Roms/SoftCard3Prom.asm) | Apple III `$F000`–`$FFFF` boot ROM, SOS 1.3, 1.1 and 1.0 kernels, boot loader, and drivers ([Sos.md](Sos.md)), Business BASIC 1.0/1.1/1.2/1.23/1.3 ([BusinessBasic.md](BusinessBasic.md)), and SoftCard III PROM. |
| Apple Pascal | [`src/Retrocore.Pascal/Sdk/`](../src/Retrocore.Pascal/Sdk) | Apple Pascal p-machine interpreter, system, and 1.3 compiler SDK sources ([Pascal.md](Pascal.md)). |
| TRS-80 Models I, III, 4, and II | [`Level2.asm`](../src/Retrocore.Machines.Trs80/Roms/Level2.asm), [`Level1.asm`](../src/Retrocore.Machines.Trs80/Roms/Level1.asm), [`CharacterGenerator.asm`](../src/Retrocore.Machines.Trs80/Roms/CharacterGenerator.asm), [`CharacterGeneratorKit.asm`](../src/Retrocore.Machines.Trs80/Roms/CharacterGeneratorKit.asm), [`Model3.asm`](../src/Retrocore.Machines.Trs80/Roms/Model3.asm), [`Model4PBoot.asm`](../src/Retrocore.Machines.Trs80/Roms/Model4PBoot.asm), [`Model2Boot.asm`](../src/Retrocore.Machines.Trs80/Roms/Model2Boot.asm), [`Model3CharacterGenerator.asm`](../src/Retrocore.Machines.Trs80/Roms/Model3CharacterGenerator.asm), [`Model2CharacterGenerator.asm`](../src/Retrocore.Machines.Trs80/Roms/Model2CharacterGenerator.asm) | Model I Level II (1.2/1.3) and Level I BASIC and fonts (stock and lowercase kit), Model III/4 ROMs and Level I, Model 4P boot ROM, Model II boot ROMs (versions 1, 2, 3, and 5), and character generators. |
| TRS-80 Color Computer | [`ColorBasic.asm`](../src/Retrocore.Machines.Coco/Roms/ColorBasic.asm), [`ExtendedBasic.asm`](../src/Retrocore.Machines.Coco/Roms/ExtendedBasic.asm), [`DiskBasic.asm`](../src/Retrocore.Machines.Coco/Roms/DiskBasic.asm), [`Coco3.asm`](../src/Retrocore.Machines.Coco/Roms/Coco3.asm) | Color BASIC 1.0–1.3, Extended Color BASIC 1.0–1.1, Disk Extended Color BASIC 1.0–1.1, and the CoCo 3's Extended Color BASIC 2.0 / Super Extended BASIC ROM; with `CLONE` ([`CloneEquates.asm`](../src/Retrocore.Machines.Coco/Roms/CloneEquates.asm)), the CP 400's, MX-1600's, Color 64's, CD-6809's, Micro-SEP 1600's (with [`SpanishBasic.asm`](../src/Retrocore.Machines.Coco/Roms/SpanishBasic.asm)) and Micro-SEP Model 3's, and the CP 450's and CD-6809's Disk BASIC (with [`Cp450.asm`](../src/Retrocore.Machines.Coco/Roms/Cp450.asm) and [`Ados.asm`](../src/Retrocore.Machines.Coco/Roms/Ados.asm)). |
| Dragon | [`DragonBasic.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/DragonBasic.asm), [`DragonDos.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/DragonDos.asm), [`CharacterGenerator.asm`](../src/Retrocore.Machines.Coco/Roms/Dragon/CharacterGenerator.asm) | The BASIC of the Dragon 32, 64, 200 (and the Tano) and 200-E, and of the 64K mode of each but the 32, DragonDOS 1.0, SuperDOS E7T (with `SUPERDOS`), and the 200-E's character ROM. |
| BBC Micro | [`Mos.asm`](../src/Retrocore.Machines.Acorn/Roms/Mos.asm), [`BbcBasic.asm`](../src/Retrocore.Machines.Acorn/Roms/BbcBasic.asm), [`Dnfs.asm`](../src/Retrocore.Machines.Acorn/Roms/Dnfs.asm), [`Saa5050.asm`](../src/Retrocore.Machines.Acorn/Roms/Saa5050.asm) | MOS 1.20, BBC BASIC II, DNFS 1.20 (Acorn DFS and Econet), and SAA5050 teletext character ROM. |
| Commodore PET | [`Basic1.asm`](../src/Retrocore.Machines.Commodore/Roms/Basic/Basic1.asm), [`Basic2.asm`](../src/Retrocore.Machines.Commodore/Roms/Basic/Basic2.asm), [`Basic4.asm`](../src/Retrocore.Machines.Commodore/Roms/Basic/Basic4.asm), [`Editor1.asm`](../src/Retrocore.Machines.Commodore/Roms/Basic1/Editor1.asm)–[`Kernal4.asm`](../src/Retrocore.Machines.Commodore/Roms/Basic4/Kernal4.asm), [`CharacterGenerator.asm`](../src/Retrocore.Machines.Commodore/Roms/CharacterGenerator.asm) | PET BASIC 1, 2, and 4 (sharing Microsoft 6502 BASIC modules with Applesoft; MACRO-10 overlays remain selectable), screen editors, kernals, machine-language monitor, and 901447-08/-10 character ROMs (plus [`Vic20/`](../src/Retrocore.Machines.Commodore/Roms/Vic20) BASIC, Kernal, and character ROM sources). |
| Atari 400, 800, XL and XE | [`Os.asm`](../src/Retrocore.Machines.Atari/Roms/Os.asm), [`OsXl.asm`](../src/Retrocore.Machines.Atari/Roms/OsXl.asm), [`FloatingPoint.asm`](../src/Retrocore.Machines.Atari/Roms/FloatingPoint.asm), [`AtariBasic.asm`](../src/Retrocore.Machines.Atari/Roms/AtariBasic.asm), [`Atari810.asm`](../src/Retrocore.Machines.Atari/Roms/Atari810.asm), [`Atari1050.asm`](../src/Retrocore.Machines.Atari/Roms/Atari1050.asm), [`Dos2.asm`](../src/Retrocore.Machines.Atari/Roms/Dos2.asm), [`ExecutableLoader.rom.asm`](../src/Retrocore.Machines.Atari/Roms/ExecutableLoader.rom.asm), [`SerialBootstrap.rom.asm`](../src/Retrocore.Machines.Atari/Roms/SerialBootstrap.rom.asm), [`SerialHandler.rom.asm`](../src/Retrocore.Machines.Atari/Roms/SerialHandler.rom.asm) | Atari OS (rev. A, rev. B, and PAL), XL OS (600XL, 800XL, 800XE and 1200XL), floating-point package, Atari BASIC (rev. A, B, and C), 810 disk drive firmware (rev. B and C), 1050 disk drive firmware (rev. H, J, K and L), DOS 2.0S, `.xex` loader, and Retrocore's own 850 Interface Module bootstrap and `R:` handler. |
| MITS Altair 8800 | [`Dbl.asm`](../src/Retrocore.Machines.Altair/Roms/Dbl.asm), [`Mdbl.asm`](../src/Retrocore.Machines.Altair/Roms/Mdbl.asm), [`Dbl33.asm`](../src/Retrocore.Machines.Altair/Roms/Dbl33.asm), [`Mbl.asm`](../src/Retrocore.Machines.Altair/Roms/Mbl.asm), [`Hdbl.asm`](../src/Retrocore.Machines.Altair/Roms/Hdbl.asm) | Disk Boot Loader (DBL, and its early 3.3), Minidisk Boot Loader (MDBL), Multi-Boot Loader (MBL) and Hard Disk Boot Loader (HDBL) PROMs, with the names of their published disassemblies as historical names ([conversion log](conversions/AltairProms.md)). |
| North Star MDS-A | [`NorthStarBoot.asm`](../src/Retrocore.Machines.S100/Roms/NorthStarBoot.asm) | The boot PROM on the Altair's North Star disk controller ([conversion log](conversions/NorthStarBoot.md)). |
| IMSAI 8080 | [`Fifware.asm`](../src/Retrocore.Machines.Imsai/Roms/Fifware.asm), [`Viorom.asm`](../src/Retrocore.Machines.Imsai/Roms/Viorom.asm), [`VioCharacters.asm`](../src/Retrocore.Machines.Imsai/Roms/VioCharacters.asm), [`Scs1.asm`](../src/Retrocore.Machines.Imsai/Roms/Scs1.asm), [`Basic4K.asm`](../src/Retrocore.Machines.Imsai/Roms/Basic4K.asm), [`Basic8K.asm`](../src/Retrocore.Machines.Imsai/Roms/Basic8K.asm), [`CpmBoot.asm`](../src/Retrocore.Machines.Imsai/Roms/CpmBoot.asm), [`CpmBios.asm`](../src/Retrocore.Machines.Imsai/Roms/CpmBios.asm) | The firmware of the FIF floppy system's own 8080, Rev. 3, with the names of its published listing as historical names ([conversion log](conversions/Fifware.md)), and the VIO-C video board's firmware, with those of IMSAI's source, and character generator ([conversion log](conversions/Viorom.md)). Programs that a launch's `software` starts: the Self-Contained System SCS-1 ([conversion log](conversions/Scs1.md)), and 4K and 8K BASIC, or 9K with `LARGE = 1` ([conversion log](conversions/ImsaiBasic.md)). And BOOT and the BIOS of its CP/M 1.31 ([conversion log](conversions/ImsaiCpm.md)), which are on its disks and only checked against them. |
| Processor Technology Sol-20 and Sol-10 | [`Solos.asm`](../src/Retrocore.Machines.Sol/Roms/Solos.asm) | SOLOS 1.3, the machines' standard 2K ROM (`$C000`–`$C7FF`), with the names of its published listing as historical names ([conversion log](conversions/Solos.md)). A launch builds it from the SDK's source when no dump is present ([guide](Sol.md)). |
| Ohio Scientific | [`Monitor65A.asm`](../src/Retrocore.Machines.Osi/Roms/Monitor65A.asm), [`Monitor65V.asm`](../src/Retrocore.Machines.Osi/Roms/Monitor65V.asm), [`Boot.asm`](../src/Retrocore.Machines.Osi/Roms/Boot.asm), [`Monitor68A2.asm`](../src/Retrocore.Machines.Osi/Roms/Monitor68A2.asm), [`Hardware.asm`](../src/Retrocore.Machines.Osi/Roms/Hardware.asm) | The 6502's 65A serial monitor PROM (`$FE00`), its 65V video monitor (`$FE00`, for the 440 board's keyboard, or the Mod 2 with `POLLED_KEYBOARD = 1`) and the 510 CPU board's H/D/M boot PROM (`$FF00`), and the 6800's 68A2 serial monitor PROM (`$FF00`) or 68A 8K (`$FE00`, `MONITOR_PAGE = $FE`), the monitors for the Model 400 Superboard ([guide](Osi400.md)) and the boot PROM for the 510 board, with the ACIA, disk PIA and screen addresses they share. The Model 400 machines (`Osi400M6502Machine`, `Osi400M6800Machine`) run the serial monitors. |
| Kaypro II and 4 | [`Kaypro2.asm`](../src/Retrocore.Machines.Kaypro/Roms/Kaypro2.asm), [`Kaypro2CharacterGenerator.asm`](../src/Retrocore.Machines.Kaypro/Roms/Kaypro2CharacterGenerator.asm), [`Ccp.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/Ccp.asm), [`Bdos.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/Bdos.asm), [`KayproBios.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/KayproBios.asm), [`KayproBootRecord.asm`](../src/Retrocore.Machines.Kaypro/Roms/Cpm/KayproBootRecord.asm), [`Mbasic.asm`](../src/Retrocore.Machines.Kaypro/Roms/Mbasic/Mbasic.asm) | Monitor ROMs 81-149C and the Kaypro 4's 81-232, character generator 81-146A, CP/M 2.2, and CP/M MBASIC 5.21 (`MBASIC.COM`). |
| Apple Lisa | [`BootRom.asm`](../src/Retrocore.Machines.Lisa/Roms/BootRom.asm), [`VideoStateProm.asm`](../src/Retrocore.Machines.Lisa/Roms/VideoStateProm.asm), [`CopRom.asm`](../src/Retrocore.Machines.Lisa/Roms/CopRom.asm) with [`Cop421.asm`](../src/Retrocore.Machines.Lisa/Roms/Cop421.asm), [`FloppyStateProm.asm`](../src/Retrocore.Machines.Lisa/Roms/FloppyStateProm.asm), [`FloppyRom.asm`](../src/Retrocore.Machines.Lisa/Roms/FloppyRom.asm), [`SunFloppyRom.asm`](../src/Retrocore.Machines.Lisa/Roms/SunFloppyRom.asm) | The Lisa 2's 16K boot ROM, revision H (`$FE0000`–`$FE3FFF`), in modules after Apple's files plus the data ([naming log](conversions/LisaBootRom.md)); the video state PROM (341-0229-A), the COP421 firmware (341-0064A, with macros for the COP421's instructions), the floppy disk state machine PROM (341-0172-A), and the floppy disk controller's 6504 program (341-0290-B, and Sun Remarketing's 341-8003-B for its 800K drive). |
| Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic | [`LowMemory.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory.asm), [`LowMemory128KRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory128KRom.asm), [`LowMemory256KRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/LowMemory256KRom.asm), [`PlusRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/PlusRom.asm), [`Rom64K.asm`](../src/Retrocore.Machines.Macintosh/Roms/Rom64K.asm), [`SeRom.asm`](../src/Retrocore.Machines.Macintosh/Roms/SeRom.asm), [`AdbTransceiver.asm`](../src/Retrocore.Machines.Macintosh/Roms/AdbTransceiver.asm), [`Pic1654.asm`](../src/Retrocore.Machines.Macintosh/Roms/Pic1654.asm), [`ScsiDriver.asm`](../src/Retrocore.Machines.Macintosh/Roms/ScsiDriver.asm) | The system's low-memory globals by *Inside Macintosh*'s names, which the debugger shows; and the Plus's ROM, which the 512K enhanced has too ([log](conversions/MacPlusRom.md)), and the 128K's and 512K's ([log](conversions/Mac64KRom.md)), and the SE's, SE FDHD's and Classic's, the last without the startup disk in it, with the firmware of their Apple Desktop Bus transceiver and the PIC1654's instructions as macros ([log](conversions/MacSeRom.md)); and Apple's driver for SCSI hard disks ([log](conversions/MacScsiDriver.md)). A launch builds the ROMs when there is no dump. |
| Atari ST | [`SystemVariables.asm`](../src/Retrocore.Machines.AtariST/Roms/SystemVariables.asm), [`BootRom.asm`](../src/Retrocore.Machines.AtariST/Roms/BootRom.asm), [`Tos.asm`](../src/Retrocore.Machines.AtariST/Roms/Tos.asm), [`IntelligentKeyboard.asm`](../src/Retrocore.Machines.AtariST/Roms/IntelligentKeyboard.asm) | The names of TOS's system variables; the first 520STs' 16K boot ROM (`$FC0000`–`$FC3FFF`), which starts a disk that brings TOS ([conversion log](conversions/AtariStBootRom.md)); and the program of the keyboard's HD6301 (`$F000`–`$FFFF`) ([conversion log](conversions/IntelligentKeyboard.md)), both in modules; and TOS from 1.00 to 2.06 in modules too, the BIOS, GEMDOS, the VDI, the AES and the Desktop (`$FC0000`–`$FEFFFF`, from 1.06 on `$E00000`–`$E3FFFF`) ([conversion log](conversions/AtariStTos.md)). A launch builds each of the three when there is no dump of it. |
| TRS-80 Model 100 | [`Model100.asm`](../src/Retrocore.Machines.Trs80Model100/Roms/Model100.asm) | The Model 100's and Tandy 102's ROM (`MODEL` 100 or 102), named in part ([naming log](conversions/Model100.md)). |
| TI-99/4A and TI-99/4 | [`Ti99Console.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Console.asm) | The console's 8K ROM (`$0000`–`$1FFF`): the GPL interpreter, the keyboard scan, floating point, the cassette routines and TI BASIC's fast parts; with `TI99_4` 1 the TI-99/4's, whose keyboard scan is in [`Ti994Keyboard.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti994Keyboard.asm) ([naming log](conversions/Ti99Console.md)). |
| TI-99/4A and TI-99/4 | [`Ti99Monitor.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Monitor.asm) | The console's GROM 0 (`G$0000`–`G$17FF`), and with `QI` 1 the 99/4QI's, in GPL: the title screen, the menu, the character sets, the functions of floating point and the cassette's routines; with `TI99_4` 1 the TI-99/4's, whose Equation Calculator is in [`Ti994Calculator.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti994Calculator.asm) ([naming log](conversions/Ti99Monitor.md)). |
| TI-99/4A and TI-99/4 | [`Ti99Basic.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Basic.asm) | The console's GROMs 1 and 2 (`G$2000`–`G$37FF`, `G$4000`–`G$57FF`), in GPL: TI BASIC, but for the parts in the console ROM; with `TI99_4` 1 the TI-99/4's ([naming log](conversions/Ti99Basic.md)). |
| TI-99/4A disk controller | [`Ti99Disk.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Disk.asm) | The Peripheral Expansion System card's 8K device service routine (`$4000`–`$5FFF`): files on the drives DSK1 to DSK3, the catalog, the subprograms the Disk Manager calls and the 1771's sectors and format ([naming log](conversions/Ti99Disk.md)). A launch builds it when there is no dump. |
| TI-99/4A RS232 card | [`Ti99Rs232.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Rs232.asm) | The Peripheral Expansion System card's 4K device service routine (`$4000`–`$4FFF`): the serial ports RS232/1 to RS232/4 and the parallel ports PIO and PIO/2 ([naming log](conversions/Ti99Rs232.md)). A launch builds it when there is no dump. |
| TI-99/4A CorComp disk controller | [`Ti99CorComp.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99CorComp.asm) | The 16K device service routine of CorComp's double-density cards, in two banks: `CORCOMP` 1989, the usual version, or 1986 ([conversion log](conversions/Ti99CorComp.md)). A launch builds it when there is no dump. |
| TI-99/4A Myarc disk controllers | [`Ti99Myarc.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Myarc.asm), [`Ti99Hfdc.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Hfdc.asm) | The DDCC-1's 8K device service routine, in two banks ([conversion log](conversions/Ti99Myarc.md)), and the Hard and Floppy Disk Controller's 16K, in four ([conversion log](conversions/Ti99Hfdc.md)). They and CorComp's share TI's loader for assembly programs, [`Ti99Utilities.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Utilities.asm). A launch builds them when there is no dump. |
| TI-99/4A Speech Synthesizer | [`Ti99Speech.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99Speech.asm) | The resident vocabulary's 32K, in two speech ROMs: the table of words and the frames of their speech ([conversion log](conversions/Ti99Speech.md)). A launch builds it when there is no dump. |
| TI-99/4A TI Extended BASIC | [`Ti99ExtendedBasic.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99ExtendedBasic.asm), [`Ti99ExtendedBasicRom.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99ExtendedBasicRom.asm) | The cartridge's four GROMs, in GPL, and its 12K of ROM, in two banks from `$7000`, version 110 ([conversion log](conversions/Ti99ExtendedBasic.md)). A launch's `tiExtendedBasic`, or a `basic` for it, puts in the build. |
| TI-99/4A P-Code card | [`Ti99PcodeInterpreter.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99PcodeInterpreter.asm), [`Ti99PcodeSystem.asm`](../src/Retrocore.Machines.Ti99/Roms/Ti99PcodeSystem.asm) | The card's 12K of ROM, the p-machine's interpreter, and its eight GROMs, the UCSD p-System IV.0's operating system in p-code ([conversion log](conversions/Ti99Pcode.md)). A launch's `pcodeCard` uses the build without the dumps. |
| MSX (Spectravideo SVI-728, Yamaha CX5M and CX5MU, Philips NMS 8250, Panasonic FS-A1WX and FS-A1ST) | [`Msx.asm`](../src/Retrocore.Machines.Msx/Roms/Msx.asm) | The 32K ROM (`$0000`–`$7FFF`), the MSX BIOS and MSX BASIC 1.0 to 4.0, in modules in the `Bios` and `Basic` folders ([conversion log](conversions/Msx.md)); `MODEL` chooses the computer. A launch builds it when there is no dump. |
| MSX extension ROM (Philips NMS 8250, Panasonic FS-A1WX and FS-A1ST) | [`ExtensionRom.asm`](../src/Retrocore.Machines.Msx/Roms/ExtensionRom.asm) | The 16K ROM (`$0000`–`$3FFF`, in a slot of its own) that an MSX2 and later has beside `Msx.asm`'s: the V9938's screens, the clock chip and the statements for them, in modules in the `Extension` folder ([conversion log](conversions/MsxExtension.md)); `MODEL` chooses the computer, as in `Msx.asm`. A launch builds it when there is no dump. |
| MSX2+ and MSX turbo R (Panasonic FS-A1WX and FS-A1ST) | [`KanjiDriver.asm`](../src/Retrocore.Machines.Msx/Roms/KanjiDriver.asm), [`FmMusic.asm`](../src/Retrocore.Machines.Msx/Roms/FmMusic.asm) and [`KanjiCharacters.asm`](../src/Retrocore.Machines.Msx/Roms/KanjiCharacters.asm) | The 32K Kanji driver (`$4000`–`$BFFF`), the 16K FM music (`$4000`–`$7FFF`) and the 256K Kanji ROM, in modules in the `Kanji`, `Music` and `Characters` folders ([conversion log](conversions/MsxPanasonic.md)); `MODEL` chooses the computer. A launch builds them when there are no dumps, and the debugger shows the first two. |
| The Yamaha CX5M's FM unit | [`FmUnit.asm`](../src/Retrocore.Machines.Msx/Roms/FmUnit.asm) | The SFG-05's 32K ROM (`$0000`–`$7FFF`), the Music BIOS and the program of `CALL MUSIC`, in modules in the `FmUnit` folder ([conversion log](conversions/MsxFmUnit.md)). A launch builds it when there is no dump. |
| MSX disk interfaces (National FS-CF351, Philips NMS 8250, Panasonic FS-A1WX and FS-A1ST) | [`DiskRom.asm`](../src/Retrocore.Machines.Msx/Roms/DiskRom.asm) | The 16K ROM (`$4000`–`$7FFF`), MSX-DOS 1, Disk BASIC and the driver, in modules in the `Disk` folder ([conversion log](conversions/MsxDisk.md)); `DRIVER` chooses the interface, for the FS-A1ST the last bank of its 64K. A launch builds it when there is no dump. |
| MSX-DOS2 (Panasonic FS-A1ST) | [`MsxDos2.asm`](../src/Retrocore.Machines.Msx/Roms/MsxDos2.asm) | The first three 16K banks of the 64K disk ROM (`$4000`–`$7FFF`), MSX-DOS 2.30's kernel, Disk BASIC and the driver, in modules in the `Dos2` folder ([conversion log](conversions/MsxDos2.md)). A launch builds it when there is no dump, and the debugger shows each bank's lines while it is there. |
| IBM PC and PC XT | [`PcBios.asm`](../src/Retrocore.Machines.Pc/Roms/Bios/PcBios.asm), [`CassetteBasic.asm`](../src/Retrocore.Machines.Pc/Roms/Basic/CassetteBasic.asm), [`CharacterRom.asm`](../src/Retrocore.Machines.Pc/Roms/Characters/CharacterRom.asm), [`EgaBios.asm`](../src/Retrocore.Machines.Pc/Roms/Ega/EgaBios.asm), [`VgaBios.asm`](../src/Retrocore.Machines.Pc/Roms/Vga/VgaBios.asm) | The 8K BIOS (`$FE000`–`$FFFFF`) of October 27, 1982, or with `VERSION` 1 or 2 those of April and October 1981, or with 4 or 5 the PC XT's of August and November 1982, Cassette BASIC C1.10 (`$F6000`–`$FDFFF`), or with `VERSION` 1 or 3 C1.00 or the PCjr's ([conversion log](conversions/CassetteBasic.md)), the character generator of the CGA and the MDA ([conversion log](conversions/PcBios.md)), the EGA's 16K BIOS (`$C0000`–`$C3FFF`, [conversion log](conversions/EgaBios.md)), and the VGA card's 24K one (`$C0000`–`$C5FFF`, [conversion log](conversions/VgaBios.md)). [The ROM library](Roms.md) builds their chips. |
| IBM PC XT of 1986 | [`XtBios.asm`](../src/Retrocore.Machines.Pc/Roms/XtBios/XtBios.asm) | The BIOS (`$F0000`–`$F5FFF` and `$FE000`–`$FFFFF`) of May 9, 1986, or with `VERSION` 1 that of January 10, with the PC's Cassette BASIC C1.10 between ([conversion log](conversions/XtBios.md)). [The ROM library](Roms.md) builds its two chips. |
| IBM PC XT's Fixed Disk Adapter | [`FixedDiskBios.asm`](../src/Retrocore.Machines.Pc/Roms/FixedDisk/FixedDiskBios.asm), [`FixedDiskBios1985.asm`](../src/Retrocore.Machines.Pc/Roms/FixedDisk1985/FixedDiskBios1985.asm) | The BIOSes (`$C8000`–`$C9FFF`) of August 16, 1982 ([conversion log](conversions/FixedDiskBios.md)), and of October 28, 1985, for the XT of 1986 ([conversion log](conversions/XtBios.md)). [The ROM library](Roms.md) builds them. |
| IBM PC AT | [`AtBios.asm`](../src/Retrocore.Machines.Pc/Roms/AtBios/AtBios.asm) | The BIOS (`$F0000`–`$F5FFF` and `$FE000`–`$FFFFF`) of November 15, 1985, or with `VERSION` 1 or 2 those of January 1984 and June 1985, with the PC's Cassette BASIC C1.10 between ([conversion log](conversions/AtBios.md)). [The ROM library](Roms.md) builds its two chips. With `ANY_SPEED` 1 it is for the [286 clone](IbmPcAt.md#the-286-clone), which IBM never made. |
| 286 clone | [`RetroBios.asm`](../src/Retrocore.Machines.Pc/Roms/RetroBios/RetroBios.asm) | Retrocore's own BIOS (`$F0000`–`$FFFFF`), which the clone runs unless its `bios` or `biosImage` names another. No ROM of anyone's has these bytes. |
| IBM PCjr | [`PcjrBios.asm`](../src/Retrocore.Machines.Pc/Roms/Pcjr/PcjrBios.asm) | The BIOS (`$F0000`–`$F5FFF` and `$FE000`–`$FFFFF`), with `CassetteBasic.asm`'s `VERSION` 3 between ([conversion log](conversions/PcjrBios.md)). The characters are the last set of the IBM PC's `CharacterRom.asm`. A launch builds them when there is no dump. |
| Tandy 1000 and 1000 SX | [`Tandy1000Bios.asm`](../src/Retrocore.Machines.Tandy1000/Roms/Bios/Tandy1000Bios.asm), [`Tandy1000Characters.asm`](../src/Retrocore.Machines.Tandy1000/Roms/Characters/Tandy1000Characters.asm) | The 16K BIOS (`$FC000`–`$FFFFF`) 01.02.00 of the 1000 SX, or with `VERSION` 1 the 1000's 01.01.00, and the video array's four sets of characters ([conversion log](conversions/Tandy1000Bios.md)). A launch builds them when there are no dumps. |
| Western Digital hard disk card | [`HardDiskBios.asm`](../src/Retrocore.Machines.Pc/Roms/HardDisk/HardDiskBios.asm) | The 8K BIOS (`$C8000`–`$C9FFF`) of the Tandy 1000's hard disk card, with its formatting program ([conversion log](conversions/HardDiskBios.md)). A launch with the card builds it when there is no dump. |
| ZX Spectrum, all models | [`Spectrum.asm`](../src/Retrocore.Machines.Spectrum/Roms/Spectrum.asm) | The 16K ROM (`$0000`–`$3FFF`), the operating system and Sinclair BASIC, in one module for each of its parts ([conversion log](conversions/Spectrum.md)). `MODEL` 0 is the 48K's and 16K's, 1 the 128's ROM 1, 2 the +2's and 3 the +2A's and +3's ROM 3. A launch builds these ROMs when there is no dump. |
| ZX Spectrum 128 and +2 | [`Spectrum128.asm`](../src/Retrocore.Machines.Spectrum/Roms/Spectrum128.asm) | ROM 0: the menu, the screen editor and 128 BASIC, with `MODEL` 1 or 2. |
| ZX Spectrum +2A and +3 | [`Plus3Editor.asm`](../src/Retrocore.Machines.Spectrum/Roms/Plus3Editor.asm), [`Plus3Syntax.asm`](../src/Retrocore.Machines.Spectrum/Roms/Plus3Syntax.asm), [`Plus3Dos.asm`](../src/Retrocore.Machines.Spectrum/Roms/Plus3Dos.asm) | ROM 0 with the editor and the factory's tests, ROM 1 with +3 BASIC, and ROM 2 with +3DOS. |
| ZX Interface 1 | [`Interface1.asm`](../src/Retrocore.Machines.Spectrum/Roms/Interface1/Interface1.asm) | Its 8K ROM (`$0000`–`$1FFF`): the Microdrives, the network, the serial port and their statements ([conversion log](conversions/Interface1.md)). `VERSION` 1 is the first interfaces', and 2 the later ones'. A launch builds these ROMs when there is no dump. |
| Jupiter Ace | [`JupiterAce.asm`](../src/Retrocore.Machines.JupiterAce/Roms/JupiterAce.asm) | The 8K ROM (`$0000`–`$1FFF`), FORTH with the keyboard, the screen and the tape, in one module for each of its parts ([conversion log](conversions/JupiterAce.md)). A launch builds it when there is no dump. |
| Sinclair ZX80 | [`Zx80.asm`](../src/Retrocore.Machines.Zx81/Roms/Zx80/Zx80.asm) | The 4K ROM (`$0000`–`$0FFF`), the picture and Sinclair BASIC with whole numbers, in one module for each of its parts ([conversion log](conversions/Zx80.md)). A launch builds it when there is no dump. |
| Sinclair ZX81, Timex Sinclair 1000 and 1500 | [`Zx81.asm`](../src/Retrocore.Machines.Zx81/Roms/Zx81.asm) | The 8K ROM (`$0000`–`$1FFF`), the picture and Sinclair BASIC, in one module for each of its parts ([conversion log](conversions/Zx81.md)). `VERSION` 1 to 3 are the ZX81's, 2 also the TS1000's, and 4 is the TS1500's. A launch builds these ROMs when there is no dump. |
| Amstrad CPC 464, 664 and 6128 | [`Firmware.asm`](../src/Retrocore.Machines.Cpc/Roms/Firmware/Firmware.asm) | The firmware, the lower 16K ROM (`$0000`–`$3FFF`), in one module for each of its packs ([conversion log](conversions/AmstradCpc.md)); `MODEL` chooses the computer. The debugger shows it where a machine runs that ROM. |
| Amstrad CPC 464, 664 and 6128 | [`Basic.asm`](../src/Retrocore.Machines.Cpc/Roms/Basic/Basic.asm) | Locomotive BASIC, the upper 16K ROM (`$C000`–`$FFFF`): version 1.0 for the 464, and 1.1 for the 664 and 6128 ([conversion log](conversions/AmstradCpc.md)), with the same `MODEL`. |
| Amstrad CPC 464 with the DDI-1, 664 and 6128 | [`Amsdos.asm`](../src/Retrocore.Machines.Cpc/Roms/Amsdos/Amsdos.asm) | The disk drives' 16K ROM (`$C000`–`$FFFF`): AMSDOS, the BIOS of CP/M 2.2 and routines of Dr. LOGO ([conversion log](conversions/AmstradCpc.md)). Without dumps a launch builds this ROM and the other two. |
| ColecoVision and Coleco Adam | [`Os7.asm`](../src/Retrocore.Machines.Coleco/Roms/Os7.asm) | OS7, the ColecoVision's 8K ROM (`$0000`–`$1FFF`), which the Adam also has, with Coleco's names ([naming log](conversions/Os7.md)). |
| Coleco Adam | [`Eos.asm`](../src/Retrocore.Machines.Coleco/Roms/Eos.asm) | EOS 6, the Adam's operating system (`$E000`–`$FFFF` in RAM, where SmartWriter copies it from the first half of its chip), with Coleco's names ([naming log](conversions/Eos.md)). |
| Coleco Adam | [`SmartWriter.asm`](../src/Retrocore.Machines.Coleco/Roms/SmartWriter.asm) | SmartWriter revision 57, the Adam's word processor and boot code (`$0000`–`$7FFF`: its three ROMs and the second half of EOS's chip), named by the SDK ([naming log](conversions/SmartWriter.md)). |
| Coleco Adam | [`Master.asm`](../src/Retrocore.Machines.Coleco/Roms/Master.asm), [`Keyboard.asm`](../src/Retrocore.Machines.Coleco/Roms/Keyboard.asm), [`Printer.asm`](../src/Retrocore.Machines.Coleco/Roms/Printer.asm), [`DataPack.asm`](../src/Retrocore.Machines.Coleco/Roms/DataPack.asm), [`Disk.asm`](../src/Retrocore.Machines.Coleco/Roms/Disk.asm) | The 6801s' firmware: the ADAMnet master's, the keyboard's, the printer's and the Digital Data Pack drive's 2K ROMs (`$F800`–`$FFFF`) and the disk drive's 4K (`$F000`–`$FFFF`), named by the SDK ([naming logs](conversions/Master.md), [keyboard](conversions/Keyboard.md), [printer](conversions/Printer.md), [Data Pack](conversions/DataPack.md), [disk](conversions/Disk.md)). |
| Coleco Adam | [`SmartBasic.asm`](../src/Retrocore.Machines.Coleco/Roms/SmartBasic.asm) | SmartBASIC 1.0, the Adam's BASIC (`$0100`–`$70FF`, the file `BASICPGM` on its Data Pack), named by the SDK ([naming log](conversions/SmartBasic.md)). |
