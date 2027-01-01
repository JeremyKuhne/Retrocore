; rom: $7000-$7FFF sha256=98a2875c8b14b5e0882fd29c0e7ddddda5592ab67ef0d8fffe63e9c6664d51fb
; data: $7000-$7015
; data: $748E-$7491
; data: $7538-$7539
; data: $755C-$755D
; data: $7564-$7565
; data: $757A-$757B
; data: $75D4-$75D5
; data: $75E6-$75E7
; data: $762E-$762F
; data: $7648-$7649
; data: $7652-$7653
; data: $769E-$769F
; data: $76A8-$76A9
; data: $76E0-$76E1
; data: $7704-$7705
; data: $7716-$7717
; data: $7720-$7721
; data: $7758-$7759
; data: $7762-$7763
; data: $7816-$7817
; data: $782C-$782D
; data: $7862-$7863
; data: $786C-$786D
; data: $7892-$7893
; data: $78B8-$78B9
; data: $78CA-$78CB
; data: $7922-$7923
; data: $7934-$7935
; data: $7992-$7993
; data: $79A0-$79A1
; data: $79AC-$79AD
; data: $79CC-$79CD
; data: $7C1C-$7C1D
; data: $7FC8-$7FED
; data: $7FFA-$7FFF
;; The names of the TI Extended BASIC cartridge's ROM, bank 2, $7000-$7FFF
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

;; The sign of <PowerOf>'s result, behind the bytes of <SavedScratchpad>.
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

.scope FindRam

Found = $606A

.endscope


;; Makes a string of a number, `XML NUMBER_TO_STRING`, with <NumberToString> in the second bank.
;; Also: CNS (TIEA81)
NumberToStringForGpl = $6070

;; Makes tokens of a typed line, or of the items of INPUT, `XML CRUNCH`, with <Crunch> in the second bank.
;; Entry: InBank2 = calls the routine in R2 in the second bank for GPL
CrunchForGpl = $6076

.scope CrunchForGpl

InBank2 = $607A

.endscope


;; Reads a byte of the text at R6 in VDP RAM. This routine and <ReadSourceRam> are what the console's conversion
;; of numbers gets in R3 from <NumberConstant> to read with. Nothing uses <ReadSourceGrom>.
;; Out: R6 = the next address; R8 = the byte
ReadSourceVdp = $60AE

.scope ReadSourceVdp

ToWord = $60BC

.endscope


;; The same in GROM.
ReadSourceGrom = $60C0

;; The same in the CPU's memory.
ReadSourceRam = $60D0

;; Takes the value stack's top entry to <Arg>.
;; Uses: R5, R6
PopToArg = $60D4

.scope PopToArg

NextByte = $60E8

.endscope


;; Puts GPL's address on its subroutine stack.
;; Uses: R4
PushGromAddress = $60F2

.scope PushGromAddress

Return = $610C

.endscope


;; Takes GPL's address from its subroutine stack.
;; Uses: R4
PopGromAddress = $610E

;; Compares <Arg> with <Fac>, two numbers, like the console's routine, but with the return address in R3.
Compare = $6126

;; What each character from the space on can be in a line, for <Crunch>.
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

.scope FindValue

KindKnown = $6202

NotShared = $6210

CheckArray = $6214

InVdp = $622C

PutAddress = $6232

Return = $6236

Function = $623C

String = $6240

FindString = $6246

PutLength = $6268

Array = $626E

NextSubscript = $6274

CheckBase = $62AA

FromZero = $62B6

AddSubscript = $62B8

GoSyntaxError = $62CE

LastSubscript = $62D2

AddOffset = $62F6

StringElement = $62FC

BadSubscript = $6304

Stop = $6308

.endscope


;; Stops: a string where a number has to be, or the other way round.
Mismatch = $630C

;; Reads a name from the program, and finds its symbol.
;; In: R8 = the first character
;; Out: Fac = the symbol's address; R8 = the token after the name
ReadName = $6312

.scope ReadName

