; rom: $C000-$FFFF sha256=58503070d553d7152a2dbce40976418281a8bf1f4a5a7ede75269f2e39275977
; data: $C000-$C005
; data: $C033-$C045
; data: $C0D7-$C0DD
; data: $C210-$C210
; data: $C468-$C468
; data: $C5A1-$C5A1
; data: $C63A-$C63A
; data: $C6A1-$C6A1
; data: $C771-$C771
; data: $C7E6-$C7E6
; data: $C894-$C894
; data: $C915-$C915
; data: $C98B-$C98B
; data: $CB2D-$CB2D
; data: $CBF1-$CC00
; data: $CC1C-$CC25
; data: $CC3D-$CC3D
; data: $CCBE-$CCBE
; data: $CD14-$CE72
; data: $CE9F-$CEB7
; data: $CF30-$CF30
; data: $CFED-$D00D
; data: $D058-$D073
; data: $D091-$D091
; data: $D117-$D12A
; data: $D174-$D174
; data: $D1E5-$D23E
; data: $D2BD-$D2BD
; data: $D2DA-$D2DA
; data: $D583-$D598
; data: $D684-$D684
; data: $D688-$D688
; data: $DB16-$DB16
; data: $DB79-$DB8A
; data: $DBA2-$DBA2
; data: $DBCC-$DBCC
; data: $DC37-$DC37
; data: $DEE0-$DFA3
; data: $E011-$E016
; data: $E0C3-$E0D0
; data: $E418-$E760
; data: $E863-$E863
; data: $EB1F-$EB1F
; data: $EC7B-$EC7B
; data: $ECEC-$ECEC
; data: $ED00-$ED0B
; data: $F25B-$F25B
; data: $F28C-$F28D
; data: $F2C3-$F2D1
; data: $F387-$F387
; data: $F6AE-$F6AE
; data: $F878-$F878
; data: $F928-$F928
; data: $FAD8-$FAD8
; data: $FD86-$FD86
; data: $FEFE-$FEFE
; data: $FF65-$FF65
;; The names of the CPC 6128's Locomotive BASIC, $C000-$FFFF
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


;; Where <Prompt::IsAutomatic> and the variables after it are.
PROMPT_VARIABLES = $AC01

.scope Prompt continued

;; Not 0 while AUTO gives the line numbers.
IsAutomatic = $AC01

;; AUTO's next line number.
AutomaticLine = $AC02

;; The distance of AUTO's line numbers.
AutomaticStep = $AC04

.endscope


;; Where <Streams::Output> and the variables after it are.
STREAMS_VARIABLES = $AC06

;; The streams, and where the printer and the screen are in their lines.
.scope Streams

;; The stream for output: 0 to 7 for a window, 8 for the printer and 9 for the file.
Output = $AC06

;; The stream for input: 0 to 7 for a window and 9 for the file.
Input = $AC07

;; The printer's column, from 1.
PrinterColumn = $AC08

;; The characters in a line of the printer, from WIDTH; 255 for no limit.
PrinterWidth = $AC09

;; The column in the output file, from 1.
FileColumn = $AC0A

;; Not 0 if ESC only pauses at first and breaks at the second; 0 after ON BREAK CONT, which makes ESC do nothing.
BreakPauses = $AC0B

.endscope


;; Where <Loops::IsNext> and the variables after it are.
LOOPS_VARIABLES = $AC0C

;; FOR and WHILE.
.scope Loops

;; Not 0 if the loop's variable takes its step before the comparison with the end; 0 at FOR.
IsNext = $AC0C

;; FOR's first value.
Start = $AC0D

;; What follows FOR's NEXT, or its variable in NEXT's list. Its address tells the loops apart.
NextText = $AC12

;; The line of the WEND.
WendLine = $AC14

.endscope


;; Where <Events::Flags> and the variables after it are.
EVENTS_VARIABLES = $AC16

;; ON BREAK, ON SQ, AFTER and EVERY.
.scope Events

;; What happened while events ran: the bits are <EventFlag::NOT_DONE> and those after it.
Flags = $AC16

;; ON BREAK's `EventReturn`.
Break = $AC17

;; The statement that ESC broke, where RETURN goes back.
BreakStatement = $AC18

;; Where ON BREAK GOSUB goes; 0 for nowhere.
BreakRoutine = $AC1A

;; The fifth byte of the firmware's block for the break event.
BreakBlock = $AC1C

;; The three channels' event blocks for ON SQ, each the firmware's event block and an `EventReturn`.
SoundBlocks = $AC1E

;; The four timers' blocks for AFTER and EVERY, each the firmware's ticker block, its event block and an
;; `EventReturn`.
TimerBlocks = $AC42

.endscope


;; Where <Console::InputLine> and the variables after it are.
CONSOLE_VARIABLES = $AC8A

;; The line that was typed.
.scope Console

;; The line from the keyboard or from a file, with a 0 after it.
InputLine = $AC8A

.endscope


;; Where <Errors::Line> and the variables after it are.
ERRORS_VARIABLES = $AD8C

;; The last error, CONT and ON ERROR GOTO.
.scope Errors

;; The line of the last error, for ERL; 0 for none.
Line = $AD8C

;; The statement of the last error, for RESUME.
Statement = $AD8E

;; The last error, for ERR.
Number = $AD90

;; The number that the disk ROM gave for the last error, for DERR.
FileError = $AD91

.endscope


;; Where <Errors::ContinueStatement> and the variables after it are.
CONTINUE_VARIABLES = $AD92

.scope Errors continued

;; Where CONT goes on; 0 if it can't.
ContinueStatement = $AD92

;; The line that CONT goes on in.
ContinueLine = $AD94

;; Where ON ERROR GOTO goes; 0 for nowhere.
Handler = $AD96

;; Not 0 while the program handles an error, until RESUME.
IsHandling = $AD98

.endscope


;; Where <Sounds::Channels> and the variables after it are.
SOUNDS_VARIABLES = $AD99

;; What SOUND, ENV and ENT give to the firmware.
.scope Sounds

;; SOUND's channels; the 9 bytes from here on are the firmware's sound block.
Channels = $AD99

;; SOUND's volume envelope.
VolumeEnvelope = $AD9A

;; SOUND's tone envelope.
ToneEnvelope = $AD9B

;; SOUND's period.
Period = $AD9C

;; SOUND's noise period.
Noise = $AD9E

;; SOUND's volume.
Volume = $AD9F

;; SOUND's duration.
Duration = $ADA0

;; What ENV and ENT give to the firmware: how many sections there are, and three bytes for each.
Envelope = $ADA2

.endscope


;; Where <Functions::Exponent> and the variables after it are.
FUNCTIONS_VARIABLES = $ADB2

;; The functions' work space.
.scope Functions

;; The right side of `^`.
Exponent = $ADB2

.endscope


;; Where <Variables::Lists> and the variables after it are.
VARIABLES_VARIABLES = $ADB7

;; The lists of variables, and the calls of DEF FNs.
.scope Variables

;; The heads of the lists of variables, one for each first letter: a list goes on by offsets from the byte before
;; <Memory::Variables>, and 0 ends it.
Lists = $ADB7

;; The head of the list of DEF FNs.
FunctionList = $ADEB

;; The heads of the lists of arrays: real numbers, integers and strings. Their offsets are from the byte before
;; <Memory::Arrays>.
ArrayLists = $ADED

;; The types of the names without a suffix, for each first letter.
DefaultTypes = $ADF3

;; Not 0 if the program gives the sizes of a new array, by DIM.
HasSizes = $AE0D

;; Where the name is that is being looked for.
Name = $AE0E

;; The `FunctionCall` that is being made; 0 for none.
NewCall = $AE10

;; The `FunctionCall` whose parameters are in use; 0 for none.
CurrentCall = $AE12

.endscope


;; Where <Input::Separator> and the variables after it are.
INPUT_VARIABLES = $AE14

;; INPUT and LINE INPUT.
.scope Input

;; What follows INPUT: with a `;` the line that is typed doesn't end with a new line on the screen.
Separator = $AE14

.endscope


;; Where <Data::Line> and the variables after it are.
DATA_VARIABLES = $AE15

;; READ and DATA.
.scope Data

;; The line that READ has come to.
Line = $AE15

;; Where READ goes on: at a comma, or before the next statement.
Next = $AE17

.endscope


;; Where <Statements::StackAtStart> and the variables after it are.
STATEMENTS_VARIABLES = $AE19

;; The statement that runs.
.scope Statements

;; <Memory::StackPointer> as an error sets it.
StackAtStart = $AE19

;; The byte before the statement that runs: the 1 between statements, the high byte of the line's number, or for the
;; first one of a direct command the byte before <Memory::Bottom>.
Current = $AE1B

;; Where the line that runs has its number; 0 for the direct mode.
Line = $AE1D

;; Not 0 after TRON.
IsTracing = $AE1F

.endscope


;; Where <Tokenizer::State> and the variables after it are.
TOKENIZER_VARIABLES = $AE20

;; Making tokens.
.scope Tokenizer

;; What digits mean: 0 for a number, 1 for the number of a line, and $FF for a part of a name.
State = $AE20

.endscope


;; Where <Program::HasAddresses> and the variables after it are.
PROGRAM_VARIABLES = $AE21

;; The program's lines.
.scope Program

;; Not 0 if addresses of lines are in the program in place of numbers.
HasAddresses = $AE21

;; The first line that is to be deleted.
LinesToDelete = $AE22

;; How many bytes are to be deleted.
SizeToDelete = $AE24

.endscope


;; Where <Loading::Address> and the variables after it are.
LOADING_VARIABLES = $AE26

;; The file that is being loaded.
.scope Loading

;; Where a binary file goes.
Address = $AE26

;; Tells CHAIN MERGE from CHAIN: on the 464 it is $FF for CHAIN MERGE and 0 for CHAIN, and on the 664 and 6128 it is 0
;; for CHAIN MERGE.
ChainKind = $AE28

;; The type of the file that is being loaded.
FileType = $AE29

;; The length of the file that is being loaded.
Length = $AE2A

;; Not 0 if the program was saved with P: then only RUN and CHAIN can be used with it.
IsProtected = $AE2C

.endscope


;; Where <Reading::Digits> and the variables after it are.
READING_VARIABLES = $AE2D

;; Numbers that are being read.
.scope Reading

;; The digits of a number that is being read, with $FF after them, or two in a byte of one that becomes text.
Digits = $AE2D

;; The number of these digits, low byte first.
Binary = $AE3A

.endscope

;; Numbers that become text.
.scope Formatting

;; The four characters of an exponent.
ExponentText = $AE4C

.endscope


;; Where <Formatting::TextEnd> and the variables after it are.
FORMATTING_VARIABLES = $AE50

.scope Formatting continued

;; The end of a number's text, which grows down from here: a sign can be there, and a 0.
TextEnd = $AE50

.endscope


;; Where <Formatting::Places> and the variables after it are.
FORMAT_VARIABLES = $AE52

.scope Formatting continued

;; The places after the point, with the point.
Places = $AE52

;; The places before the point.
Width = $AE53

;; The sign of the currency.
Currency = $AE54

.endscope


;; Where <Access::Address> and the variables after it are.
ACCESS_VARIABLES = $AE55

;; CALL and the commands after `|`.
.scope Access

;; What <CallFar> calls, and the next byte.
Address = $AE55

;; The ROM of the routine that <CallFar> calls.
Rom = $AE57

;; The text after the call.
Text = $AE58

;; The stack pointer before the parameters.
Stack = $AE5A

.endscope


;; Where <Print::ZoneWidth> and the variables after it are.
PRINT_VARIABLES = $AE5C

;; PRINT.
.scope Print

;; How wide PRINT's zones are.
ZoneWidth = $AE5C

;; Not 0 if USING has no more values.
IsDone = $AE5D

.endscope


;; Where <Memory::Top> and the variables after it are.
MEMORY_VARIABLES = $AE5E

;; Where everything is in the memory.
.scope Memory

;; HIMEM: the last byte that BASIC uses.
Top = $AE5E

;; The highest that <Top> can be: as the firmware gave it, but on the 464 less the buffers and characters.
TopAtStart = $AE60

;; The first byte that BASIC uses. `Tokenizer` makes tokens there.
Bottom = $AE62

;; The byte before the program, which is 0.
BeforeProgram = $AE64

;; The byte after the program.
ProgramEnd = $AE66

;; The first byte of the variables and the DEF FNs.
Variables = $AE68

;; The first byte of the arrays.
Arrays = $AE6A

;; The first byte that is free above the arrays.
ArraysEnd = $AE6C

;; Not 0 while the variables are at the top of the memory, below the strings, to make room for the program to grow.
IsVariablesAtTop = $AE6E

;; BASIC's stack: values of expressions, and the frames of FOR, WHILE and GOSUB. It grows upwards, and each frame has
;; its size at its end.
Stack = $AE6F

.endscope


;; Where <Memory::Stack> and the variables after it are.
STACK_VARIABLES = $AE6F

.scope Memory continued

;; The first free byte of <Stack>.
StackPointer = $B06F

;; The byte below the lowest string and, on the 664 and 6128, the two bytes with its length.
Strings = $B071

;; The byte at the top of the strings.
StringsTop = $B073

.endscope


;; Where <Buffers::Flags> and the variables after it are.
BUFFERS_VARIABLES = $B075

;; The buffers of the files: 4K above HIMEM, which goes down for them.
.scope Buffers

;; Which files use the buffers: <USES_INPUT> and <USES_OUTPUT>, with <IS_ALLOCATED>; 0 if there are none.
Flags = $B075

;; Where the buffers are: 2K for the input and then 2K for the output. On the 464 it is the byte before them.
Place = $B076

;; What <Memory::Top> will be when the buffers go away, and one more; on the 464 <Memory::TopAtStart>, and no more.
TopWithout = $B078

.endscope


;; Where <Strings::Distance> and the variables after it are.
STRINGS_VARIABLES = $B07A

;; The strings of expressions.
.scope Strings

;; How far the strings move when <Memory::Top> changes.
Distance = $B07A

;; The first free place in <Temporaries>.
NextTemporary = $B07C

;; The lengths and addresses of ten strings that an expression has made, or that wait for an operator.
Temporaries = $B07E

;; The length of the string that is being made.
NewLength = $B09C

;; The address of the string that is being made.
NewAddress = $B09D

.endscope


;; Where <Values::Type> and the variables after it are.
VALUES_VARIABLES = $B09F

;; The number or string that was worked out last.
.scope Values

;; The type of <Value>: <Type::INTEGER>, <Type::STRING> or <Type::REAL>, which are also the sizes of values.
Type = $B09F

;; The value: an integer, a real number, or where a string's length and address are.
Value = $B0A0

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

.scope Keyboard continued

;; Reads all characters that there are, and forgets them.
;; Also: KM_FLUSH (SOFT968)
Flush = $BD3D

.endscope

.scope Text continued

;; Gets the state of the stream's cursor and display.
;; Also: TXT_ASK_STATE (SOFT968)
GetFlags = $BD40

