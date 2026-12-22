; retrocore: style=strict
;; THE 850 INTERFACE MODULE'S HANDLER, TWICE
;;
;; The handler for R1: to R4:, Interface850/Handler.asm, which has to run wherever memory is free. It is assembled at
;; two addresses, one copy after the other, so the emulator finds the addresses in it: they are the words that differ,
;; by the size of a copy.

.rom Retrocore.Machines.Atari.SerialHandler, $1000, $1000
.cpu Mos6502
.export First, Second, End

.include "OsEquates.asm"
.include "OsEntries.asm"
.include "Interface850/Equates.asm"

;; The first copy.
First:
.scope FirstCopy
.include "Interface850/Handler.asm"
.endscope

;; The second copy.
Second:
.scope SecondCopy
.include "Interface850/Handler.asm"
.endscope

;; The end of the second copy.
End:

.assert End - Second = Second - First, "The copies are the same size."
.assert <(Second - First) != 0, "Every address differs in its low byte."
