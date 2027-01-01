# SDK 1 change log

What changes in the SDK's major version 1: its `RC_` defines, its headers, the names they bring in from the ROM sources
they include, and its memory maps. Within a major version the SDK only adds ([Versions of the
SDK](../../docs/Sdk.md#versions-of-the-sdk)): a name keeps its value, a macro its parameters, and a map keeps
its load and high addresses and its segment and frees at least the memory and zero page it did. `SdkCompatibilityTests.SdkOneOnlyAdds`
checks that against [`Baselines/Sdk1.txt`](../../tests/Retrocore.Tests/Baselines/Sdk1.txt): each value name a target's
build defines but the linker's `__BSS_` names, with its historical names, each macro a target's `.inc` headers define,
with its parameters, and each map's addresses, free memory and zero page. A change that adds updates the baseline; a fix
that changes a value or a macro's parameters, or takes memory back, is listed here, under the version of the tool that
carries it, with the reason.

## Unreleased (previews from the local feed)

SDK 1 is not yet published, so nothing here is a promise kept to a released project yet. The baseline was first
recorded on 2026-12-18 with:

- **CPUs:** `cpu.inc` for the 6502 family, the 6809 and the Z80.
- **Machines:** `machine.inc` for the Apple-1, the Apple II family, the Apple III, the PET, the BBC Micro, the TRS-80
  Models I, III and 4, and the Color Computer.
- **Environments:** `bare`, `wozmon`, `dos33`, `prodos`, `sos`, `basic`, `dfs`, `level2`, `trsdos`, `cpm`,
  `colorbasic` and `diskbasic`, each with its `environment.inc` and memory maps.

### Added

- **DOS 3.3 and SOS from your own disk:** a `dos33` or `sos` target may name a `bootImage`, the folder of a DOS 3.3 System
  Master or a SOS 1.3 disk, to have the system of that disk in place of the SDK's build.
- **A disk in `bootImage` comes first:** an `msdos` or `trsdos` target that takes one of several DOS disks uses the one its
  `bootImage` has, before one of the others in another folder.
- **The Apple IIc and IIc Plus:** `apple2-iic` and `apple2-iic-plus` targets for `bare`, `dos33` and `prodos`, with the
  Apple II's headers and the IIe's memory maps. They define `RC_MODEL_APPLE2_IIC` or `RC_MODEL_APPLE2_IIC_PLUS`.
- **The 6309:** a Color Computer target may give `"cpu": "6309"`. It defines `RC_CPU_6309` as well as `RC_CPU_6809`, and
  the 6809's `cpu.inc` gives it `TrapVector` too.
- **The R800:** an MSX turbo R target may give `"cpu": "r800"`. It defines `RC_CPU_R800` as well as `RC_CPU_Z80`, and has
  the Z80's `cpu.inc`.
- **Portable macros:** `<rc.inc>`, at the SDK's root, with `rc_putchar`, `rc_getkey`, `rc_getline`, `rc_cls` and
  `rc_exit`, on the 6502 machines: the Apple-1, the Apple II family, the Apple III under SOS, the PET, the 64, the
  VIC-20 and the BBC Micro; on the Z80's: the TRS-80 under Level II, LDOS and TRSDOS 6, and CP/M on the Z80
  machines; on the 6809's: the Color Computer under Color BASIC and Disk BASIC; and on the TI-99/4A with the 32K
  memory expansion. Their routines are in the scope `Rc`, assembled once a build. Elsewhere it stops the build with an
  error.
- **Even addresses on the TMS 9900:** each section a build places starts at one, so `.align 2` in a section keeps the
  words after it at one.
- **The Commodore 64:** its `machine.inc`, for `bare` and `basic` targets, and the `basic` environment on it, with
  the `c64` map: a PRG at `$0801` whose BASIC line SYSes the program's entry, the program loaded at `$0810`, on a tape
  and a 1541 disk. `BASIC_START` is `$0801` there; it stays `$0401` on every PET.
- **The VIC-20:** its `machine.inc`, for `bare` and `basic` targets, whose screen and colour RAM follow `RC_RAM_KB`,
  and the `basic` environment on it, with a map for each `ramExpansion`, `vic20-5k` to `vic20-32k`: a PRG at BASIC's
  start, `$1001` with no expansion, `$0401` with the 3K alone and `$1201` with RAM in block 1, the program 15 bytes
  after it, on a tape and a 1541 disk. The 64's and the VIC-20's TAP tapes now name the target's `video`, NTSC unless
  it is `pal`.
- **`writable` on the maps' reserved areas:** the areas a program may write, its stack, the screen, colour RAM and the
  I/O, say `"writable": true` where the map gives them an area of their own (SOS's low pages, which mix them with its
  workspace, do not), for the debugger's memory guard, which reports the program's writes into the others. A
  target's `memoryMap` may give it on a `reserved` area it adds. The build keeps sections out of them as before.

- **The TI-99/4A:** the `tms9900` CPU (`RC_CPU_TMS9900`) and `bare` targets for `ti99-4a` and the 1983 `ti99-4qi`, with
  a map for the console alone, `ti99`, whose programs load in the scratchpad at `$8300`, and one with the target's
  `memoryExpansion` option, `ti99-32k`, whose programs load at `$A000`. `RC_RAM_KB` is 1 for the 256-byte scratchpad
  and 32 with the expansion. Its `cpu.inc` names the TMS 9900's vectors, and its `machine.inc` the scratchpad, the
  chips' ports and the console's keyboard scan. The maps were first named `ti99-4a` and `ti99-4a-32k`, and have the
  family's name since the 99/4QI shares them.
- **The Ad Lib card:** `<machines/ibmpc/adlib.inc>`, its ports, registers and bits, for the IBM PC, the Tandy 1000 and the
  1000 SX. `sample/adlib` plays a tune with it.
- **The VGA:** `<machines/ibmpc/vga.inc>`, its video modes, its BIOS's services and data, its ports and its registers,
  for the IBM PC, the PC AT and the Tandy 1000 SX. `rc_cls` clears all of the rows that an EGA or a VGA shows.
  `sample/vga` uses both.
- **The PC AT:** `bare` and `msdos` targets for `ibmpcat`, with the IBM PC's headers and maps and PC DOS 3.30, for
  programs whose CPU is the 8088, which its 80286 runs. `<rc.inc>` and the `8088` template serve it.
- **The IBM PC XT:** `bare` and `msdos` targets for `ibmpcxt`, with all that the IBM PC's have, and hard disks. The
  option `biosYear` with 1986 makes it the XT of that year, with 101 keys and 720K diskettes.
- **The 286 clone:** `bare` and `msdos` targets for `clone286`, a PC AT at 12 to 25 MHz, with all that the PC AT's have.
- **The IBM PCjr:** `bare` and `msdos` targets for `pcjr`, on PC DOS 2.10, with a map of its 128K, `pcjr`, whose segment
  is `$0800`. Its `machine.inc` has the IBM PC's names but `CGA_MODE` and `CGA_COLOR`, ports that it hasn't got, a
  `SCREEN_COLUMNS` of 40, and its own video modes, BIOS functions and chips. `<rc.inc>` and the `8088` template serve it.
- **Portable macros on the 8088:** `<rc.inc>` on the IBM PC, the PCjr, the Tandy 1000 and the 1000 SX, through the BIOS in
  `bare` and through DOS in `msdos`.
- **The `8088` template** of `retrocore new`, for the same machines and environments.
- **MS-DOS:** the `msdos` environment (`RC_ENV_MSDOS`) on `ibmpc`, `tandy1000` and `tandy1000sx`: a `.COM` program on a
  disk that starts PC DOS 2.10 or 3.30, or Tandy's MS-DOS 3.20, and runs it. The `ibmpc` and `tandy1000` maps are of the
  program's segment, and `environment.inc` names DOS's functions, its interrupts and the program segment prefix.
- **The IBM PC and the Tandy 1000:** the `8088` CPU (`RC_CPU_8088`) and `bare` targets for `ibmpc`, `tandy1000` and
  `tandy1000sx`. Their maps, `ibmpc`, `tandy1000` and `tandy1000-128k`, give a `segment`, a new field: the program is
  assembled at offsets in it, from `$0100`, and has its 64K. A target's `memoryMap` may give another. `cpu.inc` names the
  8088's vectors, and both `machine.inc` headers the BIOS's services and data and the graphics adapter, the Tandy's with
  its own video modes and sound chip.
- **The Apple IIgs:** the `w65c816` CPU (`RC_CPU_W65C816`), whose code can be 6502 or 65C02 code too, and `bare` targets
  for `apple2gs` (ROM 01) and `apple2gs-rom03`, with a map of bank `$00`, `apple2gs`, whose programs load at `$2000`.
  `cpu.inc` names the 65C816's own vectors for it, and its `machine.inc` the locations it shares with the IIe, its
  registers, Super Hi-Res's memory, the Toolbox's dispatcher and the Monitor's routines a program most often
  calls.

- **The IMSAI 8080 under CP/M:** the `cpm` environment on `imsai`, with the `imsai-64k` map, whose programs go on z80pack's
  54K CP/M 2.2 disk for it.
- **The Processor Technology Sol-20 and Sol-10:** `sol20` and `sol10` targets for `bare` and `solos`, with
  `machines/sol/machine.inc` (ports `$F8`-`$FF`, memory map, and SOLOS 1.3 entry points),
  `environments/solos/environment.inc`, the `sol20` and `sol10` memory maps in `bare` and `solos`, and dump-free
  SDK launches using `Solos.asm`. The `solos` environment builds a 1200-baud CUTS `.wav` tape that SOLOS's `XEQ`
  command loads and runs.

### Changed

- **The folders of the ROM sources:** `Sdk/Roms` now has one folder for each family of machines. A program that includes
  a ROM source by its path has to change it, and a copy of all
  of `Sdk/Roms` given as a launch's `sdkRoms` needs the same folders. The SDK's headers give the same names as before.
  - The Apple II's are in `Roms/Apple2`: `<Roms/System/MonitorEntries.asm>` is now
    `<Roms/Apple2/System/MonitorEntries.asm>`, and so for `AppleSoft`, `Disk35`, `DiskII`, `Dos`, `Grappler`,
    `IntegerBasic`, `ProgrammersAid`, `Scsi`, `SoftCard`, `SuperSerial` and the cards' files that were in `Roms`.
  - The PET's folder also had the VIC-20's, the 64's, the 128's and their disk drives', so `Roms/Pet` is now
    `Roms/Commodore`.
  - `NorthStarBoot.asm` is in `Roms/S100` rather than `Roms/Altair`.
  - Added: `Roms/Apple2/Mouse/MouseInterface.asm`, Apple's mouse firmware, and the Macintosh's linker configurations.

### Fixes

- **Headers included more than once:** each `machine.inc` and `environment.inc` is now assembled once a build, however
  many sources include it, under `RC_MACHINE_INC` and `RC_ENVIRONMENT_INC`, as `<rc.inc>` may include them too. A
  second include failed on duplicate symbols before.

- **TRS-80 `machine.inc` in `cpm`:** it now stops the build with an error that says it is not for `cpm`. On the
  Model 4, `cpm` pages the ROM out and uses page zero, so the header's ROM calls are not there; it and the environment's
  header both defined `RETURN`, so the build failed on that duplicate instead. A build that included the machine's
  header alone in `cpm`, which assembled but called a ROM that is not there, now fails too.
