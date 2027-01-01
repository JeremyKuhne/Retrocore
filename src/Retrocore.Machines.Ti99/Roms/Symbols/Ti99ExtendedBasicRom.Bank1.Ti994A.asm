; rom: $6000-$7FFF sha256=bc4609b3127f74ef330e658cc74eb9c52f6d8d1e4fd5b8a576510c6b5abeaed0
; data: $6000-$604F
; data: $612C-$6145
; data: $6148-$618B
; data: $6190-$6191
; data: $61F0-$61F1
; data: $620A-$620B
; data: $6228-$6229
; data: $6230-$6231
; data: $6256-$6257
; data: $6280-$6281
; data: $62A4-$62A5
; data: $62E0-$62E1
; data: $62F0-$62F1
; data: $6330-$6331
; data: $634E-$634F
; data: $6464-$6469
; data: $65A6-$65A7
; data: $66F0-$66F1
; data: $6860-$6861
; data: $688C-$688D
; data: $68AA-$68AB
; data: $6980-$6981
; data: $69A8-$6A6F
; data: $6A9A-$6A9B
; data: $6ADA-$6ADF
; data: $6B22-$6B23
; data: $6B4E-$6B4F
; data: $6B5A-$6B5B
; data: $6B66-$6B67
; data: $6CEE-$6CEF
; data: $6D04-$6D05
; data: $6D3E-$6D3F
; data: $6D86-$6D87
; data: $6DFE-$6DFF
; data: $6E20-$6E21
; data: $6E32-$6E33
; data: $6E54-$6E55
; data: $6E72-$6E73
; data: $6E86-$6E87
; data: $6E9A-$6E9B
; data: $6F80-$6F81
; data: $6FFC-$6FFF
; data: $700E-$700F
; data: $709E-$709F
; data: $70AE-$70AF
; data: $70DC-$70DD
; data: $72D2-$72D3
; data: $73AE-$73AF
; data: $73C2-$73C3
; data: $7502-$7509
; data: $7560-$7561
; data: $760A-$760B
; data: $766A-$766B
; data: $7708-$7709
; data: $778E-$778F
; data: $7A72-$7A73
; data: $7AA6-$7AA7
; data: $7CC8-$7CC9
; data: $7CD0-$7CD1
; data: $7E70-$7EA5
; data: $7FF8-$7FFF
;; The names of the TI Extended BASIC cartridge's ROM, bank 1, $6000-$7FFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu TMS9900

;; The place has room for a sign.
FORMAT_SIGN = 2

REQUEST_TRACE = 2

FILE_OFFSET = 12

RESULT_MEMORY_FULL = 28

;; The value is elsewhere, as for a parameter by reference.
SYMBOL_SHARED = 32

SCREEN_OFFSET = 96

TYPE_STRING = 101

;; A function of DEF that is being evaluated, with its parameter.
TYPE_PARAMETER = 104

CURSOR = 126

;; The character at the ends of the screen's rows, which isn't part of a line.
EDGE = 127

;; A string in quotes: the length and the characters follow.
TOKEN_QUOTED = 199

;; A number, or a string without quotes, in the same way.
TOKEN_UNQUOTED = 200

;; The GROMs' address port, behind the data port that R13 has the address of.
GROM_ADDRESS = 1026

VDP_WRITE = 16384

;; Goes back to GPL with the condition bit reset.
ConsoleClearCondition = $6A

;; Goes on with the next GPL instruction.
ConsoleNext = $70

;; The screen's last row, where lines are typed.
InputRow = $02E0

InputRowEnd = $02FE

;; The patterns of the characters as the screen has them, from code 0. Those before the space aren't there.
CharacterPatterns = $0300

;; The sprites' places, characters and colors, four bytes each.
SpriteTable = $0300

;; Ends the table of the 28 sprites.
SpriteTableEnd = $0370

;; Not 0 until DSK1.LOAD was tried.
LoadsAtStart = $0371

;; The line where RUN starts the program, in the line number table.
RunLine = $0372

;; The symbol of the subprogram that is called, until its own ones are used.
CalledSymbol = $0374

;; Not 0 once the last place of a typed line was reached: the next character there sounds a tone.
LineIsFull = $0374

;; The first symbol of the program, or of the subprogram that runs, without a function's parameter, which goes before
;; it.
OuterSymbols = $0376

;; The string of CHR$, of one character.
OneCharacter = $0378

;; The sound list of CALL SOUND.
SoundBytes = $0379

;; Where the program goes on with CON.
BreakPlace = $0382

;; The same for <CrunchCount>.
BreakCrunchCount = $0384

;; The line where the program stopped, or 0 when CON is not possible.
BreakLine = $0386

;; <ValueStack> as the program has left it.
BreakStack = $0388

;; The line for ON ERROR in the line number table, or 0.
ErrorLine = $038A

;; Where the last typed line was on the screen, for the REDO key.
RedoStart = $038C

RedoEnd = $038E

;; Where the last number that was read from a text has ended.
NumberEnd = $0390

;; The program's own symbols, while those of a subprogram are used.
ProgramSymbols = $0392

;; The address after a call, to compare it.
IoReturn = $0394

;; The same as <BreakPlace> for <LastCall> and <BasicFlags>.
BreakCall = $0396

BreakFlags = $0398

