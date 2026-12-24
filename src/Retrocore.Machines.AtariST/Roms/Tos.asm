; retrocore: style=strict
;; TOS 1.04 ($FC0000-$FEFFFF), 1.06 AND 1.62 ($E00000-$E3FFFF)
;;
;; The operating system of the Atari ST family: the BIOS with the XBIOS, GEMDOS, the VDI, the AES and the Desktop. The
;; constant <TOS_VERSION> chooses the version:
;;
;; - $104, TOS 1.04 from April 1989, for the ST, the Mega ST and the STacy, in 192 KB of ROM.
;; - $106, TOS 1.06 from July 1989, for the STE, in 256 KB: its hardware (the palette's 16 levels, the screen's address
;;   to the word, the sound from memory), the cookies (<CookieJar>), and processors after the 68000.
;; - $162, TOS 1.62 from January 1990, which took the place of it, with a new way to load programs (<Execute>) and
;;   corrected memory calls. This is the British edition.
;;
;; The code comes first, then the data, with the menus and dialogs at the end.
;;
;; <Restart> sets up the hardware and finds out how much memory there is, unless it is a reset that has left all that as
;; it was. Then <SetUpSystem> prepares the system's variables, the ports and the drives, runs what a cartridge or a boot
;; sector has, and starts the programs of the AUTO folder, and at last the AES with the Desktop.
;;
;; Programs call the system with traps, whose arguments are on the stack, the call's number first:
;;
;; - `trap #13`, the BIOS (<BiosTrap>): characters and sectors, for drives and ports of any kind. Its routines for them
;;   go through the variables <xconstat> to <xconout> and <hdv_bpb> to <hdv_mediach>, which a driver can change.
;; - `trap #14`, the XBIOS (<XbiosTrap>): what is particular to this hardware.
;; - `trap #1`, GEMDOS (<GemdosTrap>): files, directories, memory and programs. Below it, it uses the BIOS, and
;;   of the XBIOS only `Settime`.
;; - `trap #2`, GEM: the VDI and the AES. <VdiTrap> runs the VDI, whose functions (<RunVdi>) draw for a workstation.
;;   They have their arguments in arrays, whose addresses are in a block that D1 points to.
;; - The instructions $A000 to $A00F, the line-A routines (<LineATrap>): what the VDI draws with, for programs too.
;;
;; The VDI has two sets of routines that draw, one with the blitter and one without it, and <SetBlitterUse> chooses. Its
;; functions are compiled C and its drawing is assembly, and they share the variables below and above <ScreenPlanes>.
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
;; The AES and the Desktop are compiled C too, whose calls are single words in TOS 1.04: <LineFVector>'s routine takes
;; the instructions $F000 to $FFFF, of which the even ones call a routine through a table (<CallGem>), and the odd ones
;; take back registers and return (<ReturnGem>). From TOS 1.06 on they are usual calls
;; and returns: later processors have these instructions for their coprocessors.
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

;; The version to build: $104, $106 or $162, for TOS 1.04, 1.06 or 1.62.
.ifndef TOS_VERSION
TOS_VERSION = $104
.endif

.assert TOS_VERSION = $104 || TOS_VERSION = $106 || TOS_VERSION = $162, "TOS_VERSION is $104, $106 or $162."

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
.include "Tos.Equates.asm"
.include "Tos.Types.asm"
.include "Tos.Memory.asm"
.include "Tos.GemCalls.asm"
.include "Tos.ResourceMacros.asm"

.org ROM_START

; The BIOS and the XBIOS.
.include "Tos.Start.asm"
.include "Tos.Calls.asm"
.include "Tos.Floppies.asm"
.include "Tos.Disks.asm"
.include "Tos.Clock.asm"
.include "Tos.Printing.asm"
.include "Tos.Ports.asm"
.include "Tos.Keys.asm"

; GEMDOS.
.include "Tos.Console.asm"
.include "Tos.Clusters.asm"
.include "Tos.Directories.asm"
.include "Tos.Files.asm"
.include "Tos.Names.asm"
.include "Tos.Programs.asm"
.include "Tos.Blocks.asm"
.include "Tos.Gemdos.asm"

; The VDI.
.include "Tos.Screen.asm"
.include "Tos.Lines.asm"
.include "Tos.Input.asm"
.include "Tos.Settings.asm"
.include "Tos.Shapes.asm"
.include "Tos.Workstations.asm"
.include "Tos.Text.asm"
.include "Tos.BlitText.asm"
.include "Tos.Pixels.asm"
.include "Tos.Pointer.asm"
.include "Tos.Copy.asm"
.include "Tos.Contour.asm"
.include "Tos.Colors.asm"
.include "Tos.PlainCopy.asm"
.include "Tos.PlainShapes.asm"
.include "Tos.PlainText.asm"

; The AES and the Desktop.
.include "Tos.AesStart.asm"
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
.include "Tos.AesEvents.asm"
.include "Tos.AesScreenManager.asm"
.include "Tos.AesProcesses.asm"
.include "Tos.AesPieces.asm"
.include "Tos.AesCalls.asm"
.include "Tos.AesDialogs.asm"
.include "Tos.AesSelector.asm"
.include "Tos.AesMouse.asm"
.include "Tos.AesVdi.asm"
.include "Tos.AesMenus.asm"
.include "Tos.AesFields.asm"
.include "Tos.AesObjects.asm"
.include "Tos.AesResources.asm"
.include "Tos.AesShell.asm"
.include "Tos.AesWindows.asm"
.include "Tos.AesHelpers.asm"
.include "Tos.AesInterrupts.asm"
.include "Tos.AesCartridge.asm"
.include "Tos.TypeFile.asm"
.include "Tos.FormatDisk.asm"
.include "Tos.GemSystem.asm"

; The data.
.include "Tos.GemTable.asm"
.include "Tos.BiosData.asm"
.include "Tos.GemdosData.asm"
.include "Tos.Fonts.asm"
.include "Tos.VdiData.asm"
.include "Tos.DesktopTables.asm"
.include "Tos.AesTables.asm"
.include "Tos.AesDialogTrees.asm"
.include "Tos.DesktopDialogTrees.asm"
