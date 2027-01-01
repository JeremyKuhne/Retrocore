; rom: $C000-$FFFF sha256=4b650a78149b1c679224621473594c0e15b97a0113bbe73c0c8d51ef14bfb77e
; data: $C000-$C005
; data: $C03F-$C051
; data: $C0CC-$C0D2
; data: $C1F8-$C1F8
; data: $C231-$C231
; data: $C283-$C283
; data: $C2F0-$C2F0
; data: $C32E-$C32E
; data: $C49E-$C49E
; data: $C4F8-$C4F8
; data: $C521-$C521
; data: $C57F-$C57F
; data: $C592-$C592
; data: $C6D1-$C6D1
; data: $C7F5-$C7F5
; data: $C865-$C865
; data: $C8D5-$C8D5
; data: $C943-$C943
; data: $C951-$C951
; data: $CB23-$CB32
; data: $CB4F-$CB59
; data: $CBEB-$CBEB
; data: $CC5B-$CE66
; data: $CED1-$CED1
; data: $CF81-$CF81
; data: $CF85-$CF85
; data: $CF89-$CF89
; data: $CF8D-$CF8D
; data: $CF91-$CF91
; data: $CF95-$CF95
; data: $CF99-$CF99
; data: $CF9D-$CF9D
; data: $CFA1-$CFA1
; data: $CFA5-$CFA5
; data: $CFA9-$CFA9
; data: $CFF2-$D00C
; data: $D02B-$D02B
; data: $D076-$D076
; data: $D092-$D092
; data: $D0CA-$D0DB
; data: $D11A-$D11A
; data: $D150-$D150
; data: $D169-$D169
; data: $D16F-$D16F
; data: $D174-$D174
; data: $D17B-$D17B
; data: $D190-$D1E9
; data: $D217-$D217
; data: $D22B-$D22B
; data: $D2C9-$D2C9
; data: $D37A-$D37A
; data: $D3C9-$D3C9
; data: $D3D1-$D3D1
; data: $D446-$D446
; data: $D464-$D464
; data: $D4B6-$D4B6
; data: $D543-$D558
; data: $D592-$D592
; data: $D65B-$D65B
; data: $DAFB-$DAFB
; data: $DB77-$DB88
; data: $DBAA-$DBAA
; data: $DE01-$DEBA
; data: $DF30-$DF34
; data: $DFDC-$DFE9
; data: $E354-$E675
; data: $EA64-$EA64
; data: $EC19-$EC19
; data: $EC2C-$EC37
; data: $EC61-$EC61
; data: $EC69-$EC69
; data: $F166-$F166
; data: $F188-$F188
; data: $F19C-$F19C
; data: $F1E8-$F1E9
; data: $F224-$F232
; data: $F2A6-$F2A6
; data: $F2AD-$F2AD
; data: $F2CD-$F2CD
; data: $F6A8-$F6A8
; data: $F8E4-$F8E4
; data: $F8ED-$F8ED
; data: $F8F4-$F8F4
; data: $F8FE-$F8FE
; data: $F94E-$F94E
; data: $F970-$F970
; data: $F996-$F996
; data: $F9A6-$F9A6
; data: $F9B2-$F9B2
; data: $F9B6-$F9B6
; data: $F9EF-$F9EF
; data: $FA04-$FA04
; data: $FA3D-$FA3D
; data: $FA44-$FA44
; data: $FAB6-$FAB6
; data: $FABD-$FABD
; data: $FAC9-$FAC9
; data: $FFFD-$FFFF
;; The names of the CPC 464's Locomotive BASIC, $C000-$FFFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu Z80

;; The input file uses its buffer.
USES_INPUT = 1

;; The output file uses its buffer.
USES_OUTPUT = 2

;; The buffers are there.
IS_ALLOCATED = 4

;; The rows of a character's matrix.
ROWS = 8

;; The number of the error of a file that isn't open.
NOT_OPEN = 14

;; The numbers of the errors, which ERR gives, with their messages.
.scope Error

;; `Improper argument`.
IMPROPER_ARGUMENT = 5

;; `Line does not exist`.
NO_SUCH_LINE = 8

.endscope

.scope EventFlag

;; The subroutine's RETURN will tell the firmware that the event is done.
NOT_DONE = 128

.endscope

;; The bits of a number's format, from USING.
.scope Format

;; The number doesn't fit.
TOO_LONG = 1

;; Commas between the thousands.
COMMAS = 2

;; The currency's sign before the number.
CURRENCY = 4

;; A sign for a positive number too.
SIGN = 8

;; The sign after the number.
SIGN_AFTER = 16

;; Asterisks in place of the spaces before the number.
ASTERISKS = 32

;; An exponent.
EXPONENT = 64

;; The format comes from USING, DEC$ or ROUND's places.
FIXED = 128

.endscope

;; The codes of the functions, after <Token::FUNCTION>. The ones up to <Function::VAL> have one argument, the ones from
;; <Function::EOF> to <Function::DERR> have none, but RND an optional one, and the ones from <Function::BIN> on read
;; their arguments themselves.
.scope Function

;; `ABS`.
ABS = 0

;; `VAL`.
VAL = 29

;; `EOF`.
EOF = 64

;; `DERR`, from BASIC 1.1 on.
DERR = 73

;; `BIN$`.
BIN = 113

.endscope

;; The tokens of statements, operators and the words that belong to statements. In a program each has one byte.
.scope Token

;; The colon between statements.
END_OF_STATEMENT = 1

;; `AFTER`.
AFTER = 128

;; `ELSE`.
ELSE = 151

;; `GO TO`.
GO_TO = 160

;; `THEN`.
THEN = 235

;; `+`.
PLUS = 244

;; A function: its `Function` code follows.
FUNCTION = 255

.endscope

;; The types of values, which are the bytes that a value takes in a variable too.
.scope Type

;; A number from -32768 to 32767, with the low byte first.
INTEGER = 2

;; A string: its length, and its address.
STRING = 3

;; A real number: four bytes from the lowest, and the exponent.
REAL = 5

.endscope

;; The prompt: AUTO.
.scope Prompt

;; 0 to keep all spaces in a program's lines; anything else, which a program can poke, makes the tokenizer leave them
;; out.
PackSpaces = $AC00

.endscope

;; Three bytes for each of BASIC 1.0's hooks: a RET, which a program can replace with a jump.
.scope Hooks

;; Before `Ready`.
BeforePrompt = $AC01

;; When an error is raised.
BeforeError = $AC04

;; For a statement whose token isn't known.
UnknownStatement = $AC07

;; For a function whose token isn't known.
UnknownFunction = $AC0A

;; For an operand that isn't known.
UnknownOperand = $AC0D

;; Before each token is made.
Tokenize = $AC10

;; Before each token becomes text.
List = $AC13

;; Before a keyword is looked for.
FindKeyword = $AC16

;; For a token without a keyword in LIST.
UnknownToken = $AC19

.endscope


;; Where <Prompt::IsAutomatic> and the variables after it are.
PROMPT_VARIABLES = $AC1C

.scope Prompt continued

;; Not 0 while AUTO gives the line numbers.
IsAutomatic = $AC1C

;; AUTO's next line number.
AutomaticLine = $AC1D

;; The distance of AUTO's line numbers.
AutomaticStep = $AC1F

.endscope


;; Where <Streams::Output> and the variables after it are.
STREAMS_VARIABLES = $AC21

;; The streams, and where the printer and the screen are in their lines.
.scope Streams

;; The stream for output: 0 to 7 for a window, 8 for the printer and 9 for the file.
Output = $AC21

;; The stream for input: 0 to 7 for a window and 9 for the file.
Input = $AC22

;; The printer's column, from 1.
PrinterColumn = $AC23

;; The characters in a line of the printer, from WIDTH; 255 for no limit.
PrinterWidth = $AC24

;; The column in the output file, from 1.
FileColumn = $AC25

.endscope


;; Where <Loops::IsNext> and the variables after it are.
LOOPS_VARIABLES = $AC26

;; FOR and WHILE.
.scope Loops

;; Not 0 if the loop's variable takes its step before the comparison with the end; 0 at FOR.
IsNext = $AC26

;; FOR's first value.
Start = $AC27

;; What follows FOR's NEXT, or its variable in NEXT's list. Its address tells the loops apart.
NextText = $AC2C

;; The line of the WEND.
WendLine = $AC2E

.endscope


;; Where <Events::Flags> and the variables after it are.
EVENTS_VARIABLES = $AC30

;; ON BREAK, ON SQ, AFTER and EVERY.
.scope Events

;; What happened while events ran: the bits are <EventFlag::NOT_DONE> and those after it.
Flags = $AC30

;; ON BREAK's `EventReturn`.
Break = $AC31

;; The statement that ESC broke, where RETURN goes back.
BreakStatement = $AC32

;; Where ON BREAK GOSUB goes; 0 for nowhere.
BreakRoutine = $AC34

;; The fifth byte of the firmware's block for the break event.
BreakBlock = $AC36

;; The three channels' event blocks for ON SQ, each the firmware's event block and an `EventReturn`.
SoundBlocks = $AC38

;; The four timers' blocks for AFTER and EVERY, each the firmware's ticker block, its event block and an
;; `EventReturn`.
TimerBlocks = $AC5C

.endscope


;; Where <Console::InputLine> and the variables after it are.
CONSOLE_VARIABLES = $ACA4

;; The line that was typed.
.scope Console

;; The line from the keyboard or from a file, with a 0 after it.
InputLine = $ACA4

.endscope


;; Where <Errors::Line> and the variables after it are.
ERRORS_VARIABLES = $ADA6

;; The last error, CONT and ON ERROR GOTO.
.scope Errors

;; The line of the last error, for ERL; 0 for none.
Line = $ADA6

;; The statement of the last error, for RESUME.
Statement = $ADA8

;; The last error, for ERR.
Number = $ADAA

.endscope


;; Where <Errors::ContinueStatement> and the variables after it are.
CONTINUE_VARIABLES = $ADAB

.scope Errors continued

;; Where CONT goes on; 0 if it can't.
ContinueStatement = $ADAB

;; The line that CONT goes on in.
ContinueLine = $ADAD

;; Where ON ERROR GOTO goes; 0 for nowhere.
Handler = $ADAF

;; Not 0 while the program handles an error, until RESUME.
IsHandling = $ADB1

.endscope


;; Where <Sounds::Channels> and the variables after it are.
SOUNDS_VARIABLES = $ADB2

;; What SOUND, ENV and ENT give to the firmware.
.scope Sounds

;; SOUND's channels; the 9 bytes from here on are the firmware's sound block.
Channels = $ADB2

;; SOUND's volume envelope.
VolumeEnvelope = $ADB3

;; SOUND's tone envelope.
ToneEnvelope = $ADB4

;; SOUND's period.
Period = $ADB5

;; SOUND's noise period.
Noise = $ADB7

;; SOUND's volume.
Volume = $ADB8

;; SOUND's duration.
Duration = $ADB9

;; What ENV and ENT give to the firmware: how many sections there are, and three bytes for each.
Envelope = $ADBB

.endscope


;; Where <Functions::Exponent> and the variables after it are.
FUNCTIONS_VARIABLES = $ADCB

;; The functions' work space.
.scope Functions

;; The right side of `^`.
Exponent = $ADCB

.endscope


;; Where <Variables::Lists> and the variables after it are.
VARIABLES_VARIABLES = $ADD0

;; The lists of variables, and the calls of DEF FNs.
.scope Variables

;; The heads of the lists of variables, one for each first letter: a list goes on by offsets from the byte before
;; <Memory::Variables>, and 0 ends it.
Lists = $ADD0

;; The head of the list of DEF FNs.
FunctionList = $AE04

;; The heads of the lists of arrays: real numbers, integers and strings. Their offsets are from the byte before
;; <Memory::Arrays>.
ArrayLists = $AE06

;; The types of the names without a suffix, for each first letter.
DefaultTypes = $AE0C

;; Not 0 if the program gives the sizes of a new array, by DIM.
HasSizes = $AE26

;; Where the name is that is being looked for.
Name = $AE27

;; The `FunctionCall` that is being made; 0 for none.
NewCall = $AE29

;; The `FunctionCall` whose parameters are in use; 0 for none.
CurrentCall = $AE2B

.endscope


;; Where <Input::Separator> and the variables after it are.
INPUT_VARIABLES = $AE2D

;; INPUT and LINE INPUT.
.scope Input

;; What follows INPUT: with a `;` the line that is typed doesn't end with a new line on the screen.
Separator = $AE2D

.endscope


;; Where <Data::Line> and the variables after it are.
DATA_VARIABLES = $AE2E

;; READ and DATA.
.scope Data

;; The line that READ has come to.
Line = $AE2E

;; Where READ goes on: at a comma, or before the next statement.
Next = $AE30

.endscope


;; Where <Statements::StackAtStart> and the variables after it are.
STATEMENTS_VARIABLES = $AE32

;; The statement that runs.
.scope Statements

;; <Memory::StackPointer> as an error sets it.
StackAtStart = $AE32

;; The byte before the statement that runs: the 1 between statements, the high byte of the line's number, or for the
;; first one of a direct command the byte before <Memory::Bottom>.
Current = $AE34

;; Where the line that runs has its number; 0 for the direct mode.
Line = $AE36

;; Not 0 after TRON.
IsTracing = $AE38

.endscope


;; Where <Tokenizer::State> and the variables after it are.
TOKENIZER_VARIABLES = $AE39

;; Making tokens.
.scope Tokenizer

;; What digits mean: 0 for a number, 1 for the number of a line, and $FF for a part of a name.
State = $AE39

.endscope


;; Where <Program::HasAddresses> and the variables after it are.
PROGRAM_VARIABLES = $AE3A

;; The program's lines.
.scope Program

;; Not 0 if addresses of lines are in the program in place of numbers.
HasAddresses = $AE3A

;; The first line that is to be deleted.
LinesToDelete = $AE3B

;; How many bytes are to be deleted.
SizeToDelete = $AE3D

.endscope


;; Where <Loading::Address> and the variables after it are.
LOADING_VARIABLES = $AE3F

;; The file that is being loaded.
.scope Loading

;; Where a binary file goes.
Address = $AE3F

;; Tells CHAIN MERGE from CHAIN: on the 464 it is $FF for CHAIN MERGE and 0 for CHAIN, and on the 664 and 6128 it is 0
;; for CHAIN MERGE.
ChainKind = $AE41

;; The type of the file that is being loaded.
FileType = $AE42

;; The length of the file that is being loaded.
Length = $AE43

;; Not 0 if the program was saved with P: then only RUN and CHAIN can be used with it.
IsProtected = $AE45

.endscope


;; Where <Reading::Digits> and the variables after it are.
READING_VARIABLES = $AE46

;; Numbers that are being read.
.scope Reading

;; The digits of a number that is being read, with $FF after them, or two in a byte of one that becomes text.
Digits = $AE46

;; The number of these digits, low byte first.
Binary = $AE53

.endscope


;; Where <Formatting::TextEnd> and the variables after it are.
FORMATTING_VARIABLES = $AE68

;; Numbers that become text.
.scope Formatting

;; The end of a number's text, which grows down from here: a sign can be there, and a 0.
TextEnd = $AE68

.endscope


;; Where <Formatting::Places> and the variables after it are.
FORMAT_VARIABLES = $AE6E

.scope Formatting continued

;; The places after the point, with the point.
Places = $AE6E

;; The places before the point.
Width = $AE6F

;; Where the number's text ends.
End = $AE70

.endscope


;; Where <Access::Address> and the variables after it are.
ACCESS_VARIABLES = $AE72

;; CALL and the commands after `|`.
.scope Access

;; What <CallFar> calls, and the next byte.
Address = $AE72

;; The ROM of the routine that <CallFar> calls.
Rom = $AE74

;; The text after the call.
Text = $AE75

;; The stack pointer before the parameters.
Stack = $AE77

.endscope