;; A subprogram's words for its parameters, while it is scanned: the end and the first.
ParameterEnd = $039A

ParameterStart = $039C

;; The block of a file that a command has opened, which an error closes, or 0.
OpenBlock = $039E

;; The two parts of the number that RND has made last.
RandomHigh = $03A0

RandomLow = $03A5

;; The same place for CALL SPRITE and the others: the sprite's number, from 1.
SpriteNumber = $03AA

;; Where the variables of INPUT are in the program.
StatementPlace = $03AA

;; What ACCEPT needs to ask again.
AcceptStart = $03AC

AcceptEnd = $03AE

;; ACCEPT's string of what can be typed: the ALLOW_ bits and the characters, and its length.
AllowedCharacters = $03B0

AcceptPlace = $03B4

AcceptWidth = $03B6

;; 1 when ACCEPT asks again. For the scan of a program it is $FF.
AcceptsAgain = $03B7

AcceptColumn = $03B8

;; 1 when SAVE has PROTECTED.
SaveProtected = $03B9

;; Not 0 when an item's number was too large.
ItemOverflow = $03BA

;; 1 when the console has small letters.
HasSmallLetters = $03BB

;; What `MoveProgram` needs: the last addresses of the program.
OldEnd = $03BC

NewEnd = $03BE

;; Where a part of the scratchpad is kept.
SavedScratchpad = $03C0

;; The sign of `PowerOf`'s result, behind the bytes of <SavedScratchpad>.
PowerSign = $03DC

CursorPattern = $03F0

;; The speeds of the sprites, four bytes each.
SpriteSpeeds = $0780

;; The colors, a byte for eight characters.
ColorTable = $0800

;; A line as tokens, or as it is listed or merged.
CrunchBuffer = $0820

;; The last typed line.
RedoLine = $08C0

;; The value stack's first address.
ValueStackStart = $0958

;; A file for the commands on programs.
ProgramFile = $0960

ListFile = $0968

;; The lowest address for the program, and for what else grows down.
LowestProgram = $0A98

;; Compares the value stack's top entry with <Fac>.
ConsoleCompareStack = $0D42

;; Compares <Arg> with <Fac>.
ConsoleCompare = $0D50

;; Takes <Fac> from the value stack's top entry.
ConsoleSubtractFromStack = $0D74

;; Takes <Fac> from <Arg>.
ConsoleSubtract = $0D7C

;; Adds <Arg> to <Fac>.
ConsoleAdd = $0D80

;; Adds the value stack's top entry to <Fac>.
ConsoleAddFromStack = $0D84

;; Multiplies <Fac> by <Arg>.
ConsoleMultiply = $0E88

;; Multiplies <Fac> by the value stack's top entry.
ConsoleMultiplyStack = $0E8C

;; Rounds <Fac> at a digit.
ConsoleRoundAt = $0F64

;; Adds 1 to a digit of <Fac>.
ConsoleRoundToDigit = $0FB2

;; Gives the result for an exponent that is out of range: 0 when it is too small, and else the largest number, with an
;; error.
ConsoleCheckRange = $0FC2

;; Divides <Arg> by <Fac>.
ConsoleDivide = $0FF4

;; Divides the value stack's top entry by <Fac>.
ConsoleDivideStack = $0FF8

;; Reads a number from a text.
ConsoleConvert = $11B2

;; Makes a word of <Fac>.
ConsoleToInteger = $12B8

;; Looks for a name in the symbols, and goes to the address in the word after the call without one.
ConsoleFindSymbol = $15E0

;; The same from a symbol on.
ConsoleFindSymbolFrom = $15E6

;; Reads a byte of VDP RAM, whose address is in the word that the one after the call has the address of.
ConsoleReadVdpIndirect = $187C

;; Reads a byte of VDP RAM.
ConsoleReadVdp = $1880

;; Puts a string's owner before it.
ConsoleSetStringOwner = $18AA

;; Writes a word to VDP RAM.
ConsoleWriteVdpWord = $18AE

;; Loads R8, the token, and R9, the subroutine stack's address, from the scratchpad for a routine of BASIC.
ConsoleLoadState = $1E7A

;; Keeps them there again.
ConsoleSaveState = $1E8C

;; Keeps <SubroutineStack>.
ConsoleSaveStack = $1E90

;; Constants. The first is the version too. A write to $6000 or $6002 selects the bank at $7000, whatever is written.
;; <REQUEST_TRACE> is taken from here too.
Two = $6000

Seven = $6002

;; The SCAN_ bits that a new statement clears, in the second byte.
StatementBits = $6004

Forty = $6006

Hundred = $6008

;; The key FCTN in a row of the keyboard.
FctnKey = $600A

Zero = $600C

;; The first word of a number that is 1.
NumberOne = $600E

;; The routines for `XML $70` and on.
RoutineTable = $6010

;; The routines for `XML $80` and on.
RoutineTable2 = $6030

;; Looks for the memory expansion: `XML FIND_RAM`.
;; Out: RamTop = the last address for a program, or 0 without the expansion
;; Uses: R0
FindRam = $6050

;; Makes a string of a number, `XML NUMBER_TO_STRING`, with `NumberToString` in the second bank.
;; Also: CNS (TIEA81)
NumberToStringForGpl = $6070

