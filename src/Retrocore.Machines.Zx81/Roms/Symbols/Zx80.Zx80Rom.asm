; rom: $0000-$0FFF sha256=9374711cb6a5fd53c1c98d1d20ecb444d01d621a322f3d066ef216d515ac5161
; data: $006C-$013B
; data: $0372-$0381
; data: $0726-$0726
; data: $0752-$07BD
; data: $0836-$083C
; data: $0922-$0922
; data: $092F-$092F
; data: $0964-$0964
; data: $0971-$0971
; data: $09D0-$09D0
; data: $0AA3-$0AAC
; data: $0BBF-$0BEC
; data: $0CD2-$0CD2
; data: $0D1F-$0D38
; data: $0D43-$0D43
; data: $0E00-$0FFF
; equate: KeyboardPort
; equate: TapePort
;; The names of the ZX80's ROM, $0000-$0FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; Bit 0 of <Flags>. The next word is printed without a space before it.
NO_LEADING_SPACE = 0

;; The byte after a string: the quote.
END_OF_STRING = 1

;; Bit 5 of <InputFlags>. INPUT waits for an answer.
INPUT_MODE = 5

;; Bit 6 of <InputFlags>. It is to be a number. This is the place of <IS_NUMBER>.
INPUT_NUMERIC = 6

;; Bit 6 of <Flags>. The last expression or variable is a number, not a string.
IS_NUMBER = 6

;; Bit 7 of <InputFlags>. The syntax check is where a statement starts.
KEYWORD_PLACE = 7

;; Bit 7 of <ErrorNumber>. There was no error.
NO_ERROR = 7

;; Bit 7 of <Flags>. The program runs. Otherwise a line's syntax is checked.
RUNNING = 7

;; The lines.
TEXT_LINES = 24

;; The lines of dots in the upper border with 60 pictures a second.
MARGIN_60 = 32

;; The first column, as <PrintColumn> counts them: down to 2 for the last, 1 when the line is full, and 0 when it has
;; ended.
COLUMN_0 = 33

;; The keys but for SHIFT.
KEYS = 39

;; The lines of dots in the upper border with 50 pictures a second.
MARGIN_50 = 56

;; In the last character of a function's name: its argument is a number. It has the place of <IS_NUMBER>.
NUMBER_ARGUMENT = 64

;; Ends a line of the screen's text or of the program. It is also the Z80's `HALT`, for the picture.
NEWLINE = 118

;; Marks the last character of a word, of a function's name, or of a variable's name of more than one letter.
LAST_CHARACTER = 128

;; The byte after the variables.
VARIABLES_END = 128

;; The cursor in the edited line. The screen shows it, or an L for it.
CURSOR_CODE = 176

;; A variable's kind in its first byte. The other bits are the first letter's.
;; A string's text and its <END_OF_STRING> follow; for an array the highest subscript, and a word for each element from
;; 0 on; for a number the word, for a loop's variable the limit and the line of the loop as well.
VARIABLE_KIND = 224

.scope Key

UP = 112

.endscope

.scope SyntaxClass

NONE = 0

.endscope

.scope Token

MINUS = 220

LIST = 230

.endscope


;; Starts the computer when it is switched on.
;; See: <TestRam>
Start = $00

;; Keeps an error's code, which follows the `RST $08`, and returns to what called the routine that has the restart.
;;
;; Nothing stops at once: <NewLineKey::RunLine> looks at <ErrorNumber> after each statement. The first error of a
;; statement stays.
Restart08 = $08

;; Prints a character.
;; In: A = the character
;; Out: carry = set if there was room for it
;; See: <PrintCharacter::Print>
Restart10 = $10

;; Stores an error's code if there is none yet.
;; In: L = the code; zero = clear if there is none
StoreError = $13

;; Goes to BASIC's next character, going past the cursor only.
;; Out: A = the character; HL = <TextPointer>, its address
Restart18 = $18

;; Gets BASIC's current character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
GetCharacter = $1A

;; Goes to BASIC's next character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
Restart20 = $20