NextCharacter = $6320

.endscope


;; Gives a variable its value.
;; In: Fac = the value; the value stack's top = what <FindValue> says of the variable
;; Out: R6 = the string's address, unless it was the variable's already
AssignValue = $6334

.scope AssignValue

OldFreed = $6360

SetOwner = $6374

SetAddress = $637E

Return = $6388

CopyString = $638A

NextCharacter = $63B6

Number = $63CE

NextByte = $63EA

InRam = $63F4

NextRamByte = $63F8

.endscope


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

.scope LoadNumber

NextByte = $6452

NextRamByte = $645A

.endscope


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

Token = $6492

GplRoutine = $64A8

CallGpl = $64B0

ToGplRoutine = $64C2

.endscope


;; Goes on with an expression after GPL has done a part, `XML CONTINUE_BASIC`.
ContinueForGpl = $64C4

;; Goes on with an expression after a value: with the next operator, or back to the caller of <Parse> when the token
;; ends the expression.
;; Entry: Go = runs the routine in R7; ReturnToGpl = returns to GPL behind the byte that the stack's address has;
;; CheckRange = a syntax error for a larger token
Continue = $64C8

.scope Continue

Compare = $64D8

CheckRange = $64E6

Go = $64F2

ReturnToGpl = $64F4

NoOperator = $64FA

ToReturn = $64FE

.endscope


;; Runs a program, or the statements of a typed line, `XML RUN_PROGRAM`.
;; In: LinePointer = two bytes on from the line's entry in the line number table; ProgramPointer = the text of a typed
;; line
;; Entry: NextForGpl = goes on with the next statement, `XML RUN_STATEMENT`; Statement = the same; Line = runs the line
;; of <LinePointer>
Execute = $6500

.scope Execute

Line = $650E

Traced = $6514

Statement = $6542

Column0 = $6546

NoClear = $6576

CheckToken = $6588

Token = $658E

AfterStatement = $65A6

NextLine = $65AE

Empty = $65C4

EndOfLine = $65C8

NextForGpl = $65CC

ToStatement = $65D0

ToClear = $65D2

ToTrace = $65D4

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

CheckToken = $65F4

Next = $6602

Other = $660A

String = $6618

Rest = $6624

LineNumber = $662A

.endscope


;; Goes back to the ROM from a routine of GPL that <Parse> or <Execute> has called, `XML RETURN_TO_ROM`.
ReturnFromGpl = $6630

;; Stops the program at a breakpoint or by CLEAR, unless ON BREAK NEXT was used.
;; Entry: Clear = for CLEAR
Breakpoint = $6636

.scope Breakpoint

Stop = $663E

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

.scope NumberConstant

Convert = $66A6

.endscope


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

Comma = $66F0

BadValue = $670A

Stop = $670E

CheckGo = $6710

GoWord = $671A

OneWord = $6726

CheckGosub = $6730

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

NextLine = $677E

Before = $6792

Different = $6798

InVdp = $679C

NextInVdp = $67A6

SkipAddress = $67BA

DifferentInVdp = $67C4

NotFound = $67C8

Found = $67CE

NextNumber = $67DA

AfterWord = $67EA

.endscope


BadStatement = $67F0

;; Stops because of a RETURN without GOSUB.
NoGosub = $67F2

;; RETURN: takes entries from the value stack up to the one of a GOSUB or of an error.
StatementReturn = $67F8

.scope StatementReturn

NotGosub = $6822

Error = $6838

Again = $685C

.endscope


;; The kind of a subprogram's entry on the value stack, in a word.
SubprogramKind = $6860

;; Looks for the end of a statement.
;; In: R8 = the token
;; Out: equal = set at the end: of the line, or a token from ELSE to !
CheckStatementEnd = $6862

.scope CheckStatementEnd

Return = $6870

.endscope


;; Looks for the end of a line in the same way.
CheckLineEnd = $6872

.scope CheckLineEnd

Return = $687A

.endscope


;; A function of the program is GPL's.
CallFunction = $687C

