; retrocore: style=strict

;; THE +2A'S AND +3'S SYNTAX ROM: ROM 1 ($0000-$3FFF)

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