;; Reads the expression that follows a character.
;; In: HL = the character's address
;; Out: Flags = <IS_NUMBER> is set for a number; Value = the value, if the program runs; A = 0; HL = the address of the
;; character after it
EvaluateAfter = $25

;; Reads the expression at <TextPointer>.
;; Out: Flags = <IS_NUMBER> is set for a number; Value = the value, if the program runs; A = 0; HL = the address of the
;; character after it
Restart28 = $28

;; Makes room at the end of the workspace.
;; In: BC = the count of bytes
;; Out: carry = set if there was room; DE = the first of them; HL = the last; BC = the count
;; Errors: Out of memory
Restart30 = $30

;; The interrupt, at the end of each line of the picture's dots.
;;
;; The Z80 runs the copy of <DisplayFile> from $C000, and the hardware shows it, a <NEWLINE> being a `HALT`. Bit 6 of
;; its refresh address, once it is 0, interrupts. C counts the 8 lines of a character and B the lines of text.
;; In: B = the lines of text left; C = the lines of dots left in this one; HL = the line's text; A = the refresh address
;; that a line starts with; the return address = the text after the <NEWLINE>
Interrupt = $38

;; Reads an expression in brackets.
;; In: HL = the opening bracket
;; Out: A = the character after the closing one; HL = its address; <Value> = the value, if the program runs
;; Errors: Nonsense
EvaluateInBrackets = $49

;; Goes to the next character, going past the cursor only.
;; Out: A = the character; HL = <TextPointer>, its address
;; Keeps: BC, DE
AdvanceText = $52

;; The characters of the keys, by their number less 1.
PlainKeys = $6C

;; The characters of the keys with SHIFT. Those without one of their own have a graphic.
ShiftedKeys = $93

;; The words of the tokens. <FindToken> looks for them after the first byte, which is the first token that has one.
Words = $BA

;; When read, the keyboard's half rows, which the address's high byte chooses, in bits 4 to 0; bit 6 is 0 for a 60 Hz
;; television, and bit 7 is the tape's signal. That also starts the picture's vertical pulse.
KeyboardPort = $FE

;; Any port, when written, ends the vertical pulse, which is also what goes to the tape.
TapePort = $FF

;; Makes pictures, from the lower border of one on, until a key is down.
;;
;; A key counts when two pictures in a row have it, and after the one before it was up for some pictures, one for each
;; bit that is left in <Debounce>.
;; Out: C = the keyboard's half rows, bit 0 for A8 to bit 7 for A15, with a 0 for each that has a key down; B = the
;; keys, a 0 in bits 1 to 5 for one that is down, and in bit 0 for SHIFT; DE = 0
ShowPictures = $013C

;; Runs the screen's text, which makes a part of the picture.
;;
;; It returns by <Interrupt>, after the last line.
;; In: HL = the text's shown copy; A = the refresh address for its first line; B = the lines of text; MarginLines = the
;; lines of dots of the first one
ShowText = $01AD

;; The statement SAVE.
SaveStatement = $01B6

;; Goes to the next byte that <SaveStatement> or <LoadStatement> has to do, or, after the last one, starts the editor.
;; In: HL = the byte's address
;; Out: HL = the next one's; DE = the count of those after it
AdvanceOnTape = $01F8

;; The statement LOAD.
LoadStatement = $0206

;; The statement LIST: makes a line the current one, which the editor lists.
;; In: BC = the line, or 0
ListStatement = $0256

;; Finds the end of RAM, and clears it.
;;
;; Each byte from the top down gets a 1. Then each one that a `DEC` makes 0 is RAM.
;; In: HL = the last address to try; A = the high byte of the one to stop at
TestRam = $0261

;; Starts an empty line.
NewLine = $0283

;; The key down: goes to the next line of the program.
DownKey = $02D5

;; Ends the listing with empty lines, and goes on with the line that is typed.
ShowLowerLines = $02F0

;; Takes a byte out of the line.
;; In: HL = the byte
DeleteOne = $036C

;; The routines for the keys from <Key::UP> on, which give no character.
EditKeyRoutines = $0372

;; The key left: exchanges the cursor and the character before it.
;; In: HL = the cursor
LeftKey = $0382

