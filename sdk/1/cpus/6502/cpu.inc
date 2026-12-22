; retrocore: style=strict
;; The 6502 family's names, for every target whose CPU is a 6502, a 65C02 or a 65C816
;;
;; A project includes it as <cpu.inc>. It names what every 6502 has wherever it is: the stack's page and the vectors
;; the CPU reads at the top of memory. The ROM owns the vectors on most machines, so a program reads them rather than
;; writes them. A 65C02 target defines RC_CPU_65C02 as well as RC_CPU_6502, so `.if .defined(RC_CPU_65C02)` chooses
;; code that needs the CMOS instructions. A 65C816 target defines RC_CPU_W65C816 too, and has that CPU's
;; own vectors as well.

.assert .defined(RC_CPU_6502), "cpu.inc for the 6502 is for targets whose CPU runs 6502 code."

;; The stack's page, from $0100 to $01FF; S indexes it, from $FF down. A 65C816's stack in native mode can be anywhere
;; in bank $00.
Stack = $0100

;; The vector the CPU jumps through on a non-maskable interrupt.
NmiVector = $FFFA

;; The vector the CPU jumps through when it is reset.
ResetVector = $FFFC

;; The vector the CPU jumps through on an interrupt request or a BRK.
IrqVector = $FFFE

.if .defined(RC_CPU_W65C816)

;; The vector the 65C816 jumps through on a COP in native mode.
NativeCopVector = $FFE4

;; The vector the 65C816 jumps through on a BRK in native mode, where it has one of its own.
NativeBreakVector = $FFE6

;; The vector the 65C816 jumps through when a memory access is aborted in native mode.
NativeAbortVector = $FFE8

;; The vector the 65C816 jumps through on a non-maskable interrupt in native mode.
NativeNmiVector = $FFEA

;; The vector the 65C816 jumps through on an interrupt request in native mode.
NativeIrqVector = $FFEE

;; The vector the 65C816 jumps through on a COP in emulation mode.
CopVector = $FFF4

;; The vector the 65C816 jumps through when a memory access is aborted in emulation mode.
AbortVector = $FFF8

.endif
