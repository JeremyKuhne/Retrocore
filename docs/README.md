# The guides

New to Retrocore? The [web site](https://jeremykuhne.github.io/Retrocore/) has short pages for getting started, with the
app or in VS Code. These guides have the depth.

## Installing

| Install | How |
| --- | --- |
| **Retrocore Desktop** | Download it for Windows, macOS or Linux from the [latest release](https://github.com/JeremyKuhne/Retrocore/releases/latest). [Desktop.md](Desktop.md#updates) says what each file needs, and how to open it while it isn't signed. |
| **VS Code extension** | Search for **Retrocore** in VS Code's Extensions view, or run `code --install-extension KlutzyNinja.retrocore`. It needs VS Code 1.140 or later and the .NET 11 runtime, which it offers to install. |
| **`retrocore` command** | `dotnet tool install --global KlutzyNinja.Retrocore`, with the [.NET 11 SDK](https://dotnet.microsoft.com/download/dotnet/11.0). It builds, tests and creates projects, assembles and disassembles, converts BASIC programs, and works with disk images and media libraries. |

[Development.md](Development.md#building-and-testing) says how to build them from this repository.

## By subject

### Using Retrocore

- [VS Code extension guide](VSCode.md)
- [Breakpoints](Breakpoints.md) and [memory views](Memory.md)
- [Retrocore Desktop](Desktop.md) and [machine files](MachineFiles.md)
- [Devices and media](Devices.md), [disk images](DiskImages.md) and [media libraries](Libraries.md)
- [Printers](Printers.md), [KoalaPad](KoalaPad.md), [Ad Lib card](AdLib.md), [MIDI card](Mpu401.md), and [MT-32 and LAPC-I](Mt32.md)

### Writing programs

- [The SDK](Sdk.md) and its [headers, memory maps and environments](../sdk/1/README.md)
- [Native assembly](NativeAssembly.md), [documentation comments](DocComments.md),
  [assembly style](AssemblyStyle.md) and [static analysis](StaticAnalysis.md)
- [Apple DOS](Dos.md), [Apple Pascal](Pascal.md), [Pascal style](PascalStyle.md) and
  [BCPL for the Alto](AltoBcpl.md)

### How the machines work

- [The ROM library](Roms.md): where ROMs come from, ROM sets, and building and debugging ROMs of your own
- [Cycles and bus arbitration](MachineTiming.md) and the [Disk II controller](DiskII.md)
- Processors: [8080 and 8085](I8080.md), [6809 and 6309](M6809.md), [68030](M68030.md)
- Hardware documents and findings: [Apple IIc](Apple2cHardware.md), [Apple IIgs](AppleIIgsHardware.md),
  [Macintosh](MacintoshHardware.md) and [Xerox Alto](XeroxAltoHardware.md)

### Working on Retrocore

- [Development](Development.md): building, testing, Native AOT, external test files, the projects and the list of
  system sources
- [Converting sources](ConvertingSources.md), the [conversion logs](conversions/README.md) and the
  [bibliography](Bibliography.md)
- [Debug adapter automation](DebugAdapter.md) and the [performance ledger](CoreOptimization.md)
- [Plans and design notes](backlog)

## Machines

All of these run in both VS Code and Retrocore Desktop. Each guide covers the hardware, media, ROMs and debugging.

### 6502 family

- [Apple-1](Apple1.md)
- [Apple II, II Plus, IIe (original and enhanced), IIc and IIc Plus](Apple2.md), with a Z80 SoftCard as an option
  on models with slots
- [Apple IIgs](AppleIIgs.md) (65C816)
- [Apple III and III Plus](Apple3.md), with [SOS](Sos.md), [Business BASIC](BusinessBasic.md) and the
  SoftCard ///
- [Atari 400, 800, 1200XL, 600XL, 800XL, 65XE and 130XE](Atari800.md)
- [BBC Micro Model A and Model B](BbcMicro.md)
- [Commodore PET 2001 and 4032](Pet.md), [VIC-20](Vic20.md), [64](C64.md) and
  [128](C128.md) (with its Z80)
- [Ohio Scientific Model 400](Osi400.md), with a 6502 or a Motorola 6800

### Z80, 8080 and 8085

- [Amstrad CPC 464, 664 and 6128](AmstradCpc.md)
- [ColecoVision](ColecoVision.md) and [Coleco Adam](ColecoAdam.md)
- [IMSAI 8080](Imsai8080.md) (8080)
- [Processor Technology Sol-20 and Sol-10](Sol.md) (8080A)
- [Kaypro II and 4](Kaypro.md)
- [MITS Altair 8800](Altair8800.md) (8080)
- [MSX](Msx.md): Spectravideo SVI-728 and Yamaha CX5M (MSX), Philips NMS 8250 (MSX2), Panasonic FS-A1WX (MSX2+) and
  Panasonic FS-A1ST (MSX turbo R, with an R800 beside its Z80)
- [TRS-80 Model I](Trs80ModelI.md), [Model III, 4, 4P, II, 12 and 16](Trs80Model3And2.md) (the 16's Z80 side
  only)
- [TRS-80 Model 100 and Tandy 102](Trs80Model100.md) (80C85)
- [ZX Spectrum 16K, 48K, 128, +2, +2A and +3](Spectrum.md)
- [ZX81, ZX80 and Timex Sinclair 1000 and 1500](Zx81.md)
- [Jupiter Ace](JupiterAce.md), with FORTH in its ROM

### 6809

- [TRS-80 Color Computer 1, 2 and 3, and Brazilian and Mexican clones](Coco.md), with a 6809E or Hitachi 6309E
- [Dragon 32, 64, 200 and 200-E, and Tano Dragon 64](Dragon.md), with a 6809E or Hitachi 6309E

### 8088 and 80286

- [IBM PC](IbmPc.md), [PC XT](IbmPc.md#the-pc-xt), [PC AT](IbmPcAt.md) (80286), a [286 clone](IbmPcAt.md#the-286-clone) at up to 25 MHz, and [PCjr](Pcjr.md)
- [Tandy 1000 and 1000 SX](Tandy1000.md)

### 68000

- [Apple Lisa 2](Lisa.md)
- [Atari ST, Mega ST, STacy, STE and Mega STE](AtariST.md)
- [Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic](Macintosh.md)

### Other processors

- [TI-99/4A, 99/4QI and 99/4](Ti99.md) (TMS 9900)
- [Xerox Alto I and II](XeroxAlto.md) (a microcoded processor built from TTL parts)

Some machines need software that you supply before they do much. The Altair, Alto, Kaypro, Lisa and Macintosh, for
example, start their systems from disk, tape or memory images. Each guide says what its machine needs.

## What makes it different

Developing for an old computer usually takes an emulator, a cross-assembler, disk utilities and a monitor that shows
only hex once a program calls the system. In Retrocore the emulators, assemblers, editor support, debugger and system
sources are built to work together.

### System sources you can step into

The repository holds documented assembly source for the machines' ROMs, BASICs, character generators and controller
firmware, and for operating systems such as Apple DOS 3.2 and 3.3, Apple III SOS and Acorn's DFS. Tests check each
build's SHA-256, so what a source covers assembles to the same bytes as the original.

- **Debugging doesn't stop at the ROM.** Step from your program into `$FDED` on an Apple II, a BASIC routine or a device
  driver, and you are in its source, with comments, scopes, hovers and a call stack. This works with the build of
  these sources and with your own ROM dumps, wherever their bytes match.
- **It runs from the sources too.** Without ROM files of your own, every machine runs ROMs built from the
  sources. Each guide says what that leaves out, such as the Macintosh Classic's built-in disk and the Panasonic MSX
  computers' built-in programs.

[Development.md](Development.md#sdk-system-and-rom-sources) lists the sources for each platform.

### Readable code that keeps its history

The sources are written for developers who know modern tools and are new to the old platform
([ConvertingSources.md](ConvertingSources.md)). Routines, structures and hardware locations have full-word names,
such as `CharacterOut` and `CallFileManager`, and `;;` comments explain the machine as well as the code.

In a converted source, the names that the original manuals and listings used are kept in `;; Also:` sections, with
citations. Old listings still assemble, and you can look up a routine by either name.

Many sources, such as SOS and the BBC Micro's, aren't converted yet, and a few are only partly named. The
[conversion logs](conversions/README.md) list the ones done so far.

### Editor support for assembly, BASIC and Pascal

- **Assembly:** four dialects: Retrocore's [native syntax](NativeAssembly.md), which reads the same on every
  processor family; `ca65`, with macros, structures and single-object `ld65`-style linking; Merlin 8/Pro and
  Merlin 32; and MACRO-10, for Microsoft's 6502 BASIC source. As you type you get diagnostics, completion, go to
  definition, find all references and symbol search, across your code and the SDK's sources. Hovers show
  [`;;` documentation](DocComments.md), flags, addressing modes, cycles and the bytes a line emits.
- **BASIC:** highlighting, diagnostics, hovers, completion and renumbering for many machines' own dialects. Open
  tokenized programs and TRS-80 Model I tapes as text, or edit the program in a running machine and save it back to its
  memory. In source files you can leave out line numbers and use labels instead.
- **Apple Pascal:** run it on the Apple II and Apple III, inspect its p-code, and decompile code files to Pascal that
  the same version of Apple's compiler normally turns back into the same p-code ([Pascal.md](Pascal.md)).

### Debugging the whole machine

- **Several levels at once:** machine code, BASIC and Pascal appear as separate threads in one session. Step from a
  BASIC `CALL` or `USR` into machine code, through macro expansions, and into ROM and operating system source.
- **[Breakpoints](Breakpoints.md)** on source lines, on reads and writes of memory, on a BASIC variable's changes,
  and on some machines on I/O ports, system calls or the video beam's position.
- **[Memory](Memory.md):** inspect, search, edit and freeze RAM, bank by bank, without setting off soft switches.
  Source is shown for an address only while the memory there matches the assembled bytes, so switching banks or
  overwriting code never shows the wrong lines.
- **Cycles and contracts:** see the cycles each line and call took, and stop when a routine changes a register that its
  `;; Keeps:` comment promises to preserve.

### One project, several machines

A `retrocore.json` project names its sources and target machines. The [SDK](Sdk.md) has headers, memory maps
and project templates for the 6502 family, Z80, 6809, 8088 and TMS 9900. `retrocore build` checks that nothing lands in
reserved memory and writes a disk, tape or binary for each target, and `retrocore test` plays a project's transcripts on
the emulated machines.

[`sample/adventure`](../sample/adventure/README.md) is a Scott Adams adventure interpreter that builds from one 6502 core
for the Apple-1, Apple II, Apple III, PET and BBC Micro.