;; The key right: exchanges the cursor and the character after it.
;; In: HL = the cursor, or for <LeftKey> two before it
RightKey = $0387

;; The key RUBOUT: takes out the character before the cursor.
;; In: HL = the cursor
RuboutKey = $0395

;; Ends the key's routine if the cursor is the line's first character.
;; Keeps: BC, HL
TestStart = $039E

;; The key up: goes to the line before in the program.
UpKey = $03A9

;; The key HOME: goes to the program's start.
HomeKey = $03B9

;; Goes on with the line before, for <LineBefore::GetLineNumber>.
LineBefore = $03BE

.scope LineBefore

;; Gets a line's number.
;; In: HL = the line; DE = the line before
;; Out: DE = the number, or that of the line before if HL is past the last line; HL = the address of its low byte
GetLineNumber = $03C2

.endscope


;; The key EDIT: copies the program's current line to the edited one.
EditKey = $03CB

;; The key NEWLINE. A line with an error stays as it is.
NewLineKey = $0408

.scope NewLineKey

;; Runs the program from a line on.
;; In: HL = the line's text
RunLine = $0444

.endscope


;; Puts the edited line into the program, in place of one with the same number. A line with nothing but a number only
;; takes the old one out.
;; In: HL = the number; HL' = the text after its digits, with any spaces that follow them
;; Errors: Out of memory
StoreLine = $04BA

;; Lists a line.
;; In: HL = the line; E = 1 if the lines before it were before the current one
;; Out: HL = the next line; E = 0 if the line is after the current one, 1 if it is before it, as it was for the
;; current one; carry = clear at the program's end, or if the screen is full
ListLine = $04F7

;; Prints a digit 0 of <PrintPlace>, or what stands for it.
;; In: E = $FF for nothing, a space, or once there was another digit, the character 0
;; Out: carry = set if there was room
PrintZero = $0546

;; Prints a digit of a number: how many times BC goes into HL.
;; In: HL = the number; BC = the place's value, negative; E = what to print for a 0, as <PrintZero> has it
;; Out: HL = what is left; E = the character 0, once a digit was printed; carry = set if there was room
PrintPlace = $054C

;; Prints a character, after which a word gets a space before it.
;; In: A = the character
;; Out: carry = set if there was room; if not, zero = set if the screen is full, or if memory is and there was an
;; error already
PrintCharacter = $0559

.scope PrintCharacter

;; Prints a character, for `RST $10`.
Print = $0560

.endscope


;; Prints a word, with a space before it if it starts with a letter or digit, and one after it if it ends so.
;; In: A = the token
;; Out: carry = set if there was room
PrintToken = $0584

;; Finds the text of a word.
;; In: A = the token
;; Out: BC = the text; carry = set if it starts with a letter or digit
;; Keeps: DE, HL
FindToken = $05A8

;; Ends the screen's text with a <NEWLINE> for each line that is left.
;;
;; It exchanges the registers, and returns so: the values for the screen are in BC and DE then.
;; In: DE' = where the text ends; B' = the lines left with this one; C' = the column
;; Out: DisplayEnd = DE = the end of the text; B = 0
FillScreen = $05C2

;; Makes room in one of the areas, by moving up all that follows. It doesn't test whether there is any.
;; In: HL = the byte that the room goes before; BC = how many bytes
;; Out: HL = the byte before the room; DE = the room's last byte; BC = 0
;; Keeps: A
MakeRoom = $05D5

;; Changes the pointers from <VariablesStart> to <DisplayEnd> that are past a place, as what follows it moves.
;; In: HL = the place; BC = by how much, which can be negative
;; Out: HL = the place; DE = the old end of the screen's text; BC = the bytes from the one to the other, both included
;; Keeps: A
MovePointers = $05DF

;; Finds a line, or the first one after it.
;; In: HL = the number
;; Out: HL = the line; DE = the one before, or the program's start; BC = the number; zero = set if it has that number
FindLine = $060A

;; Compares a line's number, and leaves HL at the line.
;; In: HL = the line; BC = the number
;; Out: zero = set if it is the one; carry = set if the line's is lower
;; Keeps: BC, DE
CompareLineNumber = $061C

