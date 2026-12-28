; retrocore: style=strict

;; The routines of the Spectrum's ROM that this one calls, and the macro that calls them.
;;
;; The addresses are those of the names in `Spectrum.asm`, without the `::` of a label in a routine. A test checks them.
;; They are the same in the ROM with 48 BASIC of the 128 and the +2.
.scope MainRom

;; Prints a character: `RST $10`.
Restart10 = $0010

;; Gets the character at <TextPointer>, past spaces: `RST $18`.
Restart18 = $0018

;; Gets the next character: `RST $20`.
Restart20 = $0020

;; Makes room in the workspace: `RST $30`.
Restart30 = $0030

;; Goes to the next character. 7 bytes on, it looks at the one it is at.
AdvanceText = $0074

;; Reads a key, as the interrupt does.
ReadKeyboard = $02BF

;; Puts a program's lines and variables, which are in the workspace, among those in memory.
MergeProgramMerge = $08CE

;; Prints a word by its number.
PrintToken = $0C10

;; Has the next characters printed in the permanent colors.
SetTemporaryColors = $0D4D

;; CLS.
ClearScreen = $0D6B

;; Clears the lower screen.
ClearLowerScreen = $0D6E

;; Prints the line for the ZX Printer.
PrintBuffer = $0ECD

;; Puts a character in the line that is edited.
InsertCharacterWithMode = $0F85

;; Where an error in the editor goes.
HandleEditError = $107F

;; Prints a report's code. 13 bytes on, the code is there, and the line's and the statement's numbers follow.
ReportShowCode = $133C

;; Reads a character from the current channel, or tells that there is none.
ReadCharacter = $15E6

;; Calls the current channel's routine. The routine's return address is 7 bytes on.
PrintDigitCall = $15F7

;; Makes a stream's channel the current one.
OpenChannel = $1601

;; Makes room in memory.
MakeRoom = $1655

;; Empties the line that is edited, the workspace and the calculator's stack.
ClearAfterProgram = $16B0

;; Empties the workspace and the calculator's stack.
ClearWorkspace = $16BF

;; Empties the calculator's stack.
ClearCalculator = $16C5

;; CLOSE #. 6 bytes on, the stream's data are known.
CloseStatement = $16E5

;; Finds a stream's channel for CLOSE #.
CloseChannel = $1701

;; Gets a stream's data.
GetStreamGet = $1727

;; Removes memory from one address to another.
ReclaimUpTo = $19E5

;; Removes some bytes of memory.
Reclaim = $19E8

;; Gets the number of the line that was typed.
GetEditedLineNumber = $19FB

;; Goes on after a statement, by a jump if it has made one.
StatementDoneTestJump = $1B7D

;; Goes on after a statement whose syntax was checked.
AfterStatement = $1BF4

;; Gets a number.
GetNumber = $1C82

;; Gets a string.
GetString = $1C8C

;; Puts a 0 on the calculator's stack while a program runs.
GetNumberOrZeroZero = $1CE6

;; Takes a byte from the calculator's stack.
GetByte = $1E94

;; Takes a word from the calculator's stack.
GetWord = $1E99

;; Tests whether memory has some more bytes.
TestRoom = $1F05

;; Finds a variable.
LookUpVariable = $28B2

;; Takes a string's address and length from the calculator's stack.
PopFive = $2BF1

;; Tells whether a character is a letter.
IsLetter = $2C8D

;; Puts A on the calculator's stack.
PushDigitPushA = $2D28

;; Prints the number on the calculator's stack.
PrintNumber = $2DE3

.endscope

;; Calls a routine of the Spectrum's ROM, which comes back with this ROM in place.
;; Parameters:
;; - routine: the routine, of <MainRom>
.macro CallMain routine
    RST $10
    .word routine
.endmacro