.endscope

.scope Graphics continued

;; Sets the ways to draw to their start: the ink replaces what is there, the paper is drawn, lines have no gaps and
;; their first points are drawn.
;; Also: GRA_DEFAULT (SOFT968)
SetDefaults = $BD43

;; Sets if the paper is drawn, in lines and behind characters.
;; Also: GRA_SET_BACK (SOFT968)
SetBackground = $BD46

;; Sets if the first point of a line is drawn.
;; Also: GRA_SET_FIRST (SOFT968)
SetFirstPoint = $BD49

;; Sets which pixels of a line are drawn with the pen.
;; Also: GRA_SET_LINE_MASK (SOFT968)
SetLineMask = $BD4C

;; Fills an area, from the graphics position to a border of the pen's or the new ink.
;; Also: GRA_FILL (SOFT968)
Fill = $BD52

.endscope

;; The line editor.
.scope Editor

;; Edits a line.
Edit = $BD5E

.endscope


;; The entry of the line editor, which the arithmetic follows. Later models have more entries before it.
LINE_EDITOR = $BD5E

;; The arithmetic with real numbers, and with integers on the 464.
.scope Math

;; Copies a real number.
Copy = $BD61

;; Makes a real number of an integer.
FromInteger = $BD64

;; Makes a real number of an integer of four bytes, in its place.
FromLong = $BD67

;; Makes an integer of a real number, rounded to the nearest one.
ToInteger = $BD6A

;; Makes an integer of four bytes of a real number, in its place, rounded to the nearest one.
Round = $BD6D

;; Makes an integer of four bytes of a real number, in its place, without the fraction.
Truncate = $BD70

;; Makes an integer of four bytes of a real number, in its place, rounded down: to the next lower one if it is
;; negative.
Floor = $BD73

;; Makes an integer of up to nine digits and a power of ten of a real number, for printing it.
ToDecimal = $BD76

;; Multiplies a real number by a power of ten.
MultiplyByPowerOfTen = $BD79

;; Adds two real numbers.
Add = $BD7C

;; Gives the next random number, from 0 up to 1.
Random = $BD7F

;; Subtracts the other way round.
SubtractFrom = $BD82

;; Multiplies two real numbers.
Multiply = $BD85

;; Divides a real number by another.
Divide = $BD88

;; Gives the last random number again.
LastRandom = $BD8B

;; Compares two real numbers.
Compare = $BD8E

;; Changes the sign of a real number.
Negate = $BD91

;; Gives the sign of a real number.
GetSign = $BD94

;; Sets the unit for the angles.
SetAngleUnit = $BD97

;; Gives the number pi.
SetPi = $BD9A

;; Gives the square root of a number, as its power of 0.5.
SquareRoot = $BD9D

;; Raises a number to a power.
Power = $BDA0

;; Gives the natural logarithm.
Log = $BDA3

;; Gives the logarithm to the base 10.
Log10 = $BDA6

;; Gives e to the power of a number.
Exp = $BDA9

;; Gives the sine of an angle.
Sine = $BDAC

;; Gives the cosine of an angle.
Cosine = $BDAF

;; Gives the tangent of an angle, as the sine divided by the cosine.
Tangent = $BDB2

;; Gives the angle for a tangent.
Arctangent = $BDB5

;; Makes a real number of an integer of five bytes, with the higher four in the number's place.
FromFiveBytes = $BDB8

;; Starts the random numbers from their first one again.
ResetRandom = $BDBB

;; Starts the random numbers from a given number.
SeedRandom = $BDBE

.endscope

.scope Prompt continued

;; The start of an upper ROM: its type, mark, version and modification, its name's address and its entries.
Header = $C000

;; Starts BASIC. The firmware comes here after a reset, or after `|BASIC`.
;; In: DE = the first byte that is free; HL = the last one; BC = the end of the memory for ROMs
Start = $C006

SignOn = $C033

;; The ROM's name, for `|BASIC`.
Name = $C040

;; EDIT: puts a line of the program into the line editor.
;; In: HL = the statement's text
Edit = $C046

;; Goes back to the direct mode, at the end of a program and after an error, and reads lines.
ShowReady = $C058

Ready = $C0D7

;; Ends AUTO.
;; Keeps: BC, DE, HL, IX, IY
StopAutomatic = $C0DE

;; Starts AUTO.
;; In: HL = the next line number
;; Keeps: BC, DE, HL, IX, IY
SetAutomatic = $C0E1

;; In: A = not 0 for AUTO
;; Keeps: A, BC, DE, HL, IX, IY
SetIsAutomatic = $C0E6

;; AUTO: gives the numbers of the lines that are typed.
Auto = $C0EA

;; Reads a line for AUTO. Its number is in the line editor, or on the 464 on the screen before it.
;; Out: carry = set and the line is in <Console::InputLine>; carry = clear after ESC, which ends AUTO
ReadAutomaticLine = $C10D

;; NEW: erases the program and the variables.
New = $C128

;; CLEAR: erases the variables. On the 664 and 6128, CLEAR INPUT forgets the keys that were typed.
Clear = $C12F

;; Erases the program and everything else in BASIC's memory.
EraseAll = $C145

;; Leaves the files, and goes on with <ResetAngles>.
;; Keeps: BC, DE
ResetPeripherals = $C15F

;; Sets RAD, and goes on with <ResetExpressions>.
;; Keeps: BC, DE, IX, IY
ResetAngles = $C162

;; Forgets the strings of an expression and the DEF FNs that were being worked out, and selects stream 0.
;; Keeps: BC, DE, IX, IY
ResetExpressions = $C166

;; Ends TRON and AUTO, and erases the program.
ResetProgram = $C16F

;; Erases the variables and strings, and sets DEFREAL A-Z.
;; Keeps: BC, D, HL, IX, IY
EraseVariables = $C178

;; Erases the program, and goes on with <ResetRun>.
EraseProgram = $C189

;; Gets everything ready for a program to run, or after a change of the program: no CONT, no error handler, no events,
;; no FOR, GOSUB or WHILE, and RESTORE.
ResetRun = $C18F

.endscope

.scope Streams continued

;; Selects stream 0 for input and output.
;; Keeps: BC, DE, HL, IX, IY
SelectScreen = $C1A1

;; Selects the stream for output.
;; In: A = the stream
;; Out: A = the stream that was selected
;; Keeps: BC, DE, HL, IX, IY
SelectOutput = $C1A6

;; Selects the stream for input.
;; In: A = the stream
;; Out: A = the stream that was selected
;; Keeps: BC, DE, HL, IX, IY
SelectInput = $C1B3

;; Finds what kind of stream is selected for output.
;; Out: A = the stream; carry set for a window, zero set for the printer, and neither for the file
;; Keeps: BC, DE, HL, IX, IY
TestOutput = $C1BE

;; Finds what kind of stream is selected for input.
;; Out: A = the stream; carry set for a window, zero set for the file
;; Keeps: BC, DE, HL, IX, IY
TestInput = $C1C4

;; Selects the stream that a statement names for its output.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after it; A = the stream that was selected
SelectGivenOutput = $C1CA

;; Runs the rest of the caller with the stream that the statement names selected for output, and then selects the one
;; from before again.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after the stream; A = its next character; both for the rest of the caller
WithOutput = $C1CF

;; Runs the rest of the caller with the stream that the statement names selected for input and for output. Then the
;; streams from before are selected again.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after the stream; A = its next character; both for the rest of the caller
WithInput = $C1D4

;; Runs the rest of the caller with the window that the statement names selected, and then selects the stream from
;; before again.
;; In: HL = the text, which may start with a stream such as `#1,`
;; Out: HL = the text after the stream; A = its next character, or on the 464 the stream from before; both for the rest
;;   of the caller
WithWindow = $C1E5

;; Reads a stream with the comma after it.
;; In: HL = the text
;; Out: A = the stream, 0 if none is there; HL = the text after it
GetStream = $C1FB

;; Reads a stream that has to be there.
;; In: HL = the text, at `#`
;; Out: A = the stream; HL = the text after it
GetGivenStream = $C20D

;; Reads an argument that has to be below a limit.
;; In: HL = the text; A = the limit
;; Out: A = the argument; HL = the text after it
;; Keeps: BC, DE
GetByteBelow = $C213

;; Raises <Error::IMPROPER_ARGUMENT>.
ImproperArgument = $C21D

;; Reads an argument that is 0 or 1.
;; In: HL = the text
;; Out: A = the argument; HL = the text after it
;; Keeps: BC, DE
GetSwitch = $C220

;; PEN: sets the ink of the characters and, on the 664 and 6128, whether they cover what is below them.
Pen = $C224

;; PAPER: sets the ink behind the characters.
Paper = $C239

;; Calls BC with an ink of 0 to 15 from the statement.
SetInk = $C23F

;; BORDER: sets the border's one or two colors.
Border = $C248

;; INK: gives an ink one or two colors.
Ink = $C251

;; Reads one color, or two that flash.
;; In: HL = the text
;; Out: B, C = the colors; HL = the text after them
;; Keeps: DE
GetColors = $C262

;; In: HL = the text
;; Out: A, C = the color; HL = the text after it
;; Keeps: B, DE
GetColor = $C26A

;; In: HL = the text
;; Out: A = the ink, 0 to 15; HL = the text after it
;; Keeps: BC, DE
GetInk = $C271

;; MODE: sets the screen's mode and clears it.
Mode = $C275

;; CLS: clears a window.
Cls = $C280

;; Runs the rest of a function with the window that it names selected.
;; In: HL = the text, at `#`
;; Out: HL = the text after the `)`; A = its next character; both for the rest of the caller
GetWindowStream = $C289

;; Runs the rest of a function with its stream selected, after the `)`.
;; In: A = the stream; HL = the text
WithStreamForFunction = $C290

;; COPYCHR$: gives the character at a window's cursor.
CopyChar = $C298

;; VPOS: gives the row of a window's cursor.
Vpos = $C2A1

;; POS: gives the column of a stream.
Pos = $C2AA

;; Out: A = the column of the selected stream, from 1
;; Keeps: BC, DE, HL, IX, IY
GetPosition = $C2B9

;; Out: A, L = the row of the window's cursor; H = its column
;; Keeps: C, DE, IX, IY
GetCursorRow = $C2C7

;; Finds how long the lines of the selected stream are.
;; Out: carry = set and A = the width; carry = clear for no limit
;; Keeps: BC, DE, HL, IX, IY
GetWidth = $C2CF

;; Finds if characters fit into the line of the selected stream. At the line's start they always do.
;; In: A = how many characters
;; Out: carry = clear if they don't fit
;; Keeps: BC, DE, HL, IX, IY
TestFit = $C2E7

;; LOCATE: sets a window's cursor.
Locate = $C2FF

;; WINDOW: sets a window's size; WINDOW SWAP swaps two windows.
Window = $C30E

;; In: HL = the text
;; Out: A = the window, 0 to 7; HL = the text after it
;; Keeps: C, DE
GetWindowNumber = $C33E

;; TAG: writes a window's characters at the graphics cursor.
Tag = $C343

;; TAGOFF: writes a window's characters at the text cursor again.
TagOff = $C34A

;; Reads two numbers above 0, such as a column and a row.
;; In: HL = the text
;; Out: D = the first less 1; E = the second less 1; HL = the text after them
GetTwo = $C351

;; In: HL = the text
;; Out: E = a number above 0, less 1; HL = the text after it
;; Keeps: BC, D
GetLessOne = $C358

;; CURSOR: switches the cursor on or off, first the system's switch and then the user's.
Cursor = $C360

;; Shows a text at the start, when no stream is selected yet.
;; In: HL = the text, with a 0 at its end
;; Keeps: HL
ShowSignOn = $C37D

;; Writes a text to the selected stream.
;; In: HL = the text, with a 0 at its end
;; Keeps: AF, HL
ShowText = $C38B

;; Goes to the next line of the selected stream.
;; Keeps: A, F
NewLine = $C398

;; Writes a character to the selected stream. A line feed goes to the next line's start.
;; In: A = the character
;; Keeps: A, F
WriteCharacter = $C3A0

;; Writes a character, and a line feed as a carriage return with one.
;; In: A = the character
WriteAny = $C3A8

;; Writes a character to the selected stream as it is.
;; In: A = the character
;; Keeps: AF, BC
WriteNotLineFeed = $C3B8

;; In: C = the character
WriteCodeInC = $C3C1

;; Sets stream 0 up for BASIC's messages, at the start of a line.
;; Keeps: BC, DE, HL, IX, IY
StartLine = $C3D0

NewLineOnScreen = $C3E2

WriteToScreen = $C3E9

;; Out: A = the column of the window's cursor, from 1, where the next character goes
;; Keeps: BC, DE, HL, IX, IY
GetCursorColumn = $C3EC

NewLineOnPrinter = $C3F5

;; Writes a character to the printer, and starts a new line before it if the line is full.
;; In: C = the character
WriteToPrinter = $C3FC

;; Sends a character when the printer is ready; ESC can break.
;; In: C = the character
SendToPrinter = $C407

;; Counts a character in a line, and starts a new line before it if the line is full.
;; In: C = the character; L = the column, from 1; H = the width, or 255 for no limit
;; Out: A = the next column
;; Keeps: BC
AdvanceColumn = $C411

AdvanceByCharacter = $C414

;; WIDTH: sets the printer's width.
;; Keeps: BC
Width = $C42A

NewLineInFile = $C431

;; Writes a character to the output file.
;; In: C = the character
;; Keeps: BC, HL
WriteToFile = $C438

;; Goes on with what a failed call of the cassette pack needs: a break after ESC, or an error.
FileBreak = $C44C

;; EOF: gives -1 at the end of the input file, and 0 before it.
Eof = $C44F

;; Reads a character from the input file.
;; Out: carry = set and A = the character; carry = clear at the end of the file, with A = the firmware's error XOR
;;   <NOT_OPEN>
;; Keeps: BC, DE, HL, IY
ReadFromFile = $C45C

RaiseFileNotOpen = $C465

;; Sets the output file's column to 1.
;; Keeps: BC, DE, HL, IX, IY
StartFile = $C469

;; Out: carry = set and A = the character of a key; carry = clear for none
;; Keeps: BC, DE, HL, IX, IY
PollKey = $C46F

;; Looks for ESC while BASIC waits for something.
PollEscape = $C472

;; Makes ESC break again, but on the 664 and 6128 not after ON BREAK CONT.
;; Keeps: HL, IX, IY
ArmBreak = $C47F

;; The firmware's break event: ESC waits for a second key.
;; In: HL = the fifth byte of the event's block
BreakEvent = $C492

;; Holds the sounds after ESC until the next key.
;; Out: carry = set if it is ESC
;; Keeps: BC, DE, HL
PauseForKey = $C4A1

;; Makes ESC do nothing, for ON BREAK CONT and while the prompt reads lines.
;; Keeps: BC, DE, HL, IX, IY
IgnoreBreak = $C4D0

