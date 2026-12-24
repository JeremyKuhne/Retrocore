# TOS 1.00 to 2.06: conversion log

`src/Retrocore.Machines.AtariST/Roms/Tos.asm` and the `Tos.*.asm` it includes: the operating system of the ST family,
the BIOS with the XBIOS, GEMDOS, the VDI, the AES, and the Desktop. The constant `TOS_VERSION` chooses the version. Each
assembles byte for byte to its ROM, and a launch uses it when there is no dump.

| `TOS_VERSION` | Version | Machines | MAME's dump |
| --- | --- | --- | --- |
| `$100` | TOS 1.00, November 1985 | ST | `st/tos100.bin`, 192 KB at `$FC0000` |
| `$102` | TOS 1.02, April 1987 | ST, Mega ST | `st/tos102.bin`, 192 KB at `$FC0000` |
| `$104`, the usual one | TOS 1.04, April 1989 | ST, Mega ST, STacy | `st/tos104.bin`, 192 KB at `$FC0000` |
| `$106` | TOS 1.06, July 1989 | STE | `ste/tos106.bin`, 256 KB at `$E00000` |
| `$162` | TOS 1.62, January 1990, the British edition | STE | `ste/tos162.bin`, 256 KB at `$E00000` |
| `$205` | TOS 2.05, December 1990 | Mega STE | `megaste/`, two chips, 256 KB at `$E00000` |
| `$206` | TOS 2.06, November 1991 | Mega STE | `megaste/tos206.bin`, 256 KB at `$E00000` |

The addresses are TOS 1.04's.

