; retrocore: style=strict
;; TOS 1.00, 1.02 AND 1.04 ($FC0000-$FEFFFF), 1.06, 1.62, 2.05 AND 2.06 ($E00000-$E3FFFF)
;;
;; The operating system of the Atari ST family: the BIOS with the XBIOS, GEMDOS, the VDI, the AES and the Desktop. The
;; constant <TOS_VERSION> chooses the version:
;;
;; - $100, TOS 1.00 from November 1985, the first in ROM, for the ST, in 192 KB. It knows no blitter and no clock. The
;;   Tos.First files are only for this one.
;; - $102, TOS 1.02 from April 1987, which came with the Mega ST: its blitter and its clock. The Tos.Early files are for
;;   this one and TOS 1.00, whose GEMDOS, AES and Desktop differ most from the later ones.
;; - $104, TOS 1.04 from April 1989, for the ST, the Mega ST and the STacy, in 192 KB of ROM.
;; - $106, TOS 1.06 from July 1989, for the STE, in 256 KB: its hardware (the palette's 16 levels, the screen's address
;;   to the word, the sound from memory), the cookies (`CookieJar`), and processors after the 68000.
;; - $162, TOS 1.62 from January 1990, which took the place of it, with a new way to load programs (<Execute>) and
;;   corrected memory calls. This is the British edition.
;; - $205, TOS 2.05 from December 1990, for the Mega STE: its cache, its serial ports, high-density floppy disks and
;;   hard disks, and a new Desktop. The Tos.MegaSte files are only for this one and the next.
;; - $206, TOS 2.06 from November 1991, for the Mega STE too, but it also runs on an ST and an STE. It adds a memory
;;   test, IDE hard disks, and a call (`SetWakeTime`) for the ST Book's clock.
;;
;; The code comes first, then the data, with the menus and dialogs at the end. In TOS 1.00 and 1.02 the data of the
;; BIOS, GEMDOS and the VDI and the dialogs are before the AES.
;;
;; <Restart> sets up the hardware and finds out how much memory there is, unless it is a reset that has left all that as
;; it was. Then <SetUpSystem> prepares the system's variables, the ports and the drives, runs what a cartridge or a boot
;; sector has, and starts the programs of the AUTO folder, and at last the AES with the Desktop.
;;
;; Programs call the system with traps, whose arguments are on the stack, the call's number first:
;;
;; - `trap #13`, the BIOS (<BiosTrap>): characters and sectors, for drives and ports of any kind. Its routines for them
;;   go, from TOS 1.02 on, through the variables <xconstat> to <xconout>, and through <hdv_bpb> to <hdv_mediach>, which
;;   a driver can change.
;; - `trap #14`, the XBIOS (<XbiosTrap>): what is particular to this hardware.
;; - `trap #1`, GEMDOS (<GemdosTrap>): files, directories, memory and programs. Below it, it uses the BIOS, and of the
;;   XBIOS only `Settime`, from TOS 1.02 on, and `Gettime`, from TOS 1.06 on.
;; - `trap #2`, GEM: the VDI and the AES. <VdiTrap> runs the VDI, whose functions (<RunVdi>) draw for a workstation.
;;   They have their arguments in arrays, whose addresses are in a block that D1 points to.
;; - The instructions $A000 to $A00F, the line-A routines (<LineATrap>): what the VDI draws with, for programs too.
;;
;; From TOS 1.02 on the VDI has two sets of routines that draw, one with the blitter and one without it, and
;; `SetBlitterUse` chooses. Its functions are compiled C and its drawing is assembly, and they share the variables below
;; and above <ScreenPlanes>.
;;
;; <StartGem> starts the AES with its processes: the main program, which is the Desktop or a program that it has
;; started, the AES's own screen manager, and one for each accessory. They change only where one of them waits or calls
;; the AES, so the Desktop's calls (Tos.DesktopCalls.asm) let the others run as a program's trap does. <RunDesktop> is
;; the Desktop. What it shows, icons and windows, is one tree of objects, and what it works with is in one block of
;; memory, <DesktopData>.
;;
;; A program calls the AES with the trap 2 too (<AesTrap>), and <RunGemCall> goes to the function by its number. A
;; window or a dialog is a tree of <ScreenObject> records, which <DrawObjects> draws. What a process waits for has an
;; <EventBlock>. The interrupts of the mouse and the timer (Tos.AesInterrupts.asm) only leave a call for the dispatcher.
;;
;; The AES and the Desktop are compiled C too, whose calls are single words up to TOS 1.04: <LineFVector>'s routine
;; takes the instructions $F000 to $FFFF, of which the even ones call a routine through a table (<CallGem>), and the odd
;; ones take back registers and return (<ReturnGem>). From TOS 1.06 on they are usual calls and returns: later
;; processors have these instructions for their coprocessors.
;;
;; The BIOS is in part assembly, which keeps 0 in A5 to reach the system's variables with short operands, and in part
;; compiled C, as is nearly all of GEMDOS. The C's routines have their arguments on the stack, the last one often in
;; room that the caller keeps free there, so that a call pushes one less. The answer is in D0, and the registers from
;; D3 and A3 on are kept.
;;
;; The names of the system's variables and of the calls are Atari's, from *A Hitchhiker's Guide to the BIOS*
;; (HITCHHIKER90) and the *GEMDOS Reference Manual* (GEMDOS90). No published listing of TOS was read, so the others are
;; Retrocore's, after what the code does.
;;
;; It assembles byte-identically to the ROMs, which StTosSourceTests checks.

