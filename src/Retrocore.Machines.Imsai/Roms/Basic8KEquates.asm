; retrocore: style=strict
;; The ports, the codes and the memory of IMSAI's 8K and 9K BASIC, for Basic8K.asm.

; The terminal, on the SIO 2's channel A, or at the same ports on the MIO.

;; The port of the terminal's characters, both ways.
;; Also: TTY (IMSB8K)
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

;; Rings the bell.
BELL_CHARACTER = $07

;; Moves back a column.
BACKSPACE = $08

;; Control-C, which stops the program.
STOP_KEY = $03

;; Control-O, which stops the output, and lets it go on.
OUTPUT_KEY = $0F

;; Control-U, which gives up the line.
LINE_KEY = $15

;; The key that takes back a character.
RUBOUT = $7F

;; <RUBOUT> with the parity bit set, which does nothing, for the time a teletype takes for a character.
DELAY_CHARACTER = $FF

;; Starts the paper tape's reader.
READER_ON = $11

;; Starts the paper tape's punch.
PUNCH_ON = $12

;; Stops the reader.
READER_OFF = $13

;; Stops the punch.
PUNCH_OFF = $14

;; What a character's bit 7 is taken off with: a teletype's parity.
CHARACTER_MASK = $7F

;; Added to a control character to get the letter it is shown with, after a ^.
CONTROL_LETTER = $40

;; The low bits of a digit's character, which are its value.
DIGIT_MASK = $0F

;; The other quote for a text.
SINGLE_QUOTE = $27

; What ends a text in <LineBuffer>, besides a 0, which also starts a new line.

;; Ends the text, and leaves the line open.
;; Also: EM (IMSB8K)
END_OPEN = $FE

;; Starts a new line in the middle of the text.
NEW_LINE = $FD

; The 8080's restarts, which BASIC uses for its smallest routines.

;; Calls <Restarts::SkipSpaces>.
SKIP_SPACES = 1

;; Calls <Restarts::Match>.
MATCH = 2

;; Calls <Restarts::Store>.
STORE = 3

;; Calls <Restarts::Add>, with the byte to add after it.
ADD_NEXT = 4

;; Calls <Restarts::Load>.
LOAD = 5

;; Calls <Restarts::ShowError>, with the error's two letters and an <END_OPEN> after it.
SHOW_ERROR = 6

;; The instruction of <SHOW_ERROR>. After an error's text it says that the error stops the program.
FATAL = $C7 | (SHOW_ERROR << 3)

; Numbers.

;; The bytes of a number.
NUMBER_SIZE = 4

;; The bytes of a number's fraction.
FRACTION_SIZE = 3

;; The bits of a number's fraction.
FRACTION_BITS = 24

;; The bit of a number's first byte that says that it is negative.
NEGATIVE = $80

;; The bits of the first byte that have the exponent, a power of 2 from -64 to 63 in two's complement.
EXPONENT_MASK = $7F

;; The exponent's sign, in the first byte.
EXPONENT_NEGATIVE = $40

;; A number: its value is the fraction times 2 to the exponent. The fraction is from 1/2 up to 1, or 0.
;; Members:
;;   EXPONENT = the sign and the exponent
;;   FRACTION = 24 bits, the high byte first
.struct Number
    EXPONENT .byte
    FRACTION .res FRACTION_SIZE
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

;; The highest line number.
LAST_LINE_NUMBER = $9999

;; The bit of a variable's letter that says that it is an array.
ARRAY = $80

;; The bit of a variable's digit, or of the space in its place, that says that it has a text.
TEXT = $80

;; The bytes of a variable before its value. Variables grow down from <Variables>: the letter, the digit or a space, and
;; the distance to the next one, negative, high byte first. A 0 in the letter's place ends them. The value is below: a
;; number, or a text with its length first, whose first byte has the lowest address.
VARIABLE_HEADER = 4

;; The bytes of an array before its elements: a <VARIABLE_HEADER>, its last row and its last column, each high byte
;; first.
ARRAY_HEADER = VARIABLE_HEADER + 4

;; The last row, and the last column, of an array without a DIM.
DEFAULT_LAST = 10

;; The bytes of the elements of an array without a DIM.
DEFAULT_ELEMENTS = (DEFAULT_LAST + 1) * (DEFAULT_LAST + 1) * NUMBER_SIZE