;; Finds the end of a line or a variable.
;; In: HL = the line or the variable
;; Out: DE = the next one; BC = the length; HL = as it was
FindNext = $0624

;; The statement CLEAR: takes out the variables, but for the <VARIABLES_END>.
ClearStatement = $065B

;; Takes the bytes from DE up to HL out of an area.
;; In: DE = the first byte; HL = the first one that stays
;; Out: HL = the place where they were
ReclaimUpTo = $0663

;; Takes bytes out of an area, by moving down all that follows them.
;; In: HL = the first byte; BC = how many
;; Out: HL = the place where they were
Reclaim = $0666

;; Reads the digits of a number.
;; In: HL = <TextPointer>, the first character
;; Out: HL' = Value = the number, 0 if there are no digits; carry = set if it is above 32767; <TextPointer> = after it
ReadNumber = $0679

;; Prints a number, with nothing before it but a minus.
;; In: BC = the number
;; Out: carry = set if there was room
;; Keeps: DE, HL
PrintNumber = $06A1

;; Prints a line's number, with spaces before it, up to four characters.
;; In: HL = the line
;; Out: HL = the address of its number's low byte; carry = set if there was room
;; Keeps: DE
PrintLineNumber = $06BF

;; Loads the place for PRINT, or returns from the routine that calls it, if the program isn't running.
;; Out: DE' = where the next character goes; BC' = its line and column
;; Keeps: A, BC, DE
LoadPrintPlace = $06E0

;; Prints the value of an expression.
;; In: Value = the value; Flags = <IS_NUMBER> has its type
;; Errors: Out of screen, Out of memory
PrintValue = $06F1

;; Ends a line of the screen.
;; Errors: Out of screen, Out of memory
PrintNewLine = $071B

;; Reports that the screen is full.
ScreenFull = $0725

;; Goes on to the next of a line's four parts, for a comma in PRINT.
;; Errors: Out of screen, Out of memory
PrintComma = $0727

;; Stores the place for the next PRINT.
;; In: DE' = where the next character goes; BC' = its line and column
StorePrintPlace = $073A

;; The statement CLS: clears the screen, which is then a <NEWLINE> only, until <FillScreen> ends it.
;; Out: HL = where the first character goes; B = <TEXT_LINES> less 1
ClearScreen = $0747

;; The keywords' entries in the table that follows, from <Token::LIST> on, each as the distance to it from here.
SyntaxOffsets = $0752

;; The syntax of LET.
LetSyntax = $076C

;; The syntax of GO TO.
GoToSyntax = $076F

;; The syntax of IF.
IfSyntax = $0773

;; The syntax of GO SUB.
GoSubSyntax = $0778

;; The syntax of STOP.
StopSyntax = $077C

;; The syntax of RETURN.
ReturnSyntax = $077F

;; The syntax of FOR.
ForSyntax = $0782

;; The syntax of NEXT.
NextSyntax = $0789

;; The syntax of PRINT.
PrintSyntax = $078D

;; The syntax of INPUT.
InputSyntax = $0790

;; The syntax of DIM.
DimSyntax = $0794

;; The syntax of REM.
RemSyntax = $079B

;; The syntax of RUN.
RunSyntax = $079E

;; The syntax of LIST.
ListSyntax = $07A1

;; The syntax of POKE.
PokeSyntax = $07A4

;; The syntax of RANDOMISE.
RandomiseSyntax = $07A9

;; The syntax of LOAD.
LoadSyntax = $07AC

;; The syntax of SAVE.
SaveSyntax = $07AF

;; The syntax of CONTINUE.
ContinueSyntax = $07B2

;; The syntax of CLEAR.
ClearSyntax = $07B5

;; The syntax of CLS.
ClsSyntax = $07B8

;; The syntax of a keyword that doesn't exist.
UnusedSyntax = $07BB

;; Checks the line that is typed, or runs a line's statement, or assigns the answer to INPUT.
;; In: HL = the text's first character
;; Out: ErrorPosition = the character that isn't BASIC, or 0
;; Errors: those of the statement
CheckLine = $07BE

