; retrocore: style=strict
;
; TI-99/4A and TI-99/4 console GROMs 1 and 2: TI BASIC
;
;; TI BASIC in GPL: the console's second GROM, G$2000-$37FF, and its third, G$4000-$57FF. The first has the
;; commands, the line editor, the change of a line to tokens and back, the scan of a program before it runs, and
;; the subprograms of CALL. The second has the files, PRINT, INPUT and READ, the start of a program, and most of the
;; statements and functions.
;;
;; The parts that have to be fast are in [the console ROM](Ti99Console.asm), which `EXEC` starts: it runs the lines,
;; and evaluates expressions, for GPL with `PARSE`. What it doesn't do itself it asks of <DoService>, or calls by
;; <GplTable>; `CONT` and `RTNB` go back to it.
;;
;; A program is in VDP RAM, from its end down: at <MemoryTop> the lines' texts, each with its length before it and 0 at
;; its end, and below them the line number table, four bytes a line, the last line first: the number, and the text's
;; address. Below that are the symbols, the files and then the strings. The value stack grows up from
;; <ValueStackStart>. A program in a cartridge's GROM has its texts and its line number table there.
;;
;; An operand `*GplStatus` is the byte at the data stack's top, which goes from the stack.
;;
;; The screen has the characters $60 higher than their codes, <SCREEN_OFFSET>, so that their patterns are out of the
;; way of VDP RAM's other uses.
;;
;; No document of TI's describes these GROMs' insides, so that the names are our own, from what the code does, but for
;; those of the scratchpad's bytes which the GPL Programmer's Guide and the Editor/Assembler manual give.
;;
;; <TI99_4> 1 gives the GROMs of the TI-99/4 of 1979. It has no small letters and no keys that repeat, and its
;; [Equation Calculator](Ti994Calculator.asm) uses the line editor, the change to tokens, the scan and the scrolling.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to each console's GROMs.

.cpu GPL

.ifndef TI99_4
;; 1 assembles the TI-99/4's GROMs 1 and 2, 0 (the default) the TI-99/4A's.
TI99_4 = 0
.endif
.assert (TI99_4 = 0) | (TI99_4 = 1), "TI99_4 is 0 or 1."

.org $2000

; FMT's instructions, which the interpreter reads after the opcode until fend. A count is 1 to 32, for hstr 1 to 27.
;; A character repeated to the right.
.macro hcha count, character
    .byte $40 + (count) - 1, character
.endmacro

;; Moves to the right, and at the end of a row to the next.
.macro hmov count
    .byte $80 + (count) - 1
.endmacro

;; Characters from the scratchpad, to the right.
.macro hstr count, address
    .byte $E0 + (count) - 1, address
.endmacro

;; Ends a loop, which goes back to its first instruction, or without one the FMT.
.macro fend start
    .byte $FB
    .ifnblank start
        .dbyt start
    .endif
.endmacro

.macro row number
    .byte $FE, number
.endmacro

.macro col number
    .byte $FF, number
.endmacro

;; Text as the screen has it.
.macro screentext text
    .repeat .strlen(text), index
        .byte .strat(text, index) + SCREEN_OFFSET
    .endrepeat
.endmacro

;; Text for the screen, after its length.
.macro messagetext text
    .byte .strlen(text)
    screentext text
.endmacro

;; The same in FMT, to the right.
.macro hscreen text
    .byte .strlen(text) - 1
    screentext text
.endmacro

; The scratchpad, from $8300. What isn't here is used by one routine and another for different things.
Scratchpad = $00

;; How many bytes a string needs, in a word.
StringSize = $0C

;; The strings' first address, the highest: they grow down.
StringTop = $18

;; The strings' next free address, where the value stack has to end.
ValueStackLimit = $1A

;; The last string that was made.
NewString = $1C

;; The place on the screen that is read or written.
ScreenPlace = $20

;; What the console ROM wants of <DoService>: an ERROR_ or a REQUEST_ value.
BasicError = $22
BasicRequest = BasicError + 1

;; <ValueStack> when it is empty.
ValueStackBase = $24

;; The address of <DoService> for the console ROM.
BasicServices = $26

;; The address of <GplTable> for the console ROM.
GplRoutines = $28

;; The line's end on the screen, or in a file's record for <CrunchData>.
InputEnd = $2A

;; The place in a file's record, in the second byte.
RecordPlace = InputEnd

;; The program's next byte.
ProgramPointer = $2C

;; The line's address in the line number table.
LinePointer = $2E

;; The line number table's start, whose last entry is the program's first line.
FirstLine = $30

;; The line number table's last byte. The two are the same without a program.
LastLine = $32

;; The next DATA item, or $FF in the first byte when there are no more.
DataPointer = $34

;; The DATA line's address in the line number table.
DataLine = $36

;; The place in <CrunchBuffer> of the last token.
CrunchPlace = $38

;; The first of the open files, or 0.
FirstFile = $3C

;; The first of the symbols, or 0.
SymbolTable = $3E

;; The address below the last symbol or file.
FreeEnd = $40

;; The program's token, or the character that is crunched.
CurrentToken = $42

;; The arrays' first subscript, 0 or 1.
OptionBase = $43

;; 0 for a statement that was typed, otherwise a program runs. Also a line's number, in a word, while it is edited.
ProgramRuns = $44

; The line number that NUMBER shows next, and its step.
NextNumber = $46
NumberStep = $48

;; The floating-point accumulator, where values are.
;;
;; Also: FAC (TIEA81, TIGPL)
Fac = $4A

;; <TYPE_STRING> for a string. A number has its second digit in base 100 here, which is less.
ValueType = Fac + 2

;; A string's address in VDP RAM, and its length, in a word.
StringAddress = Fac + 4
StringLength = Fac + 6

;; An error's number in floating point.
FloatError = Fac + 10

;; A name's length for the console ROM's search.
NameLength = Fac + 15

;; Where <ConvertNumber> leaves its text in the scratchpad, and the text's length.
TextAddress = Fac + 11
TextLength = Fac + 12

;; The name of a device or a subprogram, for <CallDevice>.
NamePointer = Fac + 12

;; The other floating-point number.
;;
;; Also: ARG (TIEA81, TIGPL)
Arg = $5C

;; Where <CopyString> finds the string.
StringSource = $66

;; The value stack's top, in VDP RAM.
;;
;; Also: VSPTR (TIEA81, TIGPL)
ValueStack = $6E

;; The last address of VDP RAM.
MemoryTop = $70
DataStack = $72
SubroutineStack = $73
KeyboardNumber = $74
KeyCode = $75
JoystickY = $76
JoystickX = $77

;; The address of a message in GROM.
MessageAddress = $76
RandomByte = $78
VdpTimer = $79

;; Also: STATUS (TIEA81, TIGPL)
GplStatus = $7C
CharacterBuffer = $7D

;; Also: YPT (TIGPL)
ScreenRow = $7E

;; Also: XPT (TIGPL)
ScreenColumn = $7F

.if TI99_4
;; Not 0 while the [Equation Calculator](Ti994Calculator.asm) runs: its work area is the screen's last six rows.
CalculatorRuns = $82
.else
;; Not 0 for <CrunchUnquoted> to make small letters capitals, as in the name after CALL.
MakesCapitals = $82
.endif

;; The FLAG_ bits.
BasicFlags = $88

;; Not 0 when the program is in GROM.
GromFlag = $89

;; The data stack before an array's subscripts.
SUBSCRIPTS = $B7
RandomSeed = $C0
SoundTimer = $CE

;; The sound chip's port.
SoundPort = $100

;; <SubroutineStack> without an address on it.
EMPTY_STACK = $88

;; <RandomSeed> when a program starts.
RANDOM_START = $3567

; VDP RAM.
SCREEN_COLUMNS = 32

;; The screen's last row, where lines are typed.
InputRow = 23 * SCREEN_COLUMNS
InputRowEnd = InputRow + SCREEN_COLUMNS - 2
ColorTable = $0300

;; The patterns of the characters as the screen has them, from code 0. Those before the space aren't there.
CharacterPatterns = $0300

;; A line as tokens.
CrunchBuffer = $0320
CrunchBufferEnd = $03BE

;; Where a part of the scratchpad is kept.
SavedScratchpad = $03C0

;; The string of CHR$, of one character.
OneCharacter = $03DD

;; The first of the symbols, without that of a function's parameter.
ProgramSymbols = $03E0

;; The list of the tones that SOUND plays.
SoundList = $03E2

;; For CONTINUE, the line's address in the line number table, or 0.
ContinuePlace = $03EC
CursorPattern = $03F0

;; The first address of the value stack, until CALL CHAR needs patterns there.
.if TI99_4
ValueStackStart = $05F8
.else
ValueStackStart = $06F8
.endif

;; A file for the commands on programs.
ProgramFile = ValueStackStart + 8
ListFile = ValueStackStart + 16

;; What the screen's characters have more than their codes.
SCREEN_OFFSET = $60
BLANK = ' ' + SCREEN_OFFSET
CURSOR = $7E

;; The character at the ends of the screen's rows, which isn't part of a line.
EDGE = $7F

; The keys that edit a line.
KEY_DELETE = $03
KEY_CLEAR = $02
KEY_INSERT = $04
KEY_ERASE = $07
KEY_LEFT = $08
KEY_RIGHT = $09
KEY_DOWN = $0A
KEY_UP = $0B
KEY_ENTER = $0D
NO_KEY = $FF

; <BasicFlags>' bits.
;; NUMBER gives the lines' numbers.
FLAG_NUMBER = $01

;; The parameter of a function has a symbol.
FLAG_PARAMETER = $08
FLAG_TRACE = $10

;; Commands are read: no program and no statement runs.
FLAG_COMMAND = $20

;; A program is scanned.
FLAG_SCAN = $80

;; In <ValueType>, a string. A FOR's place on the value stack has <LOOP_MARK>, and a function's parameter
;; <PARAMETER_MARK>.
TYPE_STRING = $65
LOOP_MARK = $67
PARAMETER_MARK = $68

;; The largest <ValueType> of a number.
LAST_NUMBER = $63

;; For a string's address when it belongs to no variable.
TEMPORARY_STRING = $001C

;; How far the subroutine stack may be filled for another expression.
STACK_LIMIT = $B0

; A symbol's bytes: the flags, the length of its name, the next symbol, the name's address, and the value.
SYMBOL_LENGTH = 1
SYMBOL_LINK = 2
SYMBOL_NAME = 4
SYMBOL_VALUE = 6

; A symbol's flags, over its count of subscripts.
SYMBOL_STRING = $80
SYMBOL_FUNCTION = $40
SUBSCRIPT_COUNT = $07

; An open file's bytes: the next one's address, its number, how far its record is used, and the peripheral access
; block (PAB).
FILE_NUMBER = 2
FILE_USED = 3
FILE_OPERATION = 4
FILE_FLAGS = 5
FILE_BUFFER = 6
FILE_LENGTH = 8
FILE_COUNT = 9
FILE_RECORD = 10
FILE_OFFSET = 12
FILE_NAME_LENGTH = 13
FILE_NAME = 14

; The PAB's flags. Without a mode's bits, UPDATE.
PAB_RELATIVE = $01
PAB_OUTPUT = $02
PAB_INPUT = $04
PAB_APPEND = $06
PAB_INTERNAL = $08
PAB_VARIABLE = $10
PAB_ERROR = $E0

; The PAB's operations.
PAB_CLOSE = 1
PAB_READ = 2
PAB_WRITE = 3
PAB_RESTORE = 4
PAB_LOAD = 5
PAB_SAVE = 6
PAB_DELETE = 7
PAB_STATUS = 9

; What an OPEN has already said of its file.
GIVEN_MODE = $01
GIVEN_TYPE = $02
GIVEN_PERMANENT = $04
GIVEN_ORDER = $08
GIVEN_LENGTH = $10

; What the scan of a program knows, in <ScanProgram>'s `$16`.
;; A statement that was typed.
SCAN_COMMAND = $01

;; There was an array, after which OPTION BASE can't be.
SCAN_ARRAY = $02

;; The name that DEF gives.
SCAN_FUNCTION = $04
SCAN_STRING = $10

;; The name is used, and not declared by DIM.
SCAN_USE = $80

; EOF's status of a file.
EOF_REACHED = $01
EOF_FULL = $02

; A saved program's header, after the exclusive or of the first two.
PROGRAM_LAST_LINE = 2
PROGRAM_FIRST_LINE = 4
PROGRAM_MEMORY_TOP = 6

;; PRINT's columns between two commas.
PRINT_ZONE = 14

; XML's routines in the console ROM.
FLOAT_DIVIDE = $09
FLOAT_COMPARE = $0A
TO_NUMBER = $10
TO_INTEGER = $12
READ_NAME = $13
FIND_VALUE = $14
ASSIGN_VALUE = $15
FIND_SYMBOL = $16
PUSH_VALUE = $17
POP_VALUE = $18
GET_TOKEN = $1B

; The entries of <Ti99Monitor.asm>'s GROM which this one uses.
CallDevice = $0010
EndSubprogram = $0012
ConvertNumber = $0014
LoadSmallCapitals = $0018
GreatestInteger = $0022
Involution = $0024
SquareRoot = $0026
Exponential = $0028
Logarithm = $002A
Cosine = $002C
Sine = $002E
Tangent = $0030
Arctangent = $0032
AcceptTone = $0034
BadTone = $0036
.if TI99_4
EquationCalculator = $1158
.else
LoadLowerCase = $004A
.endif

;; <CallDevice>'s list of the subprograms.
LIST_SUBPROGRAMS = 10
LIST_DEVICES = 8

; The commands, which only a typed line can start with.
COMMAND_RUN = 0
COMMAND_NEW = 1
COMMAND_CON = 2
COMMAND_CONTINUE = 2
COMMAND_LIST = 3
COMMAND_BYE = 4
COMMAND_NUM = 5
COMMAND_NUMBER = 5
COMMAND_OLD = 6
COMMAND_RES = 7
COMMAND_RESEQUENCE = 7
COMMAND_SAVE = 8
COMMAND_EDIT = 9

; The tokens.
TOKEN_ELSE = $81
TOKEN_IF = $84
TOKEN_GO = $85
TOKEN_GOTO = $86
TOKEN_GOSUB = $87
TOKEN_RETURN = $88
TOKEN_DEF = $89
TOKEN_DIM = $8A
TOKEN_END = $8B
TOKEN_FOR = $8C
TOKEN_LET = $8D
TOKEN_BREAK = $8E
TOKEN_UNBREAK = $8F
TOKEN_TRACE = $90
TOKEN_UNTRACE = $91
TOKEN_INPUT = $92
TOKEN_DATA = $93
TOKEN_RESTORE = $94
TOKEN_RANDOMIZE = $95
TOKEN_NEXT = $96
TOKEN_READ = $97
TOKEN_STOP = $98
TOKEN_DELETE = $99
TOKEN_REM = $9A
TOKEN_ON = $9B
TOKEN_PRINT = $9C
TOKEN_CALL = $9D
TOKEN_OPTION = $9E
TOKEN_OPEN = $9F
TOKEN_CLOSE = $A0
TOKEN_SUB = $A1
TOKEN_DISPLAY = $A2
TOKEN_THEN = $B0
TOKEN_TO = $B1
TOKEN_STEP = $B2
TOKEN_COMMA = $B3
TOKEN_SEMICOLON = $B4
TOKEN_COLON = $B5
TOKEN_RIGHT_PARENTHESIS = $B6
TOKEN_LEFT_PARENTHESIS = $B7
TOKEN_CONCATENATE = $B8
TOKEN_EQUAL = $BE
TOKEN_LESS = $BF
TOKEN_GREATER = $C0
TOKEN_ADD = $C1
TOKEN_SUBTRACT = $C2
TOKEN_MULTIPLY = $C3
TOKEN_DIVIDE = $C4
TOKEN_POWER = $C5

;; A string in quotes: the length and the characters follow.
TOKEN_QUOTED = $C7

;; A number, or a string without quotes, in the same way.
TOKEN_UNQUOTED = $C8

;; A line's number, in a word.
TOKEN_LINE_NUMBER = $C9

TOKEN_EOF = $CA
TOKEN_ABS = $CB
TOKEN_ATN = $CC
TOKEN_COS = $CD
TOKEN_EXP = $CE
TOKEN_INT = $CF
TOKEN_LOG = $D0
TOKEN_SGN = $D1
TOKEN_SIN = $D2
TOKEN_SQR = $D3
TOKEN_TAN = $D4
TOKEN_LEN = $D5
TOKEN_CHR_STRING = $D6
TOKEN_RND = $D7
TOKEN_SEG_STRING = $D8
TOKEN_POS = $D9
TOKEN_VAL = $DA
TOKEN_STR_STRING = $DB
TOKEN_ASC = $DC
TOKEN_REC = $DE
TOKEN_BASE = $F1
TOKEN_VARIABLE = $F3
TOKEN_RELATIVE = $F4
TOKEN_INTERNAL = $F5
TOKEN_SEQUENTIAL = $F6
TOKEN_OUTPUT = $F7
TOKEN_UPDATE = $F8
TOKEN_APPEND = $F9
TOKEN_FIXED = $FA
TOKEN_PERMANENT = $FB
TOKEN_TAB = $FC
TOKEN_FILE = $FD

;; Ends a list of words.
END_OF_WORDS = $FF

;; The mark, and the version. Then come the addresses of a header's lists: for this one the programs, and the
;; subprograms.
Grom1Header:
    .byte $AA                               ; the mark
.if TI99_4
    .byte 1                                 ; the version
    .byte 2, 0                              ; the count of programs
.else
    .byte 2                                 ; the version
    .byte 1, 0                              ; the count of programs
.endif
    .dbyt 0                                 ; at power on
    .dbyt ProgramItem                       ; programs
    .dbyt 0                                 ; devices
    .dbyt SubprogramItems                   ; subprograms
    .dbyt 0                                 ; interrupts
    .dbyt 0

;; The routines' entries, at fixed addresses.
.proc BasicEntries
    ;; <StartGromProgram>.
    StartGrom:
    BR StartGromProgram

    ;; <ReadCommands>.
    CommandLoop:
    BR ReadCommands

    ;; <CrunchData>.
    CrunchValues:
    BR CrunchData

    ;; <IncorrectStatement>.
    Incorrect:
    BR IncorrectStatement

    ;; <LineError>.
    NextLine:
    BR LineError

    ;; <CommandNew::Clear>: the program stays.
    ForgetAndRead:
    BR CommandNew::Clear

    ;; <LoadScreen::LoadPatterns>.
    Screen:
    BR LoadScreen::LoadPatterns

    ;; <MoveUpwards>.
    MoveUp:
    BR MoveUpwards::Move

    ;; <StartToken>.
    NewToken:
    BR StartToken
.endproc

TextWarning:
    screentext "* WARNING:"

MessageIncorrectStatement:
    messagetext "INCORRECT STATEMENT"

MessageBadName:
    messagetext "BAD NAME"

MessageMemoryFull:
    messagetext "MEMORY FULL"

MessageCantContinue:
    messagetext "CAN'T CONTINUE"

MessageBadValue:
    messagetext "BAD VALUE"

MessageNumberTooBig:
    messagetext "NUMBER TOO BIG"

MessageStringNumberMismatch:
    messagetext "STRING-NUMBER MISMATCH"

MessageBadArgument:
    messagetext "BAD ARGUMENT"

MessageBadSubscript:
    messagetext "BAD SUBSCRIPT"

MessageNameConflict:
    messagetext "NAME CONFLICT"

MessageCantDoThat:
    messagetext "CAN'T DO THAT"

TextReady:
    screentext "TI BASIC READY"

MessageBadLineNumber:
    messagetext "BAD LINE NUMBER"

TextBreakpoint:
    screentext "* BREAKPOINT AT "

MessageForNextError:
    messagetext "FOR-NEXT ERROR"

TextTryAgain:
    screentext "TRY AGAIN: "

MessageIoError:
    messagetext "I/O ERROR"

MessageFileError:
    messagetext "FILE ERROR"

MessageInputError:
    messagetext "INPUT ERROR"

MessageDataError:
    messagetext "DATA ERROR"

MessageLineTooLong:
    messagetext "LINE TOO LONG"

.if TI99_4
;; <CrunchLine>, for the Equation Calculator.
.proc CrunchCalculatorLine
    BR CrunchLine
.endproc

;; The items for the console's menu.
ProgramItem:
    .dbyt BasicItem                         ; the next item
    .dbyt EquationCalculator               ; the start
    .byte .strlen("EQUATION CALCULATOR"), "EQUATION CALCULATOR"

BasicItem:
    .dbyt 0                                 ; no other item
    .dbyt CommandNew                        ; the start
    .byte .strlen("TI BASIC         "), "TI BASIC         "
.else
;; The item for the console's menu.
ProgramItem:
    .dbyt 0                                 ; no other item
    .dbyt CommandNew                        ; the start
    .byte .strlen("TI BASIC"), "TI BASIC"

;; <ClearVariables>, for the other GROM.
.proc ForgetVariables
    BR ClearVariables
.endproc
.endif

;; The patterns of <CURSOR> and <EDGE>.
CursorPatterns:
.if TI99_4
    .byte $7E, $42, $42, $42, $42, $42, $42, $7E
.else
    .byte $00, $7C, $7C, $7C, $7C, $7C, $7C, $7C
.endif
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; The VDP's registers 2 to 4: the screen is at 0, the colors at <ColorTable>, and the patterns at 0.
ScreenRegisters:
    .byte $F0, $0C, $F8

;; NEW, and the start of TI BASIC: forgets the program, and shows TI BASIC READY.
.proc CommandNew
    ST EMPTY_STACK,@SubroutineStack
    CALL LoadScreen
    MOVE 14,ROM(TextReady),RAM(InputRow-30)
    CLR @BasicFlags
    CALL FileEntries::CloseFiles
    ST $FF,@DataPointer
    DST ValueStackStart,@ValueStack
    DST @ValueStack,@ValueStackBase

    NoProgram:
    DST @MemoryTop,@LastLine
    DST @LastLine,@FirstLine

    Clear:
    CALL ClearVariables
.endproc

;; The loop of the commands: reads a line, and does it or puts it in the program.
.proc ReadCommands
    AND .lobyte(~FLAG_PARAMETER),@BasicFlags
    OR FLAG_COMMAND,@BasicFlags
.if TI99_4 = 0
    ST 5,@KeyboardNumber
    SCAN
.endif

    NextCommand:
    ST EMPTY_STACK,@SubroutineStack

    ReadLine:
    DST InputRow+2,@ScreenPlace
    CLOG FLAG_NUMBER,@BasicFlags
    BS NoNumber

    ; NUMBER gives the next number, unless it would pass 32767
    DADD @NumberStep,@NextNumber
    CGE 0,@NextNumber
    BS OfferNumber
    AND .lobyte(~FLAG_NUMBER),@BasicFlags
    BR NoNumber

    OfferNumber:
    DCEQ @LastLine,@FirstLine
    BS NewLine

    ; A line with the number is shown to edit
    DST @NextNumber,@ProgramRuns
    CALL EditorEntries::Find
    BS EditLine::Show

    NewLine:
    CALL ProgramEntries::Scroll
    DST @NextNumber,@Arg+2
    CALL EditorEntries::PutNumber
    DINC @ScreenPlace
    BR Edit

    NoNumber:
    CALL ProgramEntries::Scroll

    Edit:
    ST '>' + SCREEN_OFFSET,RAM(InputRow+1)
    CALL EditorEntries::Edit

    ; The text starts two columns from the screen's left
    AND $E0,@ScreenPlace+1
    INCT @ScreenPlace+1
    CALL CrunchLine
    DCZ @ProgramRuns
    BS Do

    ; A line's number alone, with the key up or down, edits the line, but not with NUMBER
    CLOG FLAG_NUMBER,@BasicFlags
    BR Store
    CEQ KEY_ENTER,@KeyCode
    BS Store
    CEQ 1,@CurrentToken                     ; nothing but the 0 at the end?
    BS EditAfterNumber

    Store:
    CALL StoreLine
    BS ReadLine
    BR CommandNew::Clear

    Do:
    CEQ 1,@CurrentToken
    BS ReadLine

    ; A command, or a statement for the program's scan
    CH COMMAND_EDIT,RAM(CrunchBuffer)
    BS CommandRun::Scan
    DST CrunchBuffer+1,@ProgramPointer
    XML GET_TOKEN
    CASE RAM(CrunchBuffer)
    BR CommandRun                           ; RUN
    BR CommandNew                           ; NEW
    BR CommandContinue                      ; CON
    BR CommandList                          ; LIST
    BR CommandBye                           ; BYE
    BR CommandNumber                        ; NUM
    BR CommandOld                           ; OLD
    BR CommandResequence                    ; RES
    BR CommandSave                          ; SAVE
    BR CommandEdit                          ; EDIT
.endproc

;; Forgets the symbols, the strings, OPTION BASE and where CONTINUE goes on.
.proc ClearVariables
    DST @FirstLine,@FreeEnd
    DCEQ @MemoryTop,@FreeEnd
    BS Empty
    DDEC @FreeEnd

    Empty:
    DCLR @SymbolTable
    DST @FreeEnd,@StringTop
    DDEC @StringTop
    DST @StringTop,@ValueStackLimit
    CLR @OptionBase
    DCLR RAM(ContinuePlace)
    RTN
.endproc

;; LIST: <ListProgram>, if there is a program.
.proc CommandList
    DCEQ @LastLine,@FirstLine
    BS CantDoThat
    B FileEntries::List
.endproc

;; RUN, from the first line or the one whose number follows.
.proc CommandRun
    DCEQ @LastLine,@FirstLine
    BS CantDoThat
    CALL ProgramEntries::ReadRun
    DCLR @ProgramRuns
.if TI99_4
    CALL FileEntries::CloseFiles
    ST 1,@ProgramRuns
.else
    CALL FileEntries::CloseFiles
    INC @ProgramRuns
.endif

    Start:
    DCLR RAM(ContinuePlace)
    DST ValueStackStart,@ValueStack
    DST @ValueStack,@ValueStackBase

    Scan:
    BR EditorEntries::Scan
.endproc

;; CONTINUE, without a number after it: goes on where the program stopped.
.proc CommandContinue
    CALL EditorEntries::NextCharacter
    BR IncorrectStatement
    DCZ RAM(ContinuePlace)
    BS Impossible
    AND .lobyte(~FLAG_COMMAND),@BasicFlags
    CALL ProgramEntries::Scroll
.if TI99_4
    DST RAM(ContinuePlace),@LinePointer
    ST $FF,@ProgramRuns
    DCLR RAM(ContinuePlace)
.else
    DCLR @LinePointer
    DEX @LinePointer,RAM(ContinuePlace)
    ST $FF,@ProgramRuns
.endif
    B ProgramEntries::GoOn

    Impossible:
    CALL EditorEntries::Error
    .dbyt MessageCantContinue
    BR ReadCommands::ReadLine
.endproc

;; NUMBER: the number to start with, and the step, otherwise 100 and 10.
.proc CommandNumber
    NewFirst = $14
    NewStep = $1E

    CALL EditorEntries::TwoNumbers
    DST @NewFirst,@NextNumber
    DST @NewStep,@NumberStep
    OR FLAG_NUMBER,@BasicFlags
    DST InputRow+2,@ScreenPlace
    BR ReadCommands::OfferNumber
.endproc

.proc CommandSave
    DCEQ @LastLine,@FirstLine
    BS CantDoThat
    B FileEntries::Save
.endproc

.proc CommandOld
    B FileEntries::Old
.endproc

;; RESEQUENCE: gives the lines new numbers, from 100 by 10 or as the command says.
.proc CommandResequence
    NewFirst = $14
    NewStep = $1E
    RenumberedToken = $4A
    SearchedLine = $4C
    ProductLow = $4C
    NewNumber = $4E
    SkippedLength = $50

    DCEQ @LastLine,@FirstLine
    BS CantDoThat
    CALL EditorEntries::TwoNumbers

    ; The last line's number may not pass 32767
    DST @LastLine,@Fac
    DSUB @FirstLine,@Fac
    DSRL @Fac,2
    DMUL @NewStep,@Fac
    CZ @Fac+1                               ; more than 65535? The highest byte isn't tested
    BS NumbersFit

    TooHigh:
    CALL EditorEntries::Error
    .dbyt MessageBadLineNumber
    BR ReadCommands::ReadLine

    NumbersFit:
    DADD @ProductLow,@NewFirst
    CARRY
    BS TooHigh
    CH $7F,@NewFirst
    BS TooHigh
    CLR @SkippedLength
    DST @LastLine,@RenumberedToken

    NextText:
    ; Every line number in the program's text becomes the line's new one, or 32767 when there is no such line
    DINCT @RenumberedToken

    NextToken:
    CEQ TOKEN_QUOTED,RAM(@RenumberedToken)
    BS SkipString
    CEQ TOKEN_UNQUOTED,RAM(@RenumberedToken)
    BR NotString

    SkipString:
    DINC @RenumberedToken
    ST RAM(@RenumberedToken),@SkippedLength+1
    DADD @SkippedLength,@RenumberedToken
    BR Advance

    NotString:
    CEQ TOKEN_LINE_NUMBER,RAM(@RenumberedToken)
    BR Advance
    DINC @RenumberedToken
    DST @NewFirst,@NewNumber

    ; The search goes from the last line back
    DST @FirstLine,@SearchedLine

    FindLine:
    DCEQ RAM(@RenumberedToken),RAM(@SearchedLine)
    BS PutNumber
    DSUB @NewStep,@NewNumber
    DADD 4,@SearchedLine
    DCH @LastLine,@SearchedLine
    BR FindLine
    DST $7FFF,@NewNumber

    PutNumber:
    DST @NewNumber,RAM(@RenumberedToken)
    DINC @RenumberedToken

    Advance:
    DINC @RenumberedToken
    CZ RAM(@RenumberedToken)
    BR NextToken
    DCEQ @MemoryTop,@RenumberedToken
    BR NextText

    ; The line number table's own numbers
    DST @FirstLine,@RenumberedToken
    DST @NewFirst,@SearchedLine

    Renumber:
    DST @SearchedLine,RAM(@RenumberedToken)
    DSUB @NewStep,@SearchedLine
    DADD 4,@RenumberedToken
    DCH @LastLine,@RenumberedToken
    BR Renumber
    BR ReadCommands::ReadLine
.endproc

;; BYE: closes the files, and starts the console again.
.proc CommandBye
    CALL FileEntries::CloseFiles
    EXIT
.endproc

;; CAN'T DO THAT: the statement or the command needs a program, or can't be in one.
.proc CantDoThat
    CALL ProgramEntries::Scroll
    DCLR @ProgramRuns
    CALL EditorEntries::Error
    .dbyt MessageCantDoThat
    BR LineError
