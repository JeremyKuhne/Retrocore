; retrocore: style=strict

;; THE MSX'S BIOS AND BASIC ($0000-$7FFF)
;;
;; The 32K ROM of the Spectravideo SVI-728 (1984), an MSX: the BIOS, which every MSX has at the same entries, and
;; Microsoft's MSX BASIC 1.0. This file assembles all of it from the modules below, in the order of their addresses.
;;
;; `MODEL` chooses the computer. The ROM of the Yamaha CX5MU, for NTSC, differs only in the keypad's keys that it knows.
;; The CX5M's, for PAL, also has a British keyboard, the pound for the dollar in `PRINT USING`, and 50 interrupts a
;; second.
;;
;; A program calls the BIOS through the table at the bottom of memory (<Bios::CheckRam> and what follows it), whose
;; addresses are the same on all MSX computers. The BIOS's and BASIC's variables are at the top of RAM, and so are the
;; hooks, five bytes each, which a cartridge or a disk's ROM changes to take a call over.
;;
;; BASIC is Microsoft's BASIC of the time with statements for the MSX's screen, sound, sprites and events:
;;
;; - A typed line becomes tokens, its numbers in the forms they are worked with (<Tokenize>). With a line number it goes
;;   into the program, from <ProgramStart>; without one it runs at once.
;; - <NextStatement> runs a statement at a time, and <ExecuteStatement> finds each one's routine in <StatementTable>.
;;   <EvaluateExpression> works out expressions, and finds functions in <FunctionTable>.
;; - Numbers are integers, or decimal with 6 or 14 digits, in the <Accumulator>, with their type in <ValueType>.
;;   Variables follow the program at <VariablesStart>, arrays at <ArraysStart>, and strings grow down from <MemoryTop>.
;; - An error's code goes to <ReportError>, which shows its message or goes to the line of ON ERROR GOTO.
;;
;; The modules:
;;
;; - `Constants.asm`, `WorkArea.asm` and `Basic/Tokens.asm`: the ports, the variables and hooks, and BASIC's codes.
;; - `Bios/Entries.asm` ($0000-$01B5) and `Slots.asm`: the table of entries, and calls from one slot to another.
;; - `Bios/Start.asm` ($02D7): the start of the computer.
;; - `Bios/Screen.asm` ($050E), `Printer.asm`, `Console.asm` ($088E): the screen's modes, and its text.
;; - `Bios/Interrupt.asm` ($0C3C), `Keyboard.asm`, `Sound.asm`, `Joystick.asm` and `Services.asm`.
;; - `Bios/Graphics.asm` ($1510), `Tape.asm` ($19DD), `Output.asm`, `Font.asm` ($1BBF) and `Editor.asm` ($23BF).
;; - `Basic/Math.asm` ($268C), `Convert.asm` ($2F8A) and `Numbers.asm` ($3299): the math package.
;; - `Basic/Tables.asm` ($392E), `Interpreter.asm` ($3FE2), `Statements.asm` ($4601), `Evaluator.asm` ($4C62) and
;; `List.asm`
;;   ($5284): the core of BASIC.
;; - `Basic/Expansion.asm` ($55A7), `Macros.asm`, `Drawing.asm` ($579C), `Variables.asm` ($5E9A), `PrintUsing.asm`,
;; `Program.asm`
;;   ($6250) and `Strings.asm` ($65C8).
;; - `Basic/Files.asm` ($6A0E), `Devices.asm` ($6F15), `Music.asm` ($73CA), `Events.asm` ($7758), `Hardware.asm` ($7900)
;; and
;;   `Start.asm` ($7C76), which starts BASIC.
;;
;; The names of the BIOS's entries, the variables and the hooks are in the MSX Technical Data Book (MSXTDB) and the MSX2
;; Technical Handbook (MSX2TH), and those of many routines of BASIC in GW-BASIC (GWBAS). The names here are ours, and
;; say what each does; the old ones are under `Also:`.

.ifndef MODEL
MODEL = 0
.endif

.cpu Z80
.org $0000

.include "Constants.asm"
.assert MODEL >= MODEL_SVI728 && MODEL <= MODEL_CX5M, "MODEL is 0, 1 or 2, for the MODEL_ names."
.include "WorkArea.asm"
.include "Basic/Tokens.asm"
.include "Bios/Entries.asm"
.include "Bios/Slots.asm"
.include "Bios/Start.asm"
.include "Bios/Screen.asm"
.include "Bios/Printer.asm"
.include "Bios/Console.asm"
.include "Bios/Interrupt.asm"
.include "Bios/Keyboard.asm"
.include "Bios/Sound.asm"
.include "Bios/Joystick.asm"
.include "Bios/Services.asm"
.include "Bios/Graphics.asm"
.include "Bios/Tape.asm"
.include "Bios/Output.asm"
.include "Bios/Font.asm"
.include "Bios/Editor.asm"
.include "Basic/Math.asm"
.include "Basic/Convert.asm"
.include "Basic/Numbers.asm"
.include "Basic/Tables.asm"
.include "Basic/Interpreter.asm"
.include "Basic/Statements.asm"
.include "Basic/Evaluator.asm"
.include "Basic/List.asm"
.include "Basic/Expansion.asm"
.include "Basic/Macros.asm"
.include "Basic/Drawing.asm"
.include "Basic/Variables.asm"
.include "Basic/PrintUsing.asm"
.include "Basic/Program.asm"
.include "Basic/Strings.asm"
.include "Basic/Files.asm"
.include "Basic/Devices.asm"
.include "Basic/Music.asm"
.include "Basic/Events.asm"
.include "Basic/Hardware.asm"
.include "Basic/Start.asm"