;; Where <Print::ZoneWidth> and the variables after it are.
PRINT_VARIABLES = $AE79

;; PRINT.
.scope Print

;; How wide PRINT's zones are.
ZoneWidth = $AE79

;; Not 0 if USING has no more values.
IsDone = $AE7A

.endscope


;; Where <Memory::Top> and the variables after it are.
MEMORY_VARIABLES = $AE7B

;; Where everything is in the memory.
.scope Memory

;; HIMEM: the last byte that BASIC uses.
Top = $AE7B

;; The highest that <Top> can be: as the firmware gave it, but on the 464 less the buffers and characters.
TopAtStart = $AE7D

;; The first byte that BASIC uses. `Tokenizer` makes tokens there.
Bottom = $AE7F

;; The byte before the program, which is 0.
BeforeProgram = $AE81

;; The byte after the program.
ProgramEnd = $AE83

;; The first byte of the variables and the DEF FNs.
Variables = $AE85

;; The first byte of the arrays.
Arrays = $AE87

;; The first byte that is free above the arrays.
ArraysEnd = $AE89

;; BASIC's stack: values of expressions, and the frames of FOR, WHILE and GOSUB. It grows upwards, and each frame has
;; its size at its end.
Stack = $AE8B

.endscope


;; Where <Memory::Stack> and the variables after it are.
STACK_VARIABLES = $AE8B

.scope Memory continued

;; The first free byte of <Stack>.
StackPointer = $B08B

;; The byte below the lowest string and, on the 664 and 6128, the two bytes with its length.
Strings = $B08D

;; The byte at the top of the strings.
StringsTop = $B08F

.endscope


;; Where <Buffers::Flags> and the variables after it are.
BUFFERS_VARIABLES = $B091

;; The buffers of the files: 4K above HIMEM, which goes down for them.
.scope Buffers

;; Which files use the buffers: <USES_INPUT> and <USES_OUTPUT>, with <IS_ALLOCATED>; 0 if there are none.
Flags = $B091

;; Where the buffers are: 2K for the input and then 2K for the output. On the 464 it is the byte before them.
Place = $B092

;; What <Memory::Top> will be when the buffers go away, and one more; on the 464 <Memory::TopAtStart>, and no more.
TopWithout = $B094

.endscope

;; The strings of expressions.
.scope Strings

;; What <Memory::TopAtStart> will be when the program's own characters go away.
TopWithoutCharacters = $B096

.endscope


;; Where <Strings::Distance> and the variables after it are.
STRINGS_VARIABLES = $B098

.scope Strings continued

;; How far the strings move when <Memory::Top> changes.
Distance = $B098

;; The first free place in <Temporaries>.
NextTemporary = $B09A

;; The lengths and addresses of ten strings that an expression has made, or that wait for an operator.
Temporaries = $B09C

;; The length of the string that is being made.
NewLength = $B0BA

;; The address of the string that is being made.
NewAddress = $B0BB

;; Where the string with the highest address so far has its address; 0 for none.
LastFound = $B0BD

;; That string's address.
LastAddress = $B0BF

.endscope


;; Where <Values::Type> and the variables after it are.
VALUES_VARIABLES = $B0C1

;; The number or string that was worked out last.
.scope Values

;; The type of <Value>: <Type::INTEGER>, <Type::STRING> or <Type::REAL>, which are also the sizes of values.
Type = $B0C1

;; The value: an integer, a real number, or where a string's length and address are.
Value = $B0C2

.endscope

;; Events, timers and ROMs.
.scope Kernel

;; Tests whether a synchronous event waits that has a higher priority than the one that runs.
;; Also: KL_POLL_SYNCHRONOUS (SOFT968)
PollSynchronous = $B921

.endscope

;; The keyboard and the joysticks.
.scope Keyboard

;; Waits for the next character from the keyboard, or from the string of a key that was pressed.
;; Also: KM_WAIT_CHAR (SOFT968)
WaitCharacter = $BB06

;; Gets the next character from the keyboard, or from the string of a key that was pressed, if there is one.
;; Also: KM_READ_CHAR (SOFT968)
ReadCharacter = $BB09

;; Puts a character back, for <ReadCharacter> to give it again.
;; Also: KM_CHAR_RETURN (SOFT968)
ReturnCharacter = $BB0C

;; Gives a token a new string.
;; Also: KM_SET_EXPAND (SOFT968)
SetExpansion = $BB0F

;; Tells if a key is down.
;; Also: KM_TEST_KEY (SOFT968)
TestKey = $BB1E

;; Gets the state of the joysticks.
;; Also: KM_GET_JOYSTICK (SOFT968)
GetJoysticks = $BB24

;; Sets a key's character without shift and control.
;; Also: KM_SET_TRANSLATE (SOFT968)
SetNormalKey = $BB27

;; Sets a key's character with shift.
;; Also: KM_SET_SHIFT (SOFT968)
SetShiftedKey = $BB2D

;; Sets a key's character with control.
;; Also: KM_SET_CONTROL (SOFT968)
SetControlKey = $BB33

;; Sets if a key repeats.
;; Also: KM_SET_REPEAT (SOFT968)
SetRepeat = $BB39

;; Sets the times for repeating keys.
;; Also: KM_SET_DELAY (SOFT968)
SetDelay = $BB3F

;; Enables the break event.
;; Also: KM_ARM_BREAK (SOFT968)
ArmBreak = $BB45

;; Disables the break event.
;; Also: KM_DISARM_BREAK (SOFT968)
DisarmBreak = $BB48

.endscope

;; The text pack: characters in windows.
.scope Text

;; Turns the stream's display on, and enables the cursor.
;; Also: TXT_VDU_ENABLE (SOFT968)
EnableDisplay = $BB54

;; Prints a character or obeys a control code, by `OutputJump`.
;; Also: TXT_OUTPUT (SOFT968)
Output = $BB5A

;; Reads the character at the cursor from the screen.
;; Also: TXT_RD_CHAR (SOFT968)
ReadCharacter = $BB60

;; Sets if characters go to the graphics cursor.
;; Also: TXT_SET_GRAPHIC (SOFT968)
SetGraphicCharacters = $BB63

;; Sets the window, and moves the cursor to its top left corner.
;; Also: TXT_WIN_ENABLE (SOFT968)
SetWindow = $BB66

;; Gets the window.
;; Also: TXT_GET_WINDOW (SOFT968)
GetWindow = $BB69

;; Fills the window with the paper, and moves the cursor to its top left corner.
;; Also: TXT_CLEAR_WINDOW (SOFT968)
ClearWindow = $BB6C

;; Moves the cursor.
;; Also: TXT_SET_CURSOR (SOFT968)
SetCursor = $BB75

;; Gets the cursor's place.
;; Also: TXT_GET_CURSOR (SOFT968)
GetCursor = $BB78

;; Enables the cursor, for the program.
;; Also: TXT_CUR_ENABLE (SOFT968)
EnableCursor = $BB7B

;; Disables the cursor, for the program.
;; Also: TXT_CUR_DISABLE (SOFT968)
DisableCursor = $BB7E

;; Turns the cursor on, for the system.
;; Also: TXT_CUR_ON (SOFT968)
TurnCursorOn = $BB81

;; Turns the cursor off, for the system.
;; Also: TXT_CUR_OFF (SOFT968)
TurnCursorOff = $BB84

;; Tells where a character would go with the cursor at some place.
;; Also: TXT_VALIDATE (SOFT968)
ValidateCursor = $BB87

;; Sets the ink that characters are printed with.
;; Also: TXT_SET_PEN (SOFT968)
SetPen = $BB90

;; Sets the ink that is behind the characters.
;; Also: TXT_SET_PAPER (SOFT968)
SetPaper = $BB96

;; Sets if the paper is drawn behind the characters.
;; Also: TXT_SET_BACK (SOFT968)
SetBackground = $BB9F

;; Gets the address of a character's matrix.
;; Also: TXT_GET_MATRIX (SOFT968)
GetMatrix = $BBA5

;; Gives the program's own table of matrices a new place, and copies the present matrices there.
;; Also: TXT_SET_M_TABLE (SOFT968)
SetMatrixTable = $BBAB

;; Gets the program's own table of matrices.
;; Also: TXT_GET_M_TABLE (SOFT968)
GetMatrixTable = $BBAE

;; Selects a stream.
;; Also: TXT_STR_SELECT (SOFT968)
SelectStream = $BBB4

;; Swaps the states of two streams.
;; Also: TXT_SWAP_STREAMS (SOFT968)
SwapStreams = $BBB7

.endscope

;; The graphics pack: points and lines.
.scope Graphics

;; Moves the graphics position.
;; Also: GRA_MOVE_ABSOLUTE (SOFT968)
MoveAbsolute = $BBC0

;; Moves the graphics position by a distance.
;; Also: GRA_MOVE_RELATIVE (SOFT968)
MoveRelative = $BBC3

;; Gets the graphics position.
;; Also: GRA_ASK_CURSOR (SOFT968)
GetPosition = $BBC6

;; Sets the origin, and moves the position there.
;; Also: GRA_SET_ORIGIN (SOFT968)
SetOrigin = $BBC9

;; Sets the left and right sides of the window.
;; Also: GRA_WIN_WIDTH (SOFT968)
SetWindowWidth = $BBCF

;; Sets the top and bottom of the window.
;; Also: GRA_WIN_HEIGHT (SOFT968)
SetWindowHeight = $BBD2

;; Fills the window with the paper, and moves the graphics position to the origin.
;; Also: GRA_CLEAR_WINDOW (SOFT968)
ClearWindow = $BBDB

;; Sets the ink to draw with.
;; Also: GRA_SET_PEN (SOFT968)
SetPen = $BBDE

;; Sets the ink of the background, which a point outside the window has too.
;; Also: GRA_SET_PAPER (SOFT968)
SetPaper = $BBE4

;; Draws a point, and moves the graphics position there.
;; Also: GRA_PLOT_ABSOLUTE (SOFT968)
PlotAbsolute = $BBEA

;; Draws a point at a distance from the graphics position, and moves the position there.
;; Also: GRA_PLOT_RELATIVE (SOFT968)
PlotRelative = $BBED

;; Gets a point's ink, and moves the graphics position there.
;; Also: GRA_TEST_ABSOLUTE (SOFT968)
TestAbsolute = $BBF0

;; Gets the ink of a point at a distance from the graphics position, and moves the position there.
;; Also: GRA_TEST_RELATIVE (SOFT968)
TestRelative = $BBF3

;; Draws a line from the graphics position to a point, and moves the position there.
;; Also: GRA_LINE_ABSOLUTE (SOFT968)
LineAbsolute = $BBF6

;; Draws a line from the graphics position to a point at a distance from it, and moves the position there.
;; Also: GRA_LINE_RELATIVE (SOFT968)
LineRelative = $BBF9

.endscope

;; The screen pack: modes and inks.
.scope Screen

;; Sets the mode, and clears the screen.
;; Also: SCR_SET_MODE (SOFT968)
SetMode = $BC0E

;; Sets an ink's colors.
;; Also: SCR_SET_INK (SOFT968)
SetInk = $BC32

;; Sets the border's colors.
;; Also: SCR_SET_BORDER (SOFT968)
SetBorder = $BC38

;; Sets how long the flashing inks show their colors.
;; Also: SCR_SET_FLASHING (SOFT968)
SetFlashing = $BC3E

;; Sets how `WritePixels` puts an ink on the screen.
;; Also: SCR_ACCESS (SOFT968)
SetAccess = $BC59

.endscope

;; Files, on the tape or, when AMSDOS has taken these entries, on a disk.
.scope Cassette

;; Sets the speed for writing.
;; Also: CAS_SET_SPEED (SOFT968)
SetSpeed = $BC68

;; Turns the messages on or off.
;; Also: CAS_NOISY (SOFT968)
SetMessages = $BC6B

;; Opens a file for reading, and reads its first block.
;; Also: CAS_IN_OPEN (SOFT968)
OpenInput = $BC77

;; Closes the file for reading.
;; Also: CAS_IN_CLOSE (SOFT968)
CloseInput = $BC7A

;; Closes the file for reading, whatever its state is.
;; Also: CAS_IN_ABANDON (SOFT968)
AbandonInput = $BC7D

;; Reads the next character of a file.
;; Also: CAS_IN_CHAR (SOFT968)
ReadCharacter = $BC80

;; Reads a whole file into the memory.
;; Also: CAS_IN_DIRECT (SOFT968)
ReadFile = $BC83

;; Puts the last character back, for <ReadCharacter> to give it again.
;; Also: CAS_RETURN (SOFT968)
ReturnCharacter = $BC86

;; Tells if the file for reading has another character.
;; Also: CAS_TEST_EOF (SOFT968)
TestEndOfFile = $BC89

;; Opens a file for writing.
;; Also: CAS_OUT_OPEN (SOFT968)
OpenOutput = $BC8C

;; Writes the last block of the file for writing, and closes it.
;; Also: CAS_OUT_CLOSE (SOFT968)
CloseOutput = $BC8F

;; Closes the file for writing, without writing what is still in the buffer.
;; Also: CAS_OUT_ABANDON (SOFT968)
AbandonOutput = $BC92

;; Writes a character to a file.
;; Also: CAS_OUT_CHAR (SOFT968)
WriteCharacter = $BC95

;; Writes a whole file from the memory.
;; Also: CAS_OUT_DIRECT (SOFT968)
WriteFile = $BC98

;; Shows the names of all files on the tape, until the escape key is pressed.
;; Also: CAS_CATALOG (SOFT968)
ShowCatalog = $BC9B

.endscope

;; The sound pack.
.scope Sound

;; Sets the sound up: no channel sounds and all queues are empty.
;; Also: SOUND_RESET (SOFT968)
Initialize = $BCA7

;; Puts a sound into the queues of its channels, if all of them have space, and starts it in the channels that do
;; nothing.
;; Also: SOUND_QUEUE (SOFT968)
QueueSound = $BCAA

;; Gets the state of a channel, and turns its event off.
;; Also: SOUND_CHECK (SOFT968)
GetStatus = $BCAD

;; Sets the event that is kicked when a channel's queue has space, or kicks it now if it has.
;; Also: SOUND_ARM_EVENT (SOFT968)
ArmEvent = $BCB0

;; Lets the sounds that wait with the hold bit go on.
;; Also: SOUND_RELEASE (SOFT968)
ReleaseChannels = $BCB3

;; Stops all sounds where they are.
;; Also: SOUND_HOLD (SOFT968)
Hold = $BCB6

;; Lets the sounds that <Hold> has stopped go on.
;; Also: SOUND_CONTINUE (SOFT968)
Continue = $BCB9

;; Sets a volume envelope.
;; Also: SOUND_AMPL_ENVELOPE (SOFT968)
SetVolumeEnvelope = $BCBC

;; Sets a tone envelope.
;; Also: SOUND_TONE_ENVELOPE (SOFT968)
SetToneEnvelope = $BCBF

.endscope

.scope Kernel continued

;; Lets all the background ROMs set themselves up, from the highest number down.
;; Also: KL_ROM_WALK (SOFT968)
WalkRoms = $BCCB

;; Finds an external command: in the tables of `LogExtension`, and then in the foreground ROMs, from ROM 0 on.
;; Also: KL_FIND_COMMAND (SOFT968)
FindCommand = $BCD4

;; Sets a ticker's counts and puts it in the chain, unless it is there.
;; Also: KL_ADD_TICKER (SOFT968)
AddTicker = $BCE9

;; Takes a ticker out of the chain.
;; Also: KL_DEL_TICKER (SOFT968)
DeleteTicker = $BCEC

;; Sets up an `Event` block, with a count of 0.
;; Also: KL_INIT_EVENT (SOFT968)
InitializeEvent = $BCEF

;; Empties the queue of synchronous events, and lets events of any priority run.
;; Also: KL_SYNC_RESET (SOFT968)
ResetSync = $BCF5

;; Takes the first synchronous event out of the queue, if its priority is higher than that of the one that runs.
;; Also: KL_NEXT_SYNC (SOFT968)
NextSync = $BCFB