.endproc

;; Moves the line number table's start down, or shows MEMORY FULL.
;;
;; In: MakeRoom::TextSize = a line's length; MakeRoom::TableRoom = how many bytes more.
;; Out: MakeRoom::TableRoom = the bytes in all.
.proc MakeRoom
    TextSize = $02
    TableRoom = $2A

    DADD @TextSize,@TableRoom
    DSUB @TableRoom,@FirstLine
    DCHE ValueStackStart+64,@FirstLine
    BS Enough
    DADD @TableRoom,@FirstLine
    CALL EditorEntries::Error
    .dbyt MessageMemoryFull
    BR LineError

    Enough:
    RTN
.endproc

;; Moves bytes of VDP RAM to higher addresses, the last first. The routine starts at <MoveUpwards::Move>.
;;
;; In: MoveUpwards::MoveFrom = the last byte's address; MoveUpwards::MoveTo = the address for it; MoveUpwards::MoveCount
;; = how many bytes.
.proc MoveUpwards
    MoveFrom = $00
    MoveTo = $06
    MoveCount = $5C

    DDEC @MoveTo
    DDEC @MoveFrom

    Move:
    ST RAM(@MoveFrom),RAM(@MoveTo)
    DDEC @MoveCount
    BR MoveUpwards
    RTN
.endproc

;; EDIT and a line's number: shows the line to change it.
.proc CommandEdit
    DigitCount = $0C

    CALL EditorEntries::NextCharacter
    BS IncorrectStatement::ShowStatement
    CALL EditorEntries::NumberOption
    CZ @DigitCount
    BS IncorrectStatement::ShowStatement
    CALL EditorEntries::SkipBlanks
    BR IncorrectStatement::ShowStatement
.endproc

;; A line's number alone, with the key up or down: the same as EDIT.
.proc EditAfterNumber
    DCEQ @LastLine,@FirstLine
    BS CantDoThat
.endproc

;; Shows a line of the program on the screen's last rows, and changes the program as it is edited. The keys up and down
;; go on with the line before and after.
;;
;; In: ProgramRuns = the line's number.
.proc EditLine
    OutputColumn = $06
    LastColumn = $07
    OutputPlace = $08
    EditedLine = $14
    CharacterOffset = $17
    NextEdited = $1E
    InputLimit = $5E
    LineUnchanged = $60

    CALL EditorEntries::Find
    BS Show
    CALL EditorEntries::Error
    .dbyt MessageBadLineNumber
    BR LineError

    Show:
    ST SCREEN_COLUMNS - 3,@OutputColumn
    DST @LinePointer,@EditedLine
    ST SCREEN_OFFSET,@CharacterOffset
    ST SCREEN_COLUMNS - 4,@LastColumn
    CALL EditorEntries::ShowLine

    ; The line's end is on the last row, or the screen moves up for it
    CH @LastColumn,@OutputColumn
    BR FindLimit
    CALL ProgramEntries::Scroll
    DSUB SCREEN_COLUMNS,@ScreenPlace
    DSUB SCREEN_COLUMNS - 4,@OutputPlace

    FindLimit:
    ; The line may grow to four rows from its start
    DST @ScreenPlace,@InputLimit
    AND $E0,@InputLimit+1
    DADD 4 * SCREEN_COLUMNS - 3,@InputLimit
    DST @OutputPlace,@InputEnd
    DCHE @InputEnd,@InputLimit
    BS EditText
    DST InputRow+29,@InputLimit

    EditText:
    CALL EditorEntries::EditMore
    AND $E0,@ScreenPlace+1
    INCT @ScreenPlace+1
    CLOG FLAG_NUMBER,@BasicFlags
    BR NoOther

    ; The line after it in the program, or the one before
    CEQ KEY_DOWN,@KeyCode
    BR TryUp
    DSUB 4,@EditedLine
    DCHE @FirstLine,@EditedLine
    BR NoOther
    BR Other

    TryUp:
    CEQ KEY_UP,@KeyCode
    BR Change
    DADD 4,@EditedLine
    DCH @LastLine,@EditedLine
    BR Other

    NoOther:
    ST KEY_ENTER,@KeyCode
    BR Change

    Other:
    DST RAM(@EditedLine),@NextEdited

    Change:
    CZ @LineUnchanged
    BR GoOn
    CALL CrunchLine
    CALL StoreLine

    GoOn:
    DST @NextEdited,@ProgramRuns
    CEQ KEY_ENTER,@KeyCode
    BR EditLine
    BR ReadCommands
.endproc

;; Starts a program that is in a cartridge's GROM. The first and the last address of its line number table follow the
;; call.
.proc StartGromProgram
    FETCH @FirstLine
    FETCH @FirstLine+1
    FETCH @LastLine
    FETCH @LastLine+1

    ; The stack has only the address after them, to which the program's end returns
    DST *SubroutineStack,@Fac
    ST EMPTY_STACK + 2,@SubroutineStack
    DST @Fac,*SubroutineStack
    CALL LoadScreen::LoadCharacters
    DCLR @Fac

    BiasScreen:
    ; The characters go up by <SCREEN_OFFSET>
    DADD SCREEN_OFFSET * $0101,RAM(@Fac)
    DINCT @Fac
    DCEQ $300,@Fac
    BR BiasScreen

    ; The screen is turned on, if the cartridge had it off
    MOVE 1,ROM(DisplayRegister),VDP(1)
    ST $FF,@GromFlag
    DST @LastLine,@DataPointer
    DSUB 3,@DataPointer
    MOVE 2,ROM(0(DataPointer)),@ProgramRuns
    BR CommandRun::Start
.endproc

;; The VDP's register 1.
DisplayRegister:
    .byte $60

;; Changes the line at <ScreenPlace> on the screen to tokens in <CrunchBuffer>, with its number in <ProgramRuns>, or
;; there 0 without one.
.proc CrunchLine
    WordSize = $00
    WordStart = $02
    WordPlace = $04
    ComparedPlace = $06
    WordLength = $0C
    HeldNumber = $4E
    AfterName = $5C
    LineNumberWord = $5C

    CLR @WordLength
    DCLR @ProgramRuns
    DST CrunchBuffer-1,@CrunchPlace

    ; A line number first
    CALL EditorEntries::NextCharacter
    BS EndCrunch
.if TI99_4
    CZ @CalculatorRuns
    BR NextItem
.endif
    CH '9',@CurrentToken
    BS NextItem
    CHE '0',@CurrentToken
    BR NextItem
    CALL EditorEntries::Number

    ;; An operator or a separator is over: a name or a number may follow.
    NextItem:
    ; <CrunchLine>'s flag for two names with nothing between them
    DCLR @AfterName

    AfterItem:
    DCH @InputEnd,@ScreenPlace
    BS EndCrunch
    CALL EditorEntries::SkipBlanks
    BS EndCrunch
    CLR @WordLength
    CHE '0',@CurrentToken
    BS MaybeDigit
    CEQ '.',@CurrentToken
    BS Number
    CEQ '"',@CurrentToken
    BR OneCharacterWord
    CALL CrunchQuoted
    CALL EditorEntries::AnyNextCharacter
    B NextItem

    MaybeDigit:
    CH '9',@CurrentToken
    BS MaybeName

    Number:
    CALL CrunchNumber
    BR IsName

    OneCharacterWord:
    DCLR @WordLength
    CALL EditorEntries::Put
    DST @CrunchPlace,@WordStart
    CALL EditorEntries::AnyNextCharacter
    B FindWord

    MaybeName:
    CALL EditorEntries::NameCharacter
    BR OneCharacterWord
    DCLR @WordLength
    CALL EditorEntries::Put
    DST @CrunchPlace,@WordStart
    BR AnotherCharacter

    NameCharacter:
    CALL EditorEntries::Put
    INC @WordLength+1

    AnotherCharacter:
    CALL EditorEntries::AnyNextCharacter
    BS NameEnds
    CALL EditorEntries::NameCharacter
    BS NameCharacter
    CEQ '$',@CurrentToken
    BR NameEnds
    CALL EditorEntries::Put
    INC @WordLength+1
    CALL EditorEntries::AnyNextCharacter

    NameEnds:
    ; A word that is too long for TI BASIC's is a variable's name, of at most 15 characters
    CZ @WordLength+1
    BS IsName
    CHE 10,@WordLength+1
    BR FindWord
    CGT 14,@WordLength+1
    BR IsName

    BadName:
    DCLR @ProgramRuns
    CALL EditorEntries::Error
    .dbyt MessageBadName
    BR LineError

    NoWord:
    CEQ 2,@WordSize+1
    BS BadName

    IsName:
    CZ @AfterName
    BR IncorrectStatement
    INC @AfterName
    BR AfterItem

    FindWord:
    ; The words of this length, each before its token, are compared from <Fac> on
    DST @WordLength,@WordSize
    INCT @WordSize+1
    SLL @WordLength+1,1
    MOVE 2,ROM(WordLists(WordLength)),@WordLength

    NextWord:
    DST @WordStart,@ComparedPlace
    MOVE @WordSize,ROM(0(WordLength)),@Fac
    CEQ END_OF_WORDS,@Fac
    BS NoWord
    DADD @WordSize,@WordLength
    ST Fac,@WordPlace

    CompareCharacter:
    CEQ RAM(@ComparedPlace),*WordPlace
    BR NextWord
    DINC @ComparedPlace
    INC @WordPlace
    DCHE @ComparedPlace,@CrunchPlace
    BS CompareCharacter

    ; The token takes the word's place
    DST @WordStart,@CrunchPlace
    ST *WordPlace,@WordStart
    ST @WordStart,RAM(@CrunchPlace)

    ; What the statement's rest is
    CEQ TOKEN_DATA,@WordStart
    BS CrunchItems
    CEQ TOKEN_CALL,@WordStart
    BS CrunchCall
    CEQ TOKEN_REM,@WordStart
    BS CrunchRemark
    CH COMMAND_EDIT,@WordStart
    BR IsCommand

    ; After these words line numbers may follow
    DST LineNumberWords,@Arg+2
    BR TryLineWord

    NextLineWord:
    CEQ @WordStart,@LineNumberWord
    BR TryLineWord
    CEQ TOKEN_TO,@WordStart
    BR LineNumberFollows
    CEQ TOKEN_GO,RAM(-1(CrunchPlace))
    BR NextItem

    LineNumberFollows:
    CALL EditorEntries::SkipBlanks
    BS EndCrunch

    MaybeLineNumber:
    CHE '0',@CurrentToken
    BR NextItem
    CH '9',@CurrentToken
    BS NextItem

    ; The number of the crunched line is kept
    DST @ProgramRuns,@HeldNumber
    CALL EditorEntries::Number
    DST @HeldNumber,@ProgramRuns
    ST @CurrentToken,@HeldNumber
    ST TOKEN_LINE_NUMBER,@CurrentToken
    CALL EditorEntries::Put
    ST @Fac,@CurrentToken
    CALL EditorEntries::Put
    ST @Fac+1,@CurrentToken
    CALL EditorEntries::Put
    ST @HeldNumber,@CurrentToken
    CEQ ',',@CurrentToken
    BR NextItem
    ST TOKEN_COMMA,@CurrentToken
    CALL EditorEntries::Put
    CALL EditorEntries::NextCharacter
    BS EndCrunch
    BR MaybeLineNumber

    TryLineWord:
    MOVE 1,ROM(0(Arg+2)),@LineNumberWord
    DINC @Arg+2
    CEQ END_OF_WORDS,@LineNumberWord
    BR NextLineWord
    BR NextItem

    IsCommand:
    ; A command has to be the line's first word, without a number before it
    DCEQ CrunchBuffer,@CrunchPlace
    BR IncorrectStatement
    DCZ @ProgramRuns
    BR CantDoThat
    CEQ COMMAND_OLD,@WordStart
    BS CrunchItems
    CEQ COMMAND_SAVE,@WordStart
    BS CrunchItems
    CEQ COMMAND_LIST,@WordStart
    BS CrunchList
    BR EndCrunch
.endproc

;; The words after which <CrunchLine> takes a number for a line's.
LineNumberWords:
    .byte TOKEN_THEN, TOKEN_ELSE, TOKEN_SUB, TOKEN_TO, TOKEN_GOSUB, TOKEN_GOTO
    .byte TOKEN_BREAK, TOKEN_UNBREAK, TOKEN_RESTORE, END_OF_WORDS

;; REM: the line's rest as it is.
.proc CrunchRemark
    CALL EditorEntries::Put
    CALL EditorEntries::AnyNextCharacter
    BR CrunchRemark
    BR EndCrunch
.endproc

;; LIST: a device's name in quotes, and a colon.
.proc CrunchList
    CALL EditorEntries::SkipBlanks
    CEQ '"',@CurrentToken
    BR Numbers
    CALL CrunchQuoted
    CALL EditorEntries::NextCharacter
    BS EndCrunch
    CEQ ':',@CurrentToken
    BR IncorrectStatement
    CALL EditorEntries::NextCharacter

    Numbers:
    B EndCrunch
.endproc

;; DATA, OLD and SAVE: strings without quotes, or in quotes, with commas between them.
.proc CrunchItems
    ST 1,@Fac
    DDEC @ScreenPlace
    BR CrunchData::Start
.endproc

;; The items of INPUT, as <CrunchItems>, from the line at <ScreenPlace>. It returns with the condition for an error.
;;
;; Out: CrunchData::ItemCount = how many commas there are.
.proc CrunchData
    SavedStack = $00
    ItemCount = $11
    Terminator = $13

    ST @SubroutineStack,@SavedStack

    Start:
    CLR @ItemCount

    NextItem:
    CALL EditorEntries::NextCharacter
    BS EndCrunch

    AfterItem:
    CEQ ',',@CurrentToken
    BR MaybeQuoted
    ST TOKEN_COMMA,@CurrentToken
    CALL EditorEntries::Put
    INC @ItemCount
    BR NextItem

    MaybeQuoted:
    CEQ '"',@CurrentToken
    BR Unquoted
    CALL CrunchQuoted
    BR NextItem

    Unquoted:
    ST ',',@Terminator
.if TI99_4
    CALL EditorEntries::Unquoted
.else
    CLR @MakesCapitals
    CALL EditorEntries::Unquoted
.endif
    CEQ ',',@CurrentToken
    BS AfterItem
    BR EndCrunch
.endproc

;; CALL: the subprogram's name.
.proc CrunchCall
    Terminator = $13

    CZ @CurrentToken
    BS IncorrectStatement
    CALL EditorEntries::SkipBlanks
    ST 1,@Fac
    ST '(',@Terminator
.if TI99_4 = 0
    ST 1,@MakesCapitals
.endif
    CALL EditorEntries::Unquoted
    BS EndCrunch
    DDEC @ScreenPlace
    CALL EditorEntries::NextCharacter
    BR CrunchLine::OneCharacterWord
.endproc

;; The line's end: a 0, and after it the length of the tokens with the 0, which <CurrentToken> has too.
.proc EndCrunch
    CrunchLength = $02

    CLR @CurrentToken
    CALL EditorEntries::Put
    DST @CrunchPlace,@CrunchLength
    DSUB CrunchBuffer-1,@CrunchLength
    ST @CrunchLength+1,@CurrentToken
    BR EditorEntries::Put
.endproc

;; INCORRECT STATEMENT, or for <CrunchData> a return with the condition.
.proc IncorrectStatement
    SavedStack = $00

.if TI99_4
    CZ @CalculatorRuns
    BR ShowStatement
.endif
    CLOG FLAG_COMMAND,@BasicFlags
    BR Show
    ST @SavedStack,@SubroutineStack
    BR StoreLine::Fail

    Show:
    DCLR @ProgramRuns

    ShowStatement:
    CALL EditorEntries::Error
    .dbyt MessageIncorrectStatement
.endproc

;; After an error: goes on with the next line, for which NUMBER gives the same number again.
.proc LineError
    DSUB @NumberStep,@NextNumber
    B ReadCommands::NextCommand
.endproc

;; Crunches a string in quotes. Two quotes are one in the string.
.proc CrunchQuoted
    ST TOKEN_QUOTED,@CurrentToken
    CALL EditorEntries::Put
    CALL StartToken
    CALL EditorEntries::AnyNextCharacter
    BS IncorrectStatement

    NextCharacter:
    ; The character after the quote
    CEQ '"',@CurrentToken
    BS MaybeEnd

    Put:
    CALL EditorEntries::PutAndGet
    BS IncorrectStatement
    BR NextCharacter

    MaybeEnd:
    CALL EditorEntries::AnyNextCharacter
    BS Done
    CEQ '"',@CurrentToken
    BS Put
    DDEC @ScreenPlace

    Done:
    RTN
.endproc

;; Leaves a byte for the length of the text that follows, and points <StartToken::WordStart> at it.
.proc StartToken
    WordStart = $02

    DINC @CrunchPlace
    DST @CrunchPlace,@WordStart
    CLR RAM(@CrunchPlace)
    RTN
.endproc

;; Puts the crunched line in the program, in the place of one with its number, or deletes that one if there is only the
;; number. While NUMBER gives the numbers, a number alone ends that instead, and deletes nothing. It returns with the
;; condition then, and if the line that was to be deleted isn't there.
.proc StoreLine
    MoveFrom = $00
    TextSize = $02
    TableEntry = $04
    MoveTo = $06
    TextPlace = $06
    OldSize = $08
    MovedFrom = $16
    TableRoom = $2A
    MoveCount = $5C
    MovedCount = $5C

    CALL FileEntries::CloseFiles
    CALL ClearVariables
    CLR @TextSize
    ST @CurrentToken,@TextSize+1
    CEQ 1,@CurrentToken
    BR Insert
    CLOG FLAG_NUMBER,@BasicFlags
    BS Delete
    AND .lobyte(~FLAG_NUMBER),@BasicFlags

    Fail:
    CEQ @Scratchpad,@Scratchpad             ; sets the condition
    RTNC

    Delete:
    DCEQ @LastLine,@FirstLine
    BS Fail
    CALL EditorEntries::Find
    BR Fail
    CALL EditorEntries::RemoveText

    ; The entries below it move up over its own
    DST @LinePointer,@MoveTo
    DINC @MoveTo
    DDECT @LinePointer
    DST @LinePointer,@MoveFrom
    DDEC @MoveFrom
    DSUB @FirstLine,@LinePointer
    DCZ @LinePointer
    BS Shorten
    DST @LinePointer,@MoveCount
    CALL MoveUpwards::Move

    Shorten:
    DADD 4,@FirstLine
    DCH @MemoryTop,@FirstLine
.if TI99_4
    BS CommandNew::NoProgram
    RTN
.else
    BS CommandNew::NoProgram
    BR ClearVariables
.endif

    Insert:
    DST @ProgramRuns,@TableEntry
    DST @LastLine,@TextPlace
    DST @LastLine,@LinePointer

    ; The line's place in the table, which has the last line first
    DCEQ @LastLine,@FirstLine
    BS FirstEntry
    DINC @LinePointer

    FindPlace:
    DSUB 4,@LinePointer
    DCEQ RAM(@LinePointer),@ProgramRuns
    BS Replace
    DST 4,@TableRoom
    H                                       ; is the new number higher than this one?
    BR NewEntry
    DCEQ @FirstLine,@LinePointer
    BS LastEntry
    BR FindPlace

    NewEntry:
    DST @LinePointer,@MovedCount
    DADD 4,@MovedCount
    DSUB @FirstLine,@MovedCount
    DST @FirstLine,@MovedFrom
    CALL MakeRoom
    DADD @TextSize,@FirstLine
    MOVE @MovedCount,RAM(@MovedFrom),RAM(@FirstLine)
    DST @LastLine,@TextPlace
    BR PutText

    FirstEntry:
    DST 3,@TableRoom

    LastEntry:
    CALL MakeRoom
    DADD @TextSize,@FirstLine
    DST @FirstLine,@LinePointer

    PutText:
    ; The text goes above the table, below the other lines' texts
    DSUB @TextSize,@TextPlace
    DINC @TextPlace
    MOVE 4,@TableEntry,RAM(@LinePointer)
    DST @LastLine,@MovedCount
    DSUB @FirstLine,@MovedCount
    DINC @MovedCount
    DST @FirstLine,@MovedFrom
    DINC @TextSize
    DSUB @TextSize,@FirstLine
    DSUB @TextSize,@LastLine
    MOVE @MovedCount,RAM(@MovedFrom),RAM(@FirstLine)
    DDEC @TextSize
    ST @TextSize+1,RAM(-1(TextPlace))
    MOVE @TextSize,RAM(CrunchBuffer),RAM(@TextPlace)
.if TI99_4
    RTN

    Replace:
    CALL GetOldSize
.else
    BR ClearVariables

    Replace:
    DST RAM(2(LinePointer)),@MovedCount
    AND $7F,@MovedCount
    DDEC @MovedCount
    CLR @OldSize
    ST RAM(@MovedCount),@OldSize+1
.endif
    DST @OldSize,@TableRoom
    DNEG @TableRoom
    CALL MakeRoom
    DADD @TableRoom,@FirstLine
    CALL EditorEntries::RemoveText
    DDECT @LinePointer
    DST @LastLine,@TextPlace
    BR PutText

.if TI99_4
    GetOldSize:
    ; The length of the line's text, from the byte before it
    DST RAM(2(LinePointer)),@MovedCount
    AND $7F,@MovedCount
    DDEC @MovedCount
    CLR @OldSize
    ST RAM(@MovedCount),@OldSize+1
    RTN
.endif
.endproc

;; Crunches a number's characters after <TOKEN_UNQUOTED> and their count. <CrunchNumber::Digits> are what it takes, with
;; a point and an exponent.
.proc CrunchNumber
    DINC @CrunchPlace
    ST TOKEN_UNQUOTED,RAM(@CrunchPlace)
    CALL StartToken
    CALL SignAndDigits
    CEQ '.',@CurrentToken
    BR MaybeExponent
    CALL NextDigit

    MaybeExponent:
    CEQ 'E',@CurrentToken
    BR Done
    CALL EditorEntries::PutAndGet

    SignAndDigits:
    CEQ '+',@CurrentToken
    BS NextDigit
    CEQ '-',@CurrentToken
    BR Digits

    NextDigit:
    CALL EditorEntries::PutAndGet

    Digits:
    CHE '0',@CurrentToken
    BR Done
    CHE ':',@CurrentToken
    BR NextDigit

    Done:
    RTN
.endproc

;; Clears the screen, and loads TI BASIC's characters, colors and registers.
.proc LoadScreen
    ALL BLANK

    LoadCharacters:
.if TI99_4
    CLR @CalculatorRuns
.endif
    DST RANDOM_START,@RandomSeed
    MOVE 16,ROM(CursorPatterns),RAM(CursorPattern)

    LoadPatterns:
.if TI99_4
    ; The patterns of the space to _, with the small capitals
    DST CharacterPatterns + ' ' * 8,@Fac
    CALL LoadSmallCapitals
.else
    ; The patterns of the space to _, with the small capitals, and then of the lower case
    DST CharacterPatterns + ' ' * 8,@Fac
    CALL LoadSmallCapitals
    DST CharacterPatterns + '`' * 8,@Fac
    CALL LoadLowerCase
.endif
    BACK 7

    ; The first color set, and those of the characters without patterns
    DST $D000,RAM(ColorTable)
    MOVE 13,RAM(ColorTable+1),RAM(ColorTable+2)
    ST $17,RAM(ColorTable+15)
    MOVE 16,RAM(ColorTable+15),RAM(ColorTable+16)
    MOVE 3,ROM(ScreenRegisters),VDP(2)
    RTN
.endproc

.if TI99_4
Unused283F:
    .byte $00
.else
Unused281F:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00
.endif

;; More of this GROM's routines for the other one, at fixed addresses.
.proc EditorEntries
    ;; <ScanProgram>.
    Scan:
    BR ScanProgram

    ;; <BadLineNumber>.
    LineNumberError:
    BR BadLineNumber

    ;; <SkipSpaces>.
    NextCharacter:
    BR SkipSpaces

    ;; <ListLine>.
    ShowLine:
    BR ListLine

    ;; <GetCharacter>.
    AnyNextCharacter:
    BR GetCharacter

    ;; <ReadLine>.
    Edit:
    BR ReadLine

    ;; <ReadOptions::FromHere>.
    NumberRange:
    BR ReadOptions::FromHere

    ;; <NextProgramLine>.
    LineBefore:
    BR NextProgramLine

    ;; <DeleteText>.
    RemoveText:
    BR DeleteText

    ;; <ReadLineNumber>.
    Number:
    BR ReadLineNumber

    ;; <ReadOption>.
    NumberOption:
    BR ReadOption

    ;; <FindLine>.
    Find:
    BR FindLine

    ;; <ReadOptions>.
    TwoNumbers:
    BR ReadOptions

    ;; <PutLineNumber>.
    PutNumber:
    BR PutLineNumber

    ;; <GetMemory>.
    GetSpace:
    BR GetMemory

    ;; <CheckNameCharacter>.
    NameCharacter:
    BR CheckNameCharacter

    ;; <EnterSymbol>.
    Name:
    BR EnterSymbol

    ;; <EnterSymbol::Enter>.
    Parameter:
    BR EnterSymbol::Enter

    ;; <ShowWarning>.
    Warning:
    BR ShowWarning

    ;; <ShowError>.
    Error:
    BR ShowError

    ;; <PutToken>.
    Put:
    BR PutToken

    ;; <PutCharacter>.
    PutAndGet:
    BR PutCharacter

    ;; <CrunchUnquoted>.
    Unquoted:
    BR CrunchUnquoted

    ;; <SkipSpaces::Check>.
    SkipBlanks:
    BR SkipSpaces::Check

    ;; <ReadLine::EditUnchanged>.
    EditMore:
    BR ReadLine::EditUnchanged

    ;; <ReadLine>, with the cursor at a place in a line that has been edited.
    EditFrom:
.if TI99_4
    BR ReadLine::EndInsert
.else
    BR ReadLine::EditHere
.endif
.endproc

;; TI BASIC's words by their length, from one character to ten. A word is before its token.
WordLists:
    .dbyt Words1, Words2, Words3, Words4, Words5
    .dbyt Words6, Words7, Words8, Words9, Words10

Words1:
    .byte ")", TOKEN_RIGHT_PARENTHESIS
    .byte "(", TOKEN_LEFT_PARENTHESIS
    .byte "&", TOKEN_CONCATENATE
    .byte "^", TOKEN_POWER
    .byte "=", TOKEN_EQUAL
    .byte "*", TOKEN_MULTIPLY
    .byte "/", TOKEN_DIVIDE
    .byte "+", TOKEN_ADD
    .byte "-", TOKEN_SUBTRACT
    .byte "<", TOKEN_LESS
    .byte ">", TOKEN_GREATER
    .byte ":", TOKEN_COLON
    .byte ";", TOKEN_SEMICOLON
    .byte "#", TOKEN_FILE
    .byte ",", TOKEN_COMMA
    .byte END_OF_WORDS

Words2:
    .byte "GO", TOKEN_GO
    .byte "IF", TOKEN_IF
    .byte "ON", TOKEN_ON
    .byte "TO", TOKEN_TO
    .byte END_OF_WORDS

Words3:
    .byte "DEF", TOKEN_DEF
    .byte "DIM", TOKEN_DIM
    .byte "END", TOKEN_END
    .byte "EOF", TOKEN_EOF
    .byte "FOR", TOKEN_FOR
    .byte "LET", TOKEN_LET
    .byte "REM", TOKEN_REM
    .byte "SUB", TOKEN_SUB
    .byte "TAB", TOKEN_TAB
    .byte "ABS", TOKEN_ABS
    .byte "ATN", TOKEN_ATN
    .byte "COS", TOKEN_COS
    .byte "EXP", TOKEN_EXP
    .byte "INT", TOKEN_INT
    .byte "LOG", TOKEN_LOG
    .byte "RND", TOKEN_RND
    .byte "SGN", TOKEN_SGN
    .byte "SIN", TOKEN_SIN
    .byte "SQR", TOKEN_SQR
    .byte "TAN", TOKEN_TAN
    .byte "LEN", TOKEN_LEN
    .byte "POS", TOKEN_POS
    .byte "VAL", TOKEN_VAL
    .byte "ASC", TOKEN_ASC
    .byte "REC", TOKEN_REC
    .byte "NEW", COMMAND_NEW
    .byte "RUN", COMMAND_RUN
    .byte "CON", COMMAND_CON
    .byte "NUM", COMMAND_NUM
    .byte "RES", COMMAND_RES
    .byte "BYE", COMMAND_BYE
    .byte "OLD", COMMAND_OLD
    .byte END_OF_WORDS

Words4:
    .byte "BASE", TOKEN_BASE
    .byte "DATA", TOKEN_DATA
    .byte "EDIT", COMMAND_EDIT
    .byte "ELSE", TOKEN_ELSE
    .byte "GOTO", TOKEN_GOTO
    .byte "NEXT", TOKEN_NEXT
    .byte "READ", TOKEN_READ
    .byte "STEP", TOKEN_STEP
    .byte "STOP", TOKEN_STOP
    .byte "THEN", TOKEN_THEN
    .byte "CHR$", TOKEN_CHR_STRING
    .byte "SEG$", TOKEN_SEG_STRING
    .byte "STR$", TOKEN_STR_STRING
    .byte "LIST", COMMAND_LIST
    .byte "SAVE", COMMAND_SAVE
    .byte "CALL", TOKEN_CALL
    .byte "OPEN", TOKEN_OPEN
    .byte END_OF_WORDS

Words5:
    .byte "BREAK", TOKEN_BREAK
    .byte "GOSUB", TOKEN_GOSUB
    .byte "FIXED", TOKEN_FIXED
    .byte "INPUT", TOKEN_INPUT
    .byte "PRINT", TOKEN_PRINT
    .byte "TRACE", TOKEN_TRACE
    .byte "CLOSE", TOKEN_CLOSE
    .byte END_OF_WORDS

Words6:
    .byte "OPTION", TOKEN_OPTION
    .byte "RETURN", TOKEN_RETURN
    .byte "NUMBER", COMMAND_NUMBER
    .byte "OUTPUT", TOKEN_OUTPUT
    .byte "APPEND", TOKEN_APPEND
    .byte "UPDATE", TOKEN_UPDATE
    .byte "DELETE", TOKEN_DELETE
    .byte END_OF_WORDS

Words7:
    .byte "UNTRACE", TOKEN_UNTRACE
    .byte "UNBREAK", TOKEN_UNBREAK
    .byte "RESTORE", TOKEN_RESTORE
    .byte "DISPLAY", TOKEN_DISPLAY
    .byte END_OF_WORDS

