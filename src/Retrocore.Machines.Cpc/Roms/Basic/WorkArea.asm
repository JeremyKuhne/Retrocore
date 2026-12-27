; retrocore: style=strict

;; BASIC's variables, a scope for each part. Those of BASIC 1.0 are at other places than those of BASIC 1.1.

; The places of the packs' variables.

.if MODEL = 464

;; Where <Prompt::IsAutomatic> and the variables after it are.
PROMPT_VARIABLES = $AC1C
;; Where <Streams::Output> and the variables after it are.
STREAMS_VARIABLES = $AC21
;; Where <Loops::IsNext> and the variables after it are.
LOOPS_VARIABLES = $AC26
;; Where <Events::Flags> and the variables after it are.
EVENTS_VARIABLES = $AC30
;; Where <Console::InputLine> and the variables after it are.
CONSOLE_VARIABLES = $ACA4
;; Where <Errors::Line> and the variables after it are.
ERRORS_VARIABLES = $ADA6
;; Where <Errors::ContinueStatement> and the variables after it are.
CONTINUE_VARIABLES = $ADAB
;; Where <Statements::StackAtStart> and the variables after it are.
STATEMENTS_VARIABLES = $AE32
;; Where <Memory::Top> and the variables after it are.
MEMORY_VARIABLES = $AE7B
;; Where <Memory::Stack> and the variables after it are.
STACK_VARIABLES = $AE8B
;; Where <Values::Type> and the variables after it are.
VALUES_VARIABLES = $B0C1
;; Where <Sounds::Channels> and the variables after it are.
SOUNDS_VARIABLES = $ADB2
;; Where <Functions::Exponent> and the variables after it are.
FUNCTIONS_VARIABLES = $ADCB
;; Where <Variables::Lists> and the variables after it are.
VARIABLES_VARIABLES = $ADD0
;; Where <Input::Separator> and the variables after it are.
INPUT_VARIABLES = $AE2D
;; Where <Data::Line> and the variables after it are.
DATA_VARIABLES = $AE2E
;; Where <Buffers::Flags> and the variables after it are.
BUFFERS_VARIABLES = $B091
;; Where <Strings::Distance> and the variables after it are.
STRINGS_VARIABLES = $B098
;; Where <Tokenizer::State> and the variables after it are.
TOKENIZER_VARIABLES = $AE39
;; Where <Program::HasAddresses> and the variables after it are.
PROGRAM_VARIABLES = $AE3A
;; Where <Loading::Address> and the variables after it are.
LOADING_VARIABLES = $AE3F
;; Where <Reading::Digits> and the variables after it are.
READING_VARIABLES = $AE46
;; Where <Formatting::TextEnd> and the variables after it are.
FORMATTING_VARIABLES = $AE68
;; Where <Formatting::Places> and the variables after it are.
FORMAT_VARIABLES = $AE6E
;; Where <Access::Address> and the variables after it are.
ACCESS_VARIABLES = $AE72
;; Where <Print::ZoneWidth> and the variables after it are.
PRINT_VARIABLES = $AE79

.else

;; Where <Prompt::IsAutomatic> and the variables after it are.
PROMPT_VARIABLES = $AC01
;; Where <Streams::Output> and the variables after it are.
STREAMS_VARIABLES = $AC06
;; Where <Loops::IsNext> and the variables after it are.
LOOPS_VARIABLES = $AC0C
;; Where <Events::Flags> and the variables after it are.
EVENTS_VARIABLES = $AC16
;; Where <Console::InputLine> and the variables after it are.
CONSOLE_VARIABLES = $AC8A
;; Where <Errors::Line> and the variables after it are.
ERRORS_VARIABLES = $AD8C
;; Where <Errors::ContinueStatement> and the variables after it are.
CONTINUE_VARIABLES = $AD92
;; Where <Statements::StackAtStart> and the variables after it are.
STATEMENTS_VARIABLES = $AE19
;; Where <Memory::Top> and the variables after it are.
MEMORY_VARIABLES = $AE5E
;; Where <Memory::Stack> and the variables after it are.
STACK_VARIABLES = $AE6F
;; Where <Values::Type> and the variables after it are.
VALUES_VARIABLES = $B09F
;; Where <Sounds::Channels> and the variables after it are.
SOUNDS_VARIABLES = $AD99
;; Where <Functions::Exponent> and the variables after it are.
FUNCTIONS_VARIABLES = $ADB2
;; Where <Variables::Lists> and the variables after it are.
VARIABLES_VARIABLES = $ADB7
;; Where <Input::Separator> and the variables after it are.
INPUT_VARIABLES = $AE14
;; Where <Data::Line> and the variables after it are.
DATA_VARIABLES = $AE15
;; Where <Buffers::Flags> and the variables after it are.
BUFFERS_VARIABLES = $B075
;; Where <Strings::Distance> and the variables after it are.
STRINGS_VARIABLES = $B07A
;; Where <Tokenizer::State> and the variables after it are.
TOKENIZER_VARIABLES = $AE20
;; Where <Program::HasAddresses> and the variables after it are.
PROGRAM_VARIABLES = $AE21
;; Where <Loading::Address> and the variables after it are.
LOADING_VARIABLES = $AE26
;; Where <Reading::Digits> and the variables after it are.
READING_VARIABLES = $AE2D
;; Where <Formatting::TextEnd> and the variables after it are.
FORMATTING_VARIABLES = $AE50
;; Where <Formatting::Places> and the variables after it are.
FORMAT_VARIABLES = $AE52
;; Where <Access::Address> and the variables after it are.
ACCESS_VARIABLES = $AE55
;; Where <Print::ZoneWidth> and the variables after it are.
PRINT_VARIABLES = $AE5C