| Module | What it has | Addresses |
| --- | --- | --- |
| `Tos.Header.asm` | The ROM's header | `$FC0000` to `$FC002F` |
| `Tos.Start.asm` | The start: the hardware, the memory's size, the system's variables, starting from a disk | `$FC0030` to `$FC0689` |
| `Tos.Calls.asm` | The two traps, the interrupts of the picture, the simple calls, what a crash does, and the AUTO folder | `$FC068A` to `$FC0EEF` |
| `Tos.Floppies.asm` | The floppy driver | `$FC0EF0` to `$FC16B9` |
| `Tos.Disks.asm` | The BIOS's disk calls | `$FC16BA` to `$FC1E83` |
| `Tos.OutputPorts.asm` | The BIOS's printer and serial port | `$FC1E84` to `$FC1EDF` |
| `Tos.ClearMemory.asm` | Clearing memory | `$FC1EE0` to `$FC1F4B` |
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
| `Tos.Blocks.asm` | The memory for programs, and GEMDOS's own | `$FC8918` to `$FC8CB7` |
| `Tos.Records.asm` | GEMDOS's own memory for its records | `$FC8CB8` to `$FC91AF` |
| `Tos.GemdosTrap.asm` | GEMDOS's trap | `$FC91B0` to `$FC956D` |
| `Tos.Gemdos.asm` | GEMDOS's start and time | `$FC956E` to `$FCA291` |
| `Tos.Screen.asm` | The text screen, with the VT52's sequences | `$FCA292` to `$FCAAC5` |
| `Tos.VdiTrap.asm` | The VDI's trap | `$FCAAC6` to `$FCAB3B` |
| `Tos.LineATrap.asm` | The start of the line-A routines | `$FCAB3C` to `$FCABCD` |
| `Tos.Lines.asm` | Lines | `$FCABCE` to `$FCB215` |
| `Tos.Input.asm` | The screen, the timer and the mouse for a workstation | `$FCB216` to `$FCB5A9` |
| `Tos.BlitterUse.asm` | The choice of the blitter for the VDI | `$FCB5AA` to `$FCB629` |
| `Tos.Settings.asm` | The VDI's functions by number, and its settings | `$FCB62A` to `$FCCA69` |
| `Tos.Shapes.asm` | Polygons, rounded rectangles, arcs, wide lines and arrows | `$FCCA6A` to `$FCDFBF` |
| `Tos.Workstations.asm` | Opening and closing workstations | `$FCDFC0` to `$FCE313` |
| `Tos.Text.asm` | The VDI's functions for text and fonts | `$FCE314` to `$FCF9D3` |
| `Tos.BlitText.asm` | Characters with their effects, with the blitter | `$FCF9D4` to `$FD04E1` |
| `Tos.Pixels.asm` | Fast text, single pixels and rectangles | `$FD04E2` to `$FD099F` |
| `Tos.Pointer.asm` | The mouse pointer | `$FD09A0` to `$FD0F07` |
| `Tos.StartPointer.asm` | The mouse pointer to start with | `$FD0F08` to `$FD0F55` |
| `Tos.Copy.asm` | Copying rectangles, with the blitter | `$FD0F56` to `$FD14E3` |
| `Tos.Contour.asm` | The contour fill | `$FD14E4` to `$FD1C33` |
| `Tos.Colors.asm` | The palette, and forms for the screen | `$FD1C34` to `$FD1E33` |
| `Tos.PlainCopy.asm` | Copying rectangles without the blitter | `$FD1E34` to `$FD2219` |
| `Tos.PlainCopyPieces.asm` | The parts of a copy without the blitter | `$FD221A` to `$FD2561` |
| `Tos.PlainScreen.asm` | The text screen without the blitter | `$FD2562` to `$FD27D7` |
| `Tos.PlainRows.asm` | Rows and rectangles without the blitter | `$FD27D8` to `$FD29BB` |
| `Tos.PlainLines.asm` | Upright lines without the blitter | `$FD29BC` to `$FD2ABF` |
| `Tos.PlainFastText.asm` | Fast text without the blitter | `$FD2AC0` to `$FD2BF1` |
| `Tos.PlainText.asm` | Characters with their effects without the blitter | `$FD2BF2` to `$FD3B33` |
| `Tos.AesStart.asm` | The start of the AES, its first processes, and its settings from DESKTOP.INF | `$FD3B34` to `$FD3C8B` |
| `Tos.AesYield.asm` | How the AES lets accessories run | `$FD3C8C` to `$FD3CAF` |
| `Tos.AesRun.asm` | GEM from its start to its end | `$FD3CB0` to `$FD42B1` |
| `Tos.GraphicsMenu.asm` | The memory for what a menu or an alert covers | `$FD42B2` to `$FD432D` |
| `Tos.Graphics.asm` | What the AES draws with: text, icons, frames and patterns, by way of the VDI | `$FD432E` to `$FD4C55` |
| `Tos.DesktopSettings.asm` | The Desktop's records of icons and programs, and DESKTOP.INF | `$FD4C56` to `$FD5BA3` |
| `Tos.DesktopIcons.asm` | Selecting and dragging icons | `$FD5BA4` to `$FD689F` |
| `Tos.DesktopFiles.asm` | Copying, moving and deleting files and folders | `$FD68A0` to `$FD792D` |
| `Tos.DesktopCalls.asm` | The Desktop's calls of the AES | `$FD792E` to `$FD7D13` |
| `Tos.DesktopDialogs.asm` | The dialogs: files, disks, drives, programs and the preferences | `$FD7D14` to `$FD8D43` |
| `Tos.DesktopFolders.asm` | Reading and sorting folders | `$FD8D44` to `$FD944B` |
| `Tos.DesktopActions.asm` | Alerts, new folders, dropped icons, and the objects for icons | `$FD944C` to `$FDA0AD` |
| `Tos.DesktopOpen.asm` | Opening files, drives and folders, and closing windows | `$FDA0AE` to `$FDAE23` |
| `Tos.DesktopRainbow.asm` | The rainbow in the dialog about the Desktop | `$FDAE24` to `$FDAFFF` |
| `Tos.Desktop.asm` | The menus, clicks, keys and messages, and the Desktop's start and end | `$FDB000` to `$FDC069` |
| `Tos.DesktopWindows.asm` | The windows' records, their files' places, and scrolling | `$FDC06A` to `$FDCE0F` |
| `Tos.AesSystem.asm` | The change from one of the AES's processes to another, its calls of GEMDOS, and arithmetic with longs | `$FDCE10` to `$FDD1AF` |
| `Tos.AesTraps.asm` | The AES's trap, critical errors, and arithmetic with longs | `$FDD1B0` to `$FDD49B` |
| `Tos.AesListedFile.asm` | The drawing of a line of a Desktop's window | `$FDD49C` to `$FDD4BB` |
| `Tos.AesEventEnds.asm` | The end of a wait | `$FDD4BC` to `$FDD55F` |
| `Tos.AesEvents.asm` | What processes wait for: events | `$FDD560` to `$FDD9FD` |
| `Tos.AesScreenManager.asm` | The accessories' start, and the process for the menus and the windows' borders | `$FDD9FE` to `$FDE253` |
| `Tos.AesDispatcher.asm` | The change from one of the AES's processes to another | `$FDE254` to `$FDE50F` |
| `Tos.AesLocks.asm` | The timer's ticks, and the locks for the screen | `$FDE510` to `$FDE601` |
| `Tos.AesKeys.asm` | The keys on their way to the processes | `$FDE602` to `$FDE6FD` |
| `Tos.AesButtons.asm` | The mouse's buttons, and which process has the mouse | `$FDE6FE` to `$FDE7F3` |
| `Tos.AesPlaces.asm` | The mouse's buttons and place for the processes that wait | `$FDE7F4` to `$FDEA87` |
| `Tos.AesProcesses.asm` | The processes, and how the keyboard and the mouse get to them | `$FDEA88` to `$FDEDEB` |
| `Tos.AesPieces.asm` | Which parts of the windows can be seen | `$FDEDEC` to `$FDF0D9` |
| `Tos.AesCalls.asm` | The AES's calls from programs, and its functions for programs and events | `$FDF0DA` to `$FDF861` |
| `Tos.AesCallArrays.asm` | The arrays of a program's call | `$FDF862` to `$FDF925` |
| `Tos.AesRecorder.asm` | The functions for messages and for recording (`appl_`) | `$FDF926` to `$FDFB6F` |
| `Tos.AesWaits.asm` | The functions that wait (`evnt_`) | `$FDFB70` to `$FDFFED` |
| `Tos.AesDialogs.asm` | Dialogs and alerts | `$FDFFEE` to `$FE0A07` |
| `Tos.AesSelector.asm` | The file selector | `$FE0A08` to `$FE160F` |
| `Tos.AesMouse.asm` | Boxes that move, grow or are dragged | `$FE1610` to `$FE1AC9` |
| `Tos.AesVdi.asm` | The AES's calls of the VDI | `$FE1ACA` to `$FE1F0D` |
| `Tos.AesMenus.asm` | Menus | `$FE1F0E` to `$FE2551` |
| `Tos.AesFields.asm` | Text that is typed into dialogs, and where dialogs go | `$FE2552` to `$FE2CAF` |
| `Tos.AesTemplate.asm` | A text in the template of its field | `$FE2CB0` to `$FE2D51` |
| `Tos.AesObjects.asm` | Trees of objects: drawing, finding and ordering them | `$FE2D52` to `$FE392D` |
| `Tos.AesScale.asm` | Coordinates in characters | `$FE392E` to `$FE398F` |
| `Tos.AesResources.asm` | Resource files | `$FE3990` to `$FE3F93` |
| `Tos.AesShell.asm` | What runs the Desktop and programs in turn | `$FE3F94` to `$FE44B9` |
| `Tos.AesWindows.asm` | Windows | `$FE44BA` to `$FE5B87` |
| `Tos.AesVdiArrays.asm` | The arrays for the VDI | `$FE5B88` to `$FE5BFF` |
| `Tos.AesHelpers.asm` | Small routines for rectangles, texts, memory and objects | `$FE5C00` to `$FE6165` |
| `Tos.AesTrees.asm` | What reads an object, and goes through a tree | `$FE6166` to `$FE6369` |
| `Tos.AesInterrupts.asm` | What the AES does when the mouse or the timer interrupts | `$FE636A` to `$FE64F7` |
| `Tos.AesCartridge.asm` | The programs in a cartridge | `$FE64F8` to `$FE667F` |
| `Tos.TypeFile.asm` | Showing or printing a file as text | `$FE6680` to `$FE6A27` |
| `Tos.FormatDisk.asm` | Formatting and copying floppy disks | `$FE6A28` to `$FE754F` |
| `Tos.GemSystem.asm` | The BIOS's calls, the pointer's shape, and forgetting a disk | `$FE7550` to `$FE76AB` |
| `Tos.GemResources.asm` | The resources of the AES and the Desktop | `$FE76AC` to `$FE7845` |
| `Tos.GemMemorySize.asm` | The size of the AES's memory | `$FE7846` to `$FE784F` |
| `Tos.GemCallTrap.asm` | The routine for line-F instructions | `$FE7850` to `$FE788D` |
| `Tos.GemTable.asm` | The table that the line-F instructions go through, and where the AES is | `$FE788E` to `$FE8209` |
| `Tos.DiskFormats.asm` | The disks' formats | `$FE820A` to `$FE8255` |
| `Tos.PrinterTexts.asm` | The printers' codes | `$FE8256` to `$FE829B` |
| `Tos.KeyTables.asm` | The keys' characters | `$FE829C` to `$FE841B` |
| `Tos.SoundTables.asm` | The sounds of the bell and of a key | `$FE841C` to `$FE8453` |
| `Tos.GemdosData.asm` | GEMDOS's data and texts | `$FE8454` to `$FE854F` |
| `Tos.GemdosTables.asm` | GEMDOS's calls and tables | `$FE8550` to `$FE87E9` |
| `Tos.Fonts.asm` | The three fonts | `$FE87EA` to `$FEA97B` |
| `Tos.VdiData.asm` | The VDI's patterns, markers, sines and tables | `$FEA97C` to `$FEB02F` |
| `Tos.DesktopTables.asm` | The Desktop's short texts and tables | `$FEB030` to `$FEB2D7` |
| `Tos.AesErrorTable.asm` | The alerts for the errors of devices | `$FEB2D8` to `$FEB2E9` |
| `Tos.AesEventTable.asm` | The addresses for what processes wait for | `$FEB2EA` to `$FEB305` |
| `Tos.AesStartTables.asm` | What the start of the AES uses | `$FEB306` to `$FEB375` |
| `Tos.AesCallTable.asm` | The addresses for the AES's functions | `$FEB376` to `$FEB549` |
| `Tos.AesTables.asm` | Short texts and keys of alerts and dialogs | `$FEB54A` to `$FEB72D` |
| `Tos.AesShapeTables.asm` | How the AES draws objects | `$FEB72E` to `$FEB785` |
| `Tos.AesWindowTables.asm` | What the resources and windows use | `$FEB786` to `$FEB8E9` |
| `Tos.AesObjectTable.asm` | The details of objects | `$FEB8EA` to `$FEB91D` |
| `Tos.AesRunTexts.asm` | The texts for the first programs | `$FEB91E` to `$FEB927` |
| `Tos.TypeFileTables.asm` | What `Tos.TypeFile.asm` and `Tos.FormatDisk.asm` use | `$FEB928` to `$FEB9F1` |
| `Tos.AesMemoryText.asm` | The text for want of memory | `$FEB9F2` to `$FEBA0F` |
| `Tos.AesDialogTrees.asm` | The AES's resource: the file selector, the alerts and their texts | `$FEBA10` to `$FECDC9` |
| `Tos.DesktopDialogTrees.asm` | The Desktop's: its menu, dialogs, icons and texts, then the usual DESKTOP.INF, and the ROM's end | `$FECDCA` to `$FEFFFF` |
| `Tos.GemCalls.asm` | The numbers of the routines that are called with line-F instructions, and the macros for them | |
| `Tos.ResourceMacros.asm` | The macros for the resources' records | |
| `Tos.Equates.asm`, `Tos.Types.asm`, `Tos.Memory.asm`, `Tos.Addresses.asm` | The constants, the layouts of the records, and the variables with their places | |

