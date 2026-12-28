; retrocore: style=strict

;; THE ZX81'S ROM ($0000-$1FFF)
;;
;; The 8K ROM of the Sinclair ZX81 (1981) and the Timex Sinclair 1000 and 1500: the picture, the keyboard, the tape, the
;; ZX Printer and Sinclair BASIC with decimal numbers, by Nine Tiles for Sinclair Research. This file assembles all of
;; it from the modules below, in the order of their addresses. `Versions.asm` has the ROM's versions.
;;
;; The Z80 makes the picture itself. It runs the screen's text, 32 KB higher than it is, as a program: the ULA gives it
;; a `NOP` for each character and shows the character's dots. A <NEWLINE> is a `HALT`, which waits for <Interrupt> at
;; the line's end. In SLOW, <Nmi> counts the lines of the borders while the program goes on.
;;
;; BASIC checks a line's syntax when it is entered, and puts the value of each number after its digits; when the program
;; runs, the same routines go over the text again, and do what it says. <RUNNING> of <Flags> tells the two apart.
;;
;; - <NewLine> takes a line from <EditLine>. One with a number goes into the program, from <ProgramStart>; one without
;;   runs at once.
;; - <SyntaxOffsets> has each statement's operands and routine.
;; - <Evaluate> works out expressions, by the calculator, which <Restart28> starts: a small language of its own for
;;   numbers of five bytes and for strings, on the stack at <CalculatorStack>.
;; - <LookUpVariable> finds a variable among those from <VariablesStart>.
;; - An error goes to <Restart08>, with its code after the restart. The stack is cut back to <ErrorStack>.
;;
;; The memory from <ProgramStart> to <CalculatorTop> is in one piece: the program, the screen's text, the variables, the
;; line that is typed, the workspace and the calculator's stack. <MakeOneSpace::MakeRoom> and <ClearScreen::Reclaim>
;; move all that is above a place, with the addresses in the variables. The machine's stack grows down from
;; <MemoryEnd>.
;;
;; IY always has the address of <ErrorNumber>, and IX the routine that goes on after a part of the picture.
;;
;; The modules:
;;
;; - `Versions.asm`, `Constants.asm` and `SystemVariables.asm`: the versions, the codes, and BASIC's variables.
;; - `Restarts.asm` ($0000), `Nmi.asm` ($0066), `KeyTables.asm` ($007E) and `Words.asm` ($0111).
;; - `Display.asm` ($01FC): the picture; `Tape.asm` ($02F4): SAVE and LOAD.
;; - `Startup.asm` ($03C3), `Editor.asm` ($0413), `Listing.asm` ($072C) and `DecodeKey.asm` ($07BD).
;; - `Print.asm` ($07DC), `ZxPrinter.asm` ($0851) and `Screen.asm` ($08F5): the printing of characters.
;; - `Memory.asm` ($099B) and `PrintStatement.asm` ($0ACB).
;; - `Syntax.asm` ($0C29), `Interpreter.asm` ($0CBA), `Operands.asm` ($0D16) and `Statements.asm` ($0DAB).
;; - `Expressions.asm` ($0F55), `Variables.asm` ($111C) and `Workspace.asm` ($1488).
;; - `Numbers.asm` ($14D9), `PrintNumber.asm` ($15DB), `Arithmetic.asm` ($16D8), `Calculator.asm` ($1915) and
;;   `Functions.asm` ($1C37).
;; - `Font.asm` ($1E00).
;;
;; The addresses are the third version's. The names here are ours, and say what each does. The old ones, from Logan and
;; O'Hara's book (ZX81ROM), are under `Also:`.

.cpu Z80
.org $0000

.ifndef VERSION
;; The version of the ROM, one of the `VERSION_` numbers of `Versions.asm`: 3, the last ZX81's, if nothing else gives
;; it.
VERSION = 3
.endif

.include "Versions.asm"
.include "Constants.asm"
.include "SystemVariables.asm"
.include "Restarts.asm"
.include "Nmi.asm"
.include "KeyTables.asm"
.include "Words.asm"
.include "Display.asm"
.include "Tape.asm"
.include "Startup.asm"
.include "Editor.asm"
.include "Listing.asm"
.include "DecodeKey.asm"
.include "Print.asm"
.include "ZxPrinter.asm"
.include "Screen.asm"
.include "Memory.asm"
.include "PrintStatement.asm"
.include "Syntax.asm"
.include "Interpreter.asm"
.include "Operands.asm"
.include "Statements.asm"
.include "Expressions.asm"
.include "Variables.asm"
.include "Workspace.asm"
.include "Numbers.asm"
.include "PrintNumber.asm"
.include "Arithmetic.asm"
.include "Calculator.asm"
.include "Functions.asm"
.include "Font.asm"
