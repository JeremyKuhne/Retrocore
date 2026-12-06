; retrocore: style=strict
;; TODO

.cpu Mos6502

.ifndef REVISION
;; TODO DOS 2.0's revision: 1 for 901468-11 to -13, 2 for -14 to -16.
REVISION = 2
.endif

.assert REVISION = 1 || REVISION = 2, "REVISION is 1 or 2."

.include "Controller4040.Equates.asm"
.include "Dos4040.Equates.asm"

    .org $D000

.include "Dos4040.Format.asm"
.include "Dos4040.Startup.asm"
.include "Dos4040.Ieee.asm"
.include "Dos4040.Bam.asm"
.include "Dos4040.Errors.asm"
.include "Dos4040.Commands.asm"
.include "Dos4040.Files.asm"
.include "Dos4040.Relative.asm"
.include "Dos4040.Vectors.asm"