;; Calls an event's routine.
;; Also: KL_DO_SYNC (SOFT968)
DoSync = $BCFE

;; Ends a synchronous event after its routine: takes one from its count, and puts it in the queue again if it has more.
;; Also: KL_DONE_SYNC (SOFT968)
DoneSync = $BD01

;; Keeps normal synchronous events waiting.
;; Also: KL_EVENT_DISABLE (SOFT968)
DisableEvents = $BD04

;; Lets normal synchronous events run again.
;; Also: KL_EVENT_ENABLE (SOFT968)
EnableEvents = $BD07

;; Gets the time since the computer was started or the time was set.
;; Also: KL_TIME_PLEASE (SOFT968)
GetTime = $BD0D

.endscope

;; The hardware.
.scope Machine

;; Loads a program and starts it.
;; Also: MC_BOOT_PROGRAM (SOFT968)
BootProgram = $BD13

;; Waits for the frame flyback, or returns at once in it.
;; Also: MC_WAIT_FLYBACK (SOFT968)
WaitFlyback = $BD19

;; Prints a character.
;; Also: MC_PRINT_CHAR (SOFT968)
PrintCharacter = $BD2B

.endscope

;; The line editor.
.scope Editor

;; Edits a line.
Edit = $BD3A

.endscope


;; The entry of the line editor, which the arithmetic follows. Later models have more entries before it.
LINE_EDITOR = $BD3A

;; The arithmetic with real numbers, and with integers on the 464.
.scope Math

;; Copies a real number.
Copy = $BD3D

;; Makes a real number of an integer.
FromInteger = $BD40

;; Makes a real number of an integer of four bytes, in its place.
FromLong = $BD43

;; Makes an integer of a real number, rounded to the nearest one.
ToInteger = $BD46

;; Makes an integer of four bytes of a real number, in its place, rounded to the nearest one.
Round = $BD49

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
Truncate = $BD4C

;; Makes an integer of four bytes of a real number, in its place, rounded down: to the next lower one if it is
;; negative.
Floor = $BD4F

;; Makes an integer of up to nine digits and a power of ten of a real number, for printing it.
ToDecimal = $BD52

;; Multiplies a real number by a power of ten.
MultiplyByPowerOfTen = $BD55

;; Adds two real numbers.
Add = $BD58

;; Subtracts the other way round.
SubtractFrom = $BD5E

;; Multiplies two real numbers.
Multiply = $BD61

;; Divides a real number by another.
Divide = $BD64

;; Compares two real numbers.
Compare = $BD6A

;; Changes the sign of a real number.
Negate = $BD6D

;; Gives the sign of a real number.
GetSign = $BD70

;; Sets the unit for the angles.
SetAngleUnit = $BD73

;; Gives the number pi.
SetPi = $BD76

;; Gives the square root of a number, as its power of 0.5.
SquareRoot = $BD79

;; Raises a number to a power.
Power = $BD7C

;; Gives the natural logarithm.
Log = $BD7F

;; Gives the logarithm to the base 10.
Log10 = $BD82

;; Gives e to the power of a number.
Exp = $BD85

;; Gives the sine of an angle.
Sine = $BD88

;; Gives the cosine of an angle.
Cosine = $BD8B

;; Gives the tangent of an angle, as the sine divided by the cosine.
Tangent = $BD8E

;; Gives the angle for a tangent.
Arctangent = $BD91

;; Makes a real number of an integer of five bytes, with the higher four in the number's place.
FromFiveBytes = $BD94

;; Starts the random numbers from their first one again.
ResetRandom = $BD97

;; Starts the random numbers from a given number.
SeedRandom = $BD9A

;; Gives the next random number, from 0 up to 1.
Random = $BD9D

;; Gives the last random number again.
LastRandom = $BDA0

;; Splits an integer for printing it, as <ToDecimal> does it for a real number.
SplitInteger = $BDA3

;; The same for an integer without a sign.
SplitUnsigned = $BDA6

;; Gives an integer its sign.
JoinInteger = $BDA9

;; Adds two integers.
AddIntegers = $BDAC

;; Subtracts an integer the other way round.
SubtractIntegerFrom = $BDB2

;; Multiplies two integers.
MultiplyIntegers = $BDB5

;; Divides an integer by another, and drops the fraction.
DivideIntegers = $BDB8

;; Gives what is left of an integer divided by another.
Modulo = $BDBB

;; Multiplies two integers without signs.
MultiplyUnsigned = $BDBE

;; Divides two integers without signs.
DivideUnsigned = $BDC1

;; Compares two integers.
CompareIntegers = $BDC4

;; Changes the sign of an integer.
NegateInteger = $BDC7

;; Gives the sign of an integer.
SignOfInteger = $BDCA

.endscope

.scope Prompt continued

;; The start of an upper ROM: its type, mark, version and modification, its name's address and its entries.
Header = $C000

;; Starts BASIC. The firmware comes here after a reset, or after `|BASIC`.
;; In: DE = the first byte that is free; HL = the last one; BC = the end of the memory for ROMs
Start = $C006

SignOn = $C03F

;; The ROM's name, for `|BASIC`.
Name = $C04C

;; EDIT: puts a line of the program into the line editor.
;; In: HL = the statement's text
Edit = $C052

ShowReady = $C064

Ready = $C0CC

;; Ends AUTO.
;; Keeps: BC, DE, HL, IX, IY
StopAutomatic = $C0D3

;; Starts AUTO.
;; In: HL = the next line number
;; Keeps: BC, DE, HL, IX, IY
SetAutomatic = $C0D6

;; In: A = not 0 for AUTO
;; Keeps: A, BC, DE, HL, IX, IY
SetIsAutomatic = $C0DB

;; AUTO: gives the numbers of the lines that are typed.
Auto = $C0DF

;; Reads a line for AUTO. Its number is in the line editor, or on the 464 on the screen before it.
;; Out: carry = set and the line is in <Console::InputLine>; carry = clear after ESC, which ends AUTO
ReadAutomaticLine = $C102

;; NEW: erases the program and the variables.
New = $C12B

;; CLEAR: erases the variables. On the 664 and 6128, CLEAR INPUT forgets the keys that were typed.
Clear = $C132

;; Erases the program and everything else in BASIC's memory.
EraseAll = $C13E

;; Leaves the files, and goes on with <ResetAngles>.
;; Keeps: BC, DE
ResetPeripherals = $C15B

;; Sets RAD, and goes on with <ResetExpressions>.
;; Keeps: BC, DE, IX, IY
ResetAngles = $C15E

;; Forgets the strings of an expression and the DEF FNs that were being worked out, and selects stream 0.
;; Keeps: BC, DE, IX, IY
ResetExpressions = $C162

;; Ends TRON and AUTO, and erases the program.
ResetProgram = $C16B

;; Gets everything ready for a program to run, or after a change of the program: no CONT, no error handler, no events,
;; no FOR, GOSUB or WHILE, and RESTORE.
ResetRun = $C17A

;; Erases the variables and strings, and sets DEFREAL A-Z.
;; Keeps: BC, D, HL, IX, IY
EraseVariables = $C18C

.endscope

.scope Streams continued

;; Selects stream 0 for input and output.
;; Keeps: BC, DE, HL, IX, IY
SelectScreen = $C19D

;; Selects the stream for output.
;; In: A = the stream
;; Out: A = the stream that was selected
;; Keeps: BC, DE, HL, IX, IY
SelectOutput = $C1A2

;; Finds what kind of stream is selected for output.
;; Out: A = the stream; carry set for a window, zero set for the printer, and neither for the file
;; Keeps: BC, DE, HL, IX, IY
TestOutput = $C1BA

;; Finds what kind of stream is selected for input.
;; Out: A = the stream; carry set for a window, zero set for the file
;; Keeps: BC, DE, HL, IX, IY
TestInput = $C1C0

;; Selects the stream that a statement names for its output.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after it; A = the stream that was selected
SelectGivenOutput = $C1C6

;; Selects the stream that a statement names for its input.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after it; A = the stream that was selected
SelectGivenInput = $C1CB

;; Runs the rest of the caller with the window that the statement names selected, and then selects the stream from
;; before again.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after the stream; A = its next character, or on the 464 the stream from before; both for the rest
;;   of the caller
WithWindow = $C1D0

;; Reads a stream with the comma after it.
;; In: HL = the text
;; Out: A = the stream, 0 if none is there; HL = the text after it
GetStream = $C1E3

;; Reads a stream that has to be there.
;; In: HL = the text, at `#`
;; Out: A = the stream; HL = the text after it
GetGivenStream = $C1F5

;; Reads an argument that has to be below a limit.
;; In: HL = the text; A = the limit
;; Out: A = the argument; HL = the text after it
;; Keeps: BC, DE
GetByteBelow = $C1FB

ImproperArgument = $C205

;; PAPER: sets the ink behind the characters.
Paper = $C20A

;; PEN: sets the ink of the characters and, on the 664 and 6128, whether they cover what is below them.
Pen = $C212

;; Calls BC with an ink of 0 to 15 from the statement.
SetInk = $C218

;; BORDER: sets the border's one or two colors.
Border = $C221

;; INK: gives an ink one or two colors.
Ink = $C22A

;; Reads one color, or two that flash.
;; In: HL = the text
;; Out: B, C = the colors; HL = the text after them
;; Keeps: DE
GetColors = $C23C

;; In: HL = the text
;; Out: A, C = the color; HL = the text after it
;; Keeps: B, DE
GetColor = $C244

;; In: HL = the text
;; Out: A = the ink, 0 to 15; HL = the text after it
;; Keeps: BC, DE
GetInk = $C24B

;; MODE: sets the screen's mode and clears it.
Mode = $C24F

;; CLS: clears a window.
Cls = $C25A

;; VPOS: gives the row of a window's cursor.
Vpos = $C262

;; Out: A = the row of the window's cursor
;; Keeps: C, DE, IX, IY
GetRow = $C267

;; Out: A, L = the row of the window's cursor; H = its column
;; Keeps: C, DE, IX, IY
GetCursorRow = $C26E

;; POS: gives the column of a stream.
Pos = $C276

;; Runs a function of a stream.
;; In: BC = the routine that gives the function's value in A
CallForStream = $C279

;; Out: A = the column of the selected stream, from 1
;; Keeps: BC, DE, HL, IX, IY
GetPosition = $C290

;; Finds how long the lines of the selected stream are.
;; Out: carry = set and A = the width; carry = clear for no limit
;; Keeps: BC, DE, HL, IX, IY
GetWidth = $C29F

;; Finds if characters fit into the line of the selected stream. At the line's start they always do.
;; In: A = how many characters
;; Out: carry = clear if they don't fit
;; Keeps: BC, DE, HL, IX, IY
TestFit = $C2B9

TestFitForWidth = $C2BF

;; LOCATE: sets a window's cursor.
Locate = $C2D2

;; WINDOW: sets a window's size; WINDOW SWAP swaps two windows.
Window = $C2E1

;; In: HL = the text
;; Out: A = the window, 0 to 7; HL = the text after it
;; Keeps: C, DE
GetWindowNumber = $C312

;; TAG: writes a window's characters at the graphics cursor.
Tag = $C319

;; TAGOFF: writes a window's characters at the text cursor again.
TagOff = $C320

;; Reads two numbers above 0, such as a column and a row.
;; In: HL = the text
;; Out: D = the first less 1; E = the second less 1; HL = the text after them
GetTwo = $C327

;; In: HL = the text
;; Out: E = a number above 0, less 1; HL = the text after it
;; Keeps: BC, D
GetLessOne = $C32F

;; Sets the printer's width, and shows the sign-on message.
;; Keeps: HL
SetDefaultWidth = $C337

;; Shows a text at the start, when no stream is selected yet.
;; In: HL = the text, with a 0 at its end
;; Keeps: HL
ShowSignOn = $C33C

;; Writes a text to the selected stream.
;; In: HL = the text, with a 0 at its end
;; Keeps: AF, HL
ShowText = $C341

;; Goes to the next line of the selected stream.
;; Keeps: A, F
NewLine = $C34E

;; Writes a character to the selected stream. A line feed goes to the next line's start.
;; In: A = the character
;; Keeps: A, F
WriteCharacter = $C356

;; Writes a character, and a line feed as a carriage return with one.
;; In: A = the character
WriteAny = $C35C

;; Writes a character to the selected stream as it is.
;; In: A = the character
;; Keeps: AF, BC
WriteNotLineFeed = $C36E

;; In: C = the character
WriteCodeInC = $C377

;; Sets stream 0 up for BASIC's messages, at the start of a line.
;; Keeps: BC, DE, HL, IX, IY
StartLine = $C386

NewLineOnScreen = $C392

WriteToScreen = $C399

;; Out: A = the column of the window's cursor, from 1, where the next character goes
;; Keeps: BC, DE, HL, IX, IY
GetCursorColumn = $C39C

NewLineOnPrinter = $C3A8

;; Writes a character to the printer, and starts a new line before it if the line is full.
;; In: C = the character
WriteToPrinter = $C3B5

;; Sends a character when the printer is ready; ESC can break.
;; In: C = the character
SendToPrinter = $C3D5

GetPrinterColumn = $C3DF

;; WIDTH: sets the printer's width.
;; Keeps: BC
Width = $C3E3

NewLineInFile = $C3EA

;; Writes a character to the output file, and counts it.
;; In: C = the character
WriteToFile = $C3F8

;; Writes a byte to the output file.
;; In: A = the byte
WriteByte = $C40D

BreakInFile = $C411

;; Gives the last character back to the input file.
;; Keeps: A, BC, DE, HL, IX, IY
ReturnToFile = $C414

;; EOF: gives -1 at the end of the input file, and 0 before it.
Eof = $C417

;; Reads a character from the stream for input, and waits for a key.
;; Out: carry = set and A = the character; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
ReadCharacter = $C424

;; Shows the cursor and waits for a key.
;; Out: A = the character
;; Keeps: BC, DE, HL, IX, IY
WaitForKey = $C430

;; Out: carry = set and A = the character of a key; carry = clear for none
;; Keeps: BC, DE, HL, IX, IY
PollKey = $C439

;; Looks for ESC while BASIC waits for something.
PollEscape = $C43C

;; Makes ESC break again, but on the 664 and 6128 not after ON BREAK CONT.
;; Keeps: HL, IX, IY
ArmBreak = $C453

;; The firmware's break event: ESC waits for a second key.
;; In: HL = the fifth byte of the event's block
BreakEvent = $C45E

;; Holds the sounds after ESC until the next key.
;; Out: carry = set if it is ESC
PauseForKey = $C46F

.endscope

.scope Drawing

;; ORIGIN: sets where the graphics coordinates are 0, and optionally the graphics window.
Origin = $C48C

;; CLG: clears the graphics window, after it has set the paper if one is given.
Clg = $C4B5

;; DRAW: draws a line from the graphics cursor.
Draw = $C4C6

;; DRAWR: draws a line from the graphics cursor by a distance.
DrawR = $C4CB

;; PLOT: draws a point.
Plot = $C4D0

;; PLOTR: draws a point at a distance from the graphics cursor.
PlotR = $C4D5

;; Calls BC with the coordinates from the statement, after its ink is set if it has one.
DrawWithInk = $C4D8

;; TEST: gives the ink of a point.
Test = $C4E9

;; TESTR: gives the ink of a point at a distance from the graphics cursor.
TestR = $C4EE

;; MOVE: moves the graphics cursor.
Move = $C505

;; MOVER: moves the graphics cursor by a distance.
MoveR = $C50A

;; Reads two coordinates.
;; In: HL = the text
;; Out: DE = the first; BC = the second; HL = the text after them
GetCoordinates = $C51A

.endscope

.scope Loops continued

;; FOR: starts a loop. It looks for the loop's NEXT first, and then acts as if it had come to that without a step.
For = $C529

UnexpectedNext = $C5F6

