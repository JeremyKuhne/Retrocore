# Retrocore

Retrocore brings modern development tools to classic computers. One .NET codebase holds:

- **Emulators** for about 90 models, from the Apple-1 to the Macintosh Classic, with cycle-level timing;
- **Language tools** for assembly, BASIC and Apple Pascal;
- **A source-level debugger** for the whole machine, its ROMs and operating systems included;
- **An SDK** that builds one program for several machines.

The machines run in VS Code or in a standalone app, Retrocore Desktop.

[Install it](#getting-started): the app for Windows, macOS and Linux, the VS Code extension, or the command line.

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
- **You don't need ROM dumps.** Without them, every machine runs ROMs built from the
  sources. Each guide says what that leaves out, such as the Macintosh Classic's built-in disk and the Panasonic MSX
  computers' built-in programs.

[Development.md](docs/Development.md#sdk-system-and-rom-sources) lists the sources for each platform.

### Readable code that keeps its history

The sources are written for developers who know modern tools and are new to the old platform
([ConvertingSources.md](docs/ConvertingSources.md)). Routines, structures and hardware locations have full-word names,
such as `CharacterOut` and `CallFileManager`, and `;;` comments explain the machine as well as the code.

In a converted source, the names that the original manuals and listings used are kept in `;; Also:` sections, with
citations. Old listings still assemble, and you can look up a routine by either name.

Many sources, such as SOS and the BBC Micro's, aren't converted yet, and a few are only partly named. The
[conversion logs](docs/conversions/README.md) list the ones done so far.

### Editor support for assembly, BASIC and Pascal

- **Assembly:** four dialects: Retrocore's [native syntax](docs/NativeAssembly.md), which reads the same on every
  processor family; `ca65`, with macros, structures and single-object `ld65`-style linking; Merlin 8/Pro and
  Merlin 32; and MACRO-10, for Microsoft's 6502 BASIC source. As you type you get diagnostics, completion, go to
  definition, find all references and symbol search, across your code and the SDK's sources. Hovers show
  [`;;` documentation](docs/DocComments.md), flags, addressing modes, cycles and the bytes a line emits.
- **BASIC:** highlighting, diagnostics, hovers, completion and renumbering for many machines' own dialects. Open
  tokenized programs and TRS-80 Model I tapes as text, or edit the program in a running machine and save it back to its
  memory. In source files you can leave out line numbers and use labels instead.
- **Apple Pascal:** run it on the Apple II and Apple III, inspect its p-code, and decompile code files to Pascal that
  the same version of Apple's compiler normally turns back into the same p-code ([Pascal.md](docs/Pascal.md)).

### Debugging the whole machine

- **Several levels at once:** machine code, BASIC and Pascal appear as separate threads in one session. Step from a
  BASIC `CALL` or `USR` into machine code, through macro expansions, and into ROM and operating system source.
- **[Breakpoints](docs/Breakpoints.md)** on source lines, on reads and writes of memory, on a BASIC variable's changes,
  and on some machines on I/O ports, system calls or the video beam's position.
- **[Memory](docs/Memory.md):** inspect, search, edit and freeze RAM, bank by bank, without setting off soft switches.
  Source is shown for an address only while the memory there matches the assembled bytes, so switching banks or
  overwriting code never shows the wrong lines.
- **Cycles and contracts:** see the cycles each line and call took, and stop when a routine changes a register that its
  `;; Keeps:` comment promises to preserve.

### One project, several machines

A `retrocore.json` project names its sources and target machines. The [SDK](docs/Sdk.md) has headers, memory maps
and project templates for the 6502 family, Z80, 6809, 8088 and TMS 9900. `retrocore build` checks that nothing lands in
reserved memory and writes a disk, tape or binary for each target, and `retrocore test` plays a project's transcripts on
the emulated machines.

[`sample/adventure`](sample/adventure/README.md) is a Scott Adams adventure interpreter that builds from one 6502 core
for the Apple-1, Apple II, Apple III, PET and BBC Micro.

## Getting started

VS Code and Retrocore Desktop run the same machines, with the same expansions, disks and tapes. Changes to a disk or
tape stay in memory until you save them, and a recovery journal keeps unsaved ones if the app or session stops
unexpectedly ([Devices.md](docs/Devices.md)).

| Install | How |
| --- | --- |
| **Retrocore Desktop** | Download it for Windows, macOS or Linux from the [latest release](https://github.com/JeremyKuhne/Retrocore/releases/latest). |
| **VS Code extension** | Search for **Retrocore** in VS Code's Extensions view, or run `code --install-extension KlutzyNinja.retrocore`. |
| **`retrocore` command** | `dotnet tool install --global KlutzyNinja.Retrocore`, with the [.NET 11 SDK](https://dotnet.microsoft.com/download/dotnet/11.0). |

To build any of them from this repository instead, you need the .NET 11 SDK and PowerShell 7, and for the
extension Node.js with npm too. Those commands are written for Windows; run them from the repository root.

### Retrocore Desktop

[Retrocore Desktop](src/Retrocore.Desktop) is the quickest way to try a machine. Its files in a
[release](https://github.com/JeremyKuhne/Retrocore/releases/latest) are:

- **Windows:** `RetrocoreDesktop-win-Setup.exe`, for an x64 computer with AVX2.
- **macOS:** `RetrocoreDesktop-osx-Setup.pkg`, for a Mac with Apple silicon.
- **Linux:** `RetrocoreDesktop.AppImage`, for an x64 computer with AVX2. Make it executable, then run it.

They aren't signed yet, so Windows and macOS warn about them. [Desktop.md](docs/Desktop.md#updates) says how to open them
and how the app updates itself. Once it is open:

- **Start something:** a disk, tape, cartridge or program dropped on the window starts in the machine it is for. With a
  machine already open that takes the file, it asks whether to insert it in one of its drives instead. **New Machine** picks a machine to set up yourself; press Start to run it.
- **Set up the machine:** the side pane, which opens over the screen, has its drives, expansions and built-in parts.
  Floppy or tape drives are also icons in the activity bar, which you can drop an image on.
- **Adjust the picture:** the status bar's display button scales the picture to its original shape, to whole pixels
  or to the window. Depending on the machine, it also offers monitor types, scan lines, a color screen's phosphor mask,
  phosphor persistence or an LCD effect.

[Desktop.md](docs/Desktop.md) covers the window, the picture, starting files and the command line.

To run it from this repository:

```powershell
dotnet run --project src\Retrocore.Desktop -c Release
```

To publish it as a native executable, see [Development.md](docs/Development.md#frameworks-native-aot-and-pgo) for the
prerequisites, then run:

```powershell
dotnet publish src\Retrocore.Desktop -c Release -r win-x64 -o artifacts\desktop
```

### VS Code extension

The extension adds editing, building and debugging to a live display of the machine. It needs
[VS Code](https://code.visualstudio.com) 1.140 or later and the .NET 11 runtime, which it offers to install.

Pick a machine in **Run and Debug** and press F5, or run **Retrocore: Start Machine…** to start one bare or with a
source file, BASIC program, binary, disk or tape. Neither needs a `launch.json`. The **Retrocore** icon in the activity
bar has the machine, its drives, your saved machines, media libraries and disk images.

The [extension guide](docs/VSCode.md) covers the rest, including
[building the extension and running it from source](docs/VSCode.md#installing-and-self-hosting).

### Command line

The `retrocore` command builds, tests and creates projects, assembles and disassembles, converts BASIC programs, and
works with [disk images](docs/DiskImages.md) and [media libraries](docs/Libraries.md). It is a .NET tool,
`KlutzyNinja.Retrocore`, which a repository can also pin and run as `dotnet retrocore`. In this repository it is
[`Retrocore.Debug`](src/Retrocore.Debug), which is also the extension's debugger and language server:

```powershell
dotnet build Retrocore.slnx -c Release
dotnet artifacts\AnyCPU\Release\Retrocore.Debug\net11.0\Retrocore.Debug.dll build --all --allow-missing-media --project sample\adventure
```

To try your own build of the tool in other repositories on this computer, pack it into a local NuGet feed, which the
script adds to your NuGet sources:

```powershell
.\tools\Publish-LocalFeed.ps1                  # pack the tool into the feed
.\tools\Publish-LocalFeed.ps1 -Update <repo>   # pack it, then pin and restore that version in a repository
.\tools\Publish-LocalFeed.ps1 -Extension       # pack it, and install the extension to match
```

## Supported machines

All of these run in both VS Code and Retrocore Desktop. Each guide covers the hardware, media, ROMs and debugging.

### 6502 family

- [Apple-1](docs/Apple1.md)
- [Apple II, II Plus, IIe (original and enhanced), IIc and IIc Plus](docs/Apple2.md), with a Z80 SoftCard as an option
  on models with slots
- [Apple IIgs](docs/AppleIIgs.md) (65C816)
- [Apple III and III Plus](docs/Apple3.md), with [SOS](docs/Sos.md), [Business BASIC](docs/BusinessBasic.md) and the
  SoftCard ///
- [Atari 400, 800, 1200XL, 600XL, 800XL, 65XE and 130XE](docs/Atari800.md)
- [BBC Micro Model A and Model B](docs/BbcMicro.md)
- [Commodore PET 2001 and 4032](docs/Pet.md), [VIC-20](docs/Vic20.md), [64](docs/C64.md) and
  [128](docs/C128.md) (with its Z80)
- [Ohio Scientific Model 400](docs/Osi400.md), with a 6502 or a Motorola 6800

### Z80, 8080 and 8085

- [Amstrad CPC 464, 664 and 6128](docs/AmstradCpc.md)
- [ColecoVision](docs/ColecoVision.md) and [Coleco Adam](docs/ColecoAdam.md)
- [IMSAI 8080](docs/Imsai8080.md) (8080)
- [Processor Technology Sol-20 and Sol-10](docs/Sol.md) (8080A)
- [Kaypro II and 4](docs/Kaypro.md)
- [MITS Altair 8800](docs/Altair8800.md) (8080)
- [MSX](docs/Msx.md): Spectravideo SVI-728 and Yamaha CX5M (MSX), Philips NMS 8250 (MSX2), Panasonic FS-A1WX (MSX2+) and
  Panasonic FS-A1ST (MSX turbo R, with an R800 beside its Z80)
- [TRS-80 Model I](docs/Trs80ModelI.md), [Model III, 4, 4P, II, 12 and 16](docs/Trs80Model3And2.md) (the 16's Z80 side
  only)
- [TRS-80 Model 100 and Tandy 102](docs/Trs80Model100.md) (80C85)
- [ZX Spectrum 16K, 48K, 128, +2, +2A and +3](docs/Spectrum.md)
- [ZX81, ZX80 and Timex Sinclair 1000 and 1500](docs/Zx81.md)
- [Jupiter Ace](docs/JupiterAce.md), with FORTH in its ROM

### 6809

- [TRS-80 Color Computer 1, 2 and 3, and Brazilian and Mexican clones](docs/Coco.md), with a 6809E or Hitachi 6309E
- [Dragon 32, 64, 200 and 200-E, and Tano Dragon 64](docs/Dragon.md), with a 6809E or Hitachi 6309E

### 8088 and 80286

- [IBM PC](docs/IbmPc.md), [PC XT](docs/IbmPc.md#the-pc-xt), [PC AT](docs/IbmPcAt.md) (80286), a [286 clone](docs/IbmPcAt.md#the-286-clone) at up to 25 MHz, and [PCjr](docs/Pcjr.md)
- [Tandy 1000 and 1000 SX](docs/Tandy1000.md)

### 68000

- [Apple Lisa 2](docs/Lisa.md)
- [Atari ST, Mega ST, STacy, STE and Mega STE](docs/AtariST.md)
- [Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic](docs/Macintosh.md)

### Other processors

- [TI-99/4A, 99/4QI and 99/4](docs/Ti99.md) (TMS 9900)
- [Xerox Alto I and II](docs/XeroxAlto.md) (a microcoded processor built from TTL parts)

Some machines need software that you supply before they do much. The Altair, Alto, Kaypro, Lisa and Macintosh, for
example, start their systems from disk, tape or memory images. Each guide says what its machine needs.

## Documentation

**Using Retrocore**

- [VS Code extension guide](docs/VSCode.md)
- [Breakpoints](docs/Breakpoints.md) and [memory views](docs/Memory.md)
- [Retrocore Desktop](docs/Desktop.md) and [machine files](docs/MachineFiles.md)
- [Devices and media](docs/Devices.md), [disk images](docs/DiskImages.md) and [media libraries](docs/Libraries.md)
- [Printers](docs/Printers.md), [KoalaPad](docs/KoalaPad.md), [Ad Lib card](docs/AdLib.md), [MIDI card](docs/Mpu401.md), and [MT-32 and LAPC-I](docs/Mt32.md)

**Writing programs**

- [The SDK](docs/Sdk.md) and its [headers, memory maps and environments](sdk/1/README.md)
- [Native assembly](docs/NativeAssembly.md), [documentation comments](docs/DocComments.md),
  [assembly style](docs/AssemblyStyle.md) and [static analysis](docs/StaticAnalysis.md)
- [Apple DOS](docs/Dos.md), [Apple Pascal](docs/Pascal.md), [Pascal style](docs/PascalStyle.md) and
  [BCPL for the Alto](docs/AltoBcpl.md)

**How the machines work**

- [The ROM library](docs/Roms.md): where ROMs come from, ROM sets, and building and debugging ROMs of your own
- [Cycles and bus arbitration](docs/MachineTiming.md) and the [Disk II controller](docs/DiskII.md)
- Processors: [8080 and 8085](docs/I8080.md), [6809 and 6309](docs/M6809.md)
- Hardware documents and findings: [Apple IIc](docs/Apple2cHardware.md), [Apple IIgs](docs/AppleIIgsHardware.md),
  [Macintosh](docs/MacintoshHardware.md) and [Xerox Alto](docs/XeroxAltoHardware.md)

**Working on Retrocore**

- [Development](docs/Development.md): building, testing, Native AOT, external test files, the projects and the list of
  system sources
- [Converting sources](docs/ConvertingSources.md), the [conversion logs](docs/conversions/README.md) and the
  [bibliography](docs/Bibliography.md)
- [Debug adapter automation](docs/DebugAdapter.md) and the [performance ledger](docs/CoreOptimization.md)
- [Plans and design notes](docs/backlog)

## License

MIT; see [LICENSE](LICENSE) and [THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES).