;; Makes tokens of a typed line, or of the items of INPUT, `XML CRUNCH`, with `Crunch` in the second bank.
;; Entry: InBank2 = calls the routine in R2 in the second bank for GPL
CrunchForGpl = $6076

.scope CrunchForGpl

InBank2 = $607A

.endscope


;; Reads a byte of the text at R6 in VDP RAM. This routine and <ReadSourceRam> are what the console's conversion
;; of numbers gets in R3 from <NumberConstant> to read with. Nothing uses <ReadSourceGrom>.
;; Out: R6 = the next address; R8 = the byte
ReadSourceVdp = $60AE

;; The same in GROM.
ReadSourceGrom = $60C0

;; The same in the CPU's memory.
ReadSourceRam = $60D0

;; Takes the value stack's top entry to <Arg>.
;; Uses: R5, R6
PopToArg = $60D4

;; Puts GPL's address on its subroutine stack.
;; Uses: R4
PushGromAddress = $60F2

;; Takes GPL's address from its subroutine stack.
;; Uses: R4
PopGromAddress = $610E

;; Compares <Arg> with <Fac>, two numbers, like the console's routine, but with the return address in R3.
Compare = $6126

;; What each character from the space on can be in a line, for `Crunch`.
CharacterKinds = $612C

ColonKinds = $6146

;; The kind of a string's value, in a word for <ValueType>.
StringMark = $6188

Six = $618A

;; Looks for the name in <Fac> among the symbols, `XML FIND_SYMBOL`.
;; Out: GplStatus = condition when it is there; Fac = the symbol's address
;; Entry: SetCondition = goes back to GPL with the condition bit set
FindSymbolForGpl = $618C

.scope FindSymbolForGpl

SetCondition = $6192

.endscope


;; Moves the strings together, `XML COLLECT_STRINGS`.
;; Also: COMPCT (TIEA81)
CollectStringsForGpl = $619C

;; Makes room for a string, `XML GET_STRING_SPACE`.
;; Also: GETSTR (TIEA81)
GetStringSpaceForGpl = $61A2

;; Finds a variable's value, `XML FIND_VALUE`.
FindValueForGpl = $61A8

;; Gives a variable its value, `XML ASSIGN_VALUE`.
;; Also: ASSGNV (TIEA81)
AssignValueForGpl = $61AE

;; Reads a name, and finds its symbol, `XML READ_NAME`.
ReadNameForGpl = $61B4

;; Puts <Fac> on the value stack, `XML PUSH_VALUE`.
;; Also: VPUSH (TIEA81)
PushValueForGpl = $61BA

;; Runs a routine of the ROM for GPL with the parser's registers, which are saved after it.
;; In: R6 = the routine
;; Entry: Call = with the parser's registers loaded, and the return address in R7
CallForGpl = $61BE

.scope CallForGpl

Call = $61C8

.endscope


;; Finds where a variable, an element of an array, or a parameter has its value.
;; In: Fac = the symbol's address; R8 = the token after the name
;; Out: ValueType = 0 for a number, whose address is in StringAddress, or $65 for a string: then Fac = where its address
;;   is, StringAddress = its address, and StringLength = its length; R8 = the next token
FindValue = $61DC

;; Stops: a string where a number has to be, or the other way round.
Mismatch = $630C

;; Reads a name from the program, and finds its symbol.
;; In: R8 = the first character
;; Out: Fac = the symbol's address; R8 = the token after the name
ReadName = $6312

;; Gives a variable its value.
;; In: Fac = the value; the value stack's top = what <FindValue> says of the variable
;; Out: R6 = the string's address, unless it was the variable's already
AssignValue = $6334

;; Skips the token that is the next byte in GPL, by <GetCharacterForGpl>, or stops when the program has another.
;; Also: NEXT (TIEA81)
SkipToken = $6400

;; Gets the next token or character of the program, `XML GET_TOKEN`.
;; Out: CurrentToken = the token
GetCharacterForGpl = $6410

;; A return that nothing uses.
Unused3 = $641C

;; Writes a byte to VDP RAM at the address in a variable, which the word after the call names.
;; In: R1 = the byte, in the high half
;; Entry: WriteVdp = to the address in R4
WriteVdpIndirect = $641E

.scope WriteVdpIndirect

WriteVdp = $6422

.endscope


;; Gets a number's value.
;; In: StringAddress = its address, in the memory expansion or in VDP RAM
;; Out: Fac = the number
;; Uses: R0, R1, R2, R3, R5
LoadNumber = $6434

;; A return that nothing uses.
Unused4 = $6462

;; The size of three entries of the value stack.
ThreeEntries = $6464

;; What <Execute> puts on the stack for a statement: <Execute::AfterStatement>.
EndAddress = $6466

;; Stops when the subroutine stack is full.
StackOverflow = $6468

;; Evaluates an expression, `XML PARSE_UP_TO`. The byte after it in GPL is the token that ends the expression: operators
;; with a smaller token than that aren't taken either.
;; Out: Fac = the value; CurrentToken = the token after it
ParseForGpl = $6470

;; Evaluates an expression. The word after the call has the token that ends it, as in <ParseForGpl>, in the high byte.
;; Its low byte isn't used here, and often is a constant for something else.
;; Out: Fac = the value; R8 = the token after it
;; Entry: Value = the return address is on the stack; CallGpl = goes on with the routine of GPL at R7; GplRoutine = the
;; same for its place in <GplRoutines>, with $8000
Parse = $6480