Words8:
    .byte "CONTINUE", COMMAND_CONTINUE
    .byte "VARIABLE", TOKEN_VARIABLE
    .byte "INTERNAL", TOKEN_INTERNAL
    .byte "RELATIVE", TOKEN_RELATIVE
    .byte END_OF_WORDS

Words9:
    .byte "RANDOMIZE", TOKEN_RANDOMIZE
    .byte "PERMANENT", TOKEN_PERMANENT
    .byte END_OF_WORDS

Words10:
    .byte "SEQUENTIAL", TOKEN_SEQUENTIAL
    .byte "RESEQUENCE", COMMAND_RESEQUENCE
    .byte END_OF_WORDS

;; Reads a line on the screen's last row, with the keys that edit it, until ENTER, up or down. The screen moves up when
;; the row is full.
;;
;; Out: InputEnd = the line's end; KeyCode = the last key.
.proc ReadLine
    HiddenCharacter = $01
    RepeatDelay = $0D
    ShiftedPlace = $5C
    InputLimit = $5E
    LineUnchanged = $60
    CursorPlace = $61
    Inserts = $63

    DST InputRowEnd + 3 * SCREEN_COLUMNS - 1,@InputLimit
    DST @ScreenPlace,@InputEnd

    ;; Edits a line that is shown already, from <ScreenPlace> to <InputEnd>.
    ;;
    ;; In: InputLimit = the last place that it may fill.
    EditUnchanged:
    ST 1,@LineUnchanged

    EditFromPlace:
    DST @ScreenPlace,@CursorPlace

.if TI99_4
    LeftKey:
    ; The left arrow, but not before the line
    DCH @ScreenPlace,@CursorPlace
    BR EndInsert
    DDEC @CursorPlace
    CEQ EDGE,RAM(@CursorPlace)
    BR EndInsert
    DSUB 4,@CursorPlace
.else
    EditHere:
    CLR @RepeatDelay
.endif

    EndInsert:
    CLR @Inserts

    Blink:
    ST CURSOR,@HiddenCharacter

    Swap:
    ; The cursor and the character under it change places
    EX @HiddenCharacter,RAM(@CursorPlace)
    CLR @VdpTimer

    Scan:
.if TI99_4
    SCAN
    BS HaveKey
.else
    SCAN
    BS NewKey
    INC @RepeatDelay

    ; A key that stays down repeats, after a longer time first
    CEQ NO_KEY,@KeyCode
    BS Wait
    CHE $FE,@RepeatDelay
    BR Wait
    SUB $1E,@RepeatDelay
    B HaveKey

    Wait:
.endif
    CH 14,@VdpTimer
    BR Scan
    BR Swap

.if TI99_4 = 0
    NewKey:
    CLR @RepeatDelay
.endif

    HaveKey:
    CEQ CURSOR,@HiddenCharacter
    BS HaveKeyCode
    EX @HiddenCharacter,RAM(@CursorPlace)

    HaveKeyCode:
    CHE ' ',@KeyCode
    BS Type
    CEQ KEY_CLEAR,@KeyCode
    BR NotClear

    ; CLEAR: the next line, or for a program that runs a break. In the TI-99/4's Equation Calculator it erases the line
    AND .lobyte(~FLAG_NUMBER),@BasicFlags
.if TI99_4
    CZ @CalculatorRuns
    BR EraseNext
.endif
    CZ @GromFlag
    BR Swap
    CLOG FLAG_COMMAND,@BasicFlags
    BR Clear
    B ProgramEntries::Break

.if TI99_4
    Clear:
    B BasicEntries::NextLine
.else
    Clear:
    BR BasicEntries::NextLine
.endif

    NotClear:
    CEQ KEY_LEFT,@KeyCode
    BS LeftKey
    CEQ KEY_RIGHT,@KeyCode
    BS RightKey
    CEQ KEY_INSERT,@KeyCode
    BR NotInsert
    ST 1,@Inserts

    NotInsert:
    CEQ KEY_DELETE,@KeyCode
    BR NotDelete
    CLR @LineUnchanged
    DCEQ @CursorPlace,@InputEnd
    BS BlankEnd
.if TI99_4 = 0
    CEQ EDGE,RAM(@InputEnd)
    BR ShiftBack
    DDEC @InputEnd

    ShiftBack:
.endif
    ; The rest of the line moves back
    DST @InputEnd,@ShiftedPlace
    DSUB @CursorPlace,@ShiftedPlace
    MOVE @ShiftedPlace,RAM(1(CursorPlace)),RAM(@CursorPlace)

    ; The edges between the rows moved too: they change places with the characters that came over them
    DST @CursorPlace,@ShiftedPlace
    AND $FC,@ShiftedPlace+1
    OR SCREEN_COLUMNS - 3,@ShiftedPlace+1

    NextRow:
    DCHE @InputEnd,@ShiftedPlace
    BS RowsDone
    EX RAM(@ShiftedPlace),RAM(4(ShiftedPlace))
    DADD SCREEN_COLUMNS,@ShiftedPlace
    BR NextRow

    RowsDone:
    DDEC @InputEnd
    CEQ EDGE,RAM(@InputEnd)
    BR LastBlank
    DSUB 4,@InputEnd

    LastBlank:
    CEQ BLANK,RAM(@InputEnd)
    BS EndInsert
    DINC @InputEnd

    BlankEnd:
    ST BLANK,RAM(@InputEnd)
    BR EndInsert

    NotDelete:
    CEQ KEY_ERASE,@KeyCode
    BR NotErase

    EraseNext:
    CEQ EDGE,RAM(@InputEnd)
    BS SkipEdge
    ST BLANK,RAM(@InputEnd)

    SkipEdge:
    DDEC @InputEnd
    DCHE @ScreenPlace,@InputEnd
    BS EraseNext
    DINC @InputEnd
    CLR @LineUnchanged
    BR EditFromPlace

    NotErase:
    CEQ KEY_ENTER,@KeyCode
    BS End
    CEQ KEY_UP,@KeyCode
    BS End
    CEQ KEY_DOWN,@KeyCode
    BR Swap

    End:
    DCEQ @InputLimit,@InputEnd
    BR Done
    CEQ BLANK,RAM(@InputEnd)
    BS Done
    DINC @InputEnd

    Done:
    RTN

    Type:
    CZ @Inserts
    BS Replace

    ; INSERT: the rest of the line moves on by one, over the edges
.if TI99_4 = 0
    DCEQ @InputLimit,@InputEnd
    BS ShiftOn
    CEQ EDGE,RAM(@InputEnd)
    BR ShiftOn
    DADD 4,@InputEnd

    ShiftOn:
.endif
    DST @InputEnd,@ShiftedPlace

    NextShifted:
    DCH @CursorPlace,@ShiftedPlace
    BR Shifted
    DDEC @ShiftedPlace
    ST RAM(@ShiftedPlace),RAM(1(ShiftedPlace))
    CEQ EDGE,RAM(@ShiftedPlace)
    BR ShiftNext
    DSUB 4,@ShiftedPlace
    ST RAM(@ShiftedPlace),RAM(5(ShiftedPlace))

    ShiftNext:
    BR NextShifted

    Shifted:
    DCHE @InputLimit,@InputEnd
    BS Replace
    DINC @InputEnd

    Replace:
    ADD SCREEN_OFFSET,@KeyCode
    ST @KeyCode,RAM(@CursorPlace)
    CLR @LineUnchanged

    Right:
    DCEQ @InputLimit,@CursorPlace
    BR MoveOn

    ; The line has its four rows
    CALL BadTone
    BR Swap

    MoveOn:
    DINC @CursorPlace
    CEQ EDGE,RAM(@CursorPlace)
    BR NewEnd
    DADD 4,@CursorPlace

    NewEnd:
    DCH @InputEnd,@CursorPlace
    BR CheckRow
    DST @CursorPlace,@InputEnd

    CheckRow:
    DCHE InputRowEnd,@InputEnd
    BR Swap

    ; A new row
    CALL ProgramEntries::Scroll
    DSUB SCREEN_COLUMNS - 4,@InputEnd
    DSUB SCREEN_COLUMNS,@ScreenPlace
    DSUB SCREEN_COLUMNS,@InputLimit
    DSUB SCREEN_COLUMNS,@CursorPlace
    BR Swap

    RightKey:
    CLR @Inserts
    BR Right

.if TI99_4 = 0
    LeftKey:
    DCH @ScreenPlace,@CursorPlace
    BR MovedLeft
    DDEC @CursorPlace
    CEQ EDGE,RAM(@CursorPlace)
    BR MovedLeft
    DSUB 4,@CursorPlace

    MovedLeft:
    BR EndInsert
.endif
.endproc

;; Takes a line's text out of the program: the texts below it, and the table, move up.
;;
;; In: LinePointer = the line's address in the table.
;; Out: LinePointer = the new place of its text's address.
.proc DeleteText
    MoveFrom = $00
    MoveTo = $06
    TextSize = $08
    MoveCount = $5C

    DINCT @LinePointer
    DST RAM(@LinePointer),@MoveCount
    AND $7F,@MoveCount
    DDEC @MoveCount
    ST RAM(@MoveCount),@TextSize+1
    INC @TextSize+1
    CLR @TextSize

    ; The addresses of the texts below it
    DST @LastLine,@MoveFrom
    DINC @MoveFrom

    NextEntry:
    DDECT @MoveFrom
.if TI99_4
    DST RAM(@MoveFrom),@MoveTo
.else
    DST RAM(@MoveFrom),@MoveTo
    AND $7F,@MoveTo
.endif
    DDEC @MoveTo
    DCH @MoveTo,@MoveCount
    BR AfterEntry
    DADD @TextSize,RAM(@MoveFrom)

    AfterEntry:
    DDECT @MoveFrom
    DCEQ @MoveFrom,@FirstLine
    BR NextEntry
    DST @MoveCount,@MoveTo
    DST @MoveTo,@MoveFrom
    DDEC @MoveFrom
    DADD @TextSize,@MoveTo
    DDEC @MoveTo
    DST @MoveFrom,@MoveCount
    DSUB @FirstLine,@MoveCount
    DINC @MoveCount
    CALL BasicEntries::MoveUp
    DADD @TextSize,@FirstLine
    DADD @TextSize,@LastLine
    DADD @TextSize,@LinePointer

    Done:
    RTN
.endproc

;; Reads a command's two numbers: 100 and 10 without them, and a comma between them. <ReadOptions::FromHere> has other
;; values and another separator.
;;
;; In: ReadOptions::Separator = the character between them.
;; Out: ReadOptions::FirstOption = the first number; ReadOptions::SecondOption = the second.
.proc ReadOptions
    OtherFollows = $00
    Separator = $08
    DigitCount = $0C
    FirstOption = $14
    SecondOption = $1E

    DST 100,@FirstOption
    DST $A,@SecondOption
    ST ',',@Separator

    FromHere:
    DDEC @ScreenPlace
    CALL SkipSpaces
    BS DeleteText::Done
    CALL ReadOption
    CZ @DigitCount
    BR HasFirst
    CZ @OtherFollows
    BR Bad
    CALL SkipSpaces
    BR Second

    Bad:
    BR BasicEntries::Incorrect

    HasFirst:
    DST @ProgramRuns,@FirstOption
    CZ @OtherFollows
    BR SkipToSecond
    CALL SkipSpaces
    BS DeleteText::Done
    ST @Separator+1,@$E
    BS Second                               ; never: the condition isn't set

    SkipToSecond:
    CALL SkipSpaces::Check
    BS DeleteText::Done

    Second:
    CALL ReadOption
    CZ @DigitCount
    BS Bad
    DST @ProgramRuns,@SecondOption
    CZ @OtherFollows
    BS Bad
    BR EndOptions
.endproc

;; Gets the line's next character that isn't a space. <SkipSpaces::Check> starts with the one that there is.
;;
;; Out: CurrentToken = the character; GplStatus = the condition, set at the line's end.
.proc SkipSpaces
    CALL GetCharacter
    BS LineEnds

    Check:
    CEQ ' ',@CurrentToken
    BS SkipSpaces
    RTN

    LineEnds:
    CEQ @Scratchpad,@Scratchpad             ; sets the condition
    RTNC
.endproc

;; Puts <CurrentToken> in <CrunchBuffer>, or shows LINE TOO LONG.
.proc PutToken
    DCH CrunchBufferEnd,@CrunchPlace
    BS TooLong
    DINC @CrunchPlace
    ST @CurrentToken,RAM(@CrunchPlace)
    RTN

    TooLong:
    CLOG FLAG_COMMAND,@BasicFlags
    BS ReadOptions::Bad
    DCLR @ProgramRuns
    CALL ShowError
    .dbyt MessageLineTooLong
    BR BadLineNumber::Next
.endproc

;; Puts a character of a text in <CrunchBuffer>, and gets the next.
;;
;; In: PutCharacter::WordStart = the address of the text's length.
.proc PutCharacter
    WordStart = $02

    INC RAM(@WordStart)
    CALL PutToken
.endproc

;; Gets the line's next character, over the screen's edges.
;;
;; Out: CurrentToken = the character; GplStatus = the condition, set at the line's end.
.proc GetCharacter
    DCH @InputEnd,@ScreenPlace
    BS SkipSpaces::LineEnds
    ST RAM(@ScreenPlace),@CurrentToken
    CEQ EDGE,@CurrentToken
    BS SkipEdge
    SUB SCREEN_OFFSET,@CurrentToken
    DINC @ScreenPlace
    RTN

    SkipEdge:
    DADD 4,@ScreenPlace
    BR GetCharacter
.endproc

;; Crunches a string without quotes, up to a character or the line's end, without the spaces after it. The TI-99/4A's
;; makes small letters capitals when `MakesCapitals` isn't 0.
;;
;; In: CrunchUnquoted::Terminator = the character.
.proc CrunchUnquoted
    WordStart = $02
    Terminator = $13

    DINC @CrunchPlace
    ST TOKEN_UNQUOTED,RAM(@CrunchPlace)
    CALL BasicEntries::NewToken

    NextCharacter:
.if TI99_4
    DCH CrunchBufferEnd,@CrunchPlace
    BR Put
.else
    DCH CrunchBufferEnd,@CrunchPlace
    BR CheckCharacter
.endif
    CALL SkipSpaces::Check
    BS DropSpaces
    CEQ @Terminator,@CurrentToken
    BS DropSpaces

.if TI99_4 = 0
    CheckCharacter:
    CZ @MakesCapitals
    BS Put
    CALL CheckNameCharacter
.endif

    Put:
    CALL PutCharacter
    BS DropSpaces
    CEQ @Terminator,@CurrentToken
    BR NextCharacter

    DropSpaces:
    CEQ ' ',RAM(@CrunchPlace)
    BR Done
    DDEC @CrunchPlace
    DEC RAM(@WordStart)
    DCEQ @WordStart,@CrunchPlace
    BR DropSpaces

    Done:
    RTN
.endproc

;; Reads digits of the program.
;;
;; Out: Fac = the number, in a word; GplStatus = the condition, set if it is more than 32767. A mistake
;; of the TI-99/4's: it takes 65536 to 65539 for 0 to 3, as it misses the last digit's carry.
.proc ReadInteger
    ProductLow = $4C

.if TI99_4
    ;; The digit, in a word.
    Digit = $00
.endif

    DCLR @Fac

    NextDigit:
    XML GET_TOKEN
    SUB '0',@CurrentToken
    CHE 9 + 1,@CurrentToken
    BS Done
.if TI99_4
    CLR @Digit
    ST @CurrentToken,@Digit+1
    DMUL $A,@Fac
    CZ @Fac+1
    BR SkipSpaces::LineEnds
    DST @ProductLow,@Fac
    DADD @Digit,@Fac
.else
    DMUL $A,@Fac
    DCZ @Fac
    BR SkipSpaces::LineEnds
    ST @CurrentToken,@Fac+1
    DADD @ProductLow,@Fac
    CARRY
    BS SkipSpaces::LineEnds
.endif
    CGE 0,@Fac
    BR SkipSpaces::LineEnds
    BR NextDigit

    Done:
    ADD '0',@CurrentToken

    Return:
    RTN
.endproc

;; Shows * WARNING: and a message, whose address follows the call. In a program, the line's number is with it.
.proc ShowWarning
    FileBlock = $04
    ErrorDigits = $5E
    SavedToken = $76

.if TI99_4
    ; The Equation Calculator has an empty line already
    CZ @CalculatorRuns
    BR ShowText
    CALL ProgramEntries::Scroll

    ShowText:
.else
    CALL ProgramEntries::Scroll
.endif
    MOVE 10,ROM(TextWarning),RAM(InputRow+2)
    FETCH @MessageAddress
    FETCH @MessageAddress+1
    CALL ProgramEntries::Scroll

    ShowMessage:
    CLR @KeyboardNumber
    CALL BadTone
    DST InputRow+4,@ScreenPlace
    MOVE 1,ROM(0(MessageAddress)),@Arg+1
    CLR @Arg
    MOVE @Arg,ROM(1(MessageAddress)),RAM(@ScreenPlace)
    DADD @Arg,@ScreenPlace

    ; The operation and the error's number for I/O ERROR
    DCEQ MessageIoError,@MessageAddress
    BR MaybeLine
    DINC @ScreenPlace
    DST RAM(FILE_OPERATION(FileBlock)),@ErrorDigits+1
    CLR @ErrorDigits
    CALL PutLineNumber
    ST @ErrorDigits+2,@ErrorDigits+1
    SRL @ErrorDigits+1,5
    CALL PutLineNumber

    MaybeLine:
    CLOG FLAG_COMMAND,@BasicFlags
    BR Scroll
    DCZ @ProgramRuns
    BS Scroll
    DCH InputRow+21,@ScreenPlace
    BR PutIn
    CALL ProgramEntries::Scroll
    DST InputRow+4,@ScreenPlace

    PutIn:
    DST ('I' + SCREEN_OFFSET) * $0100 + 'N' + SCREEN_OFFSET,RAM(1(ScreenPlace))
    DADD 4,@ScreenPlace
    ST @CurrentToken,@SavedToken
    CALL ProgramEntries::ShowNumber
    ST @SavedToken,@CurrentToken

    Scroll:
    B ProgramEntries::Scroll
.endproc

;; Shows an error's message, whose address follows the call. For a command that is all. A statement also ends, and
;; the functions' items leave the value stack. A program's files are closed, and its loops leave the stack too. In the
;; TI-99/4's Equation Calculator it returns to the caller of what failed, with <BasicError> set.
.proc ShowError
    FETCH @MessageAddress
    FETCH @MessageAddress+1

    ; After an error in a DEF that is scanned, its parameter leaves the symbols
    DCEQ CrunchBuffer,@SymbolTable
    BR ShowIt
    DST RAM(CrunchBuffer+SYMBOL_LINK),@SymbolTable

    ShowIt:
    CLOG FLAG_COMMAND,@BasicFlags
    BR Star
    ST EMPTY_STACK + 2,@SubroutineStack

    Star:
.if TI99_4
    CZ @CalculatorRuns
    BR LineOnly
    CALL ProgramEntries::Scroll
    BR PutStar

    LineOnly:
    CALL ToClearRow

    PutStar:
.else
    CALL ProgramEntries::Scroll
.endif
    ST '*' + SCREEN_OFFSET,RAM(InputRow+2)
    CALL ShowWarning::ShowMessage
.if TI99_4
    CZ @CalculatorRuns
    BR NextItem
.endif
    CLOG FLAG_COMMAND,@BasicFlags
    BR ReadInteger::Return
    CALL BasicEntries::Screen
    DCZ @ProgramRuns
    BS CheckGrom
    DCLR @ProgramRuns
    CALL FileEntries::CloseFiles
    DDEC @ProgramRuns

    CheckGrom:
    CZ @GromFlag
    BR SkipSpaces::LineEnds                 ; the program in GROM ends

    NextItem:
    ; The value stack's items for functions go, so that their parameters do
    DCH @ValueStackBase,@ValueStack
    BR Emptied
    CGT TYPE_STRING,RAM(2(ValueStack))
    BS MaybeParameter
    XML POP_VALUE
    BR NextItem

    MaybeParameter:
    CEQ PARAMETER_MARK,RAM(2(ValueStack))
    BR Emptied
    DCLR @StringAddress
    CALL ProgramEntries::EndFunction
    BR NextItem

    Emptied:
.if TI99_4
    CZ @CalculatorRuns
    BS InBasic
    ST $FF,@BasicError
    RTN

    InBasic:
.endif
    DCZ @ProgramRuns
    BS Return
    DST @ValueStackBase,@ValueStack

    Return:
    BR BasicEntries::CommandLoop
.endproc

;; Shows a line of the program, or puts it in a file's records.
;;
;; In: ListLine::EditedLine = the line's address in the table; OutputColumn, LastColumn, ListLine::OutputPlace = as for
;; <PutListed>.
.proc ListLine
    OutputPlace = $08
    EditedLine = $14
    CharactersLeft = $4A
    WordList = $4A
    AfterWord = $4C
    SpaceBefore = $4D
    WordSize = $4E
    ListedToken = $50
    WordPlace = $52
    LastListed = $54
    ListedNumber = $5E

    CALL FileEntries::EndLine
    DST RAM(@EditedLine),@ListedNumber
    CALL ListNumber

    ; A space after the line's number, which is where <EditLine> starts
    DST @OutputPlace,@ScreenPlace
    DINC @ScreenPlace
    DST RAM(2(EditedLine)),@ProgramPointer
    AND $7F,@ProgramPointer

    NewWord:
    ; A space goes between two names, numbers or words, but not beside an operator, and always after a statement's word
    DST ' ',@AfterWord

    NextToken:
    CALL GetProgramToken
    BS ReadOption::Done
    CZ @SpaceBefore
    BS Kind
    EX @CurrentToken,@SpaceBefore
    CALL PutListed
    EX @CurrentToken,@SpaceBefore

    Kind:
    CLR @SpaceBefore
    CHE TOKEN_COMMA,@CurrentToken
    BR IsWord
    CHE TOKEN_UNQUOTED,@CurrentToken
    BR KeepWord

    IsWord:
    ST ' ',@SpaceBefore
    CZ @AfterWord
    BS KeepWord
    CEQ ' ',@LastListed
    BS KeepWord
    ST @CurrentToken,@AfterWord
    ST ' ',@CurrentToken
    CALL PutListed
    ST @AfterWord,@CurrentToken

    KeepWord:
    EX @SpaceBefore,@AfterWord
    CLOG $80,@CurrentToken
    BR IsToken

    NameCharacter:
    ; A variable's name
    CALL PutAndGetToken
    BS ReadOption::Done
    CLOG $80,@CurrentToken
    BS NameCharacter
    BR Kind

    IsToken:
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BS TextFollows
    CEQ TOKEN_QUOTED,@CurrentToken
    BR MaybeNumber
    CALL PutListedQuote

    TextFollows:
    XML GET_TOKEN
    ST @CurrentToken,@CharactersLeft

    NextCharacter:
    CZ @CharactersLeft
    BS TextEnds
    XML GET_TOKEN
    CZ @AfterWord
    BR PutIt

    ; A quote in a string is shown twice
    CEQ '"',@CurrentToken
    BR PutIt
    CALL PutListed

    PutIt:
    CALL PutListed
    DEC @CharactersLeft
    BR NextCharacter

    TextEnds:
    CZ @AfterWord
    BR NoSpace
.if TI99_4
    CALL PutListedQuote
    BR NoSpace
.else
    CALL PutListedQuote
    ST ' ',@AfterWord
    BR NoSpace
.endif

    MaybeNumber:
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR FindToken
    XML GET_TOKEN
    ST @CurrentToken,@ListedNumber
    XML GET_TOKEN
    ST @CurrentToken,@ListedNumber+1
    CALL ListNumber
    BR NoSpace

    FindToken:
    ; The word of the token, in the lists from the shortest words on
    DCLR @WordList
    DST 1,@WordSize

    NextList:
    MOVE 2,ROM(WordLists(WordList)),@WordPlace

    NextEntry:
    DADD @WordSize,@WordPlace
    MOVE 2,ROM(0(WordPlace)),@ListedToken
    CEQ @CurrentToken,@ListedToken
    BS Found
    DINC @WordPlace
    CEQ END_OF_WORDS,@ListedToken+1
    BR NextEntry
    DINCT @WordList
    DINC @WordSize
    BR NextList

    Found:
    DSUB @WordSize,@WordPlace
    ST @CurrentToken,@WordList

    PutWord:
    MOVE 1,ROM(0(WordPlace)),@CurrentToken
    CALL PutListed
    DINC @WordPlace
    DEC @WordSize+1
    BR PutWord
    CHE $B3,@WordList
    BR NewWord
    CEQ TOKEN_FILE,@WordList
    BR NoSpace
    CLR @AfterWord

    NoSpace:
    CLR @SpaceBefore
    BR NextToken
.endproc

;; Reads a line number if there is one.
;;
;; In: CurrentToken = a character; ReadOption::Separator = what may follow the number.
;; Out: ProgramRuns = the number; ReadOption::DigitCount = 0 if there is none; ReadOption::OtherFollows = 0 if
;; <ReadOption::Separator> follows.
.proc ReadOption
    OtherFollows = $00
    Separator = $08
    DigitCount = $0C

    CLR @OtherFollows
    CLR @DigitCount
    CHE '0',@CurrentToken
    BR CheckSeparator
    CGT '9',@CurrentToken
    BS CheckSeparator
    CALL ReadLineNumber

    CheckSeparator:
    CEQ @Separator,@CurrentToken
    BS Done
    INC @OtherFollows

    Done:
    RTN
.endproc

;; Reads a line's number, or shows BAD LINE NUMBER for 0 or more than 32767. A mistake: it takes 65537 to 65539 for 1 to
;; 3, as it misses the last digit's carry.
;;
;; In: CurrentToken = the first digit.
;; Out: ProgramRuns = the number; Fac = the same.
.proc ReadLineNumber
    Digit = $00
    DigitCount = $0C

    DCLR @Fac

    NextDigit:
    ST @CurrentToken,@Digit+1
    SUB '0',@Digit+1
    CHE 9 + 1,@Digit+1
    BS End
    DMUL $A,@Fac
    CZ @Fac+1
    BR BadLineNumber
    DST @ValueType,@Fac
    CLR @Digit
    DADD @Digit,@Fac
    INC @DigitCount
    CGE 0,@Fac
    BR BadLineNumber
    CALL GetCharacter
    BR NextDigit

    End:
    DST @Fac,@ProgramRuns
    DCZ @Fac
    BS BadLineNumber
    RTN
.endproc

.proc BadLineNumber
    CALL ProgramEntries::Scroll
    DCLR @ProgramRuns
    CALL ShowError
    .dbyt MessageBadLineNumber

    Next:
    BR BasicEntries::NextLine
.endproc

;; Checks that a command has nothing more.
.proc EndOptions
    CALL SkipSpaces
    BR ReadOptions::Bad
    RTN
.endproc

;; <PutListed>, and then <GetProgramToken>.
.proc PutAndGetToken
    CALL PutListed
.endproc

;; Gets the program's next token.
;;
;; Out: CurrentToken = the byte; GplStatus = the condition, set at the line's end.
.proc GetProgramToken
    XML GET_TOKEN
    CZ @CurrentToken
    RTNC

.if TI99_4
    ; Nothing comes here
    DCEQ @FirstLine,@LastLine
    BS BasicEntries::CommandLoop
.endif
.endproc

;; Finds a line in the line number table.
;;
;; In: ProgramRuns = the number.
;; Out: LinePointer = the line, or else the first after it, or without one the last line; GplStatus = the condition, set
;; if it is the line.
.proc FindLine
    DST @LastLine,@LinePointer
    DSUB 3,@LinePointer

    NextLine:
    DCHE @ProgramRuns,RAM(@LinePointer)
    BR NotIt
    DCEQ @ProgramRuns,RAM(@LinePointer)
    RTNC

    NotIt:
    DSUB 4,@LinePointer
    DCHE @FirstLine,@LinePointer
    BS NextLine
    DST @FirstLine,@LinePointer
    RTN
.endproc

;; Changes a number to digits.
;;
;; In: NumberToDigits::Quotient = the number, in a word.
;; Out: NumberToDigits::DigitPlace = the scratchpad's address of its digits; NumberToDigits::DigitsLeft = how many there
;; are.
.proc NumberToDigits
    Dividend = $5C
    Quotient = $5E
    DigitsLeft = $61
    DigitPlace = $67

    CLR @DigitsLeft
    ST $67,@DigitPlace

    NextDigit:
    DCLR @Dividend
    DEC @DigitPlace
    DDIV $A,@Dividend
    ADD '0',@Quotient+1
    ST @Quotient+1,*DigitPlace
    DST @Dividend,@Quotient
    INC @DigitsLeft
    DCZ @Quotient
    BR NextDigit
    RTN
.endproc

;; Shows a number with <PutListed>.
;;
;; In: Arg = the number, in its second word.
.proc ListNumber
    DigitsLeft = $61
    DigitPlace = $67

    CALL NumberToDigits

    NextDigit:
    ST *DigitPlace,@CurrentToken
    CALL PutListed
    INC @DigitPlace
    DEC @DigitsLeft
    BR NextDigit
    RTN
.endproc

Unused2FAB:
    .byte $BD, $5E, $B0, $02

;; Shows a number at <ScreenPlace>.
;;
;; In: Arg = the number, in its second word.
.proc PutLineNumber
    DigitsLeft = $61
    DigitPlace = $67

    CALL NumberToDigits

    NextDigit:
    ST *DigitPlace,RAM(@ScreenPlace)
    ADD SCREEN_OFFSET,RAM(@ScreenPlace)
    DINC @ScreenPlace
    INC @DigitPlace
    DEC @DigitsLeft
    BR NextDigit
    RTN
.endproc

;; Goes to the program's next line.
;;
;; In: LinePointer = the place of the line's text's address in the table.
;; Out: LinePointer = the place of the next line's text's address; ProgramPointer = the byte after its first token;
;; CurrentToken = that token.
.proc NextProgramLine
    DSUB 4,@LinePointer
    CZ @GromFlag
    BR InGrom
    DST RAM(@LinePointer),@ProgramPointer
    AND $7F,@ProgramPointer
    BR GetToken

    InGrom:
    MOVE 2,ROM(0(LinePointer)),@ProgramPointer

    GetToken:
    XML GET_TOKEN
    RTN
.endproc

.proc PutListedQuote
    ST '"',@CurrentToken
.endproc