;; Makes ESC break.
;; Keeps: BC, DE, HL, IX, IY
LetBreak = $C4D3

.endscope

.scope Drawing

;; ORIGIN: sets where the graphics coordinates are 0, and optionally the graphics window.
Origin = $C4DE

;; CLG: clears the graphics window, after it has set the paper if one is given.
Clg = $C506

;; FILL: fills an area with an ink, in the memory that is free between the arrays and the strings.
Fill = $C512

;; MOVE: moves the graphics cursor.
Move = $C52F

;; MOVER: moves the graphics cursor by a distance.
MoveR = $C534

;; DRAW: draws a line from the graphics cursor.
Draw = $C539

;; DRAWR: draws a line from the graphics cursor by a distance.
DrawR = $C53E

;; PLOT: draws a point.
Plot = $C543

;; PLOTR: draws a point at a distance from the graphics cursor.
PlotR = $C548

;; Calls BC with the coordinates from the statement, after its ink and mode are set if it has them.
DrawWithInk = $C54B

;; TEST: gives the ink of a point.
Test = $C571

;; TESTR: gives the ink of a point at a distance from the graphics cursor.
TestR = $C576

;; Reads two coordinates.
;; In: HL = the text
;; Out: DE = the first; BC = the second; HL = the text after them
GetCoordinates = $C58C

;; GRAPHICS PEN and GRAPHICS PAPER: set the inks for drawing, and whether the characters' background is drawn.
GraphicsStatement = $C59A

SetPaper = $C5B4

SetPen = $C5BA

;; MASK: sets the pattern of lines, and whether they start with their first point.
;; Keeps: BC
Mask = $C5C0

.endscope

.scope Loops continued

;; FOR: starts a loop. It looks for the loop's NEXT first, and then acts as if it had come to that without a step.
For = $C5D4

UnexpectedNext = $C69E

;; NEXT: goes on with its loops, or ends them.
Next = $C6A2

;; Finds a loop's frame.
;; In: DE = the place of NEXT's variable
;; Out: zero set and HL = the frame, DE = its end and A = its size; or zero clear if there is none before a GOSUB
;; Keeps: C, IX, IY
FindFor = $C6D9

.endscope

.scope Loops continued
.scope FindFor

Return = $C6FB

.endscope
.endscope

.scope Loops continued

;; Adds a loop's step to its variable, unless <IsNext> is 0, and finds if the loop is at its end.
;; In: HL = the frame; A = its size
;; Out: zero = set at the end; HL = the frame's step sign
Step = $C702

;; IF: goes on after THEN, or after ELSE if the condition is 0.
If = $C767

;; GO TO: goes on with another line.
;; Out: HL = where the program goes on; on the 664 and 6128 zero clear if more follows, which is an error
;; Keeps: IX, IY
GoTo = $C786

;; GO SUB: calls a subroutine.
;; Keeps: IX, IY
GoSub = $C78C

;; Makes a `Return` frame.
;; In: C = the kind; DE = where RETURN goes back
;; Keeps: BC, HL, IX, IY
PushReturn = $C793

;; RETURN: goes back from a subroutine, or from the routine of an event.
ReturnStatement = $C7B0

;; Finds the frame of the last GOSUB.
;; Out: HL = the frame
;; Keeps: BC, DE, IX, IY
FindReturn = $C7CF

;; WHILE: runs a loop as long as a condition isn't 0.
WhileStatement = $C7E7

;; WEND: goes back to the condition of its loop.
;; Keeps: BC
Wend = $C81A

;; Finds the frame of a WHILE.
;; In: DE = what follows its WEND
;; Out: zero = set and HL = the frame; zero = clear if there is none before a GOSUB
;; Keeps: BC, DE, IX, IY
FindWhile = $C85D

.endscope

.scope Loops continued
.scope FindWhile

Return = $C87D

.endscope
.endscope

.scope Loops continued

;; ON: goes to one of several lines, or calls it; ON ERROR GO TO is here too.
On = $C882

.endscope

.scope Events continued

;; Runs the events that are waiting.
;; Out: HL = <Statements::Current>. It returns only if nothing changes for the program
Service = $C8B2

;; The end of ESC's event.
;; In: HL = the fifth byte of the event's block; carry set if a second ESC came
;; Keeps: B, IY
EndBreak = $C8F2

;; Reads GOSUB and the line where an event goes.
;; In: DE = the event's block; HL = the text
;; Out: HL = the text after the line
;; Keeps: DE
SetRoutine = $C911

;; The event routine of the sound queues and the timers.
;; In: HL = the fifth byte of the event's block
;; Keeps: B, IX, IY
Kicked = $C926

;; RETURN from the subroutine of a sound queue or a timer.
;; In: HL = the event's `EventReturn`
ReturnFromEvent = $C951

;; RETURN from ESC's subroutine.
;; In: HL = <Break>
ReturnFromBreak = $C961

;; ON BREAK: sets what ESC does.
OnBreak = $C976

SetBreak = $C97C

;; DI: lets no events but ESC interrupt the program.
;; Keeps: A, BC, DE, HL, IX, IY
Di = $C997

;; EI: ends DI.
;; Keeps: A, BC, DE, HL, IX, IY
Ei = $C99D

;; Stops the sounds and the timers, and gets all events ready.
;;
;; Keeps: IX, IY
Reset = $C9A3

;; Gets event blocks ready.
;; In: HL = the first; D = how many; E = the bytes between them; B = the class; C = not 0 if each has the double of the
;;   class
;; Keeps: C, E, IX, IY
InitializeBlocks = $C9DA

;; ON SQ: calls a subroutine when a sound queue has room.
OnSq = $C9F5

;; In: A = a channel: 1, 2 or 4
;; Out: DE = the channel's block; A = 0, unless the channel is wrong
;; Keeps: BC, HL, IX, IY
GetSoundBlock = $CA10

ImproperArgument = $CA1F

;; AFTER: calls a subroutine once after a time.
After = $CA22

;; EVERY: calls a subroutine again and again.
Every = $CA2A

;; REMAIN: stops a timer and gives the time that it had left.
;; Keeps: IY
Remain = $CA50

;; In: HL = a timer
;; Out: HL = its block
;; Keeps: DE, IX, IY
GetTimerBlock = $CA62

;; Finds the NEXT of a FOR, past the loops within it.
;; In: HL = the text after the FOR's variable
;; Out: HL = what follows NEXT, or its variable in NEXT's list; DE = the FOR's line; <Statements::Line> = the NEXT's
FindNext = $CA76

;; Finds the WEND of a WHILE, past the loops within it.
;; In: HL = the text after WHILE
;; Out: HL = what follows WEND; DE = its line
;; Keeps: IX, IY
FindWend = $CAC9

.endscope

.scope Console continued

;; Reads a line for INPUT. After ESC the statement starts again, but first the event for ESC comes.
ReadLineForStatement = $CAEC

;; Reads a new line with the line editor.
;; Out: carry = set, or clear after ESC; HL = <InputLine>
;; Keeps: BC, DE
ReadLine = $CAF9

;; Lets the user change <InputLine>.
;; Out: carry = set, or clear after ESC; HL = <InputLine>
EditLine = $CB01

;; Reads a line from the file.
;; Out: carry = set, or clear at the end of the file; HL = <InputLine>
;; Keeps: BC, DE, IY
ReadLineFromFile = $CB0A

.endscope

.scope Errors continued

;; Forgets the last error.
;; Keeps: BC, DE, IX, IY
Clear = $CB37

;; Sets the last error and its line.
;; In: A = the error
;; Keeps: A, BC, DE, IX, IY
Set = $CB3B

;; Raises the error whose number follows the call.
RaiseInline = $CB45

RaiseSyntaxError = $CB49

RaiseImproperArgument = $CB4D

;; ERROR: raises an error.
;; Keeps: BC
ErrorStatement = $CB51

;; Raises an error: the program goes to its error handler, or stops with a message.
;; In: A = the error
Raise = $CB55

;; Out: carry = set and HL = the number of the last error's line; carry = clear and HL = 0 if it was in the direct mode
;; Keeps: BC, DE, IX, IY
GetLine = $CBAA

;; Shows the message for a division by zero, after which the program goes on; but with an error handler it is an error.
;; Keeps: A, F, DE, HL
DivisionByZero = $CBB5

;; Shows the message for an overflow, after which the program goes on; but with an error handler it is an error.
;; Keeps: A, F, DE, HL
Overflow = $CBBE

;; Shows that a line that the program refers to isn't there.
;; In: DE = the line's number
ShowUndefinedLine = $CBE6

UndefinedLine = $CBF1

ShowBreak = $CC01

;; Shows a message on the screen, with the line if a program runs.
;; In: DE = the message
ShowMessage = $CC04

;; Shows ` in ` and the line that runs.
ShowInLine = $CC0D

;; In: HL = the text; DE = the number
ShowTextAndNumber = $CC15

BreakMessage = $CC1C

InMessage = $CC21

;; STOP: stops the program; CONT can go on with it.
Stop = $CC26

;; END: ends the program and closes the files.
End = $CC31

;; Raises the error of a file: ESC, or what the disk ROM found.
;; In: A = the disk ROM's error
RaiseFileError = $CC37

;; Stops the program after ESC.
BreakIn = $CC3E

;; The program ran past its last line, or a line in the direct mode is done.
EndOfProgram = $CC49

;; Makes CONT go on after a statement.
;; In: HL = the statement's end
;; Keeps: BC, IX, IY
SetContinueAfter = $CC66

;; Makes CONT impossible.
;; Keeps: A, BC, DE, IX, IY
NoContinue = $CC7E

;; Makes CONT go on with a statement, unless it is in the direct mode.
;; In: HL = the statement
;; Keeps: BC, IX, IY
SetContinue = $CC83

;; CONT: goes on with a program that was stopped.
Cont = $CC93

;; Ends the handling of errors by the program.
;; Keeps: BC, HL, IX, IY
NoHandler = $CCAC

;; ON ERROR GO TO: sets the program's error handler.
OnErrorGoTo = $CCB8

;; ON ERROR GO TO 0: ends the use of the error handler. Within the handler it shows the error and stops.
OnErrorGoToZero = $CCCA

;; RESUME: goes back from the error handler: to the statement with the error, to the one after it, or to a line.
Resume = $CCD5

;; Out: HL = the statement with the error, and <Statements::Line> its line
;; Keeps: BC, D, IX, IY
EndHandler = $CCFA

.endscope

.scope Messages

;; Parts of the messages. A byte below 32 stands for another part, and the last byte of each has its highest bit set.
Words = $CD14

;; The errors' messages, in the same form as <Words>. The first one is for numbers that aren't errors of BASIC.
Messages = $CD94

OverflowMessage = $CDBF

DivisionByZeroMessage = $CDF6

;; Writes one of <Words>.
;; In: A = its number
;; Keeps: BC
ShowPart = $CE73

;; Writes a message, or a part of one.
;; In: DE = the message
;; Keeps: BC
Show = $CE79

;; Finds an error's message.
;; In: A = the error
;; Out: DE = the message
;; Keeps: BC, HL, IX, IY
Find = $CE8C

;; Skips messages or words.
;; In: DE = the first one; A = how many
;; Out: DE = the one after them
;; Keeps: BC, HL, IX, IY
SkipParts = $CE92

.endscope

.scope Arguments

;; Reads a number of 0 to 255.
;; Out: A = the number
;; Keeps: BC
GetByte = $CEB8

;; Reads a number of 1 to 255.
;; Out: A = the number
;; Keeps: BC
GetByteAboveZero = $CEC3

;; Reads a number of 0 to 32767.
;; Out: DE = the number
;; Keeps: BC
GetPositive = $CECE

;; Reads an integer.
;; Out: DE = the number
;; Keeps: BC
GetInteger = $CED8

;; Reads a number of -32768 to 65535, or the string of a parameter for machine code.
;; Out: DE = the number, or the address of the string's length and address
GetIntegerOrString = $CEE3

;; Reads a number of -32768 to 65535.
;; Out: DE = the number
;; Keeps: BC
GetAddress = $CEF5

;; Reads a string.
;; Out: B = its length; DE = its address
;; Keeps: C
GetString = $CF03

;; Reads a string into <Values::Value>.
;; Keeps: BC
GetStringValue = $CF09

;; Reads a range of lines, such as `100-200`. Either end can be missing.
;; Out: BC = the first line, 1 if it isn't given; DE = the last one: the first again for a line alone, and 65535 if none
;;   is after the `-`
GetLineRange = $CF0F

;; Reads a line's number, which the text may have as the address of the line.
;; Out: DE = the number
;; Keeps: BC, IX, IY
GetLineNumber = $CF48

.endscope

.scope Expressions

;; Works out an expression.
;; In: HL = the text
;; Out: HL = the text after it; A = the next character; the result is in <Values::Value>
;; Keeps: BC
Evaluate = $CF62

;; Works out an operand, up to an operator that doesn't have a higher priority.
;; In: HL = the text; B = the priority
;; Out: HL = the operator after it
;; Keeps: BC
EvaluateOperand = $CF6D

;; The operators from <Token::PLUS> on: the priority, and the address of the routine that gets HL = the left side,
;; C = its type, and the right side in <Values::Value>.
Operators = $CFED

;; The comparisons, like <Operators>.
ComparisonOperator = $D00B

;; Compares two numbers.
;; In: HL = the left side; C = its type; B = the comparison's bits
;; Keeps: BC
Compare = $D00E

;; Gives -1 if a comparison is true, and 0 if it isn't.
;; In: A = 1 for less, 0 for equal and -1 for greater; B = the comparison's bits
;; Keeps: BC, DE, IX, IY
SetTruth = $D013

;; The `-` before an operand.
;; Keeps: C
NegateOperand = $D01D

;; NOT.
;; Keeps: C
NotOperand = $D028

;; Gets a number, a string, a variable or a function's value.
;; In: HL = the text before it
;; Out: HL = the text after it
GetOperand = $D033

OperandMissing = $D055

;; What else an operand can start with, for <Helpers::Find>.
OperandTable = $D059

GetVariable = $D074

;; The length of an empty string.
EmptyString = $D091

GetConstant = $D092

SetConstant = $D097

GetInParentheses = $D0D1

RaiseSyntaxError = $D0D7

;; Works out a function.
GetFunction = $D0DA

Call = $D102

CallWithoutArguments = $D110

.endscope

.scope Functions continued

;; The functions that have no arguments, or an optional one, RND.
TableWithoutArguments = $D117

;; DERR: gives the disk ROM's number for the last error.
;; Keeps: BC, DE, HL, IX, IY
Derr = $D12B

;; ERR: gives the last error.
;; Keeps: BC, DE, HL, IX, IY
Err = $D130

;; TIME: gives the time since the start, in 300ths of a second.
;; Keeps: BC, HL, IY
Time = $D139

;; ERL: gives the line of the last error.
;; Keeps: BC, HL, IX, IY
Erl = $D142

;; HIMEM: gives the last byte that BASIC uses.
;; Keeps: BC, HL, IX, IY
Himem = $D148