.scope Parse

Value = $648A

GplRoutine = $64A8

CallGpl = $64B0

.endscope


;; Goes on with an expression after GPL has done a part, `XML CONTINUE_BASIC`.
ContinueForGpl = $64C4

;; Goes on with an expression after a value: with the next operator, or back to the caller of <Parse> when the token
;; ends the expression.
;; Entry: Go = runs the routine in R7; ReturnToGpl = returns to GPL behind the byte that the stack's address has;
;; CheckRange = a syntax error for a larger token
Continue = $64C8

.scope Continue

CheckRange = $64E6

Go = $64F2

ReturnToGpl = $64F4

.endscope


;; Runs a program, or the statements of a typed line, `XML RUN_PROGRAM`.
;; In: LinePointer = two bytes on from the line's entry in the line number table; ProgramPointer = the text of a typed
;; line
;; Entry: NextForGpl = goes on with the next statement, `XML RUN_STATEMENT`; Statement = the same; Line = runs the line
;; of <LinePointer>
Execute = $6500

.scope Execute

Line = $650E

Statement = $6542

NoClear = $6576

AfterStatement = $65A6

NextForGpl = $65CC

.endscope


;; Ends a statement, or stops when there is more than the statement should have.
;; Entry: Return = goes back to the address on the stack
CheckEnd = $65D6

.scope CheckEnd

Return = $65E6

.endscope


;; Skips the rest of a statement: DEF, DIM and OPTION BASE, which the scan before the program has read.
;; Entry: Rest = the same, with the next token first
SkipStatement = $65F0

.scope SkipStatement

Rest = $6624

.endscope


;; Goes back to the ROM from a routine of GPL that <Parse> or <Execute> has called, `XML RETURN_TO_ROM`.
ReturnFromGpl = $6630

;; Stops the program at a breakpoint or by CLEAR, unless ON BREAK NEXT was used.
;; Entry: Clear = for CLEAR
Breakpoint = $6636

.scope Breakpoint

Clear = $6644

.endscope


;; Stops with an error.
;; Entry: Stop = with the error in R0; Request = asks GPL for what <BasicError> says
SyntaxError = $664E

.scope SyntaxError

Stop = $6652

Request = $6656

.endscope


;; END, STOP and SUB: the program ends.
StatementEnd = $665E

;; Has GPL show the warning for a number that is too large, and goes on with the expression after it.
;; Entry: Call = has GPL do what <BasicError> says, and returns to the address in R11, plus 2
WarnOverflow = $6662

.scope WarnOverflow

Call = $666C

.endscope


;; Has GPL show the line's number for TRACE.
Trace = $6672

;; The operator &, which is GPL's.
Concatenate = $667E

;; A number in the program, as characters.
NumberConstant = $6684

;; ON ERROR, ON WARNING and ON BREAK are GPL's.
;; Entry: Warning = for ON WARNING; Break = for ON BREAK
OnError = $66C4

.scope OnError

Warning = $66CA

Break = $66D0

.endscope


;; GO TO and GO SUB with a space.
StatementGo = $66D6

;; ON, with GOTO or GOSUB: the count goes to R3.
;; Entry: BadValue = stops with an error; Stop = with the one in R0; GoWord = for what is after GO; ToError = stops
StatementOn = $66DA

.scope StatementOn

BadValue = $670A

Stop = $670E

GoWord = $671A

ToError = $6738

.endscope


;; GOSUB: the value stack keeps the place after the statement.
;; Entry: Save = with the count for ON in R3
StatementGosub = $673A

.scope StatementGosub

Save = $673C

.endscope


;; GOTO: finds the line, and goes on there.
;; Entry: Check = with the count for ON in R3; Find = the same with the token C9 already seen
StatementGoto = $675C

.scope StatementGoto

Check = $675E

Find = $6764

.endscope


BadStatement = $67F0

;; Stops because of a RETURN without GOSUB.
NoGosub = $67F2

;; RETURN: takes entries from the value stack up to the one of a GOSUB or of an error.
StatementReturn = $67F8

;; The kind of a subprogram's entry on the value stack, in a word.
SubprogramKind = $6860

;; Looks for the end of a statement.
;; In: R8 = the token
;; Out: equal = set at the end: of the line, or a token from ELSE to !
CheckStatementEnd = $6862

;; Looks for the end of a line in the same way.
CheckLineEnd = $6872

;; A function of the program is GPL's.
CallFunction = $687C

;; A variable's value.
Variable = $6884

;; IF.
;; Entry: SkipThen = skips statements up to an ELSE
StatementIf = $68A6

.scope StatementIf

SkipThen = $68FA

.endscope


;; LET, or a statement that starts with a name. Several variables with commas between them can get the value.
;; Entry: BadName = stops because of a function's name; ToError = with a syntax error
StatementLet = $6948

.scope StatementLet

BadName = $6970

ToError = $69A4

.endscope


;; The statements' routines, for the tokens from $80 on. One of GPL's has a place in <GplRoutines>, with $8000.
StatementRoutines = $69A8

LastStatementEntry = $69FC