.endif

.if MODEL = 664

.elseif MODEL = 6128

.endif

;; The prompt: AUTO.
.scope Prompt

;; 0 to keep all spaces in a program's lines; anything else, which a program can poke, makes the tokenizer leave them
;; out.
PackSpaces = $AC00
;; Not 0 while AUTO gives the line numbers.
IsAutomatic = PROMPT_VARIABLES
;; AUTO's next line number.
AutomaticLine = PROMPT_VARIABLES+1
;; The distance of AUTO's line numbers.
AutomaticStep = PROMPT_VARIABLES+3

.endscope

;; The streams, and where the printer and the screen are in their lines.
.scope Streams

;; The stream for output: 0 to 7 for a window, 8 for the printer and 9 for the file.
Output = STREAMS_VARIABLES
;; The stream for input: 0 to 7 for a window and 9 for the file.
Input = STREAMS_VARIABLES+1
;; The printer's column, from 1.
PrinterColumn = STREAMS_VARIABLES+2
;; The characters in a line of the printer, from WIDTH; 255 for no limit.
PrinterWidth = STREAMS_VARIABLES+3
;; The column in the output file, from 1.
FileColumn = STREAMS_VARIABLES+4
.if MODEL != 464

;; Not 0 if ESC only pauses at first and breaks at the second; 0 after ON BREAK CONT, which makes ESC do nothing.
BreakPauses = $AC0B

.endif

.endscope

;; FOR and WHILE.
.scope Loops

;; Not 0 if the loop's variable takes its step before the comparison with the end; 0 at FOR.
IsNext = LOOPS_VARIABLES
;; FOR's first value.
Start = LOOPS_VARIABLES+1
;; What follows FOR's NEXT, or its variable in NEXT's list. Its address tells the loops apart.
NextText = LOOPS_VARIABLES+6
;; The line of the WEND.
WendLine = LOOPS_VARIABLES+8

.endscope

;; ON BREAK, ON SQ, AFTER and EVERY.
.scope Events

;; What happened while events ran: the bits are <EventFlag::NOT_DONE> and those after it.
Flags = EVENTS_VARIABLES
;; ON BREAK's <EventReturn>.
Break = EVENTS_VARIABLES+1
;; The statement that ESC broke, where RETURN goes back.
BreakStatement = EVENTS_VARIABLES+2
;; Where ON BREAK GOSUB goes; 0 for nowhere.
BreakRoutine = EVENTS_VARIABLES+4
;; The fifth byte of the firmware's block for the break event.
BreakBlock = EVENTS_VARIABLES+6
;; The three channels' event blocks for ON SQ, each the firmware's event block and an <EventReturn>.
SoundBlocks = EVENTS_VARIABLES+8
;; The four timers' blocks for AFTER and EVERY, each the firmware's ticker block, its event block and an
;; <EventReturn>.
TimerBlocks = EVENTS_VARIABLES+$2C

.endscope

;; The line that was typed.
.scope Console

;; The line from the keyboard or from a file, with a 0 after it.
InputLine = CONSOLE_VARIABLES

.endscope

;; The last error, CONT and ON ERROR GOTO.
.scope Errors

;; The line of the last error, for ERL; 0 for none.
Line = ERRORS_VARIABLES
;; The statement of the last error, for RESUME.
Statement = ERRORS_VARIABLES+2
;; The last error, for ERR.
Number = ERRORS_VARIABLES+4
.if MODEL != 464

;; The number that the disk ROM gave for the last error, for DERR.
FileError = $AD91

.endif

;; Where CONT goes on; 0 if it can't.
ContinueStatement = CONTINUE_VARIABLES
;; The line that CONT goes on in.
ContinueLine = CONTINUE_VARIABLES+2
;; Where ON ERROR GOTO goes; 0 for nowhere.
Handler = CONTINUE_VARIABLES+4
;; Not 0 while the program handles an error, until RESUME.
IsHandling = CONTINUE_VARIABLES+6

