; retrocore: style=strict
;; The TMS 9900's names, for every target whose CPU is a TMS 9900
;;
;; A project includes it as <cpu.inc>. It names what every TMS 9900 has wherever it is: the vectors it switches
;; workspaces through, each a word for the workspace pointer and then one for the program counter. The console's ROM
;; owns the low ones on the TI-99/4A, so a program reads those rather than writes them, and calls the ROM's routines.

.assert .defined(RC_CPU_TMS9900), "cpu.inc for the TMS 9900 is for targets whose CPU is a TMS 9900."

;; The vectors for the 16 interrupt levels, four bytes each: level n's is n * 4 bytes on. Level 0's is RESET's.
InterruptVectors = $0000

;; The vector the TMS 9900 switches through when it is reset, which is interrupt level 0's.
ResetVector = $0000

;; The vectors for `XOP`'s 16 operations, four bytes each: operation n's is n * 4 bytes on.
XopVectors = $0040

;; The vector the TMS 9900 switches through on the LOAD signal, which nothing masks.
LoadVector = $FFFC
