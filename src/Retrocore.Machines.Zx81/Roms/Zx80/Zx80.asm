; retrocore: style=strict

;; THE ZX80'S ROM ($0000-$0FFF)
;;
;; The 4K ROM of the Sinclair ZX80 (1980): the picture, the keyboard, the tape and Sinclair BASIC with whole numbers, by
;; Nine Tiles for Sinclair. This file assembles all of it from the modules below, in the order of their
;; addresses.
;;
;; The Z80 makes the picture itself. It runs the screen's text, 32 KB higher than it is, as a program: the hardware
;; gives it a `NOP` for each character and shows the character's dots. A <NEWLINE> is a `HALT`, which waits for
;; <Interrupt> at the line's end. No program can run beside that, so the screen has a picture only while BASIC waits for
;; a key.
;;
;; BASIC checks a line's syntax after each key, and when the program runs, the same routines go over the text again, and
;; do what it says. <RUNNING> of <Flags> tells the two apart.
;;
;; - <NewLineKey> takes a line from <EditLine>. One with a number goes into the program, from <ProgramStart>; one
;;   without runs at once.
;; - <SyntaxOffsets> has each statement's operands and routine.
;; - <Evaluate> works out expressions, on the machine's stack. Numbers are words, and strings the address of a text.
;; - <FindVariable> finds a variable among those from <VariablesStart>, and <Assign> makes one.
;; - An error goes to <Restart08>, which only keeps its code, after the restart. The routines go on until the statement
;;   ends.
;;
;; The memory from <ProgramStart> to <DisplayEnd> is in one piece: the program, the variables, the line that is typed
;; with the workspace, and the screen's text. <MakeRoom> and <Reclaim> move all that is above a place, with the
;; addresses in the variables. The machine's stack grows down from the end of RAM.
;;
;; IY always has the address of <ErrorNumber>.
;;
;; The modules:
;;
;; - `Constants.asm` and `SystemVariables.asm`: the codes, and BASIC's variables.
;; - `Restarts.asm` ($0000), `KeyTables.asm` ($006C) and `Words.asm` ($00BA).
;; - `Display.asm` ($013C): the picture and the keyboard; `Tape.asm` ($01B6): SAVE and LOAD.
;; - `Startup.asm` ($0256), `Editor.asm` ($0283), `RunProgram.asm` ($0408) and `Listing.asm` ($04F7).
;; - `Print.asm` ($0546), `Memory.asm` ($05C2), `Numbers.asm` ($0679) and `PrintStatement.asm` ($06E0).
;; - `Syntax.asm` ($0752), `Interpreter.asm` ($07BE), `Operands.asm` ($0836) and `Statements.asm` ($08B9).
;; - `Expressions.asm` ($09E1), `Variables.asm` ($0AAD), `Functions.asm` ($0BC0), `Assign.asm` ($0C3D) and
;;   `Operators.asm` ($0D1F).
;; - `Font.asm` ($0E00).
;;
;; The names here are ours, and say what each does; most of what the ZX81's ROM has too has the same name there. The
;; few that the ZX80's manual (ZX80MAN) gives are under `Also:`.

.cpu Z80
.org $0000

.include "Constants.asm"
.include "SystemVariables.asm"
.include "Restarts.asm"
.include "KeyTables.asm"
.include "Words.asm"
.include "Display.asm"
.include "Tape.asm"
.include "Startup.asm"
.include "Editor.asm"
.include "RunProgram.asm"
.include "Listing.asm"
.include "Print.asm"
.include "Memory.asm"
.include "Numbers.asm"
.include "PrintStatement.asm"
.include "Syntax.asm"
.include "Interpreter.asm"
.include "Operands.asm"
.include "Statements.asm"
.include "Expressions.asm"
.include "Variables.asm"
.include "Functions.asm"
.include "Assign.asm"
.include "Operators.asm"
.include "Font.asm"