;; NEXT: goes on with its loops, or ends them.
Next = $C5FB

;; Finds a loop's frame.
;; In: DE = the place of NEXT's variable
;; Out: zero set and HL = the frame, DE = its end and A = its size; or zero clear if there is none before a GOSUB
;; Keeps: C, IX, IY
FindFor = $C632

.endscope

.scope Loops continued
.scope FindFor

Return = $C65A

.endscope
.endscope

.scope Loops continued

;; Adds a loop's step to its variable, unless <IsNext> is 0, and finds if the loop is at its end.
;; In: HL = the frame; A = its size
;; Out: zero = set at the end; HL = the frame's step sign
Step = $C661

;; IF: goes on after THEN, or after ELSE if the condition is 0.
If = $C6C7

;; GO TO: goes on with another line.
;; Out: HL = where the program goes on; on the 664 and 6128 zero clear if more follows, which is an error
;; Keeps: IX, IY
GoTo = $C6E8

;; GO SUB: calls a subroutine.
;; Keeps: IX, IY
GoSub = $C6ED

;; Makes a `Return` frame.
;; In: C = the kind; DE = where RETURN goes back
;; Keeps: BC, HL, IX, IY
PushReturn = $C6F6

;; RETURN: goes back from a subroutine, or from the routine of an event.
ReturnStatement = $C70F

;; Finds the frame of the last GOSUB.
;; Out: HL = the frame
;; Keeps: BC, DE, IX, IY
FindReturn = $C72E

;; WHILE: runs a loop as long as a condition isn't 0.
WhileStatement = $C747

;; WEND: goes back to the condition of its loop.
;; Keeps: BC
Wend = $C776

;; Finds the frame of a WHILE.
;; In: DE = what follows its WEND
;; Out: zero = set and HL = the frame; zero = clear if there is none before a GOSUB
;; Keeps: BC, DE, IX, IY
FindWhile = $C7B8

.endscope

.scope Loops continued
.scope FindWhile

Return = $C7DE

.endscope
.endscope

.scope Loops continued

;; ON: goes to one of several lines, or calls it; ON ERROR GO TO is here too.
On = $C7E3

.endscope

.scope Events continued

;; Runs the events that are waiting.
;; Out: HL = <Statements::Current>. It returns only if nothing changes for the program
Service = $C807

;; The end of ESC's event.
;; In: HL = the fifth byte of the event's block; carry set if a second ESC came
;; Keeps: B, IY
EndBreak = $C847

;; Reads GOSUB and the line where an event goes.
;; In: DE = the event's block; HL = the text
;; Out: HL = the text after the line
;; Keeps: DE
SetRoutine = $C861

;; The event routine of the sound queues and the timers.
;; In: HL = the fifth byte of the event's block
;; Keeps: B, IX, IY
Kicked = $C879

;; RETURN from the subroutine of a sound queue or a timer.
;; In: HL = the event's `EventReturn`
ReturnFromEvent = $C8A4

;; RETURN from ESC's subroutine.
;; In: HL = <Break>
ReturnFromBreak = $C8B6

;; ON BREAK: sets what ESC does.
OnBreak = $C8CB

;; DI: lets no events but ESC interrupt the program.
;; Keeps: A, BC, DE, HL, IX, IY
Di = $C8E1

;; EI: ends DI.
;; Keeps: A, BC, DE, HL, IX, IY
Ei = $C8E7

;; Stops the sounds and the timers, and gets all events ready.
;;
;; Keeps: IX, IY
Reset = $C8ED

;; Gets event blocks ready.
;; In: HL = the first; D = how many; E = the bytes between them; B = the class; C = not 0 if each has the double of the
;;   class
;; Keeps: C, E, IX, IY
InitializeBlocks = $C924

;; ON SQ: calls a subroutine when a sound queue has room.
OnSq = $C940

;; In: A = a channel: 1, 2 or 4
;; Out: DE = the channel's block; A = 0, unless the channel is wrong
;; Keeps: BC, HL, IX, IY
GetSoundBlock = $C95D

ImproperArgument = $C96C

;; AFTER: calls a subroutine once after a time.
After = $C971

;; EVERY: calls a subroutine again and again.
Every = $C979

;; REMAIN: stops a timer and gives the time that it had left.
;; Keeps: IY
Remain = $C99F

;; In: HL = a timer
;; Out: HL = its block
;; Keeps: DE, IX, IY
GetTimerBlock = $C9B1

;; Finds the NEXT of a FOR, past the loops within it.
;; In: HL = the text after the FOR's variable
;; Out: HL = what follows NEXT, or its variable in NEXT's list; DE = the FOR's line; <Statements::Line> = the NEXT's
FindNext = $C9C5

;; Finds the WEND of a WHILE, past the loops within it.
;; In: HL = the text after WHILE
;; Out: HL = what follows WEND; DE = its line
;; Keeps: IX, IY
FindWend = $CA18

.endscope

.scope Console continued

;; Reads a new line with the line editor.
;; Out: carry = set, or clear after ESC; HL = <InputLine>
;; Keeps: BC, DE
ReadLine = $CA3B

;; Lets the user change <InputLine>.
;; Out: carry = set, or clear after ESC; HL = <InputLine>
EditLine = $CA43

;; Reads a line from the file.
;; Out: carry = set, or clear at the end of the file; HL = <InputLine>
;; Keeps: BC
ReadLineFromFile = $CA4C

.endscope

.scope Errors continued

;; Forgets the last error.
;; Keeps: BC, DE, IX, IY
Clear = $CA84

;; Sets the last error and its line.
;; In: A = the error
;; Keeps: A, BC, DE, IX, IY
Set = $CA85

;; ERROR: raises an error.
;; Keeps: BC
ErrorStatement = $CA8F

;; Raises an error: the program goes to its error handler, or stops with a message.
;; In: E = the error
Raise = $CA94

;; Out: carry = set and HL = the number of the last error's line; carry = clear and HL = 0 if it was in the direct mode
;; Keeps: BC, DE, IX, IY
GetLine = $CADF

;; Shows the message for a division by zero, after which the program goes on; but with an error handler it is an error.
;; Keeps: A, F, DE, HL
DivisionByZero = $CAEA

;; Shows the message for an overflow, after which the program goes on; but with an error handler it is an error.
;; Keeps: A, F, DE, HL
Overflow = $CAF3

;; Shows that a line that the program refers to isn't there.
;; In: DE = the line's number
ShowUndefinedLine = $CB18

UndefinedLine = $CB23

ShowBreak = $CB33

;; Shows a message on the screen, with the line if a program runs.
;; In: DE = the message
ShowMessage = $CB36

;; Shows ` in ` and the line that runs.
ShowInLine = $CB40

;; In: HL = the text; DE = the number
ShowTextAndNumber = $CB48

BreakMessage = $CB4F

InMessage = $CB55

;; STOP: stops the program; CONT can go on with it.
Stop = $CB5A

;; END: ends the program and closes the files.
End = $CB65

;; Stops the program after ESC.
BreakIn = $CB6B

;; The program ran past its last line, or a line in the direct mode is done.
EndOfProgram = $CB76

;; Makes CONT go on after a statement.
;; In: HL = the statement's end
;; Keeps: BC, IX, IY
SetContinueAfter = $CB93

;; Makes CONT impossible.
;; Keeps: A, BC, DE, IX, IY
NoContinue = $CBAB

;; Makes CONT go on with a statement, unless it is in the direct mode.
;; In: HL = the statement
;; Keeps: BC, IX, IY
SetContinue = $CBB0

;; CONT: goes on with a program that was stopped.
Cont = $CBC0

;; Ends the handling of errors by the program.
;; Keeps: BC, HL, IX, IY
NoHandler = $CBD9

;; ON ERROR GO TO: sets the program's error handler.
OnErrorGoTo = $CBE5

;; ON ERROR GO TO 0: ends the use of the error handler. Within the handler it shows the error and stops.
OnErrorGoToZero = $CBF8

;; RESUME: goes back from the error handler: to the statement with the error, to the one after it, or to a line.
Resume = $CC03

;; Out: HL = the statement with the error, and <Statements::Line> its line
;; Keeps: BC, D, IX, IY
EndHandler = $CC2B

.endscope

.scope Messages

;; Finds an error's message.
;; In: A = the error
;; Out: DE = the message
;; Keeps: C, HL, IX, IY
Find = $CC45

;; The errors' messages. The first one is for numbers that aren't errors of BASIC.
Messages = $CC5B

OverflowMessage = $CCB9

DivisionByZeroMessage = $CD13

.endscope

.scope Arguments

;; Reads a number of 0 to 255.
;; Out: A = the number
;; Keeps: BC
GetByte = $CE67

;; Reads a number of 1 to 255.
;; Out: A = the number
;; Keeps: BC
GetByteAboveZero = $CE6D

;; Reads a number of 0 to 32767.
;; Out: DE = the number
;; Keeps: BC
GetPositive = $CE7C

;; Reads an integer.
;; Out: DE = the number
;; Keeps: BC
GetInteger = $CE86

;; Reads a number of -32768 to 65535.
;; Out: DE = the number
;; Keeps: BC
GetAddress = $CE91

;; Reads a string.
;; Out: B = its length; DE = its address
;; Keeps: C
GetString = $CE9F

;; Reads a string into <Values::Value>.
;; Keeps: BC
GetStringValue = $CEA5

ImproperArgument = $CEAB

;; Reads a range of lines, such as `100-200`. Either end can be missing.
;; Out: BC = the first line, 1 if it isn't given; DE = the last one: the first again for a line alone, and 65535 if none
;;   is after the `-`
GetLineRange = $CEB0

;; Reads a line's number, which the text may have as the address of the line.
;; Out: DE = the number
;; Keeps: BC, IX, IY
GetLineNumber = $CEE1

.endscope

.scope Expressions

;; Works out an expression.
;; In: HL = the text
;; Out: HL = the text after it; A = the next character; the result is in <Values::Value>
;; Keeps: BC
Evaluate = $CEFB

;; The operators from <Token::PLUS> on: the priority, and a jump to the routine that gets HL = the left side, C = its
;; type, and the right side in <Values::Value>.
Operators = $CF81

;; The comparisons, like <Operators>.
ComparisonOperator = $CFA9

;; Compares two numbers.
;; In: HL = the left side; C = its type; B = the comparison's bits
;; Keeps: BC
Compare = $CFAA

;; Gives -1 if a comparison is true, and 0 if it isn't.
;; In: A = 1 for less, 0 for equal and -1 for greater; B = the comparison's bits
;; Keeps: BC, DE, IX, IY
SetTruth = $CFAF

;; The `-` before an operand.
;; Keeps: C
NegateOperand = $CFB9

;; NOT.
;; Keeps: C
NotOperand = $CFC2

;; Gets a number, a string, a variable or a function's value.
;; In: HL = the text before it
;; Out: HL = the text after it
GetOperand = $CFCB

OperandMissing = $CFED

;; What else an operand can start with, for <Helpers::Find>.
OperandTable = $CFF2

GetVariable = $D00D

;; The length of an empty string.
EmptyString = $D02B

GetConstant = $D02C

SetConstant = $D02E

GetInParentheses = $D070

RaiseUnknown = $D078

RaiseSyntaxError = $D07B

;; Works out a function.
GetFunction = $D080

Call = $D0AE

CallWithoutArguments = $D0BB

.endscope

.scope Functions continued

;; The functions that have no arguments, or an optional one, RND.
TableWithoutArguments = $D0CA

;; ERR: gives the last error.
;; Keeps: BC, DE, HL, IX, IY
Err = $D0DC

;; TIME: gives the time since the start, in 300ths of a second.
;; Keeps: BC, HL, IY
Time = $D0E5

;; ERL: gives the line of the last error.
;; Keeps: BC, HL, IX, IY
Erl = $D0EE

;; HIMEM: gives the last byte that BASIC uses.
;; Keeps: BC, HL, IX, IY
Himem = $D0F4

;; `@`: gives the address of a variable's value.
AddressOf = $D0FA

;; XPOS: gives the x coordinate of the graphics cursor.
;; Keeps: BC, HL, IX, IY
Xpos = $D107

;; YPOS: gives the y coordinate of the graphics cursor.
;; Keeps: BC, HL, IX, IY
Ypos = $D10E

;; DEF FN: defines a function. Its variable gets the address of the text after its name.
DefFn = $D117

;; FN: works out a function of the program's own.
CallFn = $D130

;; The functions with arguments, from <Function::BIN> on, and then from <Function::ABS> on.
Table = $D190

;; MIN: gives the smallest of some numbers.
Min = $D1EA

;; MAX: gives the greatest of some numbers.
Max = $D1EE

;; ROUND: rounds a number to some decimals.
Round = $D219

.endscope

.scope Files

;; CAT: shows what is on the disk or the tape.
;; Keeps: HL
Cat = $D246

;; OPENOUT: opens a file for output.
OpenOut = $D256

;; OPENIN: opens a file for input.
OpenIn = $D25F

;; Opens a file for input, with the name from the statement.
;; In: HL = the text
;; Out: HL = the text after the name; A = the file's type; DE = where its data was; BC = its length
OpenInput = $D26A

;; Reads a file's name, and runs the rest of the caller with it, which has to open the file. The caller's caller gets
;; what the rest gives, but HL = the text after the name.
PrepareOpen = $D273

;; Switches the tape's messages off if a name starts with `!`, and then goes to DE.
;; In: HL = the name; B = its length; DE = where to go
;; Out: HL, B = the name without the `!`
SetMessages = $D285

;; CLOSEIN: closes the input file.
;; Keeps: HL
CloseIn = $D298

;; CLOSEOUT: writes the rest of the output file and closes it.
CloseOut = $D2A1

;; Forgets both files. What the output file still has in its buffer is lost.
;; Keeps: BC, DE, HL
Abandon = $D2AD

.endscope

.scope Sounds continued

;; SOUND: puts a sound into the queues of its channels. If one is full, the statement starts again until there is room,
;; and events can come meanwhile.
SoundStatement = $D2C0

;; Reads an argument that can be missing.
;; In: HL = the text; B = the argument's limit; C = its value if it is missing
;; Out: A = the argument; HL = the text after it
;; Keeps: BC
GetOption = $D30D

;; Reads an argument that has to be below a limit.
;; In: HL = the text; B = the limit
;; Out: A = the argument; HL = the text after it
;; Keeps: BC
GetByteBelow = $D317

;; RELEASE: starts channels that were on hold.
Release = $D31E

;; SQ: gives the state of a channel's queue.
;; Keeps: BC, IY
Sq = $D329

;; Reads a number of -128 to 127.
;; In: HL = the text
;; Out: DE = the number; HL = the text after it
;; Keeps: BC
GetSigned = $D341

ImproperArgument = $D34B

;; ENV: sets a volume envelope.
Env = $D34E

;; Reads a section of ENV: steps, size and pause, or `=`, the sound chip's envelope and its period.
;; In: HL = the text
;; Out: C, E, D = the section's bytes; HL = the text after it
GetVolumeSection = $D367

;; ENT: sets a tone envelope. A negative number makes it repeat.
Ent = $D385

;; Reads a section of ENT: steps, size and pause, or `=`, a period and a pause.
;; In: HL = the text
;; Out: C, E, D = the section's bytes; HL = the text after it
GetToneSection = $D3AE

;; Reads the sections of an envelope into <Envelope>.
;; In: HL = the text; DE = the routine that reads one
;; Out: C = how many there are
;; Keeps: DE, IX, IY
GetSections = $D3D8

;; Reads a period of 0 to 4095.
;; In: HL = the text
;; Out: DE = the period; HL = the text after it
;; Keeps: BC
GetPeriod = $D3FF

.endscope

.scope Keys

;; INKEY: gives -1 if a key isn't down, and otherwise 0, with 32 for SHIFT and 128 for CTRL added.
;; Keeps: B, IY
Inkey = $D409

;; JOY: gives the state of a joystick.
;; Keeps: BC, IY
Joy = $D423