;; `@`: gives the address of a variable's value.
AddressOf = $D14E

;; XPOS: gives the x coordinate of the graphics cursor.
;; Keeps: BC, HL, IX, IY
Xpos = $D161

;; YPOS: gives the y coordinate of the graphics cursor.
;; Keeps: BC, HL, IX, IY
Ypos = $D168

;; DEF FN: defines a function. Its variable gets the address of the text after its name.
DefFn = $D171

;; FN: works out a function of the program's own.
CallFn = $D18A

;; The functions with arguments, from <Function::BIN> on, and then from <Function::ABS> on.
Table = $D1E5

;; MIN: gives the smallest of some numbers.
Min = $D23F

;; MAX: gives the greatest of some numbers.
Max = $D243

;; ROUND: rounds a number to some decimals.
Round = $D26A

.endscope

.scope Files

;; CAT: shows what is on the disk or the tape.
;; Keeps: HL
Cat = $D296

;; OPENOUT: opens a file for output.
OpenOut = $D2A8

;; OPENIN: opens a file for input.
OpenIn = $D2B4

;; Opens a file for input, with the name from the statement.
;; In: HL = the text
;; Out: HL = the text after the name; A = the file's type; DE = where its data was; BC = its length
OpenInput = $D2BE

;; Reads a file's name, and runs the rest of the caller with it, which has to open the file. The caller's caller gets
;; what the rest gives, but HL = the text after the name.
PrepareOpen = $D2C7

;; Switches the tape's messages off if a name starts with `!`, and then goes to DE.
;; In: HL = the name; B = its length; DE = where to go
;; Out: HL, B = the name without the `!`
SetMessages = $D2DB

;; CLOSEIN: closes the input file.
;; Keeps: HL
CloseIn = $D2ED

;; CLOSEOUT: writes the rest of the output file and closes it.
CloseOut = $D2F5

;; Forgets both files. What the output file still has in its buffer is lost.
;; Keeps: BC, DE, HL
Abandon = $D300

.endscope

.scope Sounds continued

;; SOUND: puts a sound into the queues of its channels. If one is full, the statement starts again until there is room,
;; and events can come meanwhile.
SoundStatement = $D313

;; Reads an argument that can be missing.
;; In: HL = the text; B = the argument's limit; C = its value if it is missing
;; Out: A = the argument; HL = the text after it
;; Keeps: BC
GetOption = $D35F

;; Reads an argument that has to be below a limit.
;; In: HL = the text; B = the limit
;; Out: A = the argument; HL = the text after it
;; Keeps: BC
GetByteBelow = $D369

;; RELEASE: starts channels that were on hold.
Release = $D370

;; SQ: gives the state of a channel's queue.
;; Keeps: BC, IY
Sq = $D37B

;; Reads a number of -128 to 127.
;; In: HL = the text
;; Out: DE = the number; HL = the text after it
;; Keeps: BC
GetSigned = $D393

ImproperArgument = $D39B

;; ENV: sets a volume envelope.
Env = $D39E

;; Reads a section of ENV: steps, size and pause, or `=`, the sound chip's envelope and its period.
;; In: HL = the text
;; Out: C, E, D = the section's bytes; HL = the text after it
GetVolumeSection = $D3B7

;; ENT: sets a tone envelope. A negative number makes it repeat.
Ent = $D3D4

;; Reads a section of ENT: steps, size and pause, or `=`, a period and a pause.
;; In: HL = the text
;; Out: C, E, D = the section's bytes; HL = the text after it
GetToneSection = $D3FD

;; Reads the sections of an envelope into <Envelope>.
;; In: HL = the text; DE = the routine that reads one
;; Out: C = how many there are
;; Keeps: DE, IX, IY
GetSections = $D425

;; Reads a period of 0 to 4095.
;; In: HL = the text
;; Out: DE = the period; HL = the text after it
;; Keeps: BC
GetPeriod = $D44C

.endscope

.scope Keys

;; INKEY: gives -1 if a key isn't down, and otherwise 0, with 32 for SHIFT and 128 for CTRL added.
;; Keeps: B, IY
Inkey = $D456

;; JOY: gives the state of a joystick.
;; Keeps: BC, IY
Joy = $D470

;; KEY: gives an expansion string to a key's code; KEY DEF sets what a key gives.
Key = $D486

KeyDef = $D4A0

;; Sets one of a key's codes if the statement has it.
;; In: HL = the text; C = the key; DE = the firmware's routine
;; Out: HL = the text after it
SetKey = $D4CB

;; SPEED INK, SPEED KEY and SPEED WRITE: set the times of flashing inks and repeating keys, and the tape's speed.
Speed = $D4DB

SpeedWrite = $D505

.endscope

.scope MathFunctions

;; PI.
;; Keeps: B, HL, IX, IY
Pi = $D51D

;; DEG: makes angles degrees.
;; Keeps: BC, DE, HL, IX, IY
Deg = $D529

;; RAD: makes angles radians.
;; Keeps: BC, DE, HL, IX, IY
Rad = $D52D

;; SQR.
Sqr = $D531

;; The operator `^`.
;; In: HL = the left side; C = its type; the right side is in <Values::Value>
Power = $D536

;; Works out a function with a routine of the firmware, and shows its errors.
;; In: BC = the firmware's routine; the argument is in <Values::Value>; DE = a second one
CallFirmware = $D54C

CallWithReal = $D559

;; EXP.
Exp = $D560

;; LOG10.
Log10 = $D565

;; LOG.
Log = $D56A

;; SIN.
Sin = $D56F

;; COS.
Cos = $D574

;; TAN.
Tan = $D579

;; ATN.
Atn = $D57E

SeedPrompt = $D583

;; RANDOMIZE: starts another series of random numbers.
Randomize = $D599

;; RND: gives a random number; RND(0) gives the last one again, and with a negative number a new series starts.
Rnd = $D5C1

.endscope

.scope Variables continued

;; Erases the variables and arrays.
Erase = $D5EA

;; Empties all lists.
ForgetLists = $D5FA

;; Empties the lists of arrays.
ForgetArrays = $D602

;; In: HL = the first byte; A = how many
;; Keeps: BC, DE
ClearBytes = $D607

;; Empties the list of DEF FNs.
ForgetFunctions = $D60E

GetFunctionList = $D617

;; In: A = the first letter of a name
;; Out: HL = the head of its list; BC = the byte before <Memory::Variables>, which the offsets count from
;; Keeps: DE
GetList = $D619

;; In: A = a type
;; Out: HL = the head of its list of arrays; BC = the byte before <Memory::Arrays>, which the offsets count from
;; Keeps: DE
GetArrayList = $D627

;; Makes all names without a suffix real numbers.
SetDefaultTypes = $D638

;; Sets the types of the names without a suffix.
;; In: B, C = the first and last letter; E = the type
;; Keeps: DE, HL, IX, IY
SetTypes = $D63D

;; DEFSTR.
DefStr = $D650

;; DEFINT.
DefInt = $D654

;; DEFREAL.
DefReal = $D658

RaiseSyntaxError = $D67E

RaiseSubscriptOutOfRange = $D681

RaiseArrayAlreadyDimensioned = $D685

;; Runs a statement without a keyword: a command after `|`, or LET without its keyword.
StatementWithoutKeyword = $D689

;; LET: gives a variable a value.
Let = $D68E

;; Gives <Values::Value> to a variable or a parameter.
;; In: HL = where the value goes; A = its type
AssignConverted = $D69F

;; Gives <Values::Value> to a variable or a parameter of the same type.
;; In: HL = where the value goes
AssignSameType = $D6A8

;; DIM: makes arrays.
Dim = $D6B6

;; Finds a variable or an element of an array from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where its value is; A, B and C = its type
GetOrMake = $D6BF

;; Finds a variable or an element of an array from its name in a program.
;; In: HL = the text
;; Out: HL = the text after it; A, B and C = its type; carry set and DE = where its value is, or clear for a new
;;   variable
GetOrFind = $D6C9

;; Finds a DEF FN from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where the address of its text is; A, B and C = its type
GetFunction = $D6DB

;; Finds a variable that isn't in an array from its name in a program, and makes it if it is new.
;; In: HL = the text
;; Out: HL = the text after it; DE = where its value is; A, B and C = its type
GetSimple = $D6EC

;; Skips a name, with the subscripts if it has them.
;; In: HL = the text
;; Out: HL = the text after it; A, B and C = its type
SkipName = $D70F

;; Finds a variable's name, among the parameters of the function that is worked out and then in the variables.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: carry = set and DE = where the value is; carry = clear and DE = as before if there is none
FindSimple = $D717

;; Finds a name in a list, and puts its offset into the program.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: carry = set and DE = where the value is; carry = clear and DE = as before if there is none
FindName = $D732

;; Looks for a name in a list.
;; In: HL = the head of the list; BC = what the offsets count from; <Name> and <Values::Type> = the name and the type
;; Out: carry = set and DE = what follows the type; carry = clear if there is none
;; Keeps: BC
Search = $D740

;; In: HL = a variable
;; Out: HL = its type's byte; DE = the variable
GetTypeByte = $D765

;; Makes a DEF FN's variable, which has the address of the text after the name.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the name's place in the program
;; Out: DE = where the address goes
MakeFunction = $D76F

;; Makes a variable with the value 0 or an empty string.
;; In: A = the size of its value; HL = the head of the list; BC = what the offsets count from; DE = the name's place in
;;   the program
;; Out: DE = where its value is; carry set
Make = $D77B

;; Puts a variable's offset before its name in the program.
;; In: HL = the name's place in the program; DE = the variable's value; BC = what the offsets count from
;; Out: carry = set
;; Keeps: BC, DE
StoreOffset = $D79E

;; Finds how many bytes a variable with the name at <Name> needs.
;; In: A = how many bytes follow its type
;; Out: A = the name's length; BC = the size
GetSize = $D7A8

;; Writes the name and the type of a new variable.
;; In: DE = the variable; A = the length of its name; BC = its size
;; Out: HL = the byte after the variable; BC = the byte after its type; DE = the variable
WriteName = $D7B8

;; Puts a variable at the start of its list.
;; In: DE = the variable; HL = the head of the list; BC = what the offsets count from
;; Out: DE = the byte after the offset
;; Keeps: BC
Insert = $D7D0

;; Makes an array for DIM.
;; In: HL = the text
;; Out: HL = the text after it
DimOne = $D7E0

;; Goes to an element if a name has subscripts after it.
;; In: HL = the text after the name; DE = the name's place in the program, or with carry set its offset
;; Out: carry = set and DE = where the value is; carry = clear for a new variable that isn't in an array
GetElement = $D806

;; Reads the subscripts of an array and puts them on <Memory::Stack>.
;; In: HL = the text, at `(` or `[`
;; Out: B = how many there are; HL = the text after them
;; Keeps: DE
GetSubscripts = $D883

;; Makes an array whose elements are all 0 or empty.
;; In: B = how many dimensions it has; A = 0 if each goes to 10, and not 0 if their last subscripts are on
;;   <Memory::Stack>; the name at <Name>
;; Out: DE = the byte after the array's size, which is the number of its dimensions
MakeArray = $D8B3

;; Takes a word from <Memory::Stack>.
;; Out: HL = the word
;; Keeps: BC, DE
PopWord = $D927

;; Reads a name in a program. If its offset isn't known, it puts the name on <Memory::Stack>, sets <Name> to it, and has
;; both put back when the caller returns.
;; In: HL = the text
;; Out: carry = set and DE = the offset; carry = clear and DE = the name's place in the program; HL = the text after the
;;   name; <Values::Type> = its type; C = its first letter if it isn't known
GetName = $D931

;; Puts <Name> and <Memory::StackPointer> back when the caller of <GetName> returns.
;; Keeps: AF, BC, DE, HL
PutBack = $D95E

;; Copies a name to <Memory::Stack> in capitals, and finds its type.
;; In: HL = the name's place in the program
;; Out: HL = the text after the name; DE = the copy on the 664 and 6128, and the name's place on the 464
CopyName = $D96C

;; Sets <Values::Type> from the code before a name in a program.
;; In: HL = the text
;; Keeps: BC, DE, HL
SetTypeFromCode = $D9AF

;; Makes the lists of arrays anew.
RebuildArrayLists = $D9C9

;; ERASE: erases arrays.
EraseStatement = $D9F0

EraseArray = $D9FC

;; No DEF FN is being worked out.
ForgetCalls = $DA20

;; Makes a `FunctionCall` for a function that is going to be worked out.
;; Keeps: HL
BeginCall = $DA2A

;; Makes the parameters of the new `FunctionCall` known.
;; Keeps: DE, HL
UseParameters = $DA49

;; Takes the last `FunctionCall` away with its parameters.
EndCall = $DA52

;; Makes a parameter of a function. Its value goes to <Memory::Stack>.
;; In: HL = the text, at the parameter's name
;; Out: HL = the text after the name; DE = where its value goes; B = its type
AddParameter = $DA6A

;; Calls a routine for each string of the variables, arrays and parameters that isn't empty.
;; In: DE = the routine; it gets A = the string's length, BC = its address and DE = where the address's high byte is
;; Keeps: DE
ForEachString = $DA93

;; Does the same for the variables in a list.
;; In: HL = the head of the list; BC = what the offsets count from; DE = the routine
;; Keeps: DE
CallForList = $DAE9

;; Does the same for a string.
;; In: HL = where its length and address are; DE = the routine
;; Keeps: BC, DE
CallForOne = $DB02

.endscope

.scope Input continued

;; LINE INPUT: gives a string variable a whole line.
LineInput = $DB13

;; Reads a line for LINE INPUT.
;; Out: HL = the line, with a 0 at its end
ReadLine = $DB31

;; INPUT: gives values to variables.
InputStatement = $DB43

;; Shows INPUT's prompt and reads a line, until its items fit the variables. A file's items are read later, one by one.
;; In: HL = the text
;; Out: HL = the text at the first variable; DE = the line that was typed
GetLine = $DB5B

Redo = $DB79

;; Shows the text of an INPUT, if it has one, and `? ` unless a comma follows it. Neither is shown for a file.
;; In: HL = the text
;; Out: HL = the text at the first variable
ShowPrompt = $DB8B

;; In: HL = the text, at a `"`
;; Out: HL = the text after the string
ShowLiteral = $DBB1

;; Reads an item and gives it to a variable.
;; In: HL = the line; DE = where the variable's value goes; <Values::Type> = its type; A = another character that ends
;;   the item
;; Out: HL = the line after the item, and on the 464 after the character that ended it
AssignItem = $DBBD

;; Finds if the items of a line fit the variables of an INPUT.
;; In: HL = the text at the first variable; DE = the line
;; Out: carry = set if they fit
;; Keeps: DE, HL
Test = $DBCD

;; Reads a number or a string.
;; In: HL = the line, unless the input is from a file; <Values::Type> = the type; A = another character that ends the
;;   item
;; Out: carry = set if it has the right type, and its value in <Values::Value>; A = the type; HL = the line after it
ReadItem = $DBF7