.endscope

;; The statement that runs.
.scope Statements

;; <Memory::StackPointer> as an error sets it.
StackAtStart = STATEMENTS_VARIABLES
;; The byte before the statement that runs: the 1 between statements, the high byte of the line's number, or for the
;; first one of a direct command the byte before <Memory::Bottom>.
Current = STATEMENTS_VARIABLES+2
;; Where the line that runs has its number; 0 for the direct mode.
Line = STATEMENTS_VARIABLES+4
;; Not 0 after TRON.
IsTracing = STATEMENTS_VARIABLES+6

.endscope

;; Where everything is in the memory.
.scope Memory

;; HIMEM: the last byte that BASIC uses.
Top = MEMORY_VARIABLES
;; The highest that <Top> can be: as the firmware gave it, but on the 464 less the buffers and characters.
TopAtStart = MEMORY_VARIABLES+2
;; The first byte that BASIC uses. <Tokenizer> makes tokens there.
Bottom = MEMORY_VARIABLES+4
;; The byte before the program, which is 0.
BeforeProgram = MEMORY_VARIABLES+6
;; The byte after the program.
ProgramEnd = MEMORY_VARIABLES+8
;; The first byte of the variables and the DEF FNs.
Variables = MEMORY_VARIABLES+$0A
;; The first byte of the arrays.
Arrays = MEMORY_VARIABLES+$0C
;; The first byte that is free above the arrays.
ArraysEnd = MEMORY_VARIABLES+$0E
.if MODEL != 464

;; Not 0 while the variables are at the top of the memory, below the strings, to make room for the program to grow.
IsVariablesAtTop = $AE6E

.endif

;; BASIC's stack: values of expressions, and the frames of FOR, WHILE and GOSUB. It grows upwards, and each frame has
;; its size at its end.
Stack = STACK_VARIABLES
;; The first free byte of <Stack>.
StackPointer = STACK_VARIABLES+$200
;; The byte below the lowest string and, on the 664 and 6128, the two bytes with its length.
Strings = STACK_VARIABLES+$202
;; The byte at the top of the strings.
StringsTop = STACK_VARIABLES+$204

.endscope

;; The number or string that was worked out last.
.scope Values

;; The type of <Value>: <Type::INTEGER>, <Type::STRING> or <Type::REAL>, which are also the sizes of values.
Type = VALUES_VARIABLES
;; The value: an integer, a real number, or where a string's length and address are.
Value = VALUES_VARIABLES+1

.endscope

;; What SOUND, ENV and ENT give to the firmware.
.scope Sounds

;; SOUND's channels; the 9 bytes from here on are the firmware's sound block.
Channels = SOUNDS_VARIABLES
;; SOUND's volume envelope.
VolumeEnvelope = SOUNDS_VARIABLES+1
;; SOUND's tone envelope.
ToneEnvelope = SOUNDS_VARIABLES+2
;; SOUND's period.
Period = SOUNDS_VARIABLES+3
;; SOUND's noise period.
Noise = SOUNDS_VARIABLES+5
;; SOUND's volume.
Volume = SOUNDS_VARIABLES+6
;; SOUND's duration.
Duration = SOUNDS_VARIABLES+7
;; What ENV and ENT give to the firmware: how many sections there are, and three bytes for each.
Envelope = SOUNDS_VARIABLES+9

.endscope

;; The functions' work space.
.scope Functions

;; The right side of `^`.
Exponent = FUNCTIONS_VARIABLES

.endscope

;; The lists of variables, and the calls of DEF FNs.
.scope Variables

;; The heads of the lists of variables, one for each first letter: a list goes on by offsets from the byte before
;; <Memory::Variables>, and 0 ends it.
Lists = VARIABLES_VARIABLES
;; The head of the list of DEF FNs.
FunctionList = VARIABLES_VARIABLES+$34
;; The heads of the lists of arrays: real numbers, integers and strings. Their offsets are from the byte before
;; <Memory::Arrays>.
ArrayLists = VARIABLES_VARIABLES+$36
;; The types of the names without a suffix, for each first letter.
DefaultTypes = VARIABLES_VARIABLES+$3C
;; Not 0 if the program gives the sizes of a new array, by DIM.
HasSizes = VARIABLES_VARIABLES+$56
;; Where the name is that is being looked for.
Name = VARIABLES_VARIABLES+$57
;; The <FunctionCall> that is being made; 0 for none.
NewCall = VARIABLES_VARIABLES+$59
;; The <FunctionCall> whose parameters are in use; 0 for none.
CurrentCall = VARIABLES_VARIABLES+$5B

.endscope

