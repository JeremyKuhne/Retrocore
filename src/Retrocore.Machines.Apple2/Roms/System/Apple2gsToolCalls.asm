; retrocore: style=strict
;; The Apple IIgs's tool calls at the end of bank $FC, ROM 03 ($FAEB-$FF81)
;;
;; The function table of QuickDraw II, and the Miscellaneous Tools' calls for resources that are code and for the state
;; of the interrupts, assemble byte-identically from these files, in address order. The functions of the table are in
;; bank $FE, in Apple2gsToolbox.asm.
;;
;; - Apple2gsToolCalls/QuickDrawTable.asm, $FAEB-$FE52: <QuickDrawFunctions>.
;; - Apple2gsToolCalls/CodeResources.asm, $FE53-$FF2E: <GetCodeResConverter> and <ConvertCodeResource>.
;; - Apple2gsToolCalls/Interrupts.asm, $FF2F-$FF81: <GetInterruptState> and <SetInterruptState>.
;;
;; The *Toolbox Reference* has the calls, in volume 2's chapter 16 and volume 3's chapters 39 and 45.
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

.include "Apple2gsToolCalls/Equates.asm"

.org $FAEB

.include "Apple2gsToolCalls/QuickDrawTable.asm"
.include "Apple2gsToolCalls/CodeResources.asm"
.include "Apple2gsToolCalls/Interrupts.asm"