;; Shows a character of a listed line, or writes it to a file. A full row or record is written before it.
;;
;; In: CurrentToken = the character.
;; Out: PutListed::LastListed = the character.
.proc PutListed
    OutputColumn = $06
    LastColumn = $07
    OutputPlace = $08
    CharacterOffset = $17
    LastListed = $54

    CH @LastColumn,@OutputColumn
    BR Put
    CALL FileEntries::EndLine
    DSUB SCREEN_COLUMNS,@ScreenPlace

    Put:
    ST @CharacterOffset,RAM(@OutputPlace)
    ADD @CurrentToken,RAM(@OutputPlace)
    DINC @OutputPlace
    INC @OutputColumn
    ST @CurrentToken,@LastListed
    RTN
.endproc

;; Scans the program before it runs, or the statement that was typed: makes the symbols of its variables, arrays and
;; functions, and checks FOR and NEXT, OPTION BASE and the parentheses of arrays. Then it starts the program.
;;
;; The place of an array's subscripts on the data stack is used to find their count.
.proc ScanProgram
    ParameterName = $00
    DefaultSubscript = $06
    LastEntry = $12
    ScanFlags = $16
    LoopDepth = $17

    DST 10,@DefaultSubscript
    AND .lobyte(~FLAG_COMMAND),@BasicFlags
    DCZ @ProgramRuns
    BR Lines

    ; A statement that was typed
    DST CrunchBuffer,@ProgramPointer
    XML GET_TOKEN
.if TI99_4
    CZ @CalculatorRuns
    BR ScanTyped
    CALL ProgramEntries::Scroll

    ScanTyped:
.else
    CALL ProgramEntries::Scroll
.endif
    ST SCAN_COMMAND,@ScanFlags
    CALL Statement
    BR Run

    Lines:
    CALL ScanLines

    ; What else the flags say is over, and the random numbers start again
    AND FLAG_TRACE,@BasicFlags
    DST RANDOM_START,@RandomSeed

    Run:
    B ProgramEntries::Start

    ScanLines:
.if TI99_4
    CLR @LoopDepth
    DST @LastLine,@LinePointer
.else
    DCLR @ScanFlags
    DST @LastLine,@LinePointer
.endif
    DADD 3,@LinePointer
    DCLR @SymbolTable
.if TI99_4
    CZ @GromFlag
    BR InGrom
    DST @FirstLine,@FreeEnd
    BR HaveEnd

    InGrom:
    DST @MemoryTop,@FreeEnd

    HaveEnd:
.else
    DST @FirstLine,@FreeEnd
    CZ @GromFlag
    BS NoGrom
    DST @MemoryTop,@FreeEnd

    NoGrom:
.endif
    CLR @OptionBase
    DDEC @FreeEnd
    DST @FreeEnd,@StringTop
    DDEC @StringTop
    DST @StringTop,@ValueStackLimit
    OR FLAG_SCAN,@BasicFlags
.if TI99_4
    CLR @ScanFlags
.endif
    DST @FirstLine,@LastEntry
    DINCT @LastEntry

    NextLine:
    DCEQ @LastEntry,@LinePointer
    BR ReadLine

    ; A FOR without NEXT
    CZ @LoopDepth
    BS Done

    LoopIsOpen:
    DCLR @ProgramRuns

    ForNextError:
    CALL ShowError
    .dbyt MessageForNextError

    Done:
    RTN

    ReadLine:
    CALL NextProgramLine
    AND SCAN_ARRAY,@ScanFlags

    Statement:
    ; DIM: the arrays, with commas between them
    CEQ TOKEN_DIM,@CurrentToken
    BR NotDim

    NextArray:
    CALL EnterSymbol
    CEQ TOKEN_COMMA,@CurrentToken
    BS NextArray
    BR StatementEnds

    BadName:
    CALL ShowError
    .dbyt MessageBadName

    NotDim:
    CEQ TOKEN_OPTION,@CurrentToken
    BR NotOption

    ; OPTION BASE, which has to be before any array
    CALL CheckProgram
    CALL GetNeededToken
    CLOG SCAN_ARRAY,@ScanFlags
    BR NotAllowed
    CALL Expect
    .byte TOKEN_BASE
    CALL Expect
    .byte TOKEN_UNQUOTED
    CALL Expect
    .byte 1                                 ; a number of one digit
    CLR @OptionBase
    SUB '0',@CurrentToken
    BS BaseGiven
    DEC @CurrentToken
    BR Incorrect
    INC @OptionBase

    BaseGiven:
    OR SCAN_ARRAY,@ScanFlags
    XML GET_TOKEN

    StatementEnds:
    CZ @CurrentToken
    BR Incorrect

    LineDone:
    CLOG SCAN_COMMAND,@ScanFlags
    BS NextLine

    Return:
    RTN

    ;; Checks for the token that follows the call, and gets the next.
    Expect:
    FETCH @Fac
    CEQ @Fac,@CurrentToken
    BS GetNeededToken

    Incorrect:
    CALL ShowError
    .dbyt MessageIncorrectStatement

    NotOption:
    CEQ TOKEN_DEF,@CurrentToken
    BR NotDef

    ; DEF: the function's symbol, and its parameter's for its expression only
    CALL CheckProgram
    OR SCAN_FUNCTION | SCAN_USE,@ScanFlags
    CALL EnterSymbol
    CLOG SUBSCRIPT_COUNT,RAM(@SymbolTable)
    BS WithoutParameter
    OR SCAN_USE,@ScanFlags
    OR FLAG_PARAMETER,@BasicFlags
    CALL EnterSymbol::FirstCharacter
    AND .lobyte(~FLAG_PARAMETER),@BasicFlags
    CALL Expect
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL Expect
    .byte TOKEN_EQUAL

    ; The parameter's symbol and its name go to <CrunchBuffer>, before the others
    MOVE 42,RAM(@SymbolTable),RAM(CrunchBuffer)
    DST RAM(CrunchBuffer+SYMBOL_NAME),@ParameterName
    CZ @GromFlag
    BS UnlinkParameter
    DSUB @SymbolTable,@ParameterName
    DADD CrunchBuffer,@ParameterName
    DST @ParameterName,RAM(CrunchBuffer+SYMBOL_NAME)

    UnlinkParameter:
    DST RAM(SYMBOL_LINK(SymbolTable)),@FreeEnd
    DST CrunchBuffer,@SymbolTable
    DDEC @FreeEnd

    NextInFunction:
    CZ @CurrentToken
    BS FunctionDone
    CLOG $80,@CurrentToken
    BS FunctionName
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BS FunctionText
    CEQ TOKEN_QUOTED,@CurrentToken
    BS FunctionText
    XML GET_TOKEN
    BR NextInFunction

    FunctionName:
    OR SCAN_USE,@ScanFlags
    CALL EnterSymbol::FromName

    ; A new symbol comes before the parameter's in the list: it goes behind it
    DCEQ CrunchBuffer,@SymbolTable
    BS NextInFunction
    DST RAM(CrunchBuffer+SYMBOL_LINK),RAM(SYMBOL_LINK(SymbolTable))
    DST @SymbolTable,RAM(CrunchBuffer+SYMBOL_LINK)
    DST CrunchBuffer,@SymbolTable
    BR NextInFunction

    FunctionText:
    CALL SkipText
    XML GET_TOKEN
    BR NextInFunction

    FunctionDone:
    DST RAM(CrunchBuffer+SYMBOL_LINK),@SymbolTable
    BR LineDone

    NotDef:
    CEQ TOKEN_REM,@CurrentToken
    BS LineDone
    CEQ TOKEN_INPUT,@CurrentToken
    BS ProgramOnly
    CEQ TOKEN_DATA,@CurrentToken
    BR NotData
    CALL CheckProgram
    BR NextLine

    NotData:
    CEQ TOKEN_GOSUB,@CurrentToken
    BS ProgramOnly
    CEQ TOKEN_FOR,@CurrentToken
    BR NotFor
    INC @LoopDepth
    BR ProgramOnly

    WithoutParameter:
    CALL Expect
    .byte TOKEN_EQUAL

    ;; The rest of a statement: its names, and the statements in it.
    NextToken:
    CZ @CurrentToken
    BS LineDone
    CLOG $80,@CurrentToken
    BS IsName
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BS IsText
    CEQ TOKEN_QUOTED,@CurrentToken
    BS IsText
    CALL SkipToken
    BR NextToken

    IsName:
    OR SCAN_USE,@ScanFlags
    CALL EnterSymbol::FromName
    BR NextToken

    IsText:
    CALL SkipText
    XML GET_TOKEN
    BR NextToken

    NotFor:
    CEQ TOKEN_NEXT,@CurrentToken
    BR NotNext
    CALL CheckProgram
    DEC @LoopDepth
    CGE 0,@LoopDepth
    BR ForNextError
    BR NextToken

    NotNext:
    ; These have to be in a program
    CEQ TOKEN_RETURN,@CurrentToken
    BS ProgramOnly
    CEQ TOKEN_ON,@CurrentToken
    BS ProgramOnly
    CEQ TOKEN_IF,@CurrentToken
    BS ProgramOnly
    CEQ TOKEN_GO,@CurrentToken
    BS ProgramOnly
    CEQ TOKEN_GOTO,@CurrentToken
    BR NextToken

    ProgramOnly:
    CALL CheckProgram
    BR NextToken

    ;; Shows CAN'T DO THAT for a statement that was typed.
    CheckProgram:
    CLOG SCAN_COMMAND,@ScanFlags
    BS Return

    NotAllowed:
    CALL ShowError
    .dbyt MessageCantDoThat

    SkipToken:
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR GetToken
    DINCT @ProgramPointer

    GetToken:
    XML GET_TOKEN
    RTN
.endproc

;; Makes the symbol of the name in the program, if there isn't one, and checks that it is used as before.
;;
;; <EnterSymbol::Enter> makes one of the length in <NameLength>, 0 for a function without a parameter, and
;; <EnterSymbol::FromName> has the name's first character
;; already.
;;
;; In: EnterSymbol::ScanFlags = the SCAN_ flags.
;; Out: SymbolTable = the symbol, if it is new; CurrentToken = the token after the name, for DIM
;; after its subscripts, and for the use of a new array or function the one after the left parenthesis. For the use of a
;; known one it is the right parenthesis, and <ProgramPointer> is after the left one.
.proc EnterSymbol
    Depth = $00
    OldCount = $00
    SubscriptCount = $00
    CopiedLength = $00
    Product = $02
    ProductLow = $04
    DefaultSubscript = $06
    Base = $08
    NameStart = $0C
    AfterName = $0E
    SubscriptEnd = $10
    SymbolSize = $14
    ScanFlags = $16
    FunctionPlace = $6C

    CALL GetNeededToken

    FirstCharacter:
    CLOG $80,@CurrentToken
    BR ScanProgram::Incorrect

    FromName:
    ; The name goes to <Fac>
    ST Fac - 1,@NameLength
    DST @ProgramPointer,@NameStart
    DDEC @NameStart

    NextCharacter:
    CEQ Fac + 14,@NameLength
    BS ScanProgram::BadName
    INC @NameLength
    ST @CurrentToken,*NameLength
    XML GET_TOKEN
.if TI99_4
    CZ @CurrentToken
    BS HaveName
    CLOG $80,@CurrentToken
    BS NextCharacter

    HaveName:
    DST @ProgramPointer,@FunctionPlace
.else
    CGT 0,@CurrentToken
    BS NextCharacter
    DST @ProgramPointer,@FunctionPlace
.endif
    DDEC @FunctionPlace
    CEQ '$',*NameLength
    BR NameEnds
    OR SCAN_STRING,@ScanFlags

    NameEnds:
    SUB Fac,@NameLength
    INC @NameLength
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BS Array
    CLOG SCAN_USE,@ScanFlags
    BR Simple
    CLOG SCAN_FUNCTION,@ScanFlags
    BS ScanProgram::Incorrect

    Simple:
    DDEC @ProgramPointer

    Enter:
    DST @ProgramPointer,@AfterName
    CLR @SUBSCRIPTS+1
    ST SUBSCRIPTS + 1,@SubscriptEnd
    CLOG FLAG_PARAMETER,@BasicFlags
    BR New
    XML FIND_SYMBOL
    BR New
    DINC @ProgramPointer

    Known:
    ; The name has a symbol: DIM and DEF can't be for it, and the count of subscripts has to be the same
    CLOG SCAN_USE,@ScanFlags
    BS NameConflict
    ST RAM(@Fac),@OldCount
    CLOG SCAN_FUNCTION,@ScanFlags
    BR NameConflict
    AND SUBSCRIPT_COUNT,@OldCount
    CEQ @OldCount,*SubscriptEnd
    BR NameConflict
    AND SCAN_COMMAND | SCAN_ARRAY,@ScanFlags
    RTN

    New:
    MOVE 16,@Fac,@Arg
    DST SYMBOL_VALUE + 8,@SymbolSize
    CLOG SCAN_STRING | SCAN_FUNCTION,@ScanFlags
    BS Allocate
    BR Short

    Array:
    DST @ProgramPointer,@AfterName
    ST SUBSCRIPTS,@DataStack
    MOVE 16,@Fac,@Arg

    ; DIM gives the last subscripts; in a use, only their count is of interest
    CLOG SCAN_USE | SCAN_FUNCTION,@ScanFlags
    BR Used

    NextSubscript:
    XML GET_TOKEN
    CALL ScanProgram::Expect
    .byte TOKEN_UNQUOTED
    CALL ReadInteger
    BS BadSize
    CZ @Fac
    BR PushSubscript
    CHE @OptionBase,@Fac+1
    BS PushSubscript

    BadSize:
    CALL ShowError
    .dbyt MessageBadValue

    PushSubscript:
    PUSH @Fac+1
    PUSH @Fac

    ; Three at most
    CH SUBSCRIPTS + 3 * 2,@DataStack
    BS ScanProgram::Incorrect
    CEQ TOKEN_COMMA,@CurrentToken
    BS NextSubscript
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR ScanProgram::Incorrect
    BR CountSubscripts

    Used:
    ST 1,@Depth

    NextInside:
    CALL GetNeededToken
    CLOG $80,@CurrentToken
    BS NextInside
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Close
    CLOG SCAN_FUNCTION,@ScanFlags
    BR ScanProgram::Incorrect
    CEQ TOKEN_QUOTED,@CurrentToken
    BS InsideText
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BS Deeper
    CEQ TOKEN_COMMA,@CurrentToken
    BR NextInside
    CGT 1,@Depth
    BS NextInside

    ; Each has room for the subscripts to 10
    PUSH @DefaultSubscript+1
    PUSH @DefaultSubscript
    CH SUBSCRIPTS + 3 * 2,@DataStack
    BS ScanProgram::Incorrect
    BR NextInside

    InsideText:
    CALL SkipText
    BR NextInside

    Deeper:
    INC @Depth
    BR NextInside

    NameConflict:
    CALL ShowError
    .dbyt MessageNameConflict

    Close:
    DEC @Depth
    BR NextInside
    PUSH @DefaultSubscript+1
    PUSH @DefaultSubscript

    CountSubscripts:
    ST @DataStack,@SubscriptCount
    SUB SUBSCRIPTS,@SubscriptCount
    SRL @SubscriptCount,1
    CGT 3,@SubscriptCount
    BS ScanProgram::Incorrect
    PUSH @SubscriptCount
    ST @DataStack,@SubscriptEnd
    MOVE 16,@Arg,@Fac
    XML FIND_SYMBOL
    BR NewArray
    DST @AfterName,@ProgramPointer
    BR Known

    NewArray:
    CLOG SCAN_FUNCTION,@ScanFlags
    BR Short

    ; The product of the subscripts, each with 1 more for a base of 0
    ST @DataStack,@SubscriptEnd
.if TI99_4
    ST *GplStatus,@Fac
    ST *GplStatus,@Fac
.else
    DEC @DataStack
    ST *GplStatus,@Fac
.endif
    ST *GplStatus,@Fac+1
    DINC @Fac
    CLR @Base
    ST @OptionBase,@Base+1
    DSUB @Base,@Fac
    DST @Fac,@SymbolSize
    B MaybeAll

    Multiply:
    ST *GplStatus,@Fac
    ST *GplStatus,@Fac+1
    DINC @Fac
    DSUB @Base,@Fac
    DST @SymbolSize,@Product
    DMUL @Fac,@Product
    DCZ @Product
    BR MemoryFull
    DST @ProductLow,@SymbolSize

    MaybeAll:
    CEQ SUBSCRIPTS,@DataStack
    BR Multiply

    ; Eight bytes for a number, two for a string, after the subscripts and the symbol's six
    CLOG SCAN_STRING,@ScanFlags
    BS Numbers
    CLOG $E0,@SymbolSize
    BR MemoryFull
    DSLL @SymbolSize,1
    BR AddHeader

    Numbers:
    CLOG $F0,@SymbolSize
    BR MemoryFull
    DSLL @SymbolSize,3

    AddHeader:
    DADD SYMBOL_VALUE,@SymbolSize
    CLR @Fac
    ST *SubscriptEnd,@Fac+1
    SLL @Fac+1,1
    DADD @Fac,@SymbolSize
    BR Allocate

    Short:
    DST SYMBOL_VALUE + 2,@SymbolSize

    Allocate:
    ; The name is copied if it isn't in the program's text in VDP RAM
    CZ @GromFlag
    BR CopyName
    CLOG SCAN_COMMAND,@ScanFlags
    BS NameReady

    CopyName:
    CZ @Arg+15
    BS NameReady
    CLR @CopiedLength
    ST @Arg+15,@CopiedLength+1
    DST @CopiedLength,@Fac
    CALL GetMemory
    DSUB @CopiedLength,@FreeEnd
.if TI99_4
    MOVE @CopiedLength,@Arg,RAM(1(FreeEnd))
    DST @FreeEnd,@NameStart
    DINC @NameStart
.else
    DST @FreeEnd,@NameStart
    DINC @NameStart
    MOVE @CopiedLength,@Arg,RAM(@NameStart)
.endif

    NameReady:
    DST @SymbolSize,@Fac
    CALL GetMemory
    CLR @Fac
    CLOG SCAN_STRING,@ScanFlags
    BS NotString
    OR SYMBOL_STRING,@Fac

    NotString:
    CLOG SCAN_FUNCTION,@ScanFlags
    BS NotFunction
    OR SYMBOL_FUNCTION,@Fac

    NotFunction:
    ST @SubscriptEnd,@DataStack
    ST *GplStatus,@StringLength
    CZ @StringLength
    BS Fill
    OR @StringLength,@Fac
    CLOG SCAN_FUNCTION,@ScanFlags
    BR Fill
    OR SCAN_ARRAY,@ScanFlags

    Fill:
    ST @Arg+15,@Fac+1
    DST @SymbolTable,@ValueType
    DST @NameStart,@StringAddress
    DSUB @SymbolSize,@FreeEnd
    DINC @FreeEnd
    MOVE SYMBOL_VALUE,@Fac,RAM(@FreeEnd)
    DST @FreeEnd,@SymbolTable
    CLOG FLAG_PARAMETER,@BasicFlags
    BR Value
    DST @SymbolTable,RAM(ProgramSymbols)

    Value:
    DADD SYMBOL_VALUE,@FreeEnd
    CLOG SCAN_FUNCTION,@ScanFlags
    BR FunctionText
    CH SUBSCRIPTS,@DataStack
    BR Clear

    ; An array's subscripts, and then zeros for the values
    ST SUBSCRIPTS,@DataStack

    NextStored:
    INC @DataStack
    CHE @SubscriptEnd,@DataStack
    BS Clear
    ST *DataStack,RAM(1(FreeEnd))
    INC @DataStack
    ST *DataStack,RAM(@FreeEnd)
.if TI99_4
    DINCT @FreeEnd
    DDECT @SymbolSize
    B NextStored
.else
    DDECT @SymbolSize
    DINCT @FreeEnd
    BR NextStored
.endif

    FunctionText:
    DST @FunctionPlace,RAM(@FreeEnd)
    BR Done

    Clear:
    DSUB SYMBOL_VALUE + 1,@SymbolSize
    CLR RAM(@FreeEnd)
    MOVE @SymbolSize,RAM(@FreeEnd),RAM(1(FreeEnd))

    Done:
    DST @SymbolTable,@FreeEnd
    DDEC @FreeEnd
    AND SCAN_USE | SCAN_ARRAY | SCAN_COMMAND,@ScanFlags
    CLOG SCAN_USE,@ScanFlags
    BS GetToken
    DST @AfterName,@ProgramPointer

    GetToken:
    XML GET_TOKEN
    RTN
.endproc

.proc MemoryFull
    CALL ShowError
    .dbyt MessageMemoryFull
.endproc

;; Checks whether a character may be in a name: a digit, a capital, @, [, \, ] or _. The TI-99/4A's takes a small letter
;; too, and makes it a capital.
;;
;; In: CurrentToken = the character.
;; Out: CurrentToken = the character, on the TI-99/4A a capital for a small letter; GplStatus = the condition,
;; set if it may.
.proc CheckNameCharacter
    CHE '0',@CurrentToken
    BR NotDigit
.if TI99_4
    CGT '9',@CurrentToken
    BR SkipSpaces::LineEnds
.else
    CHE '9' + 1,@CurrentToken
    BR SkipSpaces::LineEnds
.endif

    NotDigit:
    CHE '@',@CurrentToken
.if TI99_4
    BR MaybeUnderline
    CGT ']',@CurrentToken
    BR SkipSpaces::LineEnds

    MaybeUnderline:
    CEQ '_',@CurrentToken
    BS SkipSpaces::LineEnds
.else
    BR MaybeSmall
    CHE '^',@CurrentToken
    BR SkipSpaces::LineEnds

    MaybeSmall:
    CHE '_',@CurrentToken
    BR NotInName
    CHE 'a',@CurrentToken
    BR MaybeAccent
    CHE 'z' + 1,@CurrentToken
    BS MaybeAccent
    SUB 'a' - 'A',@CurrentToken

    MaybeAccent:
    CEQ '`',@CurrentToken
    BS NotInName
    CHE 'z' + 1,@CurrentToken
    BR SkipSpaces::LineEnds
.endif

    NotInName:
    RTN
.endproc

;; Gets the program's next token, or shows INCORRECT STATEMENT at the statement's end.
.proc GetNeededToken
    XML GET_TOKEN
    CZ @CurrentToken
    BS ScanProgram::Incorrect
    RTN
.endproc

;; Skips a <TOKEN_QUOTED>'s or a <TOKEN_UNQUOTED>'s text.
.proc SkipText
    SkippedSize = $08

    XML GET_TOKEN
    DCLR @SkippedSize
    ST @CurrentToken,@SkippedSize+1
    DADD @SkippedSize,@ProgramPointer

    Done:
    RTN
.endproc

;; Makes room for a symbol or a file: moves the strings down if there is no room above them.
;;
;; In: Fac = how many bytes.
.proc GetMemory
    Available = $4C
    MovedBytes = $4C
    StringEnd = $4C
    Needed = $4E
    OldLimit = $4E
    StringBytes = $4E

    DST @Fac,@Needed
    DST @FreeEnd,@Available
    DSUB @StringTop,@Available
    DCGE @Fac,@Available
.if TI99_4
    BS Done
.else
    BS SkipText::Done
.endif
    DSUB @Available,@Fac

    ; The value stack keeps 64 bytes. The strings that aren't used any more go first if there is no room
    DST @ValueStackLimit,@Available
    DSUB @ValueStack,@Available
    DSUB 64,@Available
    DCGE @Fac,@Available
    BS Move
    CALL ProgramEntries::Collect
    DST @ValueStackLimit,@Available
    DSUB @ValueStack,@Available
    DSUB 64,@Available
    DST @Needed,@Fac
    DCGE @Fac,@Available
    BR MemoryFull

    Move:
    DST @StringTop,@MovedBytes
    DSUB @ValueStackLimit,@MovedBytes
    DST @ValueStackLimit,@OldLimit
    DSUB @Fac,@ValueStackLimit
    DCZ @MovedBytes
    BS Moved
    MOVE @MovedBytes,RAM(1(OldLimit)),RAM(1(ValueStackLimit))

    Moved:
    DSUB @Fac,@StringTop
    DST @StringTop,@StringEnd
    CLR @StringBytes

    NextString:
    ST RAM(@StringEnd),@StringBytes+1
    DCHE @StringEnd,@ValueStackLimit
.if TI99_4
    BS Done
.else
    BS SkipText::Done
.endif

    ; The variables of the strings get the new addresses
    DSUB @StringBytes,@StringEnd
    DCZ RAM(-3(StringEnd))
    BS Free
    DST RAM(-3(StringEnd)),@Fac
    DST @StringEnd,RAM(@Fac)

    Free:
    DSUB 4,@StringEnd
    BR NextString

.if TI99_4
    Done:
.endif
    RTN
.endproc

.if TI99_4
Unused350B:
    .byte $00, $00, $00, $00, $00
.else
Unused350C:
    .byte $00, $00, $00, $00
.endif

.proc ToIncorrectStatement
    B ReportError::Incorrect

    ToMemoryFull:
    B ReportError::MemoryFull

    ToBadValue:
    B BadValue

    ToMismatch:
    B StringNumberMismatch
.endproc

;; CALL CLEAR: clears the screen.
.proc CallClear
    CALL GetCallToken
    ALL BLANK
    ST 3,@ScreenColumn
    CALL EndSubprogram
.endproc

;; 111,834 in floating point. Divided by a tone's frequency, it gives the sound chip's count.
SoundClock:
    .byte $42, $0B, $12, $22, $00, $00, $00, $00

;; The sound list for a note: a table with the noise's volume, off unless there is one, for the note's time, and then
;; one that turns all off.
SilentList:
    .byte $01, $FF, $01, $04, $9F, $BF, $DF, $FF
    .byte $00

;; CALL SOUND: a duration, and up to three tones and a noise, each with its volume. It waits for the note before, unless
;; the duration is negative.
.proc CallSound
    ToneBytes = $00
    NoiseControl = $09
.if TI99_4
    VolumePlace = $0B
    TonePlace = $0C
.else
    TonePlace = $0A
    VolumePlace = $0B
    AfterVolumes = $0C
.endif
    LargestArgument = $10
    SentByte = $10

    MOVE 9,ROM(SilentList),RAM(SoundList)
    CALL StartArguments
    CGE 0,@Fac
    BS WithDuration
    DNEG @Fac
    DCLR @SoundTimer

    WithDuration:
    DST 4250,@LargestArgument
    CALL TakePositive

    ; From thousandths of a second to sixtieths, which count the VDP's interrupts (50 a second on a PAL console)
    DMUL 6,@Fac
    DDIV $64,@Fac
    CZ @Fac+1
    BR PutDuration
    INC @Fac+1

    PutDuration:
    ST @Fac+1,RAM(SoundList+2)
.if TI99_4
    MOVE 13,ROM(SoundBytes),@ToneBytes
.else
    MOVE 12,ROM(SoundBytes),@ToneBytes
.endif

    NextTone:
    CALL ReadArgument
    CALL CheckNumber
    CGE 0,@Fac
    BR Noise
    MOVE 8,ROM(SoundClock),@Arg
    XML FLOAT_DIVIDE
    DST 1023,@LargestArgument
    CALL TakeLimited
    DCHE 3,@Fac
    BR ToIncorrectStatement::ToBadValue

    ; The low four bits after the tone's number, and then the others
    DSRC @Fac,4
    SRL @Fac,4
    DOR @Fac,*TonePlace
    INCT @TonePlace
    CALL ReadVolume
    AND @Fac+1,*VolumePlace
    INC @VolumePlace

    MaybeMore:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Wait
    CEQ TOKEN_COMMA,@CurrentToken
    BR ToIncorrectStatement
    XML GET_TOKEN
.if TI99_4 = 0
    SRL @Fac,4
    CEQ 6,@AfterVolumes                     ; no use: the next compare sets the condition
.endif
    CEQ 6,@TonePlace                        ; all three tones are given?
    BR NextTone

    AfterThree:
    CALL ReadArgument
    CALL CheckNumber
    CGE 0,@Fac
    BS ToIncorrectStatement

    Noise:
    CEQ $FF,@NoiseControl                   ; there is no noise yet?
    BR ToIncorrectStatement
    DNEG @Fac
    DST 8,@LargestArgument
    CALL TakePositive
    DEC @Fac+1
    ST @Fac+1,@NoiseControl
    OR $E0,@NoiseControl
    CALL ReadVolume
    ST @Fac+1,RAM(SoundList+1)
    BR MaybeMore

    Wait:
    CLR @SentByte

    WaitNote:
    CZ @SoundTimer
    BS Send
    SCAN
    BR WaitNote
    CEQ KEY_CLEAR,@KeyCode
    BR WaitNote
    CZ @GromFlag
    BR WaitNote
    B DoService::Stop

    Send:
    ST *SentByte,@SoundPort
    INC @SentByte
    CEQ 10,@SentByte
    BR Send
    DST $3E2,@Fac
.if TI99_4
    IO @Fac,1
    B EndCall
.else
    IO @Fac,1
    BR EndCall
.endif
.endproc

;; CALL HCHAR: a character repeated to the right.
.proc CallHchar
    Character = $00

    CALL ReadCharacters
    DCZ @Fac
    BS RestoreColumn

    NextCharacter:
    FMT
    hstr 1, Character
    fend
    DDEC @Fac
    BR NextCharacter
.endproc

;; The end of HCHAR and VCHAR, and of the subprograms with <EndCall>.
.proc RestoreColumn
    PrintColumn = $02

    ST @PrintColumn,@ScreenColumn
.endproc

;; Checks for the right parenthesis, and goes on with the program.
.proc EndCall
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR ToIncorrectStatement
    XML GET_TOKEN
    CALL EndSubprogram
.endproc

;; CALL VCHAR: a character repeated down the screen, and then in the next column.
.proc CallVchar
    Character = $00

    CALL ReadCharacters
    DCZ @Fac
    BS RestoreColumn

    NextCharacter:
    FMT
    hstr 1, Character
    hmov 31
    fend
    DDEC @Fac
    BS RestoreColumn
    CZ @ScreenRow
    BR NextCharacter
    INC @ScreenColumn
    B NextCharacter
.endproc

;; CALL CHAR: a character's pattern, as text of hexadecimal digits. The characters from 128 on (the TI-99/4's from 96
;; on) have their patterns where the value stack is, which moves up for them.
.proc CallChar
    MoveFrom = $00
    PatternPlace = $04
    MoveTo = $06
    PatternByte = $0C
    LargestArgument = $10
.if TI99_4
    ByteNumber = $10
.else
    BytesLeft = $10
