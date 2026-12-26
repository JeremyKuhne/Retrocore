; retrocore: style=strict

;; THE +2A'S AND +3'S SYNTAX ROM: ROM 1 ($0000-$3FFF)
;;
;; ROM 1 of Amstrad's ZX Spectrum +2A and +3 (1987): +3 BASIC, without its editor, which is in ROM 0
;; (`Plus3Editor.asm`). It checks and runs the program's lines, as the 128's ROM 0 does and mostly with the same
;; modules, and adds the statements for disks, the printer port, and a statement COPY for files and for a printer with
;; colors.
;;
;; It calls 48 BASIC in ROM 3 with `RST $28` and the routine's address after it, +3DOS in ROM 2 with the macro of
;; `Dos.asm`, and the editor's ROM with that of `EditorRom.asm`. ROM 0 calls it by addresses that `SyntaxRom.asm` has.
;;
;; - <RunEditedLine> does what a typed line says.
;; - The commands for disks have their buffers in page 7 (`DiskVariables.asm`), with a stack of their own while +3DOS
;;   is at work, as the page is then at $C000.
;;
;; The modules:
;;
;; - `ResetSyntax.asm` ($0000), `CallRestarts.asm` ($0010), `SyntaxInterrupt.asm` ($0038), `RestartNmi.asm` ($0066),
;;   `TimeMotor.asm` ($0074), `CallBasicSyntax.asm` ($00AA), `KeyTables.asm` ($00BC) and `Keyboard.asm` ($0145): the
;;   restarts and the interrupt.
;; - `FormatDisk.asm` ($026C), `EraseMove.asm` ($044A), `Catalog.asm` ($05B8), `FilesPlus3.asm` ($0828),
;;   `CopyStatement.asm` ($21AA), `CopyFiles.asm` ($2BA3), `CatalogTape.asm` ($34C6), `StartDrives.asm` ($2410) and
;;   `DosStack.asm` ($32B6): files and disks.
;; - `Syntax128.asm` ($0EEB), `Interpreter128.asm` ($0FBF), `Statements128.asm` ($115E), `MenuItemsPlus3.asm` ($12E8),
;;   `ListStatements.asm` ($1535), `Statements128More.asm` ($2177), `DirectExpression.asm` ($22D0), `Commands.asm`
;;   ($24F0), `ReportsPlus3.asm` ($2705), `PrintText.asm` ($2ACE), `Errors.asm` ($2ADA) and `EditorStack.asm` ($2B64):
;;   BASIC.
;; - `Play.asm` ($1571): music.
;; - `Serial.asm` ($1DD9), `PrinterPort.asm` ($20A8), `PrintScreen.asm` ($20E2), `CallSerial.asm` ($2B09),
;;   `CopyColors.asm` ($3328) and `PrinterChannel.asm` ($3A00): the printer and the RS232 port.
;; - `HiddenPicture.asm` ($35C4): a picture that the manual doesn't mention.
;; - `SyntaxEntries.asm` ($3A29), `CallOtherRom.asm` ($3E80), `CallDosRom.asm` ($3F00) and `CopyPages.asm` ($3F63): the
;;   ways between the ROMs.
;;
;; The names here are ours, and say what each does. The names of the variables in the +3's manual (SPECP3) are under
;; `Also:`.

.cpu Z80
.org $0000

.ifndef MODEL
;; The machine whose ROM this is, one of the `MODEL_` numbers of `Models.asm`: always 3.
MODEL = 3
.endif
;; Which of the machine's four ROMs this is.
ROM_NUMBER = 1
;; What <BankPort> gets for this ROM: <ROM_LOW> or 0.
THIS_ROM = ROM_LOW

.include "Models.asm"
.include "Constants.asm"
.include "SystemVariables.asm"
.include "Constants128.asm"
.include "SystemVariables128.asm"
.include "Basic128/Basic48.asm"
.include "Plus3/EditorRom.asm"
.include "Plus3/Dos.asm"
.include "Basic128/EditorConstants.asm"
.include "Basic128/EditorVariables.asm"
.include "Plus3/DiskVariables.asm"

.include "Plus3/ResetSyntax.asm"
.include "Basic128/CallRestarts.asm"
.include "Plus3/SyntaxInterrupt.asm"
.include "Plus3/RestartNmi.asm"
.include "Plus3/TimeMotor.asm"
.include "Plus3/CallBasicSyntax.asm"
.include "KeyTables.asm"
.include "Keyboard.asm"
.include "Plus3/FormatDisk.asm"
.include "Plus3/EraseMove.asm"
.include "Plus3/Catalog.asm"
.include "Plus3/FilesPlus3.asm"
.include "Basic128/Syntax128.asm"
.include "Basic128/Interpreter128.asm"
.include "Basic128/Statements128.asm"
.include "Plus3/MenuItemsPlus3.asm"
.include "Basic128/ListStatements.asm"
.include "Basic128/Play.asm"
.include "Basic128/Serial.asm"
.include "Plus3/PrinterPort.asm"
.include "Basic128/PrintScreen.asm"
.include "Basic128/Statements128More.asm"
.include "Basic128/DirectExpression.asm"
.include "Plus3/StartDrives.asm"
.include "Basic128/Commands.asm"
.include "Plus3/ReportsPlus3.asm"
.include "Basic128/PrintText.asm"
.include "Basic128/Errors.asm"
.include "Basic128/CallSerial.asm"
.include "Basic128/EditorStack.asm"
.include "Plus3/CopyFiles.asm"
.include "Plus3/DosStack.asm"
.include "Plus3/CopyColors.asm"
.include "Plus3/CatalogTape.asm"
.include "Plus3/HiddenPicture.asm"
.include "Plus3/PrinterChannel.asm"
.include "Plus3/SyntaxEntries.asm"
.include "Plus3/CallOtherRom.asm"
.include "Plus3/CallDosRom.asm"
.include "Plus3/CopyPages.asm"
