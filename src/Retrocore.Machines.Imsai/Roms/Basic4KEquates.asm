; retrocore: style=strict
;; The ports, the codes and the memory of IMSAI's 4K BASIC, for Basic4K.asm.

; The terminal, on the SIO 2's channel A.

;; The port of the terminal's characters, both ways.
;; Also: TTY (IMSB4K)
TERMINAL_DATA = 2

;; The port of the 8251's status, and of its mode and commands.
TERMINAL_STATUS = TERMINAL_DATA + 1

;; The bit of <TERMINAL_STATUS> that says that a character waits.
CHARACTER_WAITS = $02

; Characters.

;; Ends a line.
CARRIAGE_RETURN = $0D

;; Moves the paper a line up.
LINE_FEED = $0A

;; Control-C, which stops the program.
STOP_KEY = $03

;; Control-O, which stops the output, and lets it go on.
OUTPUT_KEY = $0F

;; The key that takes back a character. Sent to a teletype it does nothing, for the time a character takes.
RUBOUT = $7F

;; The same, with the parity bit set.
DELAY_CHARACTER = $FF

;; What a character's bit 7 is taken off with: a teletype's parity.
CHARACTER_MASK = $7F

;; The low bits of a digit's character, which are its value.
DIGIT_MASK = $0F

; What ends a text in <LineBuffer>, besides a 0, which also starts a new line.

;; Ends the text, and leaves the line open.
END_OPEN = $FE

;; Starts a new line in the middle of the text. Nothing here uses it.
NEW_LINE = $FD

;; What is before <LineBuffer> while a line is typed.
BUFFER_START = $FF

; The 8080's restarts, which BASIC uses for its smallest routines.

;; Calls <Restarts::SkipSpaces>.
SKIP_SPACES = 1

;; Calls <Restarts::Match>.
MATCH = 2

;; Goes to <Restarts::Fail>. <Fail> puts the error's letters in BC first.
FAIL = 3

;; Calls <Restarts::ShiftLeft>.
SHIFT_LEFT = 4

;; Calls <Restarts::Load>.
LOAD = 5

;; Calls <Restarts::Store>.
STORE = 6

;; Calls <Restarts::Add>, with the byte to add after it.
ADD_NEXT = 7

; Numbers.

;; The bytes of a number.
NUMBER_SIZE = 4

;; The most digits of a number that are kept.
DIGITS = 6

;; The bit of a number's first byte that says that it is negative.
NEGATIVE = $80

;; The bits of the first byte that have the exponent, a power of 10 from -64 to 63 in two's complement.
EXPONENT_MASK = $7F

;; The exponent's sign, in the first byte.
EXPONENT_NEGATIVE = $40

;; The first of a pair of digits.
LEFT_DIGIT = $F0

;; A number: its value is the digits, with a decimal point after the first, times 10 to the exponent. The first digit
;; is 0 only in a number that is 0.
;; Members:
;;   EXPONENT = the sign and the exponent
;;   FRACTION = six decimal digits, two to a byte
.struct Number
    EXPONENT .byte
    FRACTION .res DIGITS / 2
.endstruct

; The program, the variables and the loops.

;; A line of the program. Its text and a 0 follow. A line whose length is 0 ends the program.
;; Members:
;;   LENGTH = the bytes of the line, this one included
;;   NUMBER = its number as four decimal digits, the first two first
.struct Line
    LENGTH .byte
    NUMBER .dbyt
.endstruct

;; The digits of a line number.
LINE_NUMBER_DIGITS = 4

;; The bytes of a variable. They grow down from <Variables>: the letter, the digit or a space, and below them the
;; number. A 0 in the letter's place ends them.
VARIABLE_SIZE = 2 + NUMBER_SIZE

;; A loop in <Loops>.
;; Members:
;;   NAME = its variable, the letter first
;;   INCREMENT = what is added each time round
;;   LIMIT = the last value
;;   STATEMENT = the address of the FOR's line, the high byte first
.struct Loop
    NAME .dbyt
    INCREMENT .tag Number
    LIMIT .tag Number
    STATEMENT .dbyt
.endstruct

;; The most loops at a time.
MOST_LOOPS = 8

;; What GOSUB leaves on the stack in A's place, so that RETURN knows it. The address of the GOSUB's line is above it.
GOSUB_MARK = $FF

; The codes in an expression as <Expressions::Evaluate> puts it together. The other codes are the characters of the
; operators and the open parenthesis.

;; Starts the expression.
START_CODE = 0

;; Comes after the address of a function's routine, high byte first.
FUNCTION_CODE = 1

;; Comes after the address of a number, high byte first.
NUMBER_CODE = $E3

; The memory, above the program's 4 KB.

;; The least memory for BASIC: its variables, its stack and the program share this.
LEAST_MEMORY = $400

;; The bytes for the stack, from <Variables>'s first one, which is a variable's, to the end of memory.
STACK_SIZE = 100

;; What <Memory> is measured in.
MEMORY_STEP = $400

;; The first byte of RAM.
;; Also: RAM (IMSB4K)
Memory = $1000

;; The line number of a statement typed without one: two $FF bytes, as <LineBuffer> has a <BUFFER_START> before it. An
;; error in one shows them as question marks.
;; Also: NULLI (IMSB4K)
NoLineNumber = Memory