;; The routines of what a value can start with, for the tokens from ( on.
ValueRoutines = $69FE

;; The operators' routines, for the tokens from & on.
OperatorRoutines = $6A54

;; The comparisons for less, greater and equal, and those that are two of them.
;; Entry: Greater = for greater; Equal = for equal; Decide = goes to R12's part of the answers
Less = $6A70

.scope Less

Greater = $6A7E

Equal = $6A8E

Decide = $6AB0

GreaterEqual = $6AB4

.endscope


;; The parts of the answers, from <Less::GreaterEqual> on.
AnswerTable = $6ADA

;; Compares two strings for <Less>. The one before the operator is on the value stack.
CompareStrings = $6AE0

;; The operators +, -, * and /.
;; Entry: Do = runs the console's routine in R2 for the value stack's top and <Fac>; ToContinue = goes on with the
;; expression; Subtract, Multiply and Divide = for the other three
Add = $6B1E

.scope Add

Do = $6B28

ToContinue = $6B42

Subtract = $6B4A

Multiply = $6B56

Divide = $6B62

.endscope


;; Stops when one of <Fac> and the value stack's top is a string and the other a number.
;; Out: equal = set for strings
;; Uses: R6
CheckSameKind = $6B6E

;; Puts <Fac> on the value stack, and evaluates the second value of an operator. The word after the call is as for
;; <Parse>.
;; Out: Fac = the second value
ParseSecond = $6B9C

;; Puts <Fac> on the value stack in VDP RAM. A string that belongs to nobody belongs to the stack's entry then.
;; In: Fac = the value
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7
;; Entry: MemoryFull = stops because there is no room; Stop = with the error in R0; ToStackOverflow = stops because of
;; the subroutine stack
PushValue = $6BAA

.scope PushValue

MemoryFull = $6C1A

Stop = $6C1E

ToStackOverflow = $6C26

.endscope


;; Takes the value stack's top entry to <Fac>, `XML POP_VALUE`. A string of a variable can have moved, so that its
;; address is read again; one that belonged to the entry belongs to nobody again.
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7
;; Entry: Return = returns to the address in R0; Empty = stops because the stack is empty
;; Also: VPOP (TIEA81)
PopValue = $6C2A

.scope PopValue

Return = $6C6C

Empty = $6C6E

.endscope


;; Gets the next token or character of the program, from the memory expansion or VDP RAM.
;; Out: R8 = the character, in the high half; R10 = where one more can be read at; status = the character compared with
;;   0
;; Entry: FromVdp = from VDP RAM
GetCharacter = $6C74

.scope GetCharacter

FromVdp = $6C7A

.endscope


;; Reads a word of VDP RAM at the address in a variable, which the word after the call names.
;; Out: R1 = the word; R3 = the address
;; Entry: ReadVdpWord = at the address in R3
ReadVdpWordIndirect = $6C9A

.scope ReadVdpWordIndirect

ReadVdpWord = $6C9E

.endscope


;; Writes the word in R1 to VDP RAM at R4.
;; Out: R4 = the address with the bit for writing
WriteVdpWord = $6CB2

;; Reads a word of the memory expansion, which can be at an odd address, at the address in a variable, which the word
;; after the call names.
;; Out: R1 = the word; R3 = the address
;; Entry: ReadRamWord = at the address in R3
ReadRamWordIndirect = $6CCA

.scope ReadRamWordIndirect

ReadRamWord = $6CCE

.endscope


;; Writes the word in R1 to the memory expansion at R4.
WriteRamWord = $6CD8

;; The operator ^, with `PowerOf` in the second bank.
RaiseToPower = $6CE2

;; ABS.
;; Entry: ToContinue = goes on with the expression
FunctionAbs = $6CFA

.scope FunctionAbs

ToContinue = $6D12

.endscope


;; ATN, and the others that the second bank has a routine for.
FunctionAtn = $6D16

;; COS.
FunctionCos = $6D1C

;; EXP.
FunctionExp = $6D22

;; INT.
FunctionInt = $6D28

;; LOG.
FunctionLog = $6D2E

;; SGN.
;; Entry: ToMismatch = stops because of a string; ToSyntaxError = with a syntax error
FunctionSgn = $6D34

.scope FunctionSgn

ToMismatch = $6D5C

ToSyntaxError = $6D60

.endscope


;; SIN.
FunctionSin = $6D64

;; SQR.
FunctionSqr = $6D6A

;; TAN.
;; Entry: Function = for the function whose routine in the second bank is in R2; Call = runs that for <Fac>
FunctionTan = $6D70

.scope FunctionTan

Function = $6D74

Call = $6D8C

.endscope


;; Makes sure of room on both stacks for the second bank's routines, which don't look at it.
;; Entry: Return = takes the return address from the stack
CheckStacks = $6DC0

.scope CheckStacks

Return = $6DEC

.endscope


;; The operators AND, OR and XOR, which take the values' integers bit by bit, and NOT.
;; Entry: PutArg = the answer is in <Arg>; PutInteger = in <Fac>; Or, Xor = for these operators; Not = for NOT
And = $6DFA

.scope And

PutArg = $6E0E

PutInteger = $6E14

Or = $6E1C

Not = $6E2E

Xor = $6E50

.endscope


;; An expression in parentheses.
;; Entry: ToContinue = goes on with the expression
Parentheses = $6E68

.scope Parentheses

ToContinue = $6E7E

.endscope


;; The sign - before a value.
;; Entry: CheckNumber = stops because of a string, or goes on
UnaryMinus = $6E82

.scope UnaryMinus

CheckNumber = $6E8C

.endscope


;; The sign + before a value.
UnaryPlus = $6E96

;; Makes integers of the value stack's top and <Fac>.
;; Out: Arg = the second one; Fac = the first one
;; Entry: ToBadValue, ToMismatch, ToSyntaxError = stops
GetIntegers = $6E9E

.scope GetIntegers

ToBadValue = $6ECA

ToMismatch = $6ECE

ToSyntaxError = $6ED2

.endscope


;; A few small things for GPL, `XML DO_TASK`. The byte after it says which: 0 skips the token after that, 1 evaluates an
;; argument up to a comma, 2 makes <Fac> an integer between the byte and the word after that, and 3 finds the line of
;; <Fac>.
;; Entry: Start = where it starts; ToSyntaxError, ToMismatch = stops
DoTask = $6ED6

.scope DoTask

ToSyntaxError = $6EDA

ToMismatch = $6EDE

Start = $6EE2

.endscope


;; Moves a part of the memory expansion to a lower address, `XML MOVE_DOWN`. A length of 0 would be one of 65536.
;; In: Arg = the length; $8316 = from; $8300 = to
MoveDown = $6F98

;; Gets the next character of a typed line that isn't a space.
;; Out: R1 = the character
;; Entry: Get = with the return address in R0
GetNextCharacter = $6FAC

.scope GetNextCharacter

Get = $6FAE

.endscope


;; Gets the next character of a typed line from the screen.
;; Out: R1 = the character without <SCREEN_OFFSET>, in the high half, or 0 at the end
GetScreenCharacter = $6FBA

;; Puts the length of the text that `Crunch` has just put before it.
;; In: R5 = the length's place; $830A = the text's end
;; Uses: R0, R1, R3, R8
PutLength = $6FE2

Unused5 = $6FFC

CommonCrc = $6FFE

;; FOR. The loop has four entries on the value stack: from the bottom the limit, the step, the place of the statement
;; after this one, and the variable, whose kind says that they are a loop's, with <CrunchCount>.
;; Entry: ToSyntaxError, ToMismatch, BadName, BadStep = stops
StatementFor = $7000

.scope StatementFor

ToMismatch = $70F2

BadName = $70F6

BadStep = $70FA

ToSyntaxError = $70FE

.endscope


;; Takes another loop from the value stack, for <NextOfLoop>.
DropLoop = $721C

;; Stops because of a NEXT without its FOR. The entry stays on the stack.
;; Entry: Stop = when the stack is empty
NoLoop = $7224

.scope NoLoop

Stop = $7228

.endscope


;; NEXT: adds the step to the loop's variable, and goes back to the statement after FOR unless that is behind the limit.
;; Entry: NextLoop = looks for the loop at the stack's top
NextOfLoop = $7230

.scope NextOfLoop

NextLoop = $7234

.endscope


;; Makes room for symbols, `XML MAKE_ROOM`.
;; In: Fac = the number of bytes
;; Out: GplStatus = condition when there is no room
;; Also: MEMCHK (TIEA81)
MakeRoom = $72CE

;; Makes room between the symbols and the strings, which move down when there isn't enough. The word after the call is
;; where to go when there is no room.
;; In: Fac = the number of bytes
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R10, R12
;; Entry: ToMemoryFull = stops
GetRoom = $72D8

.scope GetRoom

ToMemoryFull = $7368

.endscope


;; Makes room for a string under the others. A string has the address of the word with its address before it, or 0, then
;; its length, its characters and the length again.
;; In: StringSize = the string's length
;; Out: NewString = the address of the first character
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R12
GetStringSpace = $736C

;; Moves the strings together to the highest addresses, without those that belong to nobody.
;; Out: StringTop, ValueStackLimit = the strings' new place
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7
CollectStrings = $73D8

;; A string in quotes in the program.
StringConstant = $7442

;; Makes a number of an integer, `XML TO_FLOAT`.
;; In: Fac = the integer
;; Out: Fac = the number
;; Uses: R0, R1, R3, R4, R5, R6
;; Also: CIF (TIEA81)
IntegerToFloat = $74AA

;; Where GPL goes after one of its subprograms for CALL: `XML CONTINUE_BASIC` at the start of the third GROM.
SubprogramReturn = $7502

;; The bits of a subprogram's symbol, and of a variable's, whose first bytes these words have.
RunningBit = $7504

FunctionBit = $7506

SharedBit = $7508

;; CALL: finds the subprogram, and gives it its arguments.
;; Entry: Missing = has GPL look for it on the cards; Stop = stops with the error in R0; Defined = one of the program's;
;; ToSyntaxError, ToArgumentError = stops; ArgumentDone = the value of an argument is assigned; CheckNext = looks at the
;; token after an argument; GoAfterLast = after the last argument
StatementCall = $750A

.scope StatementCall

Defined = $75A0

Missing = $75D4

Stop = $75D8

ArgumentDone = $75DE

CheckNext = $75E8

ToSyntaxError = $7640

GoAfterLast = $7648

ToArgumentError = $764C

.endscope


;; An element of an array as an argument, for <StatementCall>: shared with the subprogram when nothing follows it.
Element = $7744

;; Goes to the subprogram after its arguments, for <StatementCall>.
;; Entry: CheckEnd = the token after ) is there; Checked = stops unless the status says equal; ArgumentError =
;; stops
EnterSubprogram = $77B4