;; In: HL = the line; E = another character that ends the string
ReadString = $DC15

;; Reads the characters of a number from the file.
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
ReadNumberFromFile = $DC2C

;; Reads a string from the file, with or without `"`.
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
ReadStringFromFile = $DC38

IsQuote = $DC54

ReadLineFromFile = $DC57

;; Reads characters from the file, up to 255 of them, until one that ends them.
;; In: A = the first character; DE = a routine that sets zero for the last one
;; Out: HL = <Console::InputLine>, with a 0 at its end
;; Keeps: IY
ReadUntil = $DC5F

;; Out: carry = set and A = the first character that isn't a blank; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
SkipBlanksInFile = $DC8E

;; Reads a character from the file, and takes CR and LF, in either order, as one.
;; Out: carry = set and A = the character; carry = clear at the end of the file
;; Keeps: BC, DE, HL, IY
ReadCharacter = $DC99

;; Out: zero = set for a blank, a comma or the end of a line
;; Keeps: A, BC, DE, HL, IX, IY
IsEndOfNumber = $DCB5

;; Out: zero = set for a comma or the end of a line
;; Keeps: A, BC, DE, HL, IX, IY
IsEndOfItem = $DCB9

IsReturn = $DCBC

;; Out: zero = set for a space, a tab or a line feed
;; Keeps: A, BC, DE, HL, IX, IY
IsBlank = $DCBF

.endscope

.scope Data continued

;; RESTORE: makes READ go on with a line, or with the first one.
RestoreStatement = $DCC8

;; Makes READ start with the first line.
;; Keeps: HL
Restore = $DCD4

;; READ: gives the program's data to variables.
Read = $DCDA

;; In: HL = where READ goes on; on the stack: HL for the caller
SetNext = $DD05

;; Goes to the next item.
;; In: HL = where READ is
;; Out: HL = the character before the item: a comma or DATA
;; Keeps: C, D, IX, IY
FindItem = $DD0A

.endscope

.scope Integers

;; Splits an integer for printing it, as <Math::ToDecimal> does it for a real number.
;; In: HL = the integer
;; Out: HL = the integer without its sign; B = the sign in bit 7; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: D, IX, IY
SplitInteger = $DD2A

;; The same for an integer without a sign.
;; In: HL = the integer
;; Out: B = 0, the sign; C = 2, the number of bytes; E = 0, the exponent of 10
;; Keeps: A, F, D, HL, IX, IY
SplitUnsigned = $DD30

;; Sets the number of bytes and the exponent for <SplitInteger>.
;; Out: C = 2; E = 0
;; Keeps: A, F, B, D, HL, IX, IY
SetTwoBytes = $DD32

;; Gives an integer its sign.
;; In: HL = the integer without a sign; B = the sign in bit 7
;; Out: carry = set if it is from -32768 to 32767; HL = the integer
;; Keeps: BC, DE, IX, IY
JoinInteger = $DD37

;; Adds two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the sum fits; HL = the sum
;; Keeps: BC, DE, IX, IY
AddIntegers = $DD4A

;; Subtracts an integer the other way round.
;; In: HL = what is subtracted; DE = the integer to subtract from
;; Out: carry = set if the result fits; HL = the result; DE = what is subtracted
;; Keeps: BC, IX, IY
SubtractIntegerFrom = $DD52

;; Subtracts an integer from another.
;; In: HL = the integer; DE = what is subtracted
;; Out: carry = set if the result fits; HL = the result
;; Keeps: BC, DE, IX, IY
SubtractIntegers = $DD53

;; Multiplies two integers.
;; In: HL = one; DE = the other
;; Out: carry = set if the product fits; HL = the product
;; Keeps: C, IX, IY
MultiplyIntegers = $DD5B

;; Drops the signs of two integers.
;; In: HL = one; DE = the other
;; Out: HL, DE = the integers without signs; B = the sign of their product in bit 7
;; Keeps: C, IX, IY
DropSigns = $DD67

;; Multiplies two integers without signs.
;; In: HL = one; DE = the other
;; Out: carry = clear if the product is less than 65536; HL = the product
;; Keeps: BC, IX, IY
MultiplyUnsigned = $DD72

;; Divides an integer by another, and drops the fraction.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the result fits; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: C, IX, IY
DivideIntegers = $DD9C

;; Gives what is left of an integer divided by another. It has the sign of the first one.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set; HL = the result; for a divisor of 0, carry = clear and zero = set
;; Keeps: IX, IY
Modulo = $DDA3

;; Divides two integers without regard to their signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set if the divisor isn't 0; HL = the result; DE = what is left; B = the result's sign in bit 7
;; Keeps: C, IX, IY
DivideWithoutSigns = $DDAB

;; Divides two integers without signs.
;; In: HL = the integer; DE = what to divide it by
;; Out: carry = set, HL = the result, DE = what is left; for a divisor of 0, carry = clear and zero = set
;; Keeps: BC, IX, IY
DivideUnsigned = $DDAE

;; Drops the sign of an integer.
;; In: HL = the integer
;; Out: HL = the integer without its sign
;; Keeps: BC, DE, IX, IY
DropSign = $DDEA

;; Changes the sign of an integer.
;; In: HL = the integer
;; Out: carry = set; clear for -32768, which has no opposite; HL = the result
;; Keeps: BC, DE, IX, IY
NegateInteger = $DDED

;; Gives the sign of an integer.
;; In: HL = the integer
;; Out: A = 1, 0 or -1, with minus and carry = set for -1, and zero = set for 0
;; Keeps: BC, DE, HL, IX, IY
SignOfInteger = $DDF9

;; Compares two integers.
;; In: HL = one; DE = the other
;; Out: A = -1 and carry = set if the first one is less; A = 0 and zero = set if they are the same; otherwise A = 1
;; Keeps: BC, DE, HL, IX, IY
CompareIntegers = $DE02

.endscope

.scope Statements continued

;; Raises a syntax error unless the next character is a comma, and skips it with the spaces after it.
;; In: HL = the text
;; Out: HL = the text after it; A = the next character; zero set at the end of the statement
;; Keeps: BC, DE, IX, IY
ExpectComma = $DE15

;; The same for `(`.
;; Keeps: BC, DE, IX, IY
ExpectOpen = $DE19

;; The same for `)`.
;; Keeps: BC, DE, IX, IY
ExpectClose = $DE1D

;; The same for `=`.
;; Keeps: BC, DE, IX, IY
ExpectEqual = $DE21

;; The same for the character or token that follows the call.
Expect = $DE25

;; Goes to the next character that isn't a space.
;; In: HL = the character before it
;; Out: HL = the character; A = the same; zero set at the end of the statement; carry clear
;; Keeps: BC, DE, IX, IY
GetNext = $DE2C

;; Raises a syntax error unless the statement ends here.
;; In: HL = the text
;; Keeps: BC, DE, HL, IX, IY
ExpectEnd = $DE37

;; Out: carry = set if the statement ends at HL; A = the character
;; Keeps: BC, DE, HL, IX, IY
TestEnd = $DE3D

;; Skips spaces, and then a comma with the spaces after it if there is one.
;; In: HL = the text
;; Out: carry = set if there was a comma; HL = the text after it, or at the first character that isn't a space
;; Keeps: BC, DE, IX, IY
SkipComma = $DE41

;; Skips spaces, tabs and line feeds.
;; In: HL = the text
;; Out: HL = the first other character; A = the same
;; Keeps: BC, DE, IX, IY
SkipBlanks = $DE4D

;; Runs the last statement again.
Repeat = $DE5D

;; Runs the program.
;; In: HL = the byte before a statement
Run = $DE60

;; Runs the program from a line.
;; In: HL = the line
RunLine = $DE77

;; Runs a statement.
;; In: HL = the statement; A = its first character
RunStatement = $DE8F

RaiseSyntaxError = $DEA7

;; Leaves the program: no line of it runs.
;; Keeps: A, BC, DE, IX, IY
SetDirect = $DEAA

;; In: HL = the line that runs, at its number
;; Keeps: A, F, BC, DE, HL, IX, IY
SetLine = $DEAD

;; Out: HL = the line that runs, at its number; 0 in the direct mode
;; Keeps: A, F, BC, DE, IX, IY
GetLine = $DEB1

;; Out: carry = set and HL = the number of the line that runs; carry = clear in the direct mode
;; Keeps: BC, DE, IX, IY
GetLineNumber = $DEB5

;; Reads the number of a line.
;; In: HL = the line at its number, or 0 for none
;; Out: carry = set and HL = the number; carry = clear and HL = 0 for none
;; Keeps: BC, DE, IX, IY
ReadLineNumber = $DEB8

;; TRON: shows the numbers of the lines that run.
;; Keeps: BC, DE, HL, IX, IY
Tron = $DEC1

;; TROFF: ends TRON.
;; Keeps: BC, DE, HL, IX, IY
Troff = $DEC5

;; Shows a line's number for TRON.
ShowTrace = $DECA

;; The statements, from <Token::AFTER> on. A routine gets HL = the text after the token with the spaces skipped, A = the
;; character there, and zero set at the end of the statement. It returns HL = the text after the statement.
Table = $DEE0

.endscope

.scope Tokenizer continued

;; Turns a line into tokens.
;; In: HL = the text, with a 0 after it
;; Out: HL = the tokens, at <Memory::Bottom>, with three times 0 after them; BC = their length with the first 0
;; Keeps: DE
Tokenize = $DFA4

;; Makes the next token.
;; In: HL = the text; DE = where the token goes; BC = the bytes that are left
;; Out: HL, DE, BC = the same after it
MakeToken = $DFC8

;; Writes a byte of the tokens.
;; Keeps: HL, IX, IY
Write = $E008

;; The tokens whose line stays as it is up to the next colon.
RawTokens = $E012

CopyCharacter = $E017

;; Copies the text up to a colon that isn't in quotes, or to the end of the line. The 664 and 6128 leave out characters
;; from 128 on that aren't in quotes.
;; Keeps: IX, IY
CopyStatement = $E01A

;; Forgets what came before: digits are numbers.
;; Out: A = 0; zero set
;; Keeps: BC, DE, HL, IX, IY
Reset = $E035

;; Makes a token of a keyword or of a variable's name.
;; In: HL = the text; DE and BC as for <MakeToken>
;; Out: carry = set if it is written; carry = clear and A = the token if the caller has to
MakeWord = $E03A

;; The tokens that line numbers follow.
LineNumberTokens = $E0C3

;; Finds the type that a name's last character gives.
;; In: A = the character
;; Out: carry = set and A = the type for `!`, `$` and `%`; carry = clear for others
;; Keeps: BC, DE, HL, IX, IY
GetSuffixType = $E0D1

;; Makes a token of a number, or of a line number after such tokens as <Token::GO_TO>.
Number = $E0E2

;; Copies text that isn't a number that BASIC can keep.
;; In: HL = the text; DE = its end; on the stack: where it goes
CopyText = $E126

;; Makes a token of a number after `&`.
BasedNumber = $E136

;; Makes a token of an operator, a string and other characters.
;; Keeps: IX, IY
Symbol = $E15C

;; Finds what digits mean after a character or an operator.
;; In: A = the token
;; Out: A = the new <State>
;; Keeps: BC, DE, HL, IX, IY
GetNextState = $E189

;; Copies a string with its quotes.
;; Keeps: IX, IY
CopyString = $E195

;; Makes a token of a command after `|`: a 0 and the name follow it.
;; Keeps: IX, IY
BarCommand = $E1A3

;; Sets the highest bit of the last byte.
;; Keeps: BC, DE, HL, IX, IY
MarkEnd = $E1B5

Apostrophe = $E1BC

;; Writes A and the rest of the line as it is.
;; Keeps: IX, IY
CopyLine = $E1C3

.endscope

.scope Listing

;; LIST: shows the program or some of its lines, or writes them to a stream.
ListStatement = $E1CD

;; Writes lines to the stream for output.
;; In: BC = the first line's number; DE = the last one's
ListLines = $E1E3

;; Writes a character of a line. On the screen a control code appears as its shape.
;; In: HL = where it is
;; Keeps: BC
WriteCharacter = $E21D

;; Puts a line's text into <Console::InputLine>, or only its number if there is no such line.
;; In: DE = its number
GetLineText = $E238

;; Starts the text with the line's number and a space.
;; In: DE = the number
;; Out: BC = where the text goes on; D = the bytes that are left; E = 0, for <AddSpace>
;; Keeps: IY
StartText = $E23D

;; Turns a line into text, at <Console::InputLine>.
;; In: HL = the line; DE = its number
ToText = $E254

;; Turns a token into text.
;; In: HL = the token; BC = where the text goes; D = the bytes that are left; E = 1 if a space has to come before a word
;; Out: HL, BC, D, E = the text, the place, the space left and the state after it
TokenToText = $E266

;; Adds a character to the text, unless it is full.
;; Keeps: A, E, HL, IX, IY
Add = $E2CA

BarCommand = $E2D1

;; Adds a name, whose last character has its highest bit set.
;; In: HL = the name
;; Out: HL = the address after it
;; Keeps: E, IX, IY
AddName = $E2DB

;; Adds a space if one is needed.
;; In: E = 1 if it is
;; Keeps: HL, IX, IY
AddSpace = $E2E6

;; Keeps: E, HL, IX, IY
AddSpaceAlways = $E2E8

Remark = $E2EC

Keyword = $E2F8

KeywordOnly = $E2FC

;; Adds a constant's number to the text.
;; In: HL = the constant's token
;; Out: HL = the address after it
;; Keeps: E
ConstantToText = $E32F

.endscope

.scope Keywords

;; In: A = a letter, in upper case
;; Out: DE = the keywords that start with it
;; Keeps: BC, HL, IX, IY
GetForLetter = $E3A8

;; Finds a token's keyword.
;; In: A = the token
;; Out: A = the first letter and HL = the rest; A = 0 and HL = the whole for an operator
;; Keeps: BC, DE
GetWord = $E3B8

;; Finds a token in a list.
;; In: HL = the list; C = the token
;; Out: carry = set and HL = its word; carry = clear and HL = the list's end if it isn't there
;; Keeps: BC, DE, IX, IY
FindToken = $E3D7

;; Finds which word of a list a text starts with.
;; In: HL = the text; DE = the list
;; Out: carry set, HL = the text after the word and DE = where its token is; or clear, HL = the text and DE = the list's
;;   end
;; Keeps: B, IX, IY
FindWord = $E3EB

;; The lists of the keywords for the letters from A to Z.
Table = $E418

;; The keywords with Z.
Z = $E44C

;; The keywords with Y.
Y = $E451

;; The keywords with X.
X = $E456

;; The keywords with W.
W = $E45E

;; The keywords with V.
V = $E47C

;; The keywords with U.
U = $E484

;; The keywords with T.
T = $E493

;; The keywords with S.
S = $E4BF

;; The keywords with R.
R = $E4FF

