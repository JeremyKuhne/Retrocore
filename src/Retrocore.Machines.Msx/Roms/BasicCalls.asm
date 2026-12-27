; retrocore: style=strict

; Routines of BASIC in the main ROM, for the other ROMs. Their addresses are not documented, but every MSX has them, and
; the kanji driver and the FM music rely on that. `Msx.asm` has the routines.
.scope Basic

;; Subtracts the double-precision <Argument> from the <Accumulator>.
SubtractDouble = $268C
;; Divides the double-precision <Accumulator> by the <Argument>.
DivideDouble = $289F
;; Converts the <Accumulator> to an integer.
CintFunction = $2F8A
;; Converts the single-precision <Accumulator> to double precision.
SingleToDouble = $3042
;; Rounds the double-precision <Accumulator> down to a whole number, with carry clear: INT past its check of the type.
RoundDown = $30D1
;; Multiplies the single-precision <Accumulator> by the one in C, B, E and D. The product has double precision.
MultiplySingle = $325C
;; Reports the error whose number is in E.
ReportError = $406F
;; Starts BASIC again, with `Ok`.
WarmStart = $409B
;; Goes on with the next statement of the program.
NextStatement = $4601
;; Reads the next character of a statement, without spaces.
GetNextCharacter = $4666
;; Puts the number from 0 to 65535 in HL in the <Accumulator>, in single precision.
FloatUnsigned = $46FF
;; Works out an expression.
EvaluateExpression = $4C64
;; Gets the value of the variable whose name is at HL into the <Accumulator>.
LoadVariable = $4E9B
;; Converts the <Accumulator> to a type.
ConvertToType = $517A
;; Works out an expression from 0 to 255.
EvaluateByte = $521C
;; Makes a program line into text in <LineBuffer>.
ExpandLine = $5284
;; Works out an expression for an address, -32768 to 65535.
EvaluateAddress = $542F
;; Converts the <Accumulator> to an address in DE, -32768 to 65535.
AccumulatorToAddress = $5432
;; Finds a variable, and makes it if it is new.
FindVariable = $5EA4
;; Makes room for a string.
ReserveString = $6627
;; Takes the string that an expression gave.
FreeStringOperand = $67D0
;; Reads a file's name.
ParseFileName = $6A0E
;; Closes all files.
CloseAllFiles = $6C1C

.endscope