.scope EnterSubprogram

CheckEnd = $77B8

Checked = $77BC

.endscope


;; Gets a subprogram's parameter ready for a new value.
;; In: R7 = its place in the subprogram's list
;; Out: R5 = the parameter's symbol; R6 = the symbol's first word, without <SYMBOL_SHARED>; R7 = the next place
;; Uses: R1, R3, R4, R12
GetParameter = $787E

;; SUBEND and SUBEXIT: goes back to the statement after CALL.
StatementSubend = $78D2

;; Finds the subprograms that the program calls, after the scan of it: its own ones, or GPL's, which get a symbol then.
;; In: $830A = the names after CALL, a list like the symbols
;; Out: R3 = 0, or <RESULT_MEMORY_FULL>
ResolveCalls = $7946

;; Moves the screen up by a row, and clears the last one, `XML SCROLL_SCREEN`.
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
;; Also: SCROLL (TIEA81)
ScrollScreen = $7ADA

;; Copies bytes in VDP RAM, twelve at a time in the registers from R0 to R5.
;; In: R9 = to; R10 = from; R12 = how many
;; Uses: R0, R1, R2, R3, R4, R5, R7, R8, R9, R10, R12
CopyInVdp = $7B10

;; Things for LIST, PRINT and others, `XML DO_SCREEN`. The byte after it says which: 0 is <FindWord>, 1 <PutBlanks>, 2
;; <PutCharacters>, and 3 clears a part of the memory expansion, whose address and length are in the scratchpad words
;; that the next two bytes name.
DoScreenTask = $7B48

