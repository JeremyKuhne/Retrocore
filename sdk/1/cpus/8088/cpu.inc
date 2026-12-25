; retrocore: style=strict
;; The 8088's names, for every target whose CPU is an 8088
;;
;; A project includes it as <cpu.inc>. It names what every 8088 has wherever it is: where it starts when it is reset,
;; its table of interrupt vectors, and the interrupts it makes itself. A program owns one 64K segment, and its labels
;; are offsets in it. These two are addresses outside it: the vectors are reached with 0 in a segment register.

.assert .defined(RC_CPU_8088), "cpu.inc for the 8088 is for targets whose CPU is an 8088."

;; Where the 8088 starts when it is reset, with interrupts disabled: CS is $FFFF and IP is 0.
ResetAddress = $FFFF0

;; The vectors for the 256 interrupt types, four bytes each, an offset and then its segment: type n's is n * 4 bytes on.
InterruptVectors = $0000

; The interrupts the processor makes itself.

;; The type of the interrupt for a `DIV` or `IDIV` whose quotient does not fit.
INT_DIVIDE = 0

;; The type of the interrupt after each instruction while the trap flag is set.
INT_SINGLE_STEP = 1

;; The type of the interrupt for the NMI pin, which the interrupt flag does not mask.
INT_NMI = 2

;; The type of the interrupt for the one-byte `INT3`.
INT_BREAKPOINT = 3

;; The type of the interrupt for an `INTO` with the overflow flag set.
INT_OVERFLOW = 4