;; KEY: gives an expansion string to a key's code; KEY DEF sets what a key gives.
Key = $D439

KeyDef = $D456

;; Sets one of a key's codes if the statement has it.
;; In: HL = the text; C = the key; DE = the firmware's routine
;; Out: HL = the text after it
SetKey = $D484

;; SPEED INK, SPEED KEY and SPEED WRITE: set the times of flashing inks and repeating keys, and the tape's speed.
Speed = $D494

SpeedWrite = $D4C3

.endscope

.scope MathFunctions

;; PI.
;; Keeps: B, HL, IX, IY
Pi = $D4DB

;; DEG: makes angles degrees.
;; Keeps: BC, DE, HL, IX, IY
Deg = $D4E7

;; RAD: makes angles radians.
;; Keeps: BC, DE, HL, IX, IY
Rad = $D4EB

;; SQR.
Sqr = $D4EF

;; The operator `^`.
;; In: HL = the left side; C = its type; the right side is in <Values::Value>
Power = $D4F4

;; Works out a function with a routine of the firmware, and shows its errors.
;; In: BC = the firmware's routine; the argument is in <Values::Value>; DE = a second one
CallFirmware = $D50A

CallWithReal = $D519

;; EXP.
Exp = $D520

;; LOG10.
Log10 = $D525

;; LOG.
Log = $D52A

;; SIN.
Sin = $D52F

;; COS.
Cos = $D534

;; TAN.
Tan = $D539

;; ATN.
Atn = $D53E

SeedPrompt = $D543

;; RANDOMIZE: starts another series of random numbers.
Randomize = $D559

;; RND: gives a random number; RND(0) gives the last one again, and with a negative number a new series starts.
Rnd = $D584

.endscope

.scope Variables continued

;; Erases the variables and arrays.
Erase = $D5AE

;; Puts the variables and arrays, of which there are none, right after the program.
SetNone = $D5B1

;; Empties all lists.
ForgetLists = $D5BE

;; Empties the lists of arrays.
ForgetArrays = $D5C6

;; In: HL = the first byte; A = how many
;; Keeps: BC, DE
ClearBytes = $D5CB

;; Empties the list of DEF FNs.
ForgetFunctions = $D5D2

GetFunctionList = $D5D9

;; In: A = the first letter of a name
;; Out: HL = the head of its list; BC = the byte before <Memory::Variables>, which the offsets count from
;; Keeps: DE
GetList = $D5DB

;; In: A = a type
;; Out: HL = the head of its list of arrays; BC = the byte before <Memory::Arrays>, which the offsets count from
;; Keeps: DE
GetArrayList = $D5EA

;; Makes all names without a suffix real numbers.
SetDefaultTypes = $D5FC

;; Sets the types of the names without a suffix.
;; In: B, C = the first and last letter; E = the type
;; Keeps: DE, HL, IX, IY
SetTypes = $D601

;; DEFSTR.
DefStr = $D614

;; DEFINT.
DefInt = $D618

;; DEFREAL.
DefReal = $D61C

RaiseSyntaxError = $D642

RaiseSubscriptOutOfRange = $D646

RaiseArrayAlreadyDimensioned = $D64A

RaiseE = $D64C

;; Runs a statement without a keyword: a command after `|`, or LET without its keyword.
StatementWithoutKeyword = $D64F

;; LET: gives a variable a value.
Let = $D654

;; Gives <Values::Value> to a variable or a parameter.
;; In: HL = where the value goes; A = its type
AssignConverted = $D666

;; Gives <Values::Value> to a variable or a parameter of the same type.
;; In: HL = where the value goes
AssignSameType = $D66F

;; DIM: makes arrays.
Dim = $D67D

;; Finds a variable or an element of an array from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where its value is; A, B and C = its type
GetOrMake = $D686

;; Finds a variable or an element of an array from its name in a program.
;; In: HL = the text
;; Out: HL = the text after it; A, B and C = its type; carry set and DE = where its value is, or clear for a new
;;   variable
GetOrFind = $D690

;; Finds a DEF FN from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where the address of its text is; A, B and C = its type
GetFunction = $D6A2

;; Finds a variable that isn't in an array from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where its value is; A, B and C = its type
GetSimple = $D6B3

;; Skips a name, with the subscripts if it has them.
;; In: HL = the text
;; Out: HL = the text after it; A, B and C = its type
SkipName = $D6D6

;; Finds a variable's name, among the parameters of the function that is worked out and then in the variables.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: carry = set and DE = where the value is; carry = clear and DE = as before if there is none
FindSimple = $D6DE

;; Looks for a name in a list.
;; In: HL = the head of the list; BC = what the offsets count from; <Name> and <Values::Type> = the name and the type
;; Out: carry = set and DE = what follows the type; carry = clear if there is none
;; Keeps: BC
Search = $D708

;; In: HL = a variable
;; Out: HL = its type's byte; DE = the variable
GetTypeByte = $D732

;; Makes a DEF FN's variable, which has the address of the text after the name.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: DE = where the address goes
MakeFunction = $D73D

;; Makes a variable with the value 0 or an empty string.
;; In: A = the size of its value; HL = the head of the list; BC = what the offsets count from; DE = the name's place in
;;   the program
;; Out: DE = where its value is; carry set
Make = $D749

;; Puts a variable's offset before its name in the program.
;; In: HL = the name's place in the program; DE = the variable's value; BC = what the offsets count from
;; Out: carry = set
;; Keeps: BC, DE
StoreOffset = $D76D

;; Finds how many bytes a variable with the name at <Name> needs.
;; In: A = how many bytes follow its type
;; Out: A = the name's length; BC = the size
GetSize = $D777

;; Writes the name and the type of a new variable.
;; In: DE = the variable; A = the length of its name; BC = its size
;; Out: HL = the byte after the variable; BC = the byte after its type; DE = the variable
WriteName = $D78A

;; Puts a variable at the start of its list.
;; In: DE = the variable; HL = the head of the list; BC = what the offsets count from
;; Out: DE = the byte after the offset
;; Keeps: BC
Insert = $D7A5

;; Makes an array for DIM.
;; In: HL = the text
;; Out: HL = the text after it
DimOne = $D7B5

;; Goes to an element if a name has subscripts after it.
;; In: HL = the text after the name; DE = the name's place in the program, or with carry set its offset
;; Out: carry = set and DE = where the value is; carry = clear for a new variable that isn't in an array
GetElement = $D7DB

;; Reads the subscripts of an array and puts them on <Memory::Stack>.
;; In: HL = the text, at `(` or `[`
;; Out: B = how many there are; HL = the text after them
;; Keeps: DE
GetSubscripts = $D85A

;; Makes an array whose elements are all 0 or empty.
;; In: B = how many dimensions it has; A = 0 if each goes to 10, and not 0 if their last subscripts are on
;;   <Memory::Stack>; the name at <Name>
;; Out: DE = the byte after the array's size, which is the number of its dimensions
MakeArray = $D88A

;; Reads a name in a program. If its offset isn't known, it puts the name on <Memory::Stack>, sets <Name> to it, and has
;; both put back when the caller returns.
;; In: HL = the text
;; Out: carry = set and DE = the offset; carry = clear and DE = the name's place in the program; HL = the text after the
;;   name; <Values::Type> = its type; C = its first letter if it isn't known
GetName = $D906

;; Puts <Name> and <Memory::StackPointer> back when the caller of <GetName> returns.
;; Keeps: AF, BC, DE, HL
PutBack = $D92B

;; Copies a name to <Memory::Stack> in capitals, and finds its type.
;; In: HL = the name's place in the program
;; Out: HL = the text after the name; DE = the copy on the 664 and 6128, and the name's place on the 464
CopyName = $D939

;; Sets <Values::Type> from the code before a name in a program.
;; In: HL = the text
;; Keeps: BC, DE, HL
SetTypeFromCode = $D97F

;; Makes the lists of arrays anew.
RebuildArrayLists = $D999

;; ERASE: erases arrays.
EraseStatement = $D9C0

EraseArray = $D9CC

;; No DEF FN is being worked out.
ForgetCalls = $D9FD

;; Makes a `FunctionCall` for a function that is going to be worked out.
;; Keeps: HL
BeginCall = $DA07

;; Makes the parameters of the new `FunctionCall` known.
;; Keeps: DE, HL
UseParameters = $DA27

;; Takes the last `FunctionCall` away with its parameters.
EndCall = $DA30

;; Makes a parameter of a function. Its value goes to <Memory::Stack>.
;; In: HL = the text, at the parameter's name
;; Out: HL = the text after the name; DE = where its value goes; B = its type
AddParameter = $DA4B

;; Calls a routine for each string of the variables, arrays and parameters that isn't empty.
;; In: DE = the routine; it gets A = the string's length, BC = its address and DE = where the address's high byte is
;; Keeps: DE
ForEachString = $DA74

;; Does the same for the variables in a list.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the routine
;; Keeps: DE
CallForList = $DACE

;; Does the same for a string.
;; In: HL = where its length and address are; DE = the routine
;; Keeps: BC, DE
CallForOne = $DAE7

.endscope

.scope Input continued

;; LINE INPUT: gives a string variable a whole line.
LineInput = $DAF8

;; Reads a line for LINE INPUT.
;; Out: HL = the line, with a 0 at its end
ReadLine = $DB1A

;; INPUT: gives values to variables.
InputStatement = $DB2B

;; Shows INPUT's prompt and reads a line, until its items fit the variables. A file's items are read later, one by one.
;; In: HL = the text
;; Out: HL = the text at the first variable; DE = the line that was typed
GetLine = $DB47

Redo = $DB77

;; Shows the text of an INPUT, if it has one, but not for a file.
;; In: HL = the text
;; Out: HL = the text at the first variable; carry = set if a comma follows it, so that no `? ` comes
ShowPrompt = $DB89

;; Reads a line for INPUT and LINE INPUT, and ends the line on the screen unless a `;` follows INPUT.
;; Out: HL = <Console::InputLine>
ReadTypedLine = $DBAD

;; Reads an item and gives it to a variable.
;; In: HL = the line; DE = where the variable's value goes; <Values::Type> = its type; A = another character that ends
;;   the item
;; Out: HL = the line after the item, and on the 464 after the character that ended it
AssignItem = $DBBC

;; Finds if the items of a line fit the variables of an INPUT.
;; In: HL = the text at the first variable; DE = the line
;; Out: carry = set if they fit
;; Keeps: DE, HL
Test = $DBD3

;; Reads a number or a string.
;; In: HL = the line, unless the input is from a file; <Values::Type> = the type; A = another character that ends the
;;   item
;; Out: carry = set if it has the right type, and its value in <Values::Value>; A = the type; HL = the line after it
ReadItem = $DC02

;; In: HL = the line; E = another character that ends the string
ReadString = $DC21

;; Reads the characters of a number from the file.
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
ReadNumberFromFile = $DC38

;; Reads a string from the file, with or without `"`.
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
ReadStringFromFile = $DC47

IsQuote = $DC63

ReadLineFromFile = $DC66

;; Reads characters from the file, up to 255 of them, until one that ends them.
;; In: A = the first character; DE = a routine that sets zero for the last one
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
ReadUntil = $DC6E

;; Out: carry = set and A = the first character that isn't a blank; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
SkipBlanksInFile = $DC9D

;; Reads a character from the file, and takes CR and LF, in either order, as one.
;; Out: carry = set and A = the character; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
ReadCharacter = $DCA8

;; Out: zero = set for a blank, a comma or the end of a line
;; Keeps: A, BC, DE, HL, IX, IY
IsEndOfNumber = $DCC6

;; Out: zero = set for a comma or the end of a line
;; Keeps: A, BC, DE, HL, IX, IY
IsEndOfItem = $DCCA

IsReturn = $DCCD

;; Out: zero = set for a space, a tab or a line feed
;; Keeps: A, BC, DE, HL, IX, IY
IsBlank = $DCD0

.endscope

.scope Data continued

;; RESTORE: makes READ go on with a line, or with the first one.
RestoreStatement = $DCD9

;; Makes READ start with the first line.
;; Keeps: HL
Restore = $DCE5

;; READ: gives the program's data to variables.
Read = $DCEB

;; In: HL = where READ goes on; on the stack: HL for the caller
SetNext = $DD12

;; Goes to the next item.
;; In: HL = where READ is
;; Out: HL = the character before the item: a comma or DATA
;; Keeps: C, D, IX, IY
FindItem = $DD17

.endscope

.scope Statements continued

;; The same for the character or token that follows the call.
Expect = $DD37

;; Goes to the next character that isn't a space.
;; In: HL = the character before it
;; Out: HL = the character; A = the same; zero set at the end of the statement; carry clear
;; Keeps: BC, DE, IX, IY
GetNext = $DD3F

;; Raises a syntax error unless the statement ends here.
;; In: HL = the text
;; Keeps: BC, DE, HL, IX, IY
ExpectEnd = $DD4A

;; Out: carry = set if the statement ends at HL; A = the character
;; Keeps: BC, DE, HL, IX, IY
TestEnd = $DD51

;; Skips spaces, and then a comma with the spaces after it if there is one.
;; In: HL = the text
;; Out: carry = set if there was a comma; HL = the text after it, or at the first character that isn't a space
;; Keeps: BC, DE, IX, IY
SkipComma = $DD55

;; Skips spaces, tabs and line feeds.
;; In: HL = the text
;; Out: HL = the first other character; A = the same
;; Keeps: BC, DE, IX, IY
SkipBlanks = $DD61

;; Runs the last statement again.
Repeat = $DD71

;; Runs the program.
;; In: HL = the byte before a statement
Run = $DD74

;; Runs the program from a line.
;; In: HL = the line
RunLine = $DD93

;; Runs a statement.
;; In: HL = the statement; A = its first character
RunStatement = $DDAB

RaiseUnknown = $DDC3

RaiseSyntaxError = $DDC6

;; Leaves the program: no line of it runs.
;; Keeps: A, BC, DE, IX, IY
SetDirect = $DDCB

;; In: HL = the line that runs, at its number
;; Keeps: A, F, BC, DE, HL, IX, IY
SetLine = $DDCE

;; Out: HL = the line that runs, at its number; 0 in the direct mode
;; Keeps: A, F, BC, DE, IX, IY
GetLine = $DDD2

;; Out: carry = set and HL = the number of the line that runs; carry = clear in the direct mode
;; Keeps: BC, DE, IX, IY
GetLineNumber = $DDD6

;; Reads the number of a line.
;; In: HL = the line at its number, or 0 for none
;; Out: carry = set and HL = the number; carry = clear and HL = 0 for none
;; Keeps: BC, DE, IX, IY
ReadLineNumber = $DDD9

;; TRON: shows the numbers of the lines that run.
;; Keeps: BC, DE, HL, IX, IY
Tron = $DDE2

;; TROFF: ends TRON.
;; Keeps: BC, DE, HL, IX, IY
Troff = $DDE6

;; Shows a line's number for TRON.
ShowTrace = $DDEB

;; The statements, from <Token::AFTER> on. A routine gets HL = the text after the token with the spaces skipped, A = the
;; character there, and zero set at the end of the statement. It returns HL = the text after the statement.
Table = $DE01

.endscope

.scope Tokenizer continued

;; Turns a line into tokens.
;; In: HL = the text, with a 0 after it
;; Out: HL = the tokens, at <Memory::Bottom>, with three times 0 after them; BC = their length with the first 0
;; Keeps: DE
Tokenize = $DEBB

;; Makes the next token.
;; In: HL = the text; DE = where the token goes; BC = the bytes that are left
;; Out: HL, DE, BC = the same after it
MakeToken = $DEE1

;; Writes a byte of the tokens.
;; Keeps: HL, IX, IY
Write = $DF25

;; The tokens whose line stays as it is up to the next colon.
RawTokens = $DF30

CopyCharacter = $DF35

;; Copies the text up to a colon that isn't in quotes, or to the end of the line. The 664 and 6128 leave out characters
;; from 128 on that aren't in quotes.
;; Keeps: IX, IY
CopyStatement = $DF38

