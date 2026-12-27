; retrocore: style=strict
;; MACINTOSH SE, SE FDHD AND CLASSIC ROMS ($400000-$43FFFF, the Classic's to $47FFFF)
;;
;; The Macintosh SE's 256K ROM. It holds the Macintosh's Operating System and Toolbox. A program calls their routines
;; with trap words (<Trap>), which the 68000 has no instructions for, and the ROM's dispatcher finds each routine in the
;; tables that <StartSystem> makes in low memory.
;;
;; Most of it is the Macintosh Plus's ROM with corrections, so the modules named PlusRom are that ROM's too, and have
;; `.if` <SE_ROM> where the two differ. Those named SeRom are the SE's own: starting and the self-test, the Apple
;; Desktop Bus, TextEdit with styles, the Font Manager, the SCSI Manager, printing, AppleTalk's transactions and
;; sessions, and some of the definition procedures.
;;
;; With <FDHD_ROM> this is the Macintosh SE FDHD's ROM. It differs from the Macintosh SE's in the disks' driver, which
;; has the SWIM and disks of 1.4 MB (SeRom.SwimDrives.asm), in a step before the memory's test (`WakeMemory`), and in
;; the checksums and what fills the end. What the driver has no room for in its old place is after the fonts, so that
;; everything else stays where it was.
;;
;; With <CLASSIC_ROM> besides it is the Macintosh Classic's ROM, of 512K: the Macintosh SE FDHD's with changes in place.
;; In place of most of the makers' pictures it has drivers that start the computer from a server on the network
;; (SeRom.NetStart.asm to SeRom.CLibrary.asm), and after the disk driver's second part the drivers of the screen's
;; brightness and of a disk in the ROM, the self-tests for burning in and what the changes go to (SeRom.ClassicJumps.asm
;; to SeRom.ClassicStart.asm). The ROM's disk isn't here, as it has Apple's system software: its places have zeros.
;;
;; The modules are in the ROM's order: starting and the debugger, the Operating System's managers, the Toolbox's
;; managers, the managers of SCSI and of the time, the packed trap table, and from <RomResourceList> on the resources
;; that the ROM has: packages, pictures of its makers, drivers, definition procedures, cursors and fonts.
;;
;; *Inside Macintosh* gives the names of the traps and of most of low memory, and what they do. No listing of the ROM is
;; at hand, so the other names are this source's own.
;;
;; Maintained by hand. MacSeRomSourceTests check that it assembles byte-identically to the
;; Macintosh SE's and SE FDHD's ROMs, and to the Macintosh Classic's but for the disk and the sums over it.

.cpu M68000

;; The revision of the Macintosh Plus's ROM that the shared modules follow.
REVISION = 3

;; The size of the ROM, and of the first half of the Macintosh Classic's, which the memory at the top's names depend on.
ROM_BYTES = $040000

;; Whether to build the Macintosh SE's ROM: yes. `PlusRom.asm` builds the Macintosh Plus's from the shared modules.
SE_ROM = 1

.ifndef FDHD_ROM
;; Whether to build the Macintosh SE FDHD's ROM, 1, or the Macintosh SE's, 0.
FDHD_ROM = 0
.endif

.ifndef CLASSIC_ROM
;; Whether to build the Macintosh Classic's ROM, 1, for which <FDHD_ROM> is 1 too, or one of the Macintosh SE's, 0.
CLASSIC_ROM = 0
.endif

.if CLASSIC_ROM
;; The sum of the words of the ROM's first half after this, which its header has, and the sums of that half's even and
;; odd bytes. Apple's ROM has $A49F9914, $00A3E7C4 and $00B5F5FC, with the startup disk that isn't here.
CLASSIC_CHECKSUM = $7482BF0E
CLASSIC_EVEN_SUM = $0073FB75
CLASSIC_ODD_SUM = $008626D0
.endif

.include "LowMemory.asm"
.include "LowMemory128KRom.asm"
.include "LowMemory256KRom.asm"
.include "PlusRom.Variables.asm"
.include "SeRom.Variables.asm"
.include "PlusRom.Hardware.asm"
.include "PlusRom.Parameters.asm"
.include "PlusRom.DrawingTypes.asm"
.include "PlusRom.ToolboxTypes.asm"
.include "PlusRom.Traps.asm"

.org RomStart

.include "SeRom.Start.asm"
.include "SeRom.SelfTest.asm"
.include "PlusRom.Errors.asm"
.include "PlusRom.Debugger.asm"
.include "SeRom.Tests.asm"
.include "SeRom.Bell.asm"
.include "PlusRom.Interrupts.asm"
.include "PlusRom.Dispatcher.asm"
.include "PlusRom.Devices.asm"
.include "SeRom.Adb.asm"
.include "PlusRom.Events.asm"
.include "SeRom.ScsiStart.asm"
.include "PlusRom.FileQueue.asm"
.include "PlusRom.Volumes.asm"
.include "PlusRom.Directories.asm"
.include "PlusRom.FlatVolumes.asm"
.include "PlusRom.Files.asm"
.include "PlusRom.FileData.asm"
.include "PlusRom.Space.asm"
.include "PlusRom.Catalog.asm"
.include "PlusRom.Trees.asm"
.include "PlusRom.Caches.asm"
.include "PlusRom.Segments.asm"
.include "PlusRom.Utilities.asm"
.include "PlusRom.Memory.asm"
.include "PlusRom.BlockMove.asm"
.include "PlusRom.ToolEvents.asm"
.include "PlusRom.Windows.asm"
.include "PlusRom.Menus.asm"
.include "PlusRom.Controls.asm"
.include "PlusRom.Resources.asm"
.include "PlusRom.Dialogs.asm"
.include "PlusRom.HandleCalls.asm"
.include "PlusRom.Numbers.asm"
.include "PlusRom.Desk.asm"
.include "SeRom.TextEdit.asm"
.include "SeRom.TextLines.asm"
.include "SeRom.TextChanges.asm"
.include "SeRom.TextStyles.asm"
.include "PlusRom.Scrap.asm"
.include "SeRom.Printing.asm"
.include "SeRom.Printer.asm"
.include "PlusRom.Quickdraw.asm"
.include "PlusRom.Text.asm"
.include "PlusRom.Lines.asm"
.include "PlusRom.Rectangles.asm"
.include "PlusRom.Images.asm"
.include "PlusRom.Curves.asm"
.include "PlusRom.Angles.asm"
.include "PlusRom.Polygons.asm"
.include "PlusRom.Regions.asm"
.include "PlusRom.RegionEdges.asm"
.include "PlusRom.AddRegionEdges.asm"
.include "PlusRom.PackRegion.asm"
.include "PlusRom.ImageCalls.asm"
.include "PlusRom.Stretch.asm"
.include "PlusRom.Pictures.asm"
.include "PlusRom.Playback.asm"
.include "PlusRom.Keeping.asm"
.include "PlusRom.Scaling.asm"
.include "PlusRom.Cursor.asm"
.include "SeRom.Fonts.asm"
.include "SeRom.FontSearch.asm"
.include "SeRom.FontCalls.asm"
.include "PlusRom.Packages.asm"
.include "SeRom.Scsi.asm"
.include "PlusRom.TimeManager.asm"
.include "PlusRom.TrapEntries.asm"
.include "SeRom.PackedTraps.asm"
.include "SeRom.RomMap.asm"
.include "PlusRom.ElementaryPackage.asm"
.include "PlusRom.FloatingPointPackage.asm"
.include "PlusRom.DecimalPackage.asm"
.include "SeRom.Makers.asm"
.include "PlusRom.Serial.asm"
.include "PlusRom.SerialCalls.asm"
.include "SeRom.Atp.asm"
.include "PlusRom.Mpp.asm"
.include "PlusRom.AppleTalkLink.asm"
.include "PlusRom.MppOpen.asm"
.include "SeRom.Names.asm"
.include "PlusRom.SonyDriver.asm"
.include "PlusRom.SonyDrives.asm"
.if FDHD_ROM
.include "PlusRom.SonyWriting.asm"
.include "SeRom.SwimDrives.asm"
.include "SeRom.MfmSectors.asm"
.include "PlusRom.HardDisk20.asm"
.include "SeRom.DriverJumps.asm"
.else
.include "SeRom.DriveIcons.asm"
.include "PlusRom.SonySectors.asm"
.include "PlusRom.SonyWriting.asm"
.include "PlusRom.SonyFormatting.asm"
.include "PlusRom.HardDisk20.asm"
.endif
.include "PlusRom.Sound.asm"
.include "SeRom.Xpp.asm"
.include "SeRom.Buttons.asm"
.include "SeRom.ScrollBar.asm"
.include "SeRom.KeyMaps.asm"
.include "SeRom.MenuBar.asm"
.include "PlusRom.MenuDefinition.asm"
.include "SeRom.RoundedWindow.asm"
.include "PlusRom.WindowDefinition.asm"
.include "SeRom.FontsAndCursors.asm"
.if FDHD_ROM
.include "SeRom.SecondPart.asm"
.include "PlusRom.SonySectors.asm"
.include "PlusRom.SonyFormatting.asm"
.include "SeRom.DriveIcons.asm"
.endif
.include "SeRom.End.asm"
.if CLASSIC_ROM
.include "SeRom.ClassicJumps.asm"
.include "SeRom.Brightness.asm"
.include "SeRom.RomDisk.asm"
.include "SeRom.BurnIn.asm"
.include "SeRom.ClassicStart.asm"
.endif

; retrocore: sdk-image=$400000, $40000