.endif
    DigitPlace = $11
    MoveCount = $5C
    Digit = $5C
    DigitText = $5E
    MoveDistance = $5E
    DigitCount = $60

    CALL StartArguments
    DST 159,@LargestArgument
    CALL TakeLimited
    DCHE 32,@Fac
    BR ToIncorrectStatement::ToBadValue
    DSLL @Fac,3
    DADD CharacterPatterns,@Fac
    DST @Fac,@PatternPlace
    PARSE TOKEN_RIGHT_PARENTHESIS
    CEQ $65,@ValueType
    BR ToIncorrectStatement::ToMismatch
    DCGT @ValueStackBase,@PatternPlace
    BR ReadDigits
    DST @PatternPlace,@MoveDistance
    DSUB @ValueStackBase,@MoveDistance
    DST @ValueStack,@MoveTo
    DADD @MoveDistance,@MoveTo
    DADD $F,@MoveTo
    DCHE @MoveTo,@ValueStackLimit
    BS HasRoom
    CALL CollectStrings
    DCHE @MoveTo,@ValueStackLimit
    BS ToIncorrectStatement::ToMemoryFull

    HasRoom:
    DSUB 8,@MoveTo
    DST @ValueStack,@MoveFrom
    DADD 7,@MoveFrom
    DST @ValueStack,@MoveCount
    DSUB @ValueStackBase,@MoveCount
    BS StackMoved
    CALL BasicEntries::MoveUp

    StackMoved:
    DST @PatternPlace,@ValueStackBase
    DADD @MoveDistance,@ValueStack

    ReadDigits:
    DST @StringAddress,@DigitText
    DST @StringLength,@DigitCount
    DCH 16,@StringLength
    BR PadDigits
    DST 16,@DigitCount

    PadDigits:
    ; A short text has zeros at its end
    ST '0',@Fac
    MOVE 15,@Fac,@Fac+1
    DCZ @DigitCount
    BS Convert
    MOVE @DigitCount,RAM(@DigitText),@Fac

    Convert:
    ST Fac,@DigitPlace
.if TI99_4
    ST 1,@ByteNumber
    B TestByte

    NextByte:
    INC @ByteNumber

    TestByte:
    CGT 8,@ByteNumber
    BS PatternDone
.else
    ST 8,@BytesLeft

    NextByte:
.endif
    CLR @PatternByte

    NextDigit:
    SLL @PatternByte,4
    ST *DigitPlace,@Digit
    CHE '0',@Digit
    BR ToIncorrectStatement::ToBadValue
    CH '9',@Digit
    BR DigitValue
    CHE 'A',@Digit
    BR ToIncorrectStatement::ToBadValue
    CH 'F',@Digit
    BS ToIncorrectStatement::ToBadValue

    DigitValue:
    SUB '0',@Digit
    CH 10,@Digit
    BR PutDigit
    SUB 'A' - '9' - 1,@Digit

    PutDigit:
    OR @Digit,@PatternByte
    INC @DigitPlace
    CLOG 1,@DigitPlace
    BR NextDigit
    ST @PatternByte,RAM(@PatternPlace)
    DINC @PatternPlace
.if TI99_4
    B NextByte

    PatternDone:
    BR EndCall
.else
    DEC @BytesLeft
    BR NextByte
    BR EndCall
.endif
.endproc

;; CALL KEY: scans a part of the keyboard, for a key's code and a status: 1 for a new key, -1 for the one before, and 0
;; for none.
.proc CallKey
    LargestArgument = $10

    CALL StartArguments
    DST 5,@LargestArgument
    CALL TakeLimited
    CALL ScanKeyboard
    BS PutStatus
    CEQ $FF,@KeyCode
    BR SameKey
    DCLR @Fac
    BR PutStatus

    SameKey:
    DNEG @Fac

    PutStatus:
    XML ASSIGN_VALUE

    ; A number's first byte and its first digit: $4001 is 1
    DST $4001,@Fac
.if TI99_4
    CZ @KeyCode
    BS CodeZero
    CH 99,@KeyCode
    BS NoKey
.else
    CEQ NO_KEY,@KeyCode
    BS NoKey
    CHE 100,@KeyCode
    BR OneDigit
    INC @Fac
    SUB 100,@KeyCode
    ST @KeyCode,@ValueType
    B PutCode

    OneDigit:
.endif
    ST @KeyCode,@Fac+1

.if TI99_4
    BR Put

    NoKey:
    DNEG @Fac
    BR Put

    CodeZero:
    DCLR @Fac
.else
    PutCode:
    BR Put

    NoKey:
    DNEG @Fac
.endif

    Put:
    XML ASSIGN_VALUE
    BR EndCall
.endproc

;; CALL JOYST: a joystick's place to the right and up, each -4, 0 or 4.
.proc CallJoyst
    Direction = $00
    LargestArgument = $10

    CALL StartArguments
    DST 4,@LargestArgument
    CALL TakePositive
    CALL ScanKeyboard
    ST @JoystickY,@Direction
    CALL PutDirection
    DST $4001,@Fac
    ST @JoystickX,@Direction
    CALL PutDirection
    BR EndCall
.endproc

;; Gets the parenthesis after a subprogram's name, and then <ReadArgument>.
.proc StartArguments
    CALL GetCallToken
    CALL CheckParenthesis
    XML GET_TOKEN
.endproc

;; Evaluates an argument with a comma after it.
.proc ReadArgument
    PARSE TOKEN_RIGHT_PARENTHESIS
    CEQ TOKEN_COMMA,@CurrentToken
    BR ToIncorrectStatement
    XML GET_TOKEN
    RTN
.endproc

;; <TakePositive> to 16.
.proc TakeToSixteen
    LargestArgument = $10

    DST $10,@LargestArgument
.endproc

;; Changes <Fac> to an integer from 1 to <TakeLimited::LargestArgument>, or shows BAD VALUE.
.proc TakePositive
    CALL TakeLimited
    DCZ @Fac
    BS ToIncorrectStatement::ToBadValue
    RTN
.endproc

;; Changes <Fac> to an integer from 0 to <TakeLimited::LargestArgument>, or shows BAD VALUE.
.proc TakeLimited
    LargestArgument = $10

    CALL TakeWord
    DCH @LargestArgument,@Fac
    BS ToIncorrectStatement::ToBadValue
    RTN
.endproc

;; Reads a row and a column.
;;
;; Out: ScreenRow = the row, from 0; ScreenColumn = the column, from 0; ReadPosition::PrintColumn = <ScreenColumn>
;; before, PRINT's.
.proc ReadPosition
    PrintColumn = $02
    LargestArgument = $10

    CALL StartArguments
    DST 24,@LargestArgument
    CALL TakePositive
    ST @ScreenColumn,@PrintColumn
    DEC @Fac+1
    ST @Fac+1,@ScreenRow
    CALL ReadArgument
    DST SCREEN_COLUMNS,@LargestArgument
    CALL TakePositive
    DEC @Fac+1
    ST @Fac+1,@ScreenColumn
    RTN
.endproc

.if TI99_4 = 0
Unused37B0:
    .byte $20, $20, $20, $20
.endif

;; Gets the token after a subprogram's name.
.proc GetCallToken
    CZ @GromFlag
    BR GetToken
    DST @NamePointer,@ProgramPointer

    GetToken:
    XML GET_TOKEN
    RTN
.endproc

;; CALL SCREEN: the screen's color.
.proc CallScreen
    CALL GetCallToken
    CALL CheckParenthesis
    XML GET_TOKEN
    PARSE TOKEN_RIGHT_PARENTHESIS
    CALL TakeToSixteen
    DEC @Fac+1
    MOVE 1,@Fac+1,VDP(7)
    B EndCall
.endproc

;; Reads a row, a column, a character and how often, which is 1 without it.
.proc ReadCharacters
    Character = $00

    CALL ReadPosition
    PARSE TOKEN_RIGHT_PARENTHESIS
    CALL TakeWord
    ADD SCREEN_OFFSET,@Fac+1
    ST @Fac+1,@Character
    DST 1,@Fac
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Done
    CEQ TOKEN_COMMA,@CurrentToken
    BR ToIncorrectStatement
    XML GET_TOKEN
    PARSE TOKEN_RIGHT_PARENTHESIS
    CALL TakeWord

    Done:
    RTN
.endproc

.if TI99_4
Unused37F2:
    .res $4000 - $37F2
.else
Unused37FA:
    .byte $00, $00, $00, $00, $C9, $45
    .res $4000 - $3800
.endif

;; The routines' entries, at fixed addresses.
.proc FileEntries
    ;; <StatementDisplay>.
    Display:
    BR StatementDisplay

    ;; <StatementDelete>.
    Delete:
    BR StatementDelete

    ;; <StatementPrint>.
    Print:
    BR StatementPrint

    ;; <StatementInput>.
    Input:
    BR StatementInput

    ;; <StatementOpen>.
    Open:
    BR StatementOpen

    ;; <StatementClose>.
    Close:
    BR StatementClose

    ;; <StatementRestore>.
    Restore:
    BR StatementRestore

    ;; <StatementRead::Start>.
    Read:
    BR StatementRead::Start

    ;; <GetDataToken::ByFlag>.
    DataToken:
    BR GetDataToken::ByFlag

    ;; <CloseAll>.
    CloseFiles:
    BR CloseAll::Start

    ;; <SaveProgram>.
    Save:
    BR SaveProgram

    ;; <OldProgram>.
    Old:
    BR OldProgram

    ;; <ListProgram>.
    List:
    BR ListProgram

    ;; <EndRecord>.
    EndLine:
    BR EndRecord

    ;; <FunctionEof>.
    Eof:
    BR FunctionEof
.endproc

;; OPEN: a number, the file's name, and its attributes in any order.
.proc StatementOpen
    FileBlock = $04
    Given = $17

    CALL ReadFileNumber
    BS FileError
    CALL FindFile
    BS FileError
    CEQ TOKEN_COLON,@CurrentToken
    BR IncorrectFileStatement
    XML GET_TOKEN
    CALL MakeFileBlock

    ; As after an attribute: a comma and another one, or nothing
    DDEC @ProgramPointer

    NextAttribute:
    XML GET_TOKEN

    AfterAttribute:
    CEQ TOKEN_COMMA,@CurrentToken
    BR OpenFile

    Attribute:
    XML GET_TOKEN
    CEQ TOKEN_DISPLAY,@CurrentToken
    BS AttributeInternal::Display
    CEQ TOKEN_INPUT,@CurrentToken
    BS AttributeInternal::Input
    SUB TOKEN_VARIABLE,@CurrentToken
    CHE TOKEN_PERMANENT - TOKEN_VARIABLE + 1,@CurrentToken
    BS BadOpen
    CASE @CurrentToken
    BR AttributeVariable                    ; VARIABLE
    BR Relative                             ; RELATIVE
    BR AttributeInternal                    ; INTERNAL
    BR Sequential                           ; SEQUENTIAL
    BR AttributeOutput                      ; OUTPUT
    BR AttributeOutput::Mode                ; UPDATE
    BR AttributeOutput::Append              ; APPEND
    BR AttributeVariable::Fixed             ; FIXED

    ; PERMANENT, the last
    CLOG GIVEN_PERMANENT,@Given
    BR BadOpen
    OR GIVEN_PERMANENT,@Given
    BR NextAttribute

    Relative:
    OR PAB_RELATIVE,RAM(FILE_FLAGS(FileBlock))

    Sequential:
    CLOG GIVEN_ORDER,@Given
    BR BadOpen
    OR GIVEN_ORDER,@Given

    ; The count of records may follow
    XML GET_TOKEN
    CEQ TOKEN_COMMA,@CurrentToken
    BS Attribute
    CZ @CurrentToken
    BS OpenFile
    CALL ReadAttributeNumber
    DST @Fac,RAM(FILE_RECORD(FileBlock))
    BR AfterAttribute
.endproc

;; Reads the number after an attribute of OPEN, which has to be more than 0.
.proc ReadAttributeNumber
    PARSE TOKEN_COMMA
    CALL TakeInteger
    BS BadOpen
    RTN
.endproc

.proc AttributeOutput
    FileBlock = $04
    Given = $17

    OR PAB_OUTPUT,RAM(FILE_FLAGS(FileBlock))

    Mode:
    CLOG GIVEN_MODE,@Given
    BR BadOpen
    OR GIVEN_MODE,@Given
    BR StatementOpen::NextAttribute

    Append:
    OR PAB_APPEND,RAM(FILE_FLAGS(FileBlock))
    BR Mode
.endproc

.proc AttributeVariable
    FileBlock = $04
    Given = $17

    OR PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))

    Fixed:
    ; The records' length may follow
    XML GET_TOKEN
    CEQ TOKEN_COMMA,@CurrentToken
    BS Length
    CZ @CurrentToken
    BS Length
    CALL ReadAttributeNumber
    CZ @Fac
    BR BadOpen
    ST @Fac+1,RAM(FILE_LENGTH(FileBlock))

    Length:
    CLOG GIVEN_LENGTH,@Given
    BR BadOpen
    OR GIVEN_LENGTH,@Given
    BR StatementOpen::AfterAttribute
.endproc

.proc AttributeInternal
    FileBlock = $04
    Given = $17

    OR PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))

    Display:
    CLOG GIVEN_TYPE,@Given
    BR BadOpen
    OR GIVEN_TYPE,@Given
    BR StatementOpen::NextAttribute

    Input:
    OR PAB_INPUT,RAM(FILE_FLAGS(FileBlock))
    BR AttributeOutput::Mode
.endproc

;; Gives back the memory of a file that wasn't opened.
.proc DropFileBlock
    BlockSize = $02
    FileBlock = $04

    CLR @BlockSize
    ST RAM(FILE_USED(FileBlock)),@BlockSize+1
    DADD @BlockSize,@FreeEnd
    RTN
.endproc

.proc BadOpen
    CALL DropFileBlock
.endproc

;; Shows INCORRECT STATEMENT, and goes back to the commands.
.proc IncorrectFileStatement
    CALL EditorEntries::Error
    .dbyt MessageIncorrectStatement
    B BasicEntries::CommandLoop
.endproc

.proc OpenFile
    BlockSize = $02
    FileBlock = $04
    LastFile = $0A
    Given = $17

    ; A relative file has fixed records, and without FIXED or VARIABLE another file's records are variable
    CLOG PAB_RELATIVE,RAM(FILE_FLAGS(FileBlock))
    BS NotRelative
    CLOG PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))
    BR BadOpen
    BR Open

    NotRelative:
    CLOG GIVEN_LENGTH,@Given
    BR Open
    OR PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))

    Open:
    CALL TryFileOperation
    BR OpenError
    DCLR RAM(FILE_RECORD(FileBlock))

    ; The device gives the length if there was none; the record's buffer is below the file's block
    CZ RAM(FILE_LENGTH(FileBlock))
    BS BadOpen
    ST RAM(FILE_LENGTH(FileBlock)),@BlockSize+1
    CLR @BlockSize
    CLR RAM(FILE_USED(FileBlock))

    ; The file goes to the list's end
    DST @BlockSize,@Fac
    DCZ @FirstFile
    BR FindEnd
    DST @FileBlock,@FirstFile
    BR GetBuffer

    FindEnd:
    DST @FirstFile,@LastFile

    NextFile:
    DCZ RAM(@LastFile)
    BS Link
    DST RAM(@LastFile),@LastFile
    BR NextFile

    Link:
    DST @FileBlock,RAM(@LastFile)

    GetBuffer:
    DST @FileBlock,RAM(FILE_BUFFER(FileBlock))
    CALL EditorEntries::GetSpace
    DSUB @BlockSize,@FreeEnd
    DSUB @BlockSize,RAM(FILE_BUFFER(FileBlock))
    CONT
.endproc

;; DELETE: a file's name.
.proc StatementDelete
    BlockSize = $02
    FileBlock = $04
    CharacterOffset = $17

    CLR @CharacterOffset
    CALL MakeFileBlock
    CLR @BlockSize
    ST RAM(FILE_USED(FileBlock)),@BlockSize+1
    DADD @BlockSize,@FreeEnd
    CALL DoFileOperation
    .byte PAB_DELETE
    CONT
.endproc

;; CLOSE: a file's number, and :DELETE to delete the file.
.proc StatementClose
    FileBlock = $04

    CALL ReadFileNumber
    BS FileError
    CALL FindFile
    BR FileError
    CALL FinishRecord
    ST PAB_CLOSE,RAM(FILE_OPERATION(FileBlock))
    CEQ TOKEN_COLON,@CurrentToken
    BR Close
    XML GET_TOKEN
    CEQ TOKEN_DELETE,@CurrentToken
    BR IncorrectFileStatement
    ST PAB_DELETE,RAM(FILE_OPERATION(FileBlock))
    XML GET_TOKEN

    Close:
    CALL TryFileOperation
    BR Failed
    CALL RemoveFile
    CONT

    Failed:
    DST RAM(FILE_OPERATION(FileBlock)),@Arg

    ; The operation and the error stay for I/O ERROR's number, where there is memory after the block is gone
    CALL RemoveFile
    DST @FreeEnd,@FileBlock
    DSUB 6,@FileBlock
    DST @Arg,RAM(FILE_OPERATION(FileBlock))
    BR IoError::Show
.endproc

;; Closes all the files, the last first. The routine starts at <CloseAll::Start>.
;;
;; An I/O error in writing the last record is only a warning here, and one in closing shows nothing.
.proc CloseAll
    FileBlock = $04

    DST RAM(@FileBlock),@FileBlock

    FindLast:
    DCZ RAM(@FileBlock)
    BR CloseAll
    CALL FinishRecord

    CloseLast:
    ST PAB_CLOSE,RAM(FILE_OPERATION(FileBlock))
    CALL TryFileOperation
    CALL RemoveFile

    Start:
    DST @FirstFile,@FileBlock
    DCZ @FirstFile
    BR FindLast
    RTN
.endproc

;; RESTORE, for a file or for DATA.
.proc StatementRestore
    FileBlock = $04

    DCLR @Fac
    CEQ TOKEN_FILE,@CurrentToken
    BR MaybeLine
    CALL ReadFileNumber
    DCZ @Fac
    BS Data
    CALL FindFile
    BR FileError
    CALL FinishRecord
    DCLR RAM(FILE_RECORD(FileBlock))
    CALL ReadRecordNumber
    CALL DoFileOperation
    .byte PAB_RESTORE
    CONT

    MaybeLine:
    CZ @CurrentToken
    BS Data
    CLR @$11
    CALL ProgramEntries::LineNumber

    Data:
    DCEQ @LastLine,@FirstLine
.if TI99_4
    BS ReportError::CantDoThat
.else
    BS ToCantDoThat
.endif
    DST @LastLine,@DataLine
    DSUB 3,@DataLine

    FindDataLine:
    DCH RAM(@DataLine),@Fac
    BR FoundLine
    DCEQ @FirstLine,@DataLine
    BS FileError::DataError
    DSUB 4,@DataLine
    BR FindDataLine

    FoundLine:
    DADD 3,@DataLine
    CALL ProgramEntries::FindData
    CONT
.endproc

;; PRINT, to a file or to the screen.
;;
;; The code after an item is reached by <SeparatorReturn>, which changes the address that it returns to.
.proc StatementPrint
    FileBlock = $04

    CEQ TOKEN_FILE,@CurrentToken
    BR StatementDisplay
    CALL StartScreen
    CALL ReadFileNumber
    DCZ @Fac
    BS AfterNumber
    CALL FindFile
    BR FileError

    ; INPUT's files can't be printed to; the two bits together are APPEND
    CLOG PAB_INPUT,RAM(FILE_FLAGS(FileBlock))
    BS CanWrite
    CLOG PAB_OUTPUT,RAM(FILE_FLAGS(FileBlock))
    BS FileError

    CanWrite:
    ; After an INPUT, the record is new
    CEQ PAB_READ,RAM(FILE_OPERATION(FileBlock))
    BR Continue
    CLR RAM(FILE_USED(FileBlock))

    Continue:
    ST PAB_WRITE,RAM(FILE_OPERATION(FileBlock))
    CALL StartRecord
    CALL ReadRecordNumber

    AfterNumber:
    CZ @CurrentToken
    BS StatementDisplay::LineEnds
    CEQ TOKEN_COLON,@CurrentToken
    BR IncorrectFileStatement
    XML GET_TOKEN
    BR StatementDisplay::NextItem
.endproc

;; DISPLAY, which is PRINT to the screen.
.proc StatementDisplay
    Zones = $02
    ToColumn = $03
    FileBlock = $04
    OutputColumn = $06
    LastColumn = $07
    OutputPlace = $08
    CharacterOffset = $17

    CALL StartScreen

    NextItem:
    CALL SeparatorReturn
    CEQ TOKEN_TAB,@CurrentToken
    BS Tab
    PARSE TOKEN_COLON
    CALL CheckDisplayType
    BS AsText

    ; An INTERNAL file has a value's length before it: a string's, or 8 for a number
    CEQ TYPE_STRING,@ValueType
    BS PutLength
    ST 8,@TextLength
    MOVE 8,@Fac,@Arg
    ST Arg,@TextAddress
    CALL MakeTextString

    PutLength:
    ST @LastColumn,@Arg
    SUB @OutputColumn,@Arg
    INC @Arg
    CHE @Arg,@StringLength+1
    BS FileError
    ST @StringLength+1,RAM(@OutputPlace)
    DINC @OutputPlace
    INC @OutputColumn
    BR PutText

    AsText:
    CEQ TYPE_STRING,@ValueType
    BR NumberAsText

    PutText:
    CALL PutString
    BR Separator

    NumberAsText:
    CLR @TextAddress
    CALL ConvertNumber
    CALL MakeTextString
    CALL PutString

    ; A space after a number, if there is room
    CHE @OutputColumn,@LastColumn
    BR Separator
    ST ' ',RAM(@OutputPlace)
    ADD @CharacterOffset,RAM(@OutputPlace)
    DINC @OutputPlace
    INC @OutputColumn

    Separator:
    CALL SeparatorReturn
    BR IncorrectFileStatement

    Tab:
    CALL CheckDisplayType
    BR FileError
    XML GET_TOKEN
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR IncorrectFileStatement
    PARSE TOKEN_RIGHT_PARENTHESIS
    CALL ReadTabStop
    ST @LastColumn,@ValueType
    CALL TakeColumn
    CH @Fac+1,@OutputColumn
    BR SameLine
    CALL EndRecord

    SameLine:
    CEQ @Fac+1,@OutputColumn
    BS Separator
    ST @Fac+1,@ToColumn
    CALL PutSpaces
    BR Separator

    ;; The next of the columns that are 14 apart, or the next line.
    Comma:
    ST @OutputColumn,@ToColumn
    DEC @ToColumn
    CLR @Zones
    DIV PRINT_ZONE,@Zones
    INC @Zones
    MUL PRINT_ZONE,@Zones
    CH @ToColumn,@LastColumn
    BR Colon
    INC @ToColumn
    CALL PutSpaces
    BR Semicolon

    Colon:
    CALL EndRecord

    Semicolon:
    XML GET_TOKEN
    CZ @CurrentToken
    BR NextItem
    BR Pending

    LineEnds:
    CALL EndRecord

    Pending:
    ; After a separator at the end, the next PRINT goes on in the same record or row
    CZ @CharacterOffset
    BR OnScreen
    DEC @OutputColumn
    ST @OutputColumn,RAM(FILE_USED(FileBlock))
    CONT

    OnScreen:
    ST @OutputColumn,@ScreenColumn
    INCT @ScreenColumn
    CONT
.endproc

;; Checks where PRINT writes text.
;;
;; Out: GplStatus = the condition, set for the screen, or a file of the type DISPLAY.
.proc CheckDisplayType
    FileBlock = $04
    CharacterOffset = $17

    CZ @CharacterOffset
    BR FindFile::Found
    CLOG PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))
    RTNC
.endproc

;; INPUT, from a file or from the keyboard.
.proc StatementInput
    FileBlock = $04
    CharacterOffset = $17
    ItemPlace = $66

    CALL StartScreen
    CEQ TOKEN_FILE,@CurrentToken
    BR InputFromKeyboard
    CALL ReadFileNumber
    DCZ @Fac
    BS InputFromKeyboard::Question
    CALL FindFile
    BR FileError
    CLOG PAB_OUTPUT,RAM(FILE_FLAGS(FileBlock))
    BR FileError
    CALL FinishRecord
    ST PAB_READ,RAM(FILE_OPERATION(FileBlock))
    CALL ReadRecordNumber
    CEQ TOKEN_COLON,@CurrentToken
    BR IncorrectFileStatement
    XML GET_TOKEN
    CLR @CharacterOffset
    CLOG PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))
    BS InputFromDisplay

    ; An INTERNAL file: each item has its length before it
    CZ RAM(FILE_USED(FileBlock))
    BR InRecord

    NextRecord:
    CALL DoFileOperation::Again

    InRecord:
    ST RAM(FILE_USED(FileBlock)),@RecordPlace+1
    CLR @RecordPlace
    DST RAM(FILE_BUFFER(FileBlock)),@ItemPlace
    DADD @RecordPlace,@ItemPlace

    NextVariable:
.if TI99_4
    XML READ_NAME
    XML FIND_VALUE
.else
    CALL ReadVariable
.endif
    XML PUSH_VALUE
    DCLR @StringSize
    CHE RAM(FILE_COUNT(FileBlock)),@RecordPlace+1
    BS HaveLength
    ST RAM(@ItemPlace),@StringSize+1
    DINC @ItemPlace
    INC @RecordPlace+1

    HaveLength:
    CH LAST_NUMBER,@ValueType
    BR Number
    DST @StringSize,@StringLength
    CALL MakeItemString
    BR Assign

    Number:
    ; A number has to be 8 bytes, of which the last seven are less than 100, and the first of those not 0
    CEQ 8,@StringSize+1
    BR FileError
    MOVE @StringSize,RAM(@ItemPlace),@Fac
    DCZ @Fac
    BS Zero
    ST Fac + 7,@Arg

    NextDigit:
    CH 99,*Arg
    BS FileError
    DEC @Arg
    CEQ Fac + 1,@Arg
    BR NextDigit
    DST @Fac,@Arg
    DABS @Arg
    DEC @Arg+1
    CH 98,@Arg+1
    BS FileError
    BR Assign

    Zero:
    DCLR @ValueType

    Assign:
    DADD @StringSize,@ItemPlace
    ADD @StringSize+1,@RecordPlace+1
    XML ASSIGN_VALUE
    CLR RAM(FILE_USED(FileBlock))
    CEQ TOKEN_COMMA,@CurrentToken
    BR Done
    XML GET_TOKEN
    CZ @CurrentToken
    BS MaybePending
    CHE RAM(FILE_COUNT(FileBlock)),@RecordPlace+1
    BS NextRecord
    BR NextVariable

    MaybePending:
    ; A comma at the end keeps the record for the next INPUT
    CHE RAM(FILE_COUNT(FileBlock)),@RecordPlace+1
    BS Done
    ST @RecordPlace+1,RAM(FILE_USED(FileBlock))

    Done:
    CONT
.endproc

;; INPUT from a file of the type DISPLAY: the records are crunched as a line from the keyboard is.
.proc InputFromDisplay
    FileBlock = $04
    ItemsRead = $07
    VariableCount = $10
    ItemCount = $11
    CharactersLeft = $2A

    CALL PushVariables
    DST CrunchBuffer,@CrunchPlace
    CLR @ItemsRead
    ST PAB_READ,RAM(FILE_OPERATION(FileBlock))
    CZ RAM(FILE_USED(FileBlock))
    BR Crunch
    DINC @CrunchPlace

    NextRecord:
    DDEC @CrunchPlace
    ST TOKEN_COMMA,RAM(@CrunchPlace)
    CALL DoFileOperation::Again
    CLR RAM(FILE_USED(FileBlock))
    CALL FindRecordPlace
    ST RAM(FILE_COUNT(FileBlock)),@CharactersLeft

    BiasRecord:
    CZ @CharactersLeft
    BS Crunch
    ADD SCREEN_OFFSET,RAM(@ScreenPlace)
    DINC @ScreenPlace
    DEC @CharactersLeft
    BR BiasRecord

    Crunch:
    CALL FindRecordPlace
    ST RAM(FILE_COUNT(FileBlock)),@InputEnd+1
    CLR @InputEnd
    DADD RAM(FILE_BUFFER(FileBlock)),@InputEnd
    DDEC @InputEnd
    CALL BasicEntries::CrunchValues
    BS FileError::InputError
    INC @ItemCount
    ADD @ItemCount,@ItemsRead

    ; More records until there are enough items
    CHE @VariableCount,@ItemsRead
    BR NextRecord
    DDECT @ProgramPointer
    XML GET_TOKEN
    CALL FindRecordPlace
    CLR RAM(FILE_USED(FileBlock))
    CEQ TOKEN_COMMA,@CurrentToken
    BR Enough
    CEQ @VariableCount,@ItemsRead
    BS Enough

    ; Items are left: for a comma at the end, the next INPUT starts with them
    SUB @VariableCount,@ItemsRead
    SUB @ItemsRead,@ItemCount

    SkipItem:
    CEQ '"' + SCREEN_OFFSET,RAM(@ScreenPlace)
    BR FindComma

    InQuotes:
    DINC @ScreenPlace
    CEQ '"' + SCREEN_OFFSET,RAM(@ScreenPlace)
    BR InQuotes
    DINC @ScreenPlace
    BR SkipItem

    FindComma:
    DINC @ScreenPlace
    CEQ ',' + SCREEN_OFFSET,RAM(-1(ScreenPlace))
    BR FindComma
    DEC @ItemCount
    BR SkipItem
    DSUB RAM(FILE_BUFFER(FileBlock)),@ScreenPlace
    ST @ScreenPlace+1,RAM(FILE_USED(FileBlock))

    Enough:
    ST @VariableCount,@ItemCount
    BR CheckItems
.endproc

;; INPUT from the keyboard, with a prompt if there is a colon after a string.
.proc InputFromKeyboard
    PromptPlace = $08
    ProgramPlace = $0A
    OldValueStack = $0E
    VariableCount = $10
    ItemCount = $11

    CALL StartScreen
    DST @ProgramPointer,@ProgramPlace
    DDEC @ProgramPlace

    FindColon:
    CALL SkipProgramToken
    BS NoPrompt
    CEQ TOKEN_COLON,@CurrentToken
    BR FindColon
    DST @ProgramPlace,@ProgramPointer
    XML GET_TOKEN
    PARSE TOKEN_COLON
    CEQ TYPE_STRING,@ValueType
    BR IncorrectFileStatement
    CALL PutString
    BR AfterPrompt

    NoPrompt:
    DST @ProgramPlace,@ProgramPointer
    ST TOKEN_COLON,@CurrentToken

    Question:
    CALL StartPrompt
    ST '?' + SCREEN_OFFSET,RAM(@PromptPlace)
    DINCT @PromptPlace

    AfterPrompt:
    CEQ TOKEN_COLON,@CurrentToken
    BR IncorrectFileStatement
    XML GET_TOKEN
    CALL PushVariables

    Ask:
    CALL StartPrompt
    DST @PromptPlace,@ScreenPlace

    BlankRow:
    ST BLANK,RAM(@PromptPlace)
    DINC @PromptPlace
    DCHE InputRowEnd,@PromptPlace
    BR BlankRow
    DST EDGE * $0101,RAM(InputRowEnd)

    ; A tone, unless one plays. Until the line is there, the value stack is as it was before the variables' items
    CZ @SoundTimer
    BR Read
    CALL AcceptTone

    Read:
    DEX @OldValueStack,@ValueStack
    CALL EditorEntries::Edit
    DEX @OldValueStack,@ValueStack
    DST CrunchBuffer,@CrunchPlace
    CALL BasicEntries::CrunchValues
    BS CheckItems::TryAgain
    CALL ProgramEntries::Scroll
    ST 3,@ScreenColumn
    INC @ItemCount
    CEQ @ItemCount,@VariableCount
    BR CheckItems::TryAgain
