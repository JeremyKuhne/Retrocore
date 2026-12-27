; retrocore: style=strict
;; MACINTOSH 64K ROM ($400000-$40FFFF)
;;
;; The first Macintosh's ROM, or with <MODEL> the first ROM of the Macintosh 128K itself. It holds the Macintosh's
;; Operating System and Toolbox. A program calls their routines with trap words (<Trap>), which the 68000 has no
;; instructions for, and the ROM's dispatcher finds each routine in the table that <StartSystem> makes in low memory.
;;
;; The modules are in the ROM's order: starting, the Operating System's managers, the packed trap table, and the
;; Toolbox's managers. The files that both ROMs have, for low memory, the hardware, records and trap words, are the
;; Macintosh Plus's, whose ROM grew out of this one: PlusRom.asm has twice the size, the hierarchical file system, SCSI
;; and AppleTalk, and has drivers, packages and definition procedures that here come from the System file on a disk.
;;
;; *Inside Macintosh* gives the names of the traps and of most of low memory, and what they do. No listing of the ROM is
;; at hand, so the other names are this source's own.
;;
;; Maintained by hand. Mac64KRomSourceTests check that it assembles byte-identically to both ROMs.

.cpu M68000

;; Which Macintosh's ROM to build: 128 for the Macintosh 128K's (342-0220-A and 342-0221-A), or 512 for the Macintosh
;; 512K's (342-0220-B and 342-0221-B), which differ in their checksums, in how the disk's driver looks for track 0,
;; and in the interrupt mask while the clock chip is talked to.
.ifndef MODEL
MODEL = 512
.endif

;; The size of the ROM, which the memory at the top's names depend on.
ROM_BYTES = $010000

;; Whether to build the Macintosh SE's ROM, for the files that all the ROMs have.
SE_ROM = 0

.include "LowMemory.asm"
.include "PlusRom.Variables.asm"
.include "PlusRom.Hardware.asm"
.include "PlusRom.Parameters.asm"
.include "PlusRom.DrawingTypes.asm"
.include "PlusRom.ToolboxTypes.asm"
.include "PlusRom.Traps.asm"
.include "Rom64K.Variables.asm"

.org RomStart

.include "Rom64K.Start.asm"
.include "Rom64K.SelfTest.asm"
.include "Rom64K.Errors.asm"
.include "Rom64K.Interrupts.asm"
.include "Rom64K.Cursor.asm"
.include "Rom64K.Dispatcher.asm"
.include "Rom64K.Devices.asm"
.include "Rom64K.Keyboard.asm"
.include "Rom64K.SonyDriver.asm"
.include "Rom64K.SonyDrives.asm"
.include "Rom64K.SonySectors.asm"
.include "Rom64K.Serial.asm"
.include "Rom64K.SerialCalls.asm"
.include "Rom64K.Memory.asm"
.include "Rom64K.BlockMove.asm"
.include "Rom64K.Sound.asm"
.include "Rom64K.Events.asm"
.include "Rom64K.FileQueue.asm"
.include "Rom64K.Volumes.asm"
.include "Rom64K.Files.asm"
.include "Rom64K.FileData.asm"
.include "Rom64K.Space.asm"
.include "Rom64K.Segments.asm"
.include "Rom64K.Utilities.asm"
.include "Rom64K.PackedTraps.asm"
.include "Rom64K.Quickdraw.asm"
.include "Rom64K.Text.asm"
.include "Rom64K.Lines.asm"
.include "Rom64K.Rectangles.asm"
.include "Rom64K.Images.asm"
.include "Rom64K.Curves.asm"
.include "Rom64K.Angles.asm"
.include "Rom64K.Polygons.asm"
.include "Rom64K.Regions.asm"
.include "Rom64K.RegionEdges.asm"
.include "Rom64K.ImageCalls.asm"
.include "Rom64K.Stretch.asm"
.include "Rom64K.Pictures.asm"
.include "Rom64K.Playback.asm"
.include "Rom64K.Keeping.asm"
.include "Rom64K.Scaling.asm"
.include "Rom64K.Fonts.asm"
.include "Rom64K.FontSearch.asm"
.include "Rom64K.FontCalls.asm"
.include "Rom64K.ToolEvents.asm"
.include "Rom64K.Windows.asm"
.include "Rom64K.Menus.asm"
.include "Rom64K.Controls.asm"
.include "Rom64K.Resources.asm"
.include "Rom64K.Dialogs.asm"
.include "Rom64K.HandleCalls.asm"
.include "Rom64K.Desk.asm"
.include "Rom64K.TextEdit.asm"
.include "Rom64K.Packages.asm"

; retrocore: sdk-image=$400000, $10000