.cpu M68000

;; The version to build: $100, $102, $104, $106, $162, $205 or $206, for TOS 1.00, 1.02, 1.04, 1.06, 1.62, 2.05 or
;; 2.06.
.ifndef TOS_VERSION
TOS_VERSION = $104
.endif

.assert TOS_VERSION >= $100 && TOS_VERSION <= $206, "No such TOS_VERSION."

.if TOS_VERSION >= $106

;; Where the ROM starts.
ROM_START = $E00000

;; Where the ROM ends: it has 256 KB.
ROM_END = $E40000

.else

;; Where the ROM starts.
ROM_START = $FC0000

;; Where the ROM ends: it has 192 KB.
ROM_END = $FF0000

.endif

.include "SystemVariables.asm"
.include "Hardware.asm"
.include "Tos.Addresses.asm"
.include "Tos.Equates.asm"
.if TOS_VERSION < $104
.include "Tos.EarlyEquates.asm"
.endif
.if TOS_VERSION >= $200
.include "Tos.MegaSteEquates.asm"
.endif
.include "Tos.Types.asm"
.if TOS_VERSION >= $200
.include "Tos.MegaSteDesktopTypes.asm"
.endif
.include "Tos.Memory.asm"
.if TOS_VERSION >= $200
.include "Tos.MegaSteMemory.asm"
.elseif TOS_VERSION < $104
.include "Tos.EarlyMemory.asm"
.endif
.include "Tos.GemCalls.asm"
.include "Tos.ResourceMacros.asm"

.org ROM_START

; The BIOS and the XBIOS.
.include "Tos.Header.asm"
.if TOS_VERSION < $104
.include "Tos.Start.asm"
.include "Tos.Calls.asm"
.include "Tos.Disks.asm"
.include "Tos.Floppies.asm"
.include "Tos.Ports.asm"
.include "Tos.Keys.asm"
.include "Tos.SoundTables.asm"
.include "Tos.Printing.asm"
.include "Tos.OutputPorts.asm"
.if TOS_VERSION < $102
.include "Tos.FirstScreen.asm"
.else
.include "Tos.Screen.asm"
.endif
.include "Tos.EarlyStartGemdos.asm"
.if TOS_VERSION >= $102
.include "Tos.ClearMemory.asm"
.include "Tos.Clock.asm"
.include "Tos.BlitterUse.asm"
.endif
.include "Tos.GemdosTrap.asm"
.include "Tos.EarlyDrives.asm"
.include "Tos.EarlyClusters.asm"
.include "Tos.EarlyDirectories.asm"
.include "Tos.EarlyFiles.asm"
.include "Tos.EarlyNames.asm"
.include "Tos.EarlyPrograms.asm"
.include "Tos.EarlyBlocks.asm"
.include "Tos.EarlyConsole.asm"
.include "Tos.EarlyGemdos.asm"