.endproc

;; Checks that INPUT's items are right for the variables, before any variable changes.
.proc CheckItems
    DataToken = $01
    VariablePlace = $02
    VariableSymbol = $06
    PromptPlace = $08
    ProgramPlace = $0A
    OldValueStack = $0E
    ItemCount = $11
    CharacterOffset = $17
    OldDataPointer = $1E

    DST @DataPointer,@OldDataPointer
    DST CrunchBuffer+1,@DataPointer
    DST @OldValueStack,@VariablePlace

    NextItem:
    DADD 8,@VariablePlace
    DST RAM(@VariablePlace),@VariableSymbol
    CALL GetDataToken::FromRam
    CLOG SYMBOL_STRING,RAM(@VariableSymbol)
    BR StringItem
    CALL ReadNumberItem
    BR Bad
    CZ @FloatError
    BS AfterItem
    DST @OldDataPointer,@DataPointer
    CZ @CharacterOffset
    BR AskAgain

    Bad:
    CZ @CharacterOffset
    BS FileError::InputError
    DST @OldDataPointer,@DataPointer

    TryAgain:
    CALL EditorEntries::Warning
    .dbyt MessageInputError

    AskAgain:
    MOVE 11,ROM(TextTryAgain),RAM(InputRow+2)
    DST InputRow+13,@PromptPlace
    BR InputFromKeyboard::Ask

    StringItem:
    CALL ReadStringItem
    BS Bad

    AfterItem:
    CALL GetDataToken::FromRam
    CEQ TOKEN_COMMA,@DataToken
    BS MoreItems
    DEC @ItemCount
    BR Bad
    CZ @DataToken
    BR Bad
    BR Assign

    MoreItems:
    DEC @ItemCount
    BR NextItem

    Assign:
    ; All are right: the variables get them
    DST CrunchBuffer+1,@DataPointer
    DST @ProgramPlace,@ProgramPointer
    DDEC @ProgramPointer
    DST @OldValueStack,@ValueStack

    AssignNext:
    XML GET_TOKEN
    CZ @CurrentToken
    BS Done
.if TI99_4
    XML READ_NAME
    XML FIND_VALUE
.else
    CALL ReadVariable
.endif
    XML PUSH_VALUE
    CALL GetDataToken::FromRam
    CEQ TYPE_STRING,@ValueType
    BS AssignString
    CALL ReadNumberItem
    BS Put

    AssignString:
    CALL ReadStringItem
    DST @StringLength,@StringSize
    CALL MakeItemString

    Put:
    XML ASSIGN_VALUE
    CALL GetDataToken::FromRam
    CZ @CurrentToken
    BR AssignNext

    Done:
    DST @OldDataPointer,@DataPointer
    CONT
.endproc

;; Finds where a file's record goes on.
;;
;; Out: ScreenPlace = the next item's address.
.proc FindRecordPlace
    FileBlock = $04

    ST RAM(FILE_USED(FileBlock)),@ScreenPlace+1
    CLR @ScreenPlace
    DADD RAM(FILE_BUFFER(FileBlock)),@ScreenPlace
    RTN
.endproc

;; Scrolls if the prompt has filled the row.
;;
;; Out: StartPrompt::PromptPlace = where to go on.
.proc StartPrompt
    PromptPlace = $08

    DCH InputRow+29,@PromptPlace
    BR Done
    CALL ProgramEntries::Scroll
    DST InputRow+2,@PromptPlace

    Done:
    RTN
.endproc

;; READ. It starts at <StatementRead::Start>.
.proc StatementRead
    DataToken = $01

    XML GET_TOKEN

    Start:
.if TI99_4
    XML READ_NAME
    XML FIND_VALUE
.else
    CALL ReadVariable
.endif
    XML PUSH_VALUE
    CEQ $FF,@DataPointer                    ; no more DATA?
    BS FileError::DataError
    CALL GetDataToken
    CEQ TYPE_STRING,@ValueType
    BS String
    CEQ TOKEN_UNQUOTED,@DataToken
    BR FileError::DataError
    CALL ReadStringItem::Text

    ; A number: its text goes to a string first, and has to be all of it
    DINC @StringLength
    CALL ProgramEntries::CopyText
    DST @NewString,@TextLength
    DADD @StringLength,@NewString
    DDEC @NewString
    CALL ProgramEntries::ToNumber
    DCEQ @NewString,@TextLength
    BR FileError::DataError
    BR Assign

    String:
    CALL ReadStringItem
    BS FileError::DataError
    CALL ProgramEntries::CopyText

    Assign:
    XML ASSIGN_VALUE
    CALL GetDataToken
    CZ @DataToken
    BR MaybeComma

    ; The line's DATA is over: the next DATA line
    DDECT @DataLine
    ST $FF,@DataPointer
    DCEQ @FirstLine,@DataLine
    BS AfterLine
    DDEC @DataLine
    CALL ProgramEntries::FindData

    AfterLine:
    BR MoreVariables

    MaybeComma:
    CEQ TOKEN_COMMA,@DataToken
    BR FileError::DataError

    MoreVariables:
    CEQ TOKEN_COMMA,@CurrentToken
    BS StatementRead
    CONT
.endproc

;; OLD: loads a program. Its first bytes are the header that <SaveProgram> writes.
.proc OldProgram
    Distance = $02
    FileBlock = $04
    LoadedPlace = $04
    ImagePlace = $0A

    CALL StartProgramFile
    DST @FileBlock,@ImagePlace
    DADD RAM(FILE_OFFSET(FileBlock)),@ImagePlace

    ; The image starts four bytes before the name's end
    DADD FILE_NAME - FILE_OPERATION,@ImagePlace
    DST @MemoryTop,RAM(FILE_RECORD(FileBlock))
    DSUB @ImagePlace,RAM(FILE_RECORD(FileBlock))
    DINC RAM(FILE_RECORD(FileBlock))
    DST @ImagePlace,RAM(FILE_BUFFER(FileBlock))
    ST PAB_LOAD,RAM(FILE_OPERATION(FileBlock))
    CALL TryFileOperation
    BR Bad
    DST RAM(PROGRAM_LAST_LINE(ImagePlace)),@Distance
    DXOR RAM(PROGRAM_FIRST_LINE(ImagePlace)),@Distance
    DCEQ @Distance,RAM(@ImagePlace)
    BR Bad
    DST RAM(PROGRAM_LAST_LINE(ImagePlace)),@LastLine
    DST RAM(PROGRAM_FIRST_LINE(ImagePlace)),@FirstLine
    DST RAM(PROGRAM_MEMORY_TOP(ImagePlace)),@Distance
    DADD PROGRAM_MEMORY_TOP + 2,@ImagePlace
    DSUB @Distance,@LastLine

    ; The addresses are for the machine that saved it: they change by the difference of the two memories' ends
    DSUB @Distance,@FirstLine
    DSUB @FirstLine,@ImagePlace

    ; The program goes up to the memory's end
    DCLR @Distance
    DSUB @FirstLine,@Distance
    DINC @Distance
    DST @MemoryTop,@LoadedPlace
    DADD @MemoryTop,@LastLine
    DADD @MemoryTop,@FirstLine

    MoveUp:
    ST RAM(@ImagePlace),RAM(@LoadedPlace)
    DDEC @ImagePlace
    DDEC @LoadedPlace
    DDEC @Distance
    BR MoveUp
.if TI99_4
    CALL ClearVariables
.else
    CALL ForgetVariables
.endif
    DDEC @ImagePlace
    DST RAM(@ImagePlace),@Distance
    DSUB @MemoryTop,@Distance
    BS EndProgramFile
    DST @FirstLine,@ImagePlace

    NextEntry:
    DCHE @ImagePlace,@LastLine
    BR EndProgramFile
    DINCT @ImagePlace
    DSUB @Distance,RAM(@ImagePlace)
    AND $7F,RAM(@ImagePlace)
    DINCT @ImagePlace
    BR NextEntry

    Bad:
.if TI99_4
    DST @MemoryTop,@LastLine
    DST @MemoryTop,@FirstLine
.else
    CALL EditorEntries::Warning
    .dbyt MessageCheckProgram
.endif
.if TI99_4
    CALL ClearVariables
.else
    CALL ForgetVariables
.endif
    BR IoError
.endproc

.if TI99_4 = 0
MessageCheckProgram:
    messagetext "CHECK PROGRAM IN MEMORY"
.endif

;; SAVE: writes the line number table and the lines' texts, after a header: the exclusive or of the next two words, the
;; table's end, its start, and the memory's end.
.proc SaveProgram
    FileBlock = $04
    ImagePlace = $0A

    CALL StartProgramFile

    ; The breakpoints go
    DST @FirstLine,@ImagePlace
    DINCT @ImagePlace

    NextEntry:
    AND $7F,RAM(@ImagePlace)
    DADD 4,@ImagePlace
    DCH @LastLine,@ImagePlace
    BR NextEntry
    DST @FreeEnd,@ImagePlace
    DDEC @ImagePlace
    DST @MemoryTop,RAM(@ImagePlace)
    DDECT @ImagePlace
    DST @FirstLine,RAM(@ImagePlace)
    DDECT @ImagePlace
    DST @LastLine,RAM(@ImagePlace)
    DDECT @ImagePlace
    DST @FirstLine,RAM(@ImagePlace)
    DXOR @LastLine,RAM(@ImagePlace)
    DST @ImagePlace,RAM(FILE_BUFFER(FileBlock))
    DDEC @ImagePlace
    DST @MemoryTop,RAM(FILE_RECORD(FileBlock))
    DSUB @ImagePlace,RAM(FILE_RECORD(FileBlock))
    CALL DoFileOperation
    .byte PAB_SAVE
.endproc

.proc EndProgramFile
    ST FLAG_COMMAND,@BasicFlags
    B BasicEntries::CommandLoop
.endproc

;; LIST: the lines from one number to another, on the screen or to a device.
.proc ListProgram
    FileBlock = $04
    OutputColumn = $06
    LastColumn = $07
    OutputPlace = $08
    Separator = $08
    ListedLine = $14
    CharacterOffset = $17
    LastListedLine = $1E
    BytesLeft = $4C

    DCLR @ListedLine
    DCLR @LastListedLine
    ST '-',@Separator
    CALL EditorEntries::NumberRange

    ; Without a first number, it is the program's first
    DCZ @ListedLine
    BR MaybeLast
    DST RAM(-3(LastLine)),@ListedLine
    DCZ @LastListedLine
    BR MaybeLast

    ToLast:
    DST RAM(@FirstLine),@LastListedLine

    MaybeLast:
    DCZ @LastListedLine
    BR CheckOrder

    FindEnd:
    ; One number is one line, unless a - follows it
    DDEC @ScreenPlace
    CEQ BLANK,RAM(@ScreenPlace)
    BS FindEnd
    CEQ '-' + SCREEN_OFFSET,RAM(@ScreenPlace)
    BS ToLast

    CheckOrder:
    DCHE @ListedLine,@LastListedLine
    BS FindLines
    DST @ListedLine,@LastListedLine

    FindLines:
    DST @ListedLine,@ProgramRuns
    CALL EditorEntries::Find
    DST @LinePointer,@ListedLine
    DST @LastListedLine,@ProgramRuns
    CALL EditorEntries::Find
    DCH @LastListedLine,RAM(@LinePointer)
    BR FirstFound
    DADD 4,@LinePointer

    FirstFound:
    DST @LinePointer,@LastListedLine

    ; A device's name was crunched
    DDEC @ProgramPointer
    XML GET_TOKEN
    CZ @CurrentToken
    BS OnScreen
    CALL CloseAll::Start
    DST ValueStackStart,@ValueStack
    DST @ValueStack,@ValueStackBase
    XML GET_TOKEN
    DST ListFile,@FileBlock
    CLR @CharacterOffset
    MOVE FILE_NAME_LENGTH,ROM(ListFileBlock),RAM(@FileBlock)
    DST ListFile+FILE_NAME_LENGTH,@OutputPlace
    ST @CurrentToken,@BytesLeft
    INC @BytesLeft

    CopyName:
    ST @CurrentToken,RAM(@OutputPlace)
    XML GET_TOKEN
    DINC @OutputPlace
    DEC @BytesLeft
    BR CopyName
    CALL DoFileOperation::Again
    CLR @Fac
    ST RAM(FILE_LENGTH(FileBlock)),@LastColumn
    ST @LastColumn,@Fac+1
    DADD @OutputPlace,@Fac
    DST @OutputPlace,RAM(FILE_BUFFER(FileBlock))
    DCH @FirstLine,@Fac
    BS IoError::Show
    ST 1,@OutputColumn
    BR NextLine

    OnScreen:
    ST $1F,@ScreenColumn
    CALL StartScreen

    NextLine:
    CALL EditorEntries::ShowLine
    SCAN
    BR Advance
    CEQ KEY_CLEAR,@KeyCode
    BS Done

    Advance:
    DSUB 4,@ListedLine
    DCH @ListedLine,@LastListedLine
    BR NextLine

    Done:
    CZ @CharacterOffset
    BR EndList
    CALL EndRecord
    CALL DoFileOperation
    .byte PAB_CLOSE
    B BasicEntries::ForgetAndRead

    EndList:
    B BasicEntries::CommandLoop
.endproc

;; <ListFile>'s first bytes: a file of the type DISPLAY with variable records, for OUTPUT.
ListFileBlock:
    .byte $00, $00, $00, $00, $00, $12, $00, $00
    .byte $00, $00, $00, $00, $60

;; EOF: 0, 1 at a file's end, or -1 when the device is full as well.
.proc FunctionEof
    FileBlock = $04
    SearchedFile = $5C
    OldOperation = $5E
    FileStatus = $5E

    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR IncorrectFileStatement
    PARSE $FF
    CALL TakeInteger
    BS BadValue
    CZ @Fac
    BR BadValue
    DST @FirstFile,@SearchedFile

    NextFile:
    CZ @SearchedFile
    BS FileError
    CEQ @Fac+1,RAM(FILE_NUMBER(SearchedFile))
    BS Found
    DST RAM(@SearchedFile),@SearchedFile
    BR NextFile

    Found:
    DEX @SearchedFile,@FileBlock
    ST PAB_STATUS,@OldOperation
    EX @OldOperation,RAM(FILE_OPERATION(FileBlock))
    CALL DoFileOperation::Again
    DEX @SearchedFile,@FileBlock
    ST @OldOperation,RAM(FILE_OPERATION(SearchedFile))

    ; The status is in the PAB's byte for the screen's offset: bit 0 for a file's end, bit 1 for a full device
    ST RAM(FILE_OFFSET(SearchedFile)),@FileStatus
    MOVE 8,ROM(FloatOneForEof),@Fac
    CLOG EOF_REACHED | EOF_FULL,@FileStatus
    BS NotYet
    CLOG EOF_FULL,@FileStatus
    BS Done
    DNEG @Fac

    Done:
    CONT

    NotYet:
    DCLR @Fac
    CONT
.endproc

FloatOneForEof:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; Makes <ProgramFile> with a device's name for OLD and SAVE.
.proc StartProgramFile
    FileBlock = $04
    NameSize = $0A

    CLR @BasicFlags
    CEQ TOKEN_QUOTED,@CurrentToken
    BS Start
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BR IncorrectFileStatement

    Start:
    CALL CloseAll::Start
    DST ValueStackStart,@ValueStack
    DST @ValueStack,@ValueStackBase
.if TI99_4
    CALL ClearVariables
.else
    CALL ForgetVariables
.endif
    DST ProgramFile,@FileBlock
    CLR RAM(@FileBlock)
    MOVE 9,RAM(@FileBlock),RAM(1(FileBlock))
    XML GET_TOKEN

    ; The name's length is the token's second byte
    DSUB 4,@FileBlock
    ST @CurrentToken,RAM(FILE_NAME_LENGTH(FileBlock))
    DST RAM(FILE_OFFSET(FileBlock)),@NameSize
    MOVE @NameSize,RAM(@ProgramPointer),RAM(FILE_NAME(FileBlock))
    ST $FF,@DataPointer
    RTN
.endproc

;; Checks an INPUT's variables to the statement's end, and pushes the symbol of each.
;;
;; Out: PushVariables::VariableCount = how many; PushVariables::OldValueStack = <ValueStack> before;
;; PushVariables::ProgramPlace = the byte after the first variable's first character in the
;; program.
.proc PushVariables
    ProgramPlace = $0A
    OldValueStack = $0E
    VariableCount = $10
    Parentheses = $11
    CharacterOffset = $17

    DST @ProgramPointer,@ProgramPlace
    CLR @VariableCount
    DST @ValueStack,@OldValueStack

    NextVariable:
.if TI99_4
    XML READ_NAME
    CLR @Parentheses
.else
    CHE $80,@CurrentToken
    BS IncorrectFileStatement
    XML READ_NAME
    CLR @Parentheses
.endif

    Subscripts:
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR MaybeClose
    INC @Parentheses

    MaybeClose:
    CZ @Parentheses
    BS HaveVariable
    CZ @CurrentToken
    BS IncorrectFileStatement
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR NextToken
    DEC @Parentheses

    NextToken:
    XML GET_TOKEN
    BR Subscripts

    HaveVariable:
    XML PUSH_VALUE
    INC @VariableCount
    CZ @CurrentToken
    BS Done
    CEQ TOKEN_COMMA,@CurrentToken
    BR IncorrectFileStatement
    XML GET_TOKEN
    CZ @CurrentToken
    BR NextVariable
    CZ @CharacterOffset
    BR IncorrectFileStatement               ; from the screen, no comma may be at the end

    Done:
    RTN
.endproc

;; Makes a temporary string in <Fac>, without its characters.
;;
;; In: StringSize = the length.
.proc MakeString
    SavedFrom = $52

    DST $6500,@ValueType
    DST @StringSize,@StringLength
    MOVE 26,@SavedFrom,RAM(SavedScratchpad)
    CALL ProgramEntries::GetString
    MOVE 26,RAM(SavedScratchpad),@SavedFrom
    DST @NewString,@StringAddress
    DST TEMPORARY_STRING,@Fac
    RTN
.endproc

;; Makes a temporary string of an item in VDP RAM.
;;
;; In: StringSize = its length; MakeItemString::ItemPlace = its address.
.proc MakeItemString
    ItemPlace = $66

    CALL MakeString
    CZ @StringLength+1
    BS Done
    MOVE @StringSize,RAM(@ItemPlace),RAM(@NewString)

    Done:
    RTN
.endproc

;; Reads a number of <CrunchItems>' tokens.
;;
;; In: ReadNumberItem::DataToken = the item's token; DataPointer = the address of the text's length.
;; Out: Fac = the number; DataPointer = the address after the text; GplStatus = the condition, set if the item is a
;; number.
.proc ReadNumberItem
    ItemLength = $00
    DataToken = $01

    CEQ TOKEN_UNQUOTED,@DataToken
    BR Return
    CALL GetDataToken::FromRam
    DST @DataPointer,@TextLength
    CLR @ItemLength
    DADD @ItemLength,@DataPointer
    CALL ProgramEntries::ToNumber
    DCEQ @DataPointer,@TextLength

    Return:
    RTNC
.endproc

;; Gets a byte of a DATA line. <GetDataToken::ByFlag> gets it from GROM if `$4D` isn't 0, and <GetDataToken::FromRam>
;; from VDP RAM.
;;
;; Out: GetDataToken::DataToken = the byte.
.proc GetDataToken
    DataToken = $01
    FromGrom = $4D

    ST @GromFlag,@FromGrom

    ByFlag:
    CZ @FromGrom
    BR InGrom

    FromRam:
    ST RAM(@DataPointer),@DataToken
    CLR @FromGrom
    BR Advance

    InGrom:
    MOVE 1,ROM(0(DataPointer)),@DataToken

    Advance:
    DINC @DataPointer
    RTN
.endproc

;; Reads a string's item, which may be empty.
;;
;; In: ReadStringItem::DataToken = its token.
;; Out: ReadStringItem::ItemPlace = the text's address; StringLength = its length; GplStatus = the condition, set if it
;; isn't an item.
.proc ReadStringItem
    DataToken = $01
    ItemPlace = $66

    DCLR @StringLength
    CEQ TOKEN_QUOTED,@DataToken
    BS Text
    CEQ TOKEN_UNQUOTED,@DataToken
    BR MaybeEmpty

    Text:
    CALL GetDataToken::ByFlag
    CLR @StringLength
    ST @DataToken,@StringLength+1
    DST @DataPointer,@ItemPlace
    DADD @StringLength,@DataPointer
    RTN

    MaybeEmpty:
    CEQ TOKEN_COMMA,@DataToken
    BS Empty
    CZ @DataToken
    BR FindFile::Found

    Empty:
    DDEC @DataPointer
    RTN
.endproc

;; Reads # and a file's number, up to a colon.
;;
;; Out: Fac = the number; GplStatus = the condition, set for 0 or less.
.proc ReadFileNumber
    CEQ TOKEN_FILE,@CurrentToken
    BR IncorrectFileStatement
    XML GET_TOKEN
    PARSE TOKEN_COLON
.endproc

;; Changes <Fac> to an integer.
;;
;; Out: GplStatus = the condition, set if it is 0 or less.
.proc TakeInteger
    CEQ TYPE_STRING,@ValueType
    BS StringNumberMismatch
    CLR @FloatError
    XML TO_INTEGER
    CZ @FloatError
    BR BadValue
    CLOG $80,@Fac
    BR FindFile::Found
    DCZ @Fac
    RTNC
.endproc

;; Finds an open file.
;;
;; In: Fac = its number.
;; Out: FindFile::FileBlock = its block; GplStatus = the condition, set if there is one.
.proc FindFile
    FileBlock = $04
    FileNumber = $17

    ST @Fac+1,@FileNumber
    CZ @Fac
    BR BadValue
    DST @FirstFile,@FileBlock

    NextFile:
    DCZ @FileBlock
    BS Return
    CEQ @FileNumber,RAM(FILE_NUMBER(FileBlock))
    BS Found
    DST RAM(@FileBlock),@FileBlock
    BR NextFile

    Found:
    CEQ @Scratchpad,@Scratchpad             ; sets the condition

    Return:
    RTNC
.endproc

;; Writes the record that a PRINT has left open.
.proc FinishRecord
    FileBlock = $04
    CharacterOffset = $17

    CLR @CharacterOffset
    CEQ PAB_WRITE,RAM(FILE_OPERATION(FileBlock))
    BR Done
    CZ RAM(FILE_USED(FileBlock))
    BS Done
    CALL StartRecord
    CALL EndRecord

    Done:
    RTN
.endproc

;; Takes a file's block and its buffer out of memory: what is below them, files and symbols, moves up.
.proc RemoveFile
    MovedCount = $02
    PreviousFile = $02
    FileBlock = $04
    Symbol = $04
    BlockEnd = $06
    MoveDistance = $08
    BufferEnd = $0A
    SubscriptsLeft = $4A
    StringPlace = $4A
    SubscriptPlace = $4C
    ElementPlace = $4C
    Elements = $4E
    ElementCount = $50

    DST RAM(FILE_BUFFER(FileBlock)),@BufferEnd
    DDEC @BufferEnd
    CLR @MoveDistance
    ST RAM(FILE_NAME_LENGTH(FileBlock)),@MoveDistance+1
    ADD 13,@MoveDistance+1
    DADD @FileBlock,@MoveDistance
    DCEQ @FileBlock,@FirstFile
    BS First
    DST @FirstFile,@PreviousFile

    FindPrevious:
    DCEQ @FileBlock,RAM(@PreviousFile)
    BS Unlink
    DST RAM(@PreviousFile),@PreviousFile
    BR FindPrevious

    Unlink:
    DST RAM(@FileBlock),RAM(@PreviousFile)
    DCZ RAM(@PreviousFile)
    BS HaveNext
    DADD @MoveDistance,RAM(@PreviousFile)
    DSUB @BufferEnd,RAM(@PreviousFile)

    HaveNext:
    DST RAM(@PreviousFile),@FileBlock
    BR Move

    First:
    DST RAM(@FileBlock),@FirstFile
    DCZ @FirstFile
    BS FirstDone
    DADD @MoveDistance,@FirstFile
    DSUB @BufferEnd,@FirstFile

    FirstDone:
    DST @FirstFile,@FileBlock

    Move:
    ; The memory below moves up, from its end
    DST @BufferEnd,@MovedCount
    DSUB @FreeEnd,@MovedCount
    DST @MoveDistance,@BlockEnd

    MoveByte:
    DCZ @MovedCount
    BS Moved
    ST RAM(@BufferEnd),RAM(@MoveDistance)
    DDEC @BufferEnd
    DDEC @MoveDistance
    DDEC @MovedCount
    BR MoveByte

    Moved:
    DSUB @BufferEnd,@MoveDistance

    ; The files after it in the list were made later, so that they are below it
    DCZ @FileBlock
    BS Symbols

    NextFile:
    DCZ RAM(@FileBlock)
    BS LastBuffer
    DADD @MoveDistance,RAM(@FileBlock)
    DADD @MoveDistance,RAM(FILE_BUFFER(FileBlock))
    DST RAM(@FileBlock),@FileBlock
    BR NextFile

    LastBuffer:
    DADD @MoveDistance,RAM(FILE_BUFFER(FileBlock))

    Symbols:
    ; So are the symbols that were made since
    DCZ @SymbolTable
    BS Done
    DCGE @BlockEnd,@SymbolTable
    BS Done
    DADD @MoveDistance,@SymbolTable
    DST @SymbolTable,@Symbol

    NextSymbol:
    CZ @GromFlag
    BR NameMoved

    ; The name moved too, unless it is in the program
    DCGE @FirstLine,RAM(SYMBOL_NAME(Symbol))
    BS Value

    NameMoved:
    DADD @MoveDistance,RAM(SYMBOL_NAME(Symbol))

    Value:
    CGE 0,RAM(@Symbol)
    BS SymbolDone

    ; A string's address in the string space, or an array's of them: each string has the address of its variable's word
    ST SUBSCRIPT_COUNT,@SubscriptsLeft
    AND RAM(@Symbol),@SubscriptsLeft
    DST @Symbol,@SubscriptPlace
    DADD SYMBOL_VALUE,@SubscriptPlace
    DST 1,@ElementCount
    CLR @Elements

    NextSubscript:
    CZ @SubscriptsLeft
    BS NextElement
    ST 1,@Elements+1
    SUB @OptionBase,@Elements+1
    DADD RAM(@SubscriptPlace),@Elements
    DMUL @ElementCount,@Elements
    DEC @SubscriptsLeft
    DINCT @SubscriptPlace
    B NextSubscript

    NextElement:
    DCZ @ElementCount
    BS SymbolDone
    DST RAM(@ElementPlace),@StringPlace
    DCZ @StringPlace
    BS ElementDone
    DST @ElementPlace,RAM(-3(StringPlace))

    ElementDone:
    DDEC @ElementCount
    DINCT @ElementPlace
    B NextElement

    SymbolDone:
    DCZ RAM(SYMBOL_LINK(Symbol))
    BS Done
    DCGE @BlockEnd,RAM(SYMBOL_LINK(Symbol))
    BS Done
    DADD @MoveDistance,RAM(SYMBOL_LINK(Symbol))
    DST RAM(SYMBOL_LINK(Symbol)),@Symbol
    BR NextSymbol

    Done:
    DADD @MoveDistance,@FreeEnd
    RTN
.endproc

;; Changes TAB's number to an integer, of at least 1.
.proc ReadTabStop
    CALL TakeInteger
    BR Done
    DST 1,@Fac

    Done:
    RTN
.endproc

;; Reads ,REC and a record's number, if a comma follows.
.proc ReadRecordNumber
    FileBlock = $04

    CEQ TOKEN_COMMA,@CurrentToken
    BR Done
    XML GET_TOKEN
    CEQ TOKEN_REC,@CurrentToken
    BR IncorrectFileStatement
    CLOG PAB_RELATIVE,RAM(FILE_FLAGS(FileBlock))
    BS FileError
    XML GET_TOKEN
    CALL FinishRecord
    CLR RAM(FILE_USED(FileBlock))
    PARSE TOKEN_COLON
    CALL TakeInteger
    CLOG $80,@Fac
    BR BadValue
    DST @Fac,RAM(FILE_RECORD(FileBlock))

    Done:
    RTN
.endproc

;; Skips a token, with its text or line number.
;;
;; Out: GplStatus = the condition, set at the statement's end.
.proc SkipProgramToken
    CZ @CurrentToken
    BS FindFile::Found
    CEQ TOKEN_QUOTED,@CurrentToken
    BS Text
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BR MaybeLineNumber

    Text:
    XML GET_TOKEN
    ST @CurrentToken,@Fac+1
    CLR @Fac
    DADD @Fac,@ProgramPointer
    BR GetToken

    MaybeLineNumber:
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR GetToken
    DINCT @ProgramPointer

    GetToken:
    XML GET_TOKEN
    RTN
.endproc

;; Makes a temporary string of a text in the scratchpad.
;;
;; In: TextAddress = the text's address; TextLength = its length.
.proc MakeTextString
    ST @TextLength,@StringSize+1
    CLR @StringSize
    CALL MakeString
    MOVE @StringSize,*TextAddress,RAM(@NewString)
    RTN
.endproc

;; Puts a column that is past the line's end in the line.
;;
;; In: Fac = a column, in a word; ValueType = the length of a line.
;; Out: Fac = the column in its line, from 1, in a word.
.proc TakeColumn
    DIV @ValueType,@Fac
    CZ @Fac+1
    BR HaveColumn
    ST @ValueType,@Fac+1

    HaveColumn:
    CLR @Fac
    RTN
.endproc