;; Forgets what came before: digits are numbers.
;; Out: A = 0; zero set
;; Keeps: BC, DE, HL, IX, IY
Reset = $DF49

;; Makes a token of a keyword or of a variable's name.
;; In: HL = the text; DE and BC as for <MakeToken>
;; Out: carry = set if it is written; carry = clear and A = the token if the caller has to
MakeWord = $DF4E

;; The tokens that line numbers follow.
LineNumberTokens = $DFDC

;; Finds the type that a name's last character gives.
;; In: A = the character
;; Out: carry = set and A = the type for `!`, `$` and `%`; carry = clear for others
;; Keeps: BC, DE, HL, IX, IY
GetSuffixType = $DFEA

;; Makes a token of a number, or of a line number after such tokens as <Token::GO_TO>.
Number = $DFFF

;; Copies text that isn't a number that BASIC can keep.
;; In: HL = the text; DE = its end; on the stack: where it goes
CopyText = $E04A

;; Makes a token of a number after `&`.
BasedNumber = $E05A

;; Makes a token of an operator, a string and other characters.
;; Keeps: IX, IY
Symbol = $E080

;; Finds what digits mean after a character or an operator.
;; In: A = the token
;; Out: A = the new <State>
;; Keeps: BC, DE, HL, IX, IY
GetNextState = $E0B3

;; Copies a string with its quotes.
;; Keeps: IX, IY
CopyString = $E0BF

;; Makes a token of a command after `|`: a 0 and the name follow it.
;; Keeps: IX, IY
BarCommand = $E0CD

;; Sets the highest bit of the last byte.
;; Keeps: BC, DE, HL, IX, IY
MarkEnd = $E0DF

Apostrophe = $E0E6

;; Writes A and the rest of the line as it is.
;; Keeps: IX, IY
CopyLine = $E0ED

.endscope

.scope Listing

;; LIST: shows the program or some of its lines, or writes them to a stream.
ListStatement = $E0F7

;; Writes lines to the stream for output.
;; In: BC = the first line's number; DE = the last one's
ListLines = $E10D

;; Writes a character of a line. On the screen a control code appears as its shape.
;; In: HL = where it is
;; Keeps: BC
WriteCharacter = $E145

;; Turns a line into text, at <Console::InputLine>.
;; In: HL = the line
;; Keeps: DE
ToText = $E163

;; Turns a token into text.
;; In: HL = the token; BC = where the text goes; D = the bytes that are left; E = 1 if a space has to come before a word
;; Out: HL, BC, D, E = the text, the place, the space left and the state after it
TokenToText = $E196

;; Adds a character to the text, unless it is full.
;; Keeps: A, E, HL, IX, IY
Add = $E1FE

BarCommand = $E205

;; Adds a name, whose last character has its highest bit set.
;; In: HL = the name
;; Out: HL = the address after it
;; Keeps: E, IX, IY
AddName = $E20F

;; Adds a space if one is needed.
;; In: E = 1 if it is
;; Keeps: HL, IX, IY
AddSpace = $E21A

;; Keeps: E, HL, IX, IY
AddSpaceAlways = $E21C

KeywordOnly = $E220

;; Adds a constant's number to the text.
;; In: HL = the constant's token
;; Out: HL = the address after it
;; Keeps: E
ConstantToText = $E253

.endscope

.scope Keywords

;; In: A = a letter, in upper case
;; Out: DE = the keywords that start with it
;; Keeps: BC, HL, IX, IY
GetForLetter = $E2DD

;; Finds a token's keyword.
;; In: A = the token
;; Out: A = the first letter and HL = the rest; A = 0 and HL = the whole for an operator
;; Keeps: BC, DE
GetWord = $E2ED

;; Finds a token in a list.
;; In: HL = the list; C = the token
;; Out: carry = set and HL = its word; carry = clear and HL = the list's end if it isn't there
;; Keeps: BC, DE, IX, IY
FindToken = $E313

;; Finds which word of a list a text starts with.
;; In: HL = the text; DE = the list
;; Out: carry set, HL = the text after the word and DE = where its token is; or clear, HL = the text and DE = the list's
;;   end
;; Keeps: B, IX, IY
FindWord = $E327

;; The lists of the keywords for the letters from A to Z.
Table = $E354

;; The keywords with Z.
Z = $E388

;; The keywords with Y.
Y = $E38D

;; The keywords with X.
X = $E392

;; The keywords with W.
W = $E39A

;; The keywords with V.
V = $E3B8

;; The keywords with U.
U = $E3C0

;; The keywords with T.
T = $E3CF

;; The keywords with S.
S = $E3FB

;; The keywords with R.
R = $E43B

;; The keywords with Q.
Q = $E485

;; The keywords with P.
P = $E486

;; The keywords with O.
O = $E4AA

;; The keywords with N.
N = $E4E2

;; The keywords with M.
M = $E4ED

;; The keywords with L.
L = $E513

;; The keywords with K.
K = $E53F

;; The keywords with J.
J = $E543

;; The keywords with I.
I = $E547

;; The keywords with H.
H = $E568

;; The keywords with G.
G = $E572

;; The keywords with F.
F = $E57E

;; The keywords with E.
E = $E58A

;; The keywords with D.
D = $E5B9

;; The keywords with C.
C = $E5EF

;; The keywords with B.
B = $E62A

;; The keywords with A.
A = $E635

;; The operators and other signs. A tab stands for spaces that can be left out.
Operators = $E64B

.endscope

.scope Program continued

;; Makes the program empty.
;; Out: A = 0; HL = <Memory::ProgramEnd>
;; Keeps: BC, DE, IX, IY
Erase = $E676

;; Turns the addresses that GOTO and others have put into the program back into the numbers of the lines.
;; Keeps: BC, DE, HL, IX, IY
ForgetAddresses = $E687

;; The routine for <ForEachStatement> of <ForgetAddresses>.
;; Keeps: BC, IX, IY
ForgetInStatement = $E69D

;; Puts a line that was typed into the program, if it starts with a number.
;; In: HL = the text
;; Out: carry = set if there is nothing else to do, with zero = set for an empty line; carry = clear and zero = set if
;;   the line has no number, a direct command; both clear if its number is 0 or too large
PutTypedLine = $E6BC

;; Puts a line into the program, in place of the one with its number.
;; In: HL = the text after the number; DE = the number
PutLine = $E6D2

;; Removes a part of the program.
;; In: HL = where it is; BC = its size
;; Keeps: IX, IY
RemoveLines = $E70B

;; DELETE: removes lines from the program.
DeleteStatement = $E728

;; Reads the numbers of the first line and the last one, and finds the lines.
GetLinesToDelete = $E737

;; Removes the lines that <GetLinesToDelete> has found.
;; Keeps: IX, IY
DeleteLines = $E75A

;; Reads the number of a line, finds the line, and puts its address into the program in place of the number, so that it
;; is found at once the next time.
;; In: HL = the number's token
;; Out: DE = the 0 before the line; HL = the text after the number, and on the 664 and 6128 after the spaces there
;; Keeps: IX, IY
GetLineAddress = $E767

;; Finds a line, or raises <Error::NO_SUCH_LINE>.
;; In: DE = its number
;; Out: HL = the line; BC = its length
;; Keeps: DE, IX, IY
FindLine = $E79A

;; Finds a line.
;; In: DE = its number
;; Out: carry set, HL = the line and BC = its length; or clear and HL = where it would be
;; Keeps: DE, IX, IY
TryLine = $E7A3

;; Finds a line from a line on.
;; In: DE = its number; HL = the line to start with
;; Out: carry, HL, BC = the same as for <TryLine>
;; Keeps: DE, IX, IY
TryLineFrom = $E7A7

;; Finds the first line with a higher number.
;; In: DE = the number
;; Out: HL = the line, or the program's end
;; Keeps: DE, IX, IY
FindAfter = $E7C1

;; RENUM: gives lines new numbers, and changes them in the statements that use them.
Renumber = $E7DF

;; The routine for <ForEachStatement> that puts the addresses of lines in place of their numbers.
;; Keeps: IX, IY
FindInStatement = $E864

;; The routine for <ForEachStatement> that shows the numbers that have no line.
ShowInStatement = $E888

;; Goes to the ELSE of an IF.
;; In: HL = the text after THEN
;; Out: zero = clear and HL = the text after ELSE; zero = set and HL = the line's end if there is none
;; Keeps: C, DE, IX, IY
SkipToElse = $E89F

;; Skips the indexes of an array, if there are any.
;; In: HL = the character after the name
;; Out: HL = the character after the brackets
;; Keeps: C, DE, IX, IY
SkipIndexes = $E8C1

;; Goes to the end of the statement.
;; In: HL = its text
;; Out: HL = the colon's token, or the line's end
;; Keeps: C, DE, IX, IY
SkipStatement = $E8EF

;; Goes to the end of the line.
;; In: HL = the text
;; Out: HL = the 0 at its end; A = 0
;; Keeps: C, DE, IX, IY
SkipLine = $E8F3

;; Calls a routine for each statement of the program. <Statements::GetLine> gives the routine the line.
;; In: BC = the routine; it gets HL = the byte before the statement and returns HL = its end and A = the token there
;; Keeps: BC, IX, IY
ForEachStatement = $E8FF

;; Goes to the next statement, also in the next line. NEXT and WEND are looked for in this way.
;; In: HL = the text; C = the error to raise at the program's end; DE = where the line has its number
;; Out: HL = the token before the statement, or the last byte of the line's number; DE for the line
;; Keeps: BC, IX, IY
FindStatement = $E923

;; Goes to the next place in the line where a statement can start.
;; In: HL = the text
;; Out: A = <Token::END_OF_STATEMENT>, <Token::THEN> or <Token::ELSE>, or 0 at the line's end; HL = where it is
;; Keeps: BC, DE, IX, IY
FindInLine = $E935

;; Goes to the next token.
;; In: HL = the last byte of the one before
;; Out: A = the token, 0 or 1 at the end of the statement; HL = its last byte
;; Keeps: BC, DE, IX, IY
SkipToken = $E943

;; Takes the variables' addresses out of the program, before it is saved.
;; Keeps: BC, DE, HL, IX, IY
ForgetVariables = $E989

;; The routine for <ForEachStatement> of <ForgetVariables>.
;; Keeps: BC, IX, IY
ForgetInNames = $E996

.endscope

.scope Loading continued

;; RUN: starts the program, from a line if one is given, or loads a program and starts it.
RunStatement = $E9BD

;; LOAD: loads a program, or a part of the memory.
LoadStatement = $E9F6

;; Reads the name of a file for RUN or LOAD and opens it. A program clears the memory; of a binary file the address is
;; read or taken from the file.
;; Out: carry = set for a program; clear for a binary file
OpenFile = $EA0D

;; Reads the binary file. <Machine::BootProgram> calls it for RUN once the memory is clear.
;; Out: carry = set and HL = where the program starts, if it is read
;; Keeps: IY
BootFile = $EA30

;; CHAIN: runs another program with the same variables; CHAIN MERGE adds it to the program first.
ChainStatement = $EA3C

;; MERGE: adds a program's lines to the program.
MergeStatement = $EAA6

;; Merges a program that was saved as tokens. The old one moves up below the variables, and the lines of both come down
;; from there in their order.
MergeTokens = $EAB5

;; Copies the lines of the old program that are left.
;; Keeps: BC, DE, IX, IY
CopyRest = $EB1A

RaiseMemoryFull = $EB34

RaiseEndOfFile = $EB38

;; Copies a line of the old program to the end of the merged one.
;; In: HL = the line
;; Out: HL = the address after it
;; Keeps: A, BC, DE, IX, IY
CopyLine = $EB48

;; Reads a line's tokens from the file to the end of the merged program.
;; In: HL = its length; DE = its number
;; Keeps: BC, IY
ReadLine = $EB5E

;; Reads two bytes of the file.
;; Out: DE = them
;; Keeps: BC, HL, IY
ReadWord = $EB84

;; Reads the name of a file and opens it.
;; Out: A = its type; BC = its length; DE = its address
OpenForLoad = $EB8F

;; Merges the file that is open.
MergeFile = $EB9D

;; Loads the file that is open, a program as tokens or as text.
LoadFile = $EBA8

;; SAVE: saves the program as tokens, protected (P) or as text (A), or a part of the memory (B).
SaveStatement = $EC09

;; What SAVE's letters do.
Kinds = $EC2C

RaiseSyntaxError = $EC38

SaveProtected = $EC3D

;; Saves the program as tokens.
;; In: B = the file's type
SaveTokens = $EC3F

;; Saves a part of the memory: its address, its length, and where a program there starts.
SaveBinary = $EC5C

;; Saves the program as text.
;; Keeps: HL
SaveText = $EC87

.endscope

.scope Reading continued

;; Reads a number for VAL, INPUT and READ.
;; In: HL = the text
;; Out: carry = set and it is the value, 0 for a text that starts as no number; carry = clear for a sign, a point or an
;;   `&` without digits, and for a number that is too large; HL = the text after it
ReadNumber = $ECA3

;; Reads a number of a program's line.
;; In: HL = the text
;; Out: carry set, the value and HL = the text after it; A = 2, 10 or 16 for the number's base; or clear, HL = the text
;;   and DE = where the number would end
ReadConstant = $ECBE

;; In: HL = the text
;; Out: carry = set and it is the value; HL = the text after it; A = the number's base; carry = clear if there is no
;;   number or it is too large
Read = $ECC6

;; Skips a sign.
;; In: HL = the text
;; Out: D = $FF for a `-` and 0 without one; zero set if there was a sign; HL = the text after it; A = the character
;;   there without one
;; Keeps: BC, E, IX, IY
ReadSign = $ED44

;; Reads digits, which can have spaces between them.
;; In: HL = the text; DE = where they go; B = how many there are; C = 0 before the point
;; Out: HL = the text after them; A = the character that isn't a digit; DE, B and C changed
;; Keeps: IX, IY
ReadDigits = $ED53

;; Reads the exponent, and changes it for the digits after the point and for those that weren't kept.
;; In: A = the character; HL = the text; B = the number's digits, without zeros at the start; C = the digits after the
;;   point
;; Out: A = the exponent; HL = the text after it
;; Keeps: BC, IX, IY
ReadExponent = $ED77

;; Goes to the next character that isn't a space, and over it.
;; Keeps: BC, DE, IX, IY
SkipCharacter = $EDC9

;; Makes a number of digits.
;; In: HL = the digits, with $FF after them
;; Out: HL = <Binary>, the number, low byte first
;; Keeps: IX, IY
ToBinary = $EDCE

;; Reads the number of a line.
;; In: HL = the text
;; Out: carry set, DE = the number and HL = the text after it; or clear, HL = the text and DE = where the digits end,
;;   with zero set if there are none
;; Keeps: BC, IX, IY
ReadLineNumber = $EE04

;; Reads a number after `&`, or `&X` or `&H`.
;; In: HL = the `&`
;; Out: carry, HL, A = as for <ReadInteger>
;; Keeps: IX, IY
ReadBased = $EE1C

;; Reads a whole number.
;; Keeps: IX, IY
ReadDecimal = $EE35

;; Reads a whole number.
;; In: HL = the text; B = the base
;; Out: DE = the number; HL = the text after it; A = the base; carry set if it has at most 16 bits; otherwise zero set
;;   if there were no digits
;; Keeps: B, IX, IY
ReadInteger = $EE37

;; Reads a digit.
;; In: DE = the text; B = the base
;; Out: carry set, A = the digit and DE = the text after it; or clear, A = 0 and zero set
;; Keeps: BC, HL, IX, IY
ReadDigit = $EE61

.endscope

.scope Formatting continued

;; Writes an integer without a sign.
;; In: HL = the integer
ShowInteger = $EE79

;; Makes text of an integer without a sign.
;; In: HL = the integer; the 464 takes the value instead
;; Out: HL = the text, with a 0 after it
;; Keeps: BC, DE, IY
IntegerToText = $EE82