;; Reads the next item of a statement's syntax: an operand or a token. Each operand's routine returns to it.
NextItem = $0809

;; The routines for the kinds of operands, in the order of `SyntaxClass`, each as the distance to it from here.
OperandOffsets = $0836

;; Checks that a statement ends here. While it runs, this only returns, and otherwise the check of the line is done.
;; In: HL = <TextPointer>
;; Errors: Nonsense
EndOfStatement = $083D

;; A last operand that is a number or left out, for 0; then the statement's routine.
NumberOrZero = $0850

;; A variable to assign to, which need not be there yet.
;; Out: AssignedVariable = its name in the text, if the program runs
;; Errors: Nonsense
VariableToAssign = $086A

;; The expression of LET, and the assignment.
;; Errors: Nonsense, and those of the expression and of <Assign>
ExpressionToAssign = $0885

;; The variable of FOR, NEXT or DIM: a letter.
;; In: A = the character; HL = its address
;; Out: AssignedVariable = its address
;; Errors: Nonsense
LoopVariable = $089E

;; Reads a number.
;; Out: Value = the number, if the program runs
;; Errors: Nonsense
GetNumber = $08A8

.scope GetNumber

;; Reports the character at HL as the first that isn't BASIC, unless there was one before.
;; In: HL = its address
;; Keeps: BC, DE, HL
Nonsense = $08AE

.endscope


;; The statement IF: does the statement after THEN if the number isn't 0.
IfStatement = $08B9

;; The statement FOR: starts a loop.
;;
;; The variable grows to 7 bytes: the value, the limit, and the number after this line's. The loop always runs once, as
;; only NEXT tests the limit.
;; In: BC = the first value
;; Errors: Nonsense, Out of memory
ForStatement = $08C4

;; The statement NEXT: adds 1, and goes on after the FOR unless the value is then above the
;; limit.
;; Errors: Variable not found, NEXT without FOR
NextStatement = $08F9

;; The statement RANDOMISE: sets <RandomSeed>, from the pictures counted if it is given 0.
RandomiseStatement = $0923

;; The statement STOP.
;; Errors: STOP
StopStatement = $092E

;; The statement CONTINUE: goes on with the line of the last report that wasn't OK, or after a STOP with the next one.
ContinueStatement = $0930

;; The statement GO TO: goes on with a line, or the first one after its number.
;; In: BC = the number
;; Keeps: A, BC, DE, HL
GoToStatement = $0934

;; The statement RUN: goes to a line, and clears the variables.
RunStatement = $093D

;; The statement GO SUB: puts the number after this line's on the stack, below the return address, and goes to a line.
;; Errors: Out of memory
GoSubStatement = $0943

;; Tests whether there is room for more bytes, with what the machine's stack and the rest of the screen's text need.
;; In: BC = the bytes
;; Out: carry = set if there is
;; Keeps: A, BC
;; Errors: Out of memory
TestRoom = $094F

;; The statement RETURN: goes to the line after the last GO SUB.
;; Errors: RETURN without GO SUB
ReturnStatement = $0965

;; The statement PRINT.
;; In: HL = <TextPointer>
;; Errors: Out of screen, Out of memory, Nonsense, and those of the expressions
PrintStatement = $0972

;; The statement INPUT: starts an empty line for the answer. <NewLineKey> assigns it.
;;
;; Without room for the line it goes wrong: its return address is gone from the stack by then.
;; Errors: INPUT as a command, Out of memory
InputStatement = $099A

;; The statement POKE: writes the value's low byte to memory. That it is a number isn't checked.
;; In: BC = the address
PokeStatement = $09D1

;; Reads an expression.
;;
;; Each operator waits on the machine's stack, with its priority and the value before it, until one of the same or a
;; lower priority follows; then its routine runs.
;; In: B = 0, the priority that ends the expression; A = the first character; HL = <TextPointer>, its address
;; Out: Flags = <IS_NUMBER> is set for a number; Value = the value, if the program runs; A = 0; HL = the address of the
;; character after it
;; Errors: Nonsense, and those of the operators and functions
Evaluate = $09E1