;; The keywords with Q.
Q = $E549

;; The keywords with P.
P = $E54A

;; The keywords with O.
O = $E56E

;; The keywords with N.
N = $E5A6

;; The keywords with M.
M = $E5B1

;; The keywords with L.
L = $E5DB

;; The keywords with K.
K = $E607

;; The keywords with J.
J = $E60B

;; The keywords with I.
I = $E60F

;; The keywords with H.
H = $E630

;; The keywords with G.
G = $E63A

;; The keywords with F.
F = $E64E

;; The keywords with E.
E = $E663

;; The keywords with D.
D = $E692

;; The keywords with C.
C = $E6CC

;; The keywords with B.
B = $E715

;; The keywords with A.
A = $E720

;; The operators and other signs. A tab stands for spaces that can be left out.
Operators = $E736

.endscope

.scope Program continued

;; Makes the program empty.
;; Out: A = 0; HL = <Memory::ProgramEnd>
;; Keeps: BC, DE, IX, IY
Erase = $E761

;; Turns the addresses that GOTO and others have put into the program back into the numbers of the lines.
;; Keeps: BC, DE, HL, IX, IY
ForgetAddresses = $E770

;; The routine for <ForEachStatement> of <ForgetAddresses>.
;; Keeps: BC, IX, IY
ForgetInStatement = $E786

;; Puts a line into the program, in place of the one with its number.
;; In: HL = the text after the number; DE = the number
PutLine = $E7A5

;; Removes a part of the program.
;; In: HL = where it is; BC = its size
;; Keeps: IX, IY
RemoveLines = $E7E4

;; DELETE: removes lines from the program.
DeleteStatement = $E7EE

;; Reads the numbers of the first line and the last one, and finds the lines.
GetLinesToDelete = $E800

;; Removes the lines that <GetLinesToDelete> has found.
;; Keeps: IX, IY
DeleteLines = $E81A

;; Reads the number of a line, finds the line, and puts its address into the program in place of the number, so that it
;; is found at once the next time.
;; In: HL = the number's token
;; Out: DE = the 0 before the line; HL = the text after the number, and on the 664 and 6128 after the spaces there
;; Keeps: IX, IY
GetLineAddress = $E827

;; Finds a line, or raises <Error::NO_SUCH_LINE>.
;; In: DE = its number
;; Out: HL = the line; BC = its length
;; Keeps: DE, IX, IY
FindLine = $E85C

;; Finds a line.
;; In: DE = its number
;; Out: carry set, HL = the line and BC = its length; or clear and HL = where it would be
;; Keeps: DE, IX, IY
TryLine = $E864

;; Finds a line from a line on.
;; In: DE = its number; HL = the line to start with
;; Out: carry, HL, BC = the same as for <TryLine>
;; Keeps: DE, IX, IY
TryLineFrom = $E868

;; Finds the first line with a higher number.
;; In: DE = the number
;; Out: HL = the line, or the program's end
;; Keeps: DE, IX, IY
FindAfter = $E882

;; RENUM: gives lines new numbers, and changes them in the statements that use them.
Renumber = $E89E

;; Reads the number of a line, unless a comma follows.
;; In: A = the character at HL; DE = the number to use without one
;; Out: DE = the number
;; Keeps: BC, IX, IY
GetNumber = $E91A

;; The routine for <ForEachStatement> that puts the addresses of lines in place of their numbers.
;; Keeps: IX, IY
FindInStatement = $E920

;; The routine for <ForEachStatement> that shows the numbers that have no line.
ShowInStatement = $E944

;; Goes to the ELSE of an IF.
;; In: HL = the text after THEN
;; Out: zero = clear and HL = the text after ELSE; zero = set and HL = the line's end if there is none
;; Keeps: C, DE, IX, IY
SkipToElse = $E95B

;; Skips the indexes of an array, if there are any.
;; In: HL = the character after the name
;; Out: HL = the character after the brackets
;; Keeps: C, DE, IX, IY
SkipIndexes = $E97A

;; Goes to the end of the statement.
;; In: HL = its text
;; Out: HL = the colon's token, or the line's end
;; Keeps: C, DE, IX, IY
SkipStatement = $E9A3

;; Goes to the 0 at the end of the line, without a look at the tokens.
;; Keeps: BC, DE, IX, IY
SkipRemark = $E9A7

;; Goes to the end of the line.
;; In: HL = the text
;; Out: HL = the 0 at its end; A = 0
;; Keeps: C, DE, IX, IY
SkipLine = $E9AD

;; Calls a routine for each statement of the program. <Statements::GetLine> gives the routine the line.
;; In: BC = the routine; it gets HL = the byte before the statement and returns HL = its end and A = the token there
;; Keeps: BC, IX, IY
ForEachStatement = $E9B9

;; Goes to the next statement, also in the next line. NEXT and WEND are looked for in this way.
;; In: HL = the text; C = the error to raise at the program's end; DE = where the line has its number
;; Out: HL = the token before the statement, or the last byte of the line's number; DE for the line
;; Keeps: BC, IX, IY
FindStatement = $E9DD

;; Goes to the next place in the line where a statement can start.
;; In: HL = the text
;; Out: A = <Token::END_OF_STATEMENT>, <Token::THEN> or <Token::ELSE>, or 0 at the line's end; HL = where it is
;; Keeps: BC, DE, IX, IY
FindInLine = $E9EF

;; Goes to the next token.
;; In: HL = the last byte of the one before
;; Out: A = the token, 0 or 1 at the end of the statement; HL = its last byte
;; Keeps: BC, DE, IX, IY
SkipToken = $E9FD

;; Takes the variables' addresses out of the program, before it is saved.
;; Keeps: BC, DE, HL, IX, IY
ForgetVariables = $EA4D

;; The routine for <ForEachStatement> of <ForgetVariables>.
;; Keeps: BC, IX, IY
ForgetInNames = $EA5A

.endscope

.scope Loading continued

;; RUN: starts the program, from a line if one is given, or loads a program and starts it.
RunStatement = $EA78

;; LOAD: loads a program, or a part of the memory.
LoadStatement = $EAB5

;; Reads the name of a file for RUN or LOAD and opens it. A program clears the memory; of a binary file the address is
;; read or taken from the file.
;; Out: carry = set for a program; clear for a binary file
OpenFile = $EAD1

;; Reads the binary file. <Machine::BootProgram> calls it for RUN once the memory is clear.
;; Out: carry = set and HL = where the program starts, if it is read
;; Keeps: IY
BootFile = $EAF1

;; CHAIN: runs another program with the same variables; CHAIN MERGE adds it to the program first.
ChainStatement = $EAFD

;; Loads the program for CHAIN.
LoadProgram = $EB47

;; MERGE: adds a program's lines to the program.
MergeStatement = $EB54

;; Merges a program that was saved as tokens. The old one moves up below the variables, and the lines of both come down
;; from there in their order.
MergeTokens = $EB63

;; Reads a byte of the file. A byte of $1A, which can be a text file's end, is a byte like any other here.
;; Out: carry = set and A = the byte; carry = clear at the end or for an error
;; Keeps: BC, DE, HL, IY
ReadByte = $EBFC

;; Stops after an error in the file, whose number is A.
RaiseReadError = $EC09

;; Copies a line of the old program to the end of the merged one.
;; In: HL = the line
;; Out: HL = the address after it
;; Keeps: A, BC, DE, IX, IY
CopyLine = $EC19

;; Reads a line's tokens from the file to the end of the merged program.
;; In: HL = its length
;; Out: carry = set, or clear if the file ends too early
;; Keeps: BC, IY
ReadLine = $EC2C

;; Reads two bytes of the file.
;; Out: carry = set and DE = them; carry = clear at the end or for an error
;; Keeps: BC, HL, IY
ReadWord = $EC4B

;; Reads the name of a file and opens it.
;; Out: A = its type; BC = its length; DE = its address
OpenForLoad = $EC54

;; Merges the file that is open.
MergeFile = $EC62

;; Loads the file that is open, a program as tokens or as text.
LoadFile = $EC6D

;; Puts a line of the file into the program.
;; In: HL = its text
PutLineFromFile = $ECCD

;; SAVE: saves the program as tokens, protected (P) or as text (A), or a part of the memory (B).
SaveStatement = $ECDC

;; What SAVE's letters do.
Kinds = $ED00

SaveProtected = $ED0C

;; Saves the program as tokens.
;; In: B = the file's type
SaveTokens = $ED0E

;; Saves a part of the memory: its address, its length, and where a program there starts.
SaveBinary = $ED2B

;; Saves the program as text.
;; Keeps: HL
SaveText = $ED53

.endscope

.scope Reading continued

;; Reads a number for VAL, INPUT and READ.
;; In: HL = the text
;; Out: carry = set and it is the value, 0 for a text that starts as no number; carry = clear for a sign, a point or an
;;   `&` without digits, and for a number that is too large; HL = the text after it
ReadNumber = $ED6F

;; Reads a number of a program's line.
;; In: HL = the text
;; Out: carry set, the value and HL = the text after it; A = 2, 10 or 16 for the number's base; or clear, HL = the text
;;   and DE = where the number would end
ReadConstant = $ED8A

;; In: HL = the text
;; Out: carry = set and it is the value; HL = the text after it; A = the number's base; carry = clear if there is no
;;   number or it is too large
Read = $ED92

;; Skips a sign.
;; In: HL = the text
;; Out: D = $FF for a `-` and 0 without one; zero set if there was a sign; HL = the text after it; A = the character
;;   there without one
;; Keeps: BC, E, IX, IY
ReadSign = $EE0F

;; Reads digits, which can have spaces between them.
;; In: HL = the text; DE = where they go; B = how many there are; C = 0 before the point
;; Out: HL = the text after them; A = the character that isn't a digit; DE, B and C changed
;; Keeps: IX, IY
ReadDigits = $EE1E

;; Reads the exponent, and changes it for the digits after the point and for those that weren't kept.
;; In: A = the character; HL = the text; B = the number's digits, without zeros at the start; C = the digits after the
;;   point
;; Out: A = the exponent; HL = the text after it
;; Keeps: BC, IX, IY
ReadExponent = $EE42

;; Goes to the next character that isn't a space, and over it.
;; Keeps: BC, DE, IX, IY
SkipCharacter = $EE94

;; Makes a number of digits.
;; In: HL = the digits, with $FF after them
;; Out: HL = <Binary>, the number, low byte first
;; Keeps: IX, IY
ToBinary = $EE99

;; Reads the number of a line.
;; In: HL = the text
;; Out: carry set, DE = the number and HL = the text after it; or clear, HL = the text and DE = where the digits end,
;;   with zero set if there are none
;; Keeps: BC, IX, IY
ReadLineNumber = $EECF

;; Reads a number after `&`, or `&X` or `&H`.
;; In: HL = the `&`
;; Out: carry, HL, A = as for <ReadInteger>
;; Keeps: IX, IY
ReadBased = $EEE7

;; Reads a whole number.
;; Keeps: IX, IY
ReadDecimal = $EF00

;; Reads a whole number.
;; In: HL = the text; B = the base
;; Out: DE = the number; HL = the text after it; A = the base; carry set if it has at most 16 bits; otherwise zero set
;;   if there were no digits
;; Keeps: B, IX, IY
ReadInteger = $EF02

;; Reads a digit.
;; In: DE = the text; B = the base
;; Out: carry set, A = the digit and DE = the text after it; or clear, A = 0 and zero set
;; Keeps: BC, HL, IX, IY
ReadDigit = $EF2C

.endscope

.scope Formatting continued

;; Writes an integer without a sign.
;; In: HL = the integer
ShowInteger = $EF44

;; Makes text of an integer without a sign.
;; In: HL = the integer; the 464 takes the value instead
;; Out: HL = the text, with a 0 after it
;; Keeps: BC, DE, IY
IntegerToText = $EF4A

;; Makes text of the value, without a space before it.
;; Out: HL = the text, with a 0 after it
;; Keeps: BC, DE
ValueToText = $EF5A

;; Makes text of the value for PRINT.
;; Out: HL = the text, with a 0 after it
ValueForPrint = $EF68

;; Makes text of the value.
;; In: A = `Format`; with <Format::FIXED> also H = the places before the point, and L = those after it with the point
;; Out: HL = the text, with a 0 after it
FormatValue = $EF6A

;; Makes text of a whole number and a power of 10.
;; In: A = `Format`; HL, B, C and E as <Math::ToDecimal> gives them
;; Out: HL = the text, with a 0 after it
;; Keeps: IX, IY
FormatBinary = $EF72

;; Puts the point and the exponent into the digits.
;; In: HL = the digits; C = how many; E = the exponent; D = `Format`
;; Out: HL = the text; B = the digits before the point
;; Keeps: IX, IY
PlacePoint = $EF96

;; Makes a number with an exponent for USING.
;; Keeps: IX, IY
WithExponent = $EFED

;; Adds the exponent to the text.
;; In: E = the exponent
;; Keeps: BC, DE, IX, IY
AddExponent = $F032

;; Rounds a number to its places after the point.
;; Keeps: DE, IX, IY
Fixed = $F056

;; Puts the point in, if there are places after it.
;; Keeps: B, DE, IX, IY
PlacePointIfAny = $F06F

;; In: HL = the digits; B = how many are before the point
;; Out: HL = the text
;; Keeps: B, DE, IX, IY
InsertPoint = $F074

;; Puts a character into the text. What is before it moves down.
;; In: HL = the text; A = how many characters are before it; C = the character
;; Out: HL = the text
;; Keeps: BC, DE, IX, IY
Insert = $F077

;; Adds the zeros after the point of a number below 1.
;; In: HL = the digits; C = how many; E = the exponent
;; Out: B = the digits before the point; HL and C with the zeros
;; Keeps: DE, IX, IY
AddLeadingZeros = $F087

;; Rounds the digits.
;; In: HL = the digits; A = how many stay
;; Out: HL = the digits; C = how many, but on the 464 changed if they are rounded up; B is one more if there is a new
;;   first digit
;; Keeps: DE, IX, IY
RoundAt = $F09A

;; Adds 1 to a decimal number.
;; In: HL = the address after it; C = its digits
;; Out: carry = set if it fits; otherwise it is clear, with zero = set after all nines
;; Keeps: B, DE, IX, IY
AddOne = $F0B4

;; Adds zeros at the end; the text moves down.
;; In: HL = the text; C = its digits; A = how many zeros
;; Out: HL = the text
;; Keeps: BC, DE, IX, IY
AddZeros = $F0C2

;; Takes zeros off the end of the digits.
;; In: B = the exponent, or a count; C = the digits
;; Out: B = one higher for each zero, C = one lower; HL = the digits on the later models
;; Keeps: DE, IX, IY
RemoveZeros = $F0DE

;; Moves the digits to the end of the buffer.
;; In: HL = the last digit; C = how many
;; Out: HL = the digits
;; Keeps: BC, DE, IX, IY
MoveToEnd = $F0EC

