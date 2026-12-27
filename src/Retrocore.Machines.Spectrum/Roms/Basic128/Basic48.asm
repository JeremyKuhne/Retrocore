; retrocore: style=strict

;; The routines of the ROM with 48 BASIC in it that the other ROMs of the 128 and the later machines call, and the macro
;; that calls them.
;;
;; The addresses are those of the names in `Spectrum.asm`, without the `::` of a label in a routine. A test checks them.
.scope Basic48

;; Prints a character: `RST $10`.
Restart10 = $0010

;; Gets the character at <TextPointer>, past spaces: `RST $18`.
Restart18 = $0018

;; Gets the next character: `RST $20`.
Restart20 = $0020

;; Makes room in the workspace: `RST $30`.
Restart30 = $0030

;; Makes a tone.
Beep = $03B5

;; BEEP.
BeepStatement = $03F8

;; Writes a block to the tape, with the routine's return for its end on the stack already.
SaveBlockWithReturn = $04C6

;; Ends the tape's work, and stops the program if SPACE is down.
TapeDone = $053F

;; Reads a block from the tape, or compares it.
LoadBlock = $0556

;; LOAD, VERIFY and MERGE, with the header made.
TapeStatementFromTape = $0761

;; Puts a program's lines and variables, which are in the workspace, among those in memory.
MergeProgramMerge = $08CE

;; SAVE, with the header made.
SaveFile = $0970

;; Prints a word or a user-defined graphic.
PrintTokenOrUser = $0B52

;; Prints a message from a table.
PrintMessage = $0C0A

;; Sets the temporary colors.
SetTemporaryColors = $0D4D

;; Clears the screen.
ClearScreen = $0D6B

;; Clears the lower screen.
ClearLowerScreen = $0D6E

;; Clears the whole screen, and starts printing at the top.
ClearAll = $0DAF

;; Finds where the colors of a line are.
GetLineColors = $0E88

;; Finds where a line of the screen is.
GetLineAddress = $0E9B

;; Puts a character in the line at the cursor, and leaves the mode.
InsertCharacterWithMode = $0F85

;; Clears the edited line and the workspace.
ClearInput = $1097

;; The keys that change the mode.
ReadKeyCapsLockOrMode = $10DB

;; Waits for a key.
WaitForKey = $15D4

;; Makes the error `Invalid I/O device`.
InvalidDevice = $15C4

;; Prints a digit or a letter for a number.
PrintDigit = $15EF

;; Makes a stream's channel the current one.
OpenChannel = $1601

;; Makes the channel at HL the current one.
OpenChannelSetChannel = $1615

;; Makes room in one of the areas.
MakeRoom = $1655

;; The end of <MakeRoom>: moves the bytes.
MakeRoomMove = $1661

;; Changes the pointers to the areas after a place.
MovePointers = $1664

;; Gets the number of a line, or of the one before it.
GetLineNumber = $1695

;; Clears the workspace, with a new edited line.
ClearAfterProgram = $16B0

;; Clears the workspace.
ClearWorkspace = $16BF

;; Clears the calculator's stack.
ClearCalculator = $16C5

;; CLOSE #.
CloseStatement = $16E5

;; OPEN #.
OpenStatement = $1736

;; LIST, with the line's number on the calculator's stack.
ListStatementFromNumber = $1825

;; Skips a number's five bytes.
SkipNumber = $18B6

;; Prints a digit of a number, by subtracting the digit's place.
PrintPlace = $192A

;; Finds a program line.
FindLine = $196E

;; Finds a statement in a line.
FindStatement = $198B

;; Finds the next line or variable.
FindNext = $19B8

;; Takes out what is from DE to HL.
ReclaimUpTo = $19E5

;; Takes bytes out of an area.
Reclaim = $19E8

;; Gets the number of the edited line.
GetEditedLineNumber = $19FB

;; Prints a line's number.
PrintLineNumber = $1A1B

;; Ends a statement while the syntax is checked.
EndOfStatement = $1BEE

;; Reads a variable to assign to.
VariableToAssign = $1C1F

