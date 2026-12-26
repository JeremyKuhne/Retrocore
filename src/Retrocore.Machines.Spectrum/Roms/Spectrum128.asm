; retrocore: style=strict

;; THE ZX SPECTRUM 128'S EDITOR ROM ($0000-$3FFF)

.cpu Z80
.org $0000

.ifndef MODEL
;; The machine whose ROM this is, one of the `MODEL_` numbers of `Models.asm`: 1, the Spectrum 128's, if nothing else
;; gives it, or 2, the +2's.
MODEL = 1
.endif

;; What <BankPort> gets for this ROM: <ROM_LOW> or 0.
THIS_ROM = 0

.include "Models.asm"
.include "Constants.asm"
.include "SystemVariables.asm"
.include "Constants128.asm"
.include "SystemVariables128.asm"
.include "Basic128/Basic48.asm"
.include "Basic128/EditorConstants.asm"
.include "Basic128/EditorVariables.asm"
.include "Basic128/Reset128.asm"
.include "Basic128/CallRestarts.asm"
.include "Basic128/Restarts128.asm"
.include "Basic128/Startup128.asm"
.include "Basic128/Commands.asm"
.include "Basic128/Reports128.asm"
.include "Basic128/PrintText.asm"
.include "Basic128/Channels128.asm"
.include "Basic128/Errors.asm"
.include "Basic128/CallSerial.asm"
.include "Basic128/Serial.asm"
.include "Basic128/PrintScreen.asm"
.include "Basic128/Play.asm"
.include "Basic128/Files128.asm"
.include "Basic128/ScreenRows.asm"
.include "Basic128/Syntax128.asm"
.include "Basic128/Interpreter128.asm"
.include "Basic128/Statements128.asm"
.include "Basic128/MenuItems128.asm"
.include "Basic128/ListStatements.asm"
.include "Basic128/RamDisk.asm"
.include "Basic128/EditorStack.asm"
.include "Basic128/RamDiskFiles.asm"
.include "Basic128/Statements128More.asm"
.include "Basic128/DirectExpression.asm"
.include "Basic128/OldRows.asm"
.include "Basic128/EditorLoop.asm"
.include "Basic128/EditorKeys.asm"
.include "Basic128/ReadRows.asm"
.include "Basic128/EditRows.asm"
.include "Basic128/RowBuffers.asm"
.include "Basic128/ProgramText.asm"
.include "Basic128/Screen128.asm"
.include "Basic128/Renumber.asm"
.include "Basic128/EditScreen.asm"
.if MODEL != MODEL_PLUS2
.include "Basic128/TapeTester.asm"
.endif
.include "Basic128/EnterRows.asm"