;; Makes text of the value, without a space before it.
;; Out: HL = the text, with a 0 after it
;; Keeps: BC, DE
ValueToText = $EE8F

;; Makes text of the value for PRINT.
;; Out: HL = the text, with a 0 after it
ValueForPrint = $EE9D

;; Makes text of the value.
;; In: A = `Format`; with <Format::FIXED> also H = the places before the point, and L = those after it with the point
;; Out: HL = the text, with a 0 after it
FormatValue = $EE9F

;; Makes text of a whole number and a power of 10.
;; In: A = `Format`; HL, B, C and E as <Math::ToDecimal> gives them
;; Out: HL = the text, with a 0 after it
;; Keeps: IX, IY
FormatBinary = $EEA7

;; Puts the point and the exponent into the digits.
;; In: HL = the digits; C = how many; E = the exponent; D = `Format`
;; Out: HL = the text; B = the digits before the point
;; Keeps: IX, IY
PlacePoint = $EED4

;; Makes a number with an exponent for USING.
;; Keeps: IX, IY
WithExponent = $EF27

;; Adds the exponent to the text.
;; In: E = the exponent
;; Keeps: B, D, HL, IX, IY
AddExponent = $EF62

;; Rounds a number to its places after the point.
;; Keeps: DE, IX, IY
Fixed = $EF88

;; Puts the point in, if there are places after it.
;; Keeps: B, DE, IX, IY
PlacePointIfAny = $EF9B

;; In: HL = the digits; B = how many are before the point
;; Out: HL = the text
;; Keeps: B, DE, IX, IY
InsertPoint = $EFA0

;; Puts a character into the text. What is before it moves down.
;; In: HL = the text; A = how many characters are before it; C = the character
;; Out: HL = the text
;; Keeps: BC, DE, IX, IY
Insert = $EFA3

;; Adds the zeros after the point of a number below 1.
;; In: HL = the digits; C = how many; E = the exponent
;; Out: B = the digits before the point; HL and C with the zeros
;; Keeps: DE, IX, IY
AddLeadingZeros = $EFB4

;; Rounds the digits.
;; In: HL = the digits; A = how many stay
;; Out: HL = the digits; C = how many, but on the 464 changed if they are rounded up; B is one more if there is a new
;;   first digit
;; Keeps: DE, IX, IY
RoundAt = $EFC8

;; Adds 1 to a decimal number.
;; In: HL = the address after it; C = its digits
;; Out: carry = set if it fits; otherwise it is clear, with zero = set after all nines
;; Keeps: B, DE, IX, IY
AddOne = $EFE1

;; Adds zeros at the end; the text moves down.
;; In: HL = the text; C = its digits; A = how many zeros
;; Out: HL = the text
;; Keeps: BC, DE, IX, IY
AddZeros = $EFEF

;; Takes zeros off the end of the digits.
;; In: B = the exponent, or a count; C = the digits
;; Out: B = one higher for each zero, C = one lower; HL = the digits on the later models
;; Keeps: DE, IX, IY
RemoveZeros = $F00E

;; Finds how many digits can be before the point.
;; In: B = the sign; D = `Format`
;; Out: A = how many; carry set if it is negative, and zero set for 0
;; Keeps: C, DE, HL, IX, IY
GetRoom = $F025

;; Finds how many digits have to be after the point.
;; Out: A = how many; zero set for none
;; Keeps: BC, DE, HL, IX, IY
GetPlaces = $F036

;; Puts the commas into the digits before the point.
;; In: HL = the text; B = the digits before the point; D = `Format`
;; Out: HL = the text; B with the commas
;; Keeps: DE, IX, IY
AddCommas = $F03D

;; Puts a zero before the point if there is room for it.
;; Keeps: BC, D, IX, IY
AddZero = $F050

;; Puts the sign of a currency before the number.
;; Keeps: C, D, IX, IY
AddCurrency = $F05F

;; Puts a character before the text.
;; In: HL = the text; A = the character
;; Out: HL = the text
;; Keeps: A, C, D, IX, IY
Prepend = $F065

;; Puts the sign before the number, or after it.
;; Keeps: C, D, IX, IY
AddSign = $F069

;; Puts a character after the text.
;; In: A = the character
;; Keeps: A, BC, DE, HL, IX, IY
Append = $F06F

;; Fills the field before the number up.
;; In: HL = the text; B = its length before the point, on the 464 E
;; Out: HL = the text; <Format::TOO_LONG> in D if the number doesn't fit
;; Keeps: C, E, IX, IY
Pad = $F07C

SetTooLong = $F096

;; Finds the sign that goes to the text.
;; In: B = the sign; D = `Format`
;; Out: A = the character; carry set if it goes after the number or there is none, and zero set if there is none
;; Keeps: C, DE, HL, IX, IY
GetSign = $F09B

;; Makes decimal digits of a whole number.
;; In: DE = its highest byte; C = its bytes; HL = the end of the text
;; Out: HL = the digits; C = how many
;; Keeps: IX, IY
ToDigits = $F0B7

;; Makes decimal digits of a whole number, two in a byte.
;; In: HL = its highest byte; C = its bytes
;; Out: DE = the digits, the lowest first; B = how many bytes
;; Keeps: IX, IY
ToPacked = $F0DD

;; Makes binary digits of an integer.
;; Keeps: IY
ToBinary = $F114

;; Makes hexadecimal digits of an integer.
;; In: HL = the integer's place; C = its type; B = the least number of digits, or 0
;; Out: DE = the digits, with a 0 after them
;; Keeps: IY
ToHexadecimal = $F119

.endscope

.scope Access continued

;; PEEK: gives a byte of the memory, the RAM where a ROM is.
;; Keeps: C, DE, IY
Peek = $F158

;; POKE: changes a byte of the memory.
PokeStatement = $F15F

;; INP: reads a port.
;; Keeps: DE, IY
Inp = $F16D

;; `OUT`: writes to a port.
OutStatement = $F177

;; WAIT: waits until one of some bits of a port is 1, or 0 for the bits of the third number.
WaitStatement = $F17D

;; Reads a port's address, a comma and a byte.
;; Out: BC = the port; A = the byte
GetPortAndByte = $F194

;; Reads a comma and a byte.
;; Out: A = the byte
GetSecondByte = $F199

;; Runs a command of a ROM or of a program in the RAM.
;; In: HL = the `|` in the program's line
BarCommand = $F1A0

;; CALL: calls a program in machine language. It gets A = how many parameters there are, and IX = the last one; each has
;; two bytes, and the first one is the highest.
CallStatement = $F1BA

;; Calls a program with parameters.
;; In: DE = its address; C = the ROM; HL = the text of the parameters
CallFar = $F1BF

.endscope

.scope Print continued

;; Makes the zones of PRINT 13 columns wide.
;; Keeps: BC, DE, HL, IX, IY
ResetZone = $F1F2

;; ZONE: sets how wide the zones are that a comma in PRINT goes by.
;; Keeps: BC
ZoneStatement = $F1F6

;; PRINT: writes values to a stream.
PrintStatement = $F1FD

;; Writes what follows PRINT.
PrintValues = $F208

;; What PRINT can have besides values and USING.
Items = $F224

;; Writes a value. A number has a space after it, and a value that doesn't fit into the line starts a new one.
PrintItem = $F233

;; A comma in PRINT: goes to the next zone.
NextZone = $F25C

;; SPC in PRINT: writes spaces.
Spaces = $F277

;; TAB in PRINT: goes to a column, in the next line if the column is passed.
Tabulate = $F280

;; Writes spaces.
;; In: A = how many
WriteSpaces = $F295

;; Reads the number in brackets after SPC or TAB.
;; Out: DE = the number
GetArgument = $F2A0

;; Makes a number less than the stream's width; a negative one becomes 0.
;; In: DE = the number
;; Out: E = the number modulo the width, or the number if there is no limit
;; Keeps: BC, HL, IX, IY
LimitToWidth = $F2AF

;; USING: writes values as a format says.
Using = $F2C4

.endscope

.scope Print continued
.scope Using

IsDone = $F30F

.endscope
.endscope

.scope Print continued

;; Writes the format's text up to the next field, and the value in the field.
;; In: DE = the format; B = its length; the value, unless <IsDone> is set
;; Out: carry = set if there was a field; DE, B = the rest
;; Keeps: HL
UseFormat = $F324

;; Writes the value in a field for a string, if there is one.
;; In: DE = the format; B = its length
;; Out: carry = set if there is a field; DE, B = the rest
StringField = $F350

;; Writes the value in a field for a number, if there is one.
;; In: DE = the format; B = its length
;; Out: carry = set if there is a field; DE, B = the rest
NumberField = $F3A3

;; Reads a field for a number.
;; In: DE = the format; B = its length
;; Out: carry set, C = `Format`, H = the places before the point and L = those after it with the point, and DE and B =
;;   the rest; or clear if there is no field
;; Keeps: IX, IY
ReadNumberField = $F3BA

;; Counts a field's places, and reads what follows them.
;; In: DE = the format; B = its length; C = `Format`; H = the places so far
;; Out: H, L = the places; C = the format; DE, B = the rest
;; Keeps: IX, IY
CountPlaces = $F41B

;; WRITE: writes values to a stream, with commas between them and quotes around the strings.
WriteStatement = $F47B

.endscope

.scope Print continued
.scope WriteStatement

IsDone = $F4BD

.endscope
.endscope

.scope Memory continued

;; Sets BASIC's memory up at the start.
;; In: DE = the first free byte; HL = the last one
;; Out: carry = set if there is too little
;; Keeps: IX, IY
Initialize = $F4C4

;; MEMORY: sets HIMEM.
MemoryStatement = $F4EF

;; Raises an error if a file that LOAD puts somewhere would overwrite BASIC's memory.
;; In: DE = the first byte; BC = the length
;; Keeps: BC, IX, IY
TestLoad = $F501

;; Out: BC = the size of the strings
;; Keeps: A, DE, HL, IX, IY
GetStringsSize = $F51D

;; Adds BC to <ProgramEnd>, and to what follows it.
;; In: BC = the bytes that the program has grown by, or a negative number
;; Keeps: BC, DE, IX, IY
GrowProgram = $F52C

;; Adds BC to <Variables> and to what follows it.
;; Keeps: A, BC, DE, IX, IY
MoveVariables = $F533

;; Adds BC to <Arrays> and to <ArraysEnd>.
;; Keeps: A, BC, DE, IX, IY
MoveArrays = $F53A

;; Adds BC to <ArraysEnd>.
;; Keeps: A, BC, DE, IX, IY
MoveArraysEnd = $F541

;; Moves the variables and arrays right below the strings, so that the program can grow without moving them.
;; Out: BC = their size; DE = the size of the variables without the arrays
;; Keeps: IX, IY
PutVariablesAtTop = $F549

;; Moves the variables and arrays back to the program's end.
;; In: BC, DE = what <PutVariablesAtTop> gave
;; Keeps: IX, IY
PutVariablesBack = $F571

;; Empties <Stack>. Its first byte is 0, as the size of no frame.
;; Keeps: BC, DE, IX, IY
ResetStack = $F58E

;; Takes bytes from <Stack>.
;; In: A = how many
;; Out: HL = the first of them, which is the first free byte now
;; Keeps: BC, DE, IX, IY
Release = $F5A0

;; Puts bytes on <Stack>.
;; In: A = how many
;; Out: HL = the first of them; carry clear
;; Keeps: BC, DE, IX, IY
Allocate = $F5B0

EraseStrings = $F5CA

;; Makes room for a string below the others. It collects the garbage if there isn't enough.
;; In: A = the length
;; Out: DE = the string's place
AllocateString = $F5D1

;; In: BC = the length, negative
;; Out: carry = clear and DE = the string's place; carry = set if there isn't enough room
;; Keeps: BC, IX, IY
TryString = $F5E6

MakeRoomInAll = $F5F8

;; Moves a part of the memory up, up to the end of the arrays, or of the program while the variables are at the top.
;; In: DE = where the room has to be; BC = how much; HL = the end of what moves, for <MakeRoom>
;; Out: HL = the new end
;; Keeps: BC, DE
MakeRoom = $F5FB

;; Finds if a part of the memory can move up below the strings, and collects the garbage if it can't.
;; In: HL = its end; BC = how much
;; Out: carry = clear and DE = its new end; carry = set if it doesn't fit
;; Keeps: BC
TestRoom = $F618

CompareStrings = $F622

;; Out: HL = the size of the free memory; DE = <ArraysEnd>
;; Keeps: A, IX, IY
GetFree = $F628

;; Gives the buffer for the input file, and makes both buffers if there are none.
;; Out: DE = the buffer
;; Keeps: BC, HL
GetInputBuffer = $F632

;; Makes the files' buffers if there are none. The 464 also marks the output's as used.
;; Out: DE = the output's buffer
;; Keeps: BC, HL
MakeBuffers = $F637

;; The input file doesn't need its buffer any more.
;; Keeps: HL
ReleaseInputBuffer = $F66D

;; The output file doesn't need its buffer any more.
;; Keeps: HL
ReleaseOutputBuffer = $F671

;; Gives the buffers' memory back if no file uses them and they are right above HIMEM.
;; Keeps: HL
ReleaseUnusedBuffers = $F675

ForgetBuffers = $F68F

;; SYMBOL: gives a character another shape; SYMBOL AFTER sets how many can have one.
Symbol = $F69D

;; SYMBOL AFTER: sets the first character whose shape can be changed, and makes room for the shapes.
SymbolAfter = $F6CD

;; Makes room for the shapes of characters below HIMEM, and copies them from the ROM.
;; In: DE = the first character; 256 for none
MakeCharacters = $F706

;; Gives memory back if it is right above HIMEM.
;; In: DE = the byte before it; HL = its size
;; Out: zero = set if it was there
ReleaseTop = $F72E

RaiseMemoryFull = $F73E

;; Lowers HIMEM.
;; In: HL = the size; BC = the least that HIMEM can become
;; Out: HL = the new <Top>
AllocateTop = $F743

;; Changes <Top>, and moves the strings.
;; In: DE = the new one
;; Out: HL = the same
SetTop = $F750

;; Changes a string's address when the strings move, unless it is in the program.
;; In: BC = the address; DE = where its high byte is
;; Keeps: BC, IX, IY
MoveString = $F7BB

.endscope

.scope Strings continued

;; Makes a string of the text between quotes. It stays in the program.
;; In: HL = the `"`
;; Out: HL = the text after the string
GetLiteral = $F7CB

;; Makes a string of a text that a 0 ends.
;; In: HL = the text
;; Out: HL = the 0
FromText = $F7DC

;; Makes a string of a text for INPUT and READ. It ends at a comma, a certain character or the line's end.
;; In: HL = the text; A = the character
;; Out: HL = the end
GetItem = $F7E6

;; Begins a string at HL. The rest of the caller runs from here, and counts the characters in B.
;; In: HL = the text
Begin = $F7F9

;; Takes spaces and the like off the end of a string.
;; In: HL = the end; B = the length
;; Out: B = the length without them
;; Keeps: C, DE, HL, IX, IY
RemoveSpaces = $F80F

;; Writes the string value to the stream for output.
;; Keeps: C
Show = $F828

;; LOWER$: gives the string with small letters.
Lower = $F834

;; Out: A = the small letter of a capital
;; Keeps: BC, DE, HL, IX, IY
ToLower = $F839

;; UPPER$: gives the string with capitals.
Upper = $F842

;; Gives the string with each character changed.
;; In: BC = the routine that changes A
ChangeCharacters = $F845

;; `+` for strings: joins two.
;; In: HL = the left one's length and address; the right one is the value
Join = $F863

;; Copies a string to another place.
;; In: DE = the string; HL = the place; A = the length
;; Out: HL = the byte after the copy; DE = the byte after the string
;; Keeps: A, BC, IX, IY
CopyPart = $F88B