;; Puts characters on the screen or in a file's record.
;; In: StringAddress = the characters; $8302 = how many; $8308 = to; $8317 = what is added to them
;; Out: StringAddress, $8308 = the places after them; $8302 = 0
;; Entry: Finish = saves the place in R4; Return = returns to the address in R5
PutCharacters = $7B72

.scope PutCharacters

Finish = $7B9C

Return = $7BA8

.endscope


;; Puts blanks up to a column.
;; In: $8303 = the column; $8306 = the column where it starts; $8308 = to; $8317 = <SCREEN_OFFSET>, or 0 for a file,
;;   whose block is at $8304
;; Out: $8306 = the new column; $8308 = the place after them
PutBlanks = $7BAA

;; Finds the word of a token in GROM, for LIST.
;; In: Fac = `LanguageWords` there; CurrentToken = the token
;; Out: $8352 = the word's address; StringAddress = its length; Fac = the token in the first byte
FindWord = $7BFE

;; Reads through the program before it runs, `XML SCAN_PROGRAM`: names need symbols, and FOR and NEXT have to match. It
;; returns to GPL for the names, and for the statements that GPL has a routine for: behind the address that
;; <BasicServices> has meanwhile, by a number of `Ti99ExtendedBasic.asm`'s table.
;;
;; The byte after the instruction says what to do: 0 starts the scan, 1 goes on after GPL did its part, and 2 scans a
;; typed line.
;; Entry: CheckLine = looks for the next line; End = the program's end; Then = goes on with a statement after THEN or
;; ELSE; Statement = with the next one; NextToken = with the next token; Exit = returns to GPL with R3
ScanProgram = $7C56

.scope ScanProgram

CheckLine = $7C7A

End = $7C82

Statement = $7CDC

Routines = $7D84

Then = $7DF4

NextToken = $7E32

Exit = $7E5E

.endscope


;; The statements that the scan has a routine for.
ScanRoutines = $7E70

;; The tokens that a statement after SUBEND can have.
AllowedTable = $7EA0

;; <ReadProgram> with other variables, `XML READ_PROGRAM_AT`: from `Fac + 10` to `Fac + 14`, with the length in `Fac +
;; 12`.
ReadProgramAt = $7EA6

;; Reads bytes from the memory expansion to the scratchpad, `XML READ_PROGRAM`.
;; In: ValueType = from; StringAddress = how many
;; Out: StringLength = the bytes; StringAddress = 0
;; Entry: Copy = with the addresses of these variables in R2, R3 and R1
ReadProgram = $7EB4

.scope ReadProgram

Copy = $7EC0

.endscope


;; <WriteProgram> with other variables, `XML $8D`: to `Scratchpad + 2`, how many in `Scratchpad + 8`, and from the place
;; in <StringSize>.
WriteProgramAt = $7ECA

;; Writes bytes from the scratchpad to the memory expansion, `XML WRITE_PROGRAM`.
;; In: ValueType = to; StringAddress = how many; StringLength = their place in the scratchpad
;; Out: StringAddress = 0
;; Entry: Copy = with the addresses of these variables in R2, R3 and R1
WriteProgram = $7ED8

.scope WriteProgram

Copy = $7EE4

.endscope


;; Takes a line's text out of the program, `XML DELETE_TEXT`.
;; In: LinePointer = the line's entry in the line number table
;; Uses: R1, R2, R3, R4, R5, R7, R8, R9
DeleteText = $7EF4