;; INPUT and LINE INPUT.
.scope Input

;; What follows INPUT: with a `;` the line that is typed doesn't end with a new line on the screen.
Separator = INPUT_VARIABLES

.endscope

;; READ and DATA.
.scope Data

;; The line that READ has come to.
Line = DATA_VARIABLES
;; Where READ goes on: at a comma, or before the next statement.
Next = DATA_VARIABLES+2

.endscope

;; The buffers of the files: 4K above HIMEM, which goes down for them.
.scope Buffers

;; Which files use the buffers: <USES_INPUT> and <USES_OUTPUT>, with <IS_ALLOCATED>; 0 if there are none.
Flags = BUFFERS_VARIABLES
;; Where the buffers are: 2K for the input and then 2K for the output. On the 464 it is the byte before them.
Place = BUFFERS_VARIABLES+1
;; What <Memory::Top> will be when the buffers go away, and one more; on the 464 <Memory::TopAtStart>, and no more.
TopWithout = BUFFERS_VARIABLES+3

.endscope

;; The strings of expressions.
.scope Strings

;; How far the strings move when <Memory::Top> changes.
Distance = STRINGS_VARIABLES
;; The first free place in <Temporaries>.
NextTemporary = STRINGS_VARIABLES+2
;; The lengths and addresses of ten strings that an expression has made, or that wait for an operator.
Temporaries = STRINGS_VARIABLES+4
;; The length of the string that is being made.
NewLength = STRINGS_VARIABLES+$22
;; The address of the string that is being made.
NewAddress = STRINGS_VARIABLES+$23
.if MODEL = 464

;; Where the string with the highest address so far has its address; 0 for none.
LastFound = $B0BD

;; That string's address.
LastAddress = $B0BF

;; What <Memory::TopAtStart> will be when the program's own characters go away.
TopWithoutCharacters = $B096

.endif

.endscope

;; Three bytes for each of BASIC 1.0's hooks: a RET, which a program can replace with a jump.
.scope Hooks

.if MODEL = 464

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

.endif

.endscope

;; Making tokens.
.scope Tokenizer

;; What digits mean: 0 for a number, 1 for the number of a line, and $FF for a part of a name.
State = TOKENIZER_VARIABLES

.endscope

;; The program's lines.
.scope Program

;; Not 0 if addresses of lines are in the program in place of numbers.
HasAddresses = PROGRAM_VARIABLES
;; The first line that is to be deleted.
LinesToDelete = PROGRAM_VARIABLES+1
;; How many bytes are to be deleted.
SizeToDelete = PROGRAM_VARIABLES+3

.endscope

;; The file that is being loaded.
.scope Loading

;; Where a binary file goes.
Address = LOADING_VARIABLES
;; Tells CHAIN MERGE from CHAIN: on the 464 it is $FF for CHAIN MERGE and 0 for CHAIN, and on the 664 and 6128 it is 0
;; for CHAIN MERGE.
ChainKind = LOADING_VARIABLES+2
;; The type of the file that is being loaded.
FileType = LOADING_VARIABLES+3
;; The length of the file that is being loaded.
Length = LOADING_VARIABLES+4
;; Not 0 if the program was saved with P: then only RUN and CHAIN can be used with it.
IsProtected = LOADING_VARIABLES+6

.endscope

;; Numbers that are being read.
.scope Reading

;; The digits of a number that is being read, with $FF after them, or two in a byte of one that becomes text.
Digits = READING_VARIABLES
;; The number of these digits, low byte first.
Binary = READING_VARIABLES+$0D

.endscope

;; Numbers that become text.
.scope Formatting

.if MODEL != 464

;; The four characters of an exponent.
ExponentText = $AE4C

.endif

;; The end of a number's text, which grows down from here: a sign can be there, and a 0.
TextEnd = FORMATTING_VARIABLES
;; The places after the point, with the point.
Places = FORMAT_VARIABLES
;; The places before the point.
Width = FORMAT_VARIABLES+1
.if MODEL != 464

;; The sign of the currency.
Currency = $AE54

.endif

.if MODEL = 464

;; Where the number's text ends.
End = $AE70

.endif

.endscope

;; CALL and the commands after `|`.
.scope Access

;; What <CallFar> calls, and the next byte.
Address = ACCESS_VARIABLES
;; The ROM of the routine that <CallFar> calls.
Rom = ACCESS_VARIABLES+2
;; The text after the call.
Text = ACCESS_VARIABLES+3
;; The stack pointer before the parameters.
Stack = ACCESS_VARIABLES+5

.endscope

;; PRINT.
.scope Print

;; How wide PRINT's zones are.
ZoneWidth = PRINT_VARIABLES
;; Not 0 if USING has no more values.
IsDone = PRINT_VARIABLES+1

.endscope