;; A variable's value.
Variable = $6884

;; IF.
;; Entry: SkipThen = skips statements up to an ELSE
StatementIf = $68A6

.scope StatementIf

Condition = $68AA

CheckElse = $68D0

GoToLine = $68DA

Do = $68DE

NoStatement = $68EC

SkipThen = $68FA

NextToken = $6904

NotElse = $6910

NotIf = $691A

CheckLine = $6928

Next = $692E

SkipNumber = $6934

SkipString = $693A

.endscope


;; LET, or a statement that starts with a name. Several variables with commas between them can get the value.
;; Entry: BadName = stops because of a function's name; ToError = with a syntax error
StatementLet = $6948

.scope StatementLet

NextVariable = $694C

BadName = $6970

Assign = $6978

End = $6980

AssignNext = $6982

Done = $69A0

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

CheckEqual = $6A82

TwoSigns = $6A88

Equal = $6A8E

WithEqual = $6A90

Compare = $6A92

Level = $6A9A

Decide = $6AB0

GreaterEqual = $6AB4

IsEqual = $6AB6

False = $6AB8

NotEqual = $6ABC

True = $6ABE

PutAnswer = $6AC2

LessEqual = $6AD0

IsLess = $6AD2

IsGreater = $6AD6

.endscope


;; The parts of the answers, from <Less::GreaterEqual> on.
AnswerTable = $6ADA

;; Compares two strings for <Less>. The one before the operator is on the value stack.
CompareStrings = $6AE0

.scope CompareStrings

ShorterKnown = $6AFC

NextCharacter = $6B00

CompareLengths = $6B1A

.endscope


;; The operators +, -, * and /.
;; Entry: Do = runs the console's routine in R2 for the value stack's top and <Fac>; ToContinue = goes on with the
;; expression; Subtract, Multiply and Divide = for the other three
Add = $6B1E

.scope Add

Do = $6B28

ToContinue = $6B42

Overflow = $6B46

Subtract = $6B4A

Multiply = $6B56

Divide = $6B62

.endscope


;; Stops when one of <Fac> and the value stack's top is a string and the other a number.
;; Out: equal = set for strings
;; Uses: R6
CheckSameKind = $6B6E

.scope CheckSameKind

ToMismatch = $6B8E

Number = $6B92

Return = $6B9A

.endscope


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

NextByte = $6BC4

SetOwner = $6BE8

CheckRoom = $6BF2

Sixteen = $6BF6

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

NextByte = $6C46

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

FromRam = $6C8E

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

;; The operator ^, with <PowerOf> in the second bank.
RaiseToPower = $6CE2

;; ABS.
;; Entry: ToContinue = goes on with the expression
FunctionAbs = $6CFA

.scope FunctionAbs

Argument = $6D04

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

PutSign = $6D58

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

Overflow = $6DBC

.endscope


;; Makes sure of room on both stacks for the second bank's routines, which don't look at it.
;; Entry: Return = takes the return address from the stack
CheckStacks = $6DC0

.scope CheckStacks

Return = $6DEC

Enough = $6DF0

ToMemoryFull = $6DF2

ToStackOverflow = $6DF6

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

FromStart = $6F02

NextLine = $6F0A

NotThere = $6F26

PutLine = $6F2A

Integer = $6F30

BadValue = $6F64

Argument = $6F74

Comma = $6F80

.endscope


;; Moves a part of the memory expansion to a lower address, `XML MOVE_DOWN`. A length of 0 would be one of 65536.
;; In: Arg = the length; $8316 = from; $8300 = to
MoveDown = $6F98

.scope MoveDown

NextByte = $6FA4

.endscope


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

.scope GetScreenCharacter

End = $6FDE

.endscope


;; Puts the length of the text that <Crunch> has just put before it.
;; In: R5 = the length's place; $830A = the text's end
;; Uses: R0, R1, R3, R8
PutLength = $6FE2

Unused5 = $6FFC

CommonCrc = $6FFE