;; Moves bytes to a higher address, in the memory expansion or else in VDP RAM, `XML MOVE_UP`.
;; In: Arg = how many; $8306 = the last address to move to; $8300 = the last one from which
;; Uses: R1, R3, R5, R7
;; Entry: Move = with these in R1, R5 and R3
MoveUp = $7F7E

.scope MoveUp

Move = $7F8A

.endscope


;; Copies bytes from VDP RAM to the CPU's memory, `XML VDP_TO_RAM`.
;; In: ValueType = from; StringLength = to; StringAddress = how many
;; Also: VGWITE (TIEA81)
VdpToRam = $7FC0

;; Copies bytes from the CPU's memory to VDP RAM, `XML RAM_TO_VDP`.
;; In: $8358 = to; $8354 = from; $8356 = how many
;; Also: GVWITE (TIEA81)
RamToVdp = $7FDA

Unused6 = $7FF8

Bank1Crc = $7FFE

;; The scratchpad's address.
;; Also: PAD (TIEA81)
Scratchpad = $8300

;; How many bytes a string needs, in a word.
StringSize = $830C

;; The constants' place for `EvaluateOdd`, and a count.
Coefficients = $8312

;; The strings' first address, the highest: they grow down.
StringTop = $8318

;; The FORMAT_ bits of the text, 0 for the shortest one.
TextFormat = $831A

;; The strings' next free address, where the value stack has to end.
ValueStackLimit = $831A

;; The last string that was made.
NewString = $831C

;; The places before the point and from the point on, as they were given.
PlacesBefore = $831C

PlacesAfter = $831E

;; The start of the statement that runs.
StatementStart = $831E

;; The digits before and after the point that these leave.
DigitsBefore = $8320

;; The place on the screen that is read or written.
ScreenPlace = $8320

;; What the ROM wants of `ServeRom`, in the second byte, or its error for `ShowRomError` in the first.
BasicError = $8322

DigitsAfter = $8322

BasicRequest = $8323

;; <ValueStack> when it is empty.
ValueStackBase = $8324

;; The address of `ServeRom` for the ROM.
BasicServices = $8326

;; The address of `ProgramServices` for the ROM.
GplRoutines = $8328

;; The line's end on the screen, or in a file's record.
InputEnd = $832A

;; The program's next byte.
ProgramPointer = $832C

;; The line's address in the line number table, two bytes on while a program runs.
LinePointer = $832E

;; The line number table's start, whose last entry is the program's first line.
FirstLine = $8330

;; The line number table's last byte. The two are the same without a program.
LastLine = $8332

;; The next DATA item, or 0 in the first byte when there are no more.
DataPointer = $8334

;; The DATA line's address in the line number table.
DataLine = $8336

;; Where the console's GROM has the constants for the ROM's functions.
FunctionConstants = $8338

;; The first of the subprograms that the program has or calls.
FirstSubprogram = $833A

;; The first open file's block.
FirstFile = $833C

;; The first symbol, of the program or of the subprogram that runs.
SymbolTable = $833E

;; The first free byte below the symbols.
SymbolsEnd = $8340

;; The token or character that was read last.
CurrentToken = $8342

;; The arrays' first subscript, 0 or 1.
OptionBase = $8343

;; Not 0 while a program runs.
ProgramRuns = $8344

;; The FLAG_ bits.
BasicFlags = $8345

;; How often <CrunchBuffer> got another line, in a word: a FOR in a line that isn't there any more is no good.
CrunchCount = $8346

;; The value stack's entry of the subprogram that runs, or 0.
LastCall = $8348

;; The value: a number of eight bytes, or a string.
Fac = $834A

ValueType = $834C

StringAddress = $834E

StringLength = $8350

;; An error of the console's arithmetic, or 0.
FloatError = $8354

;; The length of a name that is looked for.
NameLength = $8359

;; The text of a number, for `NumberToString`: a space or the sign, and the digits.
TextStart = $8359

;; The other value.
Arg = $835C

;; Where a string is copied from.
StringSource = $8366

TextEnd = $836B

;; The value stack's top entry.
ValueStack = $836E

;; VDP RAM's last address for BASIC.
MemoryTop = $8370

DataStack = $8372

SubroutineStack = $8373

KeyboardNumber = $8374

KeyCode = $8375

JoystickY = $8376

JoystickX = $8377

RandomByte = $8378

VdpTimer = $8379

;; The number of the last sprite that moves.
MovingSprites = $837A

;; The video chip's status, as the console's interrupt has read it.
VdpStatus = $837B

GplStatus = $837C

CharacterBuffer = $837D

ScreenRow = $837E

ScreenColumn = $837F

;; The last address for a program in the expansion memory, or 0 without that.
RamTop = $8384

;; The first free byte below the program and the numbers in the expansion memory.
RamEnd = $8386

;; Not 0 while the ROM takes the program from the expansion memory.
RunsInRam = $8389

;; The data stack's place for the count of an array's subscripts.
SubscriptCount = $83B0

RandomSeed = $83C0

;; The address of the sound list that plays.
SoundList = $83CC

SoundTimer = $83CE

;; Counts up to the time when the console blanks the screen.
ScreenTimer = $83D6

;; The sound chip's port.
SoundPort = $8400

;; Also: VDPRD (TIEA81)
VdpReadData = $8800

;; Also: VDPWD (TIEA81)
VdpWriteData = $8C00

GromContinue = $A000

GromSubprograms = $A026

GromWordLists = $CB00