.include "Tos.LineATrap.asm"
.include "Tos.VdiTrap.asm"
.include "Tos.Lines.asm"
.if TOS_VERSION < $102
.include "Tos.FirstLines.asm"
.endif
.include "Tos.Input.asm"
.include "Tos.Settings.asm"
.include "Tos.Shapes.asm"
.include "Tos.Workstations.asm"
.include "Tos.Text.asm"
.if TOS_VERSION < $102
.include "Tos.FirstText.asm"
.include "Tos.FirstPixels.asm"
.include "Tos.Pointer.asm"
.include "Tos.Copy.asm"
.include "Tos.PlainCopy.asm"
.include "Tos.PlainCopyPieces.asm"
.include "Tos.Contour.asm"
.include "Tos.Colors.asm"
.else
.include "Tos.BlitText.asm"
.include "Tos.Pixels.asm"
.include "Tos.Pointer.asm"
.include "Tos.Copy.asm"
.include "Tos.Contour.asm"
.include "Tos.PlainCopy.asm"
.include "Tos.PlainScreen.asm"
.include "Tos.PlainCopyPieces.asm"
.include "Tos.PlainLines.asm"
.include "Tos.PlainRows.asm"
.include "Tos.PlainFastText.asm"
.include "Tos.PlainText.asm"
.include "Tos.Colors.asm"
.endif
.include "Tos.DiskFormats.asm"
.include "Tos.PrinterTexts.asm"
.include "Tos.EarlyGemdosData.asm"
.include "Tos.GemdosTables.asm"
.include "Tos.VdiData.asm"
.include "Tos.StartPointer.asm"
.include "Tos.Fonts.asm"
.include "Tos.EarlyDialogTrees.asm"

.include "Tos.EarlyAesStart.asm"
.if TOS_VERSION < $102
.include "Tos.FirstGraphics.asm"
.else
.include "Tos.Graphics.asm"
.endif
.include "Tos.EarlyDesktopSettings.asm"
.include "Tos.EarlyDesktopIcons.asm"
.include "Tos.EarlyDesktopFiles.asm"
.include "Tos.EarlyDesktopCalls.asm"
.include "Tos.EarlyDesktopDialogs.asm"
.include "Tos.EarlyDesktopFolders.asm"
.include "Tos.EarlyDesktopActions.asm"
.include "Tos.EarlyDesktopOpen.asm"
.include "Tos.EarlyDesktop.asm"
.include "Tos.EarlyDesktopWindows.asm"
.include "Tos.AesSystem.asm"
.if TOS_VERSION < $102
.include "Tos.FirstGemdosCalls.asm"
.endif
.include "Tos.AesTraps.asm"
.include "Tos.AesListedFile.asm"
.include "Tos.AesEventEnds.asm"
.include "Tos.EarlyAesEvents.asm"
.include "Tos.EarlyAesDispatcher.asm"
.include "Tos.AesProcesses.asm"
.include "Tos.AesPieces.asm"
.include "Tos.AesCalls.asm"
.include "Tos.AesCallArrays.asm"
.include "Tos.AesRecorder.asm"
.include "Tos.AesWaits.asm"
.include "Tos.EarlyAesDialogs.asm"
.include "Tos.EarlyAesSelector.asm"
.if TOS_VERSION < $102
.include "Tos.FirstAesMouse.asm"
.include "Tos.FirstAesVdi.asm"
.else
.include "Tos.AesMouse.asm"
.include "Tos.AesVdi.asm"
.endif
.include "Tos.AesMenus.asm"
.include "Tos.EarlyAesFields.asm"
.include "Tos.AesTemplate.asm"
.include "Tos.AesObjects.asm"
.include "Tos.AesScale.asm"
.include "Tos.AesResources.asm"
.include "Tos.EarlyAesShell.asm"
.include "Tos.EarlyAesWindows.asm"
.if TOS_VERSION < $102
.include "Tos.FirstAesVdiArrays.asm"
.else
.include "Tos.AesVdiArrays.asm"
.endif
.include "Tos.AesHelpers.asm"
.if TOS_VERSION < $102
.include "Tos.FirstAesHelpers.asm"
.endif
.include "Tos.AesTrees.asm"
.include "Tos.AesInterrupts.asm"
.include "Tos.EarlyAesCartridge.asm"
.if TOS_VERSION < $102
.include "Tos.FirstTypeFile.asm"
.else
.include "Tos.EarlyTypeFile.asm"
.endif
.include "Tos.EarlyFormatDisk.asm"
.include "Tos.EarlyGemSystem.asm"
.include "Tos.EarlyGemResources.asm"
.include "Tos.GemMemorySize.asm"
.include "Tos.EarlyDesktopMemory.asm"
.include "Tos.GemCallTrap.asm"
.if TOS_VERSION < $102
.include "Tos.FirstGemTable.asm"
.else
.include "Tos.EarlyGemTable.asm"
.endif
.include "Tos.EarlyDesktopTables.asm"
.include "Tos.AesErrorTable.asm"
.include "Tos.AesEventTable.asm"
.include "Tos.AesStartTables.asm"
.include "Tos.AesCallTable.asm"
.include "Tos.AesTables.asm"
.include "Tos.AesShapeTables.asm"
.include "Tos.AesWindowTables.asm"
.include "Tos.AesObjectTable.asm"
.include "Tos.AesRunTexts.asm"
.include "Tos.EarlyTypeFileTables.asm"
.else
.if TOS_VERSION >= $200
.include "Tos.MegaSteStart.asm"
.include "Tos.MegaSteCalls.asm"
.include "Tos.HardDisks.asm"
.include "Tos.Clock.asm"
.if TOS_VERSION >= $206
.include "Tos.WakeTime.asm"
.endif
.include "Tos.MegaStePorts.asm"
.include "Tos.SerialController.asm"
.include "Tos.MegaSteKeys.asm"
.include "Tos.MegaSteFloppies.asm"
.include "Tos.Printing.asm"
.if TOS_VERSION >= $206
.include "Tos.MegaSteDisks.asm"
.else
.include "Tos.Disks.asm"
.include "Tos.OutputPorts.asm"
.include "Tos.ClearMemory.asm"
.endif
.if TOS_VERSION >= $206
.include "Tos.MemoryTest.asm"
.endif
.else
.include "Tos.Start.asm"
.include "Tos.Calls.asm"
.include "Tos.Floppies.asm"
.include "Tos.Disks.asm"
.include "Tos.OutputPorts.asm"
.include "Tos.ClearMemory.asm"
.include "Tos.Clock.asm"
.include "Tos.Printing.asm"
.include "Tos.Ports.asm"
.include "Tos.Keys.asm"
.endif

