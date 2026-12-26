; retrocore: style=strict

;; THE +2A'S AND +3'S DISK ROM: ROM 2 ($0000-$3FFF)
;;
;; ROM 2 of Amstrad's ZX Spectrum +2A and +3 (1987): +3DOS, which has the files on the disks of drives A and B and on
;; drive M in the RAM. The disks are in the format of CP/M, as those of Amstrad's PCW and CPC. A +2A has it too, and
;; drive M.
;;
;; Programs and +3 BASIC call it at the addresses from $0100, where a jump for each routine is (`JumpTable.asm`). While
;; it runs, page 7 is at $C000, and the stack has to be below that page. Carry says how a call went: clear, A is the
;; error.
;;
;; - <InitializeDos> sets it up. <OpenFile> opens a file, by one of its numbers from 0 to 15, and gives it a
;;   <FileBlock>.
;; - A file is read and written in records of 128 bytes, through a cache of sectors in the pages of the RAM
;;   (`SectorCache.asm`).
;; - Each drive has a <DriveBlock>, with its disk's form and the routines for its sectors. Those of A and B go to the
;;   controller (`DiskDriver.asm`), and drive M's to the RAM (`DriveMemory.asm`).
;; - When a disk has an error that the user can do something about, ROM 0 asks what to do (`AskAboutDisks.asm`).
;;
;; The modules:
;;
;; - `DosRestarts.asm` ($0000), `TimeMotor.asm` ($0068) and `JumpTable.asm` ($009E): the restarts, the interrupt and
;;   the entries.
;; - `DosMemory.asm` ($019F), `DosMessages.asm` ($02E8) and `DosArithmetic.asm` ($04D9): the start, the copying between
;;   pages, and the messages.
;; - `OpenFiles.asm` ($0500), `FileHeaders.asm` ($078D), `FileChanges.asm` ($08C3), `DosCatalog.asm` ($0A19),
;;   `FileNames.asm` ($0ADF), `FilePositions.asm` ($1070), `ReadWriteFiles.asm` ($10EA) and `FileRecords.asm` ($132A):
;;   files.
;; - `Directory.asm` ($0C20) and `DirectoryBlocks.asm` ($0E7D): the disk's directory and its free blocks.
;; - `SectorCache.asm` ($1530), `Drives.asm` ($17D0), `DriveMemory.asm` ($1A48), `SectorCommands.asm` ($1B30),
;;   `DiskFormats.asm` ($1C58) and `DiskDriver.asm` ($1E7C): sectors, drives and the disk controller.
;; - `KeyTables.asm` ($229E), `Keyboard.asm` ($2327) and `AskAboutDisks.asm` ($244E): the questions to the user.
;; - `FactoryDiskTest.asm` ($6000): the factory's test of the drive, which runs at $6000 when ROM 0 has copied it
;;   there.
;; - `CallEditorRom.asm` ($3E00) and `CallDosRom.asm` ($3F00): the ways between the ROMs.
;;
;; The names here are ours, and say what each does. Those of the +3's manual (SPECP3) for the calls are under `Also:`.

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