;; The bits of the format for <NumberToString>, as words.
ShowPlus = $7000

ShowExponent = $7002

LongExponent = $7004

;; For the digits of an integer.
PowersOfTen = $7006

Ten = $700C

;; Characters for the text. An asterisk fills a field that is too small.
SpaceCharacter = $7010

AsteriskCharacter = $7011

PointCharacter = $7012

ExponentCharacter = $7013

ZeroCharacter = $7014

;; Makes a text of a number: the shortest one, or for an image of USING.
;; In: Fac = the number; $8355 = the FORMAT_ bits, 0 for the shortest text; $8356 = the places before the point; $8357 =
;;   the places from the point on
;; Out: $8355 = the text's place in the scratchpad; $8356 = its length
;; Entry: Zero = the text for 0; Failed = puts asterisks in the field
NumberToString = $7016

.scope NumberToString

Failed = $718A

Zero = $71EC

.endscope


;; Rounds <Fac> to a number of digits, for the text.
;; In: R1 = the digit; R7, R13 = from <GetExponent>
;; Out: R7, R13 = new ones
RoundDigits = $7246

;; Gets a number's exponent.
;; Out: R7 = 1 when the first byte has two digits, or 0; R13 = the exponent for 10; status = R13 compared with 0
GetExponent = $72CA

;; Adds the number's digits to the text.
;; In: R3 = how many places there are at most, plus 1; R4 = the digits before the point, plus 1, or 0 for none; R6 = the
;;   text's end
;; Out: R6 = the new end; R12 = the point's place
;; Entry: Done = returns to the address on the stack
PutDigits = $72E6

.scope PutDigits

Done = $732A

.endscope


;; Adds the exponent to the text: E, the sign, and two or three digits.
;; In: R13 = the exponent; R6 = the text's end
PutExponent = $7330

;; Adds the five digits of an integer to the text.
;; In: R13 = the integer; R6 = the text's end
;; Out: R6 = the new end
;; Uses: R0, R12, R13
PutInteger = $7398

;; Adds a point and zeros to the text.
;; In: R0 = the number of zeros, plus 1
;; Entry: PutZeros = without the point
PutPoint = $73B2

.scope PutPoint

PutZeros = $73BC

.endscope


;; Puts the sign in front of the first digit of the text, and ends it.
;; Entry: MoveSign = returns after the sign is there; R1 = the sign; R6 = its place
EndShortest = $73C4

.scope EndShortest

MoveSign = $73C8

.endscope


;; Takes the zeros at the end off the text, and an integer's point too.
;; In: R6 = the text's end; R10 = 0 when there is no fraction; R12 = the point's place
;; Entry: Start = here
DropZeros = $7406

.scope DropZeros

Start = $7408

.endscope


;; Ends the text for an image: the point's place is fixed.
;; Entry: Failed = puts asterisks in the field
EndImage = $741A

.scope EndImage

Failed = $7440

.endscope


;; Gives the text's place and length.
;; In: R6 = the text, up to a 0
FinishText = $746A

;; The first word of a number that is 100.
HundredWord = $748E

;; The first byte of a number under 1, and the largest one for <Sine>.
FractionByte = $7490

SineLimit = $7491

;; Raises the number at the value stack's top to a power, for the operator ^.
;; In: Fac = the power
;; Out: Fac = the result; FloatError = 0 without an error
;; Entry: Return = returns to the address on the stack
PowerOf = $7492

.scope PowerOf

Return = $752A

.endscope


;; e to the power of <Fac>. The part after the point of its logarithm to 10 goes through a quotient of polynomials, and
;; the rest is the exponent.
Exponential = $75CA

;; The natural logarithm of <Fac>, by a quotient of polynomials for a number between the tenth's root and that of 10.
Logarithm = $76C2

;; Changes <Fac>, x, to x P(x x) for a polynomial, whose constants' place is in the word after the call.
EvaluateOdd = $7782

;; Changes <Fac>, x, to P(x) for a polynomial.
Evaluate = $779A