.if TOS_VERSION >= $200
; The VDI.
.include "Tos.Screen.asm"
.include "Tos.VdiTrap.asm"
.include "Tos.LineATrap.asm"
.include "Tos.Lines.asm"
.include "Tos.Input.asm"
.include "Tos.Settings.asm"
.include "Tos.Shapes.asm"
.include "Tos.Workstations.asm"
.include "Tos.Text.asm"
.include "Tos.BlitText.asm"
.include "Tos.Pixels.asm"
.include "Tos.Pointer.asm"
.include "Tos.StartPointer.asm"
.include "Tos.Copy.asm"
.include "Tos.Contour.asm"
.include "Tos.Colors.asm"
.include "Tos.PlainCopy.asm"
.include "Tos.PlainCopyPieces.asm"
.include "Tos.PlainScreen.asm"
.include "Tos.PlainRows.asm"
.include "Tos.PlainLines.asm"
.include "Tos.PlainFastText.asm"
.include "Tos.PlainText.asm"

; GEMDOS.
.include "Tos.GemdosTrap.asm"
.include "Tos.Console.asm"
.include "Tos.Clusters.asm"
.include "Tos.Directories.asm"
.include "Tos.Files.asm"
.include "Tos.Names.asm"
.include "Tos.Programs.asm"
.include "Tos.MegaSteBlocks.asm"
.include "Tos.Records.asm"
.include "Tos.Gemdos.asm"
.else
; GEMDOS.
.include "Tos.Console.asm"
.include "Tos.Clusters.asm"
.include "Tos.Directories.asm"
.include "Tos.Files.asm"
.include "Tos.Names.asm"
.include "Tos.Programs.asm"
.include "Tos.Blocks.asm"
.include "Tos.Records.asm"
.include "Tos.GemdosTrap.asm"
.include "Tos.Gemdos.asm"

