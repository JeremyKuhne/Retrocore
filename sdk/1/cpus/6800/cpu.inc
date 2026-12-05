; retrocore: style=strict
;; The 6800's names, for every target whose CPU is a 6800
;;
;; A project includes it as <cpu.inc>. It names the vectors the CPU reads at the top of memory. A ROM normally owns
;; the vectors, so a program reads them rather than writes them.

.assert .defined(RC_CPU_6800), "cpu.inc for the 6800 is for targets whose CPU is a 6800."

;; The vector the 6800 jumps through on an interrupt request.
IrqVector = $FFF8

;; The vector the 6800 jumps through for SWI.
SwiVector = $FFFA

;; The vector the 6800 jumps through on a non-maskable interrupt.
NmiVector = $FFFC

;; The vector the 6800 jumps through when it is reset.
ResetVector = $FFFE