;; Finds how many digits can be before the point.
;; In: E = the sign; D = `Format`
;; Out: A = how many; carry set if it is negative, and zero set for 0
;; Keeps: BC, DE, HL, IX, IY
GetRoom = $F0FB

;; Finds how many digits have to be after the point.
;; Out: A = how many; zero set for none
;; Keeps: BC, DE, HL, IX, IY
GetPlaces = $F113

;; Puts the commas into the digits before the point.
;; In: HL = the text; B = the digits before the point; D = `Format`
;; Out: HL = the text; B with the commas
;; Keeps: DE, IX, IY
AddCommas = $F11A

;; Puts a zero before the point if there is room for it. A number that has only zeros loses its sign.
;; In: HL = the text; E = the sign; D = `Format`
;; Keeps: C, D, IX, IY
AddZero = $F12C

;; Puts the sign of a currency before the number.
;; Keeps: C, D, IX, IY
AddCurrency = $F145

;; Puts a character before the text.
;; In: HL = the text; A = the character
;; Out: HL = the text
;; Keeps: A, C, D, IX, IY
Prepend = $F14B

;; Puts the sign before the number, or after it.
;; Keeps: C, DE, IX, IY
AddSign = $F14F

;; Fills the field before the number up.
;; In: HL = the text; B = its length before the point, on the 464 E
;; Out: HL = the text; <Format::TOO_LONG> in D if the number doesn't fit
;; Keeps: C, E, IX, IY
Pad = $F16F

SetTooLong = $F187

;; Makes decimal digits of a whole number.
;; In: HL = its highest byte; C = its bytes
;; Out: HL = the digits, with a 0 after them; C = how many
;; Keeps: IX, IY
ToDigits = $F18A

;; Makes binary or hexadecimal digits of an integer.
;; In: HL = the integer; B = the bits of a digit; C = a digit's mask; A = the least number of digits, or 0
;; Out: HL = the digits, with a 0 after them
;; Keeps: BC, DE, IX, IY
ToBase = $F1DF

.endscope

.scope Access continued

;; PEEK: gives a byte of the memory, the RAM where a ROM is.
;; Keeps: C, DE, IY
Peek = $F208

;; POKE: changes a byte of the memory.
PokeStatement = $F20F

;; INP: reads a port.
;; Keeps: DE, IY
Inp = $F219

;; `OUT`: writes to a port.
OutStatement = $F223

;; WAIT: waits until one of some bits of a port is 1, or 0 for the bits of the third number.
WaitStatement = $F229

;; Reads a port's address, a comma and a byte.
;; Out: BC = the port; A = the byte
GetPortAndByte = $F23A

;; Reads a comma and a byte.
;; Out: A = the byte
GetSecondByte = $F23F

;; Runs a command of a ROM or of a program in the RAM.
;; In: HL = the `|` in the program's line
BarCommand = $F245

;; CALL: calls a program in machine language. It gets A = how many parameters there are, and IX = the last one; each has
;; two bytes, and the first one is the highest.
CallStatement = $F25C

;; Calls a program with parameters.
;; In: DE = its address; C = the ROM; HL = the text of the parameters
CallFar = $F261

.endscope

.scope Print continued

;; Makes the zones of PRINT 13 columns wide.
;; Keeps: BC, DE, HL, IX, IY
ResetZone = $F299

;; ZONE: sets how wide the zones are that a comma in PRINT goes by.
;; Keeps: BC
ZoneStatement = $F29D

;; PRINT: writes values to a stream.
PrintStatement = $F2A4

;; What PRINT can have besides values and USING.
Items = $F2C3

;; Writes a value. A number has a space after it, and a value that doesn't fit into the line starts a new one.
PrintItem = $F2D2

;; A comma in PRINT: goes to the next zone.
NextZone = $F319

;; SPC in PRINT: writes spaces.
Spaces = $F334

;; TAB in PRINT: goes to a column, in the next line if the column is passed.
Tabulate = $F33D

;; Writes spaces.
;; In: A = how many
WriteSpaces = $F352

;; Reads the number in brackets after SPC or TAB.
;; Out: DE = the number
;; Keeps: BC
GetArgument = $F35D

;; Makes a number less than the stream's width; a negative one becomes 0.
;; In: DE = the number
;; Out: E = the number modulo the width, or the number if there is no limit
;; Keeps: BC, HL, IX, IY
LimitToWidth = $F369

;; USING: writes values as a format says.
Using = $F37E

.endscope

.scope Print continued
.scope Using

IsDone = $F3BA

.endscope
.endscope

.scope Print continued

;; Writes the format's text up to the next field, and the value in the field.
;; In: DE = the format; B = its length; the value, unless <IsDone> is set
;; Out: carry = set if there was a field; DE, B = the rest
;; Keeps: HL
UseFormat = $F3CD

;; Skips a comma or a semicolon, or raises an error.
;; Out: zero = set at the end of the statement
;; Keeps: BC, DE, IX, IY
SkipSeparator = $F3EF

;; Writes the value in a field for a string, if there is one.
;; In: DE = the format; B = its length
;; Out: carry = set if there is a field; DE, B = the rest
StringField = $F3F7

;; Writes the value in a field for a number, if there is one.
;; In: DE = the format; B = its length
;; Out: carry = set if there is a field; DE, B = the rest
NumberField = $F431

;; Reads a field for a number.
;; In: DE = the format; B = its length
;; Out: carry set, C = `Format`, H = the places before the point and L = those after it with the point, and DE and B =
;;   the rest; or clear if there is no field
;; Keeps: IX, IY
ReadNumberField = $F448

;; Counts a field's places, and reads what follows them.
;; In: DE = the format; B = its length; C = `Format`; H = the places so far
;; Out: H, L = the places; C = the format; DE, B = the rest
;; Keeps: IX, IY
CountPlaces = $F4AE

;; Finds if a character is the sign of a currency.
;; Out: zero = set for `$` and the pound sign
;; Keeps: A, BC, DE, HL, IX, IY
IsCurrency = $F502

;; WRITE: writes values to a stream, with commas between them and quotes around the strings.
WriteStatement = $F508

.endscope

.scope Memory continued

;; Sets BASIC's memory up at the start.
;; In: DE = the first free byte; HL = the last one
;; Out: carry = set if there is too little
;; Keeps: IX, IY
Initialize = $F53F

;; MEMORY: sets HIMEM.
MemoryStatement = $F56B

;; Raises an error if HIMEM can't go up, because the program's own characters or the buffers are in the way. Buffers
;; that no file uses go away instead.
;; In: DE = the new HIMEM and 1
;; Keeps: DE, IX, IY
TestRaise = $F58A

;; Raises an error if a file that LOAD puts somewhere would overwrite BASIC's memory. Buffers in its way are forgotten,
;; or, if they are right above HIMEM, HIMEM will be below the file when they go away.
;; In: DE = the first byte; BC = the length
;; Keeps: IX, IY
TestLoad = $F5AB

;; Compares HL with DE in a memory that starts at BC and goes around.
;; Out: carry = set if HL comes first
;; Keeps: BC, DE, HL, IX, IY
CompareFromBc = $F5E0

;; Compares the byte after <Top> with DE.
;; Out: carry = set if it is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
CompareTop = $F5EC

;; Out: BC = the size of the strings
;; Keeps: A, DE, HL, IX, IY
GetStringsSize = $F5F8

;; Adds BC to <ProgramEnd>, and to what follows it.
;; In: BC = the bytes that the program has grown by, or a negative number
;; Keeps: BC, DE, IX, IY
GrowProgram = $F607

;; Adds BC to <Variables> and to what follows it.
;; Keeps: A, BC, DE, IX, IY
MoveVariables = $F613

;; Adds BC to <Arrays> and to <ArraysEnd>.
;; Keeps: A, BC, DE, IX, IY
MoveArrays = $F61A

;; Adds BC to <ArraysEnd>.
;; Keeps: A, BC, DE, IX, IY
MoveArraysEnd = $F621

;; Moves the variables and arrays right below the strings, so that the program can grow without moving them each time.
;; Keeps: IX, IY
PutVariablesAtTop = $F629

;; Moves the variables and arrays back to the program's end, if they are at the top.
;; Keeps: IX, IY
PutVariablesBack = $F63C

;; Empties <Stack>. Its first byte is 0, as the size of no frame.
;; Keeps: BC, DE, IX, IY
ResetStack = $F64F

;; Sets the top of <Stack> for the statement, and for an error in it.
;; In: HL = the first free byte
;; Keeps: A, F, BC, DE, HL, IX, IY
SetStack = $F65D

;; Takes bytes from <Stack>.
;; In: A = how many
;; Out: HL = the first of them, which is the first free byte now
;; Keeps: BC, DE, IX, IY
Release = $F662

;; Puts bytes on <Stack>.
;; In: A = how many
;; Out: HL = the first of them; carry clear
;; Keeps: BC, DE, IX, IY
Allocate = $F672

EraseStrings = $F68C

;; Makes room for a string below the others, with its length in two bytes before it. It collects the garbage if there
;; isn't enough.
;; In: C = the length
;; Out: HL = the string's place; BC = its length
;; Keeps: IX, IY
AllocateString = $F693

MakeRoomInAll = $F6B8

;; Moves a part of the memory up, up to the end of the arrays, or of the program while the variables are at the top.
;; In: DE = where the room has to be; BC = how much; HL = the end of what moves, for <MakeRoom>
;; Out: HL = the new end
;; Keeps: BC, DE
MakeRoom = $F6BB

;; Removes bytes, and moves what follows down.
;; In: DE = the first of them; BC = how many
;; Out: BC = how many, negative
;; Keeps: IX, IY
RemoveBytes = $F6E5

;; Out: HL = the size of the free memory; DE = <ArraysEnd>
;; Keeps: A, IX, IY
GetFree = $F6FC

;; Out: HL = where what grows has to end
;; Keeps: BC, DE, IX, IY
GetLimit = $F707

;; Out: HL = the end of what moves when something grows
;; Keeps: BC, DE, IX, IY
GetEnd = $F714

;; Gives the buffer for the input file, and makes both buffers if there are none.
;; Out: DE = the buffer
;; Keeps: BC, HL
GetInputBuffer = $F720

;; Gives the buffer for the output file, and makes both buffers if there are none.
;; Out: DE = the buffer
;; Keeps: BC, HL, IX, IY
GetOutputBuffer = $F725

;; Makes the files' buffers if there are none. The 464 also marks the output's as used.
;; Out: DE = the output's buffer
;; Keeps: BC, HL
MakeBuffers = $F72A

;; The input file doesn't need its buffer any more.
;; Keeps: HL
ReleaseInputBuffer = $F759

;; The output file doesn't need its buffer any more.
;; Keeps: HL
ReleaseOutputBuffer = $F75D

;; Gives the buffers' memory back if no file uses them and they are right above HIMEM.
;; Keeps: HL
ReleaseUnusedBuffers = $F761

ForgetBuffers = $F77F

;; SYMBOL: gives a character another shape; SYMBOL AFTER sets how many can have one.
Symbol = $F784

;; SYMBOL AFTER: sets the first character whose shape can be changed, and makes room for the shapes.
SymbolAfter = $F7B1

;; Makes room for the shapes of characters below HIMEM, and copies them from the ROM.
;; In: DE = the first character; 256 for none
;; Keeps: IX, IY
MakeCharacters = $F7E9

;; Changes <Top>, and moves the strings.
;; In: HL = the byte after the new one
;; Out: HL = the same
;; Keeps: IX, IY
SetTop = $F808

;; Changes a string's address when the strings move, unless it is in the program.
;; In: BC = the address; DE = where its high byte is
;; Keeps: BC, IX, IY
MoveString = $F865

RaiseMemoryFull = $F875

.endscope

.scope Strings continued

;; Makes a string of the text between quotes. It stays in the program.
;; In: HL = the `"`
;; Out: HL = the text after the string
GetLiteral = $F879

;; Makes a string of a text that a 0 ends.
;; In: HL = the text
;; Out: HL = the 0
FromText = $F88A

;; Makes a string of a text for INPUT and READ. It ends at a comma, a certain character or the line's end.
;; In: HL = the text; A = the character
;; Out: HL = the end
GetItem = $F894

;; Begins a string at HL. The rest of the caller runs from here, and counts the characters in B.
;; In: HL = the text
Begin = $F8A7

;; Takes spaces and the like off the end of a string.
;; In: HL = the end; B = the length
;; Out: B = the length without them
;; Keeps: C, DE, HL, IX, IY
RemoveSpaces = $F8B7

;; Writes the string value to the stream for output.
;; Keeps: C
Show = $F8D0

;; Writes the start of the string value.
;; In: C = the most characters, or 0 for all of them
;; Out: C = the characters that are missing to that number, 0 if none are
ShowPart = $F8DC

;; LOWER$: gives the string with small letters.
Lower = $F8EC

;; Out: A = the small letter of a capital
;; Keeps: BC, DE, HL, IX, IY
ToLower = $F8F1

;; UPPER$: gives the string with capitals.
Upper = $F8FA

;; Gives the string with each character changed.
;; In: BC = the routine that changes A
ChangeCharacters = $F8FD

;; `+` for strings: joins two.
;; In: HL = the left one's length and address; the right one is the value
;; Keeps: IX, IY
Join = $F91D

;; Compares two strings.
;; In: HL = the left one's length and address; the right one is the value
;; Out: A = 1 if the left one is less, 0 if they are the same, and -1 if it is greater
;; Keeps: IX, IY
Compare = $F93F

;; Takes the two strings of an operator.
;; In: HL = the left one's length and address; the right one is the value
;; Out: HL, B = the left one's address and length; DE, C = the right one's
;; Keeps: IX, IY
TakeTwo = $F959

;; BIN$: gives the binary digits of an integer.
Bin = $F964

;; HEX$: gives the hexadecimal digits of an integer.
Hex = $F969

;; In: B = the bits of a digit; C = a digit's mask
BinOrHex = $F96C

;; DEC$: gives a number as a format like those of PRINT USING says.
Dec = $F98F

;; STR$: gives a number's text.
Str = $F9BC

;; Makes a string of a text that a 0 ends, with a copy of it.
;; In: HL = the text; on the stack: HL for the caller
CopyText = $F9C0

;; LEFT$: gives the first characters of a string.
Left = $F9D3

;; RIGHT$: gives the last characters of a string.
Right = $F9D8

;; MID$: gives a part of a string.
Mid = $F9E2

;; Makes a string of a part of one.
;; In: DE = the string's length and address; B = the part's length; C = the characters before it
;; Keeps: IX, IY
GetPart = $F9F0

;; MID$ as a statement: overwrites a part of a variable's string.
MidStatement = $FA07

;; Reads a string, a comma and a number.
;; Out: DE = the string's length and address; B = the number; C = 0
GetStringAndNumber = $FA43

;; Reads a comma and a number.
;; Out: B = the number, or 255 if a bracket follows; zero set for 0, or with the bracket
;; Keeps: C, DE
GetOptionalNumber = $FA4F

