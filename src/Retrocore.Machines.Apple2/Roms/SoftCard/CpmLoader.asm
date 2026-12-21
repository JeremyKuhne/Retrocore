; retrocore: style=strict
;; SoftCard CP/M 2.20 and 2.20B: the 6502's half of the BIOS ($0A00-$13FF)
;;
;; The code the 6502 runs under Microsoft's CP/M for the Z-80 SoftCard, on track 0, which the boot sector
;; (CpmBootSector.asm) reads into $0A00-$13FF. This file assembles all of it from its parts:
;;
;; - $0A00-$0FFC, which stays: the disk driver. Its lowest layer is DOS 3.3's, so the DOS modules in ../Dos supply it,
;;   with <SOFTCARD> choosing the few places where CP/M's copy differs; CpmRwts.asm has the rest, <Rwts> and what
;;   it needs. The Z80's half (CpmBios.asm) calls it to move the 256-byte sector at $0800.
;; - $1000-$11FF, which runs once: the cold start (CpmColdStart.asm). It finds the SoftCard and the other cards, loads
;;   CP/M and starts the Z80. CP/M's programs then load over it, since $1000 is the Z80's address 0.
;; - $1200-$13FF, which the cold start copies to $0200-$03FF: the I/O Configuration Block (CpmConfiguration.asm).
;;
;; CpmLayout.asm has the addresses the two halves share, and says how each processor sees the memory. Microsoft's source
;; is not published; the code is worked out from the disks, with the manual's names where it gives any (SOFTCARD80) and
;; Apple's for what it took from DOS. docs/conversions/SoftCard.md has the decisions.
;;
;; <VERSION_220B> chooses the version. Maintained by hand; SoftCardSourceTests pin each build by digest.

.cpu Mos6502

; The switches the DOS modules test.

;; 0: the DOS modules give their DOS 3.3 code.
DOS32 = 0

;; 1: the DOS modules leave out their checks of where DOS runs.
MASTER = 1

;; Defined: the DOS modules give the SoftCard CP/M's code where it differs from DOS 3.3's.
SOFTCARD = 1

;; The Apple's address 0, as the 6502 sees it.
LOW_MEMORY = 0

.include "CpmLayout.asm"
.include "../System/IIeEquates.asm"
.include "../System/MonitorEntries.asm"

; The Monitor's routines that MonitorEntries.asm does not export.

;; Inherit: <Monitor:CharacterOut>
;; At $FDED.
;; Also: COUT (A2RM78, A2RM79, IIEROM82, IIETRM85)
CharacterOut = $FDED

;; Inherit: <Monitor:EnterMonitor>
;; At $FF65.
;; Also: MON (A2RM78, A2RM79, IIEROM82, IIETRM85)
EnterMonitor = $FF65

;; Inherit: <Monitor:RestoreRegisters>
;; At $FF3F.
;; Also: RESTORE (A2RM78, A2RM79, IIEROM82, IIETRM85)
RestoreRegisters = $FF3F

;; Inherit: <Monitor:SaveRegisters>
;; At $FF4A.
;; Also: SAVE (A2RM78, A2RM79, IIEROM82, IIETRM85)
SaveRegisters = $FF4A

.org $0A00

; The low-level disk routines, DOS 3.3's, each group starting a page, which keeps their timed loops within one.
.include "CpmDriverEquates.asm"
.include "../Dos/PreNibble.asm"
.include "../Dos/WriteSector.asm"
    .res $0B00 - *, $FF
.include "../Dos/ReadData.asm"
.include "../Dos/ReadAddress.asm"
.include "../Dos/PostNibble.asm"
.include "../Dos/Seek.asm"

.include "CpmRwts.asm"
.include "CpmColdStart.asm"
.include "CpmConfiguration.asm"
.assert * = $1400, "The loader is ten sectors."