;; The operators' priorities, from <Token::MINUS> on. An operator with a higher one goes first.
Priorities = $0AA3

;; Reads a variable, an array's element or a function, and its value if the program runs.
;; In: HL = <TextPointer>, a letter
;; Out: Value = the value; Flags = <IS_NUMBER> has its type
;; Errors: Nonsense, Variable not found, Subscript wrong, and those of the functions
ReadVariable = $0AAD

;; Looks for a variable, or an array's element.
;; In: HL = the name in the text
;; Out: Value = HL = the value; DE = the address of a number's high byte; after an error Value is as it was, or an
;; array's subscript
;; Errors: Variable not found, and Subscript wrong, also for any error in the subscript
FindVariable = $0B3B

;; The functions' names, and after each the address of its routine. A 0 ends them.
Functions = $0BC0

;; The function RND: a number from 1 to its argument.
;;
;; The seed goes to seed*77 mod 65537, and the value is 1 more than its part of 65536 times the argument, without the
;; fraction. A seed of 0 stands for 65536, but the next one is 1 too low then.
;; In: HL = the argument
;; Out: HL = the number
RandomFunction = $0BED

;; The function STR$: a number as a string.
;; In: HL = the number
;; Out: HL = the string, in the workspace
;; Errors: Out of memory
StrFunction = $0C10

;; The functions PEEK, and CODE, for a string's first character. An empty string gives 1.
;; In: HL = the address
;; Out: HL = the byte
PeekFunction = $0C24

;; The function CHR$: a string of one character.
;; In: L = its code
;; Out: HL = the string, in the workspace
;; Errors: Out of memory
ChrFunction = $0C28

;; The function TL$: a string without its first character.
;; In: HL = the string
;; Out: HL = the rest, in the same place
TailFunction = $0C38