; The VDI.
.include "Tos.Screen.asm"
.include "Tos.VdiTrap.asm"
.include "Tos.LineATrap.asm"
.include "Tos.Lines.asm"
.include "Tos.Input.asm"
.include "Tos.Settings.asm"
.include "Tos.Shapes.asm"
.include "Tos.Workstations.asm"
.include "Tos.Text.asm"
.include "Tos.BlitText.asm"
.include "Tos.Pixels.asm"
.include "Tos.Pointer.asm"
.include "Tos.StartPointer.asm"
.include "Tos.Copy.asm"
.include "Tos.Contour.asm"
.include "Tos.Colors.asm"
.include "Tos.PlainCopy.asm"
.include "Tos.PlainCopyPieces.asm"
.include "Tos.PlainScreen.asm"
.include "Tos.PlainRows.asm"
.include "Tos.PlainLines.asm"
.include "Tos.PlainFastText.asm"
.include "Tos.PlainText.asm"
.endif

; The AES and the Desktop.
.if TOS_VERSION >= $200
.include "Tos.AesStart.asm"
.include "Tos.AesEventEnds.asm"
.if TOS_VERSION >= $206
.include "Tos.MegaStePrograms.asm"
.endif
.include "Tos.AesRecorder.asm"
.include "Tos.AesEvents.asm"
.include "Tos.MegaSteGemCalls.asm"
.include "Tos.AesCallArrays.asm"
.include "Tos.AesYield.asm"
.include "Tos.AesScreenManager.asm"
.include "Tos.AesDispatcher.asm"
.include "Tos.AesWaits.asm"
.include "Tos.AesLocks.asm"
.include "Tos.AesDialogs.asm"
.include "Tos.AesSelector.asm"
.include "Tos.GemMemorySize.asm"
.include "Tos.AesRun.asm"
.include "Tos.GraphicsMenu.asm"
.include "Tos.MegaSteMouse.asm"
.include "Tos.AesKeys.asm"
.include "Tos.AesButtons.asm"
.include "Tos.AesPlaces.asm"
.include "Tos.AesMenus.asm"
.include "Tos.AesFields.asm"
.include "Tos.AesTrees.asm"
.include "Tos.AesProcesses.asm"
.include "Tos.GemResources.asm"
.include "Tos.AesScale.asm"
.include "Tos.AesResources.asm"
.include "Tos.AesShell.asm"
.include "Tos.AesWindows.asm"
.include "Tos.AesPieces.asm"
.include "Tos.AesCartridge.asm"
.if TOS_VERSION >= $206
.include "Tos.MegaSteDrawingCall.asm"
.include "Tos.AesTemplate.asm"
.include "Tos.MegaSteObjects.asm"
.endif
.include "Tos.Graphics.asm"
.include "Tos.AesMouse.asm"
.include "Tos.AesVdi.asm"
.if TOS_VERSION < $206
.include "Tos.AesTemplate.asm"
.include "Tos.AesObjects.asm"
.endif
.include "Tos.AesVdiArrays.asm"
.include "Tos.AesTraps.asm"
.include "Tos.AesSystem.asm"
.include "Tos.AesHelpers.asm"
.include "Tos.AesInterrupts.asm"
.include "Tos.GemSystem.asm"
.include "Tos.MegaSteDrag.asm"
.include "Tos.MegaSteItems.asm"
.include "Tos.MegaSteCopying.asm"
.include "Tos.MegaSteFormatDisk.asm"
.include "Tos.MegaSteFolders.asm"
.include "Tos.MegaSteSettings.asm"
.include "Tos.MegaSteInstall.asm"
.include "Tos.MegaSteMenus.asm"
.include "Tos.MegaSteDesktopHelpers.asm"
.include "Tos.MegaSteOpen.asm"
.include "Tos.MegaSteSearch.asm"
.include "Tos.MegaSteRun.asm"
.include "Tos.MegaSteDesktop.asm"
.include "Tos.MegaSteWindows.asm"
.include "Tos.DesktopCalls.asm"
.else
.include "Tos.AesStart.asm"
.include "Tos.AesYield.asm"
.include "Tos.AesRun.asm"
.include "Tos.GraphicsMenu.asm"
.include "Tos.Graphics.asm"
.include "Tos.DesktopSettings.asm"
.include "Tos.DesktopIcons.asm"
.include "Tos.DesktopFiles.asm"
.include "Tos.DesktopCalls.asm"
.include "Tos.DesktopDialogs.asm"
.include "Tos.DesktopFolders.asm"
.include "Tos.DesktopActions.asm"
.include "Tos.DesktopOpen.asm"
.include "Tos.DesktopRainbow.asm"
.include "Tos.Desktop.asm"
.include "Tos.DesktopWindows.asm"
.include "Tos.AesSystem.asm"
.include "Tos.AesTraps.asm"
.include "Tos.AesListedFile.asm"
.include "Tos.AesEventEnds.asm"
.include "Tos.AesEvents.asm"
.include "Tos.AesScreenManager.asm"
.include "Tos.AesDispatcher.asm"
.include "Tos.AesLocks.asm"
.include "Tos.AesKeys.asm"
.include "Tos.AesButtons.asm"
.include "Tos.AesPlaces.asm"
.include "Tos.AesProcesses.asm"
.include "Tos.AesPieces.asm"
.include "Tos.AesCalls.asm"
.include "Tos.AesCallArrays.asm"
.include "Tos.AesRecorder.asm"
.include "Tos.AesWaits.asm"
.include "Tos.AesDialogs.asm"
.include "Tos.AesSelector.asm"
.include "Tos.AesMouse.asm"
.include "Tos.AesVdi.asm"
.include "Tos.AesMenus.asm"
.include "Tos.AesFields.asm"
.include "Tos.AesTemplate.asm"
.include "Tos.AesObjects.asm"
.include "Tos.AesScale.asm"
.include "Tos.AesResources.asm"
.include "Tos.AesShell.asm"
.include "Tos.AesWindows.asm"
.include "Tos.AesVdiArrays.asm"
.include "Tos.AesHelpers.asm"
.include "Tos.AesTrees.asm"
.include "Tos.AesInterrupts.asm"
.include "Tos.AesCartridge.asm"
.include "Tos.TypeFile.asm"
.include "Tos.FormatDisk.asm"
.include "Tos.GemSystem.asm"
.include "Tos.GemResources.asm"
.include "Tos.GemMemorySize.asm"
.if TOS_VERSION < $106
.include "Tos.GemCallTrap.asm"
.endif
.endif