;; Reads an expression, and assigns it.
AssignExpression = $1C56

;; Reads a loop's variable.
LoopVariable = $1C6C

;; Reads two numbers.
GetTwoNumbers = $1C7A

;; Reads a number.
GetNumber = $1C82

;; Reads a string.
GetString = $1C8C

;; Reads colors and a point.
ColorsAndPoint = $1CBE

;; Reads a number, or 0 where a statement ends.
GetNumberOrZero = $1CDE

;; Makes the number 0.
GetNumberOrZeroZero = $1CE6

;; STOP.
StopStatement = $1CEE

;; FOR, with the variable, the limit and the step read.
ForStatementReorder = $1D16

;; Finds a word in the program.
FindKeyword = $1D86

;; NEXT.
NextLoop = $1DAB

;; Passes by what DATA or DEF FN has.
PassBy = $1E39

;; RESTORE.
RestoreStatement = $1E42

;; RESTORE, for the line in BC.
RestoreStatementToLine = $1E45

;; RANDOMIZE.
RandomizeStatement = $1E4F

;; CONTINUE.
ContinueProgram = $1E5F

;; GO TO.
GoToStatement = $1E67

;; OUT.
OutStatement = $1E7A

;; POKE.
PokeStatement = $1E80

;; Gets a number from the calculator's stack, as a word.
GetWord = $1E99

;; Tests whether there is room.
TestRoom = $1F05

;; PAUSE.
PauseStatement = $1F3A

;; Prints the items of PRINT.
PrintItems = $1FDF

;; Tests whether the PRINT items or the statement are at an end.
TestPrintEndOrStatementEnd = $2048

;; Reads a `#` and a stream, and makes it the current one.
SelectStream = $2070

;; INPUT, after its items.
InputStatementFinish = $20A0

;; INPUT, without its start.
InputStatementNextItem = $20C1

;; Sends a color's control character and its operand.
TakeTemporaryColorSend = $21FC

;; BORDER.
BorderStatement = $2294

;; Finds the byte of a dot on the screen.
GetDotAddress = $22AA

;; PLOT.
PlotStatement = $22DC

;; Plots a dot, without a note of where.
PlotStatementPlotUnrecorded = $22E9

;; CIRCLE, with the numbers read.
CircleStatementDraw = $232D

;; DRAW with an angle, with the numbers read.
DrawStatementDrawArc = $2394

;; DRAW, with the numbers read.
DrawLinesStraight = $2477

;; Reads an expression, and calculates it.
Evaluate = $24FB

;; Tests whether the program runs.
IsRunning = $2530

;; Looks a variable up.
LookUpVariable = $28B2

;; Finds an element of an array.
GetElement = $2996

;; Takes a string's or a number's five bytes off the calculator's stack.
PopFive = $2BF1

;; DIM, with the variable looked up.
DimStatementRunning = $2C15

;; Tests for a letter.
IsLetter = $2C8D

;; Tests for a digit.
IsNotDigit = $2D1B

;; Puts BC on the calculator's stack.
PushDigitPushBc = $2D2B

;; Takes a number off the calculator's stack, as a word.
PopWord = $2DA2

;; Prints the number on the calculator's stack.
PrintNumber = $2DE3

;; Multiplies two words.
MultiplyWords = $30A9

;; Puts five bytes on the calculator's stack.
PushNumber = $33B4

;; Tests whether a number is 0.
IsZero = $34E9

.if MODEL != MODEL_PLUS3

;; The middle of the routine that gets a keypad key's character. An older ROM may have had another routine here.
GetKeypadCharacterMore = $3B01

;; Shows the test picture, if SPACE is down with CAPS SHIFT.
ShowTestPicture = $3C04

.endif

;; The error in <PassedError>.
ErrorRestart = $5B5D

.endscope

;; Calls a routine of the ROM with 48 BASIC in it, which comes back with this ROM in place.
;; Parameters:
;; - routine: the routine, of <Basic48>
.macro CallBasic routine
    RST $28
    .word routine
.endmacro