;; Makes the length of a part fit the string.
;; In: HL = the string's length and address; C = the characters before the part; B = the part's length
;; Out: A = the length
;; Keeps: BC, DE, HL, IX, IY
LimitLength = $FA60

;; LEN: gives a string's length.
;; Keeps: C, IX, IY
Len = $FA69

;; ASC: gives the code of a string's first character.
;; Keeps: C, IX, IY
Asc = $FA6E

;; CHR$: gives a string of one character.
Chr = $FA74

;; Makes a string of one character.
;; In: A = the character
;; Keeps: A, HL, IX, IY
MakeFromCharacter = $FA77

;; Makes a string of one character, or an empty one.
;; In: A = the character; carry set if there is one
;; Keeps: A, HL, IX, IY
MakeFromCharacterOrEmpty = $FA78

;; INKEY$: gives a key's character, or an empty string.
;; Keeps: HL, IX, IY
Inkey = $FA7E

;; STRING$: gives a string of one character again and again.
StringFunction = $FA8D

;; Out: A = the value as a character: a number, or a string's first character
;; Keeps: C, HL, IY
GetCharacterArgument = $FAA1

;; Out: A = the first character of the string value
;; Keeps: C, HL, IX, IY
GetFirstCharacter = $FAA6

;; SPACE$: gives a string of spaces.
;; Keeps: HL, IY
Space = $FAAD

;; Makes a string of one character again and again.
;; In: A = how often; C = the character
;; Keeps: C, HL, IX, IY
Fill = $FAB2

;; VAL: gives the number at the start of a string.
Val = $FABE

;; Out: A = the value as a number from 0 to 255; zero set
;; Keeps: BC, DE, HL, IY
ToByte = $FAD9

RaiseImproperArgument = $FAE2

;; INSTR: finds a string in another one.
Instr = $FAE5

;; Copies the variables' strings that are in the program, before it changes.
;; Keeps: DE, HL, IX, IY
CopyFromProgram = $FB4D

;; Copies a variable's string if it is in the program, as it is going to be changed.
;; In: HL = the string's length and address
;; Keeps: HL, IX, IY
GetOwn = $FB58

;; Copies a string that is not between HIMEM and the free memory. <Variables::ForEachString> calls it.
;; In: BC = the string's address; DE = where the high byte of it is
MakeOwn = $FB65

;; Stores the length and the address of the new string.
;; In: HL = the place
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
StoreNew = $FB7C

;; Gives a string for DEF FN: a copy, unless it is a temporary one. The 464 doesn't copy a variable's either.
CopyUnlessTemporary = $FB8A

;; Gives the string value to a variable. It is copied if it is another variable's.
;; Out: HL = the string's length and address
;; Keeps: IX, IY
GetForVariable = $FB94

;; Makes a copy of a string.
;; In: HL = its length and address
;; Out: HL = <NewLength>
Copy = $FBB9

;; Forgets the strings of expressions.
;; Keeps: A, F, BC, DE, IX, IY
ForgetTemporaries = $FBCC

;; Makes room for a string, and makes it the value.
;; In: A = the length
;; Out: DE = the place
;; Keeps: BC, HL, IX, IY
Allocate = $FBD3

;; Makes the new string the value, in <Temporaries>.
;; Keeps: BC, IX, IY
PushTemporary = $FBD6

;; Takes the string value.
;; Out: B, A = its length; DE = its address; zero = set if it is empty
;; Keeps: C, HL, IX, IY
Take = $FBF5

;; Takes a string, and gives its memory back if it was the last temporary one and is the lowest string.
;; In: HL = its length and address
;; Out: B = its length; DE = its address
;; Keeps: C, IX, IY
Release = $FC03

;; Takes a string, and takes it out of <Temporaries> if it is the last one.
;; In: HL = its length and address
;; Out: B = its length; DE = its address; zero set if it was the last temporary one
;; Keeps: C, HL, IX, IY
PopTemporary = $FC1F

;; Finds if the string value is a temporary one.
;; Out: carry = set if it is
;; Keeps: BC, DE, IX, IY
IsTemporary = $FC37

;; Makes room for a new string.
;; In: A = its length
;; Out: DE = its place, also in <NewAddress>, and the length in <NewLength>
;; Keeps: A, BC, HL, IX, IY
AllocateNew = $FC41

;; FRE: gives the size of the free memory. With a string it collects the garbage first.
;; Keeps: C
Fre = $FC53

;; Moves the strings that are in use together, up to HIMEM. Each string's length before it is swapped for a moment with
;; the address of its variable, so that one way through the memory finds them all.
;; Keeps: BC, DE, HL, IX, IY
CollectGarbage = $FC64

;; The routine for <Variables::ForEachString> of <CollectGarbage>.
;; In: BC = a string's address; DE = where the high byte of it is
;; Keeps: DE, IX, IY
MarkString = $FCE3

.endscope

.scope Numbers

;; Makes a whole number and a power of 10 of the value, for its text.
;; Out: HL, B, C, E = as <Math::ToDecimal> gives them
ToDecimal = $FCF3

;; Does the same with an integer without a sign.
;; Keeps: D, IY
UnsignedToDecimal = $FD03

;; In: HL = the left side; C = its type
Add = $FD0C

RaiseOverflow = $FD1E

;; In: HL = the left side; C = its type
Subtract = $FD21

;; In: HL = the left side; C = its type
Multiply = $FD35

;; Compares two numbers.
;; In: HL = the left side; C = its type
;; Out: A = 1 if the left side is less, 0 if they are the same, and -1 if it is greater
;; Keeps: BC
Compare = $FD49

;; In: HL = the left side; C = its type
Divide = $FD52

;; In: HL = the left side; C = its type
;; Keeps: C, IY
DivideIntegers = $FD67

;; In: HL = the left side; C = its type
;; Keeps: IY
Modulo = $FD79

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
And = $FD87

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
Or = $FD92

;; In: HL = the left side; C = its type
;; Keeps: BC, IY
Xor = $FD9C

Not = $FDA6

;; ABS: gives a number without its sign.
;; Keeps: BC, IY
Abs = $FDB0

;; Changes the sign of the value.
;; Keeps: BC, IY
Negate = $FDB4

;; Out: A = -1, 0 or 1 for the value's sign, with zero set for 0, and minus set for a number below 0
;; Keeps: BC, DE, HL, IY
GetSign = $FDC4

TestSign = $FDCC

;; ROUND: rounds a number.
;; In: HL = the number's place; C = its type; B = the places after the point
Round = $FDD5

;; Rounds a real number to places after the point.
;; In: B = the places; HL = <Values::Value>
RoundReal = $FDF4

;; FIX: takes the fraction off a number.
;; Keeps: IY
Fix = $FE0E

;; INT: rounds a number down.
;; Keeps: IY
Int = $FE13

;; Makes a whole number of a real one.
;; In: DE = the routine of the arithmetic for it
;; Keeps: IY
ToWhole = $FE16

;; Makes the value an integer, if a whole number is small enough.
;; In: HL = the number without a sign, low byte first; C = the bytes that it needs; B = the sign in bit 7
;; Out: carry = set if it is one now
;; Keeps: BC, DE, IX, IY
TryInteger = $FE2C

;; Makes the two sides of an operator the same type.
;; In: HL = the left side's place; C = its type
;; Out: carry set, DE = the left side and HL = the right one for integers; or clear and DE and HL = their places for
;;   real numbers
;; Keeps: BC, IX, IY
Prepare = $FE3B

;; Makes two real numbers of the two sides of `/`.
;; In: HL = the left side's place; C = its type
;; Out: DE = the left side's place; HL = <Values::Value>
;; Keeps: BC, IX, IY
PrepareReals = $FE70

.endscope

.scope Values continued

;; Makes both sides of an operator real numbers. The left one is an integer that was on <Memory::Stack>.
;; Out: DE = the left side; HL = <Value>, the right one
;; Keeps: BC, IX, IY
BothToReal = $FE78

;; Makes a number of 0 to 65535 the value, as a real number.
;; In: HL = the number
;; Keeps: BC, IX, IY
SetUnsigned = $FE89

;; Makes an integer a real number, where it is.
;; In: HL = the integer's place
;; Keeps: BC, IX, IY
ToRealInPlace = $FE8C

;; Makes an integer the value, as a real number.
;; In: HL = the integer
;; Keeps: BC, IX, IY
SetReal = $FE93

;; Makes a number of 32 bits the value, as a real number.
;; In: DE, HL = the number, with the high half in DE
;; Keeps: BC, IY
SetLong = $FEA5

;; Gives the value as an integer, rounded.
;; Out: HL = the integer
;; Keeps: BC, DE, IY
GetInteger = $FEB6

;; Makes the value an integer, rounded, if it fits.
;; Out: carry = set and HL = the integer; carry = clear if it is too large
;; Keeps: BC, DE, IY
TryInteger = $FEBC

;; Makes both sides of an operator integers, rounded.
;; In: HL = the left side; C = its type; the right side is in <Value>
;; Out: DE = the left side; HL = the right one
;; Keeps: BC, IY
BothToInteger = $FEC3

;; Gives the value as an integer, rounded, if it fits.
;; Out: carry = set and HL = the integer; carry = clear if it is too large
;; Keeps: BC, DE, IY
TryValue = $FECE

;; The same for another number.
;; In: HL = the number's place; A = its type
;; Keeps: BC, DE, IY
TryNumber = $FED5

;; Gives the value as a number of -32768 to 65535.
;; Out: HL = the number
;; Keeps: C, DE, IY
GetAddress = $FEEB

RaiseOverflow = $FEFB

;; Makes the value another type.
;; In: A = the type
;; Keeps: BC, DE, HL, IY
ConvertTo = $FEFF

Convert = $FF0D

;; Makes the value a real number.
;; Out: HL = <Value>
;; Keeps: BC, IX, IY
ToReal = $FF14

;; Makes the value 0, whatever its type.
;; Keeps: A, F, BC, DE, HL, IX, IY
Clear = $FF1B

;; SGN: gives -1, 0 or 1 for a number's sign, but on the 464 also 0 for the integers 256, 512 and so on.
;; Keeps: BC, DE, IY
Sgn = $FF2A

;; Makes a byte with a sign the value.
;; In: A = the number
;; Keeps: BC, DE, IX, IY
SetSigned = $FF2D

;; Makes a byte the value.
;; In: A = the number
;; Keeps: BC, DE, IX, IY
SetByte = $FF32

;; Makes an integer the value.
;; In: A = its high byte; L = its low byte
;; Keeps: BC, DE, L, IX, IY
SetHighByte = $FF34

;; Makes an integer the value.
;; In: HL = the integer
;; Keeps: BC, DE, HL, IX, IY
SetInteger = $FF35

;; Makes the value's type an integer.
;; Keeps: BC, DE, HL, IX, IY
SetIntegerType = $FF38

;; Makes the value's type a real number.
;; Out: HL = <Value>
;; Keeps: BC, DE, IX, IY
MakeReal = $FF3E

;; Makes the value's type a real number.
;; Keeps: BC, DE, HL, IX, IY
SetRealType = $FF41

;; Out: C = the value's type; HL = <Value>
;; Keeps: A, F, B, DE, IX, IY
GetTypeAndPlace = $FF45

;; Out: A = the value's type
;; Keeps: BC, DE, HL, IX, IY
GetType = $FF4B

;; Gives the value if it is a number, and raises an error for a string.
;; Out: carry = set and HL = an integer; carry = clear and HL = <Value> for a real number
;; Keeps: BC, DE, IX, IY
GetNumber = $FF4F

;; Raises an error unless the value is a string.
;; Keeps: BC, DE, HL, IX, IY
ExpectString = $FF5E

RaiseTypeMismatch = $FF62

;; Out: zero = set for a string; A = the value's type
;; Keeps: BC, DE, HL, IX, IY
IsString = $FF66

;; Copies a number or a string's length and address to the value.
;; In: HL = its place; A = its type
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
Load = $FF6C

;; Copies a number, or a string's length and address, of the type that is set.
;; In: HL = its place
;; Out: HL = the byte after it
;; Keeps: BC, IX, IY
CopyToValue = $FF6F

;; Puts the value on <Memory::Stack>.
;; Out: C = its type
;; Keeps: B, DE, HL, IX, IY
Push = $FF74

;; Copies the value to a variable.
;; In: HL = the variable's place
;; Out: DE = the byte after it
;; Keeps: BC, IX, IY
Store = $FF83

;; Copies as many bytes as the value's type has.
;; In: HL = from where; DE = to where
;; Out: HL, DE = the bytes after them
;; Keeps: BC, IX, IY
Copy = $FF87

.endscope

.scope Helpers

;; Out: carry = set if A was a letter; A = its capital
;; Keeps: BC, DE, HL, IX, IY
IsLetter = $FF92

;; Out: carry = set if A was a letter, a digit or `.`; A = its capital
;; Keeps: BC, DE, HL, IX, IY
IsNameCharacter = $FF9C

;; Out: carry = set if A is a digit or `.`
;; Keeps: A, BC, DE, HL, IX, IY
IsNumberCharacter = $FFA0

;; Out: carry = set if A is a digit
;; Keeps: A, BC, DE, HL, IX, IY
IsDigit = $FFA4

;; Out: A = the capital, if A was a small letter
;; Keeps: BC, DE, HL, IX, IY
ToUpper = $FFAB

;; Looks for a byte in a table with routines.
;; In: A = the byte; HL = the table: the number of its entries, the routine for all other bytes, and the entries of a
;;   byte and its routine
;; Out: HL = the routine
;; Keeps: A, F, BC, DE, IX, IY
Find = $FFB4

;; Looks for a byte in a list.
;; In: A = the byte; HL = the list, which 0 ends
;; Out: carry = set if it is there; HL = the byte after it
;; Keeps: A, BC, DE, IX, IY
Contains = $FFCA

;; Compares HL with DE, without signs.
;; Out: carry = set if HL is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
CompareDe = $FFD8

;; Compares HL with BC, without signs.
;; Out: carry = set if HL is less; zero = set if they are the same
;; Keeps: BC, DE, HL, IX, IY
CompareBc = $FFDE

;; Out: BC = HL - DE
;; Keeps: A, DE, HL, IX, IY
GetDistance = $FFE4

;; Copies up to 255 bytes.
;; In: HL = from where; DE = to where; A = how many
;; Out: HL, DE = the bytes after them; BC = 0
;; Keeps: IX, IY
CopyShort = $FFEC

;; Copies bytes from the first one on.
;; In: HL = from where; DE = to where; BC = how many
;; Out: HL, DE = the bytes after them; BC = 0
;; Keeps: IX, IY
CopyIfAny = $FFEF

;; Copies bytes from the last one on.
;; In: HL = the last byte; DE = where it goes; BC = how many
;; Out: HL, DE = the bytes before them; BC = 0
;; Keeps: IX, IY
CopyDown = $FFF5

JumpToHl = $FFFB

JumpToBc = $FFFC

JumpToDe = $FFFE

.endscope