;; Assigns a value to the variable at <AssignedVariable>, which it makes if it isn't there.
;; In: BC = the value; Flags = <IS_NUMBER> has its type
;; Out: HL = the address of a number's low byte
;; Errors: Out of memory, Subscript wrong, Variable not found (for an array that isn't there)
Assign = $0C3D

;; Makes a string of the value on the stack.
NewString = $0CA3

;; Makes a new variable, behind the variables' end, one of them.
;; In: HL = the byte after the one that ends the variables, or the first of the room in the workspace; A = the kind,
;; exclusive-or the bits 7 to 5 of a letter
;; Out: HL = the new end
FinishVariable = $0CB9

;; The statement DIM: makes an array, with all its elements 0. One with the same name before it stays, and is found
;; first.
;; In: BC = the highest subscript; A = B OR C
;; Errors: Subscript wrong, Out of memory
DimStatement = $0CD3

;; Goes on with <Restart30>, when there is room: makes it before the last byte of the edited line's area.
;; In: BC = the count of bytes, which is on the stack too
;; Out: carry = set; DE = the first of them; HL = the last; BC = the count
MakeWorkspace = $0CF3

;; Empties the workspace, after each statement.
;; Also: X_TEMP (ZX80MAN)
ClearWorkspace = $0D0A

;; Takes the bytes from <EditLine> up to HL out.
;; In: HL = the first byte that stays
;; Out: HL = the place where they were
ReclaimEditLine = $0D0D

;; Tests a character.
;; In: A = the character
;; Out: carry = set for a letter
;; Keeps: A, BC, DE, HL
IsLetter = $0D14

;; Tests a character.
;; In: A = the character
;; Out: carry = set for a letter or digit
;; Keeps: A, BC, DE, HL
IsLetterOrDigit = $0D18

;; The operators' routines, from <Token::MINUS> on, and then those for strings.
OperatorRoutines = $0D1F

;; HL - DE.
;; Errors: Number too big
Subtract = $0D39

;; HL + DE.
;; Errors: Number too big
Add = $0D3E

;; HL * DE.
;; Errors: Number too big
Multiply = $0D44

;; Multiplies two numbers without signs.
;; In: HL, DE = the numbers
;; Out: BC = the product's high word; HL = its low word; zero = set if it is below 32768
;; Keeps: DE
MultiplyUnsigned = $0D55

;; HL ** DE.
;; Errors: Number too big, for a negative DE too
Power = $0D70

;; HL / DE, without the rest.
;; Errors: Number too big, for a DE of 0 too
Divide = $0D90

;; HL AND DE, bit by bit.
AndOperator = $0DB5

;; HL OR DE, bit by bit.
OrOperator = $0DBC

;; HL = DE.
Equal = $0DC3

;; HL > DE.
Greater = $0DCC

;; HL < DE.
;; Out: HL = -1 or 0; carry = set if it is less
Less = $0DCD

;; Whether the strings at HL and DE are the same.
StringEqual = $0DD9

;; Whether the string at HL comes before the one at DE.
StringLess = $0DDE

;; Whether the string at HL comes after the one at DE.
StringGreater = $0DDF

;; Compares two strings.
;; In: HL, DE = the strings
;; Out: zero = set if they are the same; carry = set if DE's comes before HL's
CompareStrings = $0DE4

;; Takes the signs off HL and DE. It exchanges them twice, so each stays in its place.
;; Out: A = how many were negative
;; Keeps: BC
TakeSigns = $0DED

;; Negates HL. A and the flags are as before.
;; Keeps: BC, DE
Negate = $0DF6

;; The characters with the codes $00 to $3F, with 8 bytes each, a row each from the top.
Font = $0E00

;; The last error, an `ErrorCode`. IY always has this address, and many of the variables are reached through it.
ErrorNumber = $4000

;; Flags of BASIC, from <NO_LEADING_SPACE> to <RUNNING>.
Flags = $4001

;; The line that runs, or -2 for a command. GO TO puts the next one here.
LineNumber = $4002

;; The cursor's address in the edited line.
;; Also: P_PTR (ZX80MAN)
Cursor = $4004

;; The number of the line with the cursor `>`.
EditedLine = $4006

;; The variables. The program is before them.
;; Also: VARS (ZX80MAN)
VariablesStart = $4008

;; The line that is being typed, and the workspace.
;; Also: E_LINE (ZX80MAN)
EditLine = $400A

;; The screen's text: a <NEWLINE>, and up to 24 lines that end with one.
;; Also: D_FILE (ZX80MAN)
DisplayFile = $400C

;; Where the lines of <LowerLines> start in it. While a program runs, where the next character goes.
;; Also: DF_EA (ZX80MAN)
LowerLinesStart = $400E

;; The end of the screen's text, and the memory that isn't used.
;; Also: DF_END (ZX80MAN)
DisplayEnd = $4010

;; The lines at the bottom of the screen that are the editor's.
LowerLines = $4012

;; The first line of the listing.
TopLine = $4013

;; The character with the error, for the S, or 0.
;; Also: X_PTR (ZX80MAN)
ErrorPosition = $4015

;; The line that CONTINUE goes to.
ContinueLine = $4017

;; Flags of the syntax check and of INPUT, from <INPUT_MODE> to <KEYWORD_PLACE>.
InputFlags = $4019

;; The next item in a statement's syntax.
SyntaxPointer = $401A

;; The seed of RND.
RandomSeed = $401C

;; Counts the pictures up.
FrameCounter = $401E

;; The name, in the text, of the variable that is being assigned to.
AssignedVariable = $4020

;; While BASIC waits for a key, a bit set for each picture that is still to come before another key counts.
Debounce = $4022

;; The value of the last expression.
Value = $4022

;; While BASIC waits for a key, the lines of dots in the upper border, <MARGIN_50> or <MARGIN_60>.
MarginLines = $4023

;; The column for the next character, from <COLUMN_0> down.
PrintColumn = $4024

;; The lines of the screen that are left with this one: 23 in the first.
PrintLine = $4025

;; While BASIC waits for a key, the keys that were down at the last picture, as <ShowPictures> returns them.
LastKey = $4026

;; The character that BASIC is at.
TextPointer = $4026

;; The program, and the first byte after these variables.
ProgramStart = $4028

