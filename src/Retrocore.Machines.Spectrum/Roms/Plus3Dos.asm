; retrocore: style=strict

;; THE +2A'S AND +3'S DISK ROM: ROM 2 ($0000-$3FFF)

.cpu Z80
.org $0000

.ifndef MODEL
;; The machine whose ROM this is, one of the `MODEL_` numbers of `Models.asm`: always 3.
MODEL = 3
.endif
;; Which of the machine's four ROMs this is.
ROM_NUMBER = 2
;; What <BankPort> gets for this ROM: <ROM_LOW> or 0.
THIS_ROM = 0

.include "Models.asm"
.include "Constants.asm"
.include "SystemVariables.asm"
.include "Constants128.asm"
.include "SystemVariables128.asm"
.include "Basic128/Basic48.asm"
.include "Basic128/EditorConstants.asm"
.include "Plus3/EditorRom.asm"
.include "Plus3/Dos.asm"
.include "Plus3/DosErrors.asm"
.include "Plus3Dos/DosConstants.asm"
.include "Plus3Dos/DosVariables.asm"

.include "Plus3Dos/DosRestarts.asm"
.include "Plus3/TimeMotor.asm"
.include "Plus3Dos/JumpTable.asm"
.include "Plus3Dos/DosMemory.asm"
.include "Plus3Dos/DosMessages.asm"
.include "Plus3Dos/DosArithmetic.asm"
.include "Plus3Dos/OpenFiles.asm"
.include "Plus3Dos/FileHeaders.asm"
.include "Plus3Dos/FileChanges.asm"
.include "Plus3Dos/DosCatalog.asm"
.include "Plus3Dos/FileNames.asm"
.include "Plus3Dos/Directory.asm"
.include "Plus3Dos/DirectoryBlocks.asm"
.include "Plus3Dos/FilePositions.asm"
.include "Plus3Dos/ReadWriteFiles.asm"
.include "Plus3Dos/FileRecords.asm"
.include "Plus3Dos/SectorCache.asm"
.include "Plus3Dos/Drives.asm"
.include "Plus3Dos/DriveMemory.asm"
.include "Plus3Dos/SectorCommands.asm"
.include "Plus3Dos/DiskFormats.asm"
.include "Plus3Dos/DiskDriver.asm"
    .res $229E - *                      ; not used

.include "KeyTables.asm"
.include "Keyboard.asm"
.include "Plus3Dos/AskAboutDisks.asm"

; The factory's test, which runs at $6000.
.logicalorg $6000
.include "Plus3Dos/FactoryDiskTest.asm"
.logicalorg
    .res $3E00 - *                      ; not used

.include "Plus3/CallEditorRom.asm"
    .res $3F00 - *                      ; not used
.include "Plus3/CallDosRom.asm"
    .res $3FFF - *, $FF                 ; not used
    .byte $66                           ; makes the sum of the ROM's bytes 0