;; Changes <Fac>, x, to P(x x) for a polynomial.
;; Entry: Square = with the constants' place in <Coefficients>; Start = for P(x)
EvaluateEven = $77A6

.scope EvaluateEven

Square = $77AA

Start = $77B8

.endscope


;; Changes <Fac>, x, to (x - 1) / (x + 1).
MinusOneOverPlusOne = $77FC

;; Takes a half from <Fac>.
;; Entry: Return = returns to the address on the stack
SubtractHalf = $7822

.scope SubtractHalf

Return = $7836

.endscope


;; The square root of <Fac>: a first value from a quotient of polynomials, and then Newton's way.
SquareRoot = $783A

;; The cosine of <Fac>: the sine of a quarter of a circle more.
Cosine = $78B2

;; The sine of <Fac>.
Sine = $78C0

;; The tangent of <Fac>: the sine divided by the cosine.
Tangent = $7940

;; The arctangent of <Fac>.
Arctangent = $797C

;; The greatest integer that isn't greater than <Fac>.
;; Out: Fac = the integer; FloatError = 0; $8375 = the number's first byte
Integer = $79EC

;; Reads a constant in the console's GROM, whose place there is in the word after the call.
;; Out: Fac = the constant
ConstantToFac = $7A6A

;; The same for <Arg>.
;; Entry: ConstantTo = for the address in R0; Read = with the constant's place in R3
ConstantToArg = $7A70

.scope ConstantToArg

ConstantTo = $7A74

Read = $7A76

.endscope


;; Saves a part of the scratchpad in VDP RAM, and puts the return address in R10 on the stack.
SaveScratchpad = $7A90

;; Puts the return address in R10 on the subroutine stack.
;; Out: R9 = the stack's address
PushReturn = $7AB2

;; Gives the scratchpad its part back, and returns to the address on the stack.
;; Entry: PopReturn = without that
RestoreScratchpad = $7AC4

.scope RestoreScratchpad

PopReturn = $7AE0

.endscope


;; Puts <Fac> on the value stack.
PushNumber = $7AF2

;; Takes the value stack's top to <Fac>.
;; Entry: PopTo = to the address in R2
PopNumber = $7B16

.scope PopNumber

PopTo = $7B1A

.endscope


;; Exchanges <Fac> with the value stack's top.
ExchangeNumber = $7B34

;; Gets a number's exponent for 10, for <Logarithm>.
;; Out: $8376 = the exponent; R3 = 1 when the first byte has two digits, or 0; zero = set for one digit
GetTenExponent = $7B64

;; Makes tokens of a typed line, or of the items of INPUT, in <CrunchBuffer>. A character goes to the routine that R7
;; has for what is there: the start of a word, or the inside of a name, a number or a text.
;;
;; The byte after the instruction in GPL is 0 for a line, and else for items.
;; In: ScreenPlace = the text on the screen; InputEnd = its end; $830A = where the tokens go
;; Out: CurrentToken = their length; BasicError = what is wrong, in the second byte, or 0; Fac = the line's number, or
;;   0; $8310 = one more for each comma between items
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
;; Entry: PutNext, Next, KeepNumbers, NoLineNumbers = the parts of it that the characters' routines go back to
Crunch = $7B88

.scope Crunch

NoLineNumbers = $7BDC

KeepNumbers = $7BE0

PutNext = $7BE4

Next = $7BE8

.endscope


;; The routine for characters of a remark. All of them are kept but the spaces at the end.
RemarkText = $7C02

;; The routine for the start of a word or a sign.
;; Entry: Text = a text up to the next quote; TextToken = the same with the token in R8; Number = b *R6; OneSign = for a
;; sign of one character; AddCharacter = looks for a word with one more character; FindWord = looks for the word that
;; was put; NotFirst = stops with a syntax error; ToEnd = puts R8, and ends; Finish = the end of the line
WordStart = $7C1E

.scope WordStart

Text = $7C6A

TextToken = $7C6E

Number = $7C86

NotFirst = $7C88