;; A loop in <Loops>.
;; Members:
;;   NAME = its variable, the letter first
;;   INCREMENT = what is added each time round
;;   LIMIT = the last value
;;   AFTER = the address of the end of the FOR, high byte first
;;   STATEMENT = the address of the FOR's line, high byte first
.struct Loop
    NAME .dbyt
    INCREMENT .tag Number
    LIMIT .tag Number
    AFTER .dbyt
    STATEMENT .dbyt
.endstruct

;; The most loops at a time.
MOST_LOOPS = 8

;; What GOSUB leaves on the stack in A's place, so that RETURN knows it. Above it are the address of the GOSUB's line,
;; <NextStatement> and <HasMoreStatements>.
GOSUB_MARK = $FF

; The codes in an expression as <Expressions::Evaluate> puts it together. The low two bits are the bytes of the entry
; that the code ends, and the high three bits are its precedence.

;; Starts the expression.
START_CODE = 0

;; A comma between arguments or subscripts.
COMMA_CODE = $01

;; An open parenthesis.
PARENTHESIS_CODE = $05

;; An addition, or the joining of two texts.
ADD_CODE = $21

;; A subtraction.
SUBTRACT_CODE = $25

;; A multiplication.
MULTIPLY_CODE = $41

;; A division.
DIVIDE_CODE = $45

;; A minus sign before a value.
NEGATE_CODE = $61

;; A power.
POWER_CODE = $81

;; A function whose value is a number. The entry has its routine's address, high byte first.
NUMBER_FUNCTION = $A3

;; A function whose value is a text.
TEXT_FUNCTION = $C3

;; Added to a function's code for each argument.
ONE_ARGUMENT = $08

;; The bits of a function's code that count its arguments.
ARGUMENTS_MASK = $18

;; A function of the program's own, by a DEF, whose value is a number. The entry has its name.
NUMBER_DEFINITION = $AF

;; A function of the program's own whose value is a text.
TEXT_DEFINITION = $CF

;; The address of a number, high byte first.
NUMBER_CODE = $E3

;; The address of a text, high byte first.
TEXT_CODE = $E7

;; The bits of a code that have the entry's bytes.
SIZE_MASK = $03

;; The bits of a code that say what it is.
KIND_MASK = $E3

;; The bits of a code that have its precedence.
PRECEDENCE_MASK = $E0

;; The bytes of a value's or a function's entry.
ENTRY_SIZE = 3

; The memory, above the program.

;; The least memory for BASIC: its own variables, its stack and the program share this.
LEAST_MEMORY = $400

;; The bytes for the stack, above <Variables>.
STACK_SIZE = 256

;; What the memory is measured in.
MEMORY_STEP = $400

;; The first byte of RAM: after 8 KB, or 9 KB for 9K BASIC.
;; Also: RAM (IMSB8K), BZERO (IMSB8K)
Memory = $2000 + (LARGE * $400)

;; The number of loops, and then up to <MOST_LOOPS> of <Loop>. A run clears these and the bytes up to
;; <ClearedMemoryEnd>.
;; Also: FORNE (IMSB8K)
Loops = Memory

;; What the terminal's paper tape does: 0 for nothing, or <TAPE_READS> or <TAPE_PUNCHES>.
;; Also: TAPES (IMSB8K)
TapeMode = Loops + 1 + (MOST_LOOPS * .sizeof(Loop))

;; <TapeMode> after TAPE: what is read isn't shown.
TAPE_READS = 1

;; <TapeMode> after SAVE: the program is listed on the punch.
TAPE_PUNCHES = 2

;; Not 0 while subscripts are worked out.
;; Also: DIMSW (IMSB8K)
IsSubscript = TapeMode + 1

;; Not 0 while <OUTPUT_KEY> stops the output.
;; Also: OUTSW (IMSB8K)
OutputIsOff = IsSubscript + 1

;; Not 0 while INPUT LINE reads, which keeps an empty line and the spaces at a line's end.
;; Also: ILSW (IMSB8K)
KeepsLine = OutputIsOff + 1

;; Not 0 while a statement without a line number runs.
;; Also: RUNSW (IMSB8K)
IsImmediate = KeepsLine + 1

;; Not 0 while a command is read and runs.
;; Also: EDSW (IMSB8K)
IsCommand = IsImmediate + 1

