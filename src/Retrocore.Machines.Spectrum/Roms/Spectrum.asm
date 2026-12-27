; retrocore: style=strict

;; THE ZX SPECTRUM'S ROM ($0000-$3FFF)
;;
;; The 16K ROM of the ZX Spectrum of 16K and 48K (1982): the keyboard, the screen, the speaker, the tape, the ZX Printer
;; and Sinclair BASIC, by Nine Tiles for Sinclair Research. This file assembles all of it from the modules below, in the
;; order of their addresses.
;;
;; The BASIC reads a line's characters as they are typed, with a byte for each word. It checks a line's syntax when it
;; is entered, and puts the value of each number after its digits; when the program runs, the same routines go over the
;; text again, and do what it says. <RUNNING> of <Flags> tells the two apart.
;;
;; - <MainLoop> takes a line from <EditText> and has <CheckLine> look at it. A line with a number goes into the program,
;;   from <ProgramStart>; one without runs at once.
;; - <NextStatement> goes from statement to statement. <SyntaxOffsets> has each one's operands and routine.
;; - <Evaluate> works out expressions, by the calculator, which <Restart28> starts: a small language of its own for
;;   numbers of five bytes and for strings, on the stack at <CalculatorStack>.
;; - <LookUpVariable> finds a variable among those from <VariablesStart>.
;; - An error goes to <ReportError>, with its <ErrorCode> after the restart. The stack is cut back to <ErrorStack>.
;;
;; The memory from <ChannelsStart> to <CalculatorTop> is in one piece: the channels, the program, the variables, the
;; line that is typed, the workspace and the calculator's stack. <MakeRoom> and <Reclaim> move all that is above a
;; place, with the addresses in the variables. The machine's stack grows down from <LastRamByte>.
;;
;; IY always has the address of <ErrorNumber>, and the interrupts need it.
;;
;; The modules:
;;
;; - `Constants.asm` and `SystemVariables.asm`: the ports, the codes, and BASIC's variables.
;; - `Restarts.asm` ($0000), `Tokens.asm` ($0095), `Keyboard.asm` ($028E) and `Sound.asm` ($03B5).
;; - `Tape.asm` ($04C2): the tape's signals; `Files.asm` ($0605): SAVE, LOAD, VERIFY and MERGE.
;; - `Print.asm` ($09F4), `Screen.asm` ($0D4D) and `ZxPrinter.asm` ($0EAC): the printing of characters.
;; - `Editor.asm` ($0F2C), `Startup.asm` ($11B7) and `MainLoop.asm` ($12A2).
;; - `Channels.asm` ($15D4), `Memory.asm` ($1652), `Streams.asm` ($16E5), `Listing.asm` ($1795) and `Lines.asm` ($196E).
;; - `Syntax.asm` ($1A48), `Interpreter.asm` ($1B17), `Operands.asm` ($1C01) and `Statements.asm` ($1CEE).
;; - `PrintInput.asm` ($1FC9), `Colors.asm` ($21E1) and `Graphics.asm` ($22AA).
;; - `Expressions.asm` ($24FB) and `Variables.asm` ($28B2).
;; - `Numbers.asm` ($2C9B), `PrintNumber.asm` ($2DE3), `Arithmetic.asm` ($2F9B), `Calculator.asm` ($32C5) and
;;   `Functions.asm` ($36A0).
;; - `Font.asm` ($3D00).
;;
;; The names here are ours, and say what each does. The old ones, from Logan and O'Hara's book (SPECROM), are under
;; `Also:`.

.cpu Z80
.org $0000

.ifndef MODEL
;; The machine whose ROM this is, one of the `MODEL_` numbers of `Models.asm`: 0, the 16K and 48K's, if nothing else
;; gives it.
MODEL = 0
.endif

.include "Models.asm"
.include "Constants.asm"
.include "SystemVariables.asm"
.if MODEL != MODEL_48K
.include "Constants128.asm"
.include "SystemVariables128.asm"
.endif
.include "Restarts.asm"
.include "Tokens.asm"
.include "KeyTables.asm"
.include "Keyboard.asm"
.include "Sound.asm"
.include "Tape.asm"
.include "Files.asm"
.include "Print.asm"
.include "Screen.asm"
.include "ZxPrinter.asm"
.include "Editor.asm"
.include "Startup.asm"
.include "MainLoop.asm"
.include "Channels.asm"
.include "Memory.asm"
.include "Streams.asm"
.include "Listing.asm"
.include "Lines.asm"
.include "Syntax.asm"
.include "Interpreter.asm"
.include "Operands.asm"
.include "Statements.asm"
.include "PrintInput.asm"
.include "Colors.asm"
.include "Graphics.asm"
.include "Expressions.asm"
.include "Variables.asm"
.include "Numbers.asm"
.include "PrintNumber.asm"
.include "Arithmetic.asm"
.include "Calculator.asm"
.include "Functions.asm"
.include "Additions.asm"
.include "Font.asm"
