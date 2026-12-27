; retrocore: style=strict
;; MACINTOSH PLUS ROM ($400000-$41FFFF)
;;
;; The Macintosh Plus's 128K ROM, revision 3 (342-0341-C and 342-0342-B, the high and the low bytes), which the 512K
;; enhanced can also have, or with <REVISION> one of the two before it. It holds the Macintosh's Operating System and
;; Toolbox. A program calls their routines with trap words (<Trap>), which the 68000 has no instructions for, and the
;; ROM's dispatcher finds each routine in the tables that <StartSystem> makes in low memory.
;;
;; The modules are in the ROM's order: starting and the debugger, the Operating System's managers, the packed trap
;; table, the Toolbox's managers, the managers of SCSI and of the time, and from <RomResourceList> on the resources that
;; the ROM has: drivers, definition procedures, packages, cursors and the system's font. In the third revision the start
;; of SCSI is last.
;;
;; *Inside Macintosh* gives the names of the traps and of most of low memory, and what they do. No listing of the ROM is
;; at hand, so the other names are this source's own.
;;
;; Maintained by hand. MacPlusRomSourceTests check that it assembles byte-identically to the ROM.

.cpu M68000

;; Which of the ROM's revisions to build: 1 (342-0341-A and 342-0342-A), 2 (342-0341-B and 342-0342-A) or 3. The first
;; two reset the SCSI bus each time that they look for its disks, and the third only at the start.
.ifndef REVISION
REVISION = 3
.endif

;; The size of the ROM, which the memory at the top's names depend on.
ROM_BYTES = $020000

;; Whether to build the Macintosh SE's ROM, which has much of this source, as `SeRom.asm` does.
SE_ROM = 0

;; Whether to build the Macintosh SE FDHD's ROM: no, only `SeRom.asm` can.
FDHD_ROM = 0

;; Whether to build the Macintosh Classic's ROM: no, only `SeRom.asm` can.
CLASSIC_ROM = 0

.include "LowMemory.asm"
.include "LowMemory128KRom.asm"
.include "PlusRom.Variables.asm"
.include "PlusRom.Hardware.asm"
.include "PlusRom.Parameters.asm"
.include "PlusRom.DrawingTypes.asm"
.include "PlusRom.ToolboxTypes.asm"
.include "PlusRom.Traps.asm"

.org RomStart

.include "PlusRom.Start.asm"
.include "PlusRom.SelfTest.asm"
.include "PlusRom.Errors.asm"
.include "PlusRom.Debugger.asm"
.include "PlusRom.Interrupts.asm"
.include "PlusRom.Cursor.asm"
.include "PlusRom.Dispatcher.asm"
.include "PlusRom.Devices.asm"
.include "PlusRom.Keyboard.asm"
.include "PlusRom.Events.asm"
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
.include "PlusRom.ScsiStart.asm"
.include "PlusRom.TrapEntries.asm"
.include "PlusRom.PackedTraps.asm"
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
.include "PlusRom.PackRegion.asm"
.include "PlusRom.AddRegionEdges.asm"
.include "PlusRom.ImageCalls.asm"
.include "PlusRom.Stretch.asm"
.include "PlusRom.Pictures.asm"
.include "PlusRom.Playback.asm"
.include "PlusRom.Keeping.asm"
.include "PlusRom.Scaling.asm"
.include "PlusRom.Fonts.asm"
.include "PlusRom.FontSearch.asm"
.include "PlusRom.FontCalls.asm"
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
.include "PlusRom.TextEdit.asm"
.include "PlusRom.Scrap.asm"
.include "PlusRom.Packages.asm"
.include "PlusRom.Scsi.asm"
.include "PlusRom.TimeManager.asm"
.include "PlusRom.RomMap.asm"
.include "PlusRom.Printer.asm"
.include "PlusRom.Sound.asm"
.include "PlusRom.SonyDriver.asm"
.include "PlusRom.SonyDrives.asm"
.include "PlusRom.SonySectors.asm"
.include "PlusRom.SonyWriting.asm"
.include "PlusRom.SonyFormatting.asm"
.include "PlusRom.HardDisk20.asm"
.include "PlusRom.Atp.asm"
.include "PlusRom.Mpp.asm"
.include "PlusRom.AppleTalkLink.asm"
.include "PlusRom.MppOpen.asm"
.include "PlusRom.Names.asm"
.include "PlusRom.Serial.asm"
.include "PlusRom.SerialCalls.asm"
.include "PlusRom.MenuDefinition.asm"
.include "PlusRom.WindowDefinition.asm"
.include "PlusRom.DecimalPackage.asm"
.include "PlusRom.ElementaryPackage.asm"
.include "PlusRom.FloatingPointPackage.asm"
.include "PlusRom.FontAndCursors.asm"
.include "PlusRom.InitScsi.asm"

; retrocore: sdk-image=$400000, $20000