TOS 1.00 and 1.02 have these files of their own:

| Module | What it has | Instead of |
| --- | --- | --- |
| `Tos.EarlyStartGemdos.asm`, `Tos.EarlyGemdos.asm`, `Tos.EarlyGemdosData.asm` | GEMDOS's start, its trap and clock, and its data | `Tos.Gemdos.asm`, `Tos.GemdosData.asm` and a part of `Tos.GemdosTrap.asm` |
| `Tos.EarlyDrives.asm`, `Tos.EarlyClusters.asm`, `Tos.EarlyDirectories.asm`, `Tos.EarlyFiles.asm`, `Tos.EarlyNames.asm` | GEMDOS's disks, sectors, directories and files | The files of the same names without `Early`; the routines of `Tos.EarlyDrives.asm` are in these and in `Tos.GemdosTrap.asm` |
| `Tos.EarlyPrograms.asm`, `Tos.EarlyBlocks.asm`, `Tos.EarlyConsole.asm` | GEMDOS's programs, memory and characters | The same |
| `Tos.EarlyAesStart.asm`, `Tos.EarlyAesEvents.asm`, `Tos.EarlyAesDispatcher.asm` | The AES's start, events, processes and screen manager | `Tos.AesStart.asm`, `Tos.AesYield.asm`, `Tos.AesRun.asm`, `Tos.AesEvents.asm`, `Tos.AesScreenManager.asm`, and those from `Tos.AesDispatcher.asm` to `Tos.AesPlaces.asm` |
| `Tos.EarlyAesDialogs.asm`, `Tos.EarlyAesSelector.asm`, `Tos.EarlyAesFields.asm`, `Tos.EarlyAesShell.asm`, `Tos.EarlyAesWindows.asm`, `Tos.EarlyAesCartridge.asm` | The AES's dialogs, file selector, fields, programs, windows and cartridge | The files of the same names without `Early` |
| `Tos.EarlyDesktop*.asm`, without the three in the next row | The Desktop, whose files have the names of the later ones | `Tos.Desktop*.asm` |
| `Tos.EarlyDesktopMemory.asm`, `Tos.EarlyDesktopTypes.asm`, `Tos.EarlyDesktopTables.asm` | The Desktop's memory, records, and texts | `Tos.DesktopTables.asm` and a part of `Tos.Types.asm` |
| `Tos.EarlyFormatDisk.asm`, `Tos.EarlyTypeFile.asm`, `Tos.EarlyTypeFileTables.asm` | Formatting and copying disks, TOS 1.02's text viewer, and the texts of both versions for these | `Tos.FormatDisk.asm`, `Tos.TypeFile.asm`, `Tos.TypeFileTables.asm` |
| `Tos.EarlyDialogTrees.asm`, `Tos.EarlyGemResources.asm`, `Tos.EarlyGemSystem.asm` | The resources, and GEM's calls of the BIOS | `Tos.AesDialogTrees.asm`, `Tos.DesktopDialogTrees.asm`, `Tos.GemResources.asm`, `Tos.GemSystem.asm` |
| `Tos.EarlyGemCalls.asm`, `Tos.EarlyGemTable.asm` | TOS 1.02's numbers and table of GEM's calls | `Tos.GemTable.asm` and a part of `Tos.GemCalls.asm` |
| `Tos.EarlyEquates.asm`, `Tos.EarlyMemory.asm` | Their constants and variables | |

