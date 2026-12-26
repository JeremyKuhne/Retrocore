; retrocore: style=strict

;; THE +2A'S AND +3'S EDITOR ROM: ROM 0 ($0000-$3FFF)

.cpu Z80
.org $0000

.ifndef MODEL
;; The machine whose ROM this is, one of the `MODEL_` numbers of `Models.asm`: always 3.
MODEL = 3
.endif
;; Which of the machine's four ROMs this is.
ROM_NUMBER = 0
;; What <BankPort> gets for this ROM: <ROM_LOW> or 0.
THIS_ROM = 0

.include "Models.asm"
.include "Constants.asm"
.include "SystemVariables.asm"
.include "Constants128.asm"
.include "SystemVariables128.asm"
.include "Basic128/Basic48.asm"
.include "Plus3/SyntaxRom.asm"
.include "Basic128/EditorConstants.asm"
.include "Basic128/EditorVariables.asm"
.include "Plus3/FactoryConstants.asm"

.include "Plus3/ResetPlus3.asm"
.include "Basic128/CallRestarts.asm"
.include "Plus3/StartupPlus3.asm"
.include "Basic128/PrintText.asm"
.include "Plus3/TestPicture3.asm"
.include "Plus3/Channels3.asm"

; The editor, as the 128 has it.
.include "Basic128/ScreenRows.asm"
.include "Basic128/EditorStack.asm"
.include "Basic128/EditorLoop.asm"
.include "Basic128/EditorKeys.asm"
.include "Basic128/ReadRows.asm"
.include "Basic128/EditRows.asm"
.include "Basic128/RowBuffers.asm"
.include "Basic128/ProgramText.asm"
.include "Basic128/Screen128.asm"
.include "Basic128/Renumber.asm"
.include "Basic128/EditScreen.asm"
.include "Basic128/EnterRows.asm"

.include "Plus3/DosMessage.asm"
.include "Plus3/FactoryTest.asm"
.include "Plus3/FactoryPrinter.asm"
.include "Plus3/FactoryRoutines.asm"
.include "Plus3/FactoryKeyboard.asm"
.include "Plus3/FactoryDevices.asm"
.include "Plus3/FactoryTexts.asm"
.include "Plus3/FactoryDiskTape.asm"

; The names again, which are in the ROM twice.
.scope NamesAgain
.include "Plus3/HiddenText.asm"
.endscope
    .res $3E00 - *                      ; not used

.include "Plus3/CallEditorRom.asm"
.include "Plus3/CallOtherRom.asm"
.include "Plus3/CallDosRom.asm"
.include "Plus3/EditorRomEnd.asm"
