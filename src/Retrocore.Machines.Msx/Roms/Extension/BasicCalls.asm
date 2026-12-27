; retrocore: style=strict

; Places in the main ROM's BASIC that the extension ROM calls or goes on at. The three computers have them at the same
; addresses, but for <CallExtended>. `Msx.asm` has the routines.

; The places, all in the ROM in slot 0.
.scope Basic

;; Adds the <Argument> to the <Accumulator>, both with 14 digits.
AddDouble = $269A

;; Makes the number in the <Accumulator> an integer, as `CINT` does.
CintFunction = $2F8A

;; Goes on in <CintFunction> after the check of the type, for a number that isn't an integer.
CintOfFloat = $2F92

;; Converts the <Accumulator> from 6 digits to 14.
SingleToDouble = $3042

;; Checks that the <Accumulator> has a string.
CheckString = $3058

;; Goes on in `INT` for a number of 6 digits: rounds it down.
SingleIntFunction = $30DB

;; Multiplies the integers HL and DE, into the <Accumulator>.
MultiplyIntegers = $3193

;; Puts the number HL, 0 to 65535, into the <Accumulator> with 6 digits.
UnsignedToSingle = $3236

;; Adds the number of 6 digits in BC and DE to the <Accumulator>.
AddSingle = $324E

;; Multiplies the <Accumulator> by the number of 6 digits in BC and DE.
MultiplySingle = $325C

;; Divides the number of 6 digits in BC and DE by the <Accumulator>.
DivideSingle = $3267

;; Prints the integer HL.
PrintInteger = $3412

;; Makes the text of the number in the <Accumulator>.
FormatNumber = $3425

;; Makes the text of the number in the <Accumulator>, in the format that A, B and C tell, as `PRINT USING` does.
FormatWithFlags = $3426

;; "Ok", and the end of the line.
ReadyMessage = $3FD7

;; Raises the error "Syntax error".
SyntaxError = $4055

;; Raises the error "Missing operand".
MissingOperandError = $406A

;; Raises the error "Type mismatch".
TypeMismatchError = $406D

;; Reports the error whose code is in E.
ReportError = $406F

;; The text pointer stays here while a constant that has been read is the current character.
ConstantStandIn = $46E6

;; Goes on in the reading of a line number: puts the number HL into the <Accumulator> with 6 digits.
FloatLine = $46FF

;; Raises the error "Illegal function call".
IllegalFunctionCall = $475A

;; Evaluates an expression.
EvaluateExpression = $4C64

;; Makes the byte A the value of a function.
ReturnByte = $4FCF

;; Evaluates an integer.
EvaluateInteger = $520F

;; Goes on in <EvaluateInteger> after the expression: DE gets the integer, and zero tells if it is a byte. This is a
;; byte too early, the end of a `CALL`, which runs as `LD C,H`.
IntegerFromAccumulator = $5211

;; Evaluates a number from 0 to 255.
EvaluateByte = $521C

;; Copies bytes with a slot in page 0, for the memory disk of an MSX2+ and after. An MSX2 has it too.
CopyInPage0 = $51D7

;; Evaluates an address.
EvaluateAddress = $542F

;; Makes the number in the <Accumulator> an address in HL.
ConvertToAddress = $5439

;; Evaluates the first of two points in a statement.
ReadFirstPoint = $579C

;; Evaluates a point.
ReadPoint = $57AB

;; Finds a variable, or makes it.
FindVariable = $5EA4

;; Raises the error "Out of memory".
OutOfMemoryError = $6275

;; Makes room for a string of A characters.
ReserveString = $6627

;; Prints the text at HL.
PrintText = $6678

;; Gives a string that was evaluated its place back.
FreeStringOperand = $67D0

;; Evaluates a file's name.
ParseFileName = $6A0E

;; Closes a file.
CloseFile = $6B24

;; Raises the error "Bad file name".
BadFileNameError = $6E6B

;; Raises the error "File already open".
FileAlreadyOpenError = $6E6E

;; Raises the error "File not found".
FileNotFoundError = $6E74

;; Raises the error "Sequential I/O only".
SequentialOnlyError = $6E86

;; Starts a new line unless the cursor is at the start of one.
StartNewLine = $7323

;; Starts a new line.
PrintNewLine = $7328

;; The version of BASIC, for the title.
VersionMessage = $7EE4

;; BASIC's name.
BasicMessage = $7EF2

; The main ROM's end, for this ROM. An MSX of the first generation has none of it.

;; Calls the extended BIOS, in an MSX2+ and after.
CallExtended = $7FFA

;; Calls a function of MSX-DOS, in C.
CallDos = $7FFD

.endscope