ToEnd = $7C8C

Finish = $7C94

OneSign = $7CB0

AddCharacter = $7CB4

FindWord = $7CBE

Special = $7D6C

.endscope


;; The routine for characters of a text in quotes. Two quotes are one in the text.
;; Entry: EndText = puts the text's length, and goes on with R7
QuotedText = $7DE2

.scope QuotedText

EndText = $7E00

.endscope


;; The routine for characters of a name or a word.
;; Entry: ToText = for a text in quotes
NameText = $7E06

.scope NameText

ToText = $7E1E

.endscope


;; The routine for what is after an item in quotes: a comma, or the end.
AfterItem = $7E28

;; The routine for what is after a text in quotes of IMAGE: only the end.
;; Entry: NotEnded = stops with a syntax error when the status isn't equal
AfterImage = $7E2E

.scope AfterImage

NotEnded = $7E36

.endscope


;; A space in an item without quotes: it belongs to the item when something else follows it.
;; Entry: PutNext = goes on with it
ItemSpace = $7E38

.scope ItemSpace

PutNext = $7E58

.endscope


;; The routine for characters of an item without quotes. IMAGE can have commas in it.
;; Entry: EndItem = the end by a comma; Comma = puts the comma
ItemText = $7E5A

.scope ItemText

EndItem = $7E6C

Comma = $7E70

.endscope


;; The routine for the start of an item.
;; Entry: Constant = starts a text without quotes; ToPutNext = goes on
ItemStart = $7E7A

.scope ItemStart

Constant = $7E94

ToPutNext = $7EA4

.endscope


;; The routine for characters of a name after CALL or SUB.
;; Entry: Back = ends the text before this character; End = the same at the line's end
CallName = $7EA6

.scope CallName

Back = $7EB0

End = $7EB4

.endscope


;; The routine for the start of a name after CALL or SUB.
CallNameStart = $7EC2

;; Starts a number.
NumberStart = $7ED4

;; The routine for characters of a number. A sign can only be after the E.
;; Entry: OnlyOnce = stops with a syntax error when the status isn't equal
NumberText = $7EDE

.scope NumberText

OnlyOnce = $7F00

.endscope


;; The routine for a number that is a line's.
;; Entry: NoNumber = something else is there
LineNumber = $7F08

.scope LineNumber

NoNumber = $7F28

.endscope


;; The routine for what is after the device's name of LIST: a colon.
AfterDevice = $7F2C

;; Ends with an error: the line is too long.
;; Entry: BadLineNumber, Syntax = with another one; Finish = without one
TooLong = $7F40

.scope TooLong

BadLineNumber = $7F48

Syntax = $7F4C

Finish = $7F50

.endscope


;; Goes back by a character on the screen, but for those at the rows' ends.
;; Out: ScreenPlace = the last character's place
BackUp = $7F54

;; Puts a byte with the tokens.
;; In: R4 = the byte's address, R8's low byte
;; Entry: Return = returns
PutByte = $7F6E

.scope PutByte

Return = $7F8A

.endscope


;; Reads a line's number from the screen.
;; In: R8 = the first character
;; Out: R0 = the number, or 0 without one; R8 = 0 after a number, and unchanged without one
;; Uses: R1, R2, R3
ReadLineNumber = $7F8C

;; The words that can have lines' numbers after them.
LineNumberTokens = $7FC8

;; The words with a routine of their own in <WordStart>, which is that far behind <WordStart::Special>.
SpecialTokens = $7FD6

;; Makes a capital of a small letter.
;; In: R0 = the character's kind; R8 = the character
MakeCapital = $7FEE

Unused7 = $7FFA

Bank2Crc = $7FFE

;; The scratchpad's address.
;; Also: PAD (TIEA81)
Scratchpad = $8300

;; How many bytes a string needs, in a word.
StringSize = $830C

;; The constants' place for <EvaluateOdd>, and a count.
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

;; The text of a number, for <NumberToString>: a space or the sign, and the digits.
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