; The data.
.include "Tos.GemTable.asm"
.if TOS_VERSION >= $200
.if TOS_VERSION >= $206
.include "Tos.MegaSteData.asm"
.endif
.include "Tos.KeyTables.asm"
.include "Tos.SoundTables.asm"
.include "Tos.PrinterTexts.asm"
.include "Tos.DiskFormats.asm"
.else
.include "Tos.DiskFormats.asm"
.include "Tos.PrinterTexts.asm"
.include "Tos.KeyTables.asm"
.include "Tos.SoundTables.asm"
.endif
.if TOS_VERSION >= $200
.include "Tos.Fonts.asm"
.include "Tos.VdiData.asm"
.include "Tos.GemdosData.asm"
.include "Tos.GemdosTables.asm"
.include "Tos.AesEventTable.asm"
.include "Tos.AesCallTable.asm"
.include "Tos.AesStartTables.asm"
.include "Tos.AesTables.asm"
.include "Tos.AesObjectTable.asm"
.include "Tos.AesMemoryText.asm"
.include "Tos.AesWindowTables.asm"
.include "Tos.AesRunTexts.asm"
.include "Tos.AesShapeTables.asm"
.include "Tos.AesErrorTable.asm"
.include "Tos.MegaSteDesktopTables.asm"
.else
.include "Tos.GemdosData.asm"
.include "Tos.GemdosTables.asm"
.include "Tos.Fonts.asm"
.include "Tos.VdiData.asm"
.include "Tos.DesktopTables.asm"
.include "Tos.AesErrorTable.asm"
.include "Tos.AesEventTable.asm"
.include "Tos.AesStartTables.asm"
.include "Tos.AesCallTable.asm"
.include "Tos.AesTables.asm"
.include "Tos.AesShapeTables.asm"
.include "Tos.AesWindowTables.asm"
.include "Tos.AesObjectTable.asm"
.include "Tos.AesRunTexts.asm"
.include "Tos.TypeFileTables.asm"
.include "Tos.AesMemoryText.asm"
.endif
.include "Tos.AesDialogTrees.asm"
.if TOS_VERSION >= $200
.include "Tos.MegaSteDialogTrees.asm"
.else
.include "Tos.DesktopDialogTrees.asm"
.endif
.endif

; retrocore: sdk-image=$FC0000, $30000