;; The end of what <Commands::ClearMemory> clears.
;; Also: EZERO (IMSB8K)
ClearedMemoryEnd = IsCommand + 1

;; A line number as text, with a 0 after it. STOP leaves the next line's here, for CON.
;; Also: LINEN (IMSB8K)
LineNumberText = ClearedMemoryEnd

;; The line typed, as a <Line> for the program or as a statement alone.
;; Also: IMMED (IMSB8K)
NewLine = LineNumberText + LINE_NUMBER_DIGITS + 1

;; The room in <NewLine>, which isn't checked.
LINE_SIZE = 82

;; The line typed, from its second byte on, and what is put together to be shown. Its first byte is 0 while a line is
;; typed. The room isn't checked either: a longer line goes on into <TextBuffer>.
;; Also: IOBUF (IMSB8K)
LineBuffer = NewLine + LINE_SIZE

;; A text: its length, and then the characters.
;; Also: STRIN (IMSB8K)
TextBuffer = LineBuffer + LINE_SIZE

;; The bytes of a text and its length.
TEXT_SIZE = 256

;; The most characters in a text.
MOST_CHARACTERS = TEXT_SIZE - 1

;; An IN or an OUT with a RET after it, which INP and OUT put together here.
;; Also: OUTA (IMSB8K)
PortRoutine = TextBuffer + TEXT_SIZE

;; The variable of a FOR or a NEXT: its digit or a space, and then its letter.
;; Also: INDX (IMSB8K)
LoopName = PortRoutine + 3

;; The relation in an IF: <EQUAL>, <GREATER> and <LESS>, added up. ON has 1 here for GOSUB, and 0 for GOTO.
;; Also: REL (IMSB8K)
Relation = LoopName + 2

;; What = adds to <Relation>.
EQUAL = 1

;; What > adds.
GREATER = 2

;; What < adds.
LESS = 4

;; The kind of an IF's left side, as <ValueKind>.
;; Also: IFTYP (IMSB8K)
LeftKind = Relation + 1

;; The limit of a FOR, the left side of an IF, or the new value in a NEXT.
;; Also: TVAR1 (IMSB8K)
FirstNumber = LeftKind + 1

;; The step of a FOR.
;; Also: TVAR2 (IMSB8K)
StepNumber = FirstNumber + NUMBER_SIZE

;; A number that a function keeps, the constant term for <Functions::AddSeries>, or the column of an element.
;; Also: TEMP1 (IMSB8K)
Term = StepNumber + NUMBER_SIZE

;; A number that a function keeps, or the factor of the whole series for <Functions::AddSeries>.
;; Also: TEMP2 (IMSB8K)
Factor = Term + NUMBER_SIZE

;; What <Functions::AddSeries> multiplies by for each term.
;; Also: TEMP3 (IMSB8K)
SeriesVariable = Factor + NUMBER_SIZE

;; TAN's angle, or a power of 2 in EXP.
;; Also: TEMP4 (IMSB8K)
KeptNumber = SeriesVariable + NUMBER_SIZE

;; EXP's whole number.
;; Also: TEMP5 (IMSB8K)
WholeNumber = KeptNumber + NUMBER_SIZE

;; A number that nothing uses.
;; Also: TEMP6 (IMSB8K)
UnusedNumber = WholeNumber + NUMBER_SIZE

;; TAN's cosine, RND's range, or a power's exponent.
;; Also: TEMP7 (IMSB8K)
LastNumber = UnusedNumber + NUMBER_SIZE

;; The first line that LIST lists.
;; Also: LINEL (IMSB8K)
FirstListed = LastNumber + NUMBER_SIZE

;; The last line that LIST lists.
;; Also: LINEH (IMSB8K)
LastListed = FirstListed + 2

;; What is typed on the terminal to ask for a line.
;; Also: PROMP (IMSB8K)
Prompt = LastListed + 2

;; The address of the last code of the expression.
;; Also: EXPRS (IMSB8K)
ExpressionEnd = Prompt + 1

;; The address of a statement's variable, or of its next argument, or where INPUT is in its line.
;; Also: ADDR1 (IMSB8K)
Address = ExpressionEnd + 2

;; The address of the function in the expression.
;; Also: ADDR2 (IMSB8K)
FunctionAddress = Address + 2

;; Where the statement goes on after the expression.
;; Also: ADDR3 (IMSB8K)
TextAfter = FunctionAddress + 2