;; Compares two strings.
;; In: HL = the left one's length and address; the right one is the value
;; Out: A = 1 if the left one is less, 0 if they are the same, and -1 if it is greater
;; Keeps: IX, IY
Compare = $F897

;; BIN$: gives the binary digits of an integer.
Bin = $F8BA

;; HEX$: gives the hexadecimal digits of an integer.
Hex = $F8C4

;; Reads the number and the least number of digits for BIN$ and HEX$.
;; Out: DE = the text; HL = the number's place on <Memory::Stack>; C = its type; B = the digits
GetTwo = $F8CE

;; DEC$: gives a number as a format like those of PRINT USING says.
Dec = $F8EA

;; STR$: gives a number's text.
Str = $F91E

;; Makes a string of a text that a 0 ends, with a copy of it.
;; In: HL = the text; on the stack: HL for the caller
CopyText = $F922

;; LEFT$: gives the first characters of a string.
Left = $F93C

;; RIGHT$: gives the last characters of a string.
Right = $F943

;; MID$: gives a part of a string.
Mid = $F94B

;; Makes a string of a part of one.
;; In: DE = the string's length and address; B = the part's length; C = the characters before it
GetPart = $F96D

;; MID$ as a statement: overwrites a part of a variable's string.
MidStatement = $F993

;; Reads a string, a comma and a number.
;; Out: DE = the string's length and address; B = the number
GetStringAndNumber = $F9E9

;; Reads a comma and a number.
;; Out: E = the number, or 255 if a bracket follows
GetOptionalNumber = $F9FB

;; LEN: gives a string's length.
;; Keeps: C, IX, IY
Len = $FA0A

;; ASC: gives the code of a string's first character.
;; Keeps: C, IX, IY
Asc = $FA10

;; CHR$: gives a string of one character.
Chr = $FA16

;; Makes a string of one character.
;; In: A = the character
;; Keeps: BC
MakeFromCharacter = $FA19

;; INKEY$: gives a key's character, or an empty string.
;; Keeps: BC, HL
Inkey = $FA24

MakeFromKey = $FA2A

;; STRING$: gives a string of one character again and again.
StringFunction = $FA36

;; Makes a string of the same character again and again.
;; In: A = the character; B = how often; on the stack: HL for the caller
MakeOfCharacter = $FA54

;; SPACE$: gives a string of spaces.
;; Keeps: HL
Space = $FA57

;; Out: A = the first character of the string value
;; Keeps: C, HL, IX, IY
GetFirstCharacter = $FA70

;; VAL: gives the number at the start of a string.
Val = $FA77

;; Out: A = the value as a number from 0 to 255
;; Keeps: BC, HL, IY
ToByte = $FA92

RaiseImproperArgument = $FA9C

;; INSTR: finds a string in another one.
Instr = $FAA1

;; Finds a string in another one.
;; In: DE, B = the string to look for; HL = the length and address of the string to search; A = where to start
;; Keeps: IX, IY
FindString = $FAD4

;; Copies the variables' strings that are in the program, before it changes.
CopyFromProgram = $FB1B

;; Copies a variable's string if it is in the program, as it is going to be changed.
;; In: HL = the string's length and address
;; Keeps: HL
GetOwn = $FB21

;; Copies a string that is not between HIMEM and the free memory. <Variables::ForEachString> calls it.
;; In: BC = the string's address; DE = where the high byte of it is
MakeOwn = $FB2E

;; Gives a string for DEF FN: a copy, unless it is a temporary one. The 464 doesn't copy a variable's either.
CopyUnlessTemporary = $FB49

;; Gives the string value to a variable. It is copied if it is another variable's.
;; Out: HL = the string's length and address
GetForVariable = $FB59

;; Makes a copy of a string.
;; In: HL = its length and address
;; Out: HL = <NewLength>
Copy = $FB8F

;; Copies a string's length and address.
;; In: DE = from where; HL = to where
;; Out: DE, HL = the bytes after them
;; Keeps: BC, IX, IY
CopyDescriptor = $FBA6

;; Forgets the strings of expressions.
;; Keeps: A, F, BC, DE, IX, IY
ForgetTemporaries = $FBB3

;; Makes the new string the value, in <Temporaries>.
;; Keeps: BC, IX, IY
PushTemporary = $FBBA

;; Takes the string value.
;; Out: B, A = its length; DE = its address; zero = set if it is empty
;; Keeps: C, HL, IX, IY
Take = $FBDA

;; Takes a string, and gives its memory back if it was the last temporary one and is the lowest string.
;; In: HL = its length and address
;; Out: B = its length; DE = its address
;; Keeps: C, IX, IY
Release = $FBE8

;; Takes a string off <Temporaries> if it is the last one there.
;; In: HL = its length and address
;; Out: B = its length; DE = its address; zero set if it was the last one
;; Keeps: C, HL, IX, IY
PopTemporary = $FBFF

;; Makes room for a string, and puts its length and address in <NewLength> and <NewAddress>.
;; In: A = the length
;; Out: DE = the place
;; Keeps: A, BC, HL
Allocate = $FC19

;; FRE: gives the size of the free memory. With a string it collects the garbage first.
;; Keeps: C
Fre = $FC2D

;; Moves the strings that are in use together, up to HIMEM: again and again the highest one that hasn't moved.
;; Keeps: BC, DE, HL
CollectGarbage = $FC3E

;; Finds the string with the highest address below those that have moved.
FindHighest = $FC7B

;; The routine for <Variables::ForEachString> of <FindHighest>.
;; In: BC = a string's address; DE = where the high byte of it is
;; Keeps: BC, IX, IY
TestString = $FC9C

;; Keeps a string as the last one found if none so far was higher.
;; In: BC = a string's address; DE = where the high byte of it is
;; Keeps: BC, IX, IY
MarkString = $FCA3

.endscope

.scope Numbers

;; Makes a whole number and a power of 10 of the value, for its text.
;; Out: HL, B, C, E = as <Math::ToDecimal> gives them
ToDecimal = $FCB3

;; Does the same with an integer without a sign.
;; Keeps: D, IY
UnsignedToDecimal = $FCC3

;; In: HL = the left side; C = its type
Add = $FCCC

RaiseOverflow = $FCDE

;; In: HL = the left side; C = its type
Subtract = $FCE1

;; In: HL = the left side; C = its type
Multiply = $FCF5

;; Compares two numbers.
;; In: HL = the left side; C = its type
;; Out: A = 1 if the left side is less, 0 if they are the same, and -1 if it is greater
;; Keeps: BC
Compare = $FD09

;; The operator `/`. Both sides become real numbers.
;; In: HL = the left side; C = its type
Divide = $FD12

;; In: HL = the left side; C = its type
;; Keeps: C, IY
DivideIntegers = $FD37

;; In: HL = the left side; C = its type
;; Keeps: IY
Modulo = $FD49

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
And = $FD58

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
Or = $FD63

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
Xor = $FD6D

Not = $FD77

;; ABS: gives a number without its sign.
Abs = $FD85

;; Changes the sign of the value.
;; Keeps: BC, DE, HL, IY
Negate = $FD89

;; Out: A = -1, 0 or 1 for the value's sign, with zero set for 0, and minus set for a number below 0; the 464 gives 0
;;   also for a positive integer whose low byte is 0
;; Keeps: BC, DE, IY
GetSign = $FDA3

;; ROUND: rounds a number.
;; In: HL = the number's place; C = its type; B = the places after the point
Round = $FDAF

;; Rounds a real number to places after the point.
;; In: B = the places; HL = <Values::Value>
RoundReal = $FDCE

;; FIX: takes the fraction off a number.
;; Keeps: IY
Fix = $FDE8

;; INT: rounds a number down.
;; Keeps: IY
Int = $FDED

;; Makes a whole number of a real one.
;; In: DE = the routine of the arithmetic for it
;; Keeps: IY
ToWhole = $FDF0

;; Makes the value an integer, if a whole number is small enough.
;; In: HL = the number without a sign, low byte first; C = the bytes that it needs; B = the sign in bit 7
;; Out: carry = set if it is one now
;; Keeps: BC, DE, IX, IY
TryInteger = $FE06

;; Makes the two sides of an operator the same type.
;; In: HL = the left side's place; C = its type
;; Out: carry set, DE = the left side and HL = the right one for integers; or clear and DE and HL = their places for
;;   real numbers
;; Keeps: BC, IX, IY
Prepare = $FE15

.endscope

.scope Values continued

;; Makes both sides of an operator real numbers. The left one is an integer that was on <Memory::Stack>.
;; Out: DE = the left side; HL = <Value>, the right one
;; Keeps: BC, IX, IY
BothToReal = $FE4F

;; Makes a number of 0 to 65535 the value, as a real number.
;; In: HL = the number
;; Keeps: BC, IX, IY
SetUnsigned = $FE60

;; Makes an integer a real number, where it is.
;; In: HL = the integer's place
;; Keeps: BC, IX, IY
ToRealInPlace = $FE63

;; Makes an integer the value, as a real number.
;; In: HL = the integer
;; Keeps: BC, IX, IY
SetReal = $FE6A

;; Makes a number of 32 bits the value, as a real number.
;; In: DE, HL = the number, with the high half in DE
;; Keeps: BC, IY
SetLong = $FE7C

;; Gives the value as an integer, rounded.
;; Out: HL = the integer
;; Keeps: BC, DE, IY
GetInteger = $FE8D

;; Makes the value an integer, rounded, if it fits.
;; Out: carry = set and HL = the integer; carry = clear if it is too large
;; Keeps: BC, DE, IY
TryInteger = $FE93

;; Makes both sides of an operator integers, rounded.
;; In: HL = the left side; C = its type; the right side is in <Value>
;; Out: DE = the left side; HL = the right one
;; Keeps: BC, IY
BothToInteger = $FE9A

;; Gives the value as an integer, rounded, if it fits.
;; Out: carry = set and HL = the integer; carry = clear if it is too large
;; Keeps: BC, DE, IY
TryValue = $FEA5

;; The same for another number.
;; In: HL = the number's place; A = its type
;; Keeps: BC, DE, IY
TryNumber = $FEAC

;; Gives the value as a number of -32768 to 65535.
;; Out: HL = the number
;; Keeps: C, DE, IY
GetAddress = $FEC2

RaiseOverflow = $FED2

;; Makes the value another type.
;; In: A = the type
;; Keeps: BC, DE, HL, IY
ConvertTo = $FED7

Convert = $FEE5

;; Makes the value a real number.
;; Out: HL = <Value>
;; Keeps: BC, IX, IY
ToReal = $FEEC

;; Makes the value 0, whatever its type.
;; Keeps: A, F, BC, DE, HL, IX, IY
Clear = $FEF3

;; SGN: gives -1, 0 or 1 for a number's sign, but on the 464 also 0 for the integers 256, 512 and so on.
;; Keeps: BC, DE, IY
Sgn = $FF02

;; Makes a byte with a sign the value.
;; In: A = the number
;; Keeps: BC, DE, IX, IY
SetSigned = $FF05

;; Makes a byte the value.
;; In: A = the number
;; Keeps: BC, DE, IX, IY
SetByte = $FF0A

;; Makes an integer the value.
;; In: A = its high byte; L = its low byte
;; Keeps: BC, DE, L, IX, IY
SetHighByte = $FF0C

;; Makes an integer the value.
;; In: HL = the integer
;; Keeps: BC, DE, HL, IX, IY
SetInteger = $FF0D

;; Makes the value's type an integer.
;; Keeps: BC, DE, HL, IX, IY
SetIntegerType = $FF10

;; Makes the value's type a real number.
;; Out: HL = <Value>
;; Keeps: BC, DE, IX, IY
MakeReal = $FF16

;; Makes the value's type a real number.
;; Keeps: BC, DE, HL, IX, IY
SetRealType = $FF19

;; Out: C = the value's type; HL = <Value>
;; Keeps: A, F, B, DE, IX, IY
GetTypeAndPlace = $FF1D

;; Out: A = the value's type
;; Keeps: BC, DE, HL, IX, IY
GetType = $FF23

;; The same as <IsString>.
;; Out: zero = set for a string; A = the value's type
;; Keeps: BC, DE, HL, IX, IY
TestString = $FF27

;; Gives the value if it is a number, and raises an error for a string.
;; Out: carry = set and HL = an integer; carry = clear and HL = <Value> for a real number
;; Keeps: BC, DE, IX, IY
GetNumber = $FF2D

;; Raises an error unless the value is a string.
;; Keeps: BC, DE, HL, IX, IY
ExpectString = $FF3C

RaiseTypeMismatch = $FF40

;; Out: zero = set for a string; A = the value's type
;; Keeps: BC, DE, HL, IX, IY
IsString = $FF45

;; Copies a number or a string's length and address to the value.
;; In: HL = its place; A = its type
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
Load = $FF4B

;; Copies a number, or a string's length and address, of the type that is set.
;; In: HL = its place
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
CopyToValue = $FF4E

;; Puts the value on <Memory::Stack>.
;; Out: C = its type
;; Keeps: B, DE, HL, IX, IY
Push = $FF53

;; Copies the value to a variable.
;; In: HL = the variable's place
;; Out: DE = the byte after it
;; Keeps: BC, IX, IY
Store = $FF62

;; Copies as many bytes as the value's type has.
;; In: HL = from where; DE = to where
;; Out: HL, DE = the bytes after them
;; Keeps: BC, IX, IY
Copy = $FF66

.endscope

.scope Helpers

;; Out: carry = set if A was a letter; A = its capital
;; Keeps: BC, DE, HL, IX, IY
IsLetter = $FF71

;; Out: carry = set if A was a letter, a digit or `.`; A = its capital
;; Keeps: BC, DE, HL, IX, IY
IsNameCharacter = $FF7B

;; Out: carry = set if A is a digit or `.`
;; Keeps: A, BC, DE, HL, IX, IY
IsNumberCharacter = $FF7F

;; Out: carry = set if A is a digit
;; Keeps: A, BC, DE, HL, IX, IY
IsDigit = $FF83

;; Out: A = the capital, if A was a small letter
;; Keeps: BC, DE, HL, IX, IY
ToUpper = $FF8A

;; Looks for a byte in a table with routines.
;; In: A = the byte; HL = the table: the number of its entries, the routine for all other bytes, and the entries of a
;;   byte and its routine
;; Out: HL = the routine
;; Keeps: A, F, BC, DE, IX, IY
Find = $FF93

;; Looks for a byte in a list.
;; In: A = the byte; HL = the list, which 0 ends
;; Out: carry = set if it is there; HL = the byte after it
;; Keeps: A, BC, DE, IX, IY
Contains = $FFAA

;; Compares HL with DE, without signs.
;; Out: carry = set if HL is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
CompareDe = $FFB8

;; Compares HL with BC, without signs.
;; Out: carry = set if HL is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
CompareBc = $FFBE

;; Nothing calls it.
;; Out: DE = HL - DE
;; Keeps: A, BC, HL, IX, IY
SubtractToDe = $FFC4

;; Out: HL = HL - DE; carry set if DE was higher
;; Keeps: A, BC, DE, IX, IY
Subtract = $FFCF

;; Out: BC = HL - DE
;; Keeps: A, DE, HL, IX, IY
GetDistance = $FFDA

;; Nothing calls it.
;; Out: HL = HL - BC
;; Keeps: A, BC, DE, IX, IY
SubtractBc = $FFE7

;; Copies bytes from the first one on.
;; In: HL = from where; DE = to where; BC = how many, not 0
;; Out: HL, DE = the bytes after them; BC = 0
;; Keeps: A, IX, IY
CopyUp = $FFF2

;; Copies bytes from the last one on.
;; In: HL = the last byte; DE = where it goes; BC = how many, not 0
;; Out: HL, DE = the bytes before them; BC = 0
;; Keeps: A, IX, IY
CopyDown = $FFF5

JumpToHl = $FFF8

JumpToBc = $FFF9

JumpToDe = $FFFB

;; Nothing uses these bytes.
Unused = $FFFD

.endscope

