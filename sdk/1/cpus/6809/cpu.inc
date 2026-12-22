; retrocore: style=strict
;; The 6809's names, for every target whose CPU is a 6809 or a 6309
;;
;; A project includes it as <cpu.inc>. It names what every 6809 has wherever it is: the vectors it reads at the top
;; of memory. The ROM owns them on the Color Computer, which points the interrupts through jumps in RAM at $0100, so a
;; program reads the vectors rather than writes them. A 6309 target defines RC_CPU_6309 as well as RC_CPU_6809, so
;; `.if .defined(RC_CPU_6309)` chooses code that needs the 6309's instructions.

.assert .defined(RC_CPU_6809), "cpu.inc for the 6809 is for targets whose CPU runs 6809 code."

.if .defined(RC_CPU_6309)
;; The vector the 6309 jumps through when it traps an undefined instruction or a division by zero. The 6809 reserves it.
TrapVector = $FFF0
.endif

;; The vector the 6809 jumps through for SWI3.
Swi3Vector = $FFF2

;; The vector the 6809 jumps through for SWI2.
Swi2Vector = $FFF4

;; The vector the 6809 jumps through on a fast interrupt request.
FirqVector = $FFF6

;; The vector the 6809 jumps through on an interrupt request.
IrqVector = $FFF8

;; The vector the 6809 jumps through for SWI.
SwiVector = $FFFA

;; The vector the 6809 jumps through on a non-maskable interrupt.
NmiVector = $FFFC

;; The vector the 6809 jumps through when it is reset.
ResetVector = $FFFE
