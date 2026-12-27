; retrocore: style=strict

;; THE ZX SPECTRUM 128'S EDITOR ROM ($0000-$3FFF)
;;
;; ROM 0 of the ZX Spectrum 128 (1986) and, with <MODEL> 2, of Amstrad's +2 (1986): the menu, the screen editor, and
;; what 128 BASIC has beyond 48 BASIC. The machine starts in it. ROM 1 has 48 BASIC and is `Spectrum.asm` with the same
;; <MODEL>. Both are at $0000, and a bit of <BankPort> chooses.
;;
;; This ROM checks and runs the program's lines itself, and calls ROM 1 for most of what 48 BASIC already does: the
;; routine's address is after `RST $28`, and <CallBasicRoutine> goes there by code in the RAM, as the ROM that is
;; running goes away under it. `Basic48.asm` has the names of what it calls.
;;
;; - <Start> tests the RAM and sets up the pages, the channels and the variables. <StartEditor> and <ShowMainMenu>
;;   follow.
;; - The editor has the lines of the program in rows, on the screen and above and below it, and turns what is typed
;;   back into a program's line when the cursor leaves it or ENTER is down. Its variables and buffers are in page 7
;;   (`EditorVariables.asm`).
;; - PLAY, the RAM disk, which is SAVE and the like with a `!`, the RS232 port and SPECTRUM are statements of this ROM.
;;
;; The modules, with the 128's addresses:
;;
;; - `Reset128.asm` ($0000), `CallRestarts.asm` ($0010), `Restarts128.asm` ($0038) and `Startup128.asm` ($00C7): the
;;   start, and the way to ROM 1 and back.
;; - `Commands.asm` ($026B), `Reports128.asm` ($046C), `PrintText.asm` ($057D), `Channels128.asm` ($0589) and
;;   `Errors.asm` ($05AC): what happens to a typed line, and the messages.
;; - `CallSerial.asm` ($05E6), `Serial.asm` ($0641) and `PrintScreen.asm` ($08F0): the RS232 port.
;; - `Play.asm` ($0985), `Files128.asm` ($11EB), `RamDisk.asm` ($1BAD) and `RamDiskFiles.asm` ($1F5F): music, and files
;;   on tape and in the RAM.
;; - `Syntax128.asm` ($16DC), `Interpreter128.asm` ($17AF), `Statements128.asm` ($1967), `MenuItems128.asm` ($1AF1),
;;   `ListStatements.asm` ($1B71), `Statements128More.asm` ($2174) and `DirectExpression.asm` ($21F8): BASIC.
;; - `ScreenRows.asm` ($152F), `EditorStack.asm` ($1F20), `EditorLoop.asm` ($2537), `EditorKeys.asm` ($28F1),
;;   `ReadRows.asm` ($2D54), `EditRows.asm` ($2E41), `RowBuffers.asm` ($30D0), `ProgramText.asm` ($334A),
;;   `Screen128.asm` ($3604), `Renumber.asm` ($3888), `EditScreen.asm` ($3A6D) and `EnterRows.asm` ($3C63): the editor.
;; - `TapeTester.asm` ($3BE9), which the +2 doesn't have, and `OldRows.asm` ($2336), which nothing calls.
;;
;; The names here are ours, and say what each does. The names of the variables in the +2's manual (SPECP2) are under
;; `Also:`.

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