TOS 1.00 alone has these:

| Module | What it has | Instead of |
| --- | --- | --- |
| `Tos.FirstSerial.asm`, `Tos.FirstSerialQueues.asm` | The serial port, with queue code of its own | A part of `Tos.Ports.asm` |
| `Tos.FirstScreen.asm` | The text screen | `Tos.Screen.asm`, `Tos.PlainScreen.asm` |
| `Tos.FirstLines.asm`, `Tos.FirstPixels.asm`, `Tos.FirstText.asm` | What the VDI draws with, without a blitter | `Tos.Pixels.asm`, `Tos.BlitText.asm`, `Tos.PlainText.asm`, `Tos.PlainRows.asm`, `Tos.PlainLines.asm`, `Tos.PlainFastText.asm` and a part of `Tos.Lines.asm` |
| `Tos.FirstGraphics.asm`, `Tos.FirstAesVdi.asm`, `Tos.FirstAesVdiArrays.asm`, `Tos.FirstAesMouse.asm`, `Tos.FirstAesHelpers.asm` | The AES's drawing, its calls of the VDI, dragged boxes, and small tools | `Tos.Graphics.asm`, `Tos.AesVdi.asm`, `Tos.AesVdiArrays.asm`, `Tos.AesMouse.asm` and most of `Tos.AesHelpers.asm` |
| `Tos.FirstGemdosCalls.asm` | GEM's calls of GEMDOS | A part of `Tos.AesSystem.asm` |
| `Tos.FirstTypeFile.asm` | Showing and printing a file | `Tos.TypeFile.asm` |
| `Tos.FirstGemCalls.asm`, `Tos.FirstGemTable.asm` | Its numbers and table of GEM's calls | `Tos.GemTable.asm` and a part of `Tos.GemCalls.asm` |

