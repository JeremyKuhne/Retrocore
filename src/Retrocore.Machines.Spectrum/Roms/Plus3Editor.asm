; retrocore: style=strict

;; THE +2A'S AND +3'S EDITOR ROM: ROM 0 ($0000-$3FFF)
;;
;; ROM 0 of Amstrad's ZX Spectrum +2A and +3 (1987), which have the same four ROMs. The machine starts in it. It has
;; the menu and the screen editor, which are nearly the 128's, and the factory's tests. ROM 1 (`Plus3Syntax.asm`) has
;; +3 BASIC, ROM 2 (`Plus3Dos.asm`) +3DOS, and ROM 3 (`Spectrum.asm`) 48 BASIC. A bit of <BankPort> and one of
;; <PlusPort> choose which one is at $0000.
;;
;; To go from ROM 1 to ROM 2, or back, both bits change, and ROM 0 is there between the two. So it has the same code
;; for that as those two, at the same addresses near its end.
;;
;; - <Start> tests the RAM and sets everything up, and shows the menu.
;; - `RST $28` with an address after it calls 48 BASIC, and the macro of `SyntaxRom.asm` calls ROM 1.
;; - The keys Q, A, Z, P, L, and M together, as the test picture is up, start the factory's tests.
;;
;; The modules:
;;
;; - `ResetPlus3.asm` ($0000), `CallRestarts.asm` ($0010), `StartupPlus3.asm` ($0038), `RestartNmi.asm` ($0066),
;;   `PrintText.asm` ($029E) and `Channels3.asm` ($03B8): the start.
;; - `ScreenRows.asm` ($03FA), `EditorStack.asm` ($05A7), `EditorLoop.asm` ($05E6), `EditorKeys.asm` ($09BC),
;;   `ReadRows.asm` ($0E22), `EditRows.asm` ($0F0F), `RowBuffers.asm` ($119E), `ProgramText.asm` ($1418),
;;   `Screen128.asm` ($16FE), `Renumber.asm` ($1A95), `EditScreen.asm` ($1C7A) and `EnterRows.asm` ($1DF6): the editor,
;;   from the 128's ROM 0.
;; - `DosMessage.asm` ($2187): the questions that +3DOS asks.
;; - `TestPicture3.asm` ($02AA), `FactoryTest.asm` ($21DF), `FactoryPrinter.asm` ($2488), `FactoryRoutines.asm`
;;   ($266F), `FactoryKeyboard.asm` ($274D), `FactoryDevices.asm` ($28F7), `FactoryTexts.asm` ($2D21) and
;;   `FactoryDiskTape.asm` ($34E9): the test picture and the factory's tests.
;; - `HiddenText.asm` ($1766): the names of those who made the machine.
;; - `CallEditorRom.asm` ($3E00), `CallOtherRom.asm` ($3E80), `CallDosRom.asm` ($3F00) and `EditorRomEnd.asm` ($3F63):
;;   the ways between the ROMs.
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
