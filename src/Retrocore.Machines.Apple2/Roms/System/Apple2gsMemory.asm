; retrocore: style=strict
;; The Apple IIgs's Memory Manager, RAM disk and Memory Peeker ($0000-$1BFF of ROM 01's bank $FF)
;;
;; The Toolbox's set that gives out the machine's memory, the disk in RAM that SmartPort uses, and the desk accessory
;; that shows the lists of handles assemble byte-identically from these files, in address order:
;;
;; - Apple2gsMemory/Tools.asm, $0000-$01ED: <MemoryFunctions> and <RamDiskFunctions>, <EnterCall> and <LeaveCall>.
;; - Apple2gsMemory/Start.asm, $01EE-$0506: <BootMemoryManager>, and what stays after a reset.
;; - Apple2gsMemory/Blocks.asm, $0507-$094D: <MakeBlock>, <DiscardBlock> and the other functions for blocks.
;; - Apple2gsMemory/Copies.asm, $094E-$0A37: <CopyMemory> and the other functions that copy.
;; - Apple2gsMemory/Room.asm, $0A38-$0C2D: <FindRoom>, which finds a place for a block.
;; - Apple2gsMemory/Lists.asm, $0C2E-$0EE9: the lists of handles.
;; - Apple2gsMemory/Compaction.asm, $0EEA-$11A3: <MoveBytes>, <CompactRegion> and <PurgeRegion>.
;; - Apple2gsMemory/RamDisk.asm, $11A4-$17FF: <CallRamDisk> and the directories of an empty disk.
;; - Apple2gsMemory/Peeker.asm, $1800-$1BFF: <RunMemoryPeeker>.
;;
;; The *Apple IIGS Toolbox Reference* has the functions, which a program calls through the Toolbox's dispatcher. The
;; names here are Retrocore's; a function's comment starts with the Toolbox's name. A block is a part of memory with an
;; owner, and a handle is what leads to it: the block can move, and its handle does not.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's. ROM 00 has this at $0000-$1BFF of bank $FF too, and ROM 03 at $0000-$1AE6 of bank $FC.
;;
;; Maintained by hand. Apple2gsSourceTests checks that every build assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest test checks.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The Toolbox's functions run in native mode with 16-bit registers.
.a16
.i16

; The Apple IIgs's soft switches, and the tools' memory.
.include "IIeEquates.asm"
.include "MonitorEntries.asm"
.include "Apple2gsMonitor/Equates.asm"
.include "Apple2gsMemory/Equates.asm"

.org $0000

.include "Apple2gsMemory/Tools.asm"
.include "Apple2gsMemory/Start.asm"
.include "Apple2gsMemory/Blocks.asm"
.include "Apple2gsMemory/Copies.asm"
.include "Apple2gsMemory/Room.asm"
.include "Apple2gsMemory/Lists.asm"
.include "Apple2gsMemory/Compaction.asm"
.include "Apple2gsMemory/RamDisk.asm"
.include "Apple2gsMemory/Peeker.asm"