TOS 2.05 and 2.06 have these files of their own:

| Module | What it has | Instead of |
| --- | --- | --- |
| `Tos.MegaSteStart.asm`, `Tos.MegaSteData.asm`, `Tos.MemoryTest.asm` | The start, and TOS 2.06's Atari logo, checksum table and test of the memory | `Tos.Start.asm` |
| `Tos.MegaSteCalls.asm` | The two traps with their tables, the interrupts of the picture, and the simple calls | `Tos.Calls.asm` |
| `Tos.HardDisks.asm` | The ROM's checksum, and `DMAread` and `DMAwrite` for hard disks | |
| `Tos.WakeTime.asm` | TOS 2.06's time to wake at | |
| `Tos.MegaStePorts.asm`, `Tos.SerialController.asm` | The ports, and the Z8530's two | `Tos.Ports.asm` |
| `Tos.MegaSteKeys.asm` | The keys, the mouse's settings and the system timer | `Tos.Keys.asm` |
| `Tos.MegaSteFloppies.asm` | The floppy driver, with high density | `Tos.Floppies.asm` |
| `Tos.MegaSteDisks.asm` | TOS 2.06's disk calls | `Tos.Disks.asm` |
| `Tos.MegaSteBlocks.asm` | GEMDOS's memory | `Tos.Blocks.asm` |
| `Tos.MegaSteGemCalls.asm` | The AES's functions for programs | `Tos.AesCalls.asm` |
| `Tos.MegaStePrograms.asm` | The start and end of a program in TOS 2.06's AES | |
| `Tos.MegaSteMouse.asm` | The pointer's shapes, and which process has the mouse | |
| `Tos.MegaSteObjects.asm`, `Tos.MegaSteDrawingCall.asm` | TOS 2.06's trees of objects, and its call of a program's drawing routine | `Tos.AesObjects.asm` |
| `Tos.MegaSteDesktop.asm`, `Tos.MegaSteDesktopHelpers.asm`, `Tos.MegaSteMenus.asm`, `Tos.MegaSteDrag.asm`, `Tos.MegaSteItems.asm`, `Tos.MegaSteCopying.asm`, `Tos.MegaSteFormatDisk.asm`, `Tos.MegaSteFolders.asm`, `Tos.MegaSteSettings.asm`, `Tos.MegaSteInstall.asm`, `Tos.MegaSteOpen.asm`, `Tos.MegaSteSearch.asm`, `Tos.MegaSteRun.asm`, `Tos.MegaSteWindows.asm` | The new Desktop | `Tos.Desktop.asm` and the other `Tos.Desktop*.asm`, without `Tos.DesktopCalls.asm`, which TOS 2.06 has too; `Tos.FormatDisk.asm`, `Tos.TypeFile.asm` |
| `Tos.MegaSteDesktopTables.asm`, `Tos.MegaSteDialogTrees.asm` | The new Desktop's data and resource | `Tos.DesktopTables.asm`, `Tos.DesktopDialogTrees.asm` |
| `Tos.MegaSteEquates.asm`, `Tos.MegaSteDesktopTypes.asm`, `Tos.MegaSteMemory.asm` | Their constants, records and variables | |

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