;; The line typed, and what is put together to be shown. The room for it is not checked: a longer line goes on into the
;; memory after it, <Accumulator> first.
;; Also: IOBUF (IMSB4K)
LineBuffer = NoLineNumber + 2

;; The room in <LineBuffer>.
LINE_BUFFER_SIZE = 40

;; The number that the arithmetic works on.
;; Also: FACC (IMSB4K)
Accumulator = LineBuffer + LINE_BUFFER_SIZE

;; The other number of an addition, and room for the digits of a multiplication and a division.
;; Also: FTEMP (IMSB4K)
Operand = Accumulator + NUMBER_SIZE

;; The relation in an IF: 1 for =, 2 for > and 4 for <, added up.
;; Also: REL (IMSB4K)
Relation = Operand + 10

;; Not 0 while a division works out the digit that it rounds by.
;; Also: DIVSW (IMSB4K)
IsRounding = Relation + 1

;; The limit of a FOR, the left side of an IF, or the new value in a NEXT.
;; Also: TVAR1 (IMSB4K)
FirstNumber = IsRounding + 1

;; The step of a FOR.
;; Also: TVAR2 (IMSB4K)
StepNumber = FirstNumber + NUMBER_SIZE

;; The number that SQR takes the root of.
;; Also: ORIGS (IMSB4K)
RootOf = StepNumber + NUMBER_SIZE

;; SQR's last guess.
;; Also: TSTSQ (IMSB4K)
Guess = RootOf + NUMBER_SIZE

;; The square of <Guess>.
;; Also: TST2S (IMSB4K)
GuessSquared = Guess + NUMBER_SIZE

;; SQR's divisor, and then its next guess.
;; Also: SQRX (IMSB4K)
NextGuess = GuessSquared + NUMBER_SIZE

;; The address of the last code of the expression.
;; Also: EXPRS (IMSB4K)
ExpressionEnd = NextGuess + NUMBER_SIZE

;; The open parentheses in the expression.
;; Also: PARCT (IMSB4K)
OpenParentheses = ExpressionEnd + 2

;; The numbers that the expression has on the stack.
;; Also: SPCTR (IMSB4K)
StackedNumbers = OpenParentheses + 1

;; 0 when a PRINT is to end its line. <ReadLineNumber> counts digits in it.
;; Also: PRSW (IMSB4K)
LeavesLineOpen = StackedNumbers + 1

;; The statement being looked up, the variable of a FOR or a NEXT, or where INPUT is in its line.
;; Also: ADDR1 (IMSB4K)
Address = LeavesLineOpen + 1

;; A word that nothing uses.
;; Also: ADDR2 (IMSB4K)
Unused = Address + 2

;; Where the statement goes on after the expression.
;; Also: ADDR3 (IMSB4K)
TextAfter = Unused + 2

;; The address of the program's line that is running.
;; Also: STMT (IMSB4K)
Statement = TextAfter + 2

;; The variable of a FOR or a NEXT: its digit or a space, and then its letter.
;; Also: INDX (IMSB4K)
LoopName = Statement + 2

;; Not 0 while <OUTPUT_KEY> stops the output.
;; Also: OUTSW (IMSB4K)
OutputIsOff = LoopName + 2

;; Not 0 while a statement without a line number runs.
;; Also: RUNSW (IMSB4K)
IsImmediate = OutputIsOff + 1

;; The column that the output is in, from 0.
;; Also: COLUM (IMSB4K)
Column = IsImmediate + 1

;; The last random number.
;; Also: RNDNU (IMSB4K)
LastRandom = Column + 1

;; The address of the line number of the DATA that is being read.
;; Also: DASTM (IMSB4K)
DataLine = LastRandom + NUMBER_SIZE

;; The address of the running line's number, for the errors.
;; Also: LINE (IMSB4K)
RunningLine = DataLine + 2

;; Where the stack starts for each command, below a word that isn't a <GOSUB_MARK>.
;; Also: STACK (IMSB4K)
StackStart = RunningLine + 2

;; The number of loops, and then up to <MOST_LOOPS> of <Loop>.
;; Also: FORNE (IMSB4K)
Loops = StackStart + 2

;; What is typed on the terminal to ask for a line, or 0.
;; Also: PROMP (IMSB4K)
Prompt = Loops + 1 + (MOST_LOOPS * .sizeof(Loop))

;; The line typed, as a <Line> for the program or as a statement alone.
;; Also: IMMED (IMSB4K)
NewLine = Prompt + 1

;; The room in <NewLine>, which isn't checked either.
NEW_LINE_SIZE = 70

;; Where the next READ goes on: after the comma that ended the last number, or at the line's end.
;; Also: DATAP (IMSB4K)
DataPointer = NewLine + NEW_LINE_SIZE

;; The address of the first variable, and of <STACK_SIZE> bytes for the stack above it.
;; Also: DATAB (IMSB4K)
Variables = DataPointer + 2

;; The address of the 0 that ends the program. An expression is put together from there up.
;; Also: PROGE (IMSB4K)
ProgramEnd = Variables + 2

;; The program, after a byte that is 0 when the program runs, for the first READ.
;; Also: BEGPR (IMSB4K)
Program = ProgramEnd + 2 + 1