;; At a separator or the end of a PRINT, changes the return address, so that the caller goes on in <StatementDisplay>
;; with what the separator does.
.proc SeparatorReturn
    CZ @CurrentToken
    BR MaybeSeparator
    DST StatementDisplay::LineEnds,*SubroutineStack

    MaybeSeparator:
    CHE TOKEN_COMMA,@CurrentToken
    BR Return
    CH TOKEN_COLON,@CurrentToken
    BS Return
    DST StatementDisplay::Semicolon,*SubroutineStack

    ; In an INTERNAL file, all separators are the same
    CALL CheckDisplayType
    BR Return
    CEQ TOKEN_COMMA,@CurrentToken
    BR MaybeColon
    DST StatementDisplay::Comma,*SubroutineStack

    MaybeColon:
    CEQ TOKEN_COLON,@CurrentToken
    BR Return
    DST StatementDisplay::Colon,*SubroutineStack

    Return:
    RTN
.endproc

;; Reads a file's name, and makes its block.
;;
;; In: MakeFileBlock::FileNumber = the file's number.
;; Out: MakeFileBlock::FileBlock = the block.
.proc MakeFileBlock
    BlockSize = $02
    FileBlock = $04
    OutputPlace = $08
    CharacterOffset = $17
    FileNumber = $17

    PARSE TOKEN_COMMA
    CEQ TYPE_STRING,@ValueType
    BR StringNumberMismatch
    DST @StringLength,@BlockSize
    ADD FILE_NAME,@BlockSize+1
    XML PUSH_VALUE
    DST @BlockSize,@Fac
    CALL EditorEntries::GetSpace
    XML POP_VALUE
    DSUB @BlockSize,@FreeEnd
    DST @FreeEnd,@FileBlock
    DINC @FileBlock
    CLR RAM(@FileBlock)
    MOVE FILE_NAME - 1,RAM(@FileBlock),RAM(1(FileBlock))
    ST @BlockSize+1,RAM(FILE_USED(FileBlock))
    ST @StringLength+1,@BlockSize
    ST @StringLength+1,RAM(FILE_NAME_LENGTH(FileBlock))
    ST @FileNumber,RAM(FILE_NUMBER(FileBlock))
    DST @FileBlock,@OutputPlace
    DADD FILE_NAME,@OutputPlace
    CLR @CharacterOffset
.endproc

;; Copies a string's characters to the screen or a record.
;;
;; In: CopyCharacters::Count = how many; StringAddress = the first; CopyCharacters::OutputPlace = where to;
;; CopyCharacters::CharacterOffset = what to add to each.
.proc CopyCharacters
    Count = $02
    OutputPlace = $08
    CharacterOffset = $17

    CZ @Count
    BS Done
    ST @CharacterOffset,RAM(@OutputPlace)
    ADD RAM(@StringAddress),RAM(@OutputPlace)
    DINC @StringAddress
    DINC @OutputPlace
    DEC @Count
    BR CopyCharacters

    Done:
    RTN
.endproc

;; Ends the line: scrolls the screen, or writes the record, and starts the next.
;;
;; Out: EndRecord::OutputPlace = the new line's start; EndRecord::OutputColumn = 1.
.proc EndRecord
    ToColumn = $03
    FileBlock = $04
    OutputColumn = $06
    LastColumn = $07
    OutputPlace = $08
    CharacterOffset = $17

    CZ @CharacterOffset
    BS ToFile
    CALL ProgramEntries::Scroll
    ST 1,@OutputColumn
    BR StartScreen::StartRow

    ToFile:
    CLOG PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))
    BR Write

    ; Fixed records are filled with spaces, or zeros for the type INTERNAL
    ST @LastColumn,@ToColumn
    INC @ToColumn
    CALL PutSpaces

    Write:
    DEC @OutputColumn
    ST @OutputColumn,RAM(FILE_COUNT(FileBlock))
    CLR RAM(FILE_USED(FileBlock))
    CALL DoFileOperation
    .byte PAB_WRITE
    CLR @OutputPlace+1
    BR StartRecord::HavePlace
.endproc

;; Goes on with a file's record.
.proc StartRecord
    FileBlock = $04
    OutputColumn = $06
    LastColumn = $07
    OutputPlace = $08
    CharacterOffset = $17

    CLR @CharacterOffset
    ST RAM(FILE_LENGTH(FileBlock)),@LastColumn
    ST RAM(FILE_USED(FileBlock)),@OutputPlace+1

    HavePlace:
    ST @OutputPlace+1,@OutputColumn
    INC @OutputColumn
    CLR @OutputPlace
    DADD RAM(FILE_BUFFER(FileBlock)),@OutputPlace
    RTN
.endproc

;; Puts spaces up to a column, or zeros in an INTERNAL file.
;;
;; In: PutSpaces::ToColumn = the column.
.proc PutSpaces
    Character = $02
    ToColumn = $03
    OutputColumn = $06
    OutputPlace = $08
    CharacterOffset = $17

.if TI99_4 = 0
    CZ @ToColumn
    BR MaybeSome
    CZ @OutputColumn
    BR Put
    BR Done

    MaybeSome:
.endif
    CH @OutputColumn,@ToColumn
    BR Done

    Put:
    SUB @OutputColumn,@ToColumn
    ADD @ToColumn,@OutputColumn
    ST @CharacterOffset,@Character
    CALL CheckDisplayType
    BR PutNext
    ADD ' ',@Character

    PutNext:
    ST @Character,RAM(@OutputPlace)
    DINC @OutputPlace
    DEC @ToColumn
    BR PutNext

    Done:
    RTN
.endproc

;; Puts a string on the screen or in records, with a new line where one is full.
;;
;; In: StringAddress = the first character; StringLength = how many.
.proc PutString
    Count = $02
    OutputColumn = $06
    LastColumn = $07
    CharactersLeft = $0C

    ST @StringLength+1,@CharactersLeft

    NextPart:
    CZ @CharactersLeft
    BS Done

    CheckRoom:
    ST @LastColumn,@Count
    SUB @OutputColumn,@Count
    INC @Count
    CHE @CharactersLeft,@Count
    BS AllFits

    ; A string that doesn't fit starts on a new line, but for one that is at the line's start already
    CEQ 1,@OutputColumn
    BS Put
    CALL EndRecord
    BR CheckRoom

    AllFits:
    ST @CharactersLeft,@Count

    Put:
    SUB @Count,@CharactersLeft
    ADD @Count,@OutputColumn
    CALL CopyCharacters
    BR NextPart

    Done:
    RTN
.endproc

;; Goes on with the screen's last row, where the last PRINT stopped.
.proc StartScreen
    FileBlock = $04
    OutputColumn = $06
    LastColumn = $07
    OutputPlace = $08
    CharacterOffset = $17

    CLR @FileBlock
    ST SCREEN_OFFSET,@CharacterOffset
    ST 1,@OutputColumn
    CZ @ScreenColumn
    BS SetLast
    ST @ScreenColumn,@OutputColumn
    DECT @OutputColumn

    SetLast:
    ST SCREEN_COLUMNS - 4,@LastColumn

    StartRow:
    ST @OutputColumn,@OutputPlace+1
    CLR @OutputPlace
    DADD InputRow+1,@OutputPlace
    RTN
.endproc

;; Does the operation whose number follows the call, or shows I/O ERROR.
;;
;; In: DoFileOperation::FileBlock = the file's block.
.proc DoFileOperation
    FileBlock = $04
    Operation = $56

    FETCH @Operation
    ST @Operation,RAM(FILE_OPERATION(FileBlock))

    Again:
    CALL TryFileOperation
    BR IoError
    RTN
.endproc

;; Calls the file's device.
;;
;; Out: GplStatus = the condition, set if there was no error.
.proc TryFileOperation
    FileBlock = $04

    ST SCREEN_OFFSET,RAM(FILE_OFFSET(FileBlock))
.if TI99_4
    MOVE 29,@Fac,RAM(SavedScratchpad)
.else
    MOVE 30,@Fac,RAM(SavedScratchpad)
.endif
    DST @FileBlock,@NamePointer
    DADD FILE_NAME_LENGTH,@NamePointer
    CALL CallDevice
    .byte LIST_DEVICES
.if TI99_4
    MOVE 29,RAM(SavedScratchpad),@Fac
.else
    MOVE 30,RAM(SavedScratchpad),@Fac
.endif
    BS Return
    CLOG PAB_ERROR,RAM(FILE_FLAGS(FileBlock))

    Return:
    RTNC
.endproc

.if TI99_4
;; I/O ERROR for an OPEN.
.proc OpenError
    CALL DropFileBlock
.endproc

;; Shows I/O ERROR, or the warning for a file that <CloseAll> closes.
.proc IoError
    SUB 2 * 2,@SubroutineStack
    DCEQ CloseAll::CloseLast,*SubroutineStack
    BR Error
    CALL EditorEntries::Warning
    .dbyt MessageIoError
    RTN

    Error:
    ADD 2 * 2,@SubroutineStack

    Show:
    CALL EditorEntries::Error
    .dbyt MessageIoError
    B BasicEntries::ForgetAndRead
.endproc

.proc FileError
    CALL EditorEntries::Error
    .dbyt MessageFileError

    InputError:
    CALL EditorEntries::Error
    .dbyt MessageInputError

    DataError:
    CALL EditorEntries::Error
    .dbyt MessageDataError
.endproc

Unused4CF4:
    .res 12, 0
.else
;; Reads a variable's name and subscripts, for its address and its value.
.proc ReadVariable
    CHE $80,@CurrentToken
    BS IncorrectFileStatement
    XML READ_NAME
    XML FIND_VALUE
    RTN
.endproc

Unused4CF4:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
.endif

;; More of this GROM's routines, at fixed addresses.
.proc ProgramEntries
    ;; <ScrollScreen>.
    Scroll:
    BR ScrollScreen

    ;; <CopyString>.
    CopyText:
    BR CopyString

    ;; <StartProgram>.
    Start:
    BR StartProgram

    ;; <GetLineNumber>.
    LineNumber:
    BR GetLineNumber

    ;; <FindDataLine>.
    FindData:
    BR FindDataLine

    ;; <ShowLineNumber>.
    ShowNumber:
    BR ShowLineNumber

    ;; <StartProgram::GoOn>.
    GoOn:
    BR StartProgram::GoOn

    ;; <DoService::Stop>.
    Break:
    BR DoService::Stop

    ;; <ReadRunLine>.
    ReadRun:
    BR ReadRunLine

    ;; <GetStringSpace>.
    GetString:
    BR GetStringSpace

    ;; <DropParameter>.
    EndFunction:
    BR DropParameter

    ;; <TextToNumber>.
    ToNumber:
    BR TextToNumber

    ;; <CollectStrings>.
    Collect:
    BR CollectStrings
.endproc

;; The subprograms of CALL: the next item, the routine, and the name after its length.
SubprogramItems:
    .dbyt ItemClear, CallSound
    .byte .strlen("SOUND"), "SOUND"

ItemClear:
    .dbyt ItemColor, CallClear
    .byte .strlen("CLEAR"), "CLEAR"

ItemColor:
    .dbyt ItemGchar, CallColor
    .byte .strlen("COLOR"), "COLOR"

ItemGchar:
    .dbyt ItemHchar, CallGchar
    .byte .strlen("GCHAR"), "GCHAR"

ItemHchar:
    .dbyt ItemVchar, CallHchar
    .byte .strlen("HCHAR"), "HCHAR"

ItemVchar:
    .dbyt ItemChar, CallVchar
    .byte .strlen("VCHAR"), "VCHAR"

ItemChar:
    .dbyt ItemKey, CallChar
    .byte .strlen("CHAR"), "CHAR"

ItemKey:
    .dbyt ItemJoyst, CallKey
    .byte .strlen("KEY"), "KEY"

ItemJoyst:
    .dbyt ItemScreen, CallJoyst
    .byte .strlen("JOYST"), "JOYST"

ItemScreen:
    .dbyt 0, CallScreen
    .byte .strlen("SCREEN"), "SCREEN"

.proc BadValue
    CALL EditorEntries::Error
    .dbyt MessageBadValue
.endproc

.proc StringNumberMismatch
    CALL EditorEntries::Error
    .dbyt MessageStringNumberMismatch
.endproc

.if TI99_4
;; <ScrollScreen::ClearRow>, for the other GROM.
.proc ToClearRow
    BR ScrollScreen::ClearRow
.endproc
.else
Unused4D86:
    .byte $56, $D4
.endif

.if TI99_4 = 0
.proc ToCantDoThat
    BR ReportError::CantDoThat
.endproc
.endif

;; Reads the number after RUN.
;;
;; Out: ReadRunLine::RunLine = the line's address in the line number table, by default the first line's; ProgramRuns =
;; its number.
.proc ReadRunLine
    RunLine = $34

    DDEC @ScreenPlace
    CALL EditorEntries::NextCharacter
    BS First
    CALL EditorEntries::NumberOption
    DCHE @InputEnd,@ScreenPlace
    BR ReportError::Incorrect
    CALL EditorEntries::Find
    BR ReportError::BadLineNumber
    DST @LinePointer,@RunLine
    BR Start

    First:
    DST @LastLine,@RunLine
    DSUB 3,@RunLine

    Start:
    DST RAM(@RunLine),@ProgramRuns
    BR ScrollScreen
.endproc

;; Starts the program that was scanned, or the statement that was typed: gives the console ROM its entries of GPL, and
;; goes to it.
.proc StartProgram
    RunLine = $34

    DCZ @ProgramRuns
    BS Typed
    DST @RunLine,@LinePointer
    DINCT @LinePointer
    DST @LastLine,@DataLine
    CALL FindDataLine

    GoOn:
    AND .lobyte(~FLAG_SCAN),@BasicFlags
    ST 3,@ScreenColumn

    NextRun:
    ; The program ends after the first entry of the table
    DCH @FirstLine,@LinePointer
    BR DoService::End
    BR Run

    Typed:
    DST CrunchBuffer,@ProgramPointer

    Run:
    DST DoService,@BasicServices
    DST GplTable,@GplRoutines
    DCZ @ProgramRuns
    BS Execute

    ; A program's screen is light green, with black characters
    BACK 3
    ST $10,RAM(ColorTable+15)
    MOVE 16,RAM(ColorTable+15),RAM(ColorTable+16)

    Execute:
    EXEC
.endproc

;; What the console ROM can't do itself.
;;
;; In: BasicRequest = 0 at the program's end, or a REQUEST_ value as in [the console ROM](Ti99Console.asm), or 3 for the
;; error in
;; <BasicError>.
.proc DoService
    CASE @BasicRequest
    BR End                                  ; the program's end
    BR Breakpoint                           ; CLEAR, or a breakpoint
    BR Trace                                ; TRACE
    BR ReportError                          ; an error
    BR WarningService                       ; a number that is too big
    BR PowerService                         ; the operator ^
    BR FunctionService                      ; a function of the program
    BR StringService                        ; space for a string
    BR ConcatenateService                   ; the operator &
    BR CollectService                       ; room for the value stack

    Trace:
    ; The line's number in <>, after what is on the row
    CLR @ScreenPlace
    ST @ScreenColumn,@ScreenPlace+1
    DADD InputRow-1,@ScreenPlace
    DCH InputRow+24,@ScreenPlace
    BR ShowTrace
    CALL ScrollScreen
    DST InputRow+2,@ScreenPlace

    ShowTrace:
    ST '<' + SCREEN_OFFSET,RAM(@ScreenPlace)
    DINC @ScreenPlace
    CALL ShowLineNumber
    ST '>' + SCREEN_OFFSET,RAM(@ScreenPlace)
    DSUB InputRow-2,@ScreenPlace
    ST @ScreenPlace+1,@ScreenColumn
    DCLR @BasicError
    RTNB

    Breakpoint:
    CZ @GromFlag
    BR StartProgram::Execute

    ; A breakpoint is only for once
    AND $7F,RAM(@LinePointer)
    SCAN

    Stop:
    DST @LinePointer,RAM(ContinuePlace)

    ShowBreak:
    CZ @GromFlag
    BR StartProgram::NextRun
    CALL ScrollScreen
    CALL BadTone
    MOVE 16,ROM(TextBreakpoint),RAM(InputRow+2)
    DST InputRow+18,@ScreenPlace
    CALL ShowLineNumber

    ToCommands:
    CALL BasicEntries::Screen

    Commands:
    B BasicEntries::CommandLoop

    ;; The program's end: ** DONE **, and the files are closed. A program in GROM goes back to what started it.
    ;; The TI-99/4's Equation Calculator only goes on.
    End:
.if TI99_4
    CZ @CalculatorRuns
    BR Return
.endif
    DCZ @ProgramRuns
    BS ToCommands
    CALL ScrollScreen
    FMT
    col 2
    row 23
    hscreen "** DONE **"
    fend
    DST @ValueStackBase,@ValueStack
    DCLR @ProgramRuns
    CALL FileEntries::CloseFiles
    CALL ScrollScreen
    CZ @GromFlag
    BS ToCommands

.if TI99_4
    Return:
.endif
    RTN
.endproc

