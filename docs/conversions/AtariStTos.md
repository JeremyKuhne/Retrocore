# TOS 1.04, 1.06 and 1.62: conversion log

`src/Retrocore.Machines.AtariST/Roms/Tos.asm` and the `Tos.*.asm` it includes: the operating system of the ST family,
the BIOS with the XBIOS, GEMDOS, the VDI, the AES, and the Desktop. The constant `TOS_VERSION` chooses the version. Each
assembles byte for byte to its ROM, and a launch uses it when there is no dump.

| `TOS_VERSION` | Version | Machines | MAME's dump |
| --- | --- | --- | --- |
| `$104`, the usual one | TOS 1.04, April 1989 | ST, Mega ST, STacy | `st/tos104.bin`, 192 KB at `$FC0000` |
| `$106` | TOS 1.06, July 1989 | STE | `ste/tos106.bin`, 256 KB at `$E00000` |
| `$162` | TOS 1.62, January 1990, the British edition | STE | `ste/tos162.bin`, 256 KB at `$E00000` |

The addresses are TOS 1.04's.

| Module | What it has | Addresses |
| --- | --- | --- |
| `Tos.Start.asm` | The start: the hardware, the memory's size, the system's variables, starting from a disk | `$FC0000` to `$FC0689` |
| `Tos.Calls.asm` | The two traps, the interrupts of the picture, the simple calls, what a crash does, and the AUTO folder | `$FC068A` to `$FC0EEF` |
| `Tos.Floppies.asm` | The floppy driver | `$FC0EF0` to `$FC16B9` |
| `Tos.Disks.asm` | The BIOS's disk calls | `$FC16BA` to `$FC1F4B` |
| `Tos.Clock.asm` | The clock chip | `$FC1F4C` to `$FC215B` |
| `Tos.Printing.asm` | `Prtblk`, which prints the screen | `$FC215C` to `$FC315D` |
| `Tos.Ports.asm` | The printer, the serial port, the MIDI port, the MFP, and the keyboard's line with its reports and its clock | `$FC315E` to `$FC3C6F` |
| `Tos.Keys.asm` | The keys, the mouse's settings, the sound and the system timer | `$FC3C70` to `$FC432D` |
| `Tos.Console.asm` | GEMDOS's character devices | `$FC432E` to `$FC4BBD` |
| `Tos.Clusters.asm` | Disks, sector buffers, the file allocation table and transfers | `$FC4BBE` to `$FC5C7D` |
| `Tos.Directories.asm` | Directories and paths | `$FC5C7E` to `$FC6A49` |
| `Tos.Files.asm` | Files and handles | `$FC6A4A` to `$FC7CA7` |
| `Tos.Names.asm` | Names of files | `$FC7CA8` to `$FC809D` |
| `Tos.Programs.asm` | Starting and ending programs | `$FC809E` to `$FC8917` |
| `Tos.Blocks.asm` | The memory for programs, and GEMDOS's own | `$FC8918` to `$FC91AF` |
| `Tos.Gemdos.asm` | GEMDOS's trap, start and time | `$FC91B0` to `$FCA291` |
| `Tos.Screen.asm` | The text screen, with the VT52's sequences | `$FCA292` to `$FCAAC5` |
| `Tos.Lines.asm` | The way into the VDI and the line-A routines, and lines | `$FCAAC6` to `$FCB215` |
| `Tos.Input.asm` | The screen, the timer and the mouse for a workstation, and the choice of the blitter | `$FCB216` to `$FCB629` |
| `Tos.Settings.asm` | The VDI's functions by number, and its settings | `$FCB62A` to `$FCCA69` |
| `Tos.Shapes.asm` | Polygons, rounded rectangles, arcs, wide lines and arrows | `$FCCA6A` to `$FCDFBF` |
| `Tos.Workstations.asm` | Opening and closing workstations | `$FCDFC0` to `$FCE313` |
| `Tos.Text.asm` | The VDI's functions for text and fonts | `$FCE314` to `$FCF9D3` |
| `Tos.BlitText.asm` | Characters with their effects, with the blitter | `$FCF9D4` to `$FD04E1` |
| `Tos.Pixels.asm` | Fast text, single pixels and rectangles | `$FD04E2` to `$FD099F` |
| `Tos.Pointer.asm` | The mouse pointer | `$FD09A0` to `$FD0F55` |
| `Tos.Copy.asm` | Copying rectangles, with the blitter | `$FD0F56` to `$FD14E3` |
| `Tos.Contour.asm` | The contour fill | `$FD14E4` to `$FD1BD9` |
| `Tos.Colors.asm` | The palette, and forms for the screen | `$FD1BDA` to `$FD1E33` |
| `Tos.PlainCopy.asm` | Copying rectangles without the blitter | `$FD1E34` to `$FD2561` |
| `Tos.PlainShapes.asm` | The screen's text, rectangles and lines without the blitter | `$FD2562` to `$FD2BF1` |
| `Tos.PlainText.asm` | Characters with their effects without the blitter | `$FD2BF2` to `$FD3B33` |
| `Tos.AesStart.asm` | The start of the AES, its first processes, and its settings from DESKTOP.INF | `$FD3B34` to `$FD42B1` |
| `Tos.Graphics.asm` | What the AES draws with: text, icons, frames and patterns, by way of the VDI | `$FD42B2` to `$FD4C55` |
| `Tos.DesktopSettings.asm` | The Desktop's records of icons and programs, and DESKTOP.INF | `$FD4C56` to `$FD5BA3` |
| `Tos.DesktopIcons.asm` | Selecting and dragging icons | `$FD5BA4` to `$FD689F` |
| `Tos.DesktopFiles.asm` | Copying, moving and deleting files and folders | `$FD68A0` to `$FD7985` |
| `Tos.DesktopCalls.asm` | The Desktop's calls of the AES | `$FD7986` to `$FD7D13` |
| `Tos.DesktopDialogs.asm` | The dialogs: files, disks, drives, programs and the preferences | `$FD7D14` to `$FD8D43` |
| `Tos.DesktopFolders.asm` | Reading and sorting folders | `$FD8D44` to `$FD944B` |
| `Tos.DesktopActions.asm` | Alerts, new folders, dropped icons, and the objects for icons | `$FD944C` to `$FDA0AD` |
| `Tos.DesktopOpen.asm` | Opening files, drives and folders, and closing windows | `$FDA0AE` to `$FDAE23` |
| `Tos.DesktopRainbow.asm` | The rainbow in the dialog about the Desktop | `$FDAE24` to `$FDAFFF` |
| `Tos.Desktop.asm` | The menus, clicks, keys and messages, and the Desktop's start and end | `$FDB000` to `$FDC069` |
| `Tos.DesktopWindows.asm` | The windows' records, their files' places, and scrolling | `$FDC06A` to `$FDCE0F` |
| `Tos.AesSystem.asm` | The change from one of the AES's processes to another, its calls of GEMDOS, and arithmetic with longs | `$FDCE10` to `$FDD4BB` |
| `Tos.AesEvents.asm` | What processes wait for: events | `$FDD4BC` to `$FDD9FD` |
| `Tos.AesScreenManager.asm` | The accessories' start, and the process for the menus and the windows' borders | `$FDD9FE` to `$FDE253` |
| `Tos.AesProcesses.asm` | The processes, and how the keyboard and the mouse get to them | `$FDE254` to `$FDEDEB` |
| `Tos.AesPieces.asm` | Which parts of the windows can be seen | `$FDEDEC` to `$FDF0D9` |
| `Tos.AesCalls.asm` | The AES's calls from programs, and its functions for programs and events | `$FDF0DA` to `$FDFFED` |
| `Tos.AesDialogs.asm` | Dialogs and alerts | `$FDFFEE` to `$FE0A07` |
| `Tos.AesSelector.asm` | The file selector | `$FE0A08` to `$FE160F` |
| `Tos.AesMouse.asm` | Boxes that move, grow or are dragged | `$FE1610` to `$FE1AC9` |
| `Tos.AesVdi.asm` | The AES's calls of the VDI | `$FE1ACA` to `$FE1F0D` |
| `Tos.AesMenus.asm` | Menus | `$FE1F0E` to `$FE2551` |
| `Tos.AesFields.asm` | Text that is typed into dialogs, and where dialogs go | `$FE2552` to `$FE2D51` |
| `Tos.AesObjects.asm` | Trees of objects: drawing, finding and ordering them | `$FE2D52` to `$FE398F` |
| `Tos.AesResources.asm` | Resource files | `$FE3990` to `$FE3F93` |
| `Tos.AesShell.asm` | What runs the Desktop and programs in turn | `$FE3F94` to `$FE44B9` |
| `Tos.AesWindows.asm` | Windows | `$FE44BA` to `$FE5B87` |
| `Tos.AesHelpers.asm` | Small routines for rectangles, texts, memory and objects | `$FE5B88` to `$FE6369` |
| `Tos.AesInterrupts.asm` | What the AES does when the mouse or the timer interrupts | `$FE636A` to `$FE64F7` |
| `Tos.AesCartridge.asm` | The programs in a cartridge | `$FE64F8` to `$FE667F` |
| `Tos.TypeFile.asm` | Showing or printing a file as text | `$FE6680` to `$FE6A27` |
| `Tos.FormatDisk.asm` | Formatting and copying floppy disks | `$FE6A28` to `$FE754F` |
| `Tos.GemSystem.asm` | The BIOS's calls, the pointer's shape, forgetting a disk, the ROM's resources, and the routine for line-F instructions | `$FE7550` to `$FE788D` |
| `Tos.GemCalls.asm` | The numbers of the routines that are called with line-F instructions, and the macros for them | |
| `Tos.GemTable.asm` | The table that the line-F instructions go through, and where the AES is | `$FE788E` to `$FE8209` |
| `Tos.BiosData.asm` | The BIOS's data: disk formats, the printers' codes, the keys' characters and sounds | `$FE820A` to `$FE8453` |
| `Tos.GemdosData.asm` | GEMDOS's tables and texts | `$FE8454` to `$FE87E9` |
| `Tos.Fonts.asm` | The three fonts | `$FE87EA` to `$FEA97B` |
| `Tos.VdiData.asm` | The VDI's patterns, markers, sines and tables | `$FEA97C` to `$FEB02F` |
| `Tos.DesktopTables.asm` | The Desktop's short texts and tables | `$FEB030` to `$FEB2D7` |
| `Tos.AesTables.asm` | The AES's, and those of `Tos.TypeFile.asm`, `Tos.FormatDisk.asm` and `Tos.GemSystem.asm` | `$FEB2D8` to `$FEBA0F` |
| `Tos.AesDialogTrees.asm` | The AES's resource: the file selector, the alerts and their texts | `$FEBA10` to `$FECDC9` |
| `Tos.DesktopDialogTrees.asm` | The Desktop's: its menu, dialogs, icons and texts, then the usual DESKTOP.INF, and the ROM's end | `$FECDCA` to `$FEFFFF` |
| `Tos.ResourceMacros.asm` | The macros for the resources' records | |
| `Tos.Equates.asm`, `Tos.Types.asm`, `Tos.Memory.asm` | The constants, the layouts of the records and the variables | |