- TOS-1. All versions here but TOS 1.62 are the American editions. The British edition of 1.04, which isn't here,
  differs in how the Desktop writes a date (`PutDate`, the day first), in the header's country, in the characters of
  a few keys (`PlainKeys`, `ShiftedKeys` and `CapsLockKeys`), and in two bytes of a text that nothing reads.
- TOS-2. The C's routines have an `.enum Frame` each, with their arguments and local variables as displacements from A6,
  or from A7 in a routine without LINK. `UNUSED` is room that the compiler reserved. The room for the last argument of
  the calls is part of it.
- TOS-3. GEMDOS's own records, for disks, directories, open files and handles, have no names in a document, but the
  layouts (`Tos.Types.asm`) say what their fields hold.
- TOS-4. Up to TOS 1.04 the AES and the Desktop call their routines, and return from them, with line-F instructions,
  two bytes instead of six for a call and ten for a return. The macros `CallGem` and `ReturnGem` make them. `CallGem` takes a
  member of `GemCall`, whose value is the routine's place in a table, `GemCalls`. TOS 1.00, 1.02 and 1.04 each have the
  table in another order, so each has a `GemCall` of its own. From TOS 1.06 on, the
  macros make usual calls and returns, and there is no table.
- TOS-5. The Desktop's dialogs are trees of objects in its resource, and the code has their addresses as displacements
  from the tree. They are written as the object's name times the size of a `ScreenObject` and the field.
