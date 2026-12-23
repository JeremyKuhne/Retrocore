; retrocore: style=strict
;; The Apple IIgs's Scheduler, its system font and its system patches, ROM 03 ($DBDF-$E700 of bank $FC)
;;
;; Tool set 7, the font Shaston 8, and the routines between the Toolbox and GS/OS assemble byte-identically from these
;; files, in address order. ROM 01 has the Scheduler in bank $FF, in Apple2gsFunctions.asm, and the font in bank $FE.
;;
;; - Apple2gsScheduler/Scheduler.asm, $DBDF-$DD1A: <SchedulerFunctions>, <SchAddTask> and <DecrementBusy>.
;; - Apple2gsToolbox/QuickDrawFont.asm, $DD1B-$E5A0: the font Shaston 8, <SystemFontImage>.
;; - Apple2gsScheduler/SystemPatches.asm, $E5A1-$E700: <CheckPatches> and <CallSystemFromStack>.
;;
;; The *Toolbox Reference* has the Scheduler's calls, in volume 2's chapter 19.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; Maintained by hand. Apple2gsToolSetSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 3
.endif
; Only the build the digest test checks.
.assert ROM_VERSION = 3, "ROM_VERSION is 3."
.cpu W65C816

; The calls run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsScheduler/Equates.asm"

.org $DBDF

.include "Apple2gsScheduler/Scheduler.asm"
.include "Apple2gsToolbox/QuickDrawFont.asm"
.include "Apple2gsScheduler/SystemPatches.asm"