`Hardware.asm` has the chips' registers, what the processor needs, and the values that the boot ROM's source and this
one share.

## Sources and citations

- **HITCHHIKER90**: the system's variables, the BIOS's and XBIOS's calls, the serial port's and the keyboard's records,
  the lists of the memory for programs and of the sector buffers, the boot sector and the cartridge's header.
- **GEMDOS90**: GEMDOS's calls, a program's base page and file, the disk's parameter block.
- **IKBD85**: the commands sent to the keyboard, and its reports.
- **SALAD87**: the line-A instructions with their variables, the font's header, and the pointer's form.
- What Atari wrote of the STE's hardware and of TOS 1.06 and 1.62, its addendum for developers and its release notes
  ([AtariST.md](../AtariST.md#the-documents)): the cookies, the clicks' and the bell's hooks, and the new registers.
- **COMPENDIUM92**, a secondary source: the functions of the VDI and the AES, by the names that Digital Research's C
  library has for them, the fields and constants of the AES's objects, messages, events and windows, and two variables
  of the screen's text.
- The chips' registers are those of the machine's documents ([AtariST.md](../AtariST.md#the-documents)), as the
  machine's own classes have them.
- No listing or disassembly of TOS by anyone else was read, and none of the sources that Digital Research's successors
  published, nor EmuTOS's or another emulator's. The names without a document are the SDK's own.

## How it was done

1. **Finding the code.** Its start, vectors and tables gave the disassembler its entry points and data. The C compiler's
   code was read as statements, which a script wrote from the disassembly.
2. **Reading and naming.** Each routine, local variable, record and constant, from the code.
3. **Writing the source.** A script wrote it from the disassembly, the names and the comments, and compared its assembly
   with the ROM. It is maintained by hand from here.
4. **The other versions.** Their instructions and TOS 1.04's were compared without their addresses, which found what
   differs. Those parts were read and written by hand, under `.if TOS_VERSION`, until each version's assembly was its
   ROM's.
5. **Checking.** `StTosSourceTests` pins the digests, compares the builds with the dumps when `RETROCORE_ATARIST_ROMS`
   names a folder that has them, and sees that the debugger shows the source.
   The tests that run these versions use the builds when there is no dump. `AtariStDocumentationIsCleanInTheEditor` runs
   the editor's lint on each version.

## Decisions

- TOS-1. TOS 1.04 and 1.06 are the American editions. The British
  1.04 differs in how the Desktop writes a date (`PutDate`, the day first), in the header's country, in the characters of
  a few keys (`PlainKeys`, `ShiftedKeys` and `CapsLockKeys`), and in two bytes of a text that nothing reads.
- TOS-2. The C's routines have an `.enum Frame` each, with their arguments and local variables as displacements from A6,
  or from A7 in a routine without LINK. `UNUSED` is room that the compiler reserved. The room for the last argument of
  the calls is part of it.
- TOS-3. GEMDOS's own records, for disks, directories, open files and handles, have no names in a document, but the
  layouts (`Tos.Types.asm`) say what their fields hold.
- TOS-4. In TOS 1.04 the AES and the Desktop call their routines, and return from them, with line-F instructions, two
  bytes instead of six for a call and ten for a return. The macros `CallGem` and `ReturnGem` make them. `CallGem` takes a
  member of `GemCall`, whose value is the routine's place in a table at `$FE788E`, `GemCalls`. From TOS 1.06 on, the
  macros make usual calls and returns, and there is no table.
- TOS-5. The Desktop's dialogs are trees of objects in its resource, and the code has their addresses as displacements
  from the tree. They are written as the object's name times the size of a `ScreenObject` and the field.
- TOS-6. Faults are documented where they are, not fixed.
- TOS-7. The code takes the addresses in two of its own `move.l` instructions for variables (`NoAreaAddress` and
  `ScreenAreaAddress`), and TOS 1.04 changes a third instruction while it runs (`GemCallTrap`). These instructions are written as
  data.
- TOS-8. The resources are written as they would be in a resource editor's list, a macro for each record, and all
  distances in them are computed. A few bytes behind them and the text for DESKTOP.INF are what the build left there,
  and are written as they are.
- TOS-9. The fonts are written a character's row at a time, eight characters side by side, though the ROM has a whole
  font's first rows, then its second ones.
- TOS-10. What a version has differently is where it is in the code, under `.if TOS_VERSION`, mostly with the later
  version's first. A routine of which little is left the same is there twice, as `LoadProgram` is. A comment without a version is
  true for all of them. The macros `BranchOver`, `CallNear` and `CallNearest` give the size that a branch or call has in
  each version, as the later ones were assembled with other settings.
- TOS-11. TOS 1.06 has its variables higher up, past the cookies: `LOW_MEMORY` and `HIGH_MEMORY` are the distances from
  TOS 1.04's addresses.
- TOS-12. The dumps called TOS 1.62 are all European: MAME's `ste/tos162.bin` is the British edition, as its header's
  country, its dates and its keys show. `VERSION_COUNTRY` is for the parts that depend on that. MAME's
  `ste_uk/tos162uk.bin` differs from it in two bits, each in an instruction that makes no sense with it, and the German,
  French and Swedish editions have both instructions as `tos162.bin` does, so it is taken for a bad dump.