;; The GPL routines of the statements and functions, for the console ROM's tables <StatementTable> and <ValueTable>.
.proc GplTable
    BR StatementFor                         ; FOR
    BR StatementBreak                       ; BREAK
    BR StatementUnbreak                     ; UNBREAK
    BR StatementTrace                       ; TRACE
    BR StatementUntrace                     ; UNTRACE
    BR FileEntries::Read                    ; READ
    BR FileEntries::Print                   ; PRINT
    BR StatementCall                        ; CALL
    BR ValueString                          ; a string in quotes
    BR FileEntries::Restore                 ; RESTORE
    BR StatementRandomize                   ; RANDOMIZE
    BR FileEntries::Input                   ; INPUT
    BR FileEntries::Open                    ; OPEN
    BR FileEntries::Close                   ; CLOSE
    BR ValueParentheses                     ; (
    BR ValuePlus                            ; +
    BR ValueMinus                           ; -
    BR FunctionAbs                          ; ABS
    BR FunctionAtn                          ; ATN
    BR FunctionCos                          ; COS
    BR FunctionExp                          ; EXP
    BR FunctionInt                          ; INT
    BR FunctionLog                          ; LOG
    BR FunctionSgn                          ; SGN
    BR FunctionSin                          ; SIN
    BR FunctionSqr                          ; SQR
    BR FunctionTan                          ; TAN
    BR FunctionLen                          ; LEN
    BR FunctionChr                          ; CHR$
    BR FunctionRnd                          ; RND
    BR FileEntries::Display                 ; DISPLAY
    BR FileEntries::Delete                  ; DELETE
    BR FunctionSeg                          ; SEG$
    BR FunctionStr                          ; STR$
    BR FunctionVal                          ; VAL
    BR FunctionPos                          ; POS
    BR FunctionAsc                          ; ASC
.endproc

;; EOF, the table's last entry.
.proc ToFunctionEof
    B FileEntries::Eof
.endproc

.proc FunctionAbs
    CALL CheckParenthesis
    PARSE TOKEN_ABS
    CALL CheckNumber
    DABS @Fac
    CONT
.endproc

.proc FunctionAtn
    FunctionAddress = $5C

    DST Arctangent,@FunctionAddress
    BR DoFunction
.endproc

.proc FunctionCos
    FunctionAddress = $5C

    DST Cosine,@FunctionAddress
    BR DoFunction
.endproc

.proc FunctionExp
    FunctionAddress = $5C

    DST Exponential,@FunctionAddress
    BR DoFunction
.endproc

.proc FunctionInt
    CALL CheckParenthesis
    PARSE TOKEN_INT
    CALL CheckNumber
    CALL GreatestInteger
    CONT
.endproc

.proc FunctionLog
    FunctionAddress = $5C

    DST Logarithm,@FunctionAddress
    BR DoFunction
.endproc

;; RND: random digits in base 100 after the point.
.proc FunctionRnd
    DigitPlace = $10

    ST $3F,@Fac
    ST Fac + 1,@DigitPlace

    SkipZeros:
    ; A first digit of 0 makes the exponent smaller instead
    RAND $63
    CZ @RandomByte
    BR PutDigit
    DEC @Fac
    CZ @Fac
    BS Zero
    BR SkipZeros

    NextDigit:
    RAND $63

    PutDigit:
    ST @RandomByte,*DigitPlace
    CEQ Fac + 7,@DigitPlace
    BS Done
    INC @DigitPlace
    BR NextDigit

    Zero:
    CLR @Fac+1

    Done:
    CONT
.endproc

.proc FunctionSgn
    CALL CheckParenthesis
    PARSE TOKEN_SGN
    CALL CheckNumber
    DCZ @Fac
    BS Done
    CLOG $80,@Fac
    MOVE 8,ROM(FloatOne),@Fac
    BS Done
    DNEG @Fac

    Done:
    CONT
.endproc

.proc FunctionSin
    FunctionAddress = $5C

    DST Sine,@FunctionAddress
    BR DoFunction
.endproc

.proc FunctionSqr
    FunctionAddress = $5C

    DST SquareRoot,@FunctionAddress
    BR DoFunction
.endproc

.proc FunctionTan
    FunctionAddress = $5C

    DST Tangent,@FunctionAddress
.endproc

;; Evaluates a function's argument, and goes to the monitor's routine, which returns to <DoFunction::Return>: both
;; addresses are pushed for that.
;;
;; In: DoFunction::FunctionAddress = the routine.
.proc DoFunction
    FunctionAddress = $5C

    CALL CheckStacks
    CALL CheckParenthesis
    INCT @SubroutineStack
    DST DoFunction::Return,*SubroutineStack
    INCT @SubroutineStack
    DST @FunctionAddress,*SubroutineStack
    PARSE $FF
    CALL CheckNumber
    CLR @FloatError
    RTN

    Return:
    CZ @FloatError
    BS ValueParentheses::Done
    CH 1,@FloatError
    BR NumberTooBig
.endproc

.proc BadArgument
    CALL EditorEntries::Error
    .dbyt MessageBadArgument
.endproc

;; Shows STRING-NUMBER MISMATCH if <Fac> isn't a number.
.proc CheckNumber
    CEQ TYPE_STRING,@ValueType
    BS StringNumberMismatch
    RTN
.endproc

;; Shows MEMORY FULL if there isn't room for another expression.
.proc CheckStacks
    StackEnd = $5E

    CHE STACK_LIMIT + 2,@SubroutineStack
    BS ReportError::MemoryFull
    DST @ValueStack,@StackEnd
    DADD 40,@StackEnd
    DCHE @ValueStackLimit,@StackEnd
    BR Done
    CALL CollectStrings
    DCHE @ValueStackLimit,@StackEnd
    BS ReportError::MemoryFull

    Done:
    RTN
.endproc

;; A value in parentheses.
.proc ValueParentheses
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS ReportError::Incorrect
    PARSE TOKEN_LEFT_PARENTHESIS
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR ReportError::Incorrect
    XML GET_TOKEN

    Done:
    CONT
.endproc

;; The sign -.
.proc ValueMinus
    PARSE TOKEN_SUBTRACT
    DNEG @Fac

    CheckValue:
    CH LAST_NUMBER,@ValueType
    BS ReportError::Incorrect
    CONT
.endproc

;; The sign +.
.proc ValuePlus
    PARSE TOKEN_ADD
    BR ValueMinus::CheckValue
.endproc

;; FOR. Its place on the value stack is three items: the limit, the step, and the variable with <LOOP_MARK> and the
;; line, for <StatementNext> in the console ROM.
.proc StatementFor
    VariableValue = $00
    Loops = $00
    LoopLine = $02
    LastEntry = $04
    StackItem = $5C
    ItemsSize = $5E

    CGT 0,@CurrentToken
    BR ReportError::Incorrect
    XML READ_NAME
    CZ RAM(@Fac)
    BR ReportError::Incorrect
    CEQ TOKEN_EQUAL,@CurrentToken
    BR ReportError::Incorrect
    XML FIND_VALUE
    XML GET_TOKEN
    ST LOOP_MARK,@ValueType

    ; A loop with the same variable that didn't end goes
    DST @LinePointer,@StringLength
    DST @ValueStack,@StackItem

    FindLoop:
    DCGT @ValueStackBase,@StackItem
    BR NewLoop
    CEQ LOOP_MARK,RAM(2(StackItem))
    BR Another
    DCEQ @Fac,RAM(@StackItem)
    BS Found
    DSUB 3 * 8,@StackItem
    BR FindLoop

    Another:
    DSUB 8,@StackItem
    BR FindLoop

    Found:
    DST @ValueStack,@ItemsSize
    DSUB @StackItem,@ItemsSize
    BS Removed
    MOVE @ItemsSize,RAM(8(StackItem)),RAM(-16(StackItem))

    Removed:
    DSUB 3 * 8,@ValueStack

    NewLoop:
    ; The variable's item three times, to make room
    XML PUSH_VALUE
    XML PUSH_VALUE
    XML PUSH_VALUE
    PARSE TOKEN_TO
    XML PUSH_VALUE
    CEQ TOKEN_TO,@CurrentToken
    BR ReportError::Incorrect
    XML GET_TOKEN
    PARSE TOKEN_STEP
    CH LAST_NUMBER,@ValueType
    BS StringNumberMismatch

    ; The limit goes below the initial value and the variable
    DSUB 4 * 8,@ValueStack
    XML PUSH_VALUE
    CZ @CurrentToken
    BS StepOne
    CEQ TOKEN_STEP,@CurrentToken
    BR ReportError::Incorrect
    DADD 3 * 8,@ValueStack
    XML GET_TOKEN
    PARSE 0
    DSUB 3 * 8,@ValueStack
    DCZ @Fac
    BS BadValue
    CH LAST_NUMBER,@ValueType
    BS StringNumberMismatch
    BR PutStep

    StepOne:
    MOVE 8,ROM(FloatOne),@Fac

    PutStep:
    XML PUSH_VALUE

    ; The variable gets the initial value
    DADD 2 * 8,@ValueStack
    XML POP_VALUE
    XML ASSIGN_VALUE
    DADD 8,@ValueStack

    ; Compared with the limit, by the step's sign: the loop may not run at all
    DST RAM(4(ValueStack)),@VariableValue
    MOVE 8,RAM(@VariableValue),@Arg
    MOVE 8,RAM(-16(ValueStack)),@Fac
    XML FLOAT_COMPARE
    BS Runs
    CLOG $80,RAM(-8(ValueStack))
    BR Downwards
    GT
    BS Skip

    Runs:
    CONT

    Downwards:
    GT
    BS Runs

    Skip:
    ; The loop's NEXT, past the loops inside
    ST 1,@Loops
    DST @LinePointer,@LoopLine
    DST @FirstLine,@LastEntry
    DINCT @LastEntry

    NextLine:
    DCEQ @LastEntry,@LinePointer
    BR ReadLine
    DST @LoopLine,@LinePointer
    BR ReportError::CantDoThat

    ReadLine:
    CALL EditorEntries::LineBefore
    CEQ TOKEN_FOR,@CurrentToken
    BR MaybeNext
    INC @Loops
    BR Continue

    MaybeNext:
    CEQ TOKEN_NEXT,@CurrentToken
    BR Continue
    DEC @Loops
    BS AfterNext

    Continue:
    BR NextLine

    AfterNext:
    XML GET_TOKEN
    CZ @CurrentToken
    BS ReportError::Incorrect
    XML READ_NAME
    DCEQ RAM(@ValueStack),@Fac
    BR ReportError::CantDoThat
    DSUB 3 * 8,@ValueStack
    CLR @CurrentToken
    CONT
.endproc

;; 1 in floating point.
FloatOne:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; RANDOMIZE: a new start for RND, by the time or a number.
.proc StatementRandomize
    CZ @CurrentToken
    BR WithSeed
    ST @VdpTimer,@RandomSeed+1
    CONT

    WithSeed:
    PARSE 0
    CALL CheckNumber
    DST @Fac,@RandomSeed
    CONT
.endproc

;; CALL: finds the subprogram's name in the cards and the GROMs.
.proc StatementCall
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BR ReportError::Incorrect
    CLR @StringSize
.if TI99_4
    CZ @GromFlag
    BR InGrom
    DST @ProgramPointer,@NamePointer
    BR Call

    InGrom:
    ; The name is copied out of GROM
.else
    DST @ProgramPointer,@NamePointer

    ; The name is copied out of GROM
    CZ @GromFlag
    BS Call
.endif
    MOVE 1,ROM(0(ProgramPointer)),@StringSize+1
    INC @StringSize+1
    MOVE @StringSize,ROM(0(ProgramPointer)),RAM(CrunchBuffer)
    DST CrunchBuffer,@NamePointer
    DADD @StringSize,@ProgramPointer

    Call:
    CALL CallDevice
    .byte LIST_SUBPROGRAMS
    BS BadName
    CZ @CurrentToken
    BR ReportError::Incorrect
    CONT

    BadName:
    CALL EditorEntries::Error
    .dbyt MessageBadName
.endproc

;; A string in quotes: a temporary copy.
.proc ValueString
    DST @ProgramPointer,@StringSource
    CALL CopyProgramText
    DADD @StringLength,@ProgramPointer
    XML GET_TOKEN
    CONT
.endproc

;; Makes a string of the program's text.
;;
;; In: CurrentToken = its length; StringSource = its address.
.proc CopyProgramText
    ST @CurrentToken,@StringLength+1
.endproc

;; Makes a string of a text in the program.
;;
;; In: StringLength = its length, in the second byte; StringSource = its address.
;; Out: Fac = the string.
.proc CopyString
    SourceInGrom = $52

    CLR @StringLength
    DST @StringLength,@StringSize
    CALL GetStringSpace
    ST @GromFlag,@SourceInGrom

    SetValue:
    DST TEMPORARY_STRING,@Fac
    DST @NewString,@StringAddress
    DST TYPE_STRING * $0100,@ValueType

    CopyCharacters:
    DCZ @StringSize
    BS Done
    CZ @SourceInGrom
    BR FromGrom
    MOVE @StringSize,RAM(@StringSource),RAM(@NewString)
    BR Done

    FromGrom:
    MOVE @StringSize,ROM(0(StringSource)),RAM(@NewString)

    Done:
    RTN
.endproc

;; Makes a string of a text in VDP RAM.
;;
;; In: StringSize = its length; StringSource = its address.
.proc CopyFromRam
    SourceInGrom = $52

    CALL GetStringSpace
    CLR @SourceInGrom
    BR CopyString::SetValue
.endproc

;; Space for a string, for the console ROM.
.proc StringService
    CALL GetStringSpace
    CLR @BasicRequest
    RTNB
.endproc

;; Finds the space for a string at the end of the others. In front of its characters are the address of the variable
;; or the value stack's entry that has it, 0 for now, and its length, and the length again is after them.
;;
;; In: StringSize = its length.
;; Out: NewString = its first character's address.
.proc GetStringSpace
    NewLimit = $56
    LeastLimit = $58

    DADD 4,@StringSize
    DST @ValueStackLimit,@NewLimit
    DSUB @StringSize,@NewLimit
    DST @ValueStack,@LeastLimit
    DADD 64,@LeastLimit
    DCH @LeastLimit,@NewLimit
    BS HasRoom
    CALL CollectStrings
    DST @ValueStack,@LeastLimit
    DADD 64,@LeastLimit
    DST @ValueStackLimit,@NewLimit
    DSUB @StringSize,@NewLimit
    DCH @LeastLimit,@NewLimit
    BR ReportError::MemoryFull

    HasRoom:
    DSUB 4,@StringSize
    ST @StringSize+1,RAM(@ValueStackLimit)
    DSUB @StringSize,@ValueStackLimit
    DST @ValueStackLimit,@NewString
    DSUB 4,@ValueStackLimit
    DCLR RAM(1(ValueStackLimit))
    ST @StringSize+1,RAM(3(ValueStackLimit))
    RTN
.endproc

;; Room for the value stack, for the console ROM.
.proc CollectService
    CLR @BasicRequest
    CALL CollectStrings
    RTNB
.endproc

;; Moves the strings that a variable or an entry of the value stack has up, over those that nothing has any more.
;;
;; Out: StringTop = <FreeEnd>, from where the strings go down again; ValueStackLimit = the end below them.
.proc CollectStrings
    OldString = $52
    NewPlace = $54
    StringBytes = $56
    StringVariable = $58

    DST @FreeEnd,@NewPlace
    DST @StringTop,@OldString

    ; From the highest, by the length after each
    DST @FreeEnd,@StringTop
    DINC @OldString

    NextString:
    DDEC @OldString
    CLR @StringBytes
    ST RAM(@OldString),@StringBytes+1
    DCHE @OldString,@ValueStackLimit
    BR CheckString
    DST @NewPlace,@ValueStackLimit
    RTN

    CheckString:
    DSUB @StringBytes,@OldString
    DSUB 3,@OldString
    DCZ RAM(@OldString)
    BS NextString
    CALL MoveStringUp
    DADD 4,@NewPlace
    DST RAM(-3(NewPlace)),@StringVariable

    ; The variable or the entry gets the new address
    DST @NewPlace,RAM(@StringVariable)
    DSUB 4,@NewPlace
    BR NextString
.endproc

;; Pushes a string, or shows STRING-NUMBER MISMATCH, and gets the next token.
.proc PushString
    CEQ TYPE_STRING,@ValueType
    BR StringNumberMismatch
    XML PUSH_VALUE
    XML GET_TOKEN
    RTN
.endproc

;; The operator &, for the console ROM: at most 255 characters.
.proc ConcatenateService
    SourceInGrom = $52
    SecondString = $60
    SecondLength = $62
    CopyPlace = $64
    LengthLeft = $68

    CLR @BasicRequest
    CALL PushString
    PARSE TOKEN_CONCATENATE
    CEQ TYPE_STRING,@ValueType
    BR StringNumberMismatch
    DST @StringLength,@StringSize
    DADD RAM(6(ValueStack)),@StringSize
    DCH 255,@StringSize
    BR HaveLength
    DST 255,@StringSize

    HaveLength:
    DST @StringSize,@LengthLeft
    XML PUSH_VALUE
    CALL GetStringSpace
    XML POP_VALUE
    MOVE 8,@Fac,@Arg
    XML POP_VALUE
    DST @StringAddress,@StringSource
.if TI99_4
    CALL FreeTemporary
.endif
    DST @StringLength,@StringSize
    CLR @SourceInGrom
    CALL CopyString::SetValue
    DCZ @SecondLength
    BS Done
    DST @NewString,@CopyPlace
    DADD @StringLength,@CopyPlace
    DSUB @StringLength,@LengthLeft
    DCZ @LengthLeft
    BS Done
    MOVE @LengthLeft,RAM(@SecondString),RAM(@CopyPlace)
    DADD @LengthLeft,@StringLength

    Done:
    DST @SecondString,@StringSource
.if TI99_4
    CALL FreeTemporary
.endif
    CONT
.endproc

;; SEG$: a string, the first character's number, and how many.
.proc FunctionSeg
    SourceInGrom = $52
    Excess = $56
    PartLength = $5C
    PartStart = $5E

    CALL CheckParenthesis
    XML GET_TOKEN
    PARSE TOKEN_COMMA
    CEQ TOKEN_COMMA,@CurrentToken
    BR ReportError::Incorrect
    CALL PushString
    PARSE TOKEN_COMMA
    CEQ TOKEN_COMMA,@CurrentToken
    BR ReportError::Incorrect
    CALL TakeWord
    DCZ @Fac
    BS BadValue
    XML PUSH_VALUE
    XML GET_TOKEN
    PARSE TOKEN_RIGHT_PARENTHESIS
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR ReportError::Incorrect
    CALL TakeWord
    DST @Fac,@PartLength
    XML POP_VALUE
    DST @Fac,@PartStart
    XML POP_VALUE
    DST @PartStart,@Excess
    DCH @StringLength,@Excess
    BS Empty

    ; No more than there is after the first
    DADD @PartLength,@Excess
    DSUB @StringLength,@Excess
    DDEC @Excess
    DCGE 0,@Excess
    BR MakePart
    DST @StringLength,@PartLength
    DSUB @PartStart,@PartLength
    DINC @PartLength

    MakePart:
    DST @PartLength,@StringSize
    XML PUSH_VALUE
    CALL GetStringSpace
    XML POP_VALUE
    DST @StringAddress,@StringSource
.if TI99_4
    CALL FreeTemporary
.endif
    DADD @PartStart,@StringSource
    DDEC @StringSource
    DST @StringSize,@StringLength
    CLR @SourceInGrom
    CALL CopyString::SetValue
    XML GET_TOKEN
    CONT

    Empty:
    DCLR @PartLength
    BR MakePart
.endproc

.proc FunctionLen
    CALL CheckParenthesis
    PARSE $FF
    CEQ TYPE_STRING,@ValueType
    BR StringNumberMismatch
    ST @StringLength+1,@Arg
.endproc

;; Ends a function with a byte's value in floating point.
;;
;; In: Arg = the byte.
.proc ByteToNumber
    CLR @Arg+1
    MOVE 8,ROM(FloatOne),@Fac
    CH 99,@Arg
    BR PutDigits
    EX @Arg,@Arg+1
    DIV 100,@Arg
    INC @Fac

    PutDigits:
    DST @Arg,@Fac+1
    CZ @Fac+1
    BR Done
    CLR @Fac

    Done:
    CONT
.endproc

.proc FunctionChr
    CALL CheckParenthesis
    PARSE $FF
    CALL TakeWord
    DST 1,@StringSize
    ST @Fac+1,RAM(OneCharacter)
    DST OneCharacter,@StringSource
    CALL CopyFromRam
    DST 1,@StringLength
    CONT
.endproc

.proc FunctionAsc
    CALL CheckParenthesis
    PARSE $FF
    CEQ TYPE_STRING,@ValueType
    BR StringNumberMismatch
    CZ @StringLength+1
    BS BadArgument
    ST RAM(@StringAddress),@Arg
    BR ByteToNumber
.endproc

;; STR$: the number's text without the space before it.
.proc FunctionStr
    CALL CheckParenthesis
    PARSE $FF
    CHE LAST_NUMBER + 1,@ValueType
    BS StringNumberMismatch
    CLR @TextAddress
    CALL ConvertNumber
    CEQ ' ',*TextAddress
    BR CopyText
    INC @TextAddress
    DEC @TextLength

    CopyText:
    CLR @StringSize
    ST @TextLength,@StringSize+1
    MOVE @StringSize,*TextAddress,RAM(SavedScratchpad)
    DST SavedScratchpad,@StringSource
    CALL CopyFromRam
    DST @StringSize,@StringLength
    CONT
.endproc

;; VAL: the text without the spaces at its ends has to be a number.
.proc FunctionVal
    TextEnd = $0C
    SourceInGrom = $52

    CALL CheckParenthesis
    PARSE $FF
    CEQ TYPE_STRING,@ValueType
    BR StringNumberMismatch
    CZ @StringLength+1
    BS BadArgument
    DST @StringAddress,@StringSource
    DADD @StringLength,@StringSource
    DDEC @StringSource
    DST @StringLength,@StringSize

    SkipSpaces:
    CEQ ' ',RAM(@StringSource)
    BR HaveLength
    DDEC @StringSize
    BS BadArgument
    DDEC @StringSource
    B SkipSpaces

    HaveLength:
    ; A space ends the copy for the conversion
    DINC @StringSize
    XML PUSH_VALUE
    CALL GetStringSpace
    XML POP_VALUE
    DST @StringAddress,@StringSource
    CLR @SourceInGrom
    CALL CopyString::CopyCharacters
    DADD @NewString,@TextEnd
    DDEC @TextEnd
    ST ' ',RAM(@TextEnd)
    DST @NewString,@TextLength

    SkipLeading:
    CEQ ' ',RAM(@TextLength)
    BR Convert
    DINC @TextLength
    B SkipLeading

    Convert:
    CLR @ValueType
    CLR @FloatError
    XML TO_NUMBER
    DCEQ @TextEnd,@TextLength
    BR BadArgument
    CZ @FloatError
    BR NumberTooBig
    CONT
.endproc

;; POS: a string, the one to find in it, and where to start.
.proc FunctionPos
    Offset = $0C
    Position = $0D
    ComparedPlace = $5C
    SearchedString = $60
    SearchedLength = $63
    CharactersLeft = $64

    CALL CheckParenthesis
    XML GET_TOKEN
    PARSE TOKEN_COMMA
    CEQ TOKEN_COMMA,@CurrentToken
    BR ReportError::Incorrect
    CALL PushString
    PARSE TOKEN_COMMA
    CEQ TOKEN_COMMA,@CurrentToken
    BR ReportError::Incorrect
    CALL PushString
    PARSE TOKEN_RIGHT_PARENTHESIS
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR ReportError::Incorrect
    CALL TakeWord
    DCZ @Fac
    BS BadValue
    DST @Fac,@Offset
    DDEC @Offset
    XML POP_VALUE
    MOVE 8,@Fac,@Arg
    XML POP_VALUE
    CZ @StringLength+1
    BS NotFound
.if TI99_4
    CGT @Position,@StringLength+1
    BR NotFound
.else
    CH @Position,@StringLength+1
    BR NotFound
.endif
    CZ @SearchedLength
    BS Found
    DADD @Offset,@StringAddress
    SUB @Position,@StringLength+1

    NextPlace:
.if TI99_4
    CGE @SearchedLength,@StringLength+1
    BR NotFound
.else
    CHE @SearchedLength,@StringLength+1
    BR NotFound
.endif
    DST @StringAddress,@Fac
    DST @SearchedString,@ComparedPlace
    ST @SearchedLength,@CharactersLeft

    Compare:
    CEQ RAM(@Fac),RAM(@ComparedPlace)
    BR Advance
    DINC @Fac
    DINC @ComparedPlace
    DEC @CharactersLeft
    BR Compare

    Found:
    INC @Position

    GivePosition:
    ST @Position,@Arg
    XML GET_TOKEN
    BR ByteToNumber

    Advance:
    INC @Position
    DEC @StringLength+1
    DINC @StringAddress
    BR NextPlace

    NotFound:
    CLR @Position
    BR GivePosition
.endproc

;; Moves a string with its lengths and address up, in parts so that a part doesn't overlap its new place.
.proc MoveStringUp
    OldString = $52
    NewPlace = $54
    StringBytes = $56
    PartSize = $58
    PartPlace = $5A

    DADD 4,@StringBytes

    NextPart:
    DST @NewPlace,@PartSize
    DSUB @OldString,@PartSize
    DSUB @StringBytes,@PartSize
.if TI99_4 = 0
    DINC @PartSize
    BS InPlace
.endif
    DCHE @StringBytes,@PartSize
    BR MovePart
    DST @StringBytes,@PartSize

    MovePart:
    DST @OldString,@PartPlace
    DADD @StringBytes,@PartPlace
    DSUB @PartSize,@PartPlace
    DSUB @PartSize,@NewPlace
    MOVE @PartSize,RAM(@PartPlace),RAM(1(NewPlace))
.if TI99_4
    DSUB @PartSize,@StringBytes
    DCZ @StringBytes
    BR NextPart
.else
    DSUB @PartSize,@StringBytes
    BR NextPart
    RTN

    InPlace:
    DSUB @StringBytes,@NewPlace
.endif
    RTN
.endproc

.proc StatementTrace
    OR FLAG_TRACE,@BasicFlags
    CONT
.endproc

.proc StatementUntrace
    AND .lobyte(~FLAG_TRACE),@BasicFlags
    CONT
.endproc

;; BREAK: stops the program, or marks lines to stop before them, with the first bit of their texts' addresses in the
;; table.
.proc StatementBreak
    SetsBreaks = $00

    ST $FF,@SetsBreaks
    CZ @CurrentToken
    BR StatementUnbreak::NextNumber
    DCZ @ProgramRuns
    BS ReportError::CantDoThat
    DST @LinePointer,RAM(ContinuePlace)
    DSUB 4,RAM(ContinuePlace)
    BR DoService::ShowBreak
.endproc

;; UNBREAK: takes the marks away, from all the lines or those given.
.proc StatementUnbreak
    SetsBreaks = $00
    LineEntry = $12

    CLR @SetsBreaks
    CZ @CurrentToken
    BS AllLines

    NextNumber:
    CALL GetLineNumber
    DST @LastLine,@LineEntry
    DSUB 3,@LineEntry

    FindLine:
    DCHE @FirstLine,@LineEntry
    BR NoLine
    DCEQ @Fac,RAM(@LineEntry)
    BS Mark
    DSUB 4,@LineEntry
    BR FindLine

    Mark:
    DINCT @LineEntry
.if TI99_4
    CZ @SetsBreaks
    BR SetMark
    AND $7F,RAM(@LineEntry)
    BR MoreNumbers

    SetMark:
    OR $80,RAM(@LineEntry)
.else
    AND $7F,RAM(@LineEntry)
    CZ @SetsBreaks
    BS MoreNumbers
    OR $80,RAM(@LineEntry)
.endif

    MoreNumbers:
    CZ @CurrentToken
    BS Done
    CEQ TOKEN_COMMA,@CurrentToken
    BR ReportError::Incorrect
    XML GET_TOKEN
    BR NextNumber

    NoLine:
    CALL EditorEntries::Warning
    .dbyt MessageBadLineNumber
    BR MoreNumbers

    AllLines:
    DST @FirstLine,@LineEntry
    DINCT @LineEntry

    NextEntry:
    AND $7F,RAM(@LineEntry)
    DADD 4,@LineEntry
    DCH @LastLine,@LineEntry
    BR NextEntry

    Done:
    CONT
.endproc

;; A function of the program, for the console ROM: the parameter gets a symbol before all others, while the function's
;; expression is evaluated.
.proc FunctionService
    ScanFlags = $16
    FunctionFlags = $4C
    ArgumentType = $5E
    FunctionSymbol = $64
    ArgumentCount = $66

    CLR @StringLength+1
    DCLR @BasicError
    CLR @ArgumentType
    CLR @ValueType
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR NoArgument
    XML PUSH_VALUE
    XML GET_TOKEN
    PARSE TOKEN_RIGHT_PARENTHESIS
    XML GET_TOKEN
    MOVE 8,@Fac,@Arg
    XML POP_VALUE
    INC @StringLength+1

    NoArgument:
    ST @StringLength+1,@ArgumentCount
    DST @Fac,@FunctionSymbol
    XML PUSH_VALUE
    MOVE 8,@Arg,@Fac
    XML PUSH_VALUE
    ST RAM(@FunctionSymbol),@FunctionFlags
    ST @FunctionFlags,@Fac+3
    AND SUBSCRIPT_COUNT,@FunctionFlags
    CEQ @ArgumentCount,@FunctionFlags
    BR ReportError::Incorrect

    ; For the end: the place in the program, the string's bit of the function, and the symbols' and memory's ends
    DST @ProgramPointer,@Fac
    CLR @FunctionFlags
    AND SYMBOL_STRING,@Fac+3
    DSUB 2 * 8,@ValueStack
    DST @SymbolTable,@StringAddress
    DST @FreeEnd,@StringLength
    XML PUSH_VALUE
    DADD 8,@ValueStack
    DST RAM(SYMBOL_VALUE(FunctionSymbol)),@ProgramPointer
    XML GET_TOKEN
    CH STACK_LIMIT - 4,@SubroutineStack
    BS ReportError::MemoryFull
    MOVE 24,@0,RAM(SavedScratchpad)
    OR FLAG_PARAMETER,@BasicFlags
    ST $80,@ScanFlags

    ; Without a parameter, the symbol has no name
    CEQ TOKEN_EQUAL,@CurrentToken
    BR WithParameter
    CLR @NameLength
    CALL EditorEntries::Parameter
    DDECT @ProgramPointer
    CLR RAM(2(ValueStack))
    BR HaveSymbol

    WithParameter:
    CALL EditorEntries::Name

    HaveSymbol:
    XML GET_TOKEN
    AND .lobyte(~FLAG_PARAMETER),@BasicFlags
    MOVE 24,RAM(SavedScratchpad),@0
    ST PARAMETER_MARK,RAM(-6(ValueStack))

    ; The next symbols are the program's, and not another function's parameter
    DST RAM(ProgramSymbols),RAM(SYMBOL_LINK(SymbolTable))
    DST @SymbolTable,@Fac
    XML FIND_VALUE
    MOVE 8,@Fac,@Fac+8
    XML POP_VALUE
    MOVE 8,@Fac,@Arg
    MOVE 8,@Fac+8,@Fac
    XML PUSH_VALUE
    MOVE 8,@Arg,@Fac

    ; A variable's string may have moved: its address is read again
    CEQ TYPE_STRING,@ValueType
    BR GiveArgument
    DCEQ TEMPORARY_STRING,@Fac
    BS GiveArgument
    DST RAM(@Fac),@StringAddress

    GiveArgument:
    XML GET_TOKEN
    XML ASSIGN_VALUE
    PARSE 0
    CEQ TYPE_STRING,@ValueType
    BR Number
    CZ RAM(3(ValueStack))
    BS StringNumberMismatch
    BR End

    Number:
    CZ RAM(3(ValueStack))
    BR StringNumberMismatch

    End:
    CALL DropParameter
    DST RAM(8(ValueStack)),@ProgramPointer
    DDEC @ProgramPointer
    XML GET_TOKEN
    CONT
.endproc

.if TI99_4
Unused55C5:
    .byte $20, $20, $20
.endif

;; Takes a function's parameter out of the symbols again.
.proc DropParameter
    VariableOfString = $56
    ParameterSymbol = $66

    DST @SymbolTable,@ParameterSymbol
    MOVE 4,RAM(4(ValueStack)),@SymbolTable
.if TI99_4
    CZ RAM(@ParameterSymbol)
    BS Drop
.else
    CGE 0,RAM(@ParameterSymbol)
    BS Drop
.endif
    DST RAM(SYMBOL_VALUE(ParameterSymbol)),@ParameterSymbol
    DCZ @ParameterSymbol
    BS Result
    DST RAM(-3(ParameterSymbol)),@VariableOfString
    DCHE @SymbolTable,@VariableOfString
    BS Result
    DCLR RAM(-3(ParameterSymbol))

    Result:
    ; A string that the parameter has belongs to no variable any more
.if TI99_4
    DCHE @SymbolTable,@Fac
.else
    CEQ TYPE_STRING,@ValueType
    BR Drop
    DCHE @SymbolTable,@Fac
.endif
    BS Drop
    DCZ @StringAddress
    BS Temporary
    DCLR RAM(-3(StringAddress))

    Temporary:
    DST TEMPORARY_STRING,@Fac

    Drop:
    DSUB 8,@ValueStack
    RTN
.endproc

;; Reads a volume of SOUND.
;;
;; Out: Fac = the sound chip's attenuation, 0 to 15, with $F0 added, in the second byte.
.proc ReadVolume
    LargestArgument = $10

    PARSE TOKEN_RIGHT_PARENTHESIS
    CALL CheckNumber
    DST 30,@LargestArgument
    CALL TakeLimited
    SRL @Fac+1,1
    OR $F0,@Fac+1
    RTN
.endproc

.if TI99_4
;; Frees a string that belongs to no variable.
;;
;; In: StringSource = the string's address, or 0 for an empty one.
.proc FreeTemporary
    VariableOfString = $56

    DCZ @StringSource
    BS Done
    DST RAM(-3(StringSource)),@VariableOfString
    DCH @VariableOfString,@SymbolTable
    BR Done
    DCLR RAM(-3(StringSource))

    Done:
    RTN
.endproc
.endif

;; Finds the next line with DATA.
;;
;; In: DataLine = the end of a line's entry in the table.
;; Out: DataLine = the place of the DATA line's text's address in the table; DataPointer = the first item, or $FF in its
;; first byte.
.proc FindDataLine
    DDEC @DataLine
    CZ @GromFlag
    BR InGrom
    DST RAM(@DataLine),@DataPointer
    AND $7F,@DataPointer
    BR CheckLine

    InGrom:
    MOVE 2,ROM(0(DataLine)),@DataPointer

    CheckLine:
    ST @GromFlag,@Fac+3
    CALL FileEntries::DataToken
    CEQ TOKEN_DATA,@1
    BS Done
    DDECT @DataLine
    DCEQ @FirstLine,@DataLine
    BS NoData
    DDEC @DataLine
    BR FindDataLine

    NoData:
    ST $FF,@DataPointer

    Done:
    RTN
.endproc

;; Shows the number of the program's line at <ScreenPlace>.
.proc ShowLineNumber
    ShownNumber = $5E

    CZ @GromFlag
    BR InGrom
    DST RAM(-2(LinePointer)),@ShownNumber
    BR Show

    InGrom:
    MOVE 2,ROM(-2(LinePointer)),@ShownNumber

    Show:
    B EditorEntries::PutNumber
.endproc

;; Shows an error of the console ROM.
.proc ReportError
    CASE @BasicError
    BR Incorrect                            ; ERROR_INCORRECT_STATEMENT
    BR MemoryFull                           ; ERROR_MEMORY_FULL
    BR BadValue                             ; ERROR_BAD_VALUE
    BR BadLineNumber                        ; ERROR_BAD_LINE_NUMBER
    BR CantDoThat                           ; ERROR_CANT_DO_THAT
    BR BadSubscript                         ; ERROR_BAD_SUBSCRIPT
    BR StringNumberMismatch                 ; ERROR_STRING_NUMBER_MISMATCH

    CantDoThat:
    CALL EditorEntries::Error
    .dbyt MessageCantDoThat

    Incorrect:
    CALL EditorEntries::Error
    .dbyt MessageIncorrectStatement

    AfterError:
    BR DoService::Commands

    BadSubscript:
    CALL EditorEntries::Error
    .dbyt MessageBadSubscript

    MemoryFull:
    CALL EditorEntries::Error
    .dbyt MessageMemoryFull

    BadLineNumber:
    CALL EditorEntries::Error
    .dbyt MessageBadLineNumber
    BR DoService::Commands
.endproc

;; A number that is too big, for the console ROM.
.proc WarningService
    CH STACK_LIMIT,@SubroutineStack
    BS ReportError::MemoryFull
    CALL EditorEntries::Warning
    .dbyt MessageNumberTooBig
    DCLR @BasicError
    RTNB
.endproc

;; The operator ^, for the console ROM: raises the number on the value stack to that in <Fac>.
.proc PowerService
    DCLR @BasicError
    CALL CheckStacks
    CH LAST_NUMBER,@ValueType
    BS StringNumberMismatch
    CH LAST_NUMBER,RAM(2(ValueStack))
    BS StringNumberMismatch
    CLR @FloatError
    CALL Involution
    CZ @FloatError
    BS NumberTooBig::Done
    CEQ 1,@FloatError
    BR BadValue
.endproc

.proc NumberTooBig
    CALL EditorEntries::Warning
    .dbyt MessageNumberTooBig

    Done:
    CONT
.endproc

;; Gets a line's number from the program.
;;
;; Out: Fac = the number.
.proc GetLineNumber
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR ReportError::Incorrect
    XML GET_TOKEN
    ST @CurrentToken,@Fac
    XML GET_TOKEN
    ST @CurrentToken,@Fac+1
    XML GET_TOKEN
    RTN
.endproc

;; Moves the screen up by a row, and clears the last one between its edges. In the TI-99/4's Equation Calculator only
;; the last six rows move.
.proc ScrollScreen
.if TI99_4
    CZ @CalculatorRuns
    BR WorkArea
    MOVE 23 * SCREEN_COLUMNS,RAM(SCREEN_COLUMNS),RAM(0)
    BR ClearRow

    WorkArea:
    ; The Equation Calculator's rows 18 to 23
    MOVE 5 * SCREEN_COLUMNS,RAM(19 * SCREEN_COLUMNS),RAM(18 * SCREEN_COLUMNS)

    ClearRow:
.else
    MOVE 23 * SCREEN_COLUMNS,RAM(SCREEN_COLUMNS),RAM(0)
.endif
    FMT
    col 0
    row 23
    hcha 2, EDGE
    hcha 28, BLANK
    hcha 2, EDGE
    fend
    RTN
.endproc

;; Changes a text in VDP RAM to a number.
;;
;; In: TextLength = its address.
;; Out: Fac = the number; TextLength = the address of the first character that isn't the number's.
.proc TextToNumber
    CLR @FloatError
    XML TO_NUMBER
    CZ @FloatError
    BS Done
    CALL EditorEntries::Warning
    .dbyt MessageNumberTooBig

    Done:
    RTN
.endproc

;; CALL GCHAR: the character on the screen, by its row and column.
.proc CallGchar
    CALL ReadPosition
    CALL PushVariable
    MOVE 8,ROM(FloatOne),@Fac
    ST @CharacterBuffer,@Fac+1
    SUB SCREEN_OFFSET,@Fac+1
    CHE 100,@Fac+1
    BR Put
    EX @Fac+1,@ValueType
    DIV 100,@Fac+1
    INC @Fac

    Put:
    XML ASSIGN_VALUE
    B RestoreColumn
.endproc

;; CALL COLOR: a character set's two colors.
.proc CallColor
    Colors = $0E

    CALL StartArguments
    CALL TakeToSixteen
    DADD ColorTable + 15,@Fac
    XML PUSH_VALUE
    CALL ReadArgument
    CALL TakeToSixteen
    DEC @Fac+1
    ST @Fac+1,@Colors
    SLL @Colors,4
    PARSE TOKEN_RIGHT_PARENTHESIS
    CALL TakeToSixteen
    DEC @Fac+1
    OR @Fac+1,@Colors
    XML POP_VALUE
    ST @Colors,RAM(@Fac)
    B EndCall
.endproc

;; Changes <Fac> to an integer from 0 to 32767, or shows BAD VALUE.
.proc TakeWord
    CH LAST_NUMBER,@ValueType
    BS StringNumberMismatch
    CLR @FloatError
    DCLR @$6C
    XML TO_INTEGER
    CZ @FloatError
    BR BadValue
    CLOG $80,@Fac
    BR BadValue
    RTN
.endproc

;; Gives JOYST's variable a value of -4, 0 or 4.
;;
;; In: Fac = 1; PutDirection::Direction = -4, 0 or 4.
.proc PutDirection
    Direction = $00

    CLOG $80,@Direction
    BR Minus
    CZ @Direction
    BS Zero
    ST @Direction,@Fac+1
    BR Put

    Zero:
    DCLR @Fac
    BR Put

    Minus:
    ST $BF,@Fac
    ST @Direction,@Fac+1

    Put:
    XML ASSIGN_VALUE
    RTN
.endproc

;; Reads the two variables of KEY and JOYST, and scans the keyboard.
;;
;; In: Fac = the keyboard's number, in the second byte.
;; Out: Fac = 1; GplStatus = the condition, set for a new key.
.proc ScanKeyboard
    Keyboard = $00

    ST @Fac+1,@Keyboard
    CALL PushVariable
    CEQ TOKEN_COMMA,@CurrentToken
    BR ReportError::Incorrect
    XML GET_TOKEN
    CALL PushVariable
    ST @Keyboard,@KeyboardNumber
    MOVE 8,ROM(FloatOne),@Fac
    SCAN
    CLR @KeyboardNumber
    RTNC
.endproc

;; Reads a numeric variable, and pushes it for its new value.
.proc PushVariable
    XML READ_NAME
    CLOG .lobyte(~SUBSCRIPT_COUNT),RAM(@Fac)
    BR ReportError::Incorrect
    XML FIND_VALUE
    XML PUSH_VALUE
    RTN
.endproc

;; <CallSound>'s first values: the three tones' bytes, their volumes, a byte for no noise yet, and the places of the
;; first tone and volume. The TI-99/4's have a byte more, and the volume's place first.
SoundBytes:
    .byte $80, $00, $A0, $00, $C0, $00
.if TI99_4
    .byte $9F, $BF, $DF, $FF, $00, $06, $00
.else
    .byte $9F, $BF, $DF, $FF, $00, $06
.endif

;; Checks for a left parenthesis.
.proc CheckParenthesis
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR ReportError::Incorrect
    RTN
.endproc

.if TI99_4
;; The patterns of the Equation Calculator's lines, from the middle of the first character: across, down, and the
;; corners at the top's left and right and the bottom's right and left.
FramePatterns:
    .byte $FF, $00, $00, $00
    .byte $08, $08, $08, $08, $08, $08, $08, $08
    .byte $00, $00, $00, $00, $0F, $08, $08, $08
    .byte $00, $00, $00, $00, $F8, $08, $08, $08
    .byte $08, $08, $08, $08, $F8, $00, $00, $00
    .byte $08, $08, $08, $08, $0F
.else
Unused57AC:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; I/O ERROR for an OPEN.
.proc OpenError
    CALL DropFileBlock
.endproc

;; Shows I/O ERROR, or the warning for a file that <CloseAll> closes.
.proc IoError
    SUB 2 * 2,@SubroutineStack
    DCEQ CloseAll::CloseLast,*SubroutineStack
    BR Error
    CALL EditorEntries::Warning
    .dbyt MessageIoError
    RTN

    Error:
    ADD 2 * 2,@SubroutineStack

    Show:
    CALL EditorEntries::Error
    .dbyt MessageIoError
    B BasicEntries::ForgetAndRead
.endproc

.proc FileError
    CALL EditorEntries::Error
    .dbyt MessageFileError

    InputError:
    CALL EditorEntries::Error
    .dbyt MessageInputError

    DataError:
    CALL EditorEntries::Error
    .dbyt MessageDataError
    RTN
.endproc

Unused57EE:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $5F, $2E
.endif