;; The number that the arithmetic works on.
;; Also: FACC (IMSB8K)
Accumulator = TextAfter + 2

;; The other number of an addition, and room for the bits of a multiplication and a division.
;; Also: FTEMP (IMSB8K)
Operand = Accumulator + NUMBER_SIZE

;; The open parentheses in the expression.
;; Also: PARCT (IMSB8K)
OpenParentheses = Operand + 12

;; The words that the expression has on the stack.
;; Also: SPCTR (IMSB8K)
StackedWords = OpenParentheses + 1

;; Counts the commas and the minus signs that are worked out. Nothing reads it.
;; Also: CMACT (IMSB8K)
CommaCount = StackedWords + 2

;; The name of the argument of the function that a DEF gives, and then the address of its value.
;; Also: FNARG (IMSB8K)
FunctionArgument = CommaCount + 1

;; The address of the program's line that is running.
;; Also: STMT (IMSB8K)
Statement = FunctionArgument + 4

;; The address of the next statement in the line, after a colon.
;; Also: ENDLI (IMSB8K)
NextStatement = Statement + 2

;; Not 0 if there is a <NextStatement>, or after a loop's NEXT that had one (see <Statements::Next>).
;; Also: MULTI (IMSB8K)
HasMoreStatements = NextStatement + 2

;; The decimal exponent of a number that is being written, or an exponent that SQR keeps.
;; Also: DEXP (IMSB8K)
KeptExponent = HasMoreStatements + 1

;; The column that the output is in, from 0.
;; Also: COLUM (IMSB8K)
Column = KeptExponent + 1

;; The bytes of <RandomNumbers>, and of <TrueRandomNumbers>.
RANDOM_SIZE = 8

;; Three words that RND works on, and then the sum that its numbers come from. High bytes are first.
;; Also: RNDX (IMSB8K)
RandomNumbers = Column + 1

;; The second word.
;; Also: RNDY (IMSB8K)
RandomSecond = RandomNumbers + 2

;; The third.
;; Also: RNDZ (IMSB8K)
RandomThird = RandomSecond + 2

;; The sum.
;; Also: RNDS (IMSB8K)
RandomSum = RandomThird + 2

;; The words where the last RUN left them, for RANDOMIZE.
;; Also: TRNDX (IMSB8K)
TrueRandomNumbers = RandomSum + 2

;; The second word.
;; Also: TRNDY (IMSB8K)
TrueRandomSecond = TrueRandomNumbers + 2

;; The third.
;; Also: TRNDZ (IMSB8K)
TrueRandomThird = TrueRandomSecond + 2

;; The sum.
;; Also: TRNDS (IMSB8K)
TrueRandomSum = TrueRandomThird + 2

;; Not 0 to keep <TrueRandomNumbers> up with <RandomNumbers>.
;; Also: RNDSW (IMSB8K)
KeepsRandom = TrueRandomSum + 2

;; Not 0 while a function that a DEF gives is worked out.
;; Also: FNMOD (IMSB8K)
IsInDefinition = KeepsRandom + 1

;; The address of the running line's number, for the errors.
;; Also: LINE (IMSB8K)
RunningLine = IsInDefinition + 1

;; Where the stack starts for each command, below a word that isn't a <GOSUB_MARK>.
;; Also: STACK (IMSB8K)
StackStart = RunningLine + 2

;; 0 when a PRINT is to end its line. <ReadLineNumber> counts digits in it.
;; Also: PRSW (IMSB8K)
LeavesLineOpen = StackStart + 2

;; What the last value was: <NUMBER_CODE> or <TEXT_CODE>.
;; Also: NS (IMSB8K)
ValueKind = LeavesLineOpen + 1

;; Where the next READ goes on: after the comma that ended the last value, or at the line's end.
;; Also: DATAP (IMSB8K)
DataPointer = ValueKind + 1

;; The address of the first variable, and of <STACK_SIZE> bytes for the stack above it.
;; Also: DATAB (IMSB8K)
Variables = DataPointer + 2

;; The address of the 0 that ends the program. An expression is put together above it.
;; Also: PROGE (IMSB8K)
ProgramEnd = Variables + 2

;; The program, after a byte that is 0 when the program runs, for the first READ.
;; Also: BEGPR (IMSB8K)
Program = ProgramEnd + 2 + 1
