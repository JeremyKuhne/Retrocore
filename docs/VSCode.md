# The VS Code extension

Native Retrocore assembly highlighting, language features and source debugging on
the Apple II family, the Apple-1, the TRS-80 Model I, III, 4, II, 12 and 16, the TRS-80 Color Computer and its
Brazilian and Mexican clones, the Dragon 32, 64, 200 and 200-E, the Commodore PET 2001 and 4032, the Commodore VIC-20, the
Commodore 64, the Commodore 128, the BBC Micro, the Atari 400, 800, 1200XL, 600XL, 800XL, 65XE and 130XE, the Atari
ST, Mega ST, STacy, STE and Mega STE, the TRS-80 Model 100 and Tandy 102, the MITS Altair 8800, the IMSAI 8080, the Ohio Scientific Model 400, the
Kaypro II and 4, the Apple IIgs, the Apple Lisa 2, the Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and
Classic, the ColecoVision, the Coleco Adam, the TI-99/4A, the Xerox Alto, the MSX, the ZX Spectrum and its ZX Interface 1, the ZX81 and ZX80, the Jupiter Ace, the Amstrad CPC, the IBM PC, PC XT, PC AT, a 286 clone and the PCjr and the Tandy 1000 and 1000 SX in one extension. Highlighting is
declarative and needs no C# process, ROMs or debug session. Language features (errors as you type, go to definition,
hover, completion and symbols) come from a language server in the .NET debug host, which starts when a `retrocore-asm`
document opens; see [Language features](#language-features).

## Select the assembly language

`*.asm` and `*.inc` files open as **Retrocore Assembly** (`retrocore-asm`), and
`*.mac` files as **MACRO-10 Assembly**. `*.s` is not claimed, as ca65 and the GNU
assembler use it too, except in a Retrocore project: a plain-text `*.s` or `*.inc`
in the folder of a project's `retrocore.json` (one with targets), or below it,
opens as Retrocore Assembly as it opens, and as the projects are read again (a
project file changes, or a target is picked). To use another language for one,
map it to that language (not plain text) in `files.associations`.
Elsewhere, select the language with the status-bar language selector or
**Change Language Mode**, or add a workspace setting:

```json
{
  "files.associations": {
    "*.s": "retrocore-asm"
  }
}
```

Other assembly extensions claim `*.asm` and `*.inc` too, and when two do, VS Code
picks one. A `files.associations` entry settles it either way: map `*.asm` or `*.inc` to
`retrocore-asm` in a workspace that should use this extension, or to the other
extension's language where it should not. This extension does not edit your
settings automatically.

Opening one of the SDK's CPU, machine, or environment headers on its own
supplies the header's target marker for browsing, so its target assertion does
not fail. Other diagnostics in the header still appear; files it includes are
checked in their own assembly context. An assembly that includes the header uses
its own defines.

MACRO-10 sources, including the retained Applesoft source (`m6502.asm` and
its `applesoft.mac` overlay), can use **MACRO-10 Assembly** (`retrocore-macro10`)
instead: it is the same assembly language, highlighting and language server,
with its own red `MAC` file icon. Applesoft and PET BASIC default to native,
documented listings; set `basicSource` to `macro10` in an Apple II or PET launch to
build and debug with the MACRO-10 source. The BASIC
languages show a green `BAS` icon. Language icons appear only where your file
icon theme has none of its own for the file.

## Installing and self-hosting

Install **Retrocore** from VS Code's Extensions view, or with
`code --install-extension KlutzyNinja.retrocore`. VS Code keeps it up to date. Each
[release](https://github.com/JeremyKuhne/Retrocore/releases/latest) also has its VSIX,
for an editor that can't reach the VS Code Marketplace.

To work on Retrocore itself, there are two ways to use the repository's own build:
installed, for everyday work in any folder, and self-hosted, to fix it.

To build and install it, run this from the repository root. It needs the .NET 11
SDK, Node.js with npm, PowerShell 7, and VS Code's `code` command on `PATH`:

```powershell
.\tools\Install-Extension.ps1
```

The script:

1. compiles the extension;
2. publishes the debug host, which also runs the language server, into the package;
3. writes `artifacts\vsix\retrocore-<version>.vsix` and installs it in VS Code.

Reload VS Code's windows afterwards. Run it again whenever a fix is good enough to
keep.

`-PackageOnly` only writes the VSIX. To install that VSIX somewhere else, use
**Extensions: Install from VSIX...** or `code --install-extension` with its path.
The packaged host is framework-dependent, so it needs the .NET 11 runtime: a `dotnet` on `PATH` that has it, or one
that Microsoft's .NET Install Tool extension knows. When there is none, the extension offers to install it for VS Code
alone, with that extension, or to open its download page.

The installed extension uses the host packaged with it, so it works in any folder
and stays on that build even with this repository open. A self-hosted extension
uses the repository's Release build first, so a rebuild shows at once. The
`retrocore.languageServer.host` setting and a launch configuration's `debugHost`
override either.

To try the extension from this repository (self-hosting), run
`tools\Start-SelfHost.ps1` from the repository root. It compiles the extension,
builds the debug host that runs the language server, and opens the repository in
a separate VS Code window running the in-repo extension, on
`sample\trs80\hello.asm` or the files given with `-File`. That window has its own
profile under `artifacts\self-host`, so your VS Code profile is unchanged.
Highlighting and IntelliSense need no ROMs. The IIe, the Model I, every Color Computer and the PET can also launch
without dumps, from the SDK's ROM sources; the Lisa, the ColecoVision (NTSC or PAL) and the Adam can also launch without dumps
from theirs. An IIe, a Commodore 64 or an IBM PC, PC XT or PC AT uses your own ROM files when their folder is in [the ROM library](Roms.md)'s places.
`-SkipBuild` relaunches without building. After a change, rebuild and run
**Developer: Reload Window** in the development window.

**Run Extension** in the repository's Run and Debug view does the same from F5,
with the debugger attached to the extension's TypeScript, in your own profile.

Agents can do this for you: the `retrocore-self-host` skill in `.claude/skills`,
which both Claude Code and GitHub Copilot in VS Code read, tells them to run the
script. Ask either one to "self host", or to "install the extension" to update the
installed copy.

A day's loop: notice a problem in your everyday VS Code, self-host to fix it, then
run `Install-Extension.ps1` to bring the fix to your everyday editor.

## Starting a machine

No launch.json is needed to start a machine. Without dumps, the Apple II family and the
TRS-80s run ROMs assembled from the SDK's sources, so there is nothing else to set up; the
Color Computer 1, 2 and 3 run Color, Extended and Disk BASIC and the CoCo 3's ROM from
their sources, the PET its BASIC, screen editor and kernal from theirs, the BBC Micro its MOS, BASIC, DFS and
character ROM, the Atari 400, 800, XL and XE their OS, floating point package, Atari BASIC and the
810's and 1050's firmware, and the Kaypro II and 4 their monitor ROMs from their source. The Apple Lisa 2 builds
every chip from its source when no folder of MAME's dumps is named and the cache has no whole set
([the Lisa guide](Lisa.md)). The Macintosh 128K, 512K, 512K enhanced, Plus, SE,
SE FDHD and Classic run their ROMs from their sources in the same way, the Classic without the disk in its ROM
([the Macintosh guide](Macintosh.md)), the Atari ST MAME's `st` for TOS, `ste` for the STE or `megaste` for the Mega STE (without them each starts with the SDK's build of its TOS) ([its guide](AtariST.md)). The Dragons run
their BASIC, DragonDOS and SuperDOS from their sources when no folder of MAME's dumps is named and the cache has none
([their guide](Dragon.md)). The ColecoVision, NTSC or PAL, runs OS7
from its source when no folder of MAME's `coleco` (`colecop` for PAL) dump is named and the cache has none. The
Coleco Adam runs MAME's `adam` and `adam_kb` sets there, with `adam_ddp` for its Digital Data Pack drive, `adam_fdc`
for its disk drives and `adam_prn` for its printer, and without a folder or a whole set in the cache (or with
`roms: sdk`) builds every chip from its source, with the printer and all its drives;
the debugger shows OS7, EOS and SmartWriter sources. The Apple IIgs runs ROM 00, 01 or 03 from
the SDK's source too, with its keyboard microcontroller and character generator, when neither `romDirectory` nor
`RETROCORE_IIGS_ROMS` is set and the cache has no dumps ([its guide](AppleIIgs.md)). A [project](#projects) targets it as `apple2gs` or `apple2gs-rom03`, in the `bare` environment. The Xerox Alto II ([its guide](XeroxAlto.md)) needs no dumps: its microcode is built from
the SDK's source, ROM1's Mesa emulator included, and so is the Alto I's (`model: alto1`), which has its own ROM, 64K words
of memory and only the 1K ROM. `controlStore` picks the Alto II's, `2kRom` (the default), `1kRom`, which a few programs such as Othello need, or `3kRam`. It has two Diablo Model 31 drives, or one Model 44 (`diabloModel`, which follows the packs), and boots the pack in the
first (Save writes a pack back to its image); New makes blank packs, for CopyDisk or Install to write. It steps its
emulated instructions, shown in octal, with `JSR`'s callers and the interrupts as its call stack, as in Bravo and other
programs written in BCPL, and takes the display's mouse, whose left, middle and right buttons are its
red, yellow and blue. A program written in Mesa, such as Laurel, shows its byte codes on a thread of
their own, **Mesa**, to break at, pause and step in, with the local frames of the procedures that called each other as
its call stack. The emulated instructions run only for interrupts and what the program calls them for, so step on that
thread. Its memory
references name the memory, on the Alto II its four banks, in the order the byte codes run, as `mesa:0x04020`: a word's right half first.
`ethernet` fits its Ethernet board, on a cable with the Altos on this computer (`computer`) or on the
local network (`network`, UDP port 42424, which ContrAlto also uses) that are set the same, at the address in
`hostAddress` or a random one. Home and the arrow keys are its five-key keyset, from the left, which Maze War is played
with: turn around, turn left, forward, turn right and back. `doverPrinter` fits the Orbit with a Dover laser printer,
whose pages go into the PDF file that Record names. `musicHardware` fits the converter and organ keyboard that the
Smalltalk-72 music system, an Alto I program, plays with; it wants the Ethernet board too.
With it, `sound` is `speaker` (the default) or `off`. `retrocore bcpl` builds BCPL programs for it, with the Alto's own
compiler, and a launch's `bcpl` builds and debugs one ([the guide](AltoBcpl.md)).
`bootKeys` has the keys held each time it boots, such as `BS` to boot from a server on the Ethernet, `BS '` for that
server's Executive, or the ones Xerox's MoveToKeys gives a file on the pack. Start Machine and Run and Debug start it,
bare or with a pack; `retrocore bcpl` isn't part of a [project](#projects) yet, so
Start Machine offers no source or binary and no project targets it.
The MSX is Spectravideo's SVI-728, on MAME's `svi728` set from `romDirectory`, `RETROCORE_MSX_ROMS` or the cache's
`msx-roms/extract`, or, when no folder is named and the cache has none, on the SDK's build of the same ROM. `video` `pal` gives it the TMS9929A at 50 Hz. It
takes a `cartridge`, up to two `disks`, a `.cas` or `.wav` `cassette`, a `printer`, game controllers as its two joysticks,
a program or source file, at `$C000` unless it says otherwise, and a `basic` file (`.msx.bas`), which it debugs by the line. The disks' drives, which `diskController` `true` fits
empty, run MAME's `fscf351` set or the SDK's build of it ([the guide](Msx.md)). With `model` `cx5m` it is Yamaha's CX5M music
computer, or with `video` `ntsc` the CX5MU, with an FM synthesizer that `fmUnit` `false` leaves out, on MAME's `yis503f` or `cx5mu` set with `msx_cart_sfg05` for the FM unit, or the SDK's builds of them; the display panel's **Piano** button plays its music keyboard with the keys. With `nms8250` it is the Philips NMS 8250, an MSX2 with its drives built in, on MAME's
`nms8250` set from the same places or the SDK's build of it; `cartridge2` goes in its second slot, with `cartridge2Board` and `cartridge2Ram` as the
first's `cartridgeBoard` and `cartridgeRam`, `time` sets its clock and `batteryRam` names a file for the clock's memory.
With `fsa1wx` it is the Panasonic FS-A1WX, an MSX2+ from Japan with one drive built in, on MAME's `fsa1wx` set or the
SDK's build. It takes the same options; `programSwitch` `true` starts its own programs in place of BASIC, for which it needs the dumps. With `fsa1st` it is the Panasonic
FS-A1ST, an MSX turbo R, with an R800 beside its Z80, on MAME's `fsa1st` set or the SDK's build, and takes the FS-A1WX's options but for
`cassette`.
The ZX Spectrum, 48K or by `model` `16k`, `128k`, `plus2`, `plus2a` or `plus3`, takes MAME's `spectrum`, `spec128`, `specpls2`, `specpl2a` or `specpls3` set, from `romDirectory`,
`RETROCORE_SPECTRUM_ROMS` or the cache's `spectrum-roms/extract`. Without it the SDK's build runs. It takes a `.tzx`, `.tap` or `.wav` `cassette`, a `.z80`
or `.sna` snapshot as its `executable`, a `cartridge` on any but the +2A and +3, up to two `disks` on the +3, up to eight `.mdr` cartridges in `microdrives` for the ZX Interface 1 (`interface1`, with `serialBaud` for its serial port) on any but the +2A and +3, a `printer` (on the +2A and +3's port, or on the others' ZX Interface 1, or Sinclair's `zxprinter`), game controllers as the joysticks of its `joystickInterface`, and a
program or source file, at `$8000`, or `$6000` on the 16K, unless it says otherwise ([the guide](Spectrum.md)).
The ZX81, or by `model` `zx80`, `ts1000` or `ts1500`, takes MAME's `zx81`, `zx80`, `ts1000` or `ts1500` set, from `romDirectory`, `RETROCORE_ZX81_ROMS`
or the cache's `zx81-roms/extract`. Without it the SDK's build runs. It has 16 KB, with a RAM pack, or what is inside with `ramKilobytes`, and takes a
`.tzx`, `.p`, `.p81` or `.wav` `cassette` (with the ZX80, `.tzx`, `.o` or `.wav`), a program's file as the `executable`, Sinclair's ZX Printer (`printer` `zxprinter`), and a program or source file, at `$6000`, or `$4200` with less than 16 KB, unless it says otherwise ([the guide](Zx81.md)).
The Jupiter Ace takes MAME's `jupace` set, `rom-a.z1` and `rom-b.z2`, from `romDirectory`, `RETROCORE_JUPITER_ACE_ROMS` or the cache's
`jupiter-ace-roms/extract`. Without it the SDK's build runs. It has 19 KB, with a RAM pack, or 3, 35 or 51 with `ramKilobytes`, and takes a `.tap`, `.tzx` or `.wav` `cassette`, an `.ace` snapshot as
the `executable`, and a program or source file, at `$6000`, or `$3E00` with 3 KB, unless it says otherwise. `forth` names a FORTH source file to compile, start and debug by its lines ([the guide](JupiterAce.md)).
The Amstrad CPC, a 6128 or by `model` `664` or `464`, takes MAME's `cpc6128`, `cpc664` or `cpc464` set, from `romDirectory`, `RETROCORE_CPC_ROMS` or the cache's
`cpc-roms/extract`. Without it the SDK's build runs. It takes up to two `disks`, for which a 464 gets the DDI-1 that `diskInterface` `true` fits empty, a `.cdt`, `.tzx` or `.wav` `cassette`, a `printer`, game
controllers as its two joysticks, and a program or source file, at `$4000` unless it says otherwise ([the guide](AmstradCpc.md)).
The IBM PC runs on [the ROM library](Roms.md)'s ROMs, or with `roms` as text or a `romDirectory` on MAME's `ibm5150` set and `cga`'s, `ega`'s or
`ibm_vga`'s from `romDirectory`, `RETROCORE_IBMPC_ROMS` or the cache's `ibmpc-roms/extract`, or without them on the SDK's build. `displayAdapter` picks the CGA, the EGA, the VGA or the monochrome adapter (`mda`), `cgaVersion` the CGA's version, for the EGA `monitor` and
`egaKilobytes` its display and memory, and for the VGA `vgaMonitor` its display. It takes up to four `disks`, a `.wav` `cassette` for Cassette BASIC, `ramKilobytes`, a `printer`, a mouse on COM1 (`serialPort` `mouse`), an [Ad Lib card](AdLib.md) (`soundCard` `adlib`), a [MIDI card](Mpu401.md) (`midiCard` `mpu401`, and `midiOut` for the MIDI device that it plays on or a [Roland MT-32](Mt32.md), `mt32`; or `midiCard` `lapci`, a Roland LAPC-I), game controllers as its two joysticks, and a program or an 8086 source file,
at `$10000` unless it says otherwise ([the guide](IbmPc.md)). A
[project](#projects) with `8088` as its CPU targets it as `ibmpc`, in the `bare` environment or, with your own PC DOS disk, `msdos`.
With `model` `5160` it is the PC XT, on the library's ROMs too, or from the same places as the PC on MAME's `ibm5160` set and the `ibm_xebec` folder's fixed disk adapter BIOS. It takes the
PC's options but for the `cassette`, two `hardDisks`, and `biosYear`, `1982` or `1986`, the last with 101 keys and 720K drives ([the guide](IbmPc.md#the-pc-xt)). A project targets it as `ibmpcxt`.
With `model` `5170` it is the PC AT, on [the ROM library](Roms.md)'s ROMs, or with `roms` as text or a `romDirectory` on MAME's
`ibm5170` or, with `processorMegahertz` 8, `ibm5170a` set from the same places, or without them on the SDK's build as the PC is. It takes two `disks`, of 1.2 MB too, two `hardDisks`, `extendedKilobytes`, a `printer`, a mouse, an Ad Lib card and a MIDI card as the PC does, game controllers, and an 80286 or 8086 source file
([the guide](IbmPcAt.md)). A project targets it as `ibmpcat`, with `8088` as its CPU too.
With `model` `clone286` it is a [286 clone](IbmPcAt.md#the-286-clone), a PC AT at 12, 16 (the default), 20 or 25 MHz with its cards at 8. It takes the PC AT's options, and with Retrocore's BIOS `hardDisks` of any size and 3.5-inch `floppyDrives` (`720` and `1440`). It always
runs the SDK's build, with Retrocore's own BIOS, with `bios` `ibm` IBM's for any speed, or with the 64 KB file that `biosImage` names, and is the project target `clone286`.
The IBM PCjr runs on MAME's `ibmpcjr` set from `romDirectory`, `RETROCORE_PCJR_ROMS` or the cache's `pcjr-roms/extract`,
or without it on the SDK's build of the same ROMs. It takes a `cartridge` and a `cartridge2`, a disk in `disks`, a `.wav` `cassette` for Cassette BASIC, `ramKilobytes`, a
`printer`, game controllers as its two joysticks, and a program or an 8086 source file, at `$10000`, or `$2000` with 64 KB, unless it says
otherwise ([the guide](Pcjr.md)). A [project](#projects) targets it as `pcjr`, in the `bare` or, with your own PC DOS 2.10 disk, `msdos` environment.
The Tandy 1000 and, with `model` `1000sx`, the 1000 SX run on MAME's `t1000` or `t1000sx` set from `romDirectory`,
`RETROCORE_TANDY1000_ROMS` or the cache's `tandy1000-roms/extract`, or without it on the SDK's build of the same ROMs.
They take up to two `disks`, whose drives `floppyDrives` can name, `hardDisks` on a hard disk card (`hardDiskCard`), `ramKilobytes`, a `printer`, a mouse, an Ad Lib card and a MIDI card as the PC does, on the SX a VGA (`displayAdapter` `vga`, with `vgaMonitor` its display), game controllers as the two
joysticks, and a program or an 8086 source file, at `$10000` unless it says otherwise ([the guide](Tandy1000.md)). A
[project](#projects) targets them as `tandy1000` and `tandy1000sx`, in the `bare` or, with your own MS-DOS 3.20 disk, `msdos` environment.
The TI-99/4A runs MAME's `ti99_4a` set, from `romDirectory`, `RETROCORE_TI99_ROMS` or the cache's
`ti99-roms/extract`, and without a folder or a whole set in the cache (or with `roms: sdk`) builds the ROM and the GROMs
from their sources. The debugger shows the console ROM's source and the GROMs', and steps through them by name.
A launch's `video` as `pal` gives it the TMS9929A at 50 Hz, and its `model` as `99-4qi` makes it the 1983 99/4QI, whose
menu leaves out cartridges of ROM alone, with GROM 0 from MAME's `ti99_4qi` set or its source. `model` as `99-4` makes it the TI-99/4 of 1979, with 40 keys, the
TMS9918 (no bitmap mode) and Equation Calculator in its menu, on MAME's `ti99_4` set or the SDK's build of it. No project
targets it. SHIFT types its symbols and editing keys, so its keyboard has no
lower-case letters, brackets, braces, backslash or CTRL characters. Start Machine starts each
bare, with a source file or binary program (which it doesn't offer for the 99/4), with a cartridge (a `.rpk`
package or a ROM image, banked when over 8 KB) or with a `.wav` tape
in CS1, with or without the expansion box's 32K memory card, its disk controller, its RS232 card and its P-Code card,
and with or without the Speech Synthesizer on the console's I/O port, or with a disk in DSK1, which brings the disk controller. A
program the debugger loads goes into the 256-byte scratchpad, or with the 32K (a launch's `memoryExpansion`) at
`>A000`-`>FFFF`. `"memoryExpansion": "16-bit"` is a console modified to hold the 32K itself, without wait states,
and `ams-128k`, `ams-256k`, `ams-512k`, `ams-1m`, `foundation-128k`, `myarc-128k` and `myarc-512k` are other memory
cards, whose pages or banks a program switches. A [project](#projects) with
`tms9900` as its CPU targets it as `ti99-4a` or `ti99-4qi`, in the `bare` environment.
Mini Memory's 4 KB at `>7000` is RAM the memory view can change. A launch's `disks` (TI sector dumps, `.dsk`, or DMK)
put TI's disk controller card in the box with drives DSK1-DSK3, with MAME's `ti99_fdc` DSR set in `romDirectory` or
its `ti99_fdc` or `ti99_4a` folder, or else the SDK's build of it, whose source the debugger shows. A
`diskController` of `corcomp` or `myarc` is CorComp's or Myarc's card in its place, for four drives (DSK1-DSK4) and
double density, with MAME's `ti99_ccdcc` (or `ti99_ccfdc`) or `ti99_ddcc1` set in `romDirectory` or its
`ti99_4a` folder or a folder of the set's name in it, or else the SDK's build, whose source it shows too. `myarc-hfdc` is
Myarc's Hard and Floppy Disk Controller, with MAME's `ti99_hfdc` set or the SDK's build in the same way, for DSK1-DSK4 and up to three hard disks, WDS1-WDS3: a launch's `hardDisks` names their images
(their 256-byte sectors alone, an even number of them, `.img`), and Retro Devices makes formatted blank ones. A launch's
`rs232Card`, or its `printer`, puts TI's RS232 card in the box, with MAME's `ti99_rs232` DSR ROM (`rs232pio_dsr.u1`) in
`romDirectory` or its `ti99_rs232` or `ti99_4a` folder, or else the SDK's build of it, whose source it shows too: its
serial ports RS232/1 and RS232/2 send to the file Record names in Retro Devices and take typed text. A launch's `speech`
plugs in the Speech Synthesizer, with MAME's `ti99_speech` speech ROMs (`cd2325a.u2a` and `cd2326a.u2b`) in
`romDirectory` or its `ti99_speech` or `ti99_4a` folder, or else the SDK's build of them. A launch's `pcodeCard` puts TI's P-Code card in the box, with
the 32K of memory it needs, with MAME's `ti99_pcode` set in `romDirectory` or its `ti99_pcode` or `ti99_4a` folder, or else
the SDK's build of it: the console then starts the UCSD p-System at power-up in place of its title screen. The
debugger's Pascal thread steps its p-code ([Pascal.md](Pascal.md#the-ti-994as-p-system)). A launch's `cartridge` and `cartridgeGroms` plug in a
cartridge from images of its ROM (from `>6000`) and GROMs (from `G>6000`, 8 KB of space per GROM), or `cartridge` alone
from a `.rpk` package, whose layout names its board: the standard one; the paged one, whose two banks of up to 8 KB a
write to `>6000` or `>6002` selects, as Extended BASIC's; Mini Memory's; DataBioTics' SUPER SPACE II (`super`), 32 KB of
RAM in four banks selected on the CRU at `>0800`; the MBX cartridges' (`mbx`), with banks selected at `>6FFE` and 1 KB
of RAM; homebrew boards of up to 128 KB (`paged379i`), 512 KB (`paged378`) or 2 MB (`paged377`), banked by a write to
`>6000`, `>6002`, `>6004` and so on; DataBioTics' ROMs of up to 64 KB banked on the CRU (`pagedcru`); and emulated GROMs
that fill their 8 KB (`gromemu`), as RXB's. `tiExtendedBasic` plugs in the SDK's build of the TI Extended BASIC
cartridge instead, as a `basic` for it does by itself. A `cartridgeRam` file keeps a cartridge's RAM between sessions. A bare ROM
image over 8 KB is a homebrew board's: the `paged379i` one, whose banks are in the opposite order, when its name ends in
`9.bin` or `3.bin`, else the `paged378` one, or `paged377` past 512 KB. `cassette1` and `cassette2` put `.wav`
recordings on CS1 and CS2, which wait with PLAY up until the console first reads the tape input with their motors
running, then play while the motors run; Retro Devices inserts, records, saves and ejects their tapes. Typed characters
press its keys, and Ctrl with a letter its CTRL, but for Ctrl+M, which is ENTER, and on the 99/4, which has none. The
arrow keys, Delete, Insert, Esc (CLEAR, which stops a TI BASIC program), Tab (AID) and Home (BEGIN) are its FCTN keys
(the 99/4's are on SHIFT), and the panel has buttons for ERASE, REDO, PROC'D and BACK too. QUIT, which resets the
console, has none. The panel's **Joystick** button makes the numeric keypad joystick 1, then joystick 2, then off: 8, 2,
4 and 6 push it (7, 9, 1 and 3 diagonally), and 0, 5 or the keypad's Enter fire. The first game controller is joystick 1
too and a second joystick 2, unless `controllers` is false: the left stick or d-pad, with A, B, X or Y to fire. The TMS
9900's call stack follows `BL` to the `B` that returns from it (such as `B *R11`), and `BLWP`, `XOP`, interrupts and
LOAD to the `RTWP` that returns from them. GPL, the byte code in the GROMs that TI BASIC, the title screen and many
cartridges are written in, has a **GPL** thread of its own beside the TMS 9900's, when the console's ROM is the 99/4A's
or the 99/4's: its PC and status byte, its calls, and the console GROMs' sources, with breakpoints and steps by its
lines. The interpreter in the console ROM runs it, so stepping it runs the whole machine until its instruction ends. Its
memory references name the GROMs, as `grom:0x2000`; what GPL works on is in the processor's memory from `>8300`, so its
`@$72` is the byte at `cpu:$8372`.

The quickest way is the **Run and Debug** dropdown. Under Retrocore it lists each
machine: Apple IIe (enhanced), Apple IIe, Apple IIc, Apple IIc Plus, Apple II Plus, Apple II, Apple III, Apple III Plus, TRS-80
Model I (Level II), TRS-80 Model I (Level I), TRS-80 Model III, Model III (Level I), Model 4, Model 4P,
Model II, Model 12 and Model 16 (Z80 side), the TRS-80 Model 100 and Tandy 102, Apple-1, the TRS-80 Color Computer,
Color Computer 2 and Color Computer 3, the CP 400, MX-1600, Color 64, CD-6809, Micro-SEP 1600 and Micro-SEP Model 3,
the Dragon 32, Dragon 64, Tano Dragon 64, Dragon 200 and Dragon 200-E, the Commodore PET 2001 (BASIC 2), PET 2001, PET 4032 and PET
4032 (business keyboard), the Commodore VIC-20, the Commodore 64, the Commodore 128, the BBC Micro Model B and Model
A, the Atari 800, Atari 400, Atari 1200XL, Atari 600XL, Atari 800XL, Atari 65XE and Atari 130XE, the Atari ST, Mega ST, STacy, STE
and Mega STE, the MITS Altair 8800, the IMSAI 8080, the OSI Model 400 (6502) and (6800), the Kaypro II and Kaypro 4, the Apple IIgs (ROM
01 and ROM 03), the Apple Lisa 2, the Macintosh 128K, 512K, 512K enhanced, Plus, SE, SE FDHD and Classic, the
ColecoVision, the Coleco Adam, the Xerox Alto II or I, the TI-99/4A, 99/4QI and 99/4, the Spectravideo SVI-728
and Yamaha CX5M (MSX), the Philips NMS 8250 (MSX2), the Panasonic FS-A1WX (MSX2+) and FS-A1ST (MSX turbo R), the ZX Spectrum 48K, 16K, 128, +2, +2A and +3, the Sinclair ZX81 and ZX80, the Timex Sinclair 1000 and 1500, the Jupiter Ace, the Amstrad CPC 464, 664 and 6128, the IBM PC, PC XT, PC AT, a 286 clone and the PCjr, and the Tandy 1000 and 1000 SX. Pick one and press F5, and it boots as it is; the Altair and the IMSAI, which have no ROM, run empty RAM.
**Debug: Select and Start Debugging** lists them too.

To start a machine with something in it, run **Retrocore: Start Machine…**. It is in
the Command Palette and on the **Machine** view's **...** menu. It asks three things:

1. **Which machine.** Your starred machines come first, then the ones Start Machine started lately, so one pick
   starts one again, with its cards and disks; then the machines Retrocore knows.
2. **What it runs.** The choices depend on the machine:
   - just the machine;
   - a source file, which is assembled and loaded, then stops at its start;
   - a binary program, loaded at the machine's usual address (on the PET and the
     VIC-20 and the 64, a `.prg` too, which loads where its first two bytes say);
   - a BASIC file, for the machine's own BASIC (on the Apple III and the Kaypros, with the disk that BASIC boots
     from; on the Adam, with SmartBASIC's Data Pack; on the Altair, with BASIC's memory image or a
     Disk BASIC disk);
   - a disk image, booted from the first drive (on the BBC Micro with SHIFT-BREAK; on the PET, inserted in it; on
     the VIC-20 and the 64, in a 1541 as device 8, or a `.d81` on the 64 in a 1581; on the Model 100 and Tandy 102, a `.pdd1` or `.pdd2` in the
     Portable Disk Drive on the RS-232 port; on the Apple IIgs, in the first drive of
     its size, a larger one in slot 7; on the Lisa and the Macintosh, a DiskCopy 4.2 floppy, on the Macintosh a raw one too; on the Adam, its first disk drive,
     which EOS boots; on the TI-99/4A, a sector dump or DMK in DSK1 of the disk controller in the expansion box;
     on the MSX, a `.dsk` in drive A, which starts MSX-DOS or Disk BASIC; on the ZX Spectrum +3, a disk in drive A, which the menu's Loader starts; on the other ZX Spectrums, a `.mdr` cartridge in Microdrive 1 of the ZX Interface 1, where `RUN` starts one with a program named `run`; on the Amstrad CPC, a disk in drive A, whose programs `CAT` lists and `RUN"` starts; on the IBM PC, the PC XT, the PC AT, the PCjr and the Tandy 1000s, a DOS disk in drive A);
   - a tape, on the Model I, the Apple-1, the Color Computer, the Dragon, the BBC Micro, the Atari,
     the PET (in its built-in Datasette, with PLAY down), the VIC-20 and the 64 (in their Datasette), and the
     Model 100 and Tandy 102 (WAV or a `.ba`, `.do` or `.co` file); on the Adam, a Data Pack (`.ddp`) in its first
     Data Pack drive, which EOS boots in place of SmartWriter when there is no cartridge; on the TI-99/4A, a `.wav`
     in CS1, which plays when the console first reads the tape input with CS1's motor running; on the MSX, a `.cas` or
     `.wav`, which plays as BASIC loads it; on the ZX Spectrum, a `.tzx`, `.tap` or `.wav`, which plays as a program loads
     it, BASIC's `LOAD ""` first, typed `j""`, or Enter at the menu of the 128 and later ones; on the ZX81, a `.tzx`, `.p`, `.p81` or `.wav`, which plays while `LOAD ""`, typed `j""`, listens, and on the ZX80, a `.tzx`, `.o` or `.wav`, for `LOAD`, typed `w`; on the Jupiter Ace, a `.tap`, `.tzx` or `.wav`, which plays while `LOAD` and a name, or `0 0 BLOAD` and a name, listens; on the Amstrad CPC, a `.cdt`, `.tzx` or `.wav`, which `RUN"` loads, after `|TAPE` on one with disk drives; on the IBM PC and the PCjr, a `.wav`, which plays as
     Cassette BASIC loads it with `LOAD"CAS1:",R`;
   - on the ZX81 and ZX80, a program's file (`.p` or `.p81`, or the ZX80's `.o`), in memory at once;
   - on the Jupiter Ace, a FORTH source file (`.fth`, `.4th` or `.forth`), which its ROM compiles and runs, or a snapshot (`.ace`), which goes on
     from the moment it was saved;
   - on the Atari, an executable (`.xex`), booted from the first drive on a disk built
     for it, or a cartridge (`.rom` or `.car`), in BASIC's slot or over an XL's or XE's built-in BASIC; on
     the VIC-20, the 64 and the 128, a cartridge in the expansion port; on the CoCo, a `.ccc` or `.rom` ROM pack in its
     cartridge port, and on the Dragon a `.dgn` or `.rom` one; on the ColecoVision and Adam, a cartridge in its slot; on the MSX, a `.rom` or
     `.bin`, banked when over 64 KB, which the BIOS starts; on the ZX Spectrum, one of 16 KB or 8 KB, in place of its ROM, but on the +2A and +3;
     on the IBM PCjr, a `.rom` or `.bin` in its left slot;
     on the TI-99/4A, a `.rpk`
     package or a ROM image, banked when over 8 KB, in its cartridge port;
   - on the Atari ST, Mega ST, STacy, STE and Mega STE, a GEMDOS program (`.prg`, `.app`, `.tos` or `.ttp`), which TOS starts from a
     disk built for it, or a cartridge (`.bin`, `.img` or `.rom`) in its port;
   - on the ZX Spectrum, a `.z80` or `.sna` snapshot, which goes on from the moment it was saved;
   - on the Apple II family, a source file on a fresh DOS 3.3 disk, which boots and
     runs it.

   The open editor's file is offered first when the machine can run it. Cartridges are launch inputs here;
   the [cartridge guide](CartridgeSlots.md) names the machines that also take one while they run.
   Unsupported hardware and volatile cartridge state remain launch-only, except a TI-99/4A or MSX
   cartridge's RAM, which `cartridgeRam` keeps (`cartridge2Ram` for a later MSX's second slot).
3. **Start, Options… or Save as Launch Configuration.**
   - **Start** boots it with the machine's defaults, as a machine of its own: a quick start, which keeps the cards
     and disks you change, as [Machine and Drives](#machine-and-drives) describes. The **Machines** view lists the
     recent ones, and **Save as Machine...** keeps one.
   - **Options…** lists that machine's own choices, such as the II's Monitor, the II
     and II Plus's memory and slot 0 card, the Mockingboard, the Model I's ROM, memory,
     Expansion Interface and lowercase, the Model III's ROM and memory, the Apple-1's memory and cassette interface,
the PET's memory, sound and snow, the VIC-20's video standard, memory expansion and sound, the 64's video standard,
SID and sound, the 128's video standard, ROMs, screen and sound, the Apple IIc's ROM and the IIc Plus's accelerator, and both's memory expansion card, UniDisk 3.5 drives and what is on their mouse and joystick port, a KoalaPad on the Apple II, the Apple IIgs, the VIC-20, the 64, the 128 and the Color Computers, a 1351 mouse and a RAM expansion unit on the 64 and the 128, the Atari's BASIC revision, video standard, disk drives, controllers and sound, the Atari ST's TOS,
memory, monitor and sound, the MSX's video standard, disk drives and sound, the MSX2's sound, the MSX2+'s and MSX turbo R's program switch and sound, the ZX Spectrum's joystick interface, ZX Interface 1, sound and printer, the ZX81's, ZX80's and TS1000's memory and the ZX81's and Timex Sinclairs' printer, the Jupiter Ace's memory and sound, the Amstrad CPC 464's disk drives and each CPC's sound and printer, the IBM PC's, PC XT's and PC AT's memory, display adapter, diskette drives, printer and sound, the PC XT's hard disk card, the PC AT's clock, the PCjr's memory, diskette drive, printer and sound, the Tandy 1000s' memory, disk drives, hard disk card and sound, the 1000 SX's display adapter and its VGA's monitor, the Apple IIgs's memory, UniDisk 3.5 drives and sound, the Kaypros' and the Lisa's sound, the Macintosh's
external drive, printer and sound, the Plus's and the SE's memory, the SE's second internal drive, the ColecoVision's video
standard, Super Game Module and sound, and the Adam's memory expander and sound. Each shows its current value; Esc
goes back.
     The ROM picks Level I or Level II BASIC (and on the Model I, Level II 1.3 or 1.2), so
     the Level I and Level II entries are the same machine with a different ROM. Level I
     cannot start from a disk, so it is refused for one, and a BASIC file that names its
     dialect, by its name or first line, keeps the ROM whose BASIC that is.
   - **Save as Launch Configuration** adds the setup to the workspace's launch.json,
     under a name you confirm, replacing one of the same name.

**Retrocore: Start Last Machine** starts the machine file started last, else the newest quick start, without asking;
with neither, it opens Start Machine.
**Retrocore: Save Last Machine as Launch Configuration** saves it to launch.json: a recent quick start as its setup,
a machine kept as a launch of its file, with its cards and media.

A launch configuration is still the way to use options the picks don't offer, such
as `breakpoints`, `speed` or your own ROM dumps. Saving a setup is a good start for
one. The sections below describe each machine's launch options.

## Projects

A folder with a `retrocore.json` is a Retrocore project: its sources, defines and the
machine targets it builds for (`retrocore build` builds them from a terminal, printing
each warning as `path(line): warning rule: message`, or `info` for information: the
assembler's and the static analyses' below and each use of a deprecated definition, less
what `ignore=` turns off;
`--warnings-as-errors` fails the build on a warning). The
status bar shows the **active target**, such as `hello · apple2-iie`; click it to pick
another of the workspace's targets, grouped by project when there are several. The
choice is kept for the workspace.

**F5 with no launch.json** builds the active target and debugs it on its machine,
stopping at the program's entry. VS Code chooses the debugger from the open editor, so
press it from one of the project's sources; elsewhere VS Code may first ask which
debugger to use. To keep breakpoints or other launch options, or to
debug one launch configuration on whichever target is active:

```jsonc
{
  "type": "retrocore",
  "request": "launch",
  "name": "Debug project",
  "project": "${workspaceFolder}",
  "target": "${command:retrocore.activeTarget}"
}
```

`project` is a `retrocore.json` or its folder, and `target` a target's name, or
`project/target` where a root file's projects share one. Each target keeps its own
saved machine and recovery journal. `retrocore.json` is checked against the project
schema as you edit it; leave out a `$schema` line, which would make VS Code fetch the
schema from the web instead.

**Lines the active target leaves out**, such as the other branch of an `.if RC_MODEL_...`
block, are faded by the language server and shaded across the whole line, with a mark
in the overview ruler; both move when you pick another target. The colors are
`retrocore.inactiveCodeBackground` and `retrocore.inactiveCodeOverviewRuler`, and
`retrocore.inactiveCode.shade` turns the shading off.

**Retrocore: New Project...** starts a repository: pick the template when there is more
than one, the machines to build for (each becomes a target in its usual environment; a
family's other environments, such as ProDOS for the Apple II, follow it unticked), a
name and a folder, and it runs `retrocore new` from the same templates as the command
line, then offers to open the folder. The project pins the `retrocore` tool at the
version of the host that made it.

**The repository's pinned tool.** When `.config/dotnet-tools.json` pins `KlutzyNinja.Retrocore` (for
the first workspace folder whose repository pins it), the extension runs that tool, as
language server and debugger, once `dotnet tool restore` has restored it into the NuGet
packages folder (`NUGET_PACKAGES`, or `~/.nuget/packages`) and it runs as the version
pinned, so the editor builds what CI builds. Until then it runs its own host and, when
that host's version differs, says so with a **Restore** button. **Retrocore: Restore
Pinned Tool**, the button's command, runs `dotnet tool restore` and restarts the language
server on the pinned tool; a debug launch picks its host at each launch. After a restore
from a terminal, run it, or **Retrocore: Restart Language Server**, so the language
server follows. Its own host builds a project whose SDK major it carries; one it does not
carry fails with the host's own message. `retrocore.languageServer.host` sets the
language server's host and a launch's `debugHost` that launch's, each over the pin; with
the setting, the warning concerns only the debugger. In
the Extension Development Host a Release build of this repository comes first, with no
warning.

## What is highlighted

- All four current CPU maps: MOS 6502, WDC 65C02, Rockwell 65C02 and NCR 65C02, including
  undocumented NMOS names and numbered `BBR`/`BBS`/`RMB`/`SMB` instructions.
- From a `.cpu Z80` or `.cpu R800` line to the next `.cpu` of another CPU, the Z80's mnemonics
  (including `SLL`), its registers anywhere in an operand (`AF'` included) and
  the condition after a jump, call or return.
- From a `.cpu M6800`, `.cpu M6801`, `.cpu HD6301`, `.cpu M6809`, `.cpu HD6309` or `.cpu M50740` line
  to the next `.cpu`, the selected CPU's mnemonics and registers.
- From a `.cpu I8080` or `.cpu I8085` line to the next `.cpu` of another CPU,
  Intel's mnemonics and registers, `M` and `PSW` included.
- Instructions only at the start of a statement or after its label. A label
  named `LDA:`, an operand named `LDA` and `LDA` in a comment are not opcodes.
- Flow instructions separately from other instructions.
- Label definitions, constant assignments and symbol references.
- Index registers only in indexed operand syntax; `A` only in accumulator
  instruction syntax. `LDA A`, `ASL A+0` and `.byte X` retain ordinary symbols.
- Native `.cpu`, `.rom`, `.equ`, `.set`, `.byte`, `.word`, `.dword`, `.res`,
  `.org`, `.logicalorg`, `.align`, `.dum`, `.dend`, `.checksum`, `.section`,
  `.assert` and `.export` directives, processor identifiers (including the
  assembler's `65SC02` subset) and generated ROM type names.
- Native includes, macros, conditionals and repeats, including `.local`,
  `.paramcount`, `.ifblank` and `.exitmacro`.
- Hexadecimal, binary and decimal numbers, quoted literals, operators,
  punctuation and semicolon comments. A semicolon inside quotes is not a comment.

Semicolon line-comment toggling, parenthesis matching/navigation, quote pairing
and symbol-oriented word selection are included. Quoted text is recognized
lexically; highlighting does not imply the assembler supports string directives,
escapes or any additional syntax.

This is **syntax** highlighting, not semantic validation. It highlights the union
of supported mnemonics without checking the selected `.cpu`, an operand's range,
whether a name is defined, or a reference's kind. Unknown or unfinished source
is not marked as a compiler error; that is the language server's job, below.

## Language features

The extension starts `Retrocore.Debug --language-server` for `retrocore-asm` documents. It
uses `retrocore.languageServer.host`, or by default the repository's pinned tool once it is
restored (see [Projects](#projects)), and otherwise the host packaged with the installed
extension; a self-hosted extension uses the workspace's Release build,
`artifacts/AnyCPU/Release/Retrocore.Debug/net11.0/Retrocore.Debug.dll`, first.
`retrocore.languageServer.enabled` turns it off.

The server assembles with retrocore itself, so everything follows the real dialect,
includes and macros:

- **Errors as you type.** Each edit reassembles the file's assembly about a quarter
  second later. An error inside an include or a macro is reported where it is, with
  the include or invocation as related information.
- **Go to definition** for labels, constants and macros, across includes. In a
  source that does not assemble yet, column-0 labels and equates and `.proc`
  definitions are still found, and cheap locals resolve to the nearest definition.
- **Find all references** (Shift+F12) for labels, constants and macros: every use
  in code, across includes and the SDK's ROM sources, and every `<NAME>` link in a
  `;;` comment. Each use is resolved as going to its definition is, so a local
  label, or another assembly's name spelled the same, is not listed; strings and
  ordinary comments are skipped.
- **Hover:**
  - for a name: its value and where it is defined, with its `;;` documentation
    rendered (sections, links you can follow, inherited text), or the plain comment
    above its definition when it has none;
  - for an instruction: what it does, the flags it changes, and its addressing modes
    and opcodes for the CPU selected by the nearest `.cpu`;
  - for an assembled 6502 family instruction: that instruction instead, as it was
    assembled: its operand and addressing mode, the operand's value (in hex, decimal
    and as a character, or the symbol's address), what each flag it changes then
    says, its bytes and cycles, and its address in each expansion of its macro.
    A branch says when it is taken after the `CMP`, `CPX`, `CPY` or `SBC` just
    before it, unless a label or `.proc` lets other code reach it, or data just
    before could run that instruction as an operand (`.byte $2C`). On the NMOS
    6502, `ADC` and `SBC` set negative, overflow and zero from the binary result,
    so those say "in binary mode". **All *mnemonic* modes**
    opens every form in a Markdown preview;
  - for a directive: what it does;
  - for any line that emits code: its address and bytes.

  While debugging, VS Code shows the debugger's hover instead: a name's value now,
  followed by its `;;` summary. Hold Alt to see the full hover above.
- **Completion:** at an operation, the CPU's mnemonics, the directives and the
  assembly's macros; in an operand, its labels and constants, each with its
  documented summary.
- **Documentation checks** as warnings: `;;` comments that document nothing,
  links and `Inherit:` targets that don't resolve, unknown registers or symbols in
  `In:`/`Out:`/`Keeps:`, and uses of definitions marked `Deprecated:`.
- **Assembler warnings**, as the build prints them: a `.warning` directive's message
  (`user-warning`) and an NMOS 6502 `JMP ($xxFF)`, which reads its high byte from
  `$xx00` (`indirect-page-wrap`). `ignore=` and its quick fixes work for them as for
  the documentation checks.
- **Static analysis** of each routine's documented contract, once the other
  diagnostics are shown: a warning where a path to a return changes a register or
  flag that `Keeps:` lists (`keeps`), or one that `Uses:`, `Out:` and `Keeps:` don't
  list (`uses`), at the instruction that changes it, with the `;;` section as related
  information; and, faded as unnecessary, a conditional branch that is never taken
  (`never-taken`) and code that only the way it never goes reaches (`unreachable`).
  The next edit cancels a check still running, and routines whose code and callees
  an edit leaves alone are not analyzed again. `; retrocore: ignore=keeps:X` above
  the routine's `;;` block turns a `keeps` warning off wherever its instruction is.
- **Outline** of a file's labels, constants and macros, and **workspace symbol
  search** (Ctrl+T) across open assemblies and the SDK's ROM sources shipped beside
  the host, so `COUT` finds the Monitor's.

Each file is assembled as its own root unless an assembly already analysed
includes it; a MACRO-10 base such as `m6502.asm` is analysed through an overlay
that names it. The shared Microsoft BASIC sources in `src/Retrocore.Basic/Roms`
are found from the machine ROM roots across projects, as they are from the SDK's
sibling folders. If the root has a same-named `.cfg` beside it, the server
uses that linker configuration when assembling and reanalyzes on open-document
edits and watched workspace file changes (subject to `files.watcherExclude`).
An assembly source or include changed, created or deleted on disk (`.asm`, `.s`,
`.mac`, `.inc`), such as an include several roots share that no editor has open,
reanalyzes every root that read it, and, for a new file, any root whose assembly
failed, as one may for the missing include, and any project target whose sources
now include it; an open file's editor text wins over disk. Binary `.incbin` inputs are not watched: a root reads one again on its next
edit.
In a `.rom.asm` source, `.rom` metadata supplies the image's origin and size, as
it does for the source generator; a companion ca65 configuration takes precedence
for linking. The metadata is read before conditional assembly.
This is an editor-only convenience: CLI builds and debug launches require an
explicit `--config` or `linkerConfiguration` respectively. Files the extension does
not recognize as `retrocore-asm` (such
as `.s` sources) get language features once you select the language or add a
`files.associations` entry.

Not yet: find references, rename, semantic tokens and inlay hints, which need the
assembler to record where names are used.

## Documentation comments

`;;` comments are documentation, as `///` is in C#; plain `;` comments stay
ordinary. A `;;` block documents the definition directly below it, and a trailing
`;;` documents a constant or member on its own line. Sections are one line each:

```asm
;; Plots one lo-res block in the current color.
;; In:    A = row (0-47), Y = column (0-39), COLOR = the color in both nibbles
;; Uses:  A, GBASL, GBASH, MASK
;; Keeps: X, Y
;; See:   <SCRN>, <SETCOL>
PLOT:
```

`<Name>` links resolve through scopes, the rest of the assembly and the SDK's
modules (`<Monitor:COUT>`, `<$FDED>`, `<GETLN#Out>`), and `Inherit: <GETLN>` takes
another topic's documentation like `<inheritdoc>`. The debugger shows the routine
each stack frame is in as a scope in the Variables pane, with its `In:`/`Out:`
entries' current values, and reports a call that returns with a `Keeps:` register,
flag or memory location changed (launch options `checkContracts`: `warn`, `stop`
or `off`; `checkUses` to also check `Uses:`). The source generator copies summaries
of exported symbols into the generated C# members' XML documentation. The full
format is in [docs/DocComments.md](DocComments.md); the SDK's ROM sources
use it throughout.

## Native assembly

The native dialect, Retrocore's own, is specified in
[the native assembly reference](NativeAssembly.md). In brief:

- Labels end with a colon, constants are `Name = value`, and data is `.byte`, `.word`, `.res` and the like.
- Expressions use `$hex`, `%binary` and `'c'` with C's operator precedence, and `*` is the current address.
- `.cpu` selects `Mos6502`, `Wdc65C02`, `Rockwell65C02`, `Ncr65C02`, `65SC02`, `Z80`, `R800`, `M6800`, `M6801`,
  `HD6301`, `M6809`, `HD6309`, `M50740`, `M68000`, `M68030`, `TMS9900`, `GPL`, `I8080`, `I8085` or `W65C816`; one source
  may switch between families. W65C816 has [assembly with explicit immediate widths and disassembly](NativeAssembly.md#w65c816-tooling) and mnemonic
  completions; an Apple IIgs launch runs it, and a project targets it as `w65c816`. For standalone editor analysis of
  code above `$FFFF`, give it a section at the desired address.
- 8080 and 8085 operands are Intel's: `MOV A,M`, `LXI H,Table`, `PUSH PSW`, and `RST` with its number 0-7.
- The 6502 chooses zero page by value, with `a:`, `!`, `.w` and `z:` to force a width.
- Z80 memory and port operands are written in brackets (`LD A,[HL]`, `LD [IX+5],A`, `IN A,[$FE]`), so
  parentheses always group an expression.
- Macros, conditionals, `.repeat`, `.define`, `.struct`, `.enum`, `.charmap`, includes, `.incbin`, scopes,
  cheap `@` locals and `:` anonymous labels work as ca65's do, with native expressions.

Hover help lists each instruction's opcode bytes and cycles, and each directive's syntax. For assembled instructions
on the 6502, Z80, 8080/8085, MC6809 and HD6309, it describes that instruction with its operand; 6809 direct-page and indexed
effective addresses are identified as depending on DP or register state. The disassembler writes the same syntax.

### ca65 and single-object ld65 support

Select `AssemblyDialect.Ca65`, source/resolver dialect metadata, or a first-line
`; retrocore: dialect=ca65` pragma. ca65 sources use source-order address widths and
the shared includes, macros, conditionals, repeats, scopes and local labels.
Supported translations include:

- `.setcpu "6502"` / `"65C02"` / `"65SC02"`, `.p02`, `.pc02` and `.psc02`. As in
  ca65 2.19, 65C02 means the Rockwell instruction set, without `WAI` and `STP`;
- `.segment` (an optional `: zeropage`, `: absolute` or `: direct` suffix is
  accepted), `.code`, `.rodata`, `.data`, `.bss` and `.zeropage`;
- `.org` and `.reloc`, `.addr`, `.dword`, `.res`, `.align`, `.mac`, `.endmac` and
  `.endrep`;
- `.assert expression, severity, "message"`. Its warning severities are not yet
  assembler warnings, so `warning` and `ldwarning` fail like `error` and `lderror`
  when the condition is false;
- `.import` and `.importzp`, `.exportzp`, and `.global`/`.globalzp`, which export a
  name when it is defined and otherwise ignore it, as ca65 treats an unused import;
- `.macpack name`, which includes `name.mac` from the include path. ca65 builds its
  packages in, so put cc65's `asminc` directory in `AssemblyOptions.IncludePaths`;
- `.sizeof(Procedure)` for contiguous procedures, `.time` and `.version`.

Expressions use ca65's own operator precedence, which differs from native
precedence. From tightest to loosest:

1. unary `+ - ~ .bitnot < > ^` and `.lobyte()`, `.hibyte()`, `.bankbyte()`;
2. `* / .mod & .bitand ^ .bitxor << .shl >> .shr`;
3. `+ - | .bitor`;
4. `= <> < > <= >=`;
5. `&& .and .xor`;
6. `|| .or`;
7. `! .not`, which apply to the entire expression that follows them.

The front end writes each ca65 expression as an explicitly parenthesized native
expression, so `2 | 1 + 1` is 4 and `! 0 + 1` is 0, as in ca65. Macro arguments
are substituted as written and translated only where the expanded line uses them.
`.time` uses `AssemblyOptions.BuildTime`; `.version` reports the verified ca65
2.19 compatibility level (`$0213`).

In a single-object link only the linker can satisfy an import, so `.import` lines
check their names and otherwise do nothing. Linker-defined symbols are visible
without an import, where ca65 would report them undefined.

Without a configuration, linking uses ld65's built-in `none` target, the same text
as cc65 2.19's `cfg/none.cfg`: zero page starts at `$0080`, main memory at `$1000`,
with the usual STARTUP/LOWCODE/ONCE/CODE/RODATA/DATA/BSS ordering. Supply an
`AssemblySource` in `AssemblyOptions.LinkerConfiguration` for another layout:

```csharp
AssemblyOptions options = new(ProcessorVariant.Mos6502, 0x1000, 0x6800)
{
    Dialect = AssemblyDialect.Ca65,
    LinkerConfiguration = new(File.ReadAllText(@"sample\iie\link.cfg"), "link.cfg"),
    OutputFile = "sample.bin"
};
AssemblyResult result = new Assembler().Assemble(
    new AssemblySource(File.ReadAllText(@"sample\iie\main.s"), @"sample\iie\main.s"),
    options);
// Check result.Success and result.Diagnostics before accessing the output.
ReadOnlyMemory<byte> bytes = result.Files["sample.bin"];
```

The config subset supports:

- `MEMORY` start and size expressions, `file`, `fill`, `fillval`, `type` and
  `bank` (ignored), and `define`. A defined region exposes `__NAME_START__`,
  `__NAME_SIZE__`, `__NAME_LAST__` and `__NAME_FILEOFFS__`; a later region may
  start at an earlier one's `__NAME_LAST__`, as `apple2-asm.cfg` does;
- `SEGMENTS` load, ro/rw/bss/zp type, align (any positive value), start, offset,
  optional and define. A defined segment exposes its size, load and run symbols;
- `SYMBOLS` with `export` and `weak` values (a source definition overrides a weak
  one) and `import` entries;
- `FEATURES` `STARTADDRESS` for `%S`, which otherwise defaults to the options'
  origin. `CONDES` entries are accepted and ignored, because no constructors exist
  to collect.

Commas between attributes are optional, as in ld65. Unspecified `.res` and
`.align` fill bytes use the load region's `fillval`. As in ld65, `.align` in a
linker segment pads relative to the segment's start, and absolutely inside a
`.org` region. Regions maintain independent placement counters. Of cc65 2.19's
stock configurations, those without `run` attributes or a `FILES` block parse.
Sections
can be re-entered, BSS occupies memory without file bytes, and regions assigned
the same file concatenate in MEMORY declaration order. `%O` means `OutputFile`;
`file=""` suppresses file output. The assembler returns owned in-memory
`AssemblyResult.Files` and never writes those filenames itself. Section indices
and source maps remain available through the existing result properties.

This is not a multi-object linker: run/load relocation, the `FILES` block, other
attributes and unimplemented ca65 directives are
rejected rather than ignored. The source generator supports ca65-tagged ROM
inputs too, using `.rom` bounds for one padded output instead of the none layout.
It still resolves includes only from `AdditionalFiles`.

### ca65 SDK types and preprocessing

The ca65 front end also supports:

- `.define` / `.undefine`, including parameterized inline token definitions.
  Definitions expand before expression translation, outside strings/comments.
  Parameters are comma-delimited token lists; braces delimit a list without
  becoming part of it, while parentheses remain expression-grouping tokens.
  Expansion is bounded by the macro recursion limit.
- `.struct` / `.endstruct`, `.union` / `.endunion`, `.enum` / `.endenum`,
  `.tag`, and type/member `.sizeof`. Layouts emit constants, not storage.
  Struct fields advance by their storage sizes; union members share an offset.
  A named nested `.struct Name` opens a namespace with zero-based fields;
  `Member .struct` names a field whose anonymous children stay in the enclosing
  namespace. A type's `.org` changes field offsets, not its storage size.
- `.ident`, `.concat`, `.string`, `.strlen`, `.strat`, `.sprintf`, `.defined` / `.def`,
  `.definedmacro`, `.const` and `.blank`, and the numeric `.min`, `.max`, `.loword`
  and `.hiword`. `.sprintf` takes C-style `%c %d %i %o %s %u %x %X` conversions
  with flags, width and precision. As in ca65, a macro name is not a defined
  symbol for `.defined` or `.ifdef`. `.string` preserves an identifier's spelling;
  numeric expressions become decimal strings.
- Token-list functions `.match`, `.xmatch`, `.tcount`, `.left`, `.right` and `.mid`.
  A list is enclosed in braces or ends at the next comma. `.match` compares token
  types, so all integers match and `a`, `x` and `y` are distinct register tokens;
  `.xmatch` also compares values. Returned lists keep their original spelling.
- `.sizeof` on contiguous scopes and procedures, types and fields, and labels. As in
  ca65, a label's size is the size of the statement on its own line. A forward
  `.sizeof` of a label is accepted here, where ca65 reports the size unknown.
- ca65's built-in `CPU_*` and `CPU_ISET_*` constants, with the values ca65 defines.
- `.charmap` and `.asciiz`. Character mappings apply to emitted strings and
  single-quoted character constants, including instruction operands. `.asciiz`
  appends one zero after its string list.
- `.byt`, big-endian `.dbyt`, 24-bit `.faraddr`, `.lobytes`, and `.hibytes`.
  Data ranges are checked before emission.
- `.ifconst`, `.ifnconst`, `.ifnblank` and CPU-selection conditionals, alongside
  the existing conditional family. `.cpu` and instruction-set masks describe
  the selected CPU. Reference-dependent `.ifref` / `.ifnref` and `.referenced`
  remain errors.
- Labels on `.proc` lines. Listing/debug controls and `.out` are
  accepted without emitting bytes or forwarding messages to a host output
  stream; `.warning` is a warning under the `user-warning` rule. `.error` /
  `.fatal` fail with source-located messages. The `ubiquitous_idents` feature
  is accepted; unsupported feature flags are errors.

The optional `Ca65SdkTests` use all 75 cached cc65 `.inc` headers, selected with
`RETROCORE_CA65_ASMINC` or the sibling `asminc` directory in the dependency cache.
The tests compare emitted bytes and fully qualified defined symbols against
real ca65/ld65 debug data, preserving duplicate field names in different scopes.
Hardware fragments receive their parent platform's base-address definitions;
the sim65 fixture supplies its documented linker-defined peripheral address.
Interface declarations such as `zeropage.inc`'s `.globalzp` names stay in the
assembled program; ca65's built-in `CPU_*` constants are values here, not program
symbols, so they are left out of the symbol comparison. Other tests assemble programs
that load `generic`, `longbranch` and `cpu` with `.macpack` and include SDK headers.
External headers are not modified or vendored.

Conditions are evaluated before layout, so an expression that reads `*` or a label's
address is not constant there. A logical operator is still decided by one known
operand: a known-false `.and` operand, or known-true `.or` operand, decides the
condition. cc65's `longbranch.mac` chooses its short form with `.const` of a
location-counter expression, so its `j*` macros always produce the valid long form
here; ca65 uses a short branch for a nearby earlier target. `.ismnemonic` is not
supported.

### Merlin 8/Pro source

Select `AssemblyDialect.Merlin`, source/resolver metadata, or a first-line
`; retrocore: dialect=merlin` pragma. Column zero contains a label; indented text
starts with an opcode or directive. `*` and `;` in column zero are comments.
Operand whitespace follows the verified Merlin32 reference: `DFB 1, 2` emits
both bytes, rather than reproducing the historical Merlin 8 truncation rule.

```asm
; retrocore: dialect=merlin
        ORG $1000
        DSK example.bin
Value   EQU 1
Entry   LDA #Value+2*3
:again  DEX
        BNE :again
        ASC "READY"8D
```

Arithmetic is left-to-right, so the immediate above is 9. `.` is OR, `!` is XOR
and `&` is AND. Immediate `#<`, `#>` and `#^` select bytes of the whole remaining
expression; legacy `#/` is also accepted as a bank-byte alias, where Merlin32
reports an error. Character `"A"` is `$C1`, while `'A'` is `$41`. As in Merlin32,
values keep their low bits silently: an immediate or `DFB` keeps its low byte,
`DA`/`DW`/`DDB` their low 16 bits and `ADR` its low 24 bits, so `DFB -1` is `$FF`.
In data, `<` keeps a value, `>` shifts it right 8 bits and `^` 16, before the field
keeps its low bits. A fourth opcode character other than `L` forces absolute
addressing (`LDA: $10`); `L` selects 65816 long addressing, which is rejected.

Supported directives include `DFB`/`DB`, `DA`/`DW`, `DDB`, `ADR`, `ADRL`, `HEX`,
`DS`, `ORG`, `DUM`/`DEND`, `CHK`, `ERR`, and `ASC`/`DCI`/`INV`/`FLS`/`REV`/`STR`.
Delimiters below `'` set the high bit; string and hexadecimal chunks can be mixed.
DCI flips the final output byte's high bit, including a hexadecimal trailer.
STR prefixes the complete payload length; REV takes one string without trailers.
`DS \` pads to the next page. `BRK` may carry a signature byte (`BRK $12` or
`BRK #$12`). One `XC` selects 65C02. `XCE` assembles as `$FB` in every mode, as in
Merlin32, since 6502 code uses it to probe for a 65816. A second `XC`, `MX`,
`IF MX`, and other 65816-only operations are rejected.

`EQU` is textual, as in Merlin32, including an immediate operand marker such as
`Stack EQU #$FF` and `]` variables read at each use. The exception is `*`, which
means the location of the definition: `Here EQU *` names that address wherever it
is used. An unused EQU is published when its text is a valid expression over
defined names; otherwise, such as hexadecimal text for string trailers, it is
omitted, since Merlin32 accepts any unused EQU. `=` and `]` variables use
source-ordered versioned values;
a `]` address label assigns the current PC. Colon locals use the preceding
ordinary-label context. As in Merlin32, duplicate colon definitions in one
context receive distinct storage, while references bind to its first definition.
Wider source names are collision-checked and exposed through the immutable
`AssemblyResult.SymbolAliases` map.

Macros use `Name MAC` and `EOM`/`<<<`; invoke them with a bare name,
`PMC Name,arg1;arg2`, or `>>>`. Arguments are separated by `;` only, so an
argument such as `($06),Y` keeps its comma. `]1` through `]8` substitute
textually, `]0` is the argument count, and macro-body labels are
invocation-local. `DO`/`ELSE`/`FIN`, character-comparison `IF`, and `LUP`/`--^`
share the bounded expansion engine; in a `LUP`, `@` in a label becomes `A`, `B`,
`C` ... for each iteration, up to 26.

As in Merlin32, only the master file's PUT and USE lines include files; those in
an included file are ignored. PUT inserts its file each time, while USE loads a
macro file once. A name resolves through the source resolver as written, or with
`.s` appended when only that file exists. Merlin32's `4/` macro-folder prefix is
not supported.

SAV/DSK name one trimmed, owned in-memory `AssemblyResult.Files` output; they
never write source-directed host files. Multiple output filenames and external
Merlin linking are unsupported. The source generator accepts Merlin-tagged ROM
inputs, uses the Merlin default CPU or XC, and keeps `.rom`'s exact padded size.
`MerlinText.Decode` converts already-extracted high-bit, CR-separated disk text
to a Merlin-tagged source, rejecting embedded NULs and stripping trailing padding.

The optional `MerlinFrontendTests` run the approved Merlin32 v1.2 beta 2 executable
from the dependency cache (`RETROCORE_MERLIN32` can override its path). The source-only
corpus is [Olivier Jan's BIOS/JMON port](https://github.com/olivierjan/ROM-software-for-6502-SBC)
at `a487813378a05d7230326373fdee77cb8e1f7613`: MIT project code with retained
Apache-2.0 JMON notices. `RETROCORE_MERLIN_CORPUS` overrides its cache directory.
Both builds use the same staged sources: the misplaced macro file is copied
beside its user and the disabled BASIC is an empty stub. The monitor's two XCE
CPU-detection probes are assembled unchanged. All 12,288 output bytes are
compared. No ROM image or BASIC source is downloaded
or vendored. The previously approved Passport revision is ACME, not a Merlin
corpus, and is not used for this milestone.

### MACRO-10 source (Microsoft BASIC)

The MACRO-10 subset is the one Microsoft's published 6502 BASIC 1.1 source
(`m6502.asm`) uses, selected with `dialect=macro10`. MACRO-10 is bracket
structured, so a whole file is expanded at once: `IFE`/`IFN`/`IFG`/`IFGE`/`IFL`/
`IFLE`, `IFDEF`/`IFNDEF`, `IFIDN`/`IFDIF`, `IFB`/`IFNB` and `REPEAT` take
`<...>` bodies that may open and close mid-line and span lines; `DEFINE` macros
take `(dummy,...)` arguments, and `IRP`/`IRPC` iterate over one of them. `IF2`
text applies and `IF1` text does not, as in MACRO-10's final pass. Conditionals
may use label addresses, which the expander lays out as the native assembler
will. Lines from a `DEFINE` body are expansions of their call for debugging, and
a single-statement expansion debugs as its call line.

Numbers use `RADIX` (8 by default, and 8 and 9 keep their face value), `^D`,
`^O`, `^B` or a trailing decimal point; `"AB"` packs seven-bit ASCII; `.` is the
location counter. Operators from tightest: unary `-` `+` `^-`, `_` (shift),
`&` `!` `^!`, `*` `/`, then `+` `-`; `<...>` groups. Symbols are matched without
case to six characters, and names native syntax cannot spell, such as `$Z`, get
aliases in `SymbolAliases`. Labels end in `:`, `::` or `:!`; `=`, `==` and `=:`
assign, and a symbol assigned more than once is a native variable.

Each PDP-10 word is one 6502 byte: a lone expression or `EXP` item emits its low
byte, `XWD` its right half, `BLOCK` reserves, `ORG` moves forward. The 6502
instructions come from Microsoft's unpublished M6502 universal file, rebuilt
from the source's use: the usual mnemonics, an `I` suffix for immediate, `DY`
for `(zp),Y`, `DX` for `(zp,X)`, `JMPD` for `JMP (abs)`, `,X`/`,Y` indexing (a
trailing comma changes nothing) and `A` for the accumulator, with zero page
chosen when the address is known by then. `ADR` emits words and `DC "text"`
characters with the last one's high bit set. Listing and cross-reference
controls (`TITLE`, `SUBTTL`, `PAGE`, `SALL`, `XLIST`, `LIST`, `.XCREF`, `.CREF`,
`PRINTX`, `SEARCH`, `PURGE`) and `COMMENT` blocks are ignored.

The optional `Macro10FrontendTests` build `m6502.asm` from the dependency cache
for KIM-1 and Apple and compare them with the original KIM BASIC 1.1 and
Applesoft I binaries from mist64/msbasic. The published source is a later
revision than either release (its change log adds `GO TO`, the space check in
reserved words and several fixes, and Applesoft I has Apple's own statements),
so no byte-exact build exists; built with each release's configuration (RAM,
long errors), the zero-page layout matches and 78% of KIM BASIC and 67% of
Applesoft I appear in runs of eight bytes or more, and every remaining difference
examined is a source revision. The OSI and STM configurations of the published
source use symbols it never defines, as MACRO-10 would also report.

#### Overlays and Applesoft II

A MACRO-10 file can be an overlay: a list of edits to a pinned base file, so a
derived program ships only its changes and unchanged lines still debug in the
base file. The first line names the base and its SHA-256 (UTF-8, LF line
endings), which must match:

```
; retrocore: dialect=macro10 overlay=m6502.asm sha256=F3EC99C9...
;@REPLACE 18-18
LNGERR==1
;@END
;@INSERT AFTER 100
...
;@END
;@DELETE 200-210
;@END
```

Line numbers are the base's, one-based. The base is found through the
`SourceResolver`, relative to the overlay.

`AssemblyOptions.PredefinedSymbols` defines constants before any source is read.
Every dialect sees them, and MACRO-10 `IFDEF` does too, so a source can default a
switch with `IFNDEF NAME,<NAME==1>` that a build overrides.

The SDK's default Applesoft II (`src/Retrocore.Machines.Apple2/Roms/AppleSoft`) is a
fully documented, modular listing in Retrocore's native assembly. It assembles
byte-identically to the IIe ROM at $D000-$F7FF for both models: `ENHNCD` is 1 for the
Enhanced IIe (the default) and 0 for the original, `APPLE2GS` as 1 too gives the
[Apple IIgs](AppleIIgs.md#applesoft)'s, and `APPLE2C` the IIc's (1 or 2) or the IIc Plus's (3). Set `basicSource` to `macro10`
in an Apple II launch to assemble and debug Microsoft's `m6502.asm` (MIT, with its
`LICENSE` in `Microsoft6502Basic`) plus `applesoft.mac`, Apple's changes as an overlay. `AppleSoftTests` pin
the II Plus, both IIe, the IIc and the Apple IIgs ROMs by digest, and compare against your dumps when
`RETROCORE_IIE_ROMS` or `RETROCORE_IIGS_ROMS` is set.

The shared sources live in `src/Retrocore.Basic/Roms/Microsoft6502Basic` in the
repository and `Sdk/Roms/Microsoft6502Basic` when shipped. The debug host resolves
both layouts, including when assembling a repository source directly; see the
[shared-source README](../src/Retrocore.Basic/Roms/Microsoft6502Basic/README.md)
for using the plain file resolver on the repository's native root.

With the Monitor, the internal firmware and the video ROM
(`Roms/Apple2/System/CharacterGenerator.asm`, the font for either model, MouseText included),
the SDK builds the whole IIe: a launch with `roms` set to `sdk`, or one whose ROMs are in no
other place of [the ROM library](Roms.md),
assembles the ROMs from `sdkRoms` (or the copy beside the debug host) and runs them, so
the machine runs exactly the sources you debug.

The Disk II controller's ROMs are SDK sources too (`Roms/Apple2/DiskII`): the 16-sector card's
boot ROM (`Boot16.asm`, 341-0027) and sequencer (`Sequencer16.asm`, 341-0028), and the
13-sector card's (`Boot13.asm` and `Sequencer13.asm`, 341-0009 and 341-0010). Each
assembles byte-identically to its chip. The two boot ROMs share their code in `Boot.asm`;
a sequencer source lists its reading table in logical order, each entry a command and
the next state, and `Sequencer.asm` holds the shared writing table and lays both out as
the chip is wired. [DiskII.md](DiskII.md) explains the card and its sources.
A WOZ, NIB, `.dsk` or `.do`
`diskImage` boots through the 16-sector card, whose ROMs are built from them unless an IIe's
[ROM library](Roms.md) has others, or the older 13-sector card
where the disk needs it: a `.d13` image, 13-sector sectors in order, or a WOZ or NIB of a DOS 3.1 to
3.2.1 disk (`diskSectors` chooses either card), and the boot
ROM debugs at source level in slot 6. A `.po`, `.hdv` or `.2mg` image still goes
to the Retrocore Block Controller in slot 7 unless `diskController` is `diskII`, or `diskBootRom` is given with no
`diskController`. Dumps given as
`diskBootRom` and `diskSequencerRom` replace the SDK's; the known 341-0010 dump was read
from the boot ROM's socket, so it takes `sequencerLayout: "boot-socket"`. `DiskIISourceTests` pin
each chip by digest, and compare against the dumps in `%USERPROFILE%\Retrocore\disk2-roms`
(or `RETROCORE_DISKII_ROMS`) when they are there.

The overlay is maintained by hand.
Apple's text reads as `DT` strings, skip tricks as `SKIP1`/`SKIP2` or commented
opcode bytes, and every address operand is symbolic:

- Microsoft's labels sit where Apple's code puts them, with each keyword handler
  matched through both dispatch tables.
- Apple's keyword handlers and documented entry points have names: `HPOSN`,
  `HPLOT0`, `HGLIN`, `DRAW0`, `HANDLERR` and `GETARYPT`, for example.
- Page zero, the Monitor's entry points and the soft switches have their Apple names.
- Other branch and call targets are named after the routine they are in, in
  Microsoft's style (`HGLIN3`).

Immediates that are characters, tokens or error codes use m6502.asm's spellings
(`CMPI "?"`, `CMPI TOTK`, `LDXI ERRFC`); masks, limits and counts stay numeric.

#### Monitor and internal firmware

The SDK's native sources for the rest of the system ROM are in
`src/Retrocore.Machines.Apple2/Roms/System`:

- **`Monitor.asm`** covers $F800-$FFFF, including its subject files in the
  `Monitor` folder, for four Monitors: `MONITOR` 0 the Apple II's, 1 the
  Autostart Monitor, 2 the IIe's, where `ENHANCED` 1 (the default) selects the
  Enhanced IIe and 0 the original. Its names say what each routine does, and
  Apple's names are kept as historical names (`;; Also:`).
- **`Firmware.Original.asm`** and **`Firmware.Enhanced.asm`** cover $C100-$CFFF,
  the 80-column firmware and the routines the Monitor calls with internal ROM
  switched in, with their subject files in the `Firmware.Original` and
  `Firmware.Enhanced` folders. Their names say what each routine does
  (`Control::ScrollUp`, `AssembleLine`), and Apple's are historical names.
- **`Apple2cFirmware.asm`** covers $C100-$CFFF of the Apple IIc's ROMs and the IIc
  Plus's, the first bank's in those of two, with its subject files in the
  `Apple2cFirmware` folder. **`Apple2cSecondBank.asm`** and its folder cover the second bank
  of the IIc's ROMs 0, 3 and 4 and of the IIc Plus's, $C100-$FFFF, with the IIc Plus's
  disk drivers and accelerator in the `Apple2cPlus` folder.
- **`IIeEquates.asm`** names the IIe's page zero, soft switches and keys, and
  **`MonitorEntries.asm`** the Monitor's entry points, for the other sources. The
  firmware, the Disk II boot ROM and DOS (`Roms/Apple2/Dos`) include both, and the Monitor
  the first, so each name is defined and documented once.

Each assembles byte-identically to its model's ROM, and `SystemSourceTests` and
`Apple2SourceTests` pin the builds by digest. In the other sources, Apple's
documented entry points, tables, page-zero locations and soft switches have their
Apple names. Every routine and table has a comment describing what it does, with
its inputs and outputs where known.

The sources are maintained by hand. They assemble Apple II text through a high-bit
`.charmap`, so characters read as `'A'` and `"Apple //e"`, and they build their
tables from readable lists: the Monitor's disassembler tables from the opcode
matrix's addressing modes (`MODES IMP, INVALID, ...`) and its mnemonics
(`MNEMONICS 0, "BRK", "PHP", ...`), and its command tables from one `COMMAND key,
handler` list.

## Debugging on the IIe

[The Apple II guide](Apple2.md) covers the family in full: the models, their cards and ROMs, and the
SDK's sources of them.

`"machine": "apple2"` debugs the Apple II family; `model` picks which: `iie-enhanced`
(the default, with the 65C02 and MouseText), `iie` (the original IIe, with an NMOS
6502), `iic`, `iic-plus`, `iiplus` or `ii`. Launch configurations written for the IIe alone, with
`"machine": "apple2e"` and `model` `enhanced` or `original`, still work.

The II and II Plus have an NMOS 6502 and 48 KB, and no auxiliary memory, 80-column text
or double hi-res; their keyboards type only capitals, and slot 3 takes a card like the
others. Their ROMs are the dumps or the SDK's build of the same chips, by the rule
every machine shares: `roms` is `auto` (the default), `sdk` or `dumps`; `romDirectory`,
or `RETROCORE_IIPLUS_ROMS` or `RETROCORE_II_ROMS`, names a folder of 2716 chips that
must hold them; without either, the debug host looks in the cache's
`apple2-roms\APPLE II+` or `apple2-roms\APPLE II` and, under `auto`, uses the SDK's
build when the model's whole set is not there. The II Plus's are its five Applesoft chips (341-0011 to 341-0015), the
Autostart Monitor (341-0020) and the 7341-0036 character generator; the II's are its
three Integer BASIC chips (341-0001 to 341-0003) and its original Monitor (341-0004),
with the character generator and Autostart Monitor taken from an `APPLE II+` folder
beside them when they are not there.

- **IIc:** a IIe with a disk drive, serial ports and a mouse in place of slots, with
  [each of its four ROMs](Apple2.md#the-apple-iic). Applesoft debugs on its BASIC thread.
- **IIc Plus:** a IIc with a 3.5-inch drive and a 65C02 that runs at 4 MHz from a cache
  ([guide](Apple2.md#the-apple-iic-plus)).
- **II Plus:** Applesoft and the Autostart Monitor. Its Applesoft is the original IIe's but
  for its last byte, so Applesoft debugs on its BASIC thread and the SDK's Applesoft and
  Monitor sources apply.
- **Memory:** `ramKilobytes` gives the II or II Plus 16, 32 or 48 KB (the default) on the board.
- **II:** Integer BASIC and, as `monitor` says, the `original` Monitor (the default),
  whose reset stops at its `*` prompt (CONTROL-B starts Integer BASIC), or the
  `autostart` Monitor of later IIs. `"boardRevision": 0` gives the first boards' hi-res,
  which ignores bit 7: black, white, green and violet, without orange and blue.
  `"programmersAid": true` puts Programmer's Aid #1 in its D0 socket ($D000-$D7FF), from
  the dumps or the SDK's source, so `CALL -12288` starts its hi-res graphics and stepping
  into it shows the source.
- **Slot 0** (`slot0`): the II Plus has a `languageCard` (16 KB of RAM at $D000-$FFFF)
  unless it says `empty`; the II has nothing unless it says so. A `firmwareCard` holds
  the other model's BASIC and Monitor in ROM, Applesoft on a II and Integer BASIC on a II
  Plus, from `firmwareCardRoms` or the other model's dumps; $C080 selects it and $C081
  the board's ROM, as DOS 3.3's FP and INT do. Without the other model's dumps, the card
  holds the SDK's build of them. The Machine view's **Add Card** puts either card in.

On a II running Integer BASIC, or a II Plus with its Integer BASIC firmware card, a
`basic` launch takes an Integer BASIC file (named `.integer.bas`, or with
`REM retrocore integer` as its first line): it is tokenized exactly as Integer BASIC's
ROM would, a line its grammar refuses fails the launch with its message, and the program
goes into memory and runs on the BASIC thread, as Applesoft does. The thread follows
whichever BASIC is in memory, so Integer BASIC that DOS 3.3's INT loads into a language
card debugs the same way.

`softCard` puts Microsoft's Z80 SoftCard in a slot, 1 to 7, on any model; the manual
uses slot 4. The card has no ROM: a CP/M `diskImage` boots from the Disk II in slot 6,
and the 6502 hands the bus to the Z80. The Z80 shows as its own thread, **SoftCard
Z80**, beside the 6502's. Its lines' cycle counts, and a `CALL` or `RST` line's latest
call, are in Z80 T-states. A IIe's slot 3 belongs to the 80-column firmware, and slot 4
to the Mockingboard when it is in.

With `"dos": "3.3"` or `"3.2"`, a launch runs its program under DOS instead of loading it
into memory: the program goes on a fresh DOS disk, built from the SDK's DOS sources, as a
binary file named after the source, with a HELLO that BRUNs it. The IIe boots the disk
from a Disk II in slot 6 (the 13-sector card for DOS 3.2), and breakpoints in the program stop once DOS has run it. BRUN
starts a binary at its first address, so the program must too. `dosYear` picks the 1983
DOS (the default) or the 1980 one. [Dos.md](Dos.md) explains DOS and its sources.

The `retrocore` debugger steps through source in every dialect. A launch
configuration with `source` assembles a native, ca65 or Merlin file with retrocore
(`dialect` selects the front end, `linkerConfiguration` an ld65-style config),
loads each section at its address, and starts at `entryAddress` or the first
section; the debugger reads the assembly's source map directly. A source may select
a CPU the machine has, including an installed SoftCard, but a `.cpu` naming an
unsupported CPU fails the launch. A source starting with `.cpu Z80` or `.cpu I8080`
uses the SoftCard's address map and starts on its Z80 thread. Macro-only sets such as `Pcode` remain allowed. `program` and
`debugFile` instead load a prebuilt binary with a cc65 `.dbg` file or VICE labels.
On the Xerox Alto, `debugFile` can also be a BCPL program's load map ([the guide](AltoBcpl.md#debugging)).

SDK ROM sources shipped with the debugger are assembled at launch, each for the
launched model. Today they are:

- the Retrocore Block Controller's firmware (slot 7);
- Applesoft II;
- the Monitor;
- the internal $C100-$CFFF firmware;
- the Disk II's 16- and 13-sector boot ROMs, in slot six;
- DOS 3.3 (1983 and 1980) and DOS 3.2, where they run at $9D00, while memory holds their code.

They debug alongside the program. Each module is
tied to the memory it runs from (main or auxiliary RAM, a language-card bank,
internal ROM or a slot ROM), so code at the same address in different memory
never borrows another module's source, and a source line applies only while
memory holds the bytes it assembled to.

Macros debug as inline frames. Stopping on a line that invokes a macro shows that
line; step into moves one macro level inward without running anything, step over
runs the whole invocation, and step out leaves it. The call stack shows a frame
per macro level, named by its invocation, and a breakpoint on a macro body line
stops in every expansion. A module can treat single-statement macros as their
call line, as Applesoft does, since MACRO-10 sources define instructions as macros.

While debugging, the gutter shows the CPU cycles of each source line's latest
run. Consecutive instructions on one line, such as a macro's, add up.
The extension asks for full cycle snapshots only when their lines or calls change;
stops always send a full snapshot. `changesOnly` changes the cycle-event stream
for the whole debug session, so it affects every consumer of that session's events.

A `JSR` line also shows its latest call's cycles after the line's text, for
example `⤷ 17c`. That count covers the `JSR`, the subroutine with any calls it
made, and the return to the next instruction. A call whose return address is
discarded, for instance by resetting the stack, shows nothing.

**Retrocore: Clear Source Cycle Counts** clears both. With two machines running, the
counts shown are those of the machine the panel shows, and the command clears that
machine's (at **Machine off**, the active session's).

`Retrocore.Debug --assemble source output.bin` writes the binary and a cc65 `.dbg`
beside it (`--dbg`, `--dialect`, `--cpu`, `--origin $6000` and `--config` are
optional). The library writes the same format through `AssemblyDebugFile.Write`.
For ca65 sources it maps every address and line as ld65 does, including include
files, macro body lines and BSS.

`Retrocore.Debug --pascal catalog disk.dsk` lists the files on an Apple Pascal or
SOS disk, `--pascal extract` copies one out, and `--pascal disassemble` lists a
code file's p-code ([Pascal.md](Pascal.md#disks-and-code-files)).

`Retrocore.Debug --dos catalog disk.dsk` lists a DOS 3.3 or 3.2 disk's files,
with each binary file's address and length (`--json` for a machine to read), and
`--dos extract disk.dsk "NAME" out.bin` copies one out.
`Retrocore.Debug --cpm files disk.dsk` lists a CP/M disk's files, and `--cpm
extract`, `add` and `delete` copy one out, add one and delete one
([Apple2.md](Apple2.md#slots-and-cards)). `Retrocore.Debug
--disassemble --disk disk.dsk --file "NAME" out.asm` turns a binary file into
native source, or a plain file with `--origin`. It names what the program uses of
the Monitor, firmware, BASIC and DOS by the SDK sources' names (`--machine` and
`--dos` pick whose), takes a `--hints` file of entry points, data ranges, names
and comments, and checks that the source assembles back to the same bytes. The
`retrocore-disassembly` skill describes the whole process.

Included and Merlin `PUT` files map to their own lines, code after `.org` or Merlin `ORG` maps to its CPU addresses, and scoped
labels resolve as `scope::name` as well as by plain name. A relative file name
in an ld65 `.dbg` is looked up beside the sources named with full paths before
beside the `.dbg` itself, since ca65 records includes relative to its working
directory.

### The IIe's display and keys

The **Apple IIe** panel opens beside the editor when a session starts. While paused
it shows the beam's position, and with **Beam overlay** ticked (it starts off, and the
panel remembers it) a red cross where it is drawing; in blanking, where
the beam is off the picture, a dimmer marker at the left edge of its line (horizontal
blanking) or the bottom edge (vertical blanking).

When a session ends, its panel stays with the last picture, dimmed, and says
**Machine off**. **Restart** starts the same launch again, with the cards and disks it
last had; **Start Machine…** picks another; **Close** closes the panel. The next
session's picture replaces it. To have the panel close instead, set
`retrocore.display.onSessionEnd` to `close`.

With two machines running at once, the panel shows one, and plays only its sound and
sends it only its keys; its **BASIC** button opens that machine's program, and the
source cycle counts are that machine's. It moves to the other when you make that the
active debug session, choosing it in the Call Stack view, and shows its last picture.
When the one shown ends, the panel shows **Machine off**, with **Restart**, until the
other machine sends a frame, as it runs, steps or stops; with
`retrocore.display.onSessionEnd` set to `close`, it closes and opens again with that
frame.

**Scale: sharp**, the default, draws each dot as a whole number of screen pixels, as
large as fits: 560x384 physical pixels and its multiples on the IIe, 768x576 and its
multiples on the Model I, allowing for Windows display scaling. **Scale: fit** fills
the panel's width instead; sharp falls back to it when the panel is too small for 1x.
The panel remembers the choice.

**Screen** picks the machine's monitor: **Color composite** (the default on the Apple II family other than the
IIgs, and on the Apple III, NTSC Ataris and PAL 64s) and
**Color TV** on machines with composite video (below), **Color** on those machines other than the IIgs,
**Color RGB** on a IIe, IIc or IIc Plus (an RGB monitor: hi-res in solid colors with no
fringing, and white text) and on a IIgs, whose color monitor is an RGB one (`"screen": "color"` in a
launch), or a monochrome monitor of the time, **Black and white**,
**Green** or **Amber**, on any machine but the Model 100 and the STacy with its own panel, which have no menu. The
menu's tooltips say how each looks on the machine shown. On an Apple II, a monochrome monitor shows every one of the 560 dots on its
own, so double hi-res text and the mouse desktops are sharp instead of smeared into
color; on the others it lights the picture in the phosphor's color. The `screen` launch
option sets where a session starts; once you pick one in the panel, the panel keeps it
for later sessions on machines that have it. On an Apple IIgs **Hi-res colors** beside it shows hi-res in the
machine's own colors or a IIe's (`hiresColors` in a launch), and is kept likewise.

**Color composite** shows patterns of fine dots as the solid colors composite video makes of them and leaves text
sharp: on the Apple II family, the Apple III (in Apple II emulation), the Color Computers (not on an RGB monitor), NTSC Atari 400, 800, XL and XE,
the IBM PC's CGA, the PCjr and the Tandy 1000. On the Apple IIgs it is **Color RGB** with Super Hi-Res's fine stripes
blended into solid colors, which no output of the machine gives. On a PAL 64 it is a PAL monitor, which blends two colors
on alternate lines into one.
**Color TV** shows those machines, the Apple IIgs, the 64, and the NTSC VIC-20, 128 (its 40 columns), TI-99/4A, ColecoVision, Adam and MSX,
as a television of the time did: text is softer, and color runs into its neighbors or fringes them. A machine without them, such as any other PAL one, refuses them as
a `screen` option and doesn't list them. The machines' own pages in `docs` say what each shows.

With a mouse card in, a strip under the screen says so. Click the screen to capture
your mouse for it: the strip and the screen's border light up and say **press Esc to
release it**. The Lisa, the Apple IIgs, the Macintosh and the Atari ST always have their mice, which you capture the same
way, as you do the Apple IIc's and IIc Plus's unless `controllerType` puts something else on its connector, and the
IBM PC's or the Tandy 1000's when `serialPort` `mouse` puts one on the serial port, and the 1351
that `controllerType` `mouse1351` puts on a 64 or 128.

**Speed** on the key bar runs the machine at 1x (its real speed), 2x, 4x or 8x its
clock, or Max, as fast as the host can, from the moment you pick it; the `speed`
launch option sets where a session starts. While it runs, the status line shows the
speed the debug host measures, such as `Running · 1.00× · 1.02 MHz`, or at Max how
fast it really goes. Sound plays only at 1x.

**Disk speed** and **Tape speed** offer **Normal**, **Fast** and **Skip** for the
installed drive kinds. Normal uses the chosen machine speed. Fast unthrottles
the whole machine while the media is active, then returns to the chosen speed;
it runs the same guest cycles, so timing-sensitive programs still work (but on
a 286 clone, whose BIOS's disk calls then take fewer). Skip
skips supported operations and falls back to Fast without changing the selection.
Both speeds default to Fast.
The [media speed guide](Devices.md#media-speed) lists current support.
Use `diskSpeed` and `tapeSpeed` in launch configurations; the old `fastDisk` and
`fastCassette` booleans remain accepted.

Click the screen to type into the machine. While it has focus, its keys go only to the machine, so
Ctrl+P is CONTROL-P rather than Quick Open; function keys (the debugger's F5, F10
and F11) and Ctrl+Shift+P still reach VS Code, as does Cmd on a Mac. The keys that
aren't letters:

| Key on the IIe | In the panel | On the key bar |
| --- | --- | --- |
| CONTROL with a key | **Ctrl** with a letter or `@ [ \ ] ^ _` | **Ctrl**, then the key |
| CONTROL-C (stops a BASIC program) | **Ctrl+C** | **Ctrl-C** |
| CONTROL-RESET | **Ctrl+F12** or **Ctrl+Break** | **Ctrl-Reset** |
| Open Apple | hold **left Alt** | **Open Apple** stays down until clicked again |
| Closed Apple | hold **right Alt** | **Closed Apple** likewise |
| ESC, TAB, DELETE, arrows, RETURN | **Esc**, **Tab**, **Delete**, arrows, **Enter** | **Esc** |

To paste, right-click the screen and choose **Paste**, or press **Shift+Insert**.
This works on every machine. The clipboard's text is typed into the machine as if
you typed it, waiting for the program to read each key, so a pasted BASIC listing
enters line by line. On the Apple II and the Apple III keys go in at a typist's pace,
with a pause after each line, so a program with its own type-ahead, such as Apple
Pascal's Editor, doesn't lose them as it scrolls. Each line ending is RETURN. Typographic quotes, dashes and
ellipses become their ASCII forms. Control characters and anything else without a
key are left out. The II Plus types capitals, as its keyboard does. **Ctrl+V** is
CONTROL-V, like any other Ctrl letter, and doesn't paste.

Open Apple with CONTROL-RESET restarts the machine, as on the real keyboard, and
Closed Apple runs the self-test. This works even when the debugger stops at the
reset and you let go of the keys: an Apple key that is down at a reset stays down
for a tenth of a second of the machine's running time, long enough for the firmware
to read it. A
CONTROL-C takes the place of any typed key the program hasn't read yet, since BASIC
checks for it without reading other keys.

A game controller (Xbox, PlayStation, Switch Pro and most others) is the Apple
joystick while the machine runs, even with VS Code in the background: its left
stick or d-pad moves paddles 0 and 1, and A, B and X (Cross, Circle and Square)
press buttons 0, 1 and 2. A second controller is paddles 2 and 3. The Machine
view's **Game port** row names the controllers it sees, and the launch option
`"controllers": false` turns them off.

With `"controllerType": "koalaPad"` a KoalaPad touch tablet is in the game port instead, on
the Apple II and the Apple IIgs: the pointer over the picture is its stylus, off the picture
the stylus is lifted, and the left and right mouse buttons are the pad's. The Atari, the
VIC-20, the Commodore 64 and 128 and the Color Computers take one too
([KoalaPad](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/KoalaPad.md)).

The panel plays the IIe's sound while it runs. The `sound` launch option sets what
you hear, and the key bar's **Sound** button changes it during the session:

| `sound` | You hear | Emulation cost |
| --- | --- | --- |
| `off` | nothing | none |
| `speaker` (the default) | the IIe's speaker, in mono | about 2% |
| `mockingboard` | the speaker and the Mockingboard's two sound chips, in stereo | about a quarter, as the chips' output is worked out every cycle |

The Mockingboard is a card in slot 4, and a launch leaves it out unless `sound` is
`mockingboard` or `mockingboard` is `true`; `"mockingboard": false` keeps it out even
then, and you hear the speaker. The Machine view's **Add Card** puts it in
during a session. The **Sound** button offers the Mockingboard only while it is in,
and taking it out goes back to the speaker.

Sound plays in time only at the machine's real speed (`speed` 1, the default);
running faster, the panel drops sound rather than fall behind. Browsers start audio
only after a click or key, so if the button says to, click the screen.

The key bar's **Volume** slider sets how loud it plays, 50% to start; the panel
remembers it while it stays open.

## Debugging on the Apple III

`"machine": "apple3"` debugs an Apple III, or with `"model": "iiiplus"` an Apple III Plus, whose
`interlace` sets its interlace switch: `ramKilobytes` (128, 256 or 512), `disks` for
.D1-.D4, `fastDisk`, `sound` and `controllers`, game controllers on the joystick ports
(on by default). The boot ROM is `apple3.rom` from `romDirectory`,
`RETROCORE_APPLE3_ROMS` or the cache's `apple3-roms/mame/apple3`, or else assembled from
the SDK's `BootRom.asm`, which is byte-identical to the chip and debugs as a ROM module (a
dump that differs from it, as MAME's archived sets do at $FFC0-$FFEF, runs without its source);
`roms` chooses (`auto`, `sdk` or `dumps`), as on the Commodores. Memory references can name a bank:
`system`, `bank0` and up, `rom`, or an X-byte such as `x81` for SOS's extended
addresses. See [the Apple III guide](Apple3.md).

`softCard3` puts Microsoft's SoftCard /// in a slot, 1 to 4 (its boot disk looks from
slot 4 down), so its own CP/M disk boots from `disks`. The Z80 shows as its own thread,
**SoftCard /// Z80**, and `z80:` names memory as it sees it, through the card's mapping
PROM: Z80 `$0000` is the Apple's `$2000`, the I/O page is at `$A000` and zero page at
`$F000`. A `.cpu Z80` source loads at `z80:$0100` and starts there with the Z80 holding
the bus, until its `OUT ($00),A` gives it back. Its lines' cycle counts, and a `CALL` or
`RST` line's latest call, are in Z80 T-states.

## Debugging on the TRS-80 Model I

`"machine": "trs80-model1"` debugs a Model I with the same source debugging, call
stack, cycle counts and `Keeps:` checks; a Z80 `CALL` or `RST` line shows its latest
call's cycles as a `JSR` line does. The machine is configured by:

- `rom`: `level2` (the default) or `level1`, the **ROM** setting in the Machine view
  and Start Machine's options; a `basic` launch takes that Level's files, `.level2.bas`
  or `.level1.bas`;
- `revision`: Level II `1.3` (the default) or `1.2`;
- `ramKilobytes`, `expansionInterface`, `diskController`, `lowercase` and `doubler`
  (`percom` for NEWDOS/80's double density, `tandy` for Radio Shack's, or `both`);
- `characterGenerator`: `stock`, or `kit` for the Radio Shack lowercase kit's font
  (the default with `lowercase`);
- `snow`, which shows the video snow of CPU access to video RAM;
- `cassette` (a `.cas` tape to play), `fastCassette` (on by default: run
  unthrottled while the cassette motor runs) and `disks` (JV1, or JV3 with a
  `.jv3` extension, for drives 0-3).

The ROMs are MAME's dumps or the SDK's build of the same chips, which are
byte-identical, so the Model I needs no external files: `roms` is `auto` (the default),
`sdk` or `dumps`, and the dumps, under MAME's names (`rom-a.z1`-`rom-c.z3` for 1.2, the
`_alt` parts for 1.3, `level1.rom` and `mcm6670p.z29`), are in `romDirectory`, else
`RETROCORE_TRS80_ROMS`, else the cache's `trs80-roms/extract` when they are there; `auto`
otherwise assembles them from the SDK's sources. Those sources
(`Level2.asm` or `Level1.asm`) also debug as ROM modules, so a breakpoint in a ROM
routine stops there, and stepping into a ROM call from a program goes into its source.
A dump that is not the same bytes as its source's build, `Level1.asm`'s or the revision's
`Level2.asm` build, gets neither the source nor the BASIC thread.

A program (`source` or `program`, loaded at `$7000` by default) runs after the ROM
has booted for `bootSeconds` (1 by default), so the ROM's RAM vectors and device
control blocks are set up for its ROM calls; [the sample](../sample/trs80/hello.asm)
prints through `DISPLAY_CHAR`. Running keeps to the machine's real speed unless
`speed` says otherwise.

The panel shows the 64x16 display (32 columns in wide mode) and takes keys: arrows,
**Home** for CLEAR, **Escape** for BREAK and **Ctrl+F12** or **Ctrl+Break** for the reset button,
which is also **Reset** on the key bar. The reset button boots a disk when there is
a disk controller, and otherwise restarts BASIC with the program kept. **TRS-80: Insert Cassette…**, **Record
Cassette…** and **Eject Cassette** handle tapes (a recording is a changed tape, which **Save** in the Drives view writes),
and **TRS-80: Insert Disk…** and **Eject Disk…** ask which drive when there are several. Each does what the Drives view's own command does,
so a changed tape or disk that would come out is asked about first.

## Debugging on the Apple-1

`"machine": "apple1"` debugs an Apple-1 with the same source debugging, 6502 call
stack, cycle counts and `Keeps:` checks. The machine is configured by:

- `ramKilobytes`: 4 (the default) or 8 from `$0000`;
- `highRam`: the 4 KB bank at `$E000` where BASIC loads and runs (on by default);
- `cassetteInterface`: the Apple Cassette Interface, started with `C100R` (on by
  default);
- `cassette` (a `.wav` tape, which plays from the start of the session) and
  `fastCassette` (on by default: run unthrottled while a tape plays or records);
- `loadBasic`: Apple-1 BASIC in the `$E000` bank at power-on, as if its tape had
  been loaded, so `E000R` starts it (on by default with `highRam`).

The Monitor is `wozmon.bin` from `romDirectory`, `RETROCORE_APPLE1_ROMS` or the
cache's `apple1-roms`, with the cassette interface's PROM and BASIC, `aci.bin` and
`basic.bin`, beside it where they are there; `roms` chooses (`auto`, `sdk` or `dumps`).
Otherwise they are assembled from the SDK's sources, as the terminal's character
generator always is, so the Apple-1 needs no external files. `WozMonitor.asm` and
`Aci.asm` also debug as ROM modules: a breakpoint on `ECHO` stops as each character
goes to the screen. So does Apple-1 BASIC's `Basic.asm`, while BASIC is in memory.

A `basic` launch runs an Apple-1 BASIC file: `.apple1.bas`, or a `.bas` whose first
line is `REM retrocore apple1`. It starts BASIC, puts the program in and types `RUN`,
and the **BASIC** thread debugs it by statement, as on the other machines: breakpoints
and stepping in the file's lines, GOSUBs in the call stack, the variables and FOR
loops, and the program in memory as text. A key typed while the program runs stops
it, as on the machine; **Program stops** reports that as `A key in` its line.

A program (`source` or `program`, loaded at `$0300` by default) runs after the
Monitor has set up the PIA, so it can print through `ECHO` ($FFEF) and return to the
Monitor with `JMP $FF1F`.

The panel shows the 40x24 terminal, which takes about 60 characters a second as the
real one does. **Backspace** types the back arrow (`_`), **Escape** ESC, and
**Ctrl+F12** or **Ctrl+Break** RESET; the key bar has **Esc**, **Reset** and **Clear
Screen**. Letters arrive as capitals. Tapes go in and out from the cassette's row in
the [Drives](#machine-and-drives) view; a recording is a changed tape, which **Save** writes as a WAV file, and
an eject asks about one not saved.

## Debugging on the Model 100

`"machine": "trs80-model100"` debugs a TRS-80 Model 100, or with `"model": "102"` a Tandy 102. `roms` chooses its ROM, as
for the other machines: `sdk` builds it from the SDK's source, byte-identical to the US dump; `dumps` takes yours, which
is found in `romDirectory` (or `RETROCORE_TRS80M100_ROMS`, or the cache's `trs80m100-roms`) as `m100rom.m12` or
`m102rom.m12`; and `auto`, the default, takes it the same way, except that with no folder named it builds from the SDK's
source when the cache has no dump that loads. A named folder must hold the dump. `rom` names a dump's file, with `auto` or
`dumps`. Its options:

- `ramKilobytes`: 8, 16, 24 or 32 (the default);
- `optionRom`: an option ROM's file;
- `ramImage`: a file that keeps the RAM between sessions, loaded before the power comes on and saved as the session
  ends and at the recovery journal's checkpoints once it has changed; `coldStart` starts from empty RAM anyway, and
  replaces the image at the first checkpoint after;
- `time`: the clock's start, the host's time by default;
- `files`: host files to put in RAM's directory, so the menu lists them: `.ba`, `.do` and `.co` files, BASIC text
  as `.bas` and text as `.txt`;
- `cassette`: a `.wav` tape, or a `.ba`, `.do` or `.co` file, which goes on tape as the ROM saves it; it plays when the
  ROM runs the motor (`CLOAD`, `OPEN "CAS:"` or `CLOADM`), and Record in Retro Devices makes a `.wav` one;
- `tpdd`: a `.pdd1` (TPDD) or `.pdd2` (TPDD-2) disk image, or a host folder served as a TPDD disk; **Start Machine**
  offers the image formats and **Insert Folder** in Drives mounts a folder. Guest writes to a folder take effect at once;
- `fastCassette`: run as fast as possible while the motor moves a tape, true by default;
- `sound`: `speaker` (the buzzer) or `off`.

Model 100 BASIC has `.model100.bas` source files, and `.ba` files open as listings. While BASIC is at its prompt,
**Retrocore: Open BASIC Program** edits the program it has open. With the US Model 100's or Tandy 102's ROM, the SDK's
source of the ROM is mapped, so the debugger steps through the ROM by name, and `basic` launches a BASIC file on a
BASIC thread: statements, breakpoints on its lines, GOSUBs on the call stack, the BCD variables and FOR loops, and
BASIC's errors. A program (`source` or `program`, loaded at `$E000` by default) runs once the ROM has set up its RAM,
and can print with `RST 4`. The display is the 240x64 LCD; its buttons are F1-F8, LABEL, PRINT, PASTE, PAUSE, BREAK,
and GRPH, CODE and NUM, held with the next key, and Reset turns the machine back on after `POWER OFF`. [The Model 100
guide](Trs80Model100.md) has the rest.

## Debugging on the Altair 8800

`"machine": "altair"` debugs a MITS Altair 8800 with the same source debugging, cycle
counts, `Keeps:` checks and I/O port watchpoints; the call stack follows `CALL`, the
conditional calls, `RST` and interrupts. The machine is configured by:

- `ramKilobytes`: 1 to 64 from `$0000` (64 by default);
- `switches`: the front panel's 16 switches, whose high 8 are the sense switches
  `IN $FF` reads;
- `baudRate`: the terminal's, on the 88-2SIO and the 88-SIO, 9600 by default, or 110 with `"terminal": "teletype"`;
- `console`: the board the terminal is on, `2sio` (ports `$10` and `$11`, the default)
  or `sio` (the 88-SIO, ports `$00` and `$01`);
- `upperCase`: caps lock, so letters type as capitals, as Altair BASIC needs;
- `cassetteInterface`: the 88-ACR at ports `$06` and `$07` (on by default), and
  `cassette`, a `.tap` tape that plays at 300 baud from the start;
- `fastCassette`: run as fast as possible while a tape plays or records (on by default);
- `disks`: up to four SIMH `.dsk` disk images, for drives 0 to 3: 8-inch ones on the
  88-DCDD, or Minidisks on the 88-MDS; or up to three `.nsi` 5.25-inch ones for North Star's
  controller;
- `diskController`: the 88-DCDD at ports `$08` to `$0A` (on when `disks` are given),
  `minidisk`, the 88-MDS in its place (the default when the first of the `disks` is a
  Minidisk), or `northStar` for North Star's at `$E800` (the default when the first is an
  `.nsi`), whose boot PROM is the dump `mds-a-boot.bin` or the SDK's build, as `roms`
  chooses ([North Star's disks](Altair8800.md#north-stars-disks));
- `printer`: a printer on the 88-C700 interface at ports `$02` and `$03`, which it brings,
  and `printerLineFeeds`, `computer` for CP/M
  ([Printing](Altair8800.md#printing)); `linePrinter` fits the interface alone;
- `command`: a command typed at CP/M's first prompt, such as a program's name;
- `proms`: the boot PROMs, `dbl` (MITS's disk boot loader at `$FF00`, fitted with the
  88-DCDD), `mdbl` (its Minidisk boot loader there, fitted with the 88-MDS), `dbl33` (an
  early `dbl`), `hdbl` (a hard disk loader and monitor at `$FC00`) and `mbl` (the
  multi-boot loader at `$FE00`, which loads tapes, fitted for a `cassette` with no program
  and no controller);
- `terminal`: `glass`, the ADM-3A (the default), `teletype`, a Teletype Model 33 at 110 baud, or
  `teletypeFast`, one that keeps up with `baudRate`
  ([The Teletype](Altair8800.md#the-teletype));
- `startProm`: the PROM to start at, by those names, fitted too; by default (`auto`) MBL,
  when fitted, for a `cassette` with no program and no controller, otherwise the first
  fitted;
- `roms` and `romDirectory`: where the PROMs come from. MITS's dumps, `dbl.bin`,
  `mdbl.bin`, `dbl33.bin`, `mbl.bin` and `hdbl.bin`, from `romDirectory` or
  `RETROCORE_ALTAIR_ROMS`, and without either, those in the cache's `altair-disk` folder
  when they load; otherwise the SDK's build of the same PROMs. `roms` chooses, as on the
  PET: `auto` (the default), `sdk` or `dumps`.

The Altair has no ROM of its own. A program (`source` or `program`, loaded at `$0100` by
default) starts there; on the 88-2SIO it sets up the first ACIA (`$03`, then `$15`, to
port `$10`) and talks to the terminal through ports `$10` and `$11`. The panel shows the
80x24 terminal, which follows the ADM-3A's controls. **Ctrl** with a letter types its
control character, the arrow keys send ^H, ^J, ^K and ^L, and **Ctrl+F12** or
**Ctrl+Break** is RESET; the key bar has **Esc**, **Reset** and **Clear Screen**. The
machine's front panel is under the terminal, with its lights and working switches; **Front
Panel** hides and shows it. Tapes go in and out from the cassette's row in [the
Drives view](#machine-and-drives); a recording is a changed tape, which **Save** writes and an
eject asks about when it is not saved.

Altair BASIC runs from an image you supply: launch it as a `program` with
`"loadAddress": 0`, `"entryAddress": 0` and `"upperCase": true`, and set the sense
switches for the terminal's board. A `basic` launch debugs a program in 4K, 8K or Extended BASIC
(`.altair4k.bas`, `.altair8k.bas` or `.altairextended.bas`), with `program` naming the image, or in Disk BASIC
(`.altairdisk.bas`), with its disk first in `disks`. [The Altair guide](Altair8800.md) has the settings for each
version, and covers the hardware.

A launch with only a `cassette` starts at MBL's `$FE00`, which loads one of MITS's tapes,
such as BASIC's, with the switches set for the 88-ACR and the terminal's board. A tape of
BASIC 3.2 needs `"console": "sio"`, and MITS's software takes only capitals (`"upperCase":
true`).

A launch with `disks` starts at DBL's `$FF00`, MDBL's for a Minidisk, or North Star's `$E900`
for an `.nsi`, which boots the disk in the first drive, such as CP/M 2.2 (with
`"upperCase": true`). The drives are in Retro Devices, where disks go in and out and a disk
CP/M has changed is saved back to its image.

## Debugging on the IMSAI 8080

`"machine": "imsai"` debugs an IMSAI 8080 as the Altair is debugged. The machine is configured by:

- `ramKilobytes`: 1 to 64 from `$0000` (64 by default);
- `switches`: the front panel's 16 switches, whose high 8 `IN $FF` reads;
- `baudRate`: the SIO 2's and the MIO's, 9600 by default;
- `software`: IMSAI's SCS-1 (`scs1`) or 4K, 8K or 9K BASIC (`basic4k`, `basic8k`, `basic9k`) from the SDK's sources, started
  in RAM with nothing in drive 0;
- `upperCase`: caps lock, so letters type as capitals, as IMSAI's BASICs need; on by default with `software`;
- `disks`: up to four images for the FIF floppy system, `.dsk`, `.img`, IMD, DMK or Teledisk;
- `diskController`: fits the FIF without a disk;
- `command`: a command typed at the first CP/M prompt that stays a second with the disks idle, such as a program's name;
- `memoryProtection`: RAM 4A boards, whose 1 KB blocks a program protects;
- `priorityInterrupts`: the PIC-8, with `interruptLevels` and `clockIntervals` for its jumpers;
- `mio`: the MIO, `second` beside the SIO 2 or `terminal` in its place, with a `cassette` (`.tap`), `cassetteBitRate` and
  `fastCassette`;
- `linePrinter`: the LIF and a printer;
- `vio`: the VIO-C video board, whose screen takes the terminal's place, with the terminal as its keyboard on the SIO 2's
  channel that `terminalPort` names (`a`, or `b` for CP/M 2.2); `vioFirmware` and `vioCharacters` are files to use in place of the
  SDK's builds;
- `floppyFirmware`: a 2 KB file to run as the FIF's firmware, in place of the SDK's build from source (`sdkRoms` names
  another folder of sources).

A launch with a disk in drive 0 and no program boots it, such as CP/M or IMDOS. The drives, the cassette and
the printer are in Retro Devices.

The IMSAI has no ROM but the VIO-C's. A program (`source` or `program`, loaded at `$0100` by default) starts there; one that uses the
terminal sets up the SIO 2's first 8251 (`$4E`, then `$27`, to port `$03`) and talks to the terminal through ports `$02` and `$03`. The
real machine waits stopped for RUN at power-on and after RESET, and the debugger presses it, except after the front
panel's own RESET. The terminal and its keys work as the Altair's do, and [the front panel](Imsai8080.md#the-front-panel)
is under it. [The IMSAI guide](Imsai8080.md) has the hardware, an example, and the settings for IMSAI's
Self-Contained System and BASICs.

## Debugging on the Processor Technology Sol-20 and Sol-10

`"machine": "sol"` debugs a Processor Technology Sol-20 (`"model": "sol20"`, default, 48 KB S-100 RAM, 85-key
keyboard) or Sol-10 (`"model": "sol10"`, 1 KB onboard system RAM, 70-key keyboard), with SOLOS disassembly symbols,
64×16 video, serial and parallel ports, and two CUTS Kansas City cassette recorders (`.wav`, `.svt`, and `.ent`
tapes). On the Sol-20, `"diskController": "northStar"` (or 89,600-byte `.nsi` images in `"disks"`) fits the
single-density North Star MDS-A floppy controller at `$E800`–`$EBFF` with three drives (`EXEC E900`);
`"diskController": "northStarDoubleDensity"` (auto-selected when any disk image is a 179,200-byte `.nsi` or more than
three drives are listed) fits the double-density North Star MDS-A-D controller with four drives (`EXEC E800`, accepting
both double- and single-density `.nsi` images); and `"diskController": "helios"` (or `.raw` / zipped `.raw` images in
`"disks"`) fits the Helios II 8-inch PerSci 270 disk controller at ports `$F0`–`$F7` with `HOLD` DMA (boot PTDOS with
`"personality": "bootload"`). SOLOS
builds from the SDK's `Solos.asm` source when no dump is present (`roms: "auto"` or `"sdk"`); set `romDirectory` or
`RETROCORE_SOL_ROMS` to supply external dumps (`solos.bin`/`4.1_s3.bin`, `consol.bin`, `bootload.bin`, or
`dpmon.bin`). See [the Sol guide](Sol.md) for all launch options and the
North Star DOS console personalization recipe.

## Debugging on the Ohio Scientific Model 400

`"machine": "osi400"` debugs an Ohio Scientific Model 400 Superboard, a single board with 1 KB of RAM, an ACIA with a
terminal, and OSI's serial monitor in a 1702A PROM, with the same source debugging, cycle counts and `Keeps:` checks.
The machine is configured by:

- `model`: the CPU, `6502` (the default, OSI's 414A kit) or `6800` (the 415A kit);
- `monitor`: the monitor PROM, the 6502's `65a`, or the 6800's `68a` (the 68A 8K at `$FE00`, the default) or `68a2`
  (the same monitor at `$FF00`);
- `bootProm`: on the 6502, OSI's H/D/M boot PROM at `$FF00`;
- `pia`: the optional PIA at `$FD00`;
- `baudRate`: the ACIA's, 1 to 9600 (the default);
- `romDirectory`: PROM images in place of the SDK's builds (`65A_FE00.bin`, `65A_boot_FF00.bin` and `68A2.bin`),
  `RETROCORE_OSI_ROMS` by default.

A launch stops at the reset entry, the monitor's or with `bootProm` the boot PROM's, in its SDK source. A program (`source` or `program`, loaded at `$0200`
by default) starts there once the monitor has set up the ACIA, and must fit in `$0000`-`$03FF` or a mirror of it; it can print through the
monitor's `WriteCharacter` (`$FE0B` on the 6502, `$FE88` in the 68A 8K). The 6800's call stack follows `JSR`, `BSR`,
`SWI` and interrupts; a step over `WAI` stops at the wait, which nothing on the board would end. The exception filters stop at the 6502's `BRK` or
the 6800's `SWI`. The panel shows the 80x24 terminal with the ADM-3A's controls, as the Altair's does, and the key bar
has **Esc**, **Reset** and **Clear Screen**. [The Model 400 guide](Osi400.md) has the hardware and the
monitors' commands.

## Debugging on the TRS-80 Color Computer

`"machine": "coco"` debugs a Color Computer 1, 2 or 3, chosen by `model` (`coco1`,
`coco2`, the default, or `coco3`), with the same source debugging, call stack, cycle
counts and `Keeps:` checks; the call stack follows `JSR`, `BSR`, `LBSR`, `SWI` and
interrupts on the 6809's S stack. The machine is configured by:

- `ramKilobytes`: 4, 16, 32 or 64 on a CoCo 1 or 2, 128 or 512 on a CoCo 3;
- `colorBasic` and `extendedBasic`, the CoCo 1 and 2's ROM versions;
- `lowercase` (the MC6847T1 VDG), `artifacts` (`blue-red`, `red-blue` or `none`; on a CoCo 3, on the composite
  monitor, with `$FF98`'s burst phase bit clear)
  and, on a CoCo 3, `monitor` (`composite` or `rgb`) and `gime` (`1986`, the default, or `1987`,
  whose timer counts one less);
- `cpu`: `6809`, the default, or `6309`, the Hitachi 6309 many owners put in its place, whose added registers and
  instructions the debugger shows. A project target whose `cpu`, its own or its
  project's, is `6309` has it without this;
- `cartridge` and `autostart`, a `.ccc` or `.rom` ROM pack; Start Machine offers both on every CoCo model. It is
  fitted at launch, with no save-back; live hot-swap is not implemented here;
- `multiPak`, the Multi-Pak Interface: `{ "slots": [...], "switch": 1-4 }`, each slot `null`, `"diskController"`,
  `"rs232Pak"` or a ROM pack (its path, or `{ "path": ..., "autostart": false }`), in place of `cartridge`,
  `diskController` and `rs232Pak`; without it, two or more of those go in a Multi-Pak themselves (the RS-232 Pak in
  slot 1, a ROM pack in slot 3, the disk controller in slot 4), its switch on the pack's slot or else the controller's.
  Machine shows the Multi-Pak's selection and each slot, the disk controller's with its drives;
- `diskController`, `diskBasic` and `disks` (JVC, VDK or DMK images for drives 0-3);
- `cassette`, `fastCassette` and `sound` (`speaker` or `off`);
- `controllerType`: `koalaPad` for Radio Shack's TRS-80 Touch Pad, a KoalaPad, as the right
  joystick, whose stylus is the pointer over the picture;
- `serialCable` (`printer`, the default, or `line`) and `serialBaud` (600 by default) for the serial I/O port,
  and `rs232Pak`, the Deluxe RS-232 Program Pak at `$FF68`, with its terminal ROM (`EXEC &HC000`); what each
  sends goes to the file Record names in Retro Devices.

Color, Extended and Disk BASIC are the SDK sources `ColorBasic.asm`, `ExtendedBasic.asm`
and `DiskBasic.asm`, the CoCo 3's ROM is those with its patches and `Coco3.asm`, and the RS-232 Pak's terminal
ROM is `Rs232Pak.asm`, so every model needs nothing else, disk controller and pak included, and debugging steps into the
sources, on a CoCo 3 in the copy of its ROM it runs from RAM. Every model runs `.colorbasic.bas`
files on the BASIC thread with `basic`, the CoCo 3 on Super Extended Color BASIC. `roms` chooses between
the SDK's build and MAME's dumps (such as `coco3.rom`), from `romDirectory`, `RETROCORE_COCO_ROMS` or the
cache's `coco-roms/extract`; by default the dumps when they are there. A program
(`source` or `program`, loaded at `$3000` by default) runs after BASIC has started for
`bootSeconds` (2 by default); [the sample](../sample/coco/hello.asm) prints through
Color BASIC's `CHROUT` vector.

The panel shows the screen and takes keys: arrows, **Home** for CLEAR, **Escape** for
BREAK and **Ctrl+F12** or **Ctrl+Break** for RESET, which are also on the key bar. The
TRS-80 cassette and disk commands work as on the Model I. See the
[Color Computer guide](Coco.md) for what is emulated.

The Drives view lists the direct cartridge slot or all four Multi-Pak slots. ROM packs can be inserted, replaced or
ejected; the direct or CTS-selected slot says **reset to start**. An unselected slot can change without reset. A disk
controller or RS-232 Pak in a slot is launch-only and never replaced by a ROM action. Cartridge images are not saved
back.

`model` is also a clone's, `cp400`, `mx1600`, `color64`, `cd6809`, `microsep1600` or `microsep3`, which has its own BASIC, built
from the SDK's sources without a dump. It takes the options above but `colorBasic`, `extendedBasic` and `lowercase`, and `gime` and
`monitor` only on the Micro-SEP Model 3; `artifacts` is `none` by default on the Brazilian ones. The Micro-SEP 1600's BASIC has Spanish words. See
[the clones](Coco.md#the-clones).

`"machine": "dragon"` debugs a Dragon, a Color Computer relative with a parallel printer port and,
except on the Tano, a PAL display, in the same way. `model` is `dragon64`, the default, `dragon32`, `tano64` (the 64 for
NTSC), `dragon200` or `dragon200e`, which has Spanish letters. It takes `cpu`, `cartridge` (a ROM image or a `.dgn` file), `autostart`, `cassette`,
`fastCassette`, `sound`, on the Dragon 32 `ramKilobytes` (32 or 64), and on the Tano `artifacts`. `disks` (`.vdk`, `.dsk`,
`.jvc` or `.dmk`) puts a disk controller in the cartridge port, whose DOS `dragonDos` or `dosRom` picks. Its
ROMs are the SDK's sources `DragonBasic.asm`, `CharacterGenerator.asm` (the 200-E's) and `DragonDos.asm`, or MAME's dumps (`roms`). `basic` runs a `.dragonbasic.bas` file on the [BASIC thread](#the-basic-thread). See the [Dragon guide](Dragon.md).

## Debugging on the ColecoVision

`"machine": "colecovision"` runs OS7 and the cartridge at `$8000`. The Drives view's cartridge slot takes `.col`,
`.rom` and `.bin` images: standard, MegaCart and X-in-1 ROMs can be inserted, replaced or ejected live, with
**reset to start**. A launch that joins several files is launch-only; restart to change it. A debugger-loaded program
is an in-memory overlay and asks before it is discarded for replacement. No cartridge image is saved back. See the
[ColecoVision guide](ColecoVision.md).

## Debugging on the BBC Micro

`"machine": "bbc"` debugs a BBC Micro, chosen by `model` (`bbcb`, the default, or
`bbca`), with the same source debugging, call stack, cycle counts and `Keeps:` checks.
The machine is configured by:

- `diskInterface`: the Model B's Intel 8271 and DNFS, on by default;
- `disks`: SSD or DSD images for drives 0 and 1, a DSD's second side being drive 2 or 3;
- `cassette`: a `.uef` tape, or a file with an `.inf` file beside it; `fastCassette`
  and `sound` (`speaker` or `off`).

MOS 1.20, BASIC II, DNFS 1.20 and the SAA5050's characters are the SDK sources
`Mos.asm`, `BbcBasic.asm`, `Dnfs.asm` and `Saa5050.asm`, so both models need nothing
else, and debugging steps into the sources. Each paged ROM socket is its own memory
area, so a breakpoint in `BbcBasic.asm` or `Dnfs.asm` stops only while ROMSEL has that
ROM paged in. MAME's dumps (`os12.rom`, `basic2.rom`, `dnfs120.rom` and `saa5050`), from
`romDirectory`, `RETROCORE_BBC_ROMS` or the cache's `bbc-roms/extract`, replace the
sources' ROMs when the debug host finds the whole set, and `roms` chooses, as on the PET. A program (`source` or `program`, loaded at `&2000` by default) runs after the MOS
and BASIC have started for `bootSeconds` (2 by default); [the sample](../sample/bbc/hello.asm)
prints through `OSASCI`.

The panel shows the screen and takes keys: arrows for the cursor keys, **End** for
COPY, **Escape** for ESCAPE, **Backspace** for DELETE, and **Ctrl+F12** or
**Ctrl+Break** for BREAK. VS Code keeps F1-F11, so the function keys f0-f9 are on the
key bar, with Escape, Copy and Break. The **BRK instructions** filter stops at each
error the MOS, BASIC or the DFS raises. See the [BBC Micro guide](BbcMicro.md)
for what is emulated.

## Debugging on the Atari ST

`"machine": "atarist"` debugs an Atari ST's 68000, with its keyboard's HD6301 as a second thread, on MAME's
dumps of TOS and the keyboard's firmware, or without them runs every model on the SDK's build of its TOS
(1.00 to 2.06).
`model` picks the ST, the Mega ST, the STacy, the STE or the Mega STE, `tos` the version of TOS or `boot` for the first
520STs' boot ROM, which starts a disk, `ramKilobytes` the memory, `monitor` the color or monochrome screen, `disks` the
images in drives A and B, and
`cartridge` a ROM in the cartridge port. `executable` starts a GEMDOS program from a disk built for it, stopping
at its first instruction with its symbols' names, with `programFiles` beside it and a `commandLine`.
Function breakpoints such as `gemdos Fopen` stop at TOS's calls by name. The key bar has Help, Undo, F1 to F10 and
**Joystick**, which makes the numeric keypad one. See the [Atari ST guide](AtariST.md).

## Debugging on the Commodore PET

`"machine": "pet"` debugs a PET, chosen by `model`: `pet2001-basic2`, the 2001 with
the BASIC 2 upgrade ROMs that the 2001-N has (the default); `pet2001`, the 1977 PET
with BASIC 1, the white screen and the chiclet keyboard; `pet4032`, the PET 4032 with
BASIC 4 and its disk commands, the graphics keyboard and a 4040 as device 8; or
`pet4032-business`, the same with the business keyboard. It has the same source
debugging, 6502 call stack, cycle counts and `Keeps:` checks. The machine is configured
by:

- `ramKilobytes`: 4, 8, 16 or 32; 8 by default, or 32 on a 4032 (16 makes it a 4016);
- `basicRevision`: BASIC 1's first chip on a `pet2001`, `revised` (901447-09, the
  default) or `original` (901447-01), or BASIC 4's `$B000` chip on a 4032 (901465-23
  or 901465-19);
- `snow` (on by default on a `pet2001`, off on the others): a CPU access to video RAM
  while a line is drawn shows as snow, as on the 2001's board;
- `sound`: `speaker` (the default; the VIA's CB2, as a speaker on the user port plays
  it) or `off`;
- `screen`: `green` (the default with BASIC 2), `white` (the default on a `pet2001`)
  or `amber`;
- `cassette1` and `cassette2`: a `.tap`, `.wav`, `.prg` or `.t64` tape in each
  Datasette, with PLAY down. A `.prg` or the programs in a `.t64` go in as the tape
  SAVE writes. `fastCassette` (on by default) runs flat out while a cassette motor runs;
- `diskUnits`: the device numbers of Commodore dual drives on the IEEE-488 bus, 8 to
  15, such as `[8]`, and `diskModel`, `4040` (the default) or `2040`; `disks`: `.d64`,
  `.d67` or `.g64` images for the first unit's drive 0, its drive 1, then the next
  unit's (without `diskUnits`, as many units as they need, from device 8, and on a 4032
  at least one; `[]` leaves it out). A 4040 runs
  its own DOS 2.0 and controller ROMs, MAME's `c4040` set, and a 2040 DOS 1.2, its
  `c2040` set, from `driveRomDirectory`, else the folder the PET's dumps are looked for
  in, whatever `roms` says. Without its set, a drive runs the SDK's build of its ROMs.

BASIC, the screen editor and the kernal are the SDK sources `Basic1.asm`,
`Basic2.asm` and `Basic4.asm`, `Editor1.asm`, `Editor2.asm` and `Editor4.asm`, and
`Kernal1.asm`, `Kernal2.asm` and `Kernal4.asm`, which assemble byte-identically to the
chips, so the PET needs no external files, and debugging steps into the sources as ROM
modules. `basicSource: "macro10"` instead selects the original Microsoft source with the
PET's `Basic1.mac`, `Basic2.mac` or `Basic4.mac` overlay. Dumps from `romDirectory` or `RETROCORE_PET_ROMS`, MAME's `pet2001`,
`pet2001n`, `pet4016` and `pet4032b` chips, in the folder or its folder for the set,
replace the sources' ROMs when given, and without either, those in the cache's
`pet-roms/extract` folder when they load. `roms` chooses: `auto` (the default), `sdk`
to build from the sources whatever dumps there are, or `dumps` to refuse the launch
without them.

A `program` that is a `.prg` loads where its first two bytes say. One at `$0401` is a
BASIC program: BASIC's pointers are set and `RUN` is typed (`"run": false` leaves it
at the prompt). Any other starts at its load address, or `entryAddress`. A plain binary,
or a `source`, loads at `$0800` by default. On BASIC 2 and 4, a `BRK` enters the
machine-language monitor; ticking the Breakpoints view's BRK filter stops there first.

A `basic` launch runs a Commodore BASIC file: `.cbmbasic.bas`, or a `.bas` whose first
line is `REM retrocore cbmbasic` (`petbasic`, the dialect's old name, still works in
both). One dialect serves every PET, the VIC-20 and the 64: the machine's ROMs decide, BASIC 1
on a `pet2001`, BASIC 4 on a 4032 and BASIC 2 otherwise. The editor knows BASIC 4's
words, `DLOAD`, `DIRECTORY` and the rest, which have hovers. These files' language id
is now `retrocore-cbmbasic`; a `files.associations` entry or `[retrocore-petbasic]`
settings block that names the old id needs the new one.

The panel shows the 40x25 screen. **Escape** is STOP, **Home** HOME, the arrows the
cursor keys, **Backspace** DEL, **Insert** INST and **Tab** the business keyboard's
TAB; lowercase letters type their keys
unshifted, which the PET shows as capitals. The key bar has **Stop**, **Clr** (the
shifted HOME) and **Reset**: the PET has no RESET key, so Reset, **Ctrl+F12** and
**Ctrl+Break** reset the 6502, PIAs and VIA, keeping memory, as a reset switch does.
Each Datasette's row in the [Drives](#machine-and-drives) view has its keys: insert a
tape (with PLAY down), **Play**, **Record**, **Stop**, **Rewind** and eject. Record
with no tape in puts in a blank one. A recording is a changed tape: ejecting it asks
to save or discard it, as a changed disk does, and **Save to Its Image** and **Save
As...** save it. In the [Machine](#machine-and-drives) view, **Add Card...** on a free
**Device 8** to **Device 15** row connects a 4040 or a 2040 there, and its two drives
take disks: `OPEN 15,8,15,"N0:NAME,ID"` formats one, and `SAVE "0:NAME",8` and
`LOAD "$0",8` work as on a PET. On a 4032, BASIC 4's `HEADER "NAME",D0,IID`,
`DSAVE`, `DLOAD` and `DIRECTORY` do the same. A 2040 reads a disk once `OPEN 15,8,15,"I0"`
initializes it. A disk the drive wrote is a changed disk, which saves back to its D64,
D67 or G64 image. See the [PET guide](Pet.md) for what is emulated.

## Debugging on the Commodore VIC-20

`"machine": "vic20"` debugs a VIC-20, with the same source debugging, 6502 call stack,
cycle counts and `Keeps:` checks. The machine is configured by:

- `video`: `ntsc` (the default: the 6560, a 1.02 MHz 6502 and kernal 901486-06) or
  `pal` (the 6561, a 1.11 MHz 6502 and kernal 901486-07);
- `ramExpansion`: `none` (the default, 5 KB), `3k` (at `$0400`, as the VIC-1210 adds),
  `8k`, `16k` or `24k` (blocks 1 to 3, as the VIC-1110 and VIC-1111 add), or `32k`
  (the 3K and 24K together). With 8K or more, BASIC starts at `$1201` and the screen
  moves down to `$1000`;
- `controllerType`: `koalaPad` for a KoalaPad in the control port, whose stylus is the pointer
  over the picture;
- `sound`: `speaker` (the default; the VIC's three tones and noise, as the TV plays
  them) or `off`;
- `screen`: `color` (the default), `tv` on NTSC (a color television), `white`, `green` or `amber`;
- `cartridge`: a cartridge in the expansion port, a file or a list of its chips: MAME's
  chip files, named for where they go (such as `game.a0`, `game.b0` and `game.20`), a `.prg` at
  its address, or a VICE `.crt`. Start Machine offers `.b0` for `$B000`. One that signs itself at `$A000` starts
  at power-on; cartridge RAM is volatile and is not saved back;
- `cassette`: a `.tap`, `.wav`, `.prg` or `.t64` tape in the Datasette, with PLAY down.
  A `.prg` or the programs in a `.t64` go in as the tape SAVE writes. `fastCassette`
  (on by default) runs flat out while the cassette motor runs;
- `diskUnits`: the device numbers of drives on the serial bus, 8 to 11, such as `[8]`,
  and `diskModel`, `1541` (the default) or `1540`; `disks`: `.d64` or `.g64` images for
  those drives in the order `diskUnits` lists them (without `diskUnits`, as many drives
  as they need, from device 8). Each drive runs its own DOS on its own 6502, from MAME's
  `c1541` set (901229-06) or `c1540` set, in `driveRomDirectory`, else the folder the
  VIC-20's dumps are looked for in, whatever `roms` says;
- `printer`: `mps801`, `mps802` or `mps803`, one of Commodore's printers, on the serial bus as device 4, or 5 with `printerUnit`, with
  `printerSpeed`, `printerLayout`, `printerFonts` and `printerPaper`
  ([Printers](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Printers.md));
- `userPort`: `rs232` for an RS-232 interface on the user port, device 2, with a terminal at the other end, which runs at
  `serialBaud` (1200 by default).

BASIC, the kernal and the character ROM are the SDK sources `Vic20/Basic.asm`,
`Vic20/Kernal.asm` and `Vic20/CharacterGenerator.asm`, which assemble byte-identically
to the chips, so the VIC-20 needs no external files, and debugging steps into the
sources as ROM modules: BASIC in the shared Commodore and Microsoft modules, through its
end in the kernal's chip, and the kernal in its own files. Dumps from `romDirectory` or
`RETROCORE_VIC20_ROMS`, MAME's `vic20` or `vic20p` chips, in the folder or its folder
for the set, replace the sources' ROMs when given, and without either, those in the
cache's `vic20-roms/extract` folder when they load; `roms` chooses, as on the PET.

A `program` that is a `.prg` loads as the kernal's LOAD does. A BASIC program, one at
BASIC's start on some VIC-20 (`$0401`, `$1001` or `$1201`), moves to this machine's
start and is linked again there, so a program saved on an unexpanded VIC-20 runs on an
expanded one; BASIC's pointers are set and `RUN` is typed (`"run": false` leaves it at
the prompt). Any other starts at its load address, or `entryAddress`. A plain binary, or
a `source`, loads at `$1400` by default. A `BRK` goes to the kernal's warm start;
ticking the Breakpoints view's BRK filter stops there first.

A `basic` launch runs a Commodore BASIC file, `.cbmbasic.bas` or a `.bas` whose first
line is `REM retrocore cbmbasic` (or the old `petbasic`), in the VIC-20's BASIC 2,
wherever the expansion puts its program.

The panel shows the VIC's picture in colour. **Escape** is RUN/STOP, **Home** HOME,
the arrows the cursor keys, **Backspace** DEL and **Insert** INST; lowercase letters type
their keys unshifted. The key bar has **Run/Stop**, **Restore**, **Stop+Restore** (the
kernal's warm start, back to `READY.` with the program kept), **Clr**, **Home**, **C=
Shift** (which switches between the upper-case and graphics characters and the
lower-case ones), **f1** to **f8**, and **Reset**: the VIC-20 has no RESET key, so
Reset, **Ctrl+F12** and **Ctrl+Break** pull the expansion port's reset line, resetting
the 6502, the VIAs and the drives and keeping memory. The Datasette's row in the
[Drives](#machine-and-drives) view has its keys, as the PET's do. In the
[Machine](#machine-and-drives) view, **Add Card...** on a free **Device 8** to **Device
11** row connects a 1541 or a 1540 there: `OPEN 15,8,15,"N:NAME,ID"` formats a disk,
and `SAVE "NAME",8` and `LOAD "$",8` work as on a VIC-20. A disk the drive wrote is a
changed disk, which saves back to its D64 or G64 image.

## Debugging on the Commodore 64

`"machine": "c64"` debugs a 64, with the same source debugging, 6502 call stack, cycle
counts and `Keeps:` checks. Its ROMs (BASIC 901226-01, the
kernal 901227-01, -02 or -03, and the characters 901225-01) come from
[the ROM library](Roms.md), unless `roms` is `auto`, `sdk` or `dumps` or there is a
`romDirectory` ([C64.md](C64.md#roms) has those). Debugging steps into BASIC's source,
`C64/Basic.asm` and the shared modules (its chip's part while BASIC is mapped, and its
part of the kernal's chip while the kernal is), and the kernal's, `C64/Kernal.asm`, while
the kernal is mapped, when their builds are the machine's ROMs. The machine is configured by:

- `video`: `ntsc` (the default: the 6567R8 and a 1.02 MHz 6510) or `pal` (the 6569 and a
  0.99 MHz 6510), and `vicModel` `6567r56a` for the first NTSC VIC-II;
- `kernal`: the kernal's revision, `1`, `2` or `3` (the default), when `roms` chooses neither a set nor a kernal;
- `sid`: `6581` (the default) or `8580`, and `sound`: `speaker` (the default; the SID)
  or `off`;
- `cia`: `6526` (the default) or `8521`;
- `cassette`: a `.tap`, `.wav`, `.prg` or `.t64` tape in the Datasette, with PLAY down;
- `cartridge`: a `.crt` (any type the 64 has: normal, the bank-switching ones, the
  Action Replay, the Final Cartridges and EasyFlash) or a raw 8K or 16K ROM, with
  `cartridgeUltimax` for a raw 4K or 8K Ultimax one. Unsupported CRT hardware is refused; cartridges with volatile
  RAM or freezer state remain launch-only and are not saved back; EasyFlash's flash is read as ROM;
- `diskUnits`, `disks` and `diskModel`: 1541s (the default) or 1581s on the serial bus as devices 8 to 11, and `.d64` or
  `.g64` images for the 1541s, as on the VIC-20 (the 64 takes no 1540), with the
  library's ROMs, or those in `driveRomDirectory`; a `.d81` puts a 1581 at its device
  whatever `diskModel` says, and a 1581 takes `.imd`, `.dmk` and `.hfe` too;
- `printer`: one of Commodore's printers, as on the VIC-20;
- `controllers` (on by default) and `joystickPort`: the first game controller's left
  stick or d-pad is the joystick in control port 2, or the port `joystickPort` names,
  and any of A, B, X and Y fires; a second controller is the other port's;
- `controllerType`: `koalaPad` for a KoalaPad in control port 1, whose stylus is the pointer
  over the picture, or `mouse1351` for Commodore's mouse there (`mouse1351Joystick` in its joystick
  mode); the first game controller is then port 2's, whatever `joystickPort` says;
- `ramExpansion`: `1700`, `1764` or `1750`, one of Commodore's RAM expansion units (128, 256 or
  512 KB) in the expansion port in place of a cartridge; the banks `reu0:` and up show its RAM, 64 KB each;
- `userPort`: `rs232` for an RS-232 interface on the user port, device 2, with a terminal at the other end, which runs at
  `serialBaud` (1200 by default);
- `screen`: `composite` (the default on PAL, which NTSC lacks), `color` (the default on NTSC), `tv` (a color television),
  `white`, `green` or `amber`.

Each address reads what the PLA maps there now, as the 6510's port at `$01` chooses,
and the [Memory](#memory) view names `$A000`, `$D000` and `$E000` by it. Memory
references and breakpoints can name a bank: `ram:`, `basic:`, `kernal:`, `char:` (the
character ROM) and `io:` read their own bytes wherever they are mapped, so a function
breakpoint on `basic:$A7AE` stops only while BASIC is mapped, and one on `ram:$A7AE`
only while the RAM under it is. The Variables view's **Chips** scope lists the VIC-II's,
the SID's and both CIAs' registers, decoded, with what no read shows, such as the raster
interrupt's line, the timers' latches and the SID's write-only registers.

A `program` that is a `.prg` loads as the kernal's LOAD does: one at `$0801` is a BASIC
program, whose lines are linked where BASIC starts, BASIC's pointers set, and `RUN` typed
(`"run": false` leaves it at the prompt). Any other starts at its load address, or
`entryAddress`. A plain binary, or a `source`, loads at `$C000` by default. A `basic`
launch runs a Commodore BASIC file in the 64's BASIC 2, on the BASIC thread, while BASIC
is mapped.

The panel shows the VIC-II's picture in colour. The keys are the VIC-20's: **Escape** is
RUN/STOP, **Home** HOME, the arrows the cursor keys, **Backspace** DEL and **Insert**
INST. The key bar has **Run/Stop**, **Restore**, **Stop+Restore**, **Clr**, **Home**,
**C= Shift**, **f1** to **f8**, **Joystick**, **Freeze** (a freezer cartridge's button)
and **Reset**: the 64 has no RESET key, so Reset, **Ctrl+F12** and **Ctrl+Break** pull the expansion port's reset line. **Joystick**
makes the numeric keypad a joystick: off, then control port 2, then port 1. 8, 2, 4 and 6
push it (7, 9, 1 and 3 diagonally), and 0, 5 or the keypad's Enter fire. As on a 64, a stick held in
either port shares the keyboard's lines, so typing while it is held reads extra keys.

The Machine view lists the Datasette, whose keys and tape work from its row in the Drives
view, and the cartridge; its **Add Card** puts a 1541 or a 1581 on a free device, 8 to 11.
**Start Machine** takes a tape, a cartridge or a disk for the 64 too.

## Debugging on the Commodore 128

`"machine": "c128"` debugs a 128, with two threads: **C128 8502** and **C128 Z80**, which
runs while the MMU gives the Z80 the bus (the BIOS's start-up and CP/M). Its ROMs are MAME's
`c128` set when the debug host finds it (318018, 318019 and 318020 of the year's revisions,
251913-01 for C64 mode and the characters 390059-01), from `romDirectory`,
`RETROCORE_C128_ROMS` or the cache's `c128-roms/extract`, in the folder or its `c128`
folder; without them, the SDK's build of the same chips, and `roms` chooses, as on the PET.
Debugging steps into the ROMs' sources in `C128` (BASIC 7.0, the monitor, the screen editor,
the kernal and the Z80 BIOS) while each is mapped, and in C64 mode the 64's. The machine is
configured by:

- `video`: `ntsc` (the default: the VIC-IIe 8564 and a 1.02 MHz clock) or `pal` (the 8566 and
  0.99 MHz), on the same ROMs, which find out which they run on; the television choice is NTSC's;
- `romYear`: `1986` (the default: BASIC 318018-04 and 318019-04, the kernal 318020-05) or
  `1985` (-02, -02 and -03);
- `display`: `40` (the default) or `80`, which starts with the 40/80 DISPLAY key down, so the
  screen editor starts on the VDC;
- `controllerType`: `koalaPad` for a KoalaPad in control port 1, whose stylus is the pointer
  over the picture, or `mouse1351` for Commodore's mouse there (`mouse1351Joystick` in its joystick
  mode);
- `ramExpansion`: a RAM expansion unit, as on the 64;
- `cartridge`: in place of one, a cartridge: a `.crt` signed for the 128 (normal, Warp Speed 128, Partner 128 or
  Magic Desk 128), a raw 8K or 16K ROM with the 128's header or any of 32K, or a 64's, which starts C64
  mode, with `cartridgeUltimax` as on the 64;
- `functionRom`: a 32K ROM for the function ROM socket inside the 128;
- `userPort`: an RS-232 interface, as on the 64;
- `sound`: `speaker` (the default; the SID) or `off`;
- `diskUnits`, `disks` and `diskModel`: drives on the serial bus as devices 8 to 11, 1571s
  (the default), 1541s or 1581s, and `.d64`, `.g64`, or on a 1571 `.d71` or `.g71`, images, running MAME's
  `c1571` or `c1541` set from `driveRomDirectory`, else beside the 128's dumps, else the SDK's
  build of their DOS; a `.d81` puts a 1581 at its device whatever `diskModel` says, and a 1581 takes `.imd`, `.dmk` and `.hfe` too, as a 1571 takes [other machines' MFM disks](C128.md#debugging), and runs MAME's `c1581` set or the SDK's build likewise;
- `printer`: one of Commodore's printers, as on the VIC-20;
- `cassette`: a `.tap`, `.wav`, `.prg` or `.t64` tape in the Datasette, with PLAY down;
- `screen`: `color` (the default), `tv` (a color television, the 40 columns), `white`, `green` or `amber`.

Each address reads what the MMU maps there now for the 8502. Memory references and
breakpoints can name a bank: `ram0:`, `ram1:`, `basic:`, `kernal:`, `char:`, `function:`,
`expansion:`, `basic64:`, `kernal64:`, `io:`, `vdc:` (the VDC's 16K) and `reu0:` and up (a RAM
expansion unit's 64 KB banks) for the 8502, and `z80:` for the Z80's own map. The Variables view's **Chips** scope adds the MMU's and the VDC's
registers to the 64's chips.

A `program` that is a `.prg` loads as BASIC's LOAD does: one saved from `$1C01`, or `$4001`
with a graphics screen, is a BASIC program, which goes where BASIC's program starts, its lines linked and `TEXT_TOP` set,
and `RUN` typed (`"run": false` leaves it at the prompt). Any other starts at its load address,
or `entryAddress`. A plain binary, or a `source`, loads at `$1300` by default. A `basic`
launch runs a BASIC 7.0 file, `.basic7.bas` or a `.bas` whose first line is
`REM retrocore basic7`, on the BASIC thread: breakpoints on its lines, steps, GOSUBs and FOR
loops from BASIC's own stack, and its variables, which BASIC 7.0 keeps in RAM bank 1. C64 mode
has no BASIC thread yet.

The panel shows one of the 128's two screens, as a 1902 monitor's switch does: the VIC-IIe's 40
columns, or the VDC's 80 (640 dots by 200 lines in RGBI colour), which comes up first when the
launch's `display` is `80`. The **Display** button switches between them, and the Screen menu's
monitor applies to both. Text reads and screen snapshots look at the screen the launch starts on.
The keys are the 64's, with **Tab** the 128's TAB. The key bar has **Run/Stop**, **Restore**,
**Stop+Restore**, the 128's **ESC**, **ALT**, **HELP**, **Line Feed** and **No Scroll**, **Caps
Lock** and **40/80** (which lock down until pressed again), **Clr**, **Home**, **C= Shift**,
**f1** to **f8**, **Freeze** (a 64 freezer cartridge's button) and **Reset**.

The Machine view lists the Datasette, the cartridge, the function ROM and the drives; its **Add Card** puts a 1571, a 1541 or a 1581 on
a free device, 8 to 11. **Start Machine** takes a tape, a cartridge or a disk for the 128 too.

## Debugging on the Atari 400, 800, XL and XE

`"machine": "atari800"` debugs an Atari 800, 400, 1200XL, 600XL, 800XL, 65XE or 130XE,
chosen by `model` (`atari800`, the default, `atari400`, `atari1200xl`, `atari600xl`,
`atari800xl`, `atari65xe` or `atari130xe`), with the same source debugging, call stack, cycle counts and `Keeps:`
checks. The machine is configured by:

- `video` (`ntsc` or `pal`, on which the 400 and 800 run the PAL OS), `os` (`b` or `a` on the 400 and
  800, `11` or `10` on the 1200XL, `2` or `3` on the 65XE and 130XE) and
  `chip` (`gtia` or `ctia`, the 400's and 800's only);
- `ramKilobytes`: 8 to 48 in steps of 8, 48 on the 800 and 16 on the 400 by default; on
  the 600XL 16 (the default) or 64;
- `basicCartridge`: Atari BASIC's revision in the left slot, `c`, `b`, `a` or `none`; on an
  XL or XE but the 1200XL, the built-in BASIC's revision, or `none` to start with it off;
- `cartridge`, a left cartridge (`.rom` or `.car`), which then holds no BASIC, and
  `rightCartridge`, the 800's right slot (an 8 KB `.rom` or a right-slot `.car`);
- `pluggedCartridge`, a cartridge in the slot on top of a SpartaDOS X `cartridge`, where the
  400, 800 and 1200XL put Atari BASIC with `basicCartridge`; SpartaDOS X's `CAR` starts it.
  A machine saved from the launch keeps neither;
- `diskDrives` (0 to 4), `diskDrive` (`atari810` or `atari1050`, the drives at the
  hardware level, or `sio`, at the command level) and `disks` (ATR, XFD or ATX images for D1:-D4:);
- `executable`, an `.xex` that boots from drive 1 on a disk built for it;
- `cassette`, a `.cas` tape, a `.wav` recording of one or an `.xex` on a boot tape; `fastCassette` (on by
  default) and `sound` (`speaker` or `off`);
- `serialPorts`, for the 850 Interface Module's serial ports, `R1:` to `R4:`, off by default;
- `selfTestJumper`, on the 1200XL, for its option jumper J1;
- `controllerType`: `joystick`, `paddles`, `lightPen` or `koalaPad`. Game controllers drive the
  ports, the first port 1 (port 2 with a light pen or a KoalaPad), unless `controllers` is false: each
  is a joystick, or a pair of paddles, one on each stick. With `lightPen`, the pointer
  over the picture is the pen, in port 1; with `koalaPad`, it is the stylus on a
  KoalaPad in port 1, and the left and right mouse buttons are the pad's.

The OS, the floating point package, Atari BASIC and the drives' firmware are built from the
SDK's sources, so every model needs nothing else, and debugging steps into the sources.
The OS, the floating point package and each cartridge slot are memory areas of their own,
so a breakpoint in BASIC stops only while its cartridge is in. MAME's dumps (such as
`co12399b.rom`), from `romDirectory`, `RETROCORE_ATARI_ROMS` or the cache's
`atari8-roms/extract`, replace the sources' ROMs when the debug host finds them, and
`roms` chooses, as on the PET; BASIC's dump, `basic-revc.rom` (or `-revb` or `-reva`),
goes with them, and the drive's firmware is found in an `atari810` or `atari1050` folder
beside them whatever `roms` says. A program (`source` or `program`) runs
after the OS and BASIC have started for `bootSeconds` (2 by default);
[the sample](../sample/atari/hello.asm) prints through CIO.

The panel shows the screen and takes ATASCII: **Backspace** for BACK S, **Home** for
CLEAR, **Tab** for TAB, arrows for the cursor keys and **Pause** for BREAK. VS Code keeps
the function keys, so START, SELECT, OPTION, BREAK and SYSTEM RESET are on the key bar;
each is held for a tenth of a second. The XL and XE have HELP there too, and the
1200XL F1 to F4. **Joystick** makes the numeric keypad a joystick, in
port 1 and then port 2. **Ctrl+F12** or **Ctrl+Break** turns the machine
off and on. See the [Atari guide](Atari800.md) for what is emulated.

## Debugging on the TRS-80 Model III, 4 and II

`"machine": "trs80-model3"` debugs a Model III, 4 or 4P (`model` `3`, `4` or `4p`;
`"trs80-model4"` is the Model 4), and `"machine": "trs80-model2"` a Model II, 12 or the
Z80 side of a Model 16 (`model` `2`, `12` or `16`). Without dumps they run the SDK's
builds of their ROMs (`Model3.asm`, `Model4PBoot.asm`, `Model2Boot.asm` and the character
generators), which are byte-identical to MAME's dumps of the ROMs they cover; `roms`,
`romDirectory`, `RETROCORE_TRS80_ROMS` and the cache's `trs80-roms/extract` choose MAME's
dumps instead, as on the Model I. When the running
ROM is one the sources build, its source debugs as a ROM module, and Model III and Model
4 BASIC has the BASIC thread, as Level II does. A Model III with `rom` `level1` runs
Level I BASIC from `Level1.asm`'s Model III build, with the BASIC thread too. The options
are `rom`, `ramKilobytes`, `disks` (JV1, JV3, DMK, IMD, Teledisk or A2R), `diskController`, `cassette`
and `fastCassette` (Model III and 4), `fastDisk` and `bootRom` (Model II), `bootSeconds`,
`screen` and `speed`. On the Model III family the panel takes the Model I's keys. On the
Model II the panel holds its keys down on the keyboard's matrix while yours are, by their
place on the keyboard, so the keyboard's own ROM finds them: **Escape** is BREAK, **Caps
Lock** CAPS, and **Alt** or the **Repeat** button REPEAT, which sends a held key's code
again about every 64 ms; other keys type their character, and buttons send HOLD, F1 and
F2. Pasted text is typed. See the [Model III, 4 and II guide](Trs80Model3And2.md)
for what is emulated.

## Debugging on the Kaypro II and 4

`"machine": "kaypro2"` debugs a Kaypro II, or with `"model": "4"` a Kaypro 4, a 2.5 MHz Z80 with 64 KB running CP/M 2.2,
with the same source debugging, cycle counts, `Keeps:` checks and I/O port watchpoints as
the other Z80 machines. Without dumps it runs the SDK's builds of its monitor ROM and
character generator (`Kaypro2.asm` and `Kaypro2CharacterGenerator.asm`; `sdkRoms` names
another copy's directory); `roms` chooses between that build and MAME's dumps,
`81-149c.u47` (or `81-149c.rom`; `81-232.u47` or `81-232.rom` for the Kaypro 4) and
`81-146.u43` (or `81-146a.bin`), from `romDirectory`, `RETROCORE_KAYPRO_ROMS` or the
cache's `kaypro` folder, in the folder or its `kayproii` or `kayproiv` folder; by default the dumps when they are there. `rom` names another monitor dump there. The options are:

- `model`: `2` (the default) or `4`;
- `disks`: images for drive A, then drive B: raw `.img` (or `.dsk`), IMD or DMK images of
  double-density 5.25-inch disks, single-sided, or on the Kaypro 4 double-sided too; changes save as `.img`, IMD or DMK;
- `fastDisk`: run as fast as possible while a drive is busy (on by default);
- `bootSeconds`: emulated seconds the ROM runs before a program loads (0 by default);
- `sound`: `speaker` (the default; the keyboard's bell and key clicks) or `off`;
- `screen` (green by default, or white or amber) and `speed`.

The monitor boots CP/M from the disk in drive A as the machine powers on. A program
(`source` or `program`, loaded at `$0100` by default, where CP/M runs its `.COM`
files) starts as soon as it loads, unless `bootSeconds` lets the ROM run first. The
panel shows the 80x24 screen and types ASCII: **Ctrl** with a letter types its control
character (**Ctrl+C** is `^C`), the arrow keys send `$F1`-`$F4` as the Kaypro's own do,
and **Ctrl+F12** or **Ctrl+Break** is the reset button. The Kaypro has no BREAK key;
the key bar has **Esc** and **Reset**. The drives are **Drive A** and **Drive B** in
the [Drives view](#machine-and-drives), where disks go in and out and are saved.

`basic` names an MBASIC program (`.mbasic.bas`): CP/M boots, `command` (`MBASIC` by
default; `B:MBASIC` when it is on drive B) starts MBASIC, the program goes into memory
and RUN starts it. While MBASIC runs, a BASIC thread steps by statement with the GOSUB
call stack, variables, arrays and FOR loops, as on the TRS-80, and the CPU thread steps
through MBASIC's source (`Mbasic/`). It steps through CP/M's too (`Cpm/`), and the call
stack names the BDOS function a program called, such as `(BDOS 15, OPEN_FILE)`.

## Breakpoints

Breakpoints work in `retrocore-asm` and `asm` files, and every kind in VS Code's
Breakpoints view is supported:

- **source** breakpoints in the gutter, in your program and the SDK's ROM sources;
- **function** breakpoints on a label or address expression, such as `DISPLAY_CHAR`
  or `$C600`, a scanline such as `scanline 192:0`, an Apple III SOS call such
  as `sos OPEN`, or a Pascal procedure, on the Apples and TI's p-System, such as
  `pascal HELLO.2`;
- **instruction** breakpoints in the Disassembly view, which shows each
  instruction's bytes, label and source line;
- **data** breakpoints that watch memory, or a Z80 I/O port, for reads, writes or
  both, from the Variables view, a watch expression such as `[$0400]`, or **Add
  Data Breakpoint at Address**;
- **exception** filters: **Machine reset** (on by default) stops as the machine
  powers on and at each reset after; others stop at a 6502 `BRK` (on the Apple III,
  one that is not an SOS call), the video beam reaching a scanline, broken
  `;; Keeps:` contracts, and BASIC's program start, errors and program end.

Each can have a condition (`A == $0D`), a hit count (`5`, `>=5` or `%5`) and, apart
from data breakpoints, a log message (`char {A,c} at {HL}`), which writes to the
Debug Console instead of stopping. On the Apple III, `{sos}` describes the SOS call,
so `sos` with the message `{sos}` traces every call. A breakpoint's hover shows how often it has been
hit. **Retrocore: Show Breakpoint Hit Counts** and **Reset Breakpoint Hit Counts**
are in the Breakpoints view's title bar. Stepping over a call stops at a breakpoint
inside it, and the Disassembly view steps by instruction.

A launch configuration's `breakpoints` can carry `condition`, `hitCondition` and
`logMessage`, and `{ "function": "DISPLAY_CHAR" }` adds a function breakpoint. Logpoints write at most
`logpointLimit` lines a second (100 unless the launch configuration says otherwise, 0 for no limit) and report
how many they dropped.
[Breakpoints.md](Breakpoints.md) describes the expression syntax, what each
kind watches and the protocol.

## Memory

Memory opens in **Retrocore Memory** from **Open in Retrocore Memory** on the context
menu or binary-data icon of any variable that holds an address, from **Memory** in the
Machine view, from an assembly editor's context menu on a label or address, or from **Retrocore: Open Memory...**
on the debug toolbar. It shows the whole 64K in hex and as
text, with go to, find, an inspector of the byte at the cursor, and editing with
undo, and refreshes at each stop and while the machine runs
([Memory.md](Memory.md#retrocore-memory)).

The IIe's soft switches map one address to several stores, so a memory reference
can name a bank: `main`, `aux`, `bank1`, `auxbank1` (the language cards' bank 1),
`rom`, and `slot1` to `slot7` while those slots' cards have ROMs. `aux:$0400` is auxiliary
RAM's text page whatever the switches map, and `[aux:$0400]` reads it in
expressions, conditions and data breakpoints. A function breakpoint such as
`bank1:$D000` stops only while the CPU runs that bank's code. With a SoftCard in, `z80:` names memory as the Z80 sees it, so
`z80:$0100` is where CP/M runs programs. The
Machine view's **Memory** section lists each bank with where the switches map it
now. [Memory.md](Memory.md) describes memory references, banks and the
protocol.

## BASIC programs

**Retrocore: Open BASIC Program** opens the BASIC program in the running machine as
text: Applesoft on the Apple II Plus, IIe, IIc, IIc Plus and IIgs, Integer BASIC on the II, Level II on the
Model I, Level I on the Model I and the Model III with `rom` `level1`, Color BASIC on the Color Computer 1, 2 and 3, with
Extended and Disk Extended Color BASIC's words when their ROMs are fitted and Super Extended Color BASIC's on the CoCo 3,
the Dragon's BASIC on the Dragons, with DragonDOS's words when a disk controller is fitted,
BBC BASIC II on the BBC Micro, Atari BASIC on the Atari, SmartBASIC on the Adam and Altair 4K, 8K, Extended or Disk BASIC on the Altair once it is loaded, and TI BASIC or,
with its cartridge, TI Extended BASIC on the TI-99/4A once it is chosen from the menu, MSX BASIC on the MSX, Spectrum BASIC on the ZX Spectrum 48K and 16K, ZX81 BASIC on the ZX81 and the Timex Sinclairs, and Locomotive BASIC on the Amstrad CPC. It is in three places besides the
Command Palette:

- the **BASIC program** button on the machine panel's key bar;
- the **BASIC program** row under the machine in the Machine view, which shows the
  dialect and how many lines the program has; click it, or its Open button;
- a `basic` launch, which opens the editor by itself once the program is in memory.

- **Saving** tokenizes the text exactly as the machine's ROM would if you typed it,
  writes it into memory, and clears the variables, as typing a line does. Lines
  that don't tokenize are listed in the Problems view, and nothing is written. If a
  program is running, BASIC goes back to its prompt with the new program, as it does
  when you edit a line; RUN it again.
- **The editor follows the machine.** A line typed on the emulated screen, a LOAD
  or CLOAD, or a program that changes itself shows up in the editor. If the editor
  has unsaved edits, you choose **Keep Mine**, **Take the Machine's** or
  **Compare**.
- **Import** and **Export** are in the editor's title bar. They cover text listings
  (`.bas`), tokenized programs as BASIC stores them, and CSAVE tapes (`.cas`) for Level
  II and Level I. A Level I tape that loads memory other than a program from `$4200`, as
  a machine-code program that starts itself does, is refused. An exported Applesoft program is named in CiderPress2's form, such as
  `PROGRAM#fc0801`. Both also take a file on a disk image: **Import** lists the
  programs in the machine's BASIC on any disk image that `retrocore media view` can
  list them from, and **Export** writes Applesoft and Integer BASIC programs to DOS
  3.3, DOS 3.2 and ProDOS images, and Business BASIC's to SOS and ProDOS images. The
  image file changes at once, and the one it replaces is kept as its backup; a disk
  that is in a drive keeps what the machine has until you load it again.

When the session ends, an editor with no unsaved edits closes. One with edits
becomes an unsaved copy, and a message offers **Save As…**, so nothing typed is lost.

Characters a text file can't show are written as escapes: `{CTRL-D}` for a control
character, `{$84}` for any byte, and `{{` for a brace.

### The BASIC thread

A session running Applesoft, Integer BASIC, Level II, Level I, Color BASIC, the Dragon's BASIC, BBC BASIC,
Atari BASIC, SmartBASIC, Altair 4K, 8K, Extended or Disk BASIC, TI BASIC, TI Extended BASIC, MSX BASIC, Spectrum BASIC, ZX81 BASIC or Locomotive BASIC has a **BASIC** thread beside the CPU's.
Its call stack is the statement running, then each GOSUB in progress, and each CALL of an Extended BASIC subprogram, at
the statement that called it; it shows **BASIC: ready** at the prompt.

- **Breakpoints** in the machine's program stop at a line's first statement; an
  inline breakpoint (Shift+F9) stops at a later one. Conditions are BASIC
  expressions, such as `I>10 AND A$="Y"`, and log messages interpolate
  `{BASIC expression}`. They stay on their BASIC lines as the program changes: a
  line typed above moves them down, and a deleted line takes its breakpoint with
  it. When the program goes (NEW, a restart, another program loaded, or the end of
  the session), so do its breakpoints.
- **Step Over**, **Step Into** and **Step Out** go by statement: Over runs a GOSUB
  without stopping in it, Out runs to the statement after its RETURN, and Into on a
  CALL, USR or `&` stops at the machine code's first instruction. In Integer BASIC
  an IF's THEN statement is one statement; the statements after the next colon run
  either way, so a step goes to them.
- **Pause** stops at the next statement. **Jump to Cursor** (Set Next Statement)
  moves the program to another statement, as GOTO would.
- **Exception filters** in the Breakpoints view: **BASIC program start** (on by
  default) stops at the first statement RUN runs and where CONT resumes; **BASIC
  errors** (on by default) at errors no ONERR GOTO, ON ERROR GOTO or ON ERR GOTO will take;
  **Handled BASIC errors** at those they will; and **BASIC program end** at STOP,
  END, the end of the program and Ctrl-C or BREAK. Integer BASIC and the CoCo 1 and 2's
  Color BASIC have no error handler, so their errors, such as `*** BAD BRANCH ERR` or
  `?UL ERROR`, always stop; the CoCo 3's ON ERR GOTO takes errors in a running program,
  which then count as handled, and so does DragonDOS's ERROR GOTO on the Dragons. Level I has no error handler either: its HOW?, WHAT? and
  SORRY stop as BASIC errors, except a mistyped answer to INPUT, which INPUT asks for
  again, so it counts as handled. An
  error in a DATA item READ takes stops in the READ's line, though Level I reports it with no line.
- **Variables:** a BASIC frame has **Variables**, **Arrays** (each expanding to its
  elements), **Functions** (DEF FN, in Applesoft
  and Business BASIC, and the TI BASICs' DEF), **Loops** (the FOR loops in
  progress) and **Program** (where the program, variables, arrays and strings are).
  Set Value takes a BASIC expression and writes it as BASIC stores it; a string goes
  into string space. Watches, hovers and the Debug Console evaluate BASIC
  expressions without running BASIC, and **Break When Value Changes** on a variable
  stops after the statement that changes it.
- **Integer BASIC's variables** are 16-bit integers, -32767 to 32767, with names of any
  length; an array runs from element 0 to its DIM, and a string holds what its DIM
  gave room for. Expressions follow Integer BASIC: `/` drops the remainder, `MOD`
  and `#` (not equal) work, a comparison is 1 or 0, and `A$(2,4)` is characters 2 to
  4. Its Program scope shows its variables from LOMEM, and its program up to HIMEM.
- **Color BASIC** finds reserved words only in capitals, and never inside a name: a
  name runs from a capital through the letters and digits after it, so `IFA=BTHEN10`
  compares A with the variable BTHEN10. GOTO and GOSUB are stored as GO and then TO or
  SUB, and its numbers and pointers are high byte first, as the 6809 keeps them. The CoCo 3's
  Super Extended BASIC runs from the copy of its ROM in RAM, and its words (WIDTH, HSCREEN, LOCATE,
  ON ERR, ERNO and the rest) take the same tokens with or without Disk BASIC; a program's
  output shows on the 32, 40 or 80-column screen WIDTH chose.
- **The Dragon's BASIC** is Color and Extended Color BASIC with other tokens, and works as they do. On a Dragon 64 it is
  followed into the 64K mode, which runs it from RAM.
- **BBC BASIC** also finds reserved words only in capitals, and keeps names whole, with
  small letters and `_`. A line keeps the spaces typed after its number, so it lists as
  typed. Its call stack shows each PROC and FN beside the GOSUBs, and Step Over and Step
  Out step over them; its Variables are the resident integers A%-Z% that are not zero,
  then the variables in the order BASIC made them, and its Program scope is PAGE to TOP,
  the heap and BASIC's stack. STOP is an error, and there is no CONT. Watches read memory
  with `?`, `!` and `$` as BASIC does. Between `[` and `]`, the assembler's mnemonics,
  registers, comments and the text it skips are highlighted and are not variables, while its
  labels are, and an unknown mnemonic is warned of; another BASIC's word, such as `HOME`, is
  warned of only as a statement of its own.
- **Atari BASIC** tokenizes a line as its syntax tables steer it: a statement's name
  is found only where a statement starts, so `PRINTER=1` is PRINT ER=1, and a name may
  hold other words, as `TOTAL` and `NOTE1` do. A name cut short by a dot is the first it
  starts (`PR.` is PRINT). Its variables are numbered in the order the program names
  them, and its errors stop unless TRAP takes them, which counts as handled.
- **Altair 4K and 8K BASIC** find a reserved word anywhere, as Level II does, 3.2 and 4K BASIC with spaces inside it too,
  so `T O` is TO. Numbers have six digits and names two characters; 4K BASIC has no strings, functions of its own or
  logical operators. Neither has an error handler. [The Altair guide](Altair8800.md#debugging-basic-programs) has
  the launch and the versions.
- **Altair Extended and Disk BASIC** also find a reserved word anywhere, and have MBASIC's types of numbers, but round
  one down where an integer is needed. An error `ON ERROR` takes counts as handled.
- **Spectrum BASIC**, on the 48K and 16K, takes a word where it stands alone, in either case, with or without the space
  inside it, so `goto` is GO TO and `total` a name. A name can be any length, but an array's, a string's and a FOR loop's
  are one letter. Its numbers are the ROM's, five bytes long, and an error stops with the ROM's report, as there is no
  handler. [The Spectrum guide](Spectrum.md#spectrum-basic) has the rest.
- **ZX81 BASIC**, on the ZX81 and the Timex Sinclairs, takes words as Spectrum BASIC does. A line has one statement, and the
  one after a THEN runs as a part of it. Lower case is taken for capitals, what the machine doesn't have, such as `%`, isn't
  taken, and its graphics are escapes with its own codes. [The ZX81 guide](Zx81.md#zx81-basic) has the rest.
- **Locomotive BASIC** takes a word where it stands alone, in either case. A name can be up to 40 characters long, with
  full stops in it, and ends in `%`, `!` or `$` for its type. What `AFTER`, `EVERY`, `ON SQ` and `ON BREAK` call has a frame
  of its own on the call stack. A statement after THEN or ELSE runs as a part of its IF, so a step goes past both. An error
  `ON ERROR` takes counts as handled. [The CPC guide](AmstradCpc.md#locomotive-basic) has the rest.
- **TI BASIC** also takes only whole words, and a name may have `@`, `[`, `]`, `\` and `_`. A line has one statement,
  1 to 32767 are its numbers, and commands such as RUN and LIST are refused in a program. RUN makes its variables,
  arrays and DEF functions from the program's text, so the Debug Console can set a variable but not make one. Its errors
  have no codes, but for I/O ERROR's two digits, and a program can't take one. A watch's results are kept to the numbers
  TI BASIC has, one too big being the biggest, as after its NUMBER TOO BIG; RND and EOF are refused in one, and a
  condition is a number, as IF's is.
- **TI Extended BASIC** (version 110) runs from its cartridge. A launch whose `basic` names it, or with
  `tiExtendedBasic`, has the SDK's build of the cartridge, unless its `cartridge` or `cartridgeGroms` names a dump, which
  `roms` as `dumps` needs; `basic` then runs a program in it, unless the file is TI BASIC's. A line has any number of statements between `::`, and the one right
  after THEN or ELSE is part of the IF. In a subprogram the BASIC frame has the subprogram's variables, functions and
  loops, and its caller's frame has the caller's; setting a parameter that shares the caller's variable changes that.
  **Step Over** runs a CALL without stopping in its subprogram, and **Step Out** runs to the statement after the CALL.
  An error has the code CALL ERR gives, and one that ON ERROR takes counts as handled. A main program that runs into a SUB ends there.

### BASIC files

`.applesoft.bas`, `.integer.bas`, `.apple1.bas`, `.business.bas`, `.level2.bas`, `.level1.bas`, `.colorbasic.bas`,
`.dragonbasic.bas`, `.mbasic.bas`, `.model100.bas`, `.cbmbasic.bas`, `.bbcbasic.bas`, `.atari.bas`, `.smartbasic.bas`,
`.altair4k.bas`, `.altair8k.bas`, `.altairextended.bas`, `.altairdisk.bas`, `.msx.bas`, `.spectrum.bas`, `.zx81.bas`, `.locomotive.bas`, `.tibasic.bas` and `.tiextendedbasic.bas` (or `.tixb.bas`) files are Applesoft, Integer BASIC, Apple-1 BASIC, Business BASIC, Level II BASIC, Level I BASIC, Color BASIC, the Dragon's BASIC, MBASIC (BASIC-80 5.21, the
Kaypros' CP/M BASIC), Model 100 BASIC, Commodore BASIC, BBC BASIC, Atari BASIC, SmartBASIC (the Coleco Adam's,
which a launch loads from the Data Pack in `dataPack1`), Altair 4K, 8K and Extended BASIC (from the image in `program`), Altair Disk Extended BASIC (from the first of `disks`), MSX BASIC, Spectrum BASIC, ZX81 BASIC, Locomotive BASIC, TI BASIC and TI Extended BASIC, whose
files bring the cartridge with them. Business BASIC, MBASIC, SmartBASIC and the TI BASICs take a reserved word only
between separators, so their highlighting leaves `PRINTER` a name, and Business BASIC's and MBASIC's names count in
full, dots included (MBASIC's to 40 characters). A Color BASIC file may use every word of Disk Extended Color BASIC and the CoCo 3's Super Extended
Color BASIC; a machine without those ROMs stores the words they add as letters, as a Dragon does DragonDOS's without a disk controller. A plain `.bas` file takes its dialect from a first line such as
`REM retrocore applesoft` or `' retrocore level2`, else the `retrocore.basic.dialect` setting, else the BASIC of the
machine being debugged.

A file may leave out line numbers and use labels: a line of its own, `name:` or
`@name`, names the line after it, and `GOTO name`, `GOSUB @name`, `THEN name` and
the like use it. Lines without numbers are numbered after the line before them, in
steps of 10 or of the pragma's step (`REM retrocore applesoft step 5`); a numbered
line keeps its number, and indentation is only in the file. Integer BASIC's GOTO and
GOSUB take expressions, so there a name is a label only when one of that name is
defined; `GOSUB T` with no label T goes to the line in the variable T.

```basic
' retrocore level2
    CLS
loop:
    A = A + 1
    IF A < 3 THEN loop
    GOSUB @show
    END
@show
    PRINT "DONE"; A
    RETURN
```

A launch configuration's `basic` names a file to debug: the machine boots to BASIC's
prompt, the file is compiled into memory and RUN (`"run": false` leaves it at the
prompt), and `stopOnEntry` stops on its first statement. While the program in memory
is what the file compiles to, its frames, breakpoints, inline breakpoints and Jump to
Cursor are in the file itself, labels and all. On the Apple III, a `.business.bas` file
(or one with `REM retrocore business`) needs the Business BASIC disk in `disks`, which
**Retrocore: Start Machine** asks for: SOS boots it, BASIC runs the disk's HELLO, and the
program goes in once BASIC is at its prompt. BASIC files, the machine's program and opened listings
get:

- highlighting that finds reserved words where the ROM does, inside names too;
- problems: jumps to lines that don't exist, names BASIC splits around a reserved
  word (`SCORE` is `SC OR E`), another dialect's words, and lines too long to type;
  for Integer BASIC, also each line its grammar refuses, as `*** SYNTAX ERR` at the
  place its tokenizer stopped;
- hover help for every reserved word, and for variables, which names BASIC treats
  as the same variable (it keeps only two letters);
- go to definition and find all references for line numbers, variables and `FN`;
- completion of keywords, variables, and line numbers after `GOTO` and the like;
- an outline of REM-headed sections and the subroutines GOSUB calls.

**Retrocore: Renumber BASIC Program...** renumbers the lines and every reference to
them. **Retrocore: Open as BASIC Listing** (also on the Explorer's context menu for
`.cas` and CiderPress2 `#fc` and `#fa` files) opens a tokenized program or a Model I
tape as text, a Level I tape as Level I BASIC; saving writes it back in the same form.

Integer BASIC checks a line's grammar as it is typed and gives one word a different token
for each place in its grammar, so Retrocore tokenizes Integer BASIC by running the
ROM's own matcher over the ROM's syntax tables, in C#: the bytes are the ones typing
the line would store, with no machine running. A test holds it to the ROM's own
tokenizing and to every program on the 1980 DOS 3.3 System Master. A listing types
back the same program, but for what typing cannot make: a constant RENUMBER changed
keeps the first digit it was typed with, which nothing reads, and a quote inside a
string shows as `{$A2}`.
[BasicDebugging.md](backlog/BasicDebugging.md) has what is left: exporting to more kinds of
disk, and Color BASIC's tapes.

## Machine and Drives

Retrocore has its own icon in the activity bar, a small computer, with five views:
**Machine**, **Drives**, **Machines**, [**Libraries**](#libraries) and [**Disk Images**](#disk-images).

With no session running, the first two show a machine that is off: the last one started, or the
one **Switch Machine** (the ⇄ button) or the Machines view picks from your machines, your launch configurations and
the machines Retrocore knows. Its row says `off`, and you can set it up before it starts:
add and remove cards, insert and eject disks and tapes, and write-protect them. Its
**Settings** are the choices **Start Machine → Options…** offers, such as memory, slot
0, the II's Monitor or the Model I's Expansion Interface: click one to change it. The
cards and disks you added stay, where they still fit. A machine file keeps the setting,
as does the file a launch runs, unless the launch gives that setting itself or is a
project target's; another machine from launch.json gets it written into its
configuration. A TRS-80 Model I's or Model III's **ROM**
keeps the tape; Level I, which has no disks, takes out the disks and disk controller,
and the memory becomes the new ROM's own unless you chose a size. The Model I's
**Memory** offers 4, 16, 32 or 48 KB: 32 and 48 KB bring the Expansion Interface, and
taking the interface out brings memory down to 16 KB. While it runs, the settings show
what it was built with, except the ROM: its setting, and the **Change ROM** button on
the ROM row, start the machine again with the other ROM, after asking, since whatever
is only in its memory is lost; its tape stays in. Its ▶
starts it with those changes, and when the session ends the views show it off again,
with what changed while it ran. The **...** menu has **Start Machine**
([Starting a machine](#starting-a-machine)), **Start Last Machine** and **Save as Machine...**. When no
machine is selected, the view offers **Start Machine** and **Select Machine**.

While a Retrocore session runs, the Machine view is headed by the machine, such as
**Apple IIe** `Enhanced, 65C02 · running`, its screen lit while it runs and dark while
it is stopped in the debugger. Under it is the machine's installed hardware. On the
IIe that's memory, the extended 80-column card every launch has, and slots 1 to 7,
empty ones included (and dimmed): the Mockingboard in slot 4, the Z80 SoftCard, the
Disk II in slot 6, and the Retrocore Block Controller in slot 7 when the launch installs them. On the Model I it's the
ROM, memory, cassette, Expansion Interface, disk controller, and the lowercase
modification. A part with drives says how many, and hovering a row says which launch
option installs or changes it. Its title bar opens memory and refreshes the views.
VS Code opens Run and Debug as a session starts and when it breaks; if the Retrocore
views were showing, they come straight back, leaving the keyboard where it was. Run
and Debug's icon still has the call stack and variables.

The Drives view lists each part that has drives, with its drives under it: slot 6's
two Disk II drives, the Model I's cassette and its disk drives. Its badge counts the
disks changed in the machine and not yet saved to their images. A TRS-80 cassette's row
says what its tape holds, a Level I tape, a Level II BASIC program or a Level II SYSTEM
tape, and a tape the machine's ROM cannot read, such as a Level I tape in Level II, is
marked ⚠ with the reason in its tooltip, and in the debug console as it goes in.

A printer or serial port is listed with the drives. **Record to...** names a file
for what it gets: what it held goes in first, then each byte as the machine sends it, and other programs can read
the file meanwhile. With the launch's `printer`, the file has the pages of an Epson MX-80 (`mx80`), FX-80 (`fx80`), JX-80 (`jx80`) or FX-850 (`fx850`), a Star Gemini-10X (`gemini10x`), an Okidata Microline 80 (`ml80`), 82A (`ml82a`) or 83A (`ml83a`), a Centronics 779 (`centronics779`) or a Radio Shack DMP-100 (`dmp100`), on a Macintosh or an Apple IIgs an ImageWriter (`imagewriter`) or ImageWriter II (`imagewriter2`), or on a VIC-20, 64 or 128 a Commodore MPS-801, 802 or 803 (`mps801`, `mps802`, `mps803`), instead, as a PDF, a Word document
or text by its extension, or on a ZX81 or an earlier ZX Spectrum a Sinclair ZX Printer (`zxprinter`), as a PDF ([Printers](https://github.com/JeremyKuhne/Retrocore/blob/main/docs/Printers.md)). Its row says the file, the bytes written and any held; with no file the bytes are held, none
dropped, until one is named (an Amstrad CPC without a `printer` waits for it, and sends none).
A file that cannot be written is marked ⚠ and keeps the bytes for another, and
**Eject** closes the file. When the session ends, the debug console says a file that could not be written and bytes
held for no file.

ROM cartridge slots are listed too. **Insert Cartridge...** and **Eject** appear only where the slot allows them;
**reset to start** says when a change still needs the machine's reset. A launch-only slot says so instead of offering
hot-swap. Cartridge images are not saved back, journalled or offered Undo.

A serial port has **Open Serial Terminal** while the machine runs, on its row or as **Retrocore: Open Serial Terminal**
in the Command Palette: a VS Code terminal for the other end of its line, which shows what the port sends (bit 7
ignored, CR or LF a new line) and, on a port the machine receives on, sends what you type or paste into it, Enter as
CR and Backspace as BS, at the port's line rate. The Command Palette opens the one port that takes typing, or asks,
a card's or pak's port before the machine's own. When the debug session ends, the terminal says so and keeps what
it showed; opening the port's terminal again, as after a restart, opens a new one.

A serial port the machine receives on (such as the Kaypros', and the Color Computer's serial I/O port on a line's
cable and its RS-232 Pak) also
has **Send File...** while the machine runs: the file goes into the port at its line's rate, as the far end of the line
would send it, as text with its line endings as CR or as its bytes, as you pick (a text file's extension offers text
first). The row says how many characters wait, and **Stop Sending** forgets them. A port that cannot take anything as
the launch set it up, such as the serial I/O port on a printer's cable, says why in its tooltip.

The machine's row has a star, running or off: filled when the machine is starred, empty when not. Clicking it
stars the machine, which lists it first in Start Machine and Switch Machine, or unstars it. A machine that is not a
machine file yet, such as a launch configuration's, is saved as one first. Stars are kept in Retrocore's own
settings, in your profile, so starring changes nothing in the machine's folder or a repository.

The **Machines** view lists your machines, each a file of its own (`.machine.retrocore`) with its settings, what it
runs, and its cards and disks: the starred ones; those in your data folder, `Documents\Retrocore`, each in a folder
of its own under `Machines`; the machine files in the workspace, shared with its project; and under **Recent** the
machines opened last, those and the quick starts Start Machine made. Clicking a machine sets it up off in the Machine and Drives views, and its ▶
starts it. **New Machine...** (the + button) makes one in your data folder, from a list grouped by maker or family, as Start Machine's and
Switch Machine's are. **Save as Machine...** keeps a quick
start there, under a name you give, or saves the machine shown as one; a launch configuration's machine can then be
launched from the file, if you say so, unless its entry runs what only a launch resolves, such as `${file}`. A
machine's menu edits its description, renames it (its folder too), opens or reveals its file, and removes it, to the
trash. The ten newest quick starts are kept, with any whose changed disks are still waiting to be saved.

On the IIe, a free slot's **Add Card** button puts a Disk II controller there
(16-sector, or 13-sector for DOS 3.2), even while the machine runs: `PR#5` boots it,
and a reset's startup scan finds it. Its two drives take disks like any other, and
**Remove Card** takes it out again, asking first if it has disks in. Slot 4 also
takes the Mockingboard; slot 3 belongs to the 80-column firmware. Any free slot
takes the mouse card (one per machine), as the `mouse` launch option does: click the
display to move it with your mouse, and press Escape to let go. Any free slot also takes
a ProFile card, as the `proFiles` launch option does, with Apple's ProFile hard disk:
insert a `.po` or `.hdv` image in its drive, and ProDOS boots it and lists it. On the
Apple III, slots 1 to 4 take ProFile cards, which SOS reaches through `.PROFILE`, and the
SoftCard ///, one at a time, as the `softCard3` launch option does.
Any free Apple II slot also takes the 3.5 disk controller (one per machine), as the
`disk35` launch option does: a SmartPort with two SuperDrives that answers as Apple's
Apple II 3.5 Disk Controller Card, for 400K and 800K Apple disks and 720K and 1.44 MB
MFM disks (`.po`, `.2mg`, `.hdv`, `.img` or `.dsk`). `disk35Images` names the disks
in its drives; drive 1 boots, so `"disk35": 5` with an 800K ProDOS disk starts ProDOS
from it. `"disk35Mode": "hardware"`, or Add Card's **3.5 disk controller, Apple's
firmware**, puts in Apple's card in full instead: its own 65C02 runs Apple's firmware and
drives two emulated SuperDrives, Apple's diagnostics run (`C50DG` in the Monitor for
slot 5), and the card's processor is a thread of its own to stop and step in the
firmware's source.
Any free Apple II or Apple IIgs slot also takes Apple's Super Serial Card, as the
`superSerialCards` launch option does, for a printer in slot 1 and a modem or terminal in
the others: **Record** names the file for what it sends, and **Send** types into it.
**Super Serial Card and ImageWriter** has Apple's dot matrix printer on it: `PR#1` prints,
and Record names a `.pdf`, `.docx` or `.txt` file for the pages. Its row opens to its mode, line feeds and
interrupts, as checkboxes.
A **Grappler+**, Orange Micro's parallel printer card, goes in any of them too, as the
`grapplerCards` launch option does: `PR#1` prints, its commands print the text and hi-res
screens, and Record names the file for everything a printer would get. With an **Epson MX-80**,
**FX-80**, **JX-80** or **FX-850**, a **Star Gemini-10X**, an **Okidata Microline 80**, **82A** or **83A**, a **Centronics 779** or a **Radio Shack DMP-100** on it, the file has the pages. Its row opens to its four switches, 2 to 4
for the kind of printer and 1 to send seven bits, and to its printer's speed, layout and
where its pages start.
Apple's **Apple II SCSI Card** goes in any of them too, through **Add Card** or the `scsiCards` launch option, with
up to seven hard disks as `disks`, raw images of 512-byte blocks: the machine starts from the first there is at the startup scan on an enhanced
IIe or a IIgs, and by `PR#7` on the others.
Slot 3 of a II or II Plus also takes Videx's **Videoterm**, an 80-column card with lowercase, through **Add Card** or
the `videoterm` launch option: `PR#3` turns it on, and the display shows it while the Apple is in text mode.
Any free Apple II slot also takes the Z80 SoftCard, one at a time, as the `softCard`
launch option does. Its row opens to its switches, as checkboxes: **Address
translation** and **6502 refresh read**, both on as the card ships; ticking one
changes the card at once, and the machine remembers it.

Each launch configuration remembers its machine. The cards you add or remove and
the disks and tapes you insert, eject or write-protect come back the next time you
launch the same configuration, by its `name`. launch.json stays as written: it sets
up the first launch, and changing one of its hardware or media options (such as
`diskImage`, `dos`, `model`, `mockingboard`, `softCard` or `softCard3`) starts that configuration afresh.
**Retrocore: Reset Saved Machine** (also on the Machine view's **...** menu) does the same by
hand. A disk a `dos` launch builds is not in the saved machine state; the next launch builds it fresh, and a changed
previous build can be kept in History as `rebuilt` and announced as `retro/rebuilt`. A tape recorded to a file is
remembered as that path (written blank at the start), goes back in to play, and its unsaved changes can be journalled;
a Datasette's source-less blank recording cannot. Each drive shows its media, its
track, side and sector or its tape position, whether it is write-protected or
changed, and whether it is seeking, reading or writing. Expanding a device lists
its state and what it is (its controller, formats and geometry). Its inline
buttons offer **Insert Media...** for an empty drive, **Replace Media...** for a
loaded one, and record, eject and write-protect as the device allows. Guest write
protection is separate from a host image that is read-only; both can be shown at
once. A BBC UEF cassette reports its protection even when it cannot be toggled
here. A disk the machine ejected is named separately from the disk now in its
drive when it is saved, discarded or put back. The PET's
Datasettes also have Play, Stop and Rewind, and record onto the tape in them. What the
machine writes to an Apple disk stays in memory until you save it: **Save to Its
Image** (the disk icon on a changed drive) replaces the image it came from, after
asking, and **Save As...** in its menu writes a `.woz`, `.dsk`, `.do`, `.po`
or, from a Disk II card's drive, `.d13` (a PET tape, a `.tap` or `.wav`).

[Devices.md](Devices.md) describes the device model and the
`retro/devices` and `retro/device` requests behind the views.

## Libraries

The **Libraries** view lists the [libraries](Libraries.md) of disks and tapes on this PC, the same ones Retrocore
Desktop has, with their titles. **Add Library...** (the + button) lists a folder of images as one, or a pack, a library in a
.zip file. **Search Titles...** (the magnifier, or the Command Palette) finds a title in any library by its name, publisher,
year, platform, kind, tags or images, and shows it in the view. A folder that is no library yet becomes an archive, whose
images machines never change, or a shared one, whose images they save to, as you choose.

Under a title are:

- its releases, each with the machine it starts on, or with why it can't start in its tooltip;
- the [cheat sheets, manuals and pictures](Libraries.md#cheat-sheets-manuals-and-pictures) that go with it. A cheat
  sheet opens beside the machine's screen, a picture in an editor, and a PDF in your PDF viewer;
- the machines started from it before. Clicking **Continue** goes back to one, with its own disks and saves.

**Start** (the play button) on a title or a release makes a new machine with its disks in, starts it, and types what loads
the software. The machine is then among the recent ones in the Machines view. A title with several releases asks which, and
**Start With...** is there for a release with several ways to start.

Under a release are its images. **Insert in Drive** puts one in a drive of the machine shown, which is asked for when several
take it, and **Open in Disk Images** shows the files on it. Images in no title are at the end of each library. To add titles
and say what they are, use Retrocore Desktop, or [`retrocore library`](Libraries.md), which an agent can use too.

## Disk Images

The **Disk Images** view, under the Libraries view, shows what is on disk and tape images, whatever computer they are of,
with no machine running. **Open Disk Images...** (the folder button, or the Command Palette) opens some; so does the menu of an
image in the Explorer. An image's row says its file system and the room left, and one with several volumes, such as a
hard disk's partitions, has a row for each. The images stay in the view, for the workspace, until you close them, and
one that something else writes, such as a machine as it saves its disk, is read again.

Clicking a file opens it: a BASIC program as a listing in its dialect's colors, text as text, and anything else as its
bytes. Its menu's **Open Bytes** and **Open as Instructions** show it those ways instead, only to read. **Edit Bytes**
opens the file's own bytes in the [memory editor](Memory.md#a-files-bytes), with its instructions beside them.

Images can be changed, unless Retrocore only reads their format or file system:

- **Text and BASIC programs** are edited as documents. Saving the document (Ctrl+S) stores the text as the file's system
  has it; a program is made from its lines, and one with a mistake is not stored, with the line it is on. A locked file
  opens only to read.
- **A file's bytes**, with **Edit Bytes**, are typed over in hex or as text, added after the last one, inserted (Insert)
  and removed (Delete), with VS Code's own undo, and saved as a document's.
- **Files** are added with **Add Files...**, or by dragging them onto an image, volume or directory from the Explorer.
  Between images, drag them to copy them, or use Cut, Copy and Paste (Ctrl+X, Ctrl+C and Ctrl+V), where cut files are
  moved. It asks once when names are taken, and when text or programs would have to be converted for the other system.
- **Rename...** (F2), **Delete** (Del), **Lock** and **Unlock**, and **New Directory...** where the system has them, are in
  the files' menus.
- **Move Earlier on the Tape** and **Move Later on the Tape** put a tape's files in another order.
- **New Disk Image...**, in the view's `...` menu, makes an empty disk or tape, formatted or not, of the size you say
  where the system has several, with the partitions you say on a hard disk, and with the system of another disk to start
  from where that can be copied.

On macOS these keys are Command's, with Return to rename, Command+Backspace to delete and Shift+Command+Z to redo.

An image's menu works on all of it, with its unsaved changes, and has these. Of an image with several volumes, the first
four are in each volume's menu:

- **Show Map** shows every sector or block, with a letter for each that says what has it, and a tape's parts. On a
  disk's file it marks the file's own. The map follows the image as it changes.
- **Check and Repair...** lists what is wrong with a disk, and makes the repair of the one you choose.
- **Recover Deleted Files...** lists those that nothing was written over since, with what is in doubt, and brings back the
  ones you tick. On a Macintosh's disk recovering one can leave no trace of the others, and it says so: undo it to choose
  another.
- **Compare with...** lists the files that differ from those of another volume or image. With two rows selected it
  compares those.
- **Open Sector...** opens one by its address, such as `17/0`, in the memory editor, whatever file it is of, or on a disk
  with no file system that Retrocore reads. **List Sectors** says which there are.
- **Convert to Another Format...** saves the disk as a new image, and says of each format what it would lose.
- **Format...** empties the disk for the system you choose. Undo Last Change brings the files back.
- **Partitions...**, of a hard disk, lists its [partitions](DiskImages.md#a-hard-disks-partitions) and free space.
  Choose free space to add a partition, or a partition to resize, move, format, delete or rename it, change its type,
  start the machine from it, or copy its volume out to an image or in from one. The list also changes the disk's size,
  puts the Macintosh's driver on it and repairs its table. Of a blank disk it asks what machine the table is for.

No change reaches the image's file until you **Save Image**, the button on its row, which says *not saved* until then.
**Undo Last Change** (Ctrl+Z in the view) takes changes back one at a time, also after a save, and **Redo Change** (Ctrl+Y)
makes them again; a move between two images is undone, saved and discarded on both. When something else wrote the file meanwhile, Save asks
before it replaces it. **Close Image** asks about changes that are not saved, and **Discard Changes...** goes back to the
file. Changes that are not saved when VS Code closes are there again when the image is next listed.

**Copy to Folder...**, on files, directories and whole volumes, several at once if you select them, makes exact copies,
whose names keep each file's type and address. **Copy as Text to Folder...** makes text and BASIC programs readable here.
When files of those names are there already, it asks once whether to replace them, keep both or skip them. [Disk
images](DiskImages.md) says what reads and what can be changed, and how the copies are named. Retrocore Desktop's
image explorer does the same with two images side by side, and also has the disks of running machines.

## Themes and optional colors

The grammar supplies scopes; your current theme selects their colors. Standard
`keyword`, `entity.name`, `variable`, `constant`, `string` and `comment` scope
families make the grammar work with existing themes. No theme or fixed colors
are installed or forced.

Use **Developer: Inspect Editor Tokens and Scopes** to inspect a token and the
theme rule that colors it. For additional contrast, the following is an
**optional** dark-background palette. Copy only the rules you want into your
settings and adjust the colors for your theme:

```json
{
  "editor.tokenColorCustomizations": {
    "textMateRules": [
      {
        "scope": "keyword.other.opcode.retrocore",
        "settings": { "foreground": "#569CD6" }
      },
      {
        "scope": "keyword.control.flow.retrocore",
        "settings": { "foreground": "#C586C0" }
      },
      {
        "scope": "keyword.control.directive.retrocore",
        "settings": { "foreground": "#C586C0" }
      },
      {
        "scope": "entity.name.label.retrocore",
        "settings": { "foreground": "#DCDCAA", "fontStyle": "bold" }
      },
      {
        "scope": "variable.other.constant.definition.retrocore",
        "settings": { "foreground": "#4FC1FF" }
      },
      {
        "scope": "variable.other.symbol.retrocore",
        "settings": { "foreground": "#9CDCFE" }
      },
      {
        "scope": "variable.language.register.retrocore",
        "settings": { "foreground": "#D7BA7D" }
      }
    ]
  }
}
```

Other useful scopes are `constant.language.processor.retrocore`,
`entity.name.type.retrocore`, `constant.numeric.hex.retrocore`,
`constant.numeric.binary.retrocore`, `constant.numeric.decimal.retrocore`,
`string.quoted.single.retrocore`, `string.quoted.double.retrocore` and
`comment.line.semicolon.retrocore`.

## Building and tests

```powershell
npm ci
npm run compile
npm run test:grammar
npm run test:language
npm run test:memory-integration
```

`compile` regenerates [the TextMate grammar](../extension/syntaxes/retrocore.tmLanguage.json)
using [the generator](../extension/scripts/generate-grammar.mjs) and the canonical
[CPU definitions](../src/Retrocore.Cpu.M6502/OpcodeTables.txt), then compiles TypeScript.
Do not hand-edit the generated grammar. The generator expands inherited CPU
maps and numbered bit operations and rejects incomplete or duplicate definitions.
`test:grammar` rejects stale output and uses VS Code's TextMate/Oniguruma engines
to test scopes, not a JavaScript approximation of the patterns.

`test:language` launches an isolated VS Code extension-development host and checks
language registration/detection without a debug session, word selection,
comment toggling and bracket navigation, and the assembly and BASIC language
servers. It needs VS Code and the Release build of the debug host, which runs the
language servers, but no ROMs.

The editor tests (`test:language`, `test:memory-integration` and `test:editor`)
download a pinned VS Code into `.vscode-test` the first time they run; set
`RETROCORE_VSCODE` to run an installed VS Code instead. On Linux without a
display, run them under `xvfb-run -a`, as CI does.

`test:memory-integration` uses the isolated VS Code host and a Release debug host to check cycle subscriptions and
multiple memory-editor subscriptions; it needs the SDK ROM sources but no external ROMs.

`npm test` builds and runs both tokenization and the full debugger integration
tests, which include booting the Model I to Level II's READY. The full integration suite also needs
a built Release debug host and the existing sample binary/debug metadata; it runs the IIe
on the ROMs of your [ROM library](Roms.md), which the SDK builds unless you chose others. It checks source breakpoints with a `retrocore-asm` document alongside the
existing call-stack, video, cycle and beam behavior, and a function breakpoint's hit
count on the Model I, and reads and writes memory through VS Code's debug memory file
system. `node tools/Test-Breakpoints.mjs` checks every breakpoint kind through the
debug host directly, and `node tools/Test-Memory.mjs` its memory views and banks.

## External assembler reference tests

The .NET `Ca65DifferentialTests` run the cached `ca65` and `ld65` executables from
`%USERPROFILE%\Retrocore\m1-dependencies\cc65-source\src`. Set `RETROCORE_CC65` to use
another directory containing both tools. Tests are inconclusive when either tool
is absent; they never download tools or source corpora. An installed toolchain's
assembly or link failure is a test failure, not a skip.
The cached checkout's sibling `cfg` directory is passed to ld65 explicitly, so
`-t none` also works with the locally compiled executables.

```powershell
dotnet test tests\Retrocore.Tests -c Release --filter FullyQualifiedName~Ca65DifferentialTests
```

The harness compares file bytes and linked symbols, using the debugger's `.dbg`
parser. It builds the actual [IIe sample](../sample/iie/main.s) with its
[linker config](../sample/iie/link.cfg), matching
[Build-IIeSample.ps1](../tools/Build-IIeSample.ps1), and also exercises the built-in
`none` target. Each reference build uses an isolated temporary output directory,
which is removed after reading the results.

`Ca65FrontendTests` also compiles the unchanged IIe sample through the ca65 front
end and linker. Its optional corpus test expects all 37 `.s` files from the
rom4x/rom5x checkout at `N:\repos\rom4x`, or `RETROCORE_CA65_CORPUS`. It compares every
file byte, masking only source-mapped four-byte `.time` payloads. The included
XMODEM fragment uses its STANDALONE mode and the checkout's platform definitions;
the external sources are not modified or vendored.

Scope tests assemble the same source with ca65 and with the native assembler and
compare the bytes, covering qualified-namespace binding, cheap-local contexts and
the separate symbol and scope namespaces. A reference-only test also pins ca65
byte-extraction precedence for the ca65 front end.
