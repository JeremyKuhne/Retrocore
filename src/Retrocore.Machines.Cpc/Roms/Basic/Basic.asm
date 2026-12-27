; retrocore: style=strict

;; LOCOMOTIVE BASIC ($C000-$FFFF)
;;
;; The BASIC of the Amstrad CPC 464 (1984, version 1.0), 664 and 6128 (1985, version 1.1), by Locomotive Software. This
;; file assembles all of it from the modules below, in the order of their addresses, byte for byte the same as the
;; second half of the computer's ROM. `MODEL` chooses the computer: 464, 664 or 6128. The 664 and 6128 have nearly the
;; same code, and the 464 has parts of its own. The first half is the firmware, in `../Firmware/Firmware.asm`, which
;; does all input, output and arithmetic with real numbers for BASIC.
;;
;; The firmware starts BASIC at <Prompt::Start>, as it does any program in an upper ROM. <Prompt::ShowReady> reads
;; lines. One with a number goes into the program, and <Statements::Run> runs any other.
;;
;; - <Tokenizer::Tokenize> makes tokens of a line: a byte for each keyword, the values of numbers, and for each variable
;;   its name with a place for the distance of its value from the start of the variables, or of the arrays. That and the
;;   addresses of the lines that GOTO names are put into the program when they are first used.
;; - Most routines take HL = the text of the statement, and give HL = the text after what they read. Blanks are skipped
;;   by <Statements::GetNext>.
;; - An expression's value is in <Values::Value>, with its type in <Values::Type>. What waits for its right side is on
;;   <Memory::Stack>, where the frames of FOR, WHILE and GOSUB are too.
;; - The memory has, from the bottom, a line of tokens, the program, the variables with the DEF FNs, the arrays, free
;;   space and the strings, up to HIMEM.
;;
;; The modules:
;;
;; - `Constants.asm`, `FirmwareCalls.asm` and `WorkArea.asm`: the tokens and codes, the firmware's entries that BASIC
;;   calls, and BASIC's variables.
;; - `Prompt.asm`: the start and the prompt. `Streams.asm` and `Drawing.asm`: the windows and the graphics.
;; - `Loops.asm` and `Events.asm`: FOR, GOSUB and WHILE, and what comes with ON BREAK, ON SQ, AFTER and EVERY.
;; - `Console.asm`, `Errors.asm` and `Messages.asm`: lines that are typed, and the errors.
;; - `Arguments.asm`, `Expressions.asm` and `Functions.asm`: what statements and functions read from the program.
;; - `Files.asm`, `Sounds.asm`, `Keys.asm` and `MathFunctions.asm`: the statements that the firmware does most of.
;; - `Variables.asm`, `Input.asm`, `Data.asm` and, in BASIC 1.1, `Integers.asm`, which the 464 has in its firmware.
;; - `Statements.asm`: running the program. `Tokenizer.asm`, `Listing.asm`, `Keywords.asm`, `Program.asm` and
;;   `Loading.asm`: the program's lines, and the tables of the keywords.
;; - `Reading.asm` and `Formatting.asm`: numbers as text. `Access.asm` and `Print.asm`: memory, ports, and PRINT.
;; - `Memory.asm`, `Strings.asm`, `Numbers.asm`, `Values.asm` and `Helpers.asm`: the places of everything, the operators
;;   and functions, and small routines.
;;
;; The names here are ours, and say what each does. What the statements and functions have to do is in Locomotive's
;; specification (SOFT157), which is of BASIC 1.0.

.ifndef MODEL
MODEL = 6128
.endif
.assert MODEL = 464 || MODEL = 664 || MODEL = 6128, "MODEL is 464, 664 or 6128."

.cpu Z80
.org $C000

.include <ascii.inc>
.include "Constants.asm"
.include "FirmwareCalls.asm"
.include "WorkArea.asm"
.include "Prompt.asm"
.include "Streams.asm"
.include "Drawing.asm"
.include "Loops.asm"
.include "Events.asm"
.include "Console.asm"
.include "Errors.asm"
.include "Messages.asm"
.include "Arguments.asm"
.include "Expressions.asm"
.include "Functions.asm"
.include "Files.asm"
.include "Sounds.asm"
.include "Keys.asm"
.include "MathFunctions.asm"
.include "Variables.asm"
.include "Input.asm"
.include "Data.asm"
.include "Integers.asm"
.include "Statements.asm"
.include "Tokenizer.asm"
.include "Listing.asm"
.include "Keywords.asm"
.include "Program.asm"
.include "Loading.asm"
.include "Reading.asm"
.include "Formatting.asm"
.include "Access.asm"
.include "Print.asm"
.include "Memory.asm"
.include "Strings.asm"
.include "Numbers.asm"
.include "Values.asm"
.include "Helpers.asm"
