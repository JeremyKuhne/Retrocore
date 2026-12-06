; retrocore: style=strict
.cpu Mos6502

;; The controller's build the format routine runs on: the 2040's 901466-01.
MODEL = 2040

.include "Controller.Equates.asm"
.include "Dos2040.Equates.asm"

    .org $E000

.include "Dos2040.Tables.asm"
.include "Dos2040.Format.asm"
.include "Dos2040.Startup.asm"
.include "Dos2040.Ieee.asm"
.include "Dos2040.Bam.asm"
.include "Dos2040.Errors.asm"
.include "Dos2040.Files.asm"
.include "Dos2040.Commands.asm"
.include "Dos2040.DiskCommands.asm"

.assert * = $10000, "The DOS ends at the processor's vectors."