- TOS-6. Faults are documented where they are, not fixed.
- TOS-7. From TOS 1.02 on the code takes the addresses in two of its own `move.l` instructions for variables
  (`NoAreaAddress` and `ScreenAreaAddress`), and up to TOS 1.04 it changes a third instruction while it runs
  (`GemCallTrap`). These instructions are written as data.
- TOS-8. The resources are written as they would be in a resource editor's list, a macro for each record, and all
  distances in them are computed. A few bytes behind them and the text for DESKTOP.INF are what the build left there,
  and are written as they are.
- TOS-9. The fonts are written a character's row at a time, eight characters side by side, though the ROM has a whole
  font's first rows, then its second ones.
- TOS-10. What a version has differently is where it is in the code, under `.if TOS_VERSION`, with either the earlier
  or the later version's first. A routine of which little is left the same is there twice, as `LoadProgram` is. A comment without a version is
  true for all of them. TOS 2.05 and 2.06 have files of their own (`Tos.MegaSte*.asm`) where little is left of the older
  ones. The macros `BranchOver`, `CallNear` and `CallNearest` give the size that a branch or call has in
  each version, as the later ones were assembled with other settings.
- TOS-11. TOS 1.06 and later have their variables in other places, as the cookies need room; TOS-14 says where these are
  written.
- TOS-12. The dumps called TOS 1.62 are all European: MAME's `ste/tos162.bin` is the British edition, as its header's
  country, its dates and its keys show. `VERSION_COUNTRY` is for the parts that depend on that. MAME's
  `ste_uk/tos162uk.bin` differs from it in two bits, each in an instruction that makes no sense with it, and the German,
  French and Swedish editions have both instructions as `tos162.bin` does, so it is taken for a bad dump.
- TOS-13. In TOS 2.05 and 2.06 the VDI comes before GEMDOS, and the AES's parts have another order, so the files are cut
  where the order changes, and `Tos.asm` includes them in each version's order. TOS 1.00 and 1.02 have another order as
  well, with the data of the BIOS, GEMDOS and the VDI and the dialogs before the AES.
- TOS-14. A variable's place is another one in nearly every version. `Tos.Addresses.asm` has them all, a line for each
  variable, and `Tos.Memory.asm` says what they are for.
- TOS-15. TOS 2.05 still has the disk calls and the trees of objects of the versions before it, so it shares `Tos.Disks.asm`
  and `Tos.AesObjects.asm` with them.
- TOS-16. Half of TOS 1.00 and a third of TOS 1.02 differ from TOS 1.04, mostly because the code was compiled again with
  other settings and other sources, in GEMDOS, the AES and the Desktop. These parts are in files of their own, for both
  versions (`Tos.Early*.asm`) or for TOS 1.00 alone (`Tos.First*.asm`), with names for the routines as TOS 1.04's have
  them where they do the same.
