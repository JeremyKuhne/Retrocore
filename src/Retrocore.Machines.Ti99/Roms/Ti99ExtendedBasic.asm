; retrocore: style=strict
;
; TI-99/4A TI Extended BASIC cartridge's GROMs
;
;; TI Extended BASIC in GPL: the cartridge's four GROMs, G$6000, G$8000, G$A000 and G$C000, of 6K each. The first has
;; the commands, the line editor, LIST, the errors and the scan of a program before it runs. The second has the files,
;; PRINT, DISPLAY, INPUT, ACCEPT and READ, and loads and saves programs. The third has the other statements and
;; functions, and the subprograms of CALL. The fourth has those for programs in machine code, the utilities that these
;; use, the words of the language, and the errors' table.
;;
;; The cartridge's ROM, [Ti99ExtendedBasicRom.asm](Ti99ExtendedBasicRom.asm), has what has to be fast: it runs the
;; statements, evaluates expressions, and makes the tokens of a typed line. GPL calls it with `XML`, and it asks GPL for
;; the rest at <ServeRom>, or at <ProgramServices>, by the place in that table.
;;
;; With the memory expansion, a program is in it from $FFE7 down, and otherwise in VDP RAM from its end down:
;; the lines' texts, each with its length before it and 0 at its end, and below them the line number table, four bytes a
;; line, the last line first: the number, and the text's address. The symbols, the files' blocks and the strings are in
;; VDP RAM in any case, and with the expansion memory the numbers of variables are below the program there. The value
;; stack grows up from <ValueStackStart>.
;;
;; An operand `*GplStatus` is the byte at the data stack's top, which goes from the stack.
;;
;; The screen has the characters $60 higher than their codes, <SCREEN_OFFSET>.
;;
;; TI's documents describe what Extended BASIC does, and the interface between it and the console, but not this code, so
;; that the names are our own, from what the code does, but for the scratchpad's of the GPL Programmer's Guide.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the GROMs.

.cpu GPL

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

;; An entry of a list of subprograms for CALL: the next entry, the name, and the start.
.macro subprogramentry next, name, start
    .dbyt next
    .byte .strlen(name), name
    .dbyt start
.endmacro

;; An entry of <ErrorTable>: the message, the number that CALL ERR gives, and the severity, 1 for a warning and 9 for an
;; error.
.macro errorentry message, number, severity
    .dbyt message
    .byte number, severity
.endmacro

;; The scratchpad, by its place from $8300 as GPL has it.
Scratchpad = $00

.include "Ti99ExtendedBasicEquates.asm"

;; The expansion memory's lowest address for a program, but for some bytes.
LowestRamProgram = $A040

;; The row and column of a sprite that isn't on the screen.
DELETED_SPRITE = $C000

;; The row that ends the sprites.
NO_MORE_SPRITES = $D0

;; <RandomSeed> after NEW, and when Extended BASIC starts.
RANDOM_START = $3567
LAST_LINE_NUMBER = 32767

;; In the severity on the value stack: a file has made the error.
ERROR_OF_FILE = $80

;; In the first byte of a line's number: BREAK has been used for the line.
BREAKPOINT = $80

;; The bytes of a subprogram in <FirstSubprogram>'s list, without its parameters' words.
SUBPROGRAM_SIZE = 14

;; The data stack where an array's subscripts start.
SUBSCRIPTS = SubscriptCount

;; The length of a record of a program from the expansion memory, and the first word of the header record.
PROGRAM_RECORD = 254
RAM_PROGRAM_MARK = $ABCD

;; The line number of the last record that SAVE makes with MERGE.
MERGE_END = $FFFF

;; <SubroutineStack> when there is no room for a warning.
SUBROUTINE_LIMIT = $B0

;; <SubroutineStack> when there is no room for another function.
FUNCTION_LIMIT = $A4

;; The first word of the number 1.
FLOAT_ONE = $4001

;; The video chip's status says that two sprites touch.
VDP_COINCIDENCE = $20

; The speech synthesizer's commands, and what its status has.
SPEECH_READ = $10

;; Four bits of the address, which are added.
SPEECH_ADDRESS = $40
SPEECH_SPEAK = $50
SPEECH_SPEAK_EXTERNAL = $60
SPEECH_TALKS = $80
SPEECH_BUFFER_LOW = $40

;; The first byte of a vocabulary, and where that of a module is.
SPEECH_MARK = $AA
SPEECH_MODULE = $8000

;; The address of the data for "UHOH", which is said for what the vocabulary doesn't have.
SPEECH_UHOH = $71F4

; What <ClassifyCharacter> gives in place of a pause, in 1/60 seconds.
WORD_CHARACTER = $FF
TEXT_ENDS = $FE

;; The pause after a point, and before a number that is spelled.
PAUSE_POINT = 60

;; In the list of CALL SAY, in place of a pause: a string of speech data.
SPEECH_DATA = $FF

; Places in <Ti99ExtendedBasicUtilities.asm>: the free memory's start and end, and the word that says that they are
; there.
UtilitiesFreeStart = $2002
UtilitiesMark = $2006
UTILITIES_LOADED = $AA55

;; What SIZE leaves out of the free memory.
STACK_RESERVE = $3F

; The keys that edit a line.
KEY_CLEAR = $02
KEY_DELETE = $03
KEY_INSERT = $04
KEY_REDO = $06
KEY_ERASE = $07
KEY_LEFT = $08
KEY_RIGHT = $09
KEY_DOWN = $0A
KEY_UP = $0B
KEY_ENTER = $0D
NO_KEY = $FF

;; <SubroutineStack> without an address on it, and with one.
EMPTY_STACK = $88
ONE_ADDRESS = $8A

; What an OPEN has already said of its file.
GIVEN_MODE = $01
GIVEN_TYPE = $02
GIVEN_ORDER = $08
GIVEN_LENGTH = $10

; What ACCEPT and DISPLAY have said.
SCREEN_ERASE = $01
SCREEN_BEEP = $02
SCREEN_AT = $04
SCREEN_SIZE = $08
SCREEN_AT_TOO = $20
SCREEN_VALIDATE = $40

;; A negative SIZE, which leaves what is on the screen.
SCREEN_KEEP = $80

; The kinds of characters of ACCEPT's VALIDATE.
ALLOW_NUMERIC = $01
ALLOW_DIGIT = $02
ALLOW_UALPHA = $04

; The arguments of `XML $7E`, which the ROM reads after it.
;; Skips a token, or stops with a syntax error when it isn't the one after this.
TASK_SKIP = 0

;; Evaluates an argument up to a comma, and skips that.
TASK_ARGUMENT = 1

;; Makes the value an integer from the byte to the word after this, or stops.
TASK_INTEGER = 2

;; Finds a line of the program: condition = set when it is there.
TASK_FIND_LINE = 3

; The argument of `XML $7F`: tokens of a typed line, or of the items of INPUT.
CRUNCH_LINE = 0
CRUNCH_ITEMS = 1

; The arguments of `XML $84`.
;; Finds the word of a token.
SCREEN_FIND_WORD = 0

;; Puts blanks up to a column.
SCREEN_BLANKS = 1

;; Puts a part of a string.
SCREEN_PUT = 2

;; Clears a part of the expansion memory, whose address and length are in the scratchpad words after this.
SCREEN_CLEAR = 3

; The arguments of `XML $8F`, the scan of a program.
SCAN_START = 0
SCAN_NEXT = 1
SCAN_LINE = 2

; The entries of <Ti99Monitor.asm>'s GROM which this one uses.
CallDevice = $0010
EndSubprogram = $0012
LoadCapitals = $0018
GreatestInteger = $0022
ConstantsBranch = $0032
AcceptTone = $0034
BadTone = $0036
SpeechPorts = $0046
LoadLowerCase = $004A

;; <CallDevice>'s lists of the subprograms and the devices.
LIST_SUBPROGRAMS = 10
LIST_DEVICES = 8

; `XML`'s routines in the console's and the cartridge's ROMs.
FLOAT_ADD = $06
FLOAT_SUBTRACT = $07
FLOAT_MULTIPLY = $08
FLOAT_DIVIDE = $09
FLOAT_COMPARE = $0A
ADD_FROM_STACK = $0B
SUBTRACT_FROM_STACK = $0C
TO_NUMBER = $10
TO_INTEGER = $12
LINKED_PROGRAM = $20
COLLECT_STRINGS = $70
GET_STRING_SPACE = $71
MAKE_ROOM = $72
NUMBER_TO_STRING = $73
PARSE_UP_TO = $74
CONTINUE_BASIC = $75
RUN_PROGRAM = $76
PUSH_VALUE = $77
POP_VALUE = $78
GET_TOKEN = $79
READ_NAME = $7A
FIND_VALUE = $7B
ASSIGN_VALUE = $7C
FIND_SYMBOL = $7D
DO_TASK = $7E
CRUNCH = $7F
TO_FLOAT = $80
RUN_STATEMENT = $81
RETURN_TO_ROM = $82
SCROLL_SCREEN = $83
DO_SCREEN = $84
READ_PROGRAM = $85
WRITE_PROGRAM = $86
DELETE_TEXT = $87
MOVE_UP = $88
MOVE_DOWN = $89
VDP_TO_RAM = $8A
RAM_TO_VDP = $8B
READ_PROGRAM_AT = $8C
FIND_RAM = $8E
SCAN_PROGRAM = $8F

; The entries of <ErrorTable>.
ERROR_READY = 0

ERROR_BREAK = 1

;; Also: ERRNO (TIEA81)
ERROR_OVERFLOW = 2

;; Also: ERRSYN (TIEA81)
ERROR_SYNTAX = 3

;; Also: ERRIBS (TIEA81)
ERROR_AFTER_SUBPROGRAM = 4

;; Also: ERRNQS (TIEA81)
ERROR_QUOTES = 5

;; Also: ERRNTL (TIEA81)
ERROR_NAME_LENGTH = 6

;; Also: ERRSNM (TIEA81)
ERROR_MISMATCH = 7

;; Also: ERROBE (TIEA81)
ERROR_OPTION_BASE = 8

;; Also: ERRMUV (TIEA81)
ERROR_IMPROPER_NAME = 9

;; Also: ERRIM (TIEA81)
ERROR_IMAGE = 10

;; Also: ERRMEM (TIEA81)
ERROR_MEMORY_FULL = 11

;; Also: ERRSO (TIEA81)
ERROR_STACK_OVERFLOW = 12

;; Also: ERRNWF (TIEA81)
ERROR_NEXT = 13

;; Also: ERRFNN (TIEA81)
ERROR_NESTING = 14

;; Also: ERRSNS (TIEA81)
ERROR_NOT_IN_SUBPROGRAM = 15

;; Also: ERRRSC (TIEA81)
ERROR_RECURSIVE_CALL = 16

;; Also: ERRMS (TIEA81)
ERROR_SUBEND = 17

;; Also: ERRRWG (TIEA81)
ERROR_RETURN = 18

;; Also: ERRST (TIEA81)
ERROR_TRUNCATED = 19

;; Also: ERRBS (TIEA81)
ERROR_SUBSCRIPT = 20

;; Also: ERRSSL (TIEA81)
ERROR_SPEECH_LENGTH = 21

;; Also: ERRLNF (TIEA81)
ERROR_LINE_NOT_FOUND = 22

;; Also: ERRBLN (TIEA81)
ERROR_LINE_NUMBER = 23

;; Also: ERRLTL (TIEA81)
ERROR_LINE_LENGTH = 24

;; Also: ERRCC (TIEA81)
ERROR_CONTINUE = 25

;; Also: ERRCIP (TIEA81)
ERROR_COMMAND = 26

;; Also: ERROLP (TIEA81)
ERROR_PROGRAM_ONLY = 27

;; Also: ERRBA (TIEA81)
ERROR_ARGUMENT = 28

;; Also: ERRNPP (TIEA81)
ERROR_NO_PROGRAM = 29

;; Also: ERRBV (TIEA81)
ERROR_VALUE = 30

;; Also: ERRIAL (TIEA81)
ERROR_ARGUMENT_LIST = 31

;; Also: ERRINP (TIEA81)
ERROR_INPUT_WARNING = 32

;; Also: ERRDAT (TIEA81)
ERROR_DATA = 33

;; Also: ERRFE (TIEA81)
ERROR_FILE = 34

ERROR_IO_WARNING = 35

;; Also: ERRIO (TIEA81)
ERROR_IO = 36

;; Also: ERRSNF (TIEA81)
ERROR_SUBPROGRAM = 37

ERROR_LINE_WARNING = 38

;; Also: ERRPV (TIEA81)
ERROR_PROTECTED = 39

;; Also: ERRIVN (TIEA81)
ERROR_CHARACTER = 40

ERROR_INPUT = 41

.org $6000

;; The header where the console looks for programs, and for the subprograms of CALL.
GromHeader:
    .byte $AA                 ; a GROM with a header
    .byte 2                   ; the version
    .byte 1, 0                ; how many programs
    .dbyt 0                   ; what runs after power-on
    .dbyt ProgramEntry        ; the programs
    .dbyt 0                   ; the devices
    .dbyt SoundEntry          ; the subprograms
    .dbyt 0                   ; the interrupts
    .dbyt 0

;; Branches for the other GROMs, which use this one only by them. Those that nothing needs are endless loops.
.proc CommandBranches
    ToReadLineNumbers:
    BR ReadLineNumbers

    ToRestart:
    BR NoProgramLeft::Restart

    ToClearProgram:
    BR ClearProgram

    ToClearSprites:
    BR ClearSprites

    Unused1:
    BR Unused1

    ToClear:
    BR NoProgramLeft::Clear

    ToLoadScreen:
    BR LoadScreen

    ToCommandRun:
    BR CommandRun

    Unused2:
    BR Unused2

    ToClearVariables:
    BR ClearVariables

    Unused3:
    BR Unused3

    ToSkipSpaces:
    BR SkipSpaces

    ToCheckSpace:
    BR CheckSpace

    ToGetScreenCharacter:
    BR GetScreenCharacter

    ToReadLineNumber:
    BR ReadLineNumber

    ToReadNumberPair:
    BR ReadNumberPair

    AtMissingLoad:
    .dbyt NewProgram::Ready ; where the search for DSK1.LOAD returns to

    ToStoreLine:
    BR StoreLine

    ToReadProgramWord:
    BR ReadProgramWord

    ToWriteProgram:
    BR WriteProgram
.endproc

;; Goes after MEMORY FULL when the value stack has no room for ON ERROR's entry.
InErrorText:
    screentext "IN ERROR"

ReadyMessage:
    messagetext "READY *"

BreakMessage:
    messagetext "BREAKPOINT"

TryAgainText:
    screentext "TRY AGAIN"

WarningText:
    screentext "* WARNING"

OverflowMessage:
    messagetext "NUMERIC OVERFLOW"

SyntaxMessage:
    messagetext "SYNTAX ERROR"

AfterSubprogramMessage:
    messagetext "ILLEGAL AFTER SUBPROGRAM"

QuotesMessage:
    messagetext "UNMATCHED QUOTES"

NameLengthMessage:
    messagetext "NAME TOO LONG"

MismatchMessage:
    messagetext "STRING-NUMBER MISMATCH"

OptionBaseMessage:
    messagetext "OPTION BASE ERROR"

ImproperNameMessage:
    messagetext "IMPROPERLY USED NAME"

CharacterMessage:
    messagetext "UNRECOGNIZED CHARACTER"

ImageMessage:
    messagetext "IMAGE ERROR"

MemoryFullMessage:
    messagetext "MEMORY FULL"

StackMessage:
    messagetext "STACK OVERFLOW"

NextMessage:
    messagetext "NEXT WITHOUT FOR"

NestingMessage:
    messagetext "FOR-NEXT NESTING"

NotInSubprogramMessage:
    messagetext "MUST BE IN SUBPROGRAM"

RecursiveMessage:
    messagetext "RECURSIVE SUBPROGRAM CALL"

SubEndMessage:
    messagetext "MISSING SUBEND"

ReturnMessage:
    messagetext "RETURN WITHOUT GOSUB"

TruncatedMessage:
    messagetext "STRING TRUNCATED"

SubscriptMessage:
    messagetext "BAD SUBSCRIPT"

LineNotFoundMessage:
    messagetext "LINE NOT FOUND"

LineNumberMessage:
    messagetext "BAD LINE NUMBER"

ContinueMessage:
    messagetext "CAN'T CONTINUE"

CommandMessage:
    messagetext "COMMAND ILLEGAL IN PROGRAM"

ProgramOnlyMessage:
    messagetext "ONLY LEGAL IN A PROGRAM"

ArgumentMessage:
    messagetext "BAD ARGUMENT"

NoProgramMessage:
    messagetext "NO PROGRAM PRESENT"

ValueMessage:
    messagetext "BAD VALUE"

ArgumentListMessage:
    messagetext "INCORRECT ARGUMENT LIST"

InputMessage:
    messagetext "INPUT ERROR"

DataMessage:
    messagetext "DATA ERROR"

ProtectionMessage:
    messagetext "PROTECTION VIOLATION"

FileMessage:
    messagetext "FILE ERROR"

IoMessage:
    messagetext "I/O ERROR"

SubprogramMessage:
    messagetext "SUBPROGRAM NOT FOUND"

LineLengthMessage:
    messagetext "LINE TOO LONG"

BytesFreeText:
    screentext "BYTES FREE"

StackFreeText:
    screentext "BYTES OF STACK FREE"

ProgramBytesText:
    screentext "BYTES OF PROGRAM"

SpaceFreeText:
    screentext "SPACE FREE"

SelfReferenceText:
    screentext "UDF REFS ITSELF"

CalledFromText:
    screentext "CALLED FROM"

SpeechLengthMessage:
    messagetext "SPEECH STRING TOO LONG"

;; The cartridge's program for the console's menu.
ProgramEntry:
    .dbyt 0                    ; no other program
    .dbyt StartExtendedBasic
    .byte .strlen("TI EXTENDED BASIC"), "TI EXTENDED BASIC"

;; The program that runs when Extended BASIC starts, as RUN has its name.
LoadProgramName:
    .byte .strlen("DSK1.LOAD"), "DSK1.LOAD", 0

;; The patterns of the cursor, and of the character at the rows' ends, which is blank.
CursorPatterns:
    .byte $00, $7C, $7C, $7C, $7C, $7C, $7C, $7C
    .byte $00, $00, $00, $00, $00, $00, $00, $00

;; The video chip's registers from 1 to 6: 16K, the screen at $0000, the color table at $0800, the patterns at $0000,
;; the sprites at $0300 and their patterns at $0000.
VdpRegisters:
    .byte $E0, $00, $20, $00, $06, $00

;; Where the console's menu starts TI Extended BASIC.
.proc StartExtendedBasic
    CLR RAM(SpriteTableEnd)
    MOVE 77,RAM(SpriteTableEnd),RAM(LoadsAtStart)

    ; With keyboard 5 the small letters are read. A TI-99/4 doesn't have it, and leaves the number.
    ST 5,@KeyboardNumber
    SCAN
    CZ @KeyboardNumber
    BR LettersKnown
    ST 1,RAM(HasSmallLetters)

    LettersKnown:
    CLR @KeyboardNumber

    ; There is no line yet that REDO could bring back.
    DST InputRow+2,RAM(RedoStart)
    DST InputRow+2,RAM(RedoEnd)

    ; The console's GROM has the constants of the ROM's functions after its arctangent, whose branch is read here.
    MOVE 2,ROM(ConstantsBranch),@FunctionConstants
    AND $1F,@FunctionConstants
    DADD $5B,@FunctionConstants

    ; DSK1.LOAD runs if it is there.
    ST $FF,RAM(LoadsAtStart)
.endproc

;; NEW: clears the screen, the program and what it leaves behind.
.proc NewProgram
    CLR RAM(OpenBlock)
    ST EMPTY_STACK,@SubroutineStack
    CALL ShowEmptyScreen
    CLR @BasicFlags
    DCLR @CrunchCount
    CALL FileBranches::ToAll
    CLR @DataPointer
    DST ValueStackStart,@ValueStack
    DST @ValueStack,@ValueStackBase
    DST @ValueStack,RAM(BreakStack)
    CALL ClearProgram
    CALL StatementBranches::ToStartRandom
    CZ RAM(LoadsAtStart)
    BS Ready
    CLR RAM(LoadsAtStart)
    CALL RunLoad

    Ready:
    CALL EditorBranches::ToShowError
    .byte ERROR_READY
.endproc

;; When there is no program any more, and the rest of the commands' loop.
.proc NoProgramLeft
    CrunchEnd = $0A
    NumberStep = $0E
    NextNumber = $14
    ShownNumber = $5E

    CALL ClearProgram

    Clear:
    CALL ClearVariables

    Restart:
    ; After an error or the end of a program.
    AND .lobyte(~FLAG_PARAMETER),@BasicFlags
    ST 5,@KeyboardNumber
    SCAN
    CLR @KeyboardNumber
    ST EMPTY_STACK,@SubroutineStack

    ReadLine:
    DST InputRow+2,@ScreenPlace
    CLR @RunsInRam
    CLR @ProgramRuns

    ; NUM shows the next line's number, and the line when there is one.
    CLOG FLAG_NUMBER,@BasicFlags
    BS Prompt
    DADD @NumberStep,@NextNumber
    CGE 0,@NextNumber
    BS ShowNumber
    AND .lobyte(~FLAG_NUMBER),@BasicFlags

    EndNumber:
    B Prompt

    ShowNumber:
    DCEQ @LastLine,@FirstLine
    BS NewNumberLine
    DST @NextNumber,@Fac
    XML DO_TASK
    .byte TASK_FIND_LINE
    BS EditLine

    NewNumberLine:
    XML SCROLL_SCREEN
    DST @NextNumber,@ShownNumber
    CALL EditorBranches::ToPutNumber
    DINC @ScreenPlace
    BR Accept

    Prompt:
    ; A line is typed after the prompt.
    XML SCROLL_SCREEN

    Accept:
    ST '>' + SCREEN_OFFSET,RAM(InputRow+1)

    TypeLine:
    CALL EditorBranches::ToReadScreenLine

    ; The line becomes tokens.
    CALL KeepForRedo
    CLR @BasicError
    DST CrunchBuffer,@CrunchEnd
    XML CRUNCH
    .byte CRUNCH_LINE

    DoRequest:
    ; What the console's and the cartridge's ROMs ask for.
    CASE @BasicRequest
    BR CrunchDone
    BR SyntaxErrorTyped::SyntaxError
    BR NameTooLong::BadLineNumber
    BR LineTooLong
    BR NameTooLong
    BR SyntaxErrorTyped::QuotesError
    BR NotInProgram
    BR BadCharacter

    CrunchDone:
    DCZ @Fac
    BS Do

    ; A number alone ends NUM, or with another key than ENTER shows the line to change it.
    CLOG FLAG_NUMBER,@BasicFlags
    BR Store
    CEQ KEY_ENTER,@KeyCode
    BS Store
    CEQ 1,@CurrentToken
    BR Store
    B EditTypedNumber

    Store:
    CALL StoreLine
    BS ReadLine
    BR Clear

    Do:
    ; A line without a number is done at once.
    CEQ 1,@CurrentToken
    BS ReadLine
    CEQ TOKEN_SIZE,RAM(CrunchBuffer)
    BS CommandSize
    CH COMMAND_MERGE,RAM(CrunchBuffer)
    BS CommandRun::Scan
    DST CrunchBuffer+1,@ProgramPointer

    ; A command, or the statements of the line.
    XML GET_TOKEN
    CASE RAM(CrunchBuffer)
    BR NewProgram
    BR CommandContinue
    BR GoToList
    BR CommandBye
    BR CommandNumber
    BR CommandOld
    BR CommandResequence
    BR GoToSave
    BR GoToMerge
.endproc

;; Runs DSK1.LOAD, as if RUN "DSK1.LOAD" had been typed.
.proc RunLoad
    MOVE 11,ROM(LoadProgramName),RAM(CrunchBuffer)
    DST CrunchBuffer,@ProgramPointer
    BR CommandRun::Named
.endproc

;; RUN, alone, with a line's number or with the name of a program.
.proc CommandRun
    NameLengthWord = $56
    NameLengthByte = $57
    NameStart = $58
    RamTopLow = $85

    CEQ TOKEN_QUOTED,@CurrentToken
    BR NotNamed

    Named:
    DST @ProgramPointer,@NameStart
    XML GET_TOKEN
    ST @CurrentToken,@NameLengthByte
    CLR @NameLengthWord
    DADD @NameLengthWord,@ProgramPointer
    XML GET_TOKEN
    CALL FileBranches::ToCheckEnd
    BR SyntaxErrorTyped::SyntaxError
    ST TOKEN_QUOTED,@CurrentToken
    DST @NameStart,@ProgramPointer
    CALL FileBranches::ToLoadProgram
    BR FromStart

    NotNamed:
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR NoLine
    XML GET_TOKEN
    ST @CurrentToken,@Fac
    XML GET_TOKEN
    ST @CurrentToken,@Fac+1
    XML GET_TOKEN
    CALL FileBranches::ToCheckEnd
    BS AtLine

    NoLine:
    CALL FileBranches::ToCheckEnd
    BR SyntaxErrorTyped::SyntaxError

    FromStart:
    DCEQ @LastLine,@FirstLine
    BS NoProgram
    DST @LastLine,RAM(RunLine)
    DSUB 3,RAM(RunLine)
    BR Start

    AtLine:
    DCEQ @LastLine,@FirstLine
    BR FindTheLine

    NoProgram:
    ; RUN without a program.
    XML SCROLL_SCREEN
    CLR @ProgramRuns
    CALL EditorBranches::ToShowWarning
    .byte ERROR_NO_PROGRAM
    BR NoProgramLeft::Restart

    FindTheLine:
    XML DO_TASK
    .byte TASK_FIND_LINE
    BR NameTooLong::LineNotFound
    DST @LinePointer,RAM(RunLine)

    Start:
    CLR @ProgramRuns
    CALL FileBranches::ToAll

    ; The program is scanned before it runs.
    DEC @ProgramRuns
    ST @RamTopLow,@RunsInRam
    DCLR RAM(BreakLine)
    DCLR RAM(ErrorLine)
    CALL ClearVariables
    ST EMPTY_STACK,@SubroutineStack

    Scan:
    B EditorBranches::ToScanAndRun
.endproc

.proc EditLine
    B EditFoundLine
.endproc

;; CON, after a BREAK: goes on where the program stopped.
.proc CommandContinue
    RamTopLow = $85

    CALL SkipSpaces
    BR SyntaxErrorTyped
    DCZ RAM(BreakLine)
    BS CannotContinue
    XML SCROLL_SCREEN

    GoOn:
    DST RAM(BreakLine),@LinePointer
    DST RAM(BreakPlace),@ProgramPointer
    DST RAM(BreakCrunchCount),@CrunchCount
    DST RAM(BreakCall),@LastCall

    ; The program's own flags come back.
    OR RAM(BreakFlags),@BasicFlags

    DropMore:
    ; What a command has left on the value stack goes.
    DCH RAM(BreakStack),@ValueStack
    BR Go
    XML POP_VALUE

    DropNext:
    BR DropMore

    Go:
    ST $FF,@ProgramRuns
    ST @RamTopLow,@RunsInRam
    DCLR RAM(BreakLine)
    DST ValueStackStart,RAM(BreakStack)
    XML RUN_STATEMENT

    CannotContinue:
    CALL EditorBranches::ToShowError
    .byte ERROR_CONTINUE
.endproc

;; NUM, with the first line's number and the step.
.proc CommandNumber
    CLOG FLAG_PROTECTED,@BasicFlags
    BR ProtectedProgram
    CALL ReadLineNumbers
    OR FLAG_NUMBER,@BasicFlags
    DST InputRow+2,@ScreenPlace
    BR NoProgramLeft::ShowNumber
.endproc

;; Reads a first line's number and a step from the screen, for NUM and RES.
;; Out: $14 = the first, 100 without one, $0E = the step, 10 without one
.proc ReadLineNumbers
    Separator = $08
    SecondNumber = $0E
    FirstNumber = $14

    DST 100,@FirstNumber
    DST 10,@SecondNumber
    ST ',',@Separator
.endproc

;; Reads up to two numbers from the screen, with a separator between them.
;; In: $08 = the separator, $14 = the first number without one, $0E = the second number without one
;; Out: $14 = the first number, $0E = the second number
.proc ReadNumberPair
    Separator = $08
    SecondNumber = $0E
    FirstNumber = $14

    DDEC @ScreenPlace
    CALL SkipSpaces
    BS Return
    CALL ReadLineNumber
    CZ @StringSize
    BS FirstRead
    DST @Fac,@FirstNumber

    FirstRead:
    CALL CheckSpace
    DCH @InputEnd,@ScreenPlace
    BS Return
    CEQ @Separator,@CurrentToken
    BR SyntaxErrorTyped
    CALL SkipSpaces
    BS Return
    CALL ReadLineNumber
    CZ @StringSize
    BS SecondRead
    DST @Fac,@SecondNumber

    SecondRead:
    CALL CheckSpace
    BR SyntaxErrorTyped

    Return:
    RTN
.endproc

.proc GoToSave
    DCEQ @LastLine,@FirstLine
    BS CommandRun::NoProgram
    B FileBranches::ToCommandSave
.endproc

.proc CommandOld
    B FileBranches::ToLoadCommand
.endproc

.proc CommandBye
    CALL FileBranches::ToAll
    EXIT
.endproc

.proc GoToList
    DCEQ @LastLine,@FirstLine
    BS CommandRun::NoProgram
    B FileBranches::ToCommandList
.endproc

.proc GoToMerge
    B FileBranches::ToCommandMerge
.endproc

;; SIZE: shows how much memory is free.
.proc CommandSize
    FreeBytes = $5E

    CZ RAM(CrunchBuffer+1)
    BR SyntaxErrorTyped::SyntaxError

    ; What is between the strings and the value stack, but for a reserve.
    XML COLLECT_STRINGS
    DST @ValueStackLimit,@FreeBytes
    DSUB @ValueStack,@FreeBytes
    DSUB STACK_RESERVE,@FreeBytes
    GT
    BS Show
    DCLR @FreeBytes

    Show:
    XML SCROLL_SCREEN
    DST InputRow+4,@ScreenPlace
    CALL EditorBranches::ToPutNumber
    CZ @RamTop
    BR HasRam
    MOVE 10,ROM(BytesFreeText),RAM(1(ScreenPlace))
    BR Finish

    HasRam:
    ; With expansion memory, the program's own space is told too.
    MOVE 19,ROM(StackFreeText),RAM(1(ScreenPlace))
    XML SCROLL_SCREEN
    DST InputRow+4,@ScreenPlace
    DST @RamEnd,@FreeBytes
    DSUB LowestRamProgram - 1,@FreeBytes
    CALL EditorBranches::ToPutNumber
    MOVE 16,ROM(ProgramBytesText),RAM(1(ScreenPlace))
    XML SCROLL_SCREEN
    MOVE 10,ROM(SpaceFreeText),RAM(InputRow+6)

    Finish:
    XML SCROLL_SCREEN
    BR NoProgramLeft::Restart
.endproc

;; RES: gives the lines new numbers, and changes the numbers in the statements.
.proc CommandResequence
    TextsEnd = $00
    Step = $0E
    FirstNumber = $14
    ReadWord = $58
    NewNumber = $5E
    TextLength = $60
    TextLengthLow = $61
    RamTopLow = $85

    DCEQ @LastLine,@FirstLine
    BS CommandRun::NoProgram
    CALL ReadLineNumbers

    ; The last line's number has to fit.
    DST @LastLine,@Fac
    DSUB @FirstLine,@Fac
    DSRL @Fac,2
    DMUL @Step,@Fac
    DCZ @Fac
    BR NameTooLong::BadLineNumber
    DADD @ValueType,@FirstNumber
    CARRY
    BS NameTooLong::BadLineNumber
    CH >LAST_LINE_NUMBER,@FirstNumber
    BS NameTooLong::BadLineNumber
    ST @RamTopLow,@RunsInRam
    CLR @TextLength

    ; All the lines' texts are looked through for numbers.
    DST @LastLine,@ProgramPointer
    DST @MemoryTop,@TextsEnd
    CZ @RunsInRam
    BS ScanText
    DST @RamTop,@TextsEnd

    ScanText:
    DINCT @ProgramPointer

    NextToken:
    XML GET_TOKEN
    CEQ TOKEN_QUOTED,@CurrentToken
    BS SkipText
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BR NotText

    SkipText:
    XML GET_TOKEN
    ST @CurrentToken,@TextLengthLow
    DADD @TextLength,@ProgramPointer
    BR CheckEnd

    NotText:
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR CheckEnd
    CALL FileBranches::ToReadProgramAt
    .byte ProgramPointer
    DST @ReadWord,@Fac+8
    DST @FirstNumber,@NewNumber
    DST @FirstLine,@Arg

    NextLine:
    CALL FileBranches::ToReadNumberAt
    .byte Arg
    DCEQ @ReadWord,@Fac+8
    BS NumberFound
    DSUB @Step,@NewNumber
    DADD 4,@Arg
    DCH @LastLine,@Arg
    BR NextLine

    ; A line that isn't there becomes 32767.
    DST LAST_LINE_NUMBER,@NewNumber

    NumberFound:
    CALL WriteProgram
    .byte ProgramPointer, NewNumber, 2
    DINCT @ProgramPointer

    CheckEnd:
    DCLR @ScreenTimer
    DCHE @TextsEnd,@ProgramPointer
    BR NextToken

    ; The line number table gets the new numbers.
    DST @FirstLine,@Fac
    DST @FirstNumber,@Arg

    NumberLines:
    CALL WriteProgram
    .byte Fac, Arg, 2
    DSUB @Step,@Arg
    DADD 4,@Fac
    DCH @LastLine,@Fac
    BR NumberLines
    CLR @RunsInRam
    BR NoProgramLeft::ReadLine
.endproc

;; Puts the line that was typed in the program, in place of the line with its number, or takes that out when nothing
;; follows the number.
;; Out: condition = set when the program has not changed, and reset after a change
.proc StoreLine
    MoveTo = $00
    NewLength = $02
    NewLengthLow = $03
    NewNumber = $04
    EntryEnd = $06
    MoveFrom = $16

    CLOG FLAG_PROTECTED,@BasicFlags
    BR ProtectedProgram

    ; A change closes the files and forgets the variables.
    CALL FileBranches::ToAll
    CALL ClearVariables
    CLR @NewLength
    ST @CurrentToken,@NewLengthLow
    CEQ 1,@CurrentToken
    BR Insert
    CLOG FLAG_NUMBER,@BasicFlags
    BS Delete
    AND .lobyte(~FLAG_NUMBER),@BasicFlags

    ReturnSet:
    CEQ @MoveTo,@MoveTo

    Return:
    RTNC

    Delete:
    DCEQ @LastLine,@FirstLine
    BS ReturnSet
    XML DO_TASK
    .byte TASK_FIND_LINE
    BR ReturnSet

    ; The text goes, and then the line's entry in the table.
    XML DELETE_TEXT
    DST @LinePointer,@EntryEnd
    DINC @EntryEnd
    DDECT @LinePointer
    DST @LinePointer,@MoveTo
    DDEC @MoveTo
    DSUB @FirstLine,@LinePointer
    DCZ @LinePointer
    BS EntryGone
    DST @LinePointer,@Arg
    XML MOVE_UP

    EntryGone:
    DADD 4,@FirstLine
    CZ @RamTop
    BR InRam
    DCH @MemoryTop,@FirstLine
    BS NoProgramLeft
    BR Changed

    InRam:
    DCZ @FirstLine
    BS NoProgramLeft
    DCH @RamTop,@FirstLine
    BS NoProgramLeft

    Changed:
    BR ClearVariables

    Insert:
    ; The table is from the last line to the first.
    DST @Fac,@NewNumber
    DST @LastLine,@EntryEnd
    DST @LastLine,@LinePointer
    DCEQ @LastLine,@FirstLine
    BS FirstEntry
    DINC @LinePointer

    NextEntry:
    DSUB 4,@LinePointer
    CALL ReadProgramWord
    .byte LinePointer
    AND .lobyte(~BREAKPOINT),@StringLength
    DCEQ @StringLength,@Fac
    BS Replace
    DST 4,@InputEnd
    H
    BR NewEntry
    DCEQ @FirstLine,@LinePointer
    BS AtStart
    BR NextEntry

    NewEntry:
    DST 4,@Arg

    ; The entries before it in the table, those of the later lines, move down by one.
    DADD @LinePointer,@Arg
    DSUB @FirstLine,@Arg
    DST @FirstLine,@MoveFrom
    CALL MakeProgramRoom
    DADD @NewLength,@FirstLine
    CZ @RamTop
    BR EntriesInRam
    MOVE @Arg,RAM(@MoveFrom),RAM(@FirstLine)
    BR EntryMade

    EntriesInRam:
    DST @FirstLine,@MoveTo
    XML MOVE_DOWN

    EntryMade:
    DST @LastLine,@EntryEnd
    BR PutLine

    FirstEntry:
    DST 3,@InputEnd

    AtStart:
    CALL MakeProgramRoom
    DADD @NewLength,@FirstLine
    DST @FirstLine,@LinePointer

    PutLine:
    ; The entry: the number, and the text's address.
    DINC @EntryEnd
    DSUB @NewLength,@EntryEnd
    CALL WriteProgram
    .byte LinePointer, NewNumber, 4

    ; The table moves down by the text's length.
    DST @LastLine,@Arg
    DSUB @FirstLine,@Arg
    DINC @Arg
    DST @FirstLine,@MoveFrom
    DINC @NewLength
    DSUB @NewLength,@FirstLine
    DSUB @NewLength,@LastLine
    CZ @RamTop
    BR TextsInRam
    MOVE @Arg,RAM(@MoveFrom),RAM(@FirstLine)
    BR TextsMoved

    TextsInRam:
    DST @FirstLine,@MoveTo
    XML MOVE_DOWN

    TextsMoved:
    DDEC @NewLength

    ; The text, with its length before it.
    DDEC @EntryEnd
    CALL WriteProgram
    .byte EntryEnd, NewLengthLow, 1
    DINC @EntryEnd
    CZ @RamTop
    BR LineToRam
    MOVE @NewLength,RAM(CrunchBuffer),RAM(@EntryEnd)
    BR Cleared

    LineToRam:
    DST CrunchBuffer,@ValueType
    DST @EntryEnd,@StringLength
    DST @NewLength,@StringAddress
    XML VDP_TO_RAM

    Cleared:
    BR ClearVariables

    Replace:
    DINCT @LinePointer
    CALL ReadProgramWord
    .byte LinePointer
    DDECT @LinePointer
    DDEC @StringLength
    CALL ReadProgramWord
    .byte StringLength
    ST @StringLength,@InputEnd+1
    CLR @InputEnd
    DNEG @InputEnd
    CALL MakeProgramRoom
    DADD @InputEnd,@FirstLine
    XML DELETE_TEXT
    DDECT @LinePointer
    DST @LastLine,@EntryEnd
    BR PutLine
.endproc

;; Reads a word of the program, from VDP RAM or the expansion memory. The byte after the call is the scratchpad word
;; with the address.
;; Out: StringLength = the word
.proc ReadProgramWord
    FETCH @StringAddress
    DST *StringAddress,@ValueType
    CZ @RamTop
    BS InVdp
    DST 2,@StringAddress
    XML READ_PROGRAM
    BR Return

    InVdp:
    DST RAM(@ValueType),@StringLength

    Return:
    RTN
.endproc

;; Writes bytes to the program, in VDP RAM or the expansion memory. The three bytes after the call are the scratchpad
;; word with the address, the first byte of what is written, and how many bytes there are.
.proc WriteProgram
    FETCH @ValueType
    DST *ValueType,@ValueType
    FETCH @StringLength+1
    CLR @StringLength
    FETCH @StringAddress+1
    CLR @StringAddress
    CZ @RamTop
    BS InVdp
    XML WRITE_PROGRAM
    RTN

    InVdp:
    MOVE @StringAddress,*StringLength+1,RAM(@ValueType)
    RTN
.endproc

;; Reads the screen's next character that isn't a space.
;; Out: CurrentToken = the character, condition = set at the end of the line
.proc SkipSpaces
    CALL GetScreenCharacter
    BS StoreLine::ReturnSet
.endproc

;; Skips spaces when the character that was read is one.
;; Out: CurrentToken = the next character that isn't a space, condition = set at the end of the line
.proc CheckSpace
    CEQ ' ',@CurrentToken
    BS SkipSpaces
    RTN
.endproc

;; Reads the screen's next character of a typed line.
;; Out: CurrentToken = the character, condition = set at the end of the line
.proc GetScreenCharacter
    DCH @InputEnd,@ScreenPlace
    BS StoreLine::ReturnSet
    ST RAM(@ScreenPlace),@CurrentToken
    CEQ EDGE,@CurrentToken
    BS NextRow
    SUB SCREEN_OFFSET,@CurrentToken
    DINC @ScreenPlace
    RTN

    NextRow:
    DADD 4,@ScreenPlace
    BR GetScreenCharacter
.endproc

;; Reads a line's number from the screen.
;; In: CurrentToken = its first character
;; Out: Fac = the number, StringSize = the count of digits in the first byte, CurrentToken = what follows
.proc ReadLineNumber
    DCLR @Fac
    CLR @StringSize

    NextDigit:
    SUB '0',@CurrentToken
    CHE 10,@CurrentToken
    BS NoDigit
    DMUL $A,@Fac
    DCZ @Fac
    BR Bad
    ST @CurrentToken,@Fac+1
    DADD @ValueType,@Fac
    DCGE 0,@Fac
    BR Bad
    INC @StringSize
    CALL GetScreenCharacter
    BR NextDigit

    NoDigit:
    CZ @StringSize
    BS Return
    DCZ @Fac
    BS Bad

    Return:
    ADD '0',@CurrentToken
    RTN

    Bad:
    XML SCROLL_SCREEN
    CLR @ProgramRuns
    BR NameTooLong::BadLineNumber
.endproc

;; Moves the start of the line number table down for more bytes of the program, or says that memory is full.
;; In: $02 = the bytes that are needed, InputEnd = more bytes
;; Out: InputEnd = both together, FirstLine = where the table can start
.proc MakeProgramRoom
    NewLength = $02

    DADD @NewLength,@InputEnd
    DSUB @InputEnd,@FirstLine
    CZ @RamTop
    BS InVdp
    DCHE LowestRamProgram,@FirstLine
    BR Full
    RTN

    InVdp:
    DCHE LowestProgram,@FirstLine
    BS Return

    Full:
    DADD @InputEnd,@FirstLine
    CALL EditorBranches::ToShowError
    .byte ERROR_MEMORY_FULL

    Return:
    RTN
.endproc

;; Clears the program, and finds out if there is expansion memory for one.
.proc ClearProgram
    CLR @RunsInRam
    XML FIND_RAM
    DST @RamTop,@RamEnd
    DST @MemoryTop,@FirstLine
    CZ @RamTop
    BS AtTop
    DST @RamTop,@FirstLine

    AtTop:
    DST @FirstLine,@LastLine
.endproc

;; Clears the variables, the subprograms and the strings, and what CON needs.
.proc ClearVariables
    DST @FirstLine,@SymbolsEnd
    DCEQ @MemoryTop,@SymbolsEnd
    BS SymbolsSet
    DDEC @SymbolsEnd

    SymbolsSet:
    CZ @RamTop
    BS NoSymbols
    DST @FirstLine,@RamEnd
    DCEQ @RamTop,@RamEnd
    BS InVdp
    DDEC @RamEnd

    InVdp:
    DST @MemoryTop,@SymbolsEnd

    NoSymbols:
    DCLR @SymbolTable
    DCLR @FirstSubprogram
    DST @SymbolsEnd,@StringTop
    DST @StringTop,@ValueStackLimit
    CLR @OptionBase
    DCLR RAM(BreakLine)
    DST ValueStackStart,@ValueStackBase
    DST @ValueStackBase,@ValueStack
    DST @ValueStack,RAM(BreakStack)
    RTN
.endproc

;; Clears the screen, starts the random numbers, loads the cursor's pattern, and goes on with <LoadScreen>.
.proc ShowEmptyScreen
    ALL BLANK
    DST RANDOM_START,@RandomSeed
    MOVE 16,ROM(CursorPatterns),RAM(CursorPattern)
.endproc

;; Loads the characters, the colors and the sprites' tables.
.proc LoadScreen
    DST CharacterPatterns + 8 * ' ',@Fac
    CALL LoadCapitals

    ; The small letters, when the console has them.
    CEQ 1,RAM(HasSmallLetters)
    BR SetBorder
    DST CharacterPatterns + 8 * '`',@Fac
    CALL LoadLowerCase

    SetBorder:
    BACK 7
    CLR RAM(ColorTable)
    MOVE 14,RAM(ColorTable),RAM(ColorTable+1)
    ST $10,RAM(ColorTable+15)
    MOVE 16,RAM(ColorTable+15),RAM(ColorTable+16)
    CALL ClearSprites
    MOVE 6,ROM(VdpRegisters),VDP(1)
    RTN
.endproc

;; Clears the sprites.
.proc ClearSprites
    CLR RAM(SpriteSpeeds)
    MOVE 111,RAM(SpriteSpeeds),RAM(SpriteSpeeds+1)
    CLR @MovingSprites
    ST NO_MORE_SPRITES,RAM(SpriteTableEnd)
    DST DELETED_SPRITE,RAM(SpriteTable)
    DCLR RAM(SpriteTable+2)
    MOVE 108,RAM(SpriteTable),RAM(SpriteTable+4)
    RTN
.endproc

;; Stops because of what was typed. The errors here are said once a line has been read.
.proc SyntaxErrorTyped
    CLR @ProgramRuns

    SyntaxError:
    CALL EditorBranches::ToShowError
    .byte ERROR_SYNTAX

    QuotesError:
    XML SCROLL_SCREEN
    CALL EditorBranches::ToShowError
    .byte ERROR_QUOTES
.endproc

.proc NameTooLong
    CLR @ProgramRuns
    CALL EditorBranches::ToShowError
    .byte ERROR_NAME_LENGTH

    LineNotFound:
    CALL EditorBranches::ToShowError
    .byte ERROR_LINE_NOT_FOUND

    BadLineNumber:
    CALL EditorBranches::ToShowError
    .byte ERROR_LINE_NUMBER
.endproc

.proc LineTooLong
    CLR @ProgramRuns
    CALL EditorBranches::ToShowError
    .byte ERROR_LINE_LENGTH
.endproc

.proc NotInProgram
    XML SCROLL_SCREEN
    CALL EditorBranches::ToShowError
    .byte ERROR_COMMAND
.endproc

.proc ProtectedProgram
    CALL EditorBranches::ToShowError
    .byte ERROR_PROTECTED
.endproc

.proc BadCharacter
    CLR @ProgramRuns
    CALL EditorBranches::ToShowError
    .byte ERROR_CHARACTER
    RTN
.endproc

    .res 197, 0

;; More branches for the other GROMs.
.proc EditorBranches
    ToScanAndRun:
    BR ScanAndRun

    Unused1:
    BR Unused1

    ToListLine:
    BR ListLine

    ToReadScreenLine:
    BR ReadScreenLine

    ToCheckStatementEnd:
    BR CheckStatementEnd

    Unused2:
    BR Unused2

    ToPutNumber:
    BR PutNumber

    ToEnterNextName:
    BR EnterNextName

    ToEnterSymbol:
    BR EnterSymbol

    ToShowWarning:
    BR ShowWarning

    ToShowError:
    BR ShowError

    ToFrom2:
    BR ReadScreenLine::From2
    BR ReadScreenLine::NewKey

    ToFrom:
    BR ReadScreenLine::From

    Unused3:
    BR Unused3
.endproc

;; Reads a line from the keyboard, up to the end of the input area or the screen, with the keys that edit it.
;; In: ScreenPlace = where the line starts
;; Out: InputEnd = the end of what was typed, KeyCode = ENTER, up or down
.proc ReadScreenLine
    RepeatCount = $00
    CursorCharacter = $01
    LastPlace = $5E
    Unchanged = $60
    CursorPlace = $61
    AnyKey = $63
    Inserts = $64

    DST InputRowEnd - 1 + SCREEN_COLUMNS * 4,@LastPlace
    DST @ScreenPlace,@InputEnd

    From:
    ST $FF,@AnyKey

    From2:
    CLR RAM(LineIsFull)
    ST 1,@Unchanged

    Restart:
    DST @ScreenPlace,@CursorPlace

    NewKey:
    CLR @RepeatCount

    Reset:
    CLR @Inserts

    ; The cursor and the character under it change places until a key comes.
    ST CURSOR,@CursorCharacter

    Blink:
    EX @CursorCharacter,RAM(@CursorPlace)
    CLR @VdpTimer

    Scan:
    SCAN
    RAND $63
    BS OtherKey

    ; A key that stays down repeats after a while.
    INC @RepeatCount
    CEQ NO_KEY,@KeyCode
    BS CheckBlink
    CHE 254,@RepeatCount
    BR CheckBlink
    SUB 30,@RepeatCount
    B GotKey

    CheckBlink:
    CH 14,@VdpTimer
    BR Scan
    BR Blink

    OtherKey:
    CLR @RepeatCount

    GotKey:
    CEQ CURSOR,@CursorCharacter
    BS CheckKey
    EX @CursorCharacter,RAM(@CursorPlace)

    CheckKey:
    CHE ' ',@KeyCode
    BS Character

    ; CLEAR stops a program, unless ON BREAK NEXT was used.
    CEQ KEY_CLEAR,@KeyCode
    BR NotClear
    AND .lobyte(~FLAG_NUMBER),@BasicFlags
    CZ @ProgramRuns
    BS StopProgram::ToMain
    CLOG FLAG_NO_BREAK,@BasicFlags
    BR NotClear
    DST @StatementStart,RAM(BreakPlace)
    B StatementBranches::ToKeepPlace

    NotClear:
    ; REDO brings the last line back.
    CEQ KEY_REDO,@KeyCode
    BR NotRedo
    CZ @ProgramRuns
    BR Blink
    AND .lobyte(~FLAG_NUMBER),@BasicFlags
    DST InputRow+34,@ScreenPlace

    ScrollBack:
    XML SCROLL_SCREEN
    DSUB SCREEN_COLUMNS,@ScreenPlace
    DCEQ RAM(RedoStart),@ScreenPlace

    CheckScroll:
    BR ScrollBack
    DST RAM(RedoEnd),@InputEnd
    DST @InputEnd,@Fac
    DSUB @ScreenPlace,@Fac
    BS Again
    MOVE @Fac,RAM(RedoLine),RAM(@ScreenPlace)

    Again:
    ST $FF,@AnyKey
    DST @ScreenPlace,@CursorPlace
    BR NewKey

    NotRedo:
    ; The keys that move the cursor.
    CEQ KEY_LEFT,@KeyCode
    BS MoveLeft
    CEQ KEY_RIGHT,@KeyCode
    BS MoveRight

    ; INSERT lasts until another of these keys.
    CEQ KEY_INSERT,@KeyCode
    BR NotInsert
    ST 1,@Inserts

    NotInsert:
    ; DELETE takes the character out, and moves the rest of the line to the left.
    CEQ KEY_DELETE,@KeyCode
    BR NotDelete
    CLR RAM(LineIsFull)
    CLR @Unchanged
    DCEQ @CursorPlace,@InputEnd
    BS BlankEnd
    CEQ EDGE,RAM(@InputEnd)
    BR DeleteRest
    DDEC @InputEnd

    DeleteRest:
    DST @InputEnd,@Arg
    DSUB @CursorPlace,@Arg
    MOVE @Arg,RAM(1(CursorPlace)),RAM(@CursorPlace)
    DST @CursorPlace,@Arg
    AND $FC,@Arg+1
    OR $1D,@Arg+1

    NextRowEnd:
    DCHE @InputEnd,@Arg
    BS LastColumn
    EX RAM(@Arg),RAM(4(Arg))
    DADD SCREEN_COLUMNS,@Arg

    CheckRow:
    BR NextRowEnd

    LastColumn:
    DDEC @InputEnd
    CEQ EDGE,RAM(@InputEnd)
    BR CheckBlank
    DSUB 4,@InputEnd

    CheckBlank:
    CEQ BLANK,RAM(@InputEnd)
    BS Reset
    DINC @InputEnd

    BlankEnd:
    ST BLANK,RAM(@InputEnd)
    BR Reset

    NotDelete:
    ; ERASE clears the line.
    CEQ KEY_ERASE,@KeyCode
    BR NotErase
    CLR RAM(LineIsFull)

    Erase:
    CEQ EDGE,RAM(@InputEnd)
    BS EraseNext
    ST BLANK,RAM(@InputEnd)

    EraseNext:
    DDEC @InputEnd
    DCHE @ScreenPlace,@InputEnd
    BS Erase
    DINC @InputEnd
    CLR @Unchanged
    BR Restart

    NotErase:
    ; ENTER, or up and down, end the line.
    CEQ KEY_ENTER,@KeyCode
    BS Entered
    CEQ KEY_UP,@KeyCode
    BS Entered
    CEQ KEY_DOWN,@KeyCode
    BR Blink

    Entered:
    DCEQ @LastPlace,@InputEnd
    BR Return
    CEQ BLANK,RAM(@InputEnd)
    BS Return
    DINC @InputEnd

    Return:
    RTN

    Character:
    ; ACCEPT's VALIDATE says which characters are taken.
    CZ @AnyKey
    BR Allowed
    DST RAM(AllowedCharacters),@Arg
    ST RAM(@Arg),@Arg
    CLOG ALLOW_UALPHA,@Arg
    BS NotLetters
    CH 'Z',@KeyCode
    BS CheckString
    CHE 'A',@KeyCode
    BS Allowed
    CEQ ' ',@KeyCode
    BS Allowed

    NotLetters:
    CLOG ALLOW_NUMERIC,@Arg
    BS NotNumeric
    CEQ 'E',@KeyCode
    BS Allowed
    CEQ '.',@KeyCode
    BS Allowed
    CEQ '+',@KeyCode
    BS Allowed
    CEQ '-',@KeyCode
    BS Allowed
    BR CheckDigit

    NotNumeric:
    CLOG ALLOW_DIGIT,@Arg
    BS CheckString

    CheckDigit:
    CHE '0',@KeyCode
    BR CheckString
    CHE ':',@KeyCode
    BR Allowed

    CheckString:
    DST RAM(AllowedCharacters),@Arg
    ST RAM(AllowedCharacters+3),@StringLength
    BR CountAllowed

    NextAllowed:
    CEQ RAM(@Arg),@KeyCode
    BS Allowed

    CountAllowed:
    DINC @Arg
    DEC @StringLength
    BR NextAllowed

    NotAllowed:
    CZ @SoundTimer
    BR NotAllowed
    CALL BadTone
    BR Blink

    Allowed:
    ; With INSERT the rest of the line moves to the right.
    CZ @Inserts
    BS Put
    DCEQ @LastPlace,@InputEnd
    BS InsertPlace
    CEQ EDGE,RAM(@InputEnd)
    BR InsertPlace
    DCEQ InputRowEnd,@InputEnd
    BR SkipEdge
    XML SCROLL_SCREEN
    DSUB SCREEN_COLUMNS,@ScreenPlace
    DSUB SCREEN_COLUMNS - 4,@InputEnd
    DSUB SCREEN_COLUMNS,@LastPlace
    DSUB SCREEN_COLUMNS,@CursorPlace
    B InsertPlace

    SkipEdge:
    DADD 4,@InputEnd

    InsertPlace:
    DST @InputEnd,@Arg

    MoveNext:
    DCH @CursorPlace,@Arg
    BR InsertHere
    DDEC @Arg
    ST RAM(@Arg),RAM(1(Arg))
    CEQ EDGE,RAM(@Arg)
    BR MoveMore
    DSUB 4,@Arg
    ST RAM(@Arg),RAM(5(Arg))

    MoveMore:
    BR MoveNext

    InsertHere:
    DCHE @LastPlace,@InputEnd
    BS Put
    DINC @InputEnd

    Put:
    ; The character is on the screen with its offset.
    ADD SCREEN_OFFSET,@KeyCode
    ST @KeyCode,RAM(@CursorPlace)
    CLR @Unchanged

    Advance:
    DCEQ @LastPlace,@CursorPlace
    BR NextPlace
    CZ RAM(LineIsFull)
    BS LineFull
    CALL AcceptTone

    LineFull:
    ST $FF,RAM(LineIsFull)
    BR Blink

    NextPlace:
    DINC @CursorPlace
    CEQ EDGE,RAM(@CursorPlace)
    BR CheckEnd
    DADD 4,@CursorPlace

    CheckEnd:
    ; At the screen's end everything scrolls up.
    DCH @InputEnd,@CursorPlace
    BR CheckScreen
    DST @CursorPlace,@InputEnd

    CheckScreen:
    DCHE InputRowEnd,@InputEnd
    BR Blink
    XML SCROLL_SCREEN
    DSUB SCREEN_COLUMNS - 4,@InputEnd
    CZ @Inserts
    BS ScrollUp
    DSUB 4,@InputEnd

    ScrollUp:
    DSUB SCREEN_COLUMNS,@ScreenPlace
    DSUB SCREEN_COLUMNS,@LastPlace
    DSUB SCREEN_COLUMNS,@CursorPlace
    BR Blink

    MoveRight:
    CLR @Inserts
    BR Advance

    MoveLeft:
    CLR RAM(LineIsFull)
    DCH @ScreenPlace,@CursorPlace
    BR Moved
    DDEC @CursorPlace
    CEQ EDGE,RAM(@CursorPlace)
    BR Moved
    DSUB 4,@CursorPlace

    Moved:
    BR Reset
.endproc

;; Shows a warning. The byte after the call is its number. In a program ON WARNING says if it is shown, and if the
;; program goes on.
.proc ShowWarning
    MessageEntry = $54

    DCLR @BasicError
    CLR @JoystickY

    ; The errors' table has the message.
    FETCH @JoystickX
    DSLL @JoystickY,2
    DADD ErrorTable,@JoystickY
    MOVE 4,ROM(0(JoystickY)),@MessageEntry

    Found:
    CZ @ProgramRuns
    BS Show
    CLOG FLAG_NO_WARNING,@BasicFlags
    BR GoOn

    Show:
    XML SCROLL_SCREEN
    MOVE 9,ROM(WarningText),RAM(InputRow+2)
    XML SCROLL_SCREEN
    DST InputRow+4,@ScreenPlace
    CALL TraceBack
    BS Shown
    CALL PrintMessage

    Shown:
    ST 3,@ScreenColumn

    GoOn:
    CZ @ProgramRuns
    BR StopOrNot
    B TraceBack::Return

    StopOrNot:
    CLOG FLAG_STOP_WARNING,@BasicFlags
    BR StopProgram
    B TraceBack::Return
.endproc

;; Stops the program and waits for a line.
.proc StopProgram
    CALL UnwindStack

    Stop:
    DST RAM(BreakStack),@ValueStack

    ToMain:
    B CommandBranches::ToRestart
.endproc

;; Shows an error and stops, or goes to the line of ON ERROR. The byte after the call is its number.
.proc ShowError
    FailedFile = $04
    NumberStep = $0E
    NextNumber = $14
    MessageEntry = $54
    ErrorNumber = $56
    ErrorSeverity = $57
    ReadWord = $58

    ; A file that a command has opened is closed first.
    DEX RAM(OpenBlock),@FailedFile
    DCZ @FailedFile
    BS NoFile
    MOVE 30,@Fac,RAM(SavedScratchpad)
    DST @FailedFile,@ErrorNumber
    DADD FILE_NAME_LENGTH,@ErrorNumber
    ST 1,RAM(4(FailedFile))
    CALL CallDevice
    .byte LIST_DEVICES
    MOVE 30,RAM(SavedScratchpad),@Fac
    DCLR @FailedFile

    NoFile:
    DEX RAM(OpenBlock),@FailedFile
    DCLR @BasicError

    ; NUM offers the same number again after an error.
    DSUB @NumberStep,@NextNumber

    ; A DEF that is scanned has its parameter before the symbols.
    DCEQ CrunchBuffer,@SymbolTable
    BR SymbolsRight
    DST RAM(CrunchBuffer+2),@SymbolTable

    SymbolsRight:
    CLR @JoystickY
    FETCH @JoystickX
    DSLL @JoystickY,2
    DADD ErrorTable,@JoystickY
    MOVE 4,ROM(0(JoystickY)),@MessageEntry
    ST ONE_ADDRESS,@SubroutineStack
    CZ @ErrorSeverity
    BR InProgram

    ShowIt:
    CALL PrintErrorScreen
    DCEQ ReadyMessage,@MessageEntry
    BR Stopped
    CALL FileBranches::ToAll

    Stopped:
    BR StopProgram

    InProgram:
    CZ @ProgramRuns
    BS NoOnError

    ; Without a line for ON ERROR the program stops.
    DCZ RAM(ErrorLine)
    BR OnError

    NoOnError:
    CALL TraceBack
    BS StopProgram
    BR ShowIt

    OnError:
    ; What the error was goes on the value stack for RETURN and CALL ERR.
    CALL UnwindStack
    DST @ErrorNumber,@Fac
    ST TYPE_ERROR,@ValueType
    DCEQ IoMessage,@MessageEntry
    BR PushError
    ST RAM(2(FailedFile)),@Fac+3
    OR ERROR_OF_FILE,@Fac+1

    PushError:
    DST @LinePointer,@StringLength
    DST @StatementStart,@StringAddress

    ; There has to be room on the stack for it.
    DST @ValueStack,@Arg
    DADD 3 * 8,@Arg
    DCH @Arg,@ValueStackLimit
    BS Pushed
    CALL PrintErrorScreen
    DST MemoryFullMessage,@MessageEntry
    CLR @ProgramRuns
    CALL PrintErrorScreen
    MOVE 8,ROM(InErrorText),RAM(InputRow-16)
    BR StopProgram::Stop

    Pushed:
    XML PUSH_VALUE

    ; The program goes on at the line of ON ERROR, which counts once.
    DCLR @LinePointer
    DEX RAM(ErrorLine),@LinePointer
    CALL FileBranches::ToReadProgramAt
    .byte LinePointer
    DST @ReadWord,@ProgramPointer
    XML RUN_STATEMENT
.endproc

;; Shows an error's message after an asterisk, with the usual characters.
.proc PrintErrorScreen
    CALL CommandBranches::ToLoadScreen
    XML SCROLL_SCREEN
    ST '*' + SCREEN_OFFSET,RAM(InputRow+2)
    DST InputRow+4,@ScreenPlace
.endproc

;; Shows a message, and the line's number while a program runs.
;; In: $54 = the message, ScreenPlace = where it goes
.proc PrintMessage
    FailedFile = $04
    MessagePlace = $54
    ShownNumber = $5E
    ShownNumberLow = $5F

    CLR @KeyboardNumber
    MOVE 1,ROM(0(MessagePlace)),@Arg+1
    CLR @Arg
    MOVE @Arg,ROM(1(MessagePlace)),RAM(@ScreenPlace)
    DADD @Arg,@ScreenPlace

    ; An I/O error has the operation and the error's number after it.
    DCEQ IoMessage,@MessagePlace
    BR NotIo
    DINC @ScreenPlace
    ST RAM(4(FailedFile)),@ShownNumberLow
    CLR @ShownNumber
    CALL PutNumber
    ST RAM(5(FailedFile)),@ShownNumberLow
    SRL @ShownNumberLow,5
    CALL PutNumber

    NotIo:
    DCEQ ReadyMessage,@MessagePlace
    BS Done
    CALL BadTone
    CZ @ProgramRuns
    BS Done
    DCH InputRow+22,@ScreenPlace
    BR PutIn
    XML SCROLL_SCREEN
    DST InputRow+3,@ScreenPlace

    PutIn:
    DST ('I' + SCREEN_OFFSET) * $100 | ('N' + SCREEN_OFFSET),RAM(1(ScreenPlace))
    DADD 4,@ScreenPlace
    ST @CurrentToken,@JoystickY
    CALL StatementBranches::ToPutThisLine
    ST @JoystickY,@CurrentToken

    Done:
    XML SCROLL_SCREEN
    RTN
.endproc

;; Shows a line of the program: its number, and its statements out of the tokens.
;; In: LinePointer = the line's entry in VDP RAM: in the line number table, or with expansion memory <CopyLine>'s copy
.proc ListLine
    PutPlace = $08
    LastCharacter = $54
    ShownNumber = $5E
    ShownNumberLow = $5F

    CLOG FLAG_PROTECTED,@BasicFlags
    BS Allowed
    CALL ShowError
    .byte ERROR_PROTECTED

    Allowed:
    CALL FileBranches::ToEndRecord
    DST RAM(@LinePointer),@ShownNumber
    AND .lobyte(~BREAKPOINT),@ShownNumber
    CALL ListNumber
    DST @PutPlace,@ScreenPlace
    DINC @ScreenPlace
    DST RAM(2(LinePointer)),@ProgramPointer

    AfterWord:
    ; After a word there is a space before a name or another word.
    DST ' ',@ValueType

    NextToken:
    XML GET_TOKEN
    CZ @CurrentToken
    BS NumberToDigits::Return
    CZ @Fac+3
    BS NoSpace
    EX @CurrentToken,@Fac+3
    CALL PutListed
    EX @CurrentToken,@Fac+3

    NoSpace:
    CLR @Fac+3
    CEQ TOKEN_STATEMENT_END,@CurrentToken
    BS Colons
    CEQ TOKEN_COLON,@CurrentToken
    BR Operators

    Colons:
    CEQ TOKEN_COLON,@Fac
    BS PutSpace

    Operators:
    CHE TOKEN_COMMA,@CurrentToken
    BR Statements
    CHE TOKEN_OR,@CurrentToken
    BR Put

    Statements:
    CH TOKEN_NOT,@CurrentToken
    BR Word
    CHE TOKEN_UNQUOTED,@CurrentToken
    BR Put

    Word:
    ST ' ',@Fac+3
    CZ @ValueType
    BS Put
    CEQ ' ',@LastCharacter
    BS Put

    PutSpace:
    ST @CurrentToken,@ValueType
    ST ' ',@CurrentToken
    CALL PutListed
    ST @ValueType,@CurrentToken

    Put:
    EX @Fac+3,@ValueType

    ; A name's characters are as they are.
    CLOG $80,@CurrentToken
    BR Token

    NameMore:
    CALL PutListed
    XML GET_TOKEN
    CZ @CurrentToken
    BS NumberToDigits::Return
    CLOG $80,@CurrentToken
    BS NameMore
    CLR @Fac
    BR NoSpace

    Token:
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BS Text
    CEQ TOKEN_QUOTED,@CurrentToken
    BR NotText
    CALL PutListedQuote

    Text:
    XML GET_TOKEN
    ST @CurrentToken,@Fac

    TextMore:
    CZ @Fac
    BS TextEnd

    ; A quote in a string is shown twice.
    XML GET_TOKEN
    CZ @ValueType
    BR TextCharacter
    CEQ '"',@CurrentToken
    BR TextCharacter
    CALL PutListed

    TextCharacter:
    CALL PutListed
    DEC @Fac
    BR TextMore

    TextEnd:
    CZ @ValueType
    BR Next
    CALL PutListedQuote
    ST ' ',@ValueType
    BR Next

    NotText:
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR FindWord

    ; A line's number.
    XML GET_TOKEN
    ST @CurrentToken,@ShownNumber
    XML GET_TOKEN
    ST @CurrentToken,@ShownNumberLow
    CALL ListNumber
    BR Next

    FindWord:
    ; A word of the language, which is looked up in the table.
    DST LanguageWords,@Fac
    XML DO_SCREEN
    .byte SCREEN_FIND_WORD

    WordMore:
    MOVE 1,ROM(0(Fac+8)),@CurrentToken
    CALL PutListed
    DINC @Fac+8
    DEC @StringAddress+1
    BR WordMore
    CEQ TOKEN_TAIL_REMARK,@Fac
    BS NoSpaceAfter
    CEQ TOKEN_REM,@Fac
    BS NoSpaceAfter
    CHE TOKEN_COMMA,@Fac
    BR AfterWord
    CEQ TOKEN_USING,@Fac
    BS AfterWord
    CEQ TOKEN_FILE,@Fac
    BR Next

    NoSpaceAfter:
    CLR @ValueType

    Next:
    CLR @Fac+3
    BR NextToken
.endproc

;; Changes a number to its decimal digits.
;; In: $5E = the number
;; Out: $67 = the scratchpad place of the first digit, $61 = how many there are
.proc NumberToDigits
    ShownNumber = $5E
    ShownNumberLow = $5F
    DigitCount = $61
    DigitPlace = $67

    CLR @DigitCount
    ST DigitPlace,@DigitPlace

    Next:
    DCLR @Arg
    DEC @DigitPlace
    DDIV 10,@Arg
    ADD '0',@ShownNumberLow
    ST @ShownNumberLow,*DigitPlace
    DST @Arg,@ShownNumber
    INC @DigitCount
    DCZ @ShownNumber
    BR Next

    Return:
    RTN
.endproc

;; Shows a number in a listed line.
;; In: $5E = the number
.proc ListNumber
    ShownNumber = $5E
    DigitCount = $61
    DigitPlace = $67

    CALL NumberToDigits

    Next:
    ST *DigitPlace,@CurrentToken
    CALL PutListed
    INC @DigitPlace
    DEC @DigitCount
    BR Next
    RTN
.endproc

;; Puts a number on the screen.
;; In: $5E = the number, ScreenPlace = where it goes
;; Out: ScreenPlace = after it
.proc PutNumber
    ShownNumber = $5E
    DigitCount = $61
    DigitPlace = $67

    CALL NumberToDigits

    Next:
    ST *DigitPlace,RAM(@ScreenPlace)
    ADD SCREEN_OFFSET,RAM(@ScreenPlace)
    DINC @ScreenPlace
    INC @DigitPlace
    DEC @DigitCount
    BR Next
    RTN
.endproc

;; Adds a quote to a listed line.
.proc PutListedQuote
    ST '"',@CurrentToken
.endproc

;; Adds a character to a listed line, and starts another row or record when it is full.
;; In: CurrentToken = the character
.proc PutListed
    OutputColumn = $06
    LastColumn = $07
    PutPlace = $08
    CharacterOffset = $17
    LastCharacter = $54

    CH @LastColumn,@OutputColumn
    BR Room
    CALL FileBranches::ToEndRecord
    DSUB SCREEN_COLUMNS,@ScreenPlace

    Room:
    ST @CharacterOffset,RAM(@PutPlace)
    ADD @CurrentToken,RAM(@PutPlace)
    DINC @PutPlace
    INC @OutputColumn
    ST @CurrentToken,@LastCharacter
    RTN
.endproc

;; Scans a program before it runs, or the line that was typed. The scan makes the symbols of the variables, reads the
;; DEFs, DIMs, OPTION BASE and SUBs, and checks what it meets.
.proc ScanAndRun
    ArrayElements = $06
    CalledNames = $0A
    ScanFlags = $16

    ST $FF,RAM(AcceptsAgain)
    DCLR @CalledNames
    DST 10,@ArrayElements
    DCLR @ScanFlags
    CZ @ProgramRuns
    BR Program
    DST CrunchBuffer,@ProgramPointer
    XML GET_TOKEN
    XML SCROLL_SCREEN
    CALL ScanCommand
    BR Run

    Program:
    CALL ScanProgram

    ; The flags of ON WARNING and ON BREAK are as at first.
    AND FLAG_TRACE | FLAG_PROTECTED,@BasicFlags
    DCLR @LastCall

    Run:
    DST RAM(BreakStack),@ValueStack
    B StatementBranches::ToRunStatements
.endproc

;; Scans the whole program.
.proc ScanProgram
    TablePlace = $12

    DST @LastLine,@LinePointer
    DADD 3,@LinePointer
    DCLR @SymbolTable
    DCLR @FirstSubprogram
    CZ @RamTop
    BR InRam
    DST @FirstLine,@SymbolsEnd
    DDEC @SymbolsEnd
    BR Ready

    InRam:
    DST @FirstLine,@RamEnd
    DDEC @RamEnd
    DST @MemoryTop,@SymbolsEnd

    Ready:
    CLR @OptionBase
    DST @SymbolsEnd,@StringTop
    DST @StringTop,@ValueStackLimit
    DST @FirstLine,@TablePlace
    DINCT @TablePlace
    XML SCAN_PROGRAM
    .byte SCAN_START
.endproc

;; Scans the line that was typed.
.proc ScanCommand
    XML SCAN_PROGRAM
    .byte SCAN_LINE
    BR CheckStatementEnd::Return
.endproc

;; What the ROM's scan of the program leaves to GPL: it comes here with a number for the branch.
.proc ScanStatements
    BR ScanDef
    BR ScanDim
    BR ScanCall
    BR ScanOption
    BR ScanSub
    BR ScanSubEnd
    BR ScanSubEnd
    BR ScanUse
    BR CheckProgram::Error
    BR NextWithoutFor
    BR NestingError
    BR MissingSubEnd
    BR SkipToken::SyntaxError
    BR MemoryFull
    BR AfterSubprogram
.endproc

;; DIM: the arrays get their symbols.
.proc ScanDim
    ScanFlags = $16

    CLOG SCAN_THEN,@ScanFlags
    BR SkipToken::SyntaxError

    Next:
    CALL EnterNextName
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    BR ScanOption::CheckEnd
.endproc

;; OPTION BASE, before the first array.
.proc ScanOption
    ScanFlags = $16

    CALL CheckIfThen
    CALL GetNeededToken
    CLOG SCAN_ARRAY,@ScanFlags
    BR OptionError
    CALL SkipToken
    .byte TOKEN_BASE
    CALL SkipToken
    .byte TOKEN_UNQUOTED
    CALL SkipToken
    .byte 1
    CLR @OptionBase
    SUB '0',@CurrentToken
    BS Set
    DEC @CurrentToken
    BR OptionError
    INC @OptionBase

    Set:
    OR SCAN_ARRAY,@ScanFlags

    Skip:
    XML GET_TOKEN

    CheckEnd:
    CALL CheckStatementEnd
    BS ScanUse::Continue
    BR SkipToken::SyntaxError
.endproc

;; DEF: the function gets its symbol, and its expression is scanned with the parameter's symbol before the others.
.proc ScanDef
    TextPlace = $00
    ScanFlags = $16

    CALL CheckIfThen
    OR SCAN_FUNCTION | SCAN_USE,@ScanFlags
    CALL EnterNextName
    CLOG 7,RAM(@SymbolTable)
    BS NoParameter
    OR SCAN_USE,@ScanFlags
    OR FLAG_PARAMETER,@BasicFlags
    CALL EnterName
    AND .lobyte(~FLAG_PARAMETER),@BasicFlags
    CALL SkipToken
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL SkipToken
    .byte TOKEN_EQUAL
    MOVE 29,RAM(@SymbolTable),RAM(CrunchBuffer)
    DST RAM(CrunchBuffer+4),@TextPlace
    CZ @RamTop
    BS SymbolsRight
    DSUB @SymbolTable,@TextPlace
    DADD CrunchBuffer,@TextPlace
    DST @TextPlace,RAM(CrunchBuffer+4)

    SymbolsRight:
    DST RAM(2(SymbolTable)),@SymbolsEnd
    DST CrunchBuffer,@SymbolTable
    DDEC @SymbolsEnd

    Next:
    CALL CheckStatementEnd
    BS Done
    CGT 0,@CurrentToken
    BS Name
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BS Text
    CEQ TOKEN_QUOTED,@CurrentToken
    BR Skip

    Text:
    CALL SkipText

    Skip:
    XML GET_TOKEN
    BR Next

    Name:
    OR SCAN_USE,@ScanFlags
    CALL EnterName::EnterHere
    DCEQ CrunchBuffer,@SymbolTable
    BS Next
    DST RAM(CrunchBuffer+2),RAM(2(SymbolTable))
    DST @SymbolTable,RAM(CrunchBuffer+2)
    DST CrunchBuffer,@SymbolTable
    BR Next

    Done:
    DST RAM(CrunchBuffer+2),@SymbolTable
    BR ScanUse::Continue

    NoParameter:
    CALL SkipToken
    .byte TOKEN_EQUAL
    BR ScanUse::Continue
.endproc

;; A name that is used gets a symbol, if it hasn't one yet.
.proc ScanUse
    ScanFlags = $16

    OR SCAN_USE,@ScanFlags
    CALL EnterName::EnterHere

    Continue:
    XML SCAN_PROGRAM
    .byte SCAN_NEXT
.endproc

;; Stops when the statement follows THEN or ELSE, where it can't be.
.proc CheckIfThen
    ScanFlags = $16

    CLOG SCAN_THEN,@ScanFlags
    BR SkipToken::SyntaxError
.endproc

;; Stops when the statement was typed, and not in a program.
.proc CheckProgram
    CZ @ProgramRuns
    BR CheckStatementEnd::Return

    Error:
    CALL ShowError
    .byte ERROR_PROGRAM_ONLY
.endproc

;; Skips a token, or stops with a syntax error when it isn't the one in the byte after the call.
.proc SkipToken
    FETCH @Fac
    CEQ @Fac,@CurrentToken
    BS GetNeededToken

    SyntaxError:
    CALL ShowError
    .byte ERROR_SYNTAX
.endproc

;; Checks if a statement ends.
;; Out: condition = set at the end of a statement or a line
.proc CheckStatementEnd
    CLOG FIRST_TOKEN,@CurrentToken
    BS CheckLine
    CHE TOKEN_IF,@CurrentToken
    BS CheckLine
    CEQ @0,@0
    RTNC

    CheckLine:
    CZ @CurrentToken

    Return:
    RTNC
.endproc

;; CALL: the subprogram's name gets a place among the subprograms that the program calls, if it is new.
.proc ScanCall
    NamePlace = $00
    CalledNames = $0A
    NameSize = $59
    CharactersLeft = $5A
    CharacterPlace = $5B

    XML GET_TOKEN
    CALL SkipToken
    .byte TOKEN_UNQUOTED
    CH 15,@CurrentToken
    BS NameError
    DST @ProgramPointer,@NamePlace
    ST Fac,@CharacterPlace
    ST @CurrentToken,@NameSize
    ST @CurrentToken,@CharactersLeft

    NextCharacter:
    XML GET_TOKEN
    ST @CurrentToken,*CharacterPlace
    INC @CharacterPlace
    DEC @CharactersLeft
    BR NextCharacter
    DEX @SymbolTable,@CalledNames
    XML FIND_SYMBOL
    DEX @CalledNames,@SymbolTable
    BS Known
    CZ @RunsInRam
    BS NotLong
    XML PUSH_VALUE
    DST @ValueStack,@NamePlace
    CGT 8,@NameSize
    BR NotLong
    MOVE 8,@Fac+8,@Fac
    XML PUSH_VALUE

    NotLong:
    CLR @Fac
    ST @NameSize,@Fac+1
    DST @CalledNames,@ValueType
    DST @NamePlace,@StringAddress
    XML PUSH_VALUE
    DST @ValueStack,@CalledNames

    Known:
    XML GET_TOKEN
    BR ScanUse::Continue
.endproc

;; SUB: the subprogram gets a table of its own symbols, and the parameters are the first of them.
.proc ScanSub
    PlaceBefore = $00
    ScanFlags = $16
    OpenLoops = $17
    CopyFrom = $54
    CopyCount = $56
    CopyTo = $58

    CALL CheckIfThen
    CZ @OpenLoops
    BR NestingError
    CLOG SCAN_ENDED,@ScanFlags
    BR First

    ; A SUB before SUBEND of the one before is an error.
    CLOG SCAN_SUBPROGRAM,@ScanFlags
    BR MissingSubEnd
    DST @SymbolTable,RAM(ProgramSymbols)

    First:
    DCLR @SymbolTable
    OR SCAN_SUBPROGRAM | SCAN_PARAMETER,@ScanFlags
    AND .lobyte(~SCAN_ENDED),@ScanFlags
    XML GET_TOKEN
    CALL SkipToken
    .byte TOKEN_UNQUOTED
    CH 15,@CurrentToken
    BS NameError
    ST @CurrentToken,@Fac+1
    DST @ProgramPointer,@StringAddress

    ; With the program in the expansion memory, the name is copied to VDP RAM.
    CZ @RamTop
    BS NameKept
    CLR @Fac
    XML MAKE_ROOM
    BS MemoryFull
    DSUB @Fac,@SymbolsEnd
    DST @SymbolsEnd,@CopyTo
    DINC @CopyTo
    DST @Fac,@CopyCount
    DST @ProgramPointer,@CopyFrom
    XML RAM_TO_VDP
    DST @CopyTo,@StringAddress

    NameKept:
    ; The subprogram's entry goes before those there are.
    DST SUBPROGRAM_SIZE,@Fac
    XML MAKE_ROOM
    BS MemoryFull
    CLR @Fac
    ST @CurrentToken,@Fac+1
    DST @FirstSubprogram,@ValueType
    DCLR @StringLength
    DADD @Fac,@ProgramPointer
    MOVE 4,@ProgramPointer,@Fac+8
    DCLR @CopyCount
    DSUB SUBPROGRAM_SIZE,@SymbolsEnd
    DST @SymbolsEnd,@FirstSubprogram
    DINC @FirstSubprogram
    MOVE SUBPROGRAM_SIZE,@Fac,RAM(@FirstSubprogram)
    DST @FirstSubprogram,RAM(ParameterEnd)
    DADD 6,RAM(ParameterEnd)
    DST RAM(ParameterEnd),RAM(ParameterStart)
    XML GET_TOKEN
    CALL CheckStatementEnd
    BS Scanned
    CALL SkipToken
    .byte TOKEN_LEFT_PARENTHESIS

    NextParameter:
    OR SCAN_USE,@ScanFlags
    CALL EnterName::EnterHere
    DST 2,@Fac
    XML MAKE_ROOM
    BS MemoryFull
    DST RAM(ParameterEnd),@Fac

    ; A word for the parameter goes before the symbols, which move down for it.
    DSUB @SymbolTable,@Fac
    MOVE @Fac,RAM(@SymbolTable),RAM(-2(SymbolTable))
    DDECT @FirstSubprogram
    DDECT RAM(ParameterStart)
    DST RAM(ParameterEnd),@PlaceBefore
    DST @SymbolTable,RAM(-2(PlaceBefore))
    DST @SymbolTable,@Fac
    DDECT @Fac

    NextSymbol:
    ; The symbols' links and the table's words follow the move.
    DST RAM(4(Fac)),@ValueType
    DDEC @ValueType
    DCH @FirstSubprogram,@ValueType
    BS LinkRight
    DDECT RAM(4(Fac))

    LinkRight:
    DCZ RAM(2(Fac))
    BS TablePlace
    DDECT RAM(2(Fac))
    DST RAM(2(Fac)),@Fac
    BR NextSymbol

    TablePlace:
    DST RAM(ParameterStart),@Fac

    NextPlace:
    DCEQ RAM(ParameterEnd),@Fac
    BS Moved
    DDECT RAM(@Fac)
    DINCT @Fac
    BR NextPlace

    Moved:
    DDECT @SymbolTable
    DDECT @SymbolsEnd
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS LastParameter
    CALL SkipToken
    .byte TOKEN_COMMA
    BR NextParameter

    LastParameter:
    XML GET_TOKEN
    CALL CheckStatementEnd
    BR SkipToken::SyntaxError

    Scanned:
    AND .lobyte(~SCAN_PARAMETER),@ScanFlags
    DADD 6,RAM(ParameterEnd)
    BR ScanUse::Continue
.endproc

;; SUBEXIT and SUBEND, which has to be the last statement.
.proc ScanSubEnd
    TableEnd = $00
    ScanFlags = $16
    OpenLoops = $17

    CALL CheckProgram
    CLOG SCAN_SUBPROGRAM,@ScanFlags
    BS NotInSubprogram
    CEQ TOKEN_SUBEND,@CurrentToken
    BR Next
    CZ @OpenLoops
    BR NestingError
    CLOG SCAN_ENDED,@ScanFlags
    BR NotInSubprogram
    CLOG SCAN_THEN,@ScanFlags
    BR SkipToken::SyntaxError
    DST RAM(ParameterEnd),@TableEnd
    DST @SymbolTable,RAM(@TableEnd)
    OR SCAN_ENDED,@ScanFlags

    Next:
    BR ScanOption::Skip
.endproc

;; Gives the name after the current token a symbol.
.proc EnterNextName
    CALL GetNeededToken
.endproc

;; Gives the name at the program's place a symbol. DEF, DIM and a parameter of SUB come here with
;; <EnterName::ScanFlags>.
.proc EnterName
    ScanFlags = $16
    NameSize = $59
    TextPlace = $6C

    CGE 0,@CurrentToken
    BR SkipToken::SyntaxError

    EnterHere:
    ST Fac - 1,@NameSize
    DST @ProgramPointer,@StringSize
    DDEC @StringSize

    NextCharacter:
    INC @NameSize
    CH Fac + 14,@NameSize
    BS NameError
    ST @CurrentToken,*NameSize
    XML GET_TOKEN
    CGT 0,@CurrentToken
    BS NextCharacter

    ; Where the name ends.
    DST @ProgramPointer,@TextPlace
    DDEC @TextPlace
    CEQ '$',*NameSize
    BR NameRead
    OR SCAN_STRING,@ScanFlags

    NameRead:
    SUB Fac,@NameSize
    INC @NameSize

    ; With a parenthesis it is an array or a function.
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BS EnterSymbol::Subscripts
    CLOG SCAN_USE,@ScanFlags
    BR NoParenthesis
    CLOG SCAN_FUNCTION,@ScanFlags
    BS SkipToken::SyntaxError

    NoParenthesis:
    DDEC @ProgramPointer
.endproc

;; Finds the symbol of the name in <Fac>, or makes one.
;; In: $59 = the name's length, or 0 for a symbol without a name
.proc EnterSymbol
    Count = $00
    CountLow = $01
    Product = $02
    ProductLow = $04
    TenElements = $06
    TenElementsLow = $07
    CountsSize = $08
    CountsSizeLow = $09
    AfterName = $0E
    CountsEnd = $10
    SymbolSize = $14
    ScanFlags = $16
    KeptNameLength = $6B
    TextPlace = $6C

    DST @ProgramPointer,@AfterName
    CLR @SubscriptCount
    ST SubscriptCount,@CountsEnd
    CLOG FLAG_PARAMETER,@BasicFlags
    BR New
    XML FIND_SYMBOL
    BR New
    DINC @ProgramPointer

    CheckKnown:
    CLOG SCAN_USE,@ScanFlags
    BS ImproperName
    CLOG SCAN_FUNCTION | SCAN_PARAMETER,@ScanFlags
    BR ImproperName
    ST RAM(@Fac),@Count

    ; A known one has to have as many subscripts.
    AND SYMBOL_DIMENSIONS,@Count
    CEQ *CountsEnd,@Count
    BR ImproperName
    AND .lobyte(~(SCAN_FUNCTION | SCAN_STRING | SCAN_USE)),@ScanFlags
    RTN

    New:
    MOVE 16,@Fac,@Arg
    DST 14,@SymbolSize
    CLOG SCAN_FUNCTION | SCAN_STRING,@ScanFlags
    BS SizeKnown
    BR SizeEight

    Subscripts:
    DST @ProgramPointer,@AfterName
    ST SUBSCRIPTS - 1,@DataStack

    ; The subscripts of DIM are on the data stack, and elsewhere there are only the commas to count, each for 10.
    MOVE 16,@Fac,@Arg
    CLOG SCAN_FUNCTION | SCAN_USE,@ScanFlags
    BR CountCommas

    NextNumber:
    XML GET_TOKEN
    CALL SkipToken
    .byte TOKEN_UNQUOTED
    CALL ReadSubscript
    BS BadValue
    CZ @Fac
    BR NumberRight
    CHE @OptionBase,@Fac+1
    BR BadValue

    NumberRight:
    PUSH @Fac+1
    PUSH @Fac
    CH SUBSCRIPTS + 13,@DataStack
    BS SkipToken::SyntaxError
    CEQ TOKEN_COMMA,@CurrentToken
    BS NextNumber
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS CountKnown
    BR SkipToken::SyntaxError

    CountCommas:
    ; Only the names' and the parentheses' ends matter until the last one.
    ST 1,@Count

    NextToken:
    CALL GetNeededToken
    CGT 0,@CurrentToken
    BR CheckRight
    CLOG SCAN_PARAMETER,@ScanFlags
    BR BadArgument
    BR NextToken

    CheckRight:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Right
    CLOG SCAN_FUNCTION,@ScanFlags
    BR SkipToken::SyntaxError
    CEQ TOKEN_COMMA,@CurrentToken
    BR CheckText
    CGT 1,@Count
    BS NextToken
    PUSH @TenElementsLow
    PUSH @TenElements
    CGT SUBSCRIPTS + 13,@DataStack
    BR NextToken
    BR SkipToken::SyntaxError

    CheckText:
    CLOG SCAN_PARAMETER,@ScanFlags
    BR BadArgument
    CEQ TOKEN_QUOTED,@CurrentToken
    BR NotQuoted

    SkipQuoted:
    CALL SkipText
    BR NextToken

    NotQuoted:
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BS SkipQuoted
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR Again
    INC @Count

    Again:
    BR NextToken

    Right:
    DEC @Count
    BR NextToken
    PUSH @TenElementsLow
    PUSH @TenElements

    CountKnown:
    ST @DataStack,@Count
    SUB SUBSCRIPTS - 1,@Count
    SRL @Count,1
    PUSH @Count
    ST @DataStack,@CountsEnd
    MOVE 16,@Arg,@Fac
    XML FIND_SYMBOL
    BR NewArray
    DST @AfterName,@ProgramPointer
    BR CheckKnown

    NewArray:
    CLOG SCAN_FUNCTION | SCAN_PARAMETER,@ScanFlags
    BR SizeEight
    ST @DataStack,@CountsEnd
    DEC @DataStack
    ST *GplStatus,@Fac
    ST *GplStatus,@Fac+1
    DINC @Fac
    CLR @CountsSize

    ; The count of elements is what each subscript allows, multiplied together.
    ST @OptionBase,@CountsSizeLow
    DSUB @CountsSize,@Fac
    DST @Fac,@SymbolSize
    B CheckFactor

    NextFactor:
    ST *GplStatus,@Fac
    ST *GplStatus,@Fac+1
    DINC @Fac
    DSUB @CountsSize,@Fac
    DST @SymbolSize,@Product
    DMUL @Fac,@Product
    DCZ @Product
    BR MemoryFull
    DST @ProductLow,@SymbolSize

    CheckFactor:
    CEQ SUBSCRIPTS - 1,@DataStack
    BR NextFactor
    CLOG $E0,@SymbolSize
    BR MemoryFull

    ; A number takes eight bytes, and a string two.
    DSLL @SymbolSize,1
    CLOG SCAN_STRING,@ScanFlags
    BR ElementsSize
    DSLL @SymbolSize,2

    ElementsSize:
    ; A symbol's first six bytes, and a word for each subscript.
    DADD SYMBOL_VALUE,@SymbolSize
    CLR @Fac
    ST *CountsEnd,@Fac+1
    SLL @Fac+1,1
    DST @Fac,@CountsSize
    DADD @Fac,@SymbolSize
    CARRY
    BS MemoryFull
    BR SizeKnown

    SizeEight:
    DST 8,@SymbolSize

    SizeKnown:
    ; A name in a typed line, or in the expansion memory, is copied.
    CZ @RamTop
    BR KeepName
    CZ @ProgramRuns
    BR NameKept

    KeepName:
    CZ @KeptNameLength
    BS NameKept
    CLR @Count
    ST @KeptNameLength,@CountLow
    DST @Count,@Fac
    XML MAKE_ROOM
    BS MemoryFull
    DSUB @Count,@SymbolsEnd
    DST @SymbolsEnd,@StringSize
    DINC @StringSize
    MOVE @Count,@Arg,RAM(@StringSize)

    NameKept:
    CLR @StringLength+1

    ; With expansion memory the numbers are there, and their symbols have the address.
    CZ @RamTop
    BS VdpRoom
    ST @CountsEnd,@DataStack
    ST *GplStatus,@Fac+8
    CLOG SCAN_FUNCTION | SCAN_STRING,@ScanFlags
    BR NotNumber
    CZ @Fac+8
    BR NotNumber
    INC @StringLength+1
    DST @SymbolSize,@Count
    DST 8,@SymbolSize
    DST @SymbolSize,@Fac
    XML MAKE_ROOM
    BS MemoryFull
    BR RamRoom

    NotNumber:
    CLR @StringLength
    CLOG SCAN_FUNCTION,@ScanFlags
    BR VdpRoom
    ST @Fac+8,@StringLength
    CZ @StringLength
    BS VdpRoom
    CLOG SCAN_PARAMETER,@ScanFlags
    BR NoRamArray
    CLOG SCAN_STRING,@ScanFlags
    BS ArrayInRam

    NoRamArray:
    CLR @StringLength
    BR VdpRoom

    ArrayInRam:
    DST @SymbolSize,@Count
    DST @CountsSize,@SymbolSize
    DADD 8,@SymbolSize
    DST @SymbolSize,@Fac
    XML MAKE_ROOM
    BS MemoryFull
    DST @Count,@Fac
    DSUB @CountsSize,@Fac
    DSUB SYMBOL_VALUE,@Fac

    RamRoom:
    DST @RamEnd,@ValueType
    DSUB @Fac,@ValueType
    DINC @ValueType
    DCHE LowestRamProgram,@ValueType
    BR MemoryFull
    DST @ValueType,@RamEnd
    BR MakeSymbol

    VdpRoom:
    DST @SymbolSize,@Fac
    XML MAKE_ROOM
    BS MemoryFull

    MakeSymbol:
    ; The symbol's first bytes: flags, the name's length, the next symbol, and the name's place.
    CLR @Fac
    CLOG SCAN_STRING,@ScanFlags
    BS NotString
    OR SYMBOL_STRING,@Fac

    NotString:
    CLOG SCAN_FUNCTION,@ScanFlags
    BS NotFunction
    OR SYMBOL_FUNCTION,@Fac

    NotFunction:
    ST @CountsEnd,@DataStack
    ST *GplStatus,@Fac+8
    CZ @Fac+8
    BS FlagsReady
    OR @Fac+8,@Fac
    CLOG SCAN_FUNCTION | SCAN_PARAMETER,@ScanFlags
    BR FlagsReady
    OR SCAN_ARRAY,@ScanFlags

    FlagsReady:
    ST @KeptNameLength,@Fac+1
    DST @SymbolTable,@ValueType
    DST @StringSize,@StringAddress
    DSUB @SymbolSize,@SymbolsEnd
    DINC @SymbolsEnd
    MOVE 6,@Fac,RAM(@SymbolsEnd)
    DST @SymbolsEnd,@SymbolTable
    CLOG FLAG_PARAMETER,@BasicFlags
    BR CountsNext
    CLOG SCAN_SUBPROGRAM,@ScanFlags
    BR CountsNext
    DST @SymbolTable,RAM(OuterSymbols)

    CountsNext:
    DADD SYMBOL_VALUE,@SymbolsEnd
    CZ @RamTop
    BS ToCounts
    CEQ 1,@StringLength+1
    BR NotSimple
    DST @Count,@SymbolSize
    DST @RamEnd,RAM(@SymbolsEnd)
    CLOG SCAN_PARAMETER,@ScanFlags
    BR ClearValues
    BR RamPlaced

    NotSimple:
    CLOG SCAN_PARAMETER,@ScanFlags
    BR ClearValues
    CZ @StringLength
    BS RamPlaced
    DST @Count,@SymbolSize
    DST @CountsSize,@Count
    DADD @SymbolsEnd,@Count
    DST @RamEnd,RAM(@Count)

    RamPlaced:
    BR CheckFunction

    ToCounts:
    CLOG SCAN_PARAMETER,@ScanFlags
    BR ClearValues

    CheckFunction:
    CLOG SCAN_FUNCTION,@ScanFlags
    BS ArrayCounts
    DST @TextPlace,RAM(@SymbolsEnd)
    BR Entered

    ArrayCounts:
    CGT SUBSCRIPTS - 1,@DataStack
    BR ClearValues
    ST SUBSCRIPTS - 1,@DataStack

    NextCount:
    INC @DataStack
    CHE @CountsEnd,@DataStack
    BS ClearValues
    ST *DataStack,RAM(1(SymbolsEnd))
    INC @DataStack
    ST *DataStack,RAM(@SymbolsEnd)
    DDECT @SymbolSize
    DINCT @SymbolsEnd
    BR NextCount

    ClearValues:
    CZ @RamTop
    BS ClearVdp
    CLOG SCAN_STRING,@ScanFlags
    BR ClearVdp
    CEQ 1,@StringLength+1
    BR ClearArray
    DST 8,@SymbolSize
    BR ClearRam

    ClearArray:
    CZ @StringLength
    BS RamCleared
    DSUB SYMBOL_VALUE,@SymbolSize

    ClearRam:
    XML DO_SCREEN
    .byte SCREEN_CLEAR, RamEnd, SymbolSize
    DDEC @RamEnd

    RamCleared:
    BR Entered

    ClearVdp:
    DSUB 7,@SymbolSize
    CLR RAM(@SymbolsEnd)
    MOVE @SymbolSize,RAM(@SymbolsEnd),RAM(1(SymbolsEnd))

    Entered:
    ; The next symbol goes below this one.
    DST @SymbolTable,@SymbolsEnd
    DDEC @SymbolsEnd
    AND .lobyte(~(SCAN_FUNCTION | SCAN_STRING)),@ScanFlags
    CLOG SCAN_USE,@ScanFlags
    BS SkipLast
    CLOG SCAN_PARAMETER,@ScanFlags
    BR SkipLast
    DST @AfterName,@ProgramPointer

    SkipLast:
    XML GET_TOKEN
    RTN
.endproc

;; Reads the next token, which can't be the statement's end.
.proc GetNeededToken
    XML GET_TOKEN
    CALL CheckStatementEnd
    BS SkipToken::SyntaxError
    RTN
.endproc

;; Skips the characters of a string or a number.
.proc SkipText
    TextLength = $08
    TextLengthLow = $09

    XML GET_TOKEN
    CLR @TextLength
    ST @CurrentToken,@TextLengthLow
    DADD @TextLength,@ProgramPointer
    RTN
.endproc

.proc AfterSubprogram
    CALL ShowError
    .byte ERROR_AFTER_SUBPROGRAM
.endproc

.proc NameError
    CALL ShowError
    .byte ERROR_NAME_LENGTH
.endproc

.proc OptionError
    CALL ShowError
    .byte ERROR_OPTION_BASE
.endproc

.proc ImproperName
    CALL ShowError
    .byte ERROR_IMPROPER_NAME
.endproc

.proc MemoryFull
    CALL ShowError
    .byte ERROR_MEMORY_FULL
.endproc

.proc NextWithoutFor
    CALL ShowError
    .byte ERROR_NEXT
.endproc

.proc NestingError
    CALL ShowError
    .byte ERROR_NESTING
.endproc

.proc NotInSubprogram
    CALL ShowError
    .byte ERROR_NOT_IN_SUBPROGRAM
.endproc

.proc MissingSubEnd
    CALL ShowError
    .byte ERROR_SUBEND
.endproc

.proc BadArgument
    CALL ShowError
    .byte ERROR_ARGUMENT
.endproc

.proc BadValue
    CALL ShowError
    .byte ERROR_VALUE
.endproc

;; Takes from the value stack what an error leaves there: values, ON ERROR's entries, and the functions of DEF that were
;; being evaluated, with their parameters' symbols. GOSUBs, loops and the subprograms that run stay.
.proc UnwindStack
    EntryKind = $58

    DST @ValueStack,@Fac+8

    Next:
    DCH @ValueStackBase,@Fac+8
    BR Return
    ST RAM(2(Fac+8)),@EntryKind
    SUB TYPE_GOSUB,@EntryKind
    CH TYPE_SUBPROGRAM - TYPE_GOSUB,@EntryKind
    BR Kinds
    XML POP_VALUE
    BR UnwindStack

    Kinds:
    CASE @EntryKind
    BR OneEntry
    BR FourEntries
    BR DropFunction
    BR DropError
    BR TwoEntries

    DropError:
    CALL StatementBranches::ToDropStackEntry

    OneEntry:
    DSUB 8,@Fac+8
    BR Next

    FourEntries:
    DSUB 16,@Fac+8

    TwoEntries:
    DSUB 16,@Fac+8
    BR Next

    DropFunction:
    DCLR @StringAddress
    CALL StatementBranches::ToDropFunction
    BR OneEntry

    Return:
    RTN
.endproc

;; Reads a subscript of DIM from the program.
;; Out: Fac = the number, condition = set when it is too large
.proc ReadSubscript
    DCLR @Fac

    Next:
    XML GET_TOKEN
    SUB '0',@CurrentToken
    CHE 10,@CurrentToken
    BS End
    DMUL 10,@Fac
    DCZ @Fac
    BR TooLarge
    ST @CurrentToken,@Fac+1
    DADD @ValueType,@Fac
    CARRY
    BS TooLarge
    CGE 0,@Fac
    BR TooLarge
    BR Next

    End:
    ADD '0',@CurrentToken
    RTN

    TooLarge:
    CEQ @0,@0
    RTNC
.endproc

    .res 275, 0
    .dbyt $4A86               ; the CRC of the bytes before it: CCITT's polynomial, from $FFFF on

; The next GROM.
.org $8000

;; The statements and other routines here, for the other GROMs and by <ProgramServices>.
.proc FileBranches
    ToStatementDisplay:
    BR StatementDisplay

    ToStatementDelete:
    BR StatementDelete

    ToStatementPrint:
    BR StatementPrint

    ToStatementInput:
    BR StatementInput

    ToStatementOpen:
    BR StatementOpen

    ToStatementClose:
    BR StatementClose

    ToStatementRestore:
    BR StatementRestore

    ToStatementRead:
    BR ReadNext::StatementRead

    ToGetByte:
    BR GetDataByte::GetByte

    ToAll:
    BR CloseNext::All

    ToCommandSave:
    BR CommandSave

    ToLoadCommand:
    BR LoadCommand

    ToCommandList:
    BR CommandList

    ToEndRecord:
    BR EndRecord

    ToFunctionEof:
    BR FunctionEof

    ToStatementAccept:
    BR StatementAccept

    ToFindDataStatement:
    BR FindDataStatement

    ToFunctionRec:
    BR FunctionRec

    ToCheckEnd:
    BR CheckEnd

    ToLoadProgram:
    BR LoadProgram

    ToCommandMerge:
    BR CommandMerge

    ToCopyLine:
    BR CopyLine

    ToReadProgramAt:
    BR ReadProgramAt

    ToReadNumberAt:
    BR ReadNumberAt

    ToStatementLinput:
    BR StatementLinput
.endproc

;; OPEN: makes the file's block among the symbols, reads what is said of the file, and opens it.
.proc StatementOpen
    FileBlock = $04
    Given = $17

    CALL ReadFileNumber
    BS FileError
    CALL FindFile
    BS FileError
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COLON
    CALL MakeFileBlock
    DDEC @ProgramPointer

    NextToken:
    XML GET_TOKEN

    NextOption:
    CEQ TOKEN_COMMA,@CurrentToken
    BR BadOpen::EndOptions

    Option:
    XML GET_TOKEN
    CEQ TOKEN_DISPLAY,@CurrentToken
    BS OptionVariable::Display
    CEQ TOKEN_INPUT,@CurrentToken
    BS OptionVariable::Input

    ; The words from VARIABLE to PERMANENT.
    SUB TOKEN_VARIABLE,@CurrentToken
    CHE 9,@CurrentToken
    BS BadOpen
    CASE @CurrentToken
    BR OptionVariable
    BR Relative
    BR OptionVariable::Internal
    BR Sequential
    BR ReadOptionNumber::Output
    BR ReadOptionNumber::Mode
    BR ReadOptionNumber::Append
    BR OptionVariable::Length

    Permanent:
    CLOG 4,@Given
    BR BadOpen
    OR 4,@Given
    BR NextToken

    Relative:
    OR PAB_RELATIVE,RAM(FILE_FLAGS(FileBlock))

    Sequential:
    CLOG GIVEN_ORDER,@Given
    BR BadOpen
    OR GIVEN_ORDER,@Given
    XML GET_TOKEN
    CEQ TOKEN_COMMA,@CurrentToken
    BS Option
    CALL CheckEnd
    BS BadOpen::EndOptions

    RecordCount:
    CALL ReadOptionNumber
    DST @Fac,RAM(FILE_RECORD(FileBlock))
    BR NextOption
.endproc

;; Reads the number after an option of OPEN.
;; Out: Fac = the number
.proc ReadOptionNumber
    FileBlock = $04
    Given = $17

    XML PARSE_UP_TO
    .byte TOKEN_COMMA
    CALL TakeInteger
    BS BadOpen
    RTN

    Output:
    OR PAB_OUTPUT,RAM(FILE_FLAGS(FileBlock))

    Mode:
    CLOG GIVEN_MODE,@Given
    BR BadOpen
    OR GIVEN_MODE,@Given
    BR StatementOpen::NextToken

    Append:
    OR PAB_APPEND,RAM(FILE_FLAGS(FileBlock))
    BR Mode
.endproc

;; The options of OPEN that say how the records are: VARIABLE, INTERNAL and DISPLAY. INPUT is a mode.
.proc OptionVariable
    FileBlock = $04
    Given = $17

    OR PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))

    Length:
    XML GET_TOKEN
    CEQ TOKEN_COMMA,@CurrentToken
    BS LengthRead
    CALL CheckEnd
    BS LengthRead
    CALL ReadOptionNumber
    CZ @Fac
    BR BadOpen
    ST @Fac+1,RAM(FILE_LENGTH(FileBlock))

    LengthRead:
    CLOG GIVEN_LENGTH,@Given
    BR BadOpen
    OR GIVEN_LENGTH,@Given
    BR StatementOpen::NextOption

    Internal:
    OR PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))

    Display:
    CLOG GIVEN_TYPE,@Given
    BR BadOpen
    OR GIVEN_TYPE,@Given
    BR StatementOpen::NextToken

    Input:
    OR PAB_INPUT,RAM(FILE_FLAGS(FileBlock))
    BR ReadOptionNumber::Mode
.endproc

;; Takes the block of a file that couldn't be opened from the symbols.
.proc DropFileBlock
    RecordLength = $02
    RecordLengthLow = $03
    FileBlock = $04

    CLR @RecordLength
    ST RAM(FILE_USED(FileBlock)),@RecordLengthLow
    DADD @RecordLength,@SymbolsEnd
    RTN
.endproc

;; The end of OPEN: checks the options, and opens the file. It starts with the error for options that can't be.
;; Entry: SyntaxError = shows a syntax error; EndOptions = after the last option
.proc BadOpen
    RecordLength = $02
    RecordLengthLow = $03
    FileBlock = $04
    LastFile = $0A
    Given = $17

    CALL DropFileBlock

    SyntaxError:
    CALL EditorBranches::ToShowError
    .byte ERROR_SYNTAX

    EndOptions:
    CALL CheckEnd
    BR BadOpen

    ; A relative file can't have records of different lengths.
    CLOG PAB_RELATIVE,RAM(FILE_FLAGS(FileBlock))
    BS NotRelative
    CLOG PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))
    BS RelativeFixed

    BadLength:
    CALL DropFileBlock
    BR FileError

    RelativeFixed:
    BR OpenIt

    NotRelative:
    CLOG GIVEN_LENGTH,@Given
    BR OpenIt
    OR PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))

    OpenIt:
    CALL TryFileOperation
    BR OpenError

    ; The device can choose the length of the records.
    DCLR RAM(FILE_RECORD(FileBlock))
    CZ RAM(FILE_LENGTH(FileBlock))
    BS BadLength

    LengthKnown:
    ST RAM(FILE_LENGTH(FileBlock)),@RecordLengthLow
    CLR @RecordLength
    CLR RAM(FILE_USED(FileBlock))
    DST @RecordLength,@Fac

    ; The file goes at the end of the list of the files.
    DCZ @FirstFile
    BR AfterOthers
    DST @FileBlock,@FirstFile
    BR Linked

    AfterOthers:
    DST @FirstFile,@LastFile

    NextFile:
    DCZ RAM(@LastFile)
    BS LastFound
    DST RAM(@LastFile),@LastFile
    BR NextFile

    LastFound:
    DST @FileBlock,RAM(@LastFile)

    Linked:
    ; The record's buffer goes below the block.
    DST @FileBlock,RAM(FILE_BUFFER(FileBlock))
    XML MAKE_ROOM
    BS FileMemoryFull
    DSUB @RecordLength,@SymbolsEnd
    DSUB @RecordLength,RAM(FILE_BUFFER(FileBlock))
    XML CONTINUE_BASIC
.endproc

;; DELETE: deletes a file by its name.
.proc StatementDelete
    RecordLength = $02
    RecordLengthLow = $03
    FileBlock = $04
    FileNumber = $17

    CLR @FileNumber
    CALL MakeFileBlock
    CALL CheckEnd
    BR BadOpen
    CLR @RecordLength
    ST RAM(FILE_USED(FileBlock)),@RecordLengthLow
    DADD @RecordLength,@SymbolsEnd
    CALL DoFileOperation
    .byte PAB_DELETE
    XML CONTINUE_BASIC
.endproc

;; CLOSE, and with DELETE deletes the file as well.
.proc StatementClose
    FileBlock = $04

    CALL ReadFileNumber
    BS FileError
    CALL FindFile
    BR FileError
    CALL FinishRecord
    ST PAB_CLOSE,RAM(FILE_OPERATION(FileBlock))
    CEQ TOKEN_COLON,@CurrentToken
    BR CloseIt
    XML GET_TOKEN
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_DELETE
    ST PAB_DELETE,RAM(FILE_OPERATION(FileBlock))

    CloseIt:
    CALL CheckEnd
    BR BadOpen::SyntaxError
    CALL TryFileOperation
    BR Failed
    CALL RemoveFile
    XML CONTINUE_BASIC

    Failed:
    ; The file is closed for the program, and then the error is told.
    DST RAM(FILE_OPERATION(FileBlock)),@Arg
    CALL RemoveFile
    DST @SymbolsEnd,@FileBlock
    DSUB 6,@FileBlock
    DST @Arg,RAM(FILE_OPERATION(FileBlock))
    BR OpenError::IoError2
.endproc

;; Closes all the files, the last one of the list first. It starts with going on to the next file.
.proc CloseNext
    FileBlock = $04

    DST RAM(@FileBlock),@FileBlock

    One:
    DCZ RAM(@FileBlock)
    BR CloseNext
    CALL FinishRecord

    Finished:
    ST PAB_CLOSE,RAM(FILE_OPERATION(FileBlock))
    CALL TryFileOperation
    CALL RemoveFile

    All:
    DST @FirstFile,@FileBlock
    DCZ @FirstFile
    BR One
    RTN
.endproc

;; RESTORE: goes back to a file's start or record, or to the first DATA or those of a line.
.proc StatementRestore
    FileBlock = $04
    ReadWord = $58

    DCLR @Fac
    CEQ TOKEN_FILE,@CurrentToken
    BR Data
    CALL ReadFileNumber
    DCZ @Fac
    BS FindLine
    CALL FindFile
    BR FileError
    CALL FinishRecord
    DCLR RAM(FILE_RECORD(FileBlock))
    CALL ReadRecordNumber
    CALL DoFileOperation
    .byte PAB_RESTORE
    XML CONTINUE_BASIC

    Data:
    CALL CheckEnd
    BS FindLine
    CALL StatementBranches::ToReadLineToken

    FindLine:
    DCEQ @LastLine,@FirstLine
    BR HasProgram
    CALL EditorBranches::ToShowWarning
    .byte ERROR_NO_PROGRAM
    B CommandBranches::ToRestart

    HasProgram:
    DST @LastLine,@DataLine
    DSUB 3,@DataLine

    NextLine:
    CALL ReadNumberAt
    .byte DataLine

    ; The line itself, or the first one after it.
    DCH @ReadWord,@Fac
    BR Found
    DCEQ @FirstLine,@DataLine
    BS DataError
    DSUB 4,@DataLine

    CheckLine:
    BR NextLine

    Found:
    DADD 3,@DataLine
    CALL StatementBranches::ToFindDataLine
    XML CONTINUE_BASIC
.endproc

;; DISPLAY: on the screen as PRINT, or at a place of its own with AT.
.proc StatementDisplay
    Options = $04

    CALL ReadScreenOptions
    BS EndUsing::AfterItems
    CZ @Options
    BS PrintItems
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COLON
    BR PrintItems
.endproc

;; PRINT, on the screen or to a file.
.proc StatementPrint
    FileBlock = $04

    CALL StartScreen
    CEQ TOKEN_FILE,@CurrentToken
    BR PrintItems
    CALL ReadFileNumber
    DCZ @Fac
    BS OnScreen
    CALL FindFile
    BR FileError

    ; A file that is only read can't be written.
    CLOG PAB_INPUT,RAM(FILE_FLAGS(FileBlock))
    BS CanWrite
    CLOG PAB_OUTPUT,RAM(FILE_FLAGS(FileBlock))
    BS FileError

    CanWrite:
    ; What is left of a record that INPUT has read is dropped.
    CEQ PAB_READ,RAM(FILE_OPERATION(FileBlock))
    BR Writes
    CLR RAM(FILE_USED(FileBlock))

    Writes:
    ST PAB_WRITE,RAM(FILE_OPERATION(FileBlock))
    CALL StartRecord
    CALL CheckEnd
    BS EndUsing::AfterItems
    CALL ReadRecordNumber
    BS WithRecord

    OnScreen:
    CALL CheckEnd
    BS EndUsing::AfterItems
    CEQ TOKEN_COMMA,@CurrentToken
    BR NeedsColon
    XML GET_TOKEN

    WithRecord:
    CZ @FileBlock
    BS PrintUsing
    CLOG PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))
    BR FileError
    BR PrintUsing

    NeedsColon:
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COLON
    BR PrintItems::NextItem
.endproc

;; Prints the items of PRINT and DISPLAY.
.proc PrintItems
    Column = $06
    Width = $07
    PutPlace = $08
    OutputOffset = $17
    TextPlace = $55
    TextLength = $56

    CEQ TOKEN_USING,@CurrentToken
    BS PrintUsing

    NextItem:
    CALL GoToSeparator
    CEQ TOKEN_TAB,@CurrentToken
    BS PrintTab
    XML PARSE_UP_TO
    .byte TOKEN_COLON
    CALL CheckInternal
    BS ForPeople

    ; An internal file has each item with its length before it, and a number as its eight bytes.
    CEQ TYPE_STRING,@ValueType
    BS IsText
    ST 8,@TextLength
    MOVE 8,@Fac,@Arg
    ST Arg,@TextPlace
    CALL MakeTextString

    IsText:
    ST @Width,@Arg
    SUB @Column,@Arg
    INC @Arg
    CHE @Arg,@StringLength+1
    BS FileError
    ST @StringLength+1,RAM(@PutPlace)
    DINC @PutPlace
    INC @Column
    BR PutText

    ForPeople:
    CEQ TYPE_STRING,@ValueType
    BR Number

    PutText:
    CALL PutString
    BR AfterItem

    Number:
    CLR @TextPlace
    XML NUMBER_TO_STRING
    CALL MakeTextString
    CALL PutString
    CHE @Column,@Width

    ; A number has a space after it, when the row has room.
    BR AfterItem
    ST ' ',RAM(@PutPlace)
    ADD @OutputOffset,RAM(@PutPlace)
    DINC @PutPlace
    INC @Column

    AfterItem:
    CALL GoToSeparator
    BR BadOpen::SyntaxError
.endproc

;; TAB: goes to a column.
.proc PrintTab
    Zone = $02
    NextColumn = $03
    Column = $06
    Width = $07

    CALL CheckInternal
    BR FileError
    XML GET_TOKEN
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR BadOpen::SyntaxError
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL ReadPositive
    ST @Width,@ValueType
    CALL TakeColumn
    CH @Fac+1,@Column
    BR SameRow
    CALL EndRecord
    BS PrintItems::AfterItem

    SameRow:
    CEQ @Fac+1,@Column
    BS PrintItems::AfterItem
    ST @Fac+1,@NextColumn
    XML DO_SCREEN
    .byte SCREEN_BLANKS
    BR PrintItems::AfterItem

    ToZone:
    ; A comma goes to the next column of the zones.
    ST @Column,@NextColumn
    DEC @NextColumn
    CLR @Zone
    DIV 14,@Zone
    INC @Zone
    MUL 14,@Zone
    CH @NextColumn,@Width
    BR NewRow
    INC @NextColumn
    XML DO_SCREEN
    .byte SCREEN_BLANKS
    BR NextItem

    NewRow:
    CALL EndRecord

    NextItem:
    XML GET_TOKEN
    CALL CheckEnd
    BR PrintItems::NextItem
.endproc

;; Ends PRINT, with a new row or, after a separator, without one.
.proc EndUsing
    Options = $04
    FileBlock = $04
    Column = $06
    PutPlaceLow = $09
    OutputOffset = $17

    CZ @OutputOffset
    BS KeepColumn
    CLOG SCREEN_SIZE,@Options
    BS KeepColumn
    CALL EndRecord
    ST @PutPlaceLow,@Column
    SUB $E1,@Column
    BR KeepColumn

    AfterItems:
    CZ @OutputOffset
    BS EndRow
    CLOG SCREEN_AT,@Options
    BR EndRow
    AND .lobyte(~(SCREEN_SIZE | $10)),@Options

    EndRow:
    CALL EndRecord

    KeepColumn:
    CZ @OutputOffset
    BR OnScreen
    DEC @Column
    ST @Column,RAM(FILE_USED(FileBlock))
    XML CONTINUE_BASIC

    OnScreen:
    CLOG SCREEN_AT,@Options
    BR Beep
    ST @Column,@ScreenColumn
    INCT @ScreenColumn

    Beep:
    CLOG SCREEN_BEEP,@Options
    BS Return
    CALL AcceptTone

    Return:
    XML CONTINUE_BASIC
.endproc

;; Checks if the items go to an internal file.
;; Out: condition = set when they don't
.proc CheckInternal
    FileBlock = $04
    OutputOffset = $17

    CZ @OutputOffset
    BR FindFile::ReturnSet
    CLOG PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))
    RTNC
.endproc

;; USING: puts the values in the places of an image, from a string or from an IMAGE's line.
.proc PrintUsing
    FillCharacter = $00
    NextColumn = $03
    FieldEnd = $0E
    ImagePlace = $14
    ImagePlaceLow = $15
    FieldSize = $54
    FormatBits = $55
    CopyCount = $56
    PlacesAfter = $57
    ReadWord = $58
    CharactersLeft = $5E

    XML DO_TASK
    .byte TASK_SKIP, TOKEN_USING

    ; USING with a line's number: the line has to be an IMAGE.
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR StringImage
    XML GET_TOKEN
    ST @CurrentToken,@Fac
    XML GET_TOKEN
    ST @CurrentToken,@Fac+1
    XML GET_TOKEN
    DST @LinePointer,@ValueType
    XML DO_TASK
    .byte TASK_FIND_LINE
    DEX @LinePointer,@ValueType
    BR ImageError
    DINCT @ValueType
    DST @DataPointer,@Fac+8
    CALL ReadProgramAt
    .byte ValueType
    DST @ReadWord,@DataPointer
    ST TOKEN_IMAGE,@ValueType
    CALL FindDataStatement::FindStatement
    BS ImageError
    CALL GetDataByte
    CALL ReadStringItem
    DST @StringLength,@StringSize
    DST @Fac+8,@DataPointer
    CALL MakeString
    DCZ @StringLength
    BS ImageCopied
    CZ @RamTop
    BR ImageInRam
    MOVE @StringLength,RAM(@StringSource),RAM(@NewString)
    BR ImageCopied

    ImageInRam:
    DST @StringLength,@CopyCount
    DST @StringSource,@FieldSize
    DST @NewString,@ReadWord
    XML RAM_TO_VDP

    ImageCopied:
    BR HasImage

    StringImage:
    XML PARSE_UP_TO
    .byte TOKEN_COLON
    CEQ TYPE_STRING,@ValueType
    BR ImageError

    HasImage:
    ; Without values the image alone is printed.
    CEQ TOKEN_COLON,@CurrentToken
    BS WithValues
    CALL CheckEnd
    BR BadOpen::SyntaxError
    CZ @StringLength+1
    BS EndUsing::AfterItems
    BR KeepImage

    WithValues:
    CZ @StringLength+1
    BS ImageError

    ; With values it needs a place for one.
    DST @StringAddress,@Arg
    ST @StringLength+1,@CharactersLeft

    FindField:
    CEQ '#',RAM(@Arg)
    BS FieldFound
    DINC @Arg
    DEC @CharactersLeft

    MoreImage:
    BR FindField

    ImageError:
    BR FileImageError

    FieldFound:
    ST TOKEN_COMMA,@CurrentToken

    KeepImage:
    ; The image is copied, with 0 at its end.
    XML PUSH_VALUE
    DST @StringLength,@StringSize
    INC @StringSize+1
    CARRY
    BS ImageError
    XML GET_STRING_SPACE
    DST @NewString,@ImagePlace
    DADD @StringLength,@NewString
    CLR RAM(@NewString)

    NextRow:
    DST RAM(4(ValueStack)),@StringAddress
    MOVE @StringLength,RAM(@StringAddress),RAM(@ImagePlace)
    DST @ImagePlace,@StringAddress
    DST TEMPORARY_STRING,@Fac
    DINC @StringLength
    XML PUSH_VALUE
    DST RAM(4(ValueStack)),@ImagePlace

    ToField:
    ; The next place, or the image's end and then the image again on another row.
    CEQ '#',RAM(@ImagePlace)
    BS AtField
    CZ RAM(@ImagePlace)
    BS ImageEnd
    DINC @ImagePlace

    Look:
    BR ToField

    ImageEnd:
    CEQ TOKEN_COMMA,@CurrentToken
    BR LastItem
    XML POP_VALUE
    ST @StringLength+1,@StringSize
    DEC @StringSize
    ST 1,@NextColumn
    CALL PutString::PutPart
    CALL EndRecord
    DST @StringAddress,@ImagePlace
    XML POP_VALUE
    XML PUSH_VALUE
    DSUB @StringLength,@ImagePlace
    BR NextRow

    AtField:
    ; A sign or a point before the # belongs to the place.
    DCEQ RAM(4(ValueStack)),@ImagePlace
    BS FieldStart
    DDEC @ImagePlace
    CEQ '.',RAM(@ImagePlace)
    BR CheckSign
    DCEQ RAM(4(ValueStack)),@ImagePlace
    BS FieldStart
    DDEC @ImagePlace

    CheckSign:
    CEQ '-',RAM(@ImagePlace)
    BS FieldStart
    CEQ '+',RAM(@ImagePlace)
    BS FieldStart
    DINC @ImagePlace

    FieldStart:
    CEQ TOKEN_COMMA,@CurrentToken
    BR LastItem
    XML GET_TOKEN
    DSUB RAM(4(ValueStack)),@ImagePlace
    XML PARSE_UP_TO
    .byte TOKEN_SEMICOLON
    DADD RAM(4(ValueStack)),@ImagePlace

    ; The digits before and after the point, and a place for the power of ten.
    DCLR @Fac+8
    DCLR @FormatBits
    CLR @PlacesAfter
    DST @ImagePlace,@FieldEnd
    CEQ '.',RAM(@ImagePlace)
    BS NoWhole
    CEQ '#',RAM(@ImagePlace)
    BS CountWhole
    CEQ '-',RAM(@ImagePlace)
    BR CheckPlus
    OR FORMAT_SIGN,@FormatBits

    CheckPlus:
    CEQ '+',RAM(@ImagePlace)
    BR CountWhole
    OR FORMAT_SIGN,@FormatBits
    OR FORMAT_PLUS,@FormatBits

    CountWhole:
    CALL CountField
    ST @Fac+9,@CopyCount
    CEQ '.',RAM(@FieldEnd)
    BR CheckPower

    NoWhole:
    CLR @Fac+9
    CALL CountField
    ST @Fac+9,@PlacesAfter
    ADD @CopyCount,@Fac+9
    DEC @Fac+9

    CheckPower:
    DCEQ '^' * $100 | '^',RAM(@FieldEnd)
    BR Counted
    DINCT @FieldEnd
    DCEQ '^' * $100 | '^',RAM(@FieldEnd)
    BR NoPower
    DINCT @FieldEnd
    OR FORMAT_EXPONENT,@FormatBits
    CEQ '^',RAM(@FieldEnd)
    BR Counted
    DINC @FieldEnd
    OR FORMAT_LONG_EXPONENT,@FormatBits
    BR Counted

    NoPower:
    DDECT @FieldEnd

    Counted:
    ; A number, which the ROM writes in the place.
    CHE LAST_NUMBER + 1,@ValueType
    BS PutString
    CLOG FORMAT_SIGN,@FormatBits
    BS CheckDigits
    DEC @Fac+9

    CheckDigits:
    CLOG FORMAT_EXPONENT,@FormatBits
    BS NoExponent
    CGT 10,@Fac+9
    BS FileImageError
    BR Format

    NoExponent:
    CGT 14,@Fac+9
    BS FileImageError

    Format:
    OR FORMAT_FIXED,@FormatBits
    XML NUMBER_TO_STRING
    ST @FormatBits,@PlacesAfter
    CLR @FormatBits
    MOVE @FormatBits,*PlacesAfter,RAM(@ImagePlace)
    DST @FieldEnd,@ImagePlace
    BR ToField

    PutString:
    ; A string goes from the left of the place, with spaces after it, and one that is too long is all *.
    DST @FieldEnd,@FieldSize
    DSUB @ImagePlace,@FieldSize
    CH @FormatBits,@StringLength+1
    BR Fits
    ST '*',@FillCharacter

    NextStar:
    ST @FillCharacter,RAM(@ImagePlace)
    DINC @ImagePlace

    CheckField:
    DCEQ @FieldEnd,@ImagePlace
    BR NextStar
    BR ToField

    Fits:
    DCZ @StringLength
    BS PadField
    MOVE @StringLength,RAM(@StringAddress),RAM(@ImagePlace)
    DADD @StringLength,@ImagePlace

    PadField:
    ST ' ',@FillCharacter
    BR CheckField

    LastItem:
    XML POP_VALUE
    ST @ImagePlaceLow,@StringSize
    SUB @StringAddress+1,@StringSize
    BS ItemsPut
    ST 1,@NextColumn
    CALL PutString::PutPart

    ItemsPut:
    XML POP_VALUE
    CALL CheckEnd
    BS EndUsing::AfterItems
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_SEMICOLON
    CALL CheckEnd
    BS EndUsing
    BR BadOpen::SyntaxError
.endproc

;; Counts the # from a place in an image.
;; Out: $53 = more by the character at the start and each # after it, $0E = the place after them
.proc CountField
    FieldEnd = $0E

    INC @Fac+9
    DINC @FieldEnd
    CEQ '#',RAM(@FieldEnd)
    BS CountField
    RTN
.endproc

;; INPUT, from the keyboard or from a file.
.proc StatementInput
    FileBlock = $04

    CALL StartScreen
    CEQ TOKEN_FILE,@CurrentToken
    BR InputTyped
    CALL ReadFileNumber
    DCZ @Fac
    BR FromFile

    ; INPUT #0 is INPUT from the keyboard without a prompt.
    DST @ProgramPointer,RAM(StatementPlace)
    DINC RAM(StatementPlace)
    CALL ShowPrompt::QuestionMark
    BR InputTyped::NoPrompt

    FromFile:
    CALL StartFileInput
    CLOG PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))
    BS InputText

    ; An internal file has each item with its length before it.
    CZ RAM(FILE_USED(FileBlock))
    BR InRecord

    ReadRecord:
    CALL DoFileOperation::Do

    InRecord:
    ST RAM(FILE_USED(FileBlock)),@InputEnd+1
    CLR @InputEnd
    DST RAM(FILE_BUFFER(FileBlock)),@StringSource
    DADD @InputEnd,@StringSource

    NextVariable:
    CALL ReadVariable
    XML PUSH_VALUE
    DCLR @StringSize
    CHE RAM(FILE_COUNT(FileBlock)),@InputEnd+1
    BS HasLength
    ST RAM(@StringSource),@StringSize+1
    DINC @StringSource
    INC @InputEnd+1

    HasLength:
    CEQ TYPE_STRING,@ValueType
    BR IsNumber
    DST @StringSize,@StringLength
    CALL MakeItemString
    BR ItemTaken

    IsNumber:
    CEQ 8,@StringSize+1
    BR FileError

    ; A number has eight bytes, and each has to be right.
    MOVE @StringSize,RAM(@StringSource),@Fac
    DCZ @Fac
    BS Zero
    ST Fac + 7,@Arg

    CheckDigit:
    CH 99,*Arg
    BS FileError
    DEC @Arg
    CEQ Fac + 1,@Arg

    MoreDigits:
    BR CheckDigit
    DST @Fac,@Arg
    DABS @Arg
    DEC @Arg+1
    CH 98,@Arg+1
    BS FileError
    BR ItemTaken

    Zero:
    DCLR @ValueType

    ItemTaken:
    DADD @StringSize,@StringSource
    ADD @StringSize+1,@InputEnd+1
    XML ASSIGN_VALUE

    ; A comma at the end keeps the rest of the record for the next INPUT.
    CLR RAM(FILE_USED(FileBlock))
    CEQ TOKEN_COMMA,@CurrentToken
    BR Return
    XML GET_TOKEN
    CALL CheckEnd
    BS KeepRest
    CHE RAM(FILE_COUNT(FileBlock)),@InputEnd+1
    BS ReadRecord
    BR NextVariable

    KeepRest:
    CHE RAM(FILE_COUNT(FileBlock)),@InputEnd+1
    BS Return
    ST @InputEnd+1,RAM(FILE_USED(FileBlock))

    Return:
    XML CONTINUE_BASIC
.endproc

;; Reads the items of INPUT from a file that people can read as well.
.proc InputText
    FileBlock = $04
    ItemsRead = $07
    TokenPlace = $0A
    VariableCount = $10
    ItemCount = $11
    SavedTokenPlace = $14

    CALL PushVariables
    DST @TokenPlace,@SavedTokenPlace
    DST CrunchBuffer,@TokenPlace
    CLR @ItemsRead
    ST PAB_READ,RAM(FILE_OPERATION(FileBlock))
    CZ RAM(FILE_USED(FileBlock))
    BR Crunch
    BR ReadRecord

    AndNext:
    ST TOKEN_COMMA,RAM(-1(TokenPlace))

    ReadRecord:
    CALL DoFileOperation::Do
    CLR RAM(FILE_USED(FileBlock))
    CALL FindRecordPlace
    ST RAM(FILE_COUNT(FileBlock)),@InputEnd

    AddOffset:
    ; The characters get the screen's offset, as those of a typed line.
    CZ @InputEnd
    BS Crunch
    ADD SCREEN_OFFSET,RAM(@ScreenPlace)
    DINC @ScreenPlace
    DEC @InputEnd

    MoreOffset:
    BR AddOffset

    Crunch:
    CALL FindRecordPlace
    ST RAM(FILE_COUNT(FileBlock)),@InputEnd+1
    CLR @InputEnd
    DADD RAM(FILE_BUFFER(FileBlock)),@InputEnd
    DDEC @InputEnd

    ; The record becomes items as those of DATA. When there are too few, another record is read.
    CLR @ItemCount
    XML CRUNCH
    .byte CRUNCH_ITEMS
    DCZ @BasicError
    BR FileInputError
    INC @ItemCount
    ADD @ItemCount,@ItemsRead
    CHE @VariableCount,@ItemsRead

    MoreRecords:
    BR AndNext
    DDECT @ProgramPointer
    XML GET_TOKEN
    CALL FindRecordPlace
    CLR RAM(FILE_USED(FileBlock))

    ; With a comma at the end, the items that aren't used stay for the next INPUT.
    CEQ TOKEN_COMMA,@CurrentToken
    BR AllThere
    CEQ @VariableCount,@ItemsRead
    BS AllThere
    SUB @VariableCount,@ItemsRead
    SUB @ItemsRead,@ItemCount

    SkipItem:
    CEQ '"' + SCREEN_OFFSET,RAM(@ScreenPlace)
    BR ToComma

    SkipQuoted:
    DINC @ScreenPlace
    CEQ '"' + SCREEN_OFFSET,RAM(@ScreenPlace)

    MoreQuoted:
    BR SkipQuoted
    DINC @ScreenPlace
    BR SkipItem

    ToComma:
    DINC @ScreenPlace
    CEQ ',' + SCREEN_OFFSET,RAM(-1(ScreenPlace))

    MoreItem:
    BR ToComma
    DEC @ItemCount

    MoreItems:
    BR SkipItem
    DSUB RAM(FILE_BUFFER(FileBlock)),@ScreenPlace
    ST @ScreenPlace+1,RAM(FILE_USED(FileBlock))

    AllThere:
    ST @VariableCount,@ItemCount
    DST @SavedTokenPlace,@TokenPlace
    BR StoreItems
.endproc

;; Reads INPUT's items from the keyboard, again until they are right.
.proc InputTyped
    OutputColumns = $06
    TokenPlace = $0A
    VariableCount = $10
    ItemCount = $11
    SavedTokenPlace = $14

    CALL StartScreen
    DST @ProgramPointer,RAM(StatementPlace)
    DST @OutputColumns,RAM(OldEnd)

    Again:
    CALL ShowPrompt

    NoPrompt:
    CALL PushVariables
    CALL ReadTypedLine
    CLR @ItemCount
    XML CRUNCH
    .byte CRUNCH_ITEMS
    DST @SavedTokenPlace,@TokenPlace
    DCZ @BasicError
    BR StoreItems::BadTyped
    XML SCROLL_SCREEN
    ST 3,@ScreenColumn
    INC @ItemCount
    CEQ @ItemCount,@VariableCount
    BR StoreItems::BadTyped
.endproc

;; Checks that the items fit the variables, and stores them.
.proc StoreItems
    ItemToken = $01
    StackEntry = $02
    OutputColumns = $06
    Symbol = $06
    TokenPlace = $0A
    StackBefore = $0E
    ItemCount = $11
    SavedDataPointer = $14
    OutputOffset = $17

    DST @DataPointer,@SavedDataPointer
    DST CrunchBuffer,@DataPointer
    DST @StackBefore,@StackEntry

    NextCheck:
    DADD 8,@StackEntry
    DST RAM(@StackEntry),@Symbol
    CALL GetDataByte::GetItemByte
    CLOG SYMBOL_STRING,RAM(@Symbol)
    BR CheckString
    CALL ReadNumberItem
    BR Bad
    CZ @OutputOffset
    BS CheckSeparator
    CZ RAM(ItemOverflow)
    BS CheckSeparator
    DST @SavedDataPointer,@DataPointer
    BR AskAgain

    Bad:
    ; An error in a file's data stops the program, and what is typed can be typed again.
    CZ @OutputOffset
    BS FileInputError
    DST @SavedDataPointer,@DataPointer

    BadTyped:
    CALL EditorBranches::ToShowWarning
    .byte ERROR_INPUT_WARNING

    AskAgain:
    CALL StartPrompt::NextLine
    DST RAM(StatementPlace),@ProgramPointer
    DST RAM(OldEnd),@OutputColumns
    DST @StackBefore,@ValueStack
    BR InputTyped::Again

    CheckString:
    CALL ReadStringItem
    BS Bad

    CheckSeparator:
    CALL GetDataByte::GetItemByte
    CEQ TOKEN_COMMA,@ItemToken
    BS Good
    DEC @ItemCount
    BR Bad
    CZ @ItemToken
    BR Bad
    BR AllGood

    Good:
    DEC @ItemCount

    MoreCheck:
    BR NextCheck

    AllGood:
    ; Everything is right, and the variables are found again, because a subscript can depend on an item before.
    DST CrunchBuffer,@DataPointer
    DST @TokenPlace,@ProgramPointer
    DDEC @ProgramPointer
    DST @StackBefore,@ValueStack

    NextStore:
    XML GET_TOKEN
    CALL CheckEnd
    BS Done
    CALL ReadVariable
    XML PUSH_VALUE
    CALL GetDataByte::GetItemByte
    CEQ TYPE_STRING,@ValueType
    BS StoreString
    CALL ReadNumberItem
    BS Assign

    StoreString:
    CALL ReadStringItem
    DST @StringLength,@StringSize
    CALL MakeItemString

    Assign:
    XML ASSIGN_VALUE
    CALL GetDataByte::GetItemByte
    CALL CheckEnd

    MoreStore:
    BR NextStore

    Done:
    DST @SavedDataPointer,@DataPointer
    XML CONTINUE_BASIC
.endproc

;; Finds the place in a file's record.
;; Out: ScreenPlace = its address
.proc FindRecordPlace
    FileBlock = $04

    ST RAM(FILE_USED(FileBlock)),@ScreenPlace+1
    CLR @ScreenPlace
    DADD RAM(FILE_BUFFER(FileBlock)),@ScreenPlace
    RTN
.endproc

;; Scrolls when there is no room for a prompt on the row.
.proc StartPrompt
    PutPlace = $08

    DCH InputRow+29,@PutPlace
    BR Return

    NextLine:
    XML SCROLL_SCREEN
    DST InputRow+2,@PutPlace

    Return:
    RTN
.endproc

;; LINPUT: reads a whole line into a string.
.proc StatementLinput
    Character = $00
    FileBlock = $04
    TokenPlace = $0A
    StackBefore = $0E
    OutputOffset = $17
    RecordUsed = $67

    CALL StartScreen
    CEQ TOKEN_FILE,@CurrentToken
    BR Typed
    CALL ReadFileNumber
    DCZ @Fac
    BS HasSource
    CALL StartFileInput
    CLOG PAB_INTERNAL,RAM(FILE_FLAGS(FileBlock))
    BR FileError
    BR HasSource

    Typed:
    CALL ShowPrompt

    HasSource:
    DST @ValueStack,@StackBefore
    CALL ReadVariable
    CEQ TYPE_STRING,@ValueType
    BR FileImproperName
    XML PUSH_VALUE
    CZ @OutputOffset
    BR FromKeyboard
    CZ RAM(FILE_USED(FileBlock))
    BR OffsetOut
    CALL DoFileOperation::Do
    BR TakeRecord

    OffsetOut:
    ST RAM(FILE_COUNT(FileBlock)),@StringSize
    DST RAM(FILE_BUFFER(FileBlock)),@StringSource

    NextOffset:
    CZ @StringSize
    BS TakeRecord
    SUB SCREEN_OFFSET,RAM(@StringSource)
    DINC @StringSource
    DEC @StringSize

    MoreOffset:
    BR NextOffset

    TakeRecord:
    CLR @StringSource
    ST RAM(FILE_USED(FileBlock)),@RecordUsed
    CLR @StringSize
    ST RAM(FILE_COUNT(FileBlock)),@StringSize+1
    DSUB @StringSource,@StringSize
    DADD RAM(FILE_BUFFER(FileBlock)),@StringSource
    CLR RAM(FILE_USED(FileBlock))
    BR Store

    FromKeyboard:
    CALL ReadTypedLine
    DCLR @StringSize
    DST @TokenPlace,@StringSource
    CEQ BLANK,RAM(@InputEnd)
    BR NextCharacter
    DDEC @InputEnd

    NextCharacter:
    DCGT @InputEnd,@ScreenPlace
    BS LineTaken
    ST RAM(@ScreenPlace),@Character
    CEQ EDGE,@Character
    BS SkipIt
    SUB SCREEN_OFFSET,@Character
    ST @Character,RAM(@TokenPlace)
    DINC @StringSize
    DINC @TokenPlace

    SkipIt:
    DINC @ScreenPlace

    MoreCharacters:
    BR NextCharacter

    LineTaken:
    XML SCROLL_SCREEN
    ST 3,@ScreenColumn

    Store:
    CALL MakeItemString
    XML ASSIGN_VALUE
    XML CONTINUE_BASIC
.endproc

;; Gets a file ready for INPUT and LINPUT.
.proc StartFileInput
    FileBlock = $04
    OutputOffset = $17

    CALL FindFile
    BR FileError
    CLOG PAB_OUTPUT,RAM(FILE_FLAGS(FileBlock))
    BR FileError
    CALL FinishRecord
    ST PAB_READ,RAM(FILE_OPERATION(FileBlock))
    CALL ReadRecordNumber
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COLON
    CLR @OutputOffset
    RTN
.endproc

;; Shows the prompt of INPUT and LINPUT, a string or "? ".
.proc ShowPrompt
    PutPlace = $08
    PromptStart = $0A

    ; A colon in the statement is the prompt's end.
    DST @ProgramPointer,@PromptStart
    DDEC @PromptStart

    FindColon:
    CALL SkipProgramToken
    BS NoPrompt
    CEQ TOKEN_COLON,@CurrentToken

    MorePrompt:
    BR FindColon
    DST @PromptStart,@ProgramPointer
    XML GET_TOKEN
    XML PARSE_UP_TO
    .byte TOKEN_COLON
    CEQ TYPE_STRING,@ValueType
    BR StringNumberError
    CALL PutString
    BR SkipColon

    NoPrompt:
    DST @PromptStart,@ProgramPointer
    ST TOKEN_COLON,@CurrentToken

    QuestionMark:
    CALL StartPrompt
    ST '?' + SCREEN_OFFSET,RAM(@PutPlace)
    DINCT @PutPlace

    SkipColon:
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COLON
    RTN
.endproc

;; Reads a line for INPUT and LINPUT.
;; Out: ScreenPlace = its first character, InputEnd = its end
.proc ReadTypedLine
    PutPlace = $08
    TokenPlace = $0A
    StackBefore = $0E
    SavedTokenPlace = $14

    CALL StartPrompt
    DST @PutPlace,@ScreenPlace

    Blanks:
    ST BLANK,RAM(@PutPlace)
    DINC @PutPlace
    DCHE InputRowEnd,@PutPlace

    MoreBlanks:
    BR Blanks
    DST EDGE * $100 | EDGE,RAM(InputRowEnd)

    ; A tone says that a line can be typed, unless a sound still plays.
    CZ @SoundTimer
    BR Read
    CALL AcceptTone

    Read:
    DEX @StackBefore,@ValueStack
    CALL EditorBranches::ToReadScreenLine
    DEX @StackBefore,@ValueStack
    DST @TokenPlace,@SavedTokenPlace
    DST CrunchBuffer,@TokenPlace
    RTN
.endproc

;; ACCEPT: reads one value from the keyboard, at a place of its own and with a check of the characters.
.proc StatementAccept
    Options = $04
    SizeOption = $05
    Width = $07
    PutPlace = $08
    PutPlaceLow = $09
    StackBefore = $0E
    LastPlace = $5E
    AnyKey = $63

    CLR RAM(AcceptsAgain)
    CALL ReadScreenOptions
    BS BadOpen::SyntaxError
    ST $FF,@AnyKey
    CEQ TOKEN_VALIDATE,@CurrentToken
    BR HasChecks

    ; VALIDATE: a bit for each of DIGIT, NUMERIC and UALPHA, and strings of characters, which are joined.
    XML GET_TOKEN
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR BadOpen::SyntaxError
    OR SCREEN_VALIDATE,@Options
    DST 1,@InputEnd
    DCLR @ScreenPlace

    NextCheck:
    XML GET_TOKEN
    CHE TOKEN_NUMERIC,@CurrentToken
    BR CheckText
    CHE TOKEN_SIZE,@CurrentToken
    BS CheckText
    ST 1,@Arg
    SUB TOKEN_NUMERIC,@CurrentToken
    BS SetClass
    SLL @Arg,@CurrentToken

    SetClass:
    OR @Arg,@ScreenPlace
    XML GET_TOKEN
    B AfterCheck

    CheckText:
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BR StringNumberError
    CZ @StringLength+1
    BS AfterCheck
    ADD @StringLength+1,@InputEnd+1
    CARRY
    BR PushText
    CALL EditorBranches::ToShowError
    .byte ERROR_TRUNCATED

    PushText:
    XML PUSH_VALUE
    INC @ScreenPlace+1

    AfterCheck:
    CEQ TOKEN_COMMA,@CurrentToken
    BS NextCheck
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_RIGHT_PARENTHESIS
    CALL ReadScreenOptions::Next
    BS BadOpen::SyntaxError

    ; All the characters that are allowed go in one string, after the bits.
    DST @InputEnd,@StringSize
    XML GET_STRING_SPACE
    DST @NewString,@Arg
    ST @ScreenPlace,RAM(@Arg)
    DINC @Arg

    JoinNext:
    CZ @ScreenPlace+1
    BS Joined
    XML POP_VALUE
    MOVE @StringLength,RAM(@StringAddress),RAM(@Arg)
    DADD @StringLength,@Arg
    DEC @ScreenPlace+1

    MoreJoin:
    BR JoinNext

    Joined:
    DST @NewString,RAM(AllowedCharacters)
    DST @InputEnd,RAM(AllowedCharacters+2)
    CLR @AnyKey

    HasChecks:
    DST @PutPlace,@ScreenPlace

    ; The end of what can be typed: $122 from the start, or the SIZE.
    DST @ScreenPlace,@InputEnd
    DST @PutPlace,@LastPlace
    DADD $122,@LastPlace
    CH $FC,@InputEnd+1
    BR HasLimit
    DADD 4,@LastPlace

    HasLimit:
    CZ @Options
    BS ReadIt
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COLON
    CLOG SCREEN_BEEP,@Options
    BS NoBeep
    CALL AcceptTone

    NoBeep:
    CLOG SCREEN_AT,@Options
    BS NotAt
    CLOG SCREEN_SIZE,@Options
    BR ToKeep
    ST SCREEN_COLUMNS - 4,@SizeOption
    CALL UseSize

    ToKeep:
    BR Keep

    NotAt:
    CLOG SCREEN_SIZE,@Options
    BS ReadIt
    ST @PutPlaceLow,@ScreenColumn
    ADD @Width,@ScreenColumn
    SUB $DF,@ScreenColumn
    ST @ScreenColumn,RAM(AcceptColumn)

    Keep:
    DST @PutPlace,RAM(AcceptPlace)
    ST @Width,RAM(AcceptWidth)

    ClearNext:
    ; What was on the screen goes, but with a negative SIZE.
    CLOG SCREEN_KEEP,@Options
    BR NotCleared
    ST BLANK,RAM(@PutPlace)

    NotCleared:
    DINC @PutPlace
    DEC @Width

    MoreClear:
    BR ClearNext
    DDEC @PutPlace
    DST @PutPlace,@InputEnd
    DST @InputEnd,@LastPlace

    ReadIt:
    CEQ 1,RAM(AcceptsAgain)
    BS HasVariable
    DST @ValueStack,@StackBefore
    CALL ReadVariable
    XML PUSH_VALUE

    HasVariable:
    DST @ScreenPlace,RAM(AcceptStart)
    DST @InputEnd,RAM(AcceptEnd)

    ReadAgain:
    CLOG SCREEN_AT | SCREEN_SIZE,@Options
    BR ReadLine
    DST EDGE * $100 | EDGE,RAM(InputRowEnd)

    ReadLine:
    DEX @ValueStack,@StackBefore
    CALL EditorBranches::ToFrom2
    DEX @ValueStack,@StackBefore

    SkipBlanks:
    ; The spaces at the end don't count.
    DCEQ @ScreenPlace,@InputEnd
    BS LineRead
    DDEC @InputEnd
    CEQ BLANK,RAM(@InputEnd)

    MoreBlanks:
    BS SkipBlanks
    DINC @InputEnd

    LineRead:
    XML POP_VALUE
    XML PUSH_VALUE

    ; An empty line is no number.
    CEQ TYPE_STRING,@ValueType
    BS TakeText
    DCEQ @InputEnd,@ScreenPlace
    BR TakeText
    CALL EditorBranches::ToShowWarning
    .byte ERROR_INPUT_WARNING
    BR AskAgain

    TakeText:
    ; The row's ends aren't part of the text.
    DCLR @StringSize
    DST @ScreenPlace,@NewString

    CountNext:
    DCEQ @InputEnd,@NewString
    BS Counted
    CEQ EDGE,RAM(@NewString)
    BS NotCounted
    DINC @StringSize

    NotCounted:
    DINC @NewString

    MoreCount:
    BR CountNext

    Counted:
    CALL MakeString::MakeSized

    CopyNext:
    DCEQ @InputEnd,@ScreenPlace
    BS Copied
    CEQ EDGE,RAM(@ScreenPlace)
    BR CopyOne
    DADD 4,@ScreenPlace

    MoreCopy:
    BR CopyNext

    CopyOne:
    ST RAM(@ScreenPlace),RAM(@NewString)
    SUB SCREEN_OFFSET,RAM(@NewString)
    DINC @ScreenPlace
    DINC @NewString
    BR CopyNext

    Copied:
    ; A number is read from the text.
    CEQ TYPE_STRING,@ValueType
    BS Store
    ST TYPE_STRING,@ValueType
    CALL StatementBranches::ToStringToNumber
    BR Store
    CALL EditorBranches::ToShowWarning
    .byte ERROR_MISMATCH

    AskAgain:
    CLOG SCREEN_SIZE,@Options
    BS SamePlace
    CLOG SCREEN_AT,@Options
    BR SamePlace
    ST RAM(AcceptColumn),@ScreenColumn

    SamePlace:
    DST RAM(AcceptStart),@ScreenPlace
    DST RAM(AcceptEnd),@InputEnd
    ST 1,RAM(AcceptsAgain)
    CLOG SCREEN_SIZE,@Options
    BR ClearAgain
    CLOG SCREEN_AT,@Options

    MoreAsk:
    BS ReadAgain

    ClearAgain:
    DST RAM(AcceptPlace),@PutPlace
    ST RAM(AcceptWidth),@Width

    ToClear:
    BR ClearNext

    Store:
    XML ASSIGN_VALUE
    CLOG SCREEN_AT | SCREEN_SIZE,@Options
    BR Return
    XML SCROLL_SCREEN
    ST 3,@ScreenColumn

    Return:
    XML CONTINUE_BASIC
.endproc

;; The next variable of READ.
.proc ReadNext
    ItemToken = $01
    CopyCount = $56

    XML GET_TOKEN

    StatementRead:
    CALL ReadVariable
    XML PUSH_VALUE
    CZ @DataPointer
    BS DataError
    CALL GetDataByte
    CEQ TYPE_STRING,@ValueType
    BS Text
    CEQ TOKEN_UNQUOTED,@ItemToken
    BR StringNumberError
    CALL ReadStringItem::HasText
    DINC @StringLength
    CALL StatementBranches::ToCopyDataString
    DST @NewString,@CopyCount
    DADD @StringLength,@NewString
    DDEC @NewString
    CALL StatementBranches::ToConvertItem
    DCEQ @NewString,RAM(NumberEnd)
    BR DataError
    BR Store

    Text:
    CALL ReadStringItem
    BS DataError
    CALL StatementBranches::ToCopyDataString

    Store:
    XML ASSIGN_VALUE

    ; When the line has no more DATA, the next one is looked for.
    CALL GetDataByte
    CEQ TOKEN_COMMA,@ItemToken
    BS Check
    CZ @ItemToken
    BR DataError
    DDECT @DataLine
    CLR @DataPointer
    DCEQ @FirstLine,@DataLine
    BS Check
    DDEC @DataLine
    CALL StatementBranches::ToFindDataLine

    Check:
    CEQ TOKEN_COMMA,@CurrentToken
    BS ReadNext
    XML CONTINUE_BASIC
.endproc

;; Checks if the next token at <DataPointer> is DATA, and goes past it.
;; Out: condition = clear when it is, and set when not
;; Entry: FindStatement = the same for the token in <ValueType>
.proc FindDataStatement
    ItemToken = $01

    ST TOKEN_DATA,@ValueType

    FindStatement:
    DEX @DataPointer,@ProgramPointer
    EX @CurrentToken,@ItemToken
    CZ @ProgramRuns
    BR InProgram
    CZ @RamTop
    BS InProgram
    ST $FF,@RunsInRam
    XML GET_TOKEN
    CLR @RunsInRam
    BR Check

    InProgram:
    XML GET_TOKEN

    Check:
    CEQ @ValueType,@CurrentToken
    BS Return
    CEQ @0,@0

    Return:
    DEX @DataPointer,@ProgramPointer
    EX @CurrentToken,@ItemToken
    RTNC
.endproc

;; OLD, which waits for a line afterwards.
.proc LoadCommand
    CALL LoadProgram
    B CommandBranches::ToRestart
.endproc

;; Loads a program for OLD and RUN, from a file that has it as memory, or in records of 254 bytes.
.proc LoadProgram
    ProgramSize = $00
    Check = $02
    FileBlock = $04
    BytesLeft = $08
    BytesLeftLow = $09
    HeaderPlace = $0A

    CALL StartProgramFile
    XML GET_TOKEN

    ; The VDP RAM from the block's end up takes the file, over a program that is there.
    DST @FileBlock,@HeaderPlace
    DADD RAM(FILE_OFFSET(FileBlock)),@HeaderPlace
    DADD 10,@HeaderPlace
    DST @MemoryTop,RAM(FILE_RECORD(FileBlock))
    DSUB @HeaderPlace,RAM(FILE_RECORD(FileBlock))
    DINC RAM(FILE_RECORD(FileBlock))
    DST @HeaderPlace,RAM(FILE_BUFFER(FileBlock))
    ST PAB_LOAD,RAM(FILE_OPERATION(FileBlock))
    CALL TryFileOperation
    BR AsRecords

    ; The header has the exclusive or of the table's ends, or its negative for a protected program.
    DST RAM(2(HeaderPlace)),@Check
    DXOR RAM(4(HeaderPlace)),@Check
    DCEQ @Check,RAM(@HeaderPlace)
    BS NotProtected
    DNEG @Check
    DCEQ @Check,RAM(@HeaderPlace)
    BR BadProgram
    OR FLAG_PROTECTED,@BasicFlags
    BR TakeHeader

    NotProtected:
    CLR @BasicFlags

    TakeHeader:
    DST RAM(2(HeaderPlace)),@LastLine
    DST RAM(4(HeaderPlace)),@FirstLine
    DST RAM(6(HeaderPlace)),RAM(OldEnd)
    DADD 8,@HeaderPlace
    DST @MemoryTop,RAM(NewEnd)
    CALL MoveProgram
    CZ @RamTop
    BS BadProgram::Finish

    ; With expansion memory the program goes there from VDP RAM.
    DST @MemoryTop,@ProgramSize
    DSUB @FirstLine,@ProgramSize
    DINC @ProgramSize
    DST @ProgramSize,@StringAddress
    DST LowestRamProgram,@StringLength
    DST @StringLength,@HeaderPlace
    DST @FirstLine,@ValueType
    XML VDP_TO_RAM
    DST @MemoryTop,RAM(OldEnd)
    DST @RamTop,RAM(NewEnd)
    CALL MoveProgram

    Loaded:
    DST @FirstLine,@RamEnd
    DDEC @RamEnd
    BR BadProgram::Finish

    AsRecords:
    CZ @RamTop
    BS BadProgram

    ; A file with records of 254 bytes, for a program that is larger than VDP RAM. Only the expansion memory takes it.
    MOVE 9,ROM(ProgramBlock),RAM(FILE_OPERATION(FileBlock))
    DST @MemoryTop,@Fac
    DSUB PROGRAM_RECORD - 1,@Fac
    DST @Fac,@ValueType
    DST @Fac,RAM(FILE_BUFFER(FileBlock))
    CALL TryFileOperation
    BR OpenError
    CALL DoFileOperation
    .byte PAB_READ
    CEQ 10,RAM(FILE_COUNT(FileBlock))
    BR BadProgram
    DCEQ RAM_PROGRAM_MARK,RAM(@Fac)
    BR BadProgram
    DINCT @Fac
    DST RAM(@Fac),@FirstLine
    DINCT @Fac
    DST RAM(@Fac),@LastLine
    DST @LastLine,@Check
    DXOR @FirstLine,@Check
    DINCT @Fac
    DCEQ @Check,RAM(@Fac)
    BS NotProtected2
    DNEG @Check
    DCEQ @Check,RAM(@Fac)
    BR BadProgram
    OR FLAG_PROTECTED,@BasicFlags
    BR TakeHeader2

    NotProtected2:
    CLR @BasicFlags

    TakeHeader2:
    DINCT @Fac
    DST RAM(@Fac),@Check
    DST @Check,RAM(OldEnd)
    DSUB @FirstLine,@Check
    DINC @Check
    DST @Check,@BytesLeft
    DADD LowestRamProgram,@Check
    GT
    BS BadProgram
    DCH @RamTop,@Check
    BS BadProgram
    DST LowestRamProgram,@StringLength
    DST @StringLength,@HeaderPlace
    CALL DoFileOperation
    .byte PAB_READ

    NextRecord:
    CEQ PROGRAM_RECORD,RAM(FILE_COUNT(FileBlock))
    BR BadProgram
    DST PROGRAM_RECORD,@StringAddress
    XML VDP_TO_RAM
    DADD PROGRAM_RECORD,@StringLength
    DSUB PROGRAM_RECORD,@BytesLeft
    BS AllRead
    CALL DoFileOperation
    .byte PAB_READ
    DCHE PROGRAM_RECORD,@BytesLeft

    MoreRecords:
    BS NextRecord
    CEQ @BytesLeftLow,RAM(FILE_COUNT(FileBlock))
    BR BadProgram
    DST @BytesLeft,@StringAddress
    XML VDP_TO_RAM

    AllRead:
    CALL DoFileOperation
    .byte PAB_CLOSE
    DST @RamTop,RAM(NewEnd)
    CALL MoveProgram
    BR Loaded
.endproc

;; The block of a file with a large program: records of 254 bytes, to read, in the internal format.
ProgramBlock:
    .byte $00, $1C, $00, $00, $FE, $00, $00, $00, $60

;; Forgets what was loaded, and shows an I/O error.
.proc BadProgram
    CALL CommandBranches::ToClearProgram
    BR OpenError::IoError

    Finish:
    CALL CommandBranches::ToClearVariables
    RTN
.endproc

;; Moves the program for another end of the memory, and changes its addresses.
;; In: $3BC = the last address that it was made for, $3BE = the last one that it gets, $0A = where it is now
.proc MoveProgram
    MoveFrom = $00
    Distance = $02
    NewLast = $04
    MoveTo = $06
    TextPointer = $0A
    SavedMoveTo = $10
    ReadWord = $58

    DST @NewLast,RAM(AcceptPlace)
    DST RAM(OldEnd),@Distance
    DST RAM(NewEnd),@NewLast

    ; The table's ends move by as much as the program.
    DSUB @Distance,@LastLine
    DSUB @Distance,@FirstLine
    DSUB @FirstLine,@TextPointer
    DCLR @Distance
    DSUB @FirstLine,@Distance
    DINC @Distance
    DADD @NewLast,@LastLine
    DADD @NewLast,@FirstLine
    DST @Distance,@Arg
    DST @TextPointer,@MoveFrom
    DST @MoveTo,@SavedMoveTo
    DST @NewLast,@MoveTo
    DCEQ @RamTop,RAM(NewEnd)
    BR ToVdp
    XML MOVE_UP
    BR Moved

    ToVdp:
    DCLR RAM(AcceptWidth)
    DEX @RamTop,RAM(AcceptWidth)
    XML MOVE_UP
    DEX @RamTop,RAM(AcceptWidth)

    Moved:
    DST @SavedMoveTo,@MoveTo

    ; And so do the addresses of the lines' texts.
    DST RAM(OldEnd),@Distance
    DSUB RAM(NewEnd),@Distance
    BS Return
    DST @FirstLine,@TextPointer

    NextLine:
    DCHE @TextPointer,@LastLine
    BR Return
    DINCT @TextPointer
    CEQ @RamTop,RAM(NewEnd)
    BR AddressInVdp
    CALL ReadProgramAt
    .byte TextPointer
    DSUB @Distance,@ReadWord
    CALL CommandBranches::ToWriteProgram
    .byte TextPointer, ReadWord, 2
    BR NextAddress

    AddressInVdp:
    DSUB @Distance,RAM(@TextPointer)

    NextAddress:
    DINCT @TextPointer

    MoreLines:
    BR NextLine

    Return:
    DST RAM(AcceptPlace),@NewLast
    RTN
.endproc

;; SAVE, with PROTECTED so that the program can't be listed or changed, and with MERGE as records of the lines'
;; tokens, for MERGE.
.proc CommandSave
    NewStart = $00
    ProgramSize = $02
    FileBlock = $04
    SavedLastLine = $08
    HeaderPlace = $0A
    VdpStart = $10

    CLOG FLAG_PROTECTED,@BasicFlags
    BR FileProtectionError
    CALL StartProgramFile
    CLR RAM(SaveProtected)
    XML GET_TOKEN
    CZ @CurrentToken
    BS TakeProgram
    CEQ TOKEN_COMMA,@CurrentToken
    BR BadOpen::SyntaxError

    ; The word is compared as the characters after its token and its length.
    DCEQ TOKEN_UNQUOTED * $100 | 5,RAM(@ProgramPointer)
    BR NotMerge
    DCEQ 'M' * $100 | 'E',RAM(2(ProgramPointer))
    BR BadOpen::SyntaxError
    DCEQ 'R' * $100 | 'G',RAM(4(ProgramPointer))
    BR BadOpen::SyntaxError
    CEQ 'E',RAM(6(ProgramPointer))
    BR BadOpen::SyntaxError
    CZ RAM(7(ProgramPointer))
    BR BadOpen::SyntaxError
    BR SaveMerge

    NotMerge:
    DCEQ TOKEN_UNQUOTED * $100 | 9,RAM(@ProgramPointer)
    BR BadOpen::SyntaxError
    DCEQ 'P' * $100 | 'R',RAM(2(ProgramPointer))
    BR BadOpen::SyntaxError
    DCEQ 'O' * $100 | 'T',RAM(4(ProgramPointer))
    BR BadOpen::SyntaxError
    DCEQ 'E' * $100 | 'C',RAM(6(ProgramPointer))
    BR BadOpen::SyntaxError
    DCEQ 'T' * $100 | 'E',RAM(8(ProgramPointer))
    BR BadOpen::SyntaxError
    CEQ 'D',RAM(10(ProgramPointer))
    BR BadOpen::SyntaxError
    CZ RAM(11(ProgramPointer))
    BR BadOpen::SyntaxError
    INC RAM(SaveProtected)

    TakeProgram:
    ; The breakpoints aren't saved.
    CZ @RamTop
    BR FromRam
    DST @FirstLine,@Fac+8

    NoBreaks:
    AND .lobyte(~BREAKPOINT),RAM(@Fac+8)
    DADD 4,@Fac+8
    DCH @LastLine,@Fac+8

    MoreBreaks:
    BR NoBreaks
    BR MakeHeader

    FromRam:
    ; A program in the expansion memory that fits is saved from VDP RAM, and else in records.
    CALL StatementBranches::ToClearBreakpoints
    DST @RamTop,@ProgramSize
    DSUB @FirstLine,@ProgramSize
    DINC @ProgramSize
    DST @MemoryTop,@NewStart
    DSUB @ProgramSize,@NewStart
    DINC @NewStart
    GT
    BR SaveRecords
    DST LowestProgram,@VdpStart
    DCHE @VdpStart,@NewStart
    BR SaveRecords
    DSUB 10,@VdpStart
    CALL CopyToVdp

    MakeHeader:
    DST @SymbolsEnd,@HeaderPlace
    DDEC @HeaderPlace
    DST @MemoryTop,RAM(@HeaderPlace)
    DDECT @HeaderPlace
    DST @FirstLine,RAM(@HeaderPlace)
    DDECT @HeaderPlace
    DST @LastLine,RAM(@HeaderPlace)
    DDECT @HeaderPlace
    DST @FirstLine,RAM(@HeaderPlace)
    DXOR @LastLine,RAM(@HeaderPlace)
    CEQ 1,RAM(SaveProtected)
    BR HeaderMade
    DNEG RAM(@HeaderPlace)

    HeaderMade:
    DST @HeaderPlace,RAM(FILE_BUFFER(FileBlock))
    DDEC @HeaderPlace
    DST @MemoryTop,RAM(FILE_RECORD(FileBlock))
    DSUB @HeaderPlace,RAM(FILE_RECORD(FileBlock))
    CZ @RamTop
    BS SaveIt
    DST @StringSize,@FirstLine
    DST @SavedLastLine,@LastLine

    SaveIt:
    CALL DoFileOperation
    .byte PAB_SAVE

    Done:
    CALL CommandBranches::ToClearVariables
    B CommandBranches::ToRestart
.endproc

;; Saves a program of the expansion memory in records of 254 bytes, after one with a header.
.proc SaveRecords
    FileBlock = $04
    BytesLeft = $08
    BytesLeftLow = $09
    CopyFrom = $54
    CopyCount = $56
    CopyTo = $58

    MOVE 9,ROM(ProgramBlock),RAM(FILE_OPERATION(FileBlock))
    DECT RAM(FILE_FLAGS(FileBlock))
    DST @MemoryTop,@Fac
    DSUB PROGRAM_RECORD - 1,@Fac
    DST @Fac,RAM(FILE_BUFFER(FileBlock))
    DST @Fac,@CopyTo
    CALL TryFileOperation
    BR OpenError
    DST RAM_PROGRAM_MARK,RAM(@Fac)
    DINCT @Fac
    DST @FirstLine,RAM(@Fac)
    DINCT @Fac
    DST @LastLine,RAM(@Fac)
    DINCT @Fac
    DST @FirstLine,RAM(@Fac)
    DXOR @LastLine,RAM(@Fac)
    CEQ 1,RAM(SaveProtected)
    BR HeaderMade
    DNEG RAM(@Fac)

    HeaderMade:
    DINCT @Fac
    DST @RamTop,RAM(@Fac)
    ST 10,RAM(FILE_COUNT(FileBlock))
    CALL DoFileOperation
    .byte PAB_WRITE
    DST @FirstLine,@CopyFrom
    DST @RamTop,@BytesLeft
    DSUB @FirstLine,@BytesLeft
    DINC @BytesLeft
    ST PROGRAM_RECORD,RAM(FILE_COUNT(FileBlock))

    NextRecord:
    DST PROGRAM_RECORD,@CopyCount
    XML RAM_TO_VDP
    CALL DoFileOperation
    .byte PAB_WRITE
    DADD PROGRAM_RECORD,@CopyFrom
    DSUB PROGRAM_RECORD,@BytesLeft
    BS Close
    DCHE PROGRAM_RECORD,@BytesLeft

    MoreRecords:
    BS NextRecord
    DST @BytesLeft,@CopyCount
    XML RAM_TO_VDP
    ST @BytesLeftLow,RAM(FILE_COUNT(FileBlock))
    CALL DoFileOperation
    .byte PAB_WRITE

    Close:
    CALL DoFileOperation
    .byte PAB_CLOSE
    BR CommandSave::Done
.endproc

;; Copies a program from the expansion memory to VDP RAM, to save it as memory.
;; In: $10 = where it goes
.proc CopyToVdp
    SavedLastLine = $08
    ProgramStart = $0A
    VdpStart = $10
    CopyFrom = $54
    CopyCount = $56
    CopyTo = $58

    DST @FirstLine,@StringSize
    DST @LastLine,@SavedLastLine
    DST @FirstLine,@CopyFrom
    DST @VdpStart,@CopyTo
    DST @CopyTo,@ProgramStart
    DST @RamTop,@CopyCount
    DSUB @FirstLine,@CopyCount
    DINC @CopyCount
    XML RAM_TO_VDP
    DST @RamTop,RAM(OldEnd)
    DST @MemoryTop,RAM(NewEnd)
    CALL MoveProgram
    DST @FirstLine,@SymbolsEnd
    DDEC @SymbolsEnd
    RTN
.endproc

;; SAVE with MERGE: a record for each line, with its number and its tokens, and a last one with $FFFF.
.proc SaveMerge
    TextLength = $00
    TextLengthLow = $01
    FileBlock = $04
    CopyFrom = $54
    CopyCount = $56
    CopyTo = $58

    MOVE 9,ROM(MergeBlock),RAM(FILE_OPERATION(FileBlock))
    CALL DoFileOperation::Do
    DST @LastLine,@StringLength
    DSUB 3,@StringLength

    NextLine:
    CLR @TextLength
    CZ @RamTop
    BS LineInVdp
    DST @StringLength,@CopyFrom
    DST CrunchBuffer,@CopyTo
    DST 4,@CopyCount
    XML RAM_TO_VDP
    DST RAM(CrunchBuffer+2),@CopyFrom
    DDEC @CopyFrom
    DINC @CopyCount
    XML READ_PROGRAM_AT
    ST @CopyTo,@TextLengthLow
    DST CrunchBuffer+2,@CopyTo
    DINC @CopyFrom
    DST @TextLength,@CopyCount
    XML RAM_TO_VDP
    BR LineReady

    LineInVdp:
    DST RAM(@StringLength),RAM(CrunchBuffer)
    DST RAM(2(StringLength)),@ValueType
    DDEC @ValueType
    ST RAM(@ValueType),@TextLengthLow
    MOVE @TextLength,RAM(1(ValueType)),RAM(CrunchBuffer+2)

    LineReady:
    AND .lobyte(~BREAKPOINT),RAM(CrunchBuffer)
    DINCT @TextLength
    ST @TextLengthLow,RAM(FILE_COUNT(FileBlock))
    CALL DoFileOperation
    .byte PAB_WRITE
    DSUB 4,@StringLength
    DCHE @FirstLine,@StringLength

    MoreLines:
    BS NextLine
    DST MERGE_END,RAM(CrunchBuffer)
    ST 2,RAM(FILE_COUNT(FileBlock))
    CALL DoFileOperation
    .byte PAB_WRITE
    CALL DoFileOperation
    .byte PAB_CLOSE
    BR CommandSave::Done
.endproc

;; The block of MERGE's file: records of up to 163 bytes, of the DISPLAY type.
MergeBlock:
    .byte $00, $12, $08, $20, $A3, $00, $00, $00, $60

;; MERGE: puts the lines of a file in the program.
.proc CommandMerge
    FileBlock = $04
    CopyCount = $56
    CopyCountLow = $57

    CALL StartProgramFile
    CLOG FLAG_PROTECTED,@BasicFlags
    BR FileProtectionError
    XML GET_TOKEN
    CZ @CurrentToken
    BR BadOpen::SyntaxError
    MOVE 9,ROM(MergeBlock),RAM(FILE_OPERATION(FileBlock))
    INCT RAM(FILE_FLAGS(FileBlock))
    CALL DoFileOperation::Do
    CALL DoFileOperation
    .byte PAB_READ
    DCEQ MERGE_END,RAM(CrunchBuffer)
    BS OpenError

    NextLine:
    DCLR @ScreenTimer
    ST RAM(FILE_COUNT(FileBlock)),@CurrentToken
    DECT @CurrentToken
    DST RAM(CrunchBuffer),@Fac
    CLR @CopyCount
    ST @CurrentToken,@CopyCountLow
    MOVE @CopyCount,RAM(CrunchBuffer+2),RAM(CrunchBuffer)
    DST @FileBlock,RAM(OpenBlock)
    CALL CommandBranches::ToStoreLine
    DCLR @FileBlock
    DEX RAM(OpenBlock),@FileBlock
    CALL DoFileOperation
    .byte PAB_READ
    DCEQ MERGE_END,RAM(CrunchBuffer)

    MoreLines:
    BR NextLine
    CEQ 2,RAM(FILE_COUNT(FileBlock))
    BR OpenError
    CALL DoFileOperation
    .byte PAB_CLOSE
    BR CommandSave::Done
.endproc

;; LIST: shows the lines, or sends them to a device.
.proc CommandList
    FileBlock = $04
    Column = $06
    Width = $07
    PutPlace = $08
    EndNumber = $0E
    StartNumber = $14
    OutputOffset = $17
    EntryPlace = $54
    ReadWord = $58

    CLOG FLAG_PROTECTED,@BasicFlags
    BR FileProtectionError
    DCLR @StartNumber
    DCLR @EndNumber
    ST '-',@PutPlace
    CALL CommandBranches::ToReadNumberPair
    DCZ @StartNumber

    ; Without a first line it is the program's first, and without both all the lines are listed.
    BR HasLast
    DST @LastLine,@EntryPlace
    DSUB 3,@EntryPlace
    CALL ReadNumberAt
    .byte EntryPlace
    DST @ReadWord,@StartNumber
    DCZ @EndNumber
    BR HasLast

    ReadNumber:
    CALL ReadNumberAt
    .byte FirstLine
    DST @ReadWord,@EndNumber

    HasLast:
    ; Without a last line, a minus after the first one says that all the others are listed too.
    DCZ @EndNumber
    BR CheckOrder

    FindMinus:
    DDEC @ScreenPlace
    CEQ BLANK,RAM(@ScreenPlace)

    MoreMinus:
    BS FindMinus
    CEQ '-' + SCREEN_OFFSET,RAM(@ScreenPlace)
    BS ReadNumber

    CheckOrder:
    ; A last line before the first one is the first one.
    DCHE @StartNumber,@EndNumber
    BS FindLines
    DST @StartNumber,@EndNumber

    FindLines:
    DST @StartNumber,@Fac
    XML DO_TASK
    .byte TASK_FIND_LINE
    DST @LinePointer,@StartNumber
    DST @EndNumber,@Fac
    XML DO_TASK
    .byte TASK_FIND_LINE
    CALL ReadNumberAt
    .byte LinePointer
    DCH @EndNumber,@ReadWord
    BR LastFound
    DADD 4,@LinePointer

    LastFound:
    DST @LinePointer,@EndNumber
    DST @StartNumber,@LinePointer
    DDEC @ProgramPointer
    XML GET_TOKEN
    CZ @CurrentToken
    BS OnScreen

    ; A device, with a block at the value stack's start.
    CALL CloseNext::All
    DST ValueStackStart,@ValueStack
    DST @ValueStack,@ValueStackBase
    XML GET_TOKEN
    DST ListFile,@FileBlock
    CLR @OutputOffset
    MOVE 9,ROM(ListBlock),RAM(FILE_OPERATION(FileBlock))
    DST ListFile + FILE_NAME_LENGTH,@PutPlace
    ST @CurrentToken,@ValueType
    INC @ValueType

    NextCharacter:
    ST @CurrentToken,RAM(@PutPlace)
    XML GET_TOKEN
    DINC @PutPlace
    DEC @ValueType

    MoreCharacters:
    BR NextCharacter
    CALL DoFileOperation::Do
    CLR @Fac
    ST RAM(FILE_LENGTH(FileBlock)),@Width
    ST @Width,@Fac+1
    DADD @PutPlace,@Fac
    DST @PutPlace,RAM(FILE_BUFFER(FileBlock))
    CZ @RamTop
    BS InVdp
    DCH @MemoryTop,@Fac
    BS OpenError::IoError2
    BR OnDevice

    InVdp:
    DCH @FirstLine,@Fac
    BS OpenError::IoError2

    OnDevice:
    ST 1,@Column
    BR NextLine

    OnScreen:
    ST SCREEN_COLUMNS - 1,@ScreenColumn
    CALL StartScreen

    NextLine:
    CZ @RamTop
    BS ListIt
    CALL CopyLine

    ListIt:
    CALL EditorBranches::ToListLine

    ; A key stops the list until another one, and CLEAR ends it.
    SCAN
    BR GoOn
    CEQ KEY_CLEAR,@KeyCode
    BS Stop

    WaitKey:
    SCAN
    BR WaitKey

    GoOn:
    CZ @RamTop
    BS ToNext
    DST @ReadWord,@LinePointer

    ToNext:
    DSUB 4,@LinePointer
    DCH @LinePointer,@EndNumber

    MoreLines:
    BR NextLine

    Stop:
    CZ @OutputOffset
    BR ToMain
    CALL EndRecord
    CALL DoFileOperation
    .byte PAB_CLOSE
    B CommandBranches::ToClear

    ToMain:
    B CommandBranches::ToRestart
.endproc

;; The block of LIST's file.
ListBlock:
    .byte $00, $12, $00, $00, $00, $00, $00, $00, $60

;; Copies a line of the program in the expansion memory to VDP RAM, with an entry of its own.
;; In: LinePointer = the line's place in the line number table
;; Out: LinePointer = the entry in VDP RAM, $58 = the line's own place
.proc CopyLine
    CopyFrom = $54
    CopyCount = $56
    CopyCountLow = $57
    CopyTo = $58

    CALL ReadNumberAt
    .byte LinePointer
    DST @CopyTo,RAM(CrunchBuffer)
    DST CrunchBuffer+4,RAM(CrunchBuffer+2)
    DINCT @CopyFrom
    CALL ReadProgramAt::Read
    DDEC @CopyTo
    CALL ReadProgramAt
    .byte CopyTo
    ST @CopyTo,@CopyCountLow
    DST CrunchBuffer+4,@CopyTo
    DINC @CopyFrom
    XML RAM_TO_VDP
    DST @LinePointer,@CopyTo
    DST CrunchBuffer,@LinePointer
    RTN
.endproc

;; Reads a word of the program, from VDP RAM or the expansion memory. The byte after the call is the scratchpad word
;; with the address.
;; Out: $58 = the word
.proc ReadProgramAt
    CopyFrom = $54
    CopyCount = $56
    ReadWord = $58

    FETCH @CopyCount
    DST *CopyCount,@CopyFrom

    Read:
    CZ @RamTop
    BS InVdp
    DST 2,@CopyCount
    XML READ_PROGRAM_AT
    BR Return

    InVdp:
    DST RAM(@CopyFrom),@ReadWord

    Return:
    RTN
.endproc

;; Reads the number of a line, without the bit of a breakpoint. The byte after the call is the scratchpad word with its
;; address.
;; Out: $58 = the number
.proc ReadNumberAt
    CopyFrom = $54
    Parameter = $56
    ReadWord = $58

    FETCH @Parameter
    DST *Parameter,@CopyFrom
    CALL ReadProgramAt::Read
    DAND $FFFF - BREAKPOINT * $100,@ReadWord
    RTN
.endproc

;; REC: the number of a file's record.
.proc FunctionRec
    FileBlock = $04

    DST @FileBlock,@Arg
    CALL ReadFileArgument
    DEX @FileBlock,@Arg
    BR FunctionEof::Zero
    DST RAM(FILE_RECORD(Arg)),@Fac
    XML TO_FLOAT
    XML CONTINUE_BASIC
.endproc

;; EOF: 0 before a file's end, 1 at its end, -1 when it is full too.
.proc FunctionEof
    FileBlock = $04
    FileStatus = $5E

    DST @FileBlock,@Arg
    CALL ReadFileArgument
    BR FileError
    ST PAB_STATUS,@FileStatus
    EX @FileStatus,RAM(FILE_OPERATION(FileBlock))
    CALL DoFileOperation::Do
    DEX @Arg,@FileBlock
    ST @FileStatus,RAM(FILE_OPERATION(Arg))
    ST RAM(FILE_OFFSET(Arg)),@FileStatus
    MOVE 8,ROM(One),@Fac
    CLOG 3,@FileStatus
    BS Zero
    CLOG 2,@FileStatus
    BS Positive
    DNEG @Fac

    Positive:
    XML CONTINUE_BASIC

    Zero:
    DCLR @Fac
    XML CONTINUE_BASIC
.endproc

;; The number 1.
One:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; Reads the file's number of EOF and REC, and finds the file.
;; Out: condition = set when it is open
.proc ReadFileArgument
    OutputOffset = $17
    SavedOffset = $62

    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR BadOpen::SyntaxError
    XML PARSE_UP_TO
    .byte $FF
    CALL TakeInteger
    BS FileBadValue
    ST @OutputOffset,@SavedOffset
    CALL FindFile
    ST @SavedOffset,@OutputOffset
    RTNC
.endproc

;; Closes the files, clears the variables, and makes the block of a file for OLD, SAVE and MERGE, from the name, in
;; quotes or without.
.proc StartProgramFile
    FileBlock = $04
    NameLengthWord = $0A
    CopyFrom = $54
    CopyCount = $56
    CopyTo = $58

    AND FLAG_PROTECTED,@BasicFlags
    CEQ TOKEN_QUOTED,@CurrentToken
    BS HasName
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BR BadOpen::SyntaxError

    HasName:
    CALL CloseNext::All
    CALL CommandBranches::ToClearVariables
    DST ProgramFile,@FileBlock
    CLR RAM(@FileBlock)
    MOVE 9,RAM(@FileBlock),RAM(1(FileBlock))
    XML GET_TOKEN
    DSUB 4,@FileBlock
    ST @CurrentToken,RAM(FILE_NAME_LENGTH(FileBlock))
    DST RAM(FILE_OFFSET(FileBlock)),@NameLengthWord
    CZ @RunsInRam
    BR NameInRam
    MOVE @NameLengthWord,RAM(@ProgramPointer),RAM(FILE_NAME(FileBlock))
    BR NameCopied

    NameInRam:
    DST @NameLengthWord,@CopyCount
    DST @ProgramPointer,@CopyFrom
    DST @FileBlock,@CopyTo
    DADD FILE_NAME,@CopyTo
    XML RAM_TO_VDP

    NameCopied:
    DADD @NameLengthWord,@ProgramPointer
    CLR @DataPointer
    RTN
.endproc

;; Pushes INPUT's variables on the value stack.
;; Out: $10 = how many there are, $0E = the value stack before them
.proc PushVariables
    TokenPlace = $0A
    StackBefore = $0E
    VariableCount = $10
    OpenParentheses = $11
    OutputOffset = $17

    DST @ProgramPointer,@TokenPlace
    CLR @VariableCount
    DST @ValueStack,@StackBefore

    Next:
    CHE FIRST_TOKEN,@CurrentToken
    BS BadOpen::SyntaxError
    XML READ_NAME
    CLR @OpenParentheses

    NextToken:
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR CheckItemsEnd
    INC @OpenParentheses

    CheckItemsEnd:
    CZ @OpenParentheses
    BS Push
    CALL CheckEnd
    BS BadOpen::SyntaxError
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR SkipToken
    DEC @OpenParentheses

    SkipToken:
    XML GET_TOKEN

    MoreTokens:
    BR NextToken

    Push:
    XML PUSH_VALUE
    INC @VariableCount
    CALL CheckEnd
    BS Return
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    CALL CheckEnd

    More:
    BR Next
    CZ @OutputOffset
    BR BadOpen::SyntaxError

    Return:
    RTN
.endproc

;; Makes a string that belongs to no variable.
;; In: StringSize = its length
;; Out: Fac = the string's value
.proc MakeString
    DST STRING_WORD,@ValueType

    MakeSized:
    DST @StringSize,@StringLength
    XML GET_STRING_SPACE
    DST @NewString,@StringAddress
    DST TEMPORARY_STRING,@Fac
    RTN
.endproc

;; Makes a string of an item.
;; In: StringSize = its length, StringSource = its characters
.proc MakeItemString
    CALL MakeString
    CZ @StringLength+1
    BS Return
    MOVE @StringSize,RAM(@StringSource),RAM(@NewString)

    Return:
    RTN
.endproc

;; Reads a number out of an item.
;; In: $01 = the item's token, DataPointer = the address of its length
;; Out: Fac = the number, condition = set when it was one
.proc ReadNumberItem
    TextLength = $00
    ItemToken = $01
    CopyCount = $56

    CEQ TOKEN_UNQUOTED,@ItemToken
    BR Return
    CALL GetDataByte::GetItemByte
    DST @DataPointer,@CopyCount
    CLR @TextLength
    DADD @TextLength,@DataPointer
    CALL StatementBranches::ToConvertItem
    DCEQ @DataPointer,RAM(NumberEnd)

    Return:
    RTNC
.endproc

;; Reads the next byte of DATA, in the program or in VDP RAM, or of INPUT's items.
;; Out: $01 = the byte
.proc GetDataByte
    ItemToken = $01
    CopyFrom = $54
    CopyCount = $56
    ReadByte = $58

    ST @RamTop,@Fac+3

    GetByte:
    CZ @Fac+3
    BR InRam

    GetItemByte:
    ST RAM(@DataPointer),@ItemToken
    CLR @Fac+3
    BR Next

    InRam:
    DST 1,@CopyCount
    DST @DataPointer,@CopyFrom
    XML READ_PROGRAM_AT
    ST @ReadByte,@ItemToken

    Next:
    DINC @DataPointer
    RTN
.endproc

;; Reads a string item.
;; Out: StringSource = its characters, StringLength = its length, condition = set when it was none
.proc ReadStringItem
    ItemToken = $01

    DCLR @StringLength
    CEQ TOKEN_QUOTED,@ItemToken
    BS HasText
    CEQ TOKEN_UNQUOTED,@ItemToken
    BR CheckEmpty

    HasText:
    CALL GetDataByte::GetByte
    CLR @StringLength
    ST @ItemToken,@StringLength+1
    DST @DataPointer,@StringSource
    DADD @StringLength,@DataPointer
    RTN

    CheckEmpty:
    CEQ TOKEN_COMMA,@ItemToken
    BS Empty
    CALL CheckItemEnd
    BR FindFile::ReturnSet

    Empty:
    DDEC @DataPointer
    RTN
.endproc

;; Checks if the item's token ends a statement.
;; Out: condition = set when it does
.proc CheckItemEnd
    ItemToken = $01

    EX @ItemToken,@CurrentToken
    CALL CheckEnd
    EX @ItemToken,@CurrentToken
    RTNC
.endproc

;; Reads # and a file's number.
;; Out: Fac = the number, condition = set when it is 0 or less
.proc ReadFileNumber
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_FILE
    XML PARSE_UP_TO
    .byte TOKEN_COLON
.endproc

;; Makes the value an integer.
;; Out: Fac = the integer, condition = set when it is 0 or less
.proc TakeInteger
    ConversionError = $54

    CEQ TYPE_STRING,@ValueType
    BS StringNumberError
    CLR @ConversionError
    XML TO_INTEGER
    CZ @ConversionError
    BR FileBadValue
    CLOG $80,@Fac
    BR FindFile::ReturnSet
    DCZ @Fac
    RTNC
.endproc

;; Finds a file's block.
;; In: Fac = the file's number
;; Out: $04 = the block, $17 = the number, condition = set when the file is open
.proc FindFile
    FileBlock = $04
    FileNumber = $17

    ST @Fac+1,@FileNumber
    CZ @Fac
    BR FileBadValue
    DST @FirstFile,@FileBlock

    Next:
    DCZ @FileBlock
    BS Return
    CEQ @FileNumber,RAM(FILE_NUMBER(FileBlock))
    BS ReturnSet
    DST RAM(@FileBlock),@FileBlock

    More:
    BR Next

    ReturnSet:
    CEQ @0,@0

    Return:
    RTNC
.endproc

;; Writes what PRINT has left in a file's record.
.proc FinishRecord
    FileBlock = $04
    OutputOffset = $17

    CLR @OutputOffset
    CEQ PAB_WRITE,RAM(FILE_OPERATION(FileBlock))
    BR Return
    CZ RAM(FILE_USED(FileBlock))
    BS Return
    CALL StartRecord
    CALL EndRecord

    Return:
    RTN
.endproc

;; Takes a file's block and buffer from the symbols, and moves the symbols below it up.
;; In: $04 = the block
.proc RemoveFile
    Before = $02
    BytesLeft = $02
    FileBlock = $04
    Symbol = $04
    FirstMoved = $06
    Distance = $08
    DistanceLow = $09
    BlockEnd = $0A

    DST RAM(FILE_BUFFER(FileBlock)),@BlockEnd
    DDEC @BlockEnd
    CLR @Distance
    ST RAM(FILE_NAME_LENGTH(FileBlock)),@DistanceLow
    ADD 13,@DistanceLow
    DADD @FileBlock,@Distance
    DCEQ @FileBlock,@FirstFile
    BS FirstOne
    DST @FirstFile,@Before

    FindBefore:
    DCEQ @FileBlock,RAM(@Before)
    BS LinkBefore
    DST RAM(@Before),@Before

    MoreFiles:
    BR FindBefore

    LinkBefore:
    DST RAM(@FileBlock),RAM(@Before)
    DCZ RAM(@Before)
    BS Linked
    DADD @Distance,RAM(@Before)
    DSUB @BlockEnd,RAM(@Before)

    Linked:
    DST RAM(@Before),@FileBlock
    BR MoveSymbols

    FirstOne:
    DST RAM(@FileBlock),@FirstFile
    DCZ @FirstFile
    BS FirstLinked
    DADD @Distance,@FirstFile
    DSUB @BlockEnd,@FirstFile

    FirstLinked:
    DST @FirstFile,@FileBlock

    MoveSymbols:
    DST @BlockEnd,@BytesLeft
    DSUB @SymbolsEnd,@BytesLeft
    DST @Distance,@FirstMoved

    NextByte:
    DCZ @BytesLeft
    BS Moved
    ST RAM(@BlockEnd),RAM(@Distance)
    DDEC @BlockEnd
    DDEC @Distance
    DDEC @BytesLeft

    MoreBytes:
    BR NextByte

    Moved:
    DSUB @BlockEnd,@Distance
    DCZ @FileBlock
    BS FixSymbols

    NextFile:
    ; The links of the files that have moved, and their buffers' addresses.
    DCZ RAM(@FileBlock)
    BS LastFile
    DADD @Distance,RAM(@FileBlock)
    DADD @Distance,RAM(FILE_BUFFER(FileBlock))
    DST RAM(@FileBlock),@FileBlock

    MoreLinks:
    BR NextFile

    LastFile:
    DADD @Distance,RAM(FILE_BUFFER(FileBlock))

    FixSymbols:
    ; The links of the symbols, and their names' addresses.
    DCZ @SymbolTable
    BS Done
    DCGE @FirstMoved,@SymbolTable
    BS Done
    DADD @Distance,@SymbolTable
    DST @SymbolTable,@Symbol

    NextSymbol:
    CZ @RamTop
    BR MoveName
    DCGE @FirstLine,RAM(SYMBOL_NAME(Symbol))
    BS NameRight

    MoveName:
    DADD @Distance,RAM(SYMBOL_NAME(Symbol))

    NameRight:
    ; A string has its symbol's address before its characters, which moves too.
    CGE 0,RAM(@Symbol)
    BS NextLink
    ST SYMBOL_DIMENSIONS,@Fac
    AND RAM(@Symbol),@Fac
    DST @Symbol,@ValueType
    DADD SYMBOL_VALUE,@ValueType
    DST 1,@StringLength
    CLR @StringAddress

    NextSize:
    ; An array has as many strings as its sizes say.
    CZ @Fac
    BS NextString
    ST 1,@StringAddress+1
    SUB @OptionBase,@StringAddress+1
    DADD RAM(@ValueType),@StringAddress
    DMUL @StringLength,@StringAddress
    DEC @Fac
    DINCT @ValueType

    MoreSizes:
    B NextSize

    NextString:
    DCZ @StringLength
    BS NextLink
    DST RAM(@ValueType),@Fac
    DCZ @Fac
    BS StringRight
    DST @ValueType,RAM(-3(Fac))

    StringRight:
    DINCT @ValueType
    DDEC @StringLength

    MoreStrings:
    BR NextString

    NextLink:
    DCZ RAM(SYMBOL_LINK(Symbol))
    BS Done
    DCGE @FirstMoved,RAM(SYMBOL_LINK(Symbol))
    BS Done
    DADD @Distance,RAM(SYMBOL_LINK(Symbol))
    DST RAM(SYMBOL_LINK(Symbol)),@Symbol

    MoreSymbols:
    BR NextSymbol

    Done:
    DADD @Distance,@SymbolsEnd
    RTN
.endproc

;; Makes the value an integer, and 0 or less is 1.
;; Out: Fac = the integer
.proc ReadPositive
    CALL TakeInteger
    BR Return
    DST 1,@Fac

    Return:
    RTN
.endproc

;; Reads REC and the record's number after a file's.
.proc ReadRecordNumber
    FileBlock = $04

    CEQ TOKEN_COMMA,@CurrentToken
    BR Return
    XML GET_TOKEN
    CEQ TOKEN_REC,@CurrentToken
    BR FindFile::ReturnSet
    CLOG PAB_RELATIVE,RAM(FILE_FLAGS(FileBlock))
    BS FileError
    XML GET_TOKEN
    CALL FinishRecord
    CLR RAM(FILE_USED(FileBlock))
    XML PARSE_UP_TO
    .byte TOKEN_COLON
    CALL TakeInteger
    CGE 0,@Fac
    BR FileBadValue
    DST @Fac,RAM(FILE_RECORD(FileBlock))

    Return:
    RTN
.endproc

;; Reads AT, BEEP, ERASE ALL and SIZE of ACCEPT and DISPLAY, in any order.
;; Out: $04 = the options, condition = set at the statement's end
.proc ReadScreenOptions
    Options = $04
    SizeOption = $05
    Column = $06
    PutPlace = $08

    CALL StartScreen

    Next:
    CEQ TOKEN_ERASE,@CurrentToken
    BR NotErase
    CLOG SCREEN_ERASE,@Options
    BR BadOpen::SyntaxError
    XML GET_TOKEN
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_ALL
    ALL BLANK
    ST 3,@ScreenColumn
    CLOG SCREEN_AT,@Options
    BR SetErase
    ST 1,@Column
    DST InputRow+2,@PutPlace

    SetErase:
    OR SCREEN_ERASE,@Options
    BR Next

    NotErase:
    CEQ TOKEN_BEEP,@CurrentToken
    BR NotBeep
    CLOG SCREEN_BEEP,@Options
    BR BadOpen::SyntaxError
    OR SCREEN_BEEP,@Options
    XML GET_TOKEN
    BR Next

    NotBeep:
    CEQ TOKEN_AT,@CurrentToken
    BR NotAt
    CLOG SCREEN_AT,@Options
    BR BadOpen::SyntaxError
    XML GET_TOKEN
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_LEFT_PARENTHESIS
    XML PARSE_UP_TO
    .byte TOKEN_COMMA
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    CALL ReadPositive
    ST 24,@ValueType
    CALL TakeColumn
    DEC @Fac+1
    MUL SCREEN_COLUMNS,@Fac+1
    DST @Fac+1,@PutPlace
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_RIGHT_PARENTHESIS
    CALL ReadPositive
    ST SCREEN_COLUMNS - 4,@ValueType
    CALL TakeColumn
    ST @Fac+1,@Column
    DADD @Fac,@PutPlace
    DINC @PutPlace
    OR SCREEN_AT,@Options
    OR SCREEN_AT_TOO,@Options
    BR Next

    NotAt:
    CEQ TOKEN_SIZE,@CurrentToken
    BR NotSize
    CLOG SCREEN_SIZE,@Options
    BR BadOpen::SyntaxError
    XML GET_TOKEN
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR BadOpen::SyntaxError
    XML PARSE_UP_TO
    .byte TOKEN_VALIDATE
    CGE 0,@Fac
    BS Positive
    DNEG @Fac
    OR SCREEN_KEEP,@Options

    Positive:
    CALL TakeInteger
    BS FileBadValue
    CZ @Fac
    BR FileBadValue
    ST @Fac+1,@SizeOption
    OR SCREEN_SIZE,@Options
    BR Next

    NotSize:
    CEQ TOKEN_VALIDATE,@CurrentToken
    BS CheckEnd::Return
    CLOG SCREEN_SIZE,@Options
    BS CheckEnd
    CALL UseSize
.endproc

;; Checks if a statement ends here.
;; Out: condition = set when it does
.proc CheckEnd
    CLOG FIRST_TOKEN,@CurrentToken
    BS LineEnd
    CHE TOKEN_IF,@CurrentToken
    BR FindFile::ReturnSet

    LineEnd:
    CZ @CurrentToken

    Return:
    RTNC
.endproc

;; Skips a token, with its text, unless the statement ends.
;; Out: condition = set when there was none
.proc SkipProgramToken
    CALL CheckEnd
    BS FindFile::ReturnSet
    CEQ TOKEN_QUOTED,@CurrentToken
    BS Text
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BR NotText

    Text:
    XML GET_TOKEN
    ST @CurrentToken,@Fac+1
    CLR @Fac
    DADD @Fac,@ProgramPointer
    BR Skip

    NotText:
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR Skip
    DINCT @ProgramPointer

    Skip:
    XML GET_TOKEN
    RTN
.endproc

;; Uses SIZE for the count of characters that a value gets on the screen.
.proc UseSize
    Options = $04
    SizeOption = $05
    Column = $06
    Width = $07

    CLOG SCREEN_AT,@Options
    BR InRow
    CEQ 1,@Column
    BS InRow
    ST @Column,@Fac
    ADD @SizeOption,@Fac
    DEC @Fac
    CH @Width,@Fac
    BR InRow
    CALL EndRecord
    CALL EndRecord::ScrollScreen

    InRow:
    SUB @Column,@Width
    INC @Width
    CH @SizeOption,@Width
    BR EndRecord::FirstColumn
    ST @SizeOption,@Width
    BR EndRecord::FirstColumn
.endproc

;; Makes a string of characters in the scratchpad.
;; In: $55 = the characters' place, $56 = how many there are
.proc MakeTextString
    TextPlace = $55
    TextLength = $56

    ST @TextLength,@StringSize+1
    CLR @StringSize

    Make:
    CALL MakeString
    MOVE @StringSize,*TextPlace,RAM(@NewString)
    RTN
.endproc

;; Makes a number a column of a row, from 1.
;; In: Fac = the number, $4C = the row's width
;; Out: Fac = the column
.proc TakeColumn
    DIV @ValueType,@Fac
    CZ @Fac+1
    BR InRow
    ST @ValueType,@Fac+1

    InRow:
    CLR @Fac
    RTN
.endproc

;; Goes on at another place than after the call, when a separator or the statement's end is next.
.proc GoToSeparator
    CALL CheckEnd
    BR NotEnd
    DST EndUsing::AfterItems,*SubroutineStack

    NotEnd:
    CHE TOKEN_COMMA,@CurrentToken
    BR Return
    CH TOKEN_COLON,@CurrentToken
    BS Return
    DST PrintTab::NextItem,*SubroutineStack
    CALL CheckInternal
    BR Return
    CEQ TOKEN_COMMA,@CurrentToken
    BR CheckColon
    DST PrintTab::ToZone,*SubroutineStack

    CheckColon:
    CEQ TOKEN_COLON,@CurrentToken
    BR Return
    DST PrintTab::NewRow,*SubroutineStack

    Return:
    RTN
.endproc

;; Makes the block of a file, with the name in the statement.
;; In: $17 = the file's number
;; Out: $04 = the block
.proc MakeFileBlock
    BlockSize = $02
    BlockSizeLow = $03
    FileBlock = $04
    PutPlace = $08
    FileNumber = $17

    XML PARSE_UP_TO
    .byte TOKEN_COMMA
    CEQ TYPE_STRING,@ValueType
    BR StringNumberError
    DST @StringLength,@BlockSize
    ADD 14,@BlockSizeLow
    XML PUSH_VALUE
    DST @BlockSize,@Fac
    XML MAKE_ROOM
    BS FileMemoryFull
    XML POP_VALUE
    DSUB @BlockSize,@SymbolsEnd
    DST @SymbolsEnd,@FileBlock
    DINC @FileBlock
    CLR RAM(@FileBlock)
    MOVE 13,RAM(@FileBlock),RAM(1(FileBlock))
    ST @BlockSizeLow,RAM(FILE_USED(FileBlock))
    ST @StringLength+1,@BlockSize
    ST @StringLength+1,RAM(FILE_NAME_LENGTH(FileBlock))
    ST @FileNumber,RAM(FILE_NUMBER(FileBlock))
    DST @FileBlock,@PutPlace
    DADD FILE_NAME,@PutPlace
    CLR @FileNumber
    XML DO_SCREEN
    .byte SCREEN_PUT
    RTN
.endproc

;; Ends a row of the screen, or a record of the file, which is written.
.proc EndRecord
    NextColumn = $03
    Options = $04
    FileBlock = $04
    Column = $06
    Width = $07
    PutPlace = $08
    StartColumn = $09
    OutputOffset = $17

    ST @Width,@NextColumn
    INC @NextColumn
    CZ @OutputOffset
    BS ToFile
    XML DO_SCREEN
    .byte SCREEN_BLANKS
    CLOG SCREEN_SIZE,@Options
    BR FindFile::ReturnSet
    CLOG SCREEN_AT,@Options
    BS ScrollScreen

    ; With AT, the next row follows, and the first one the last.
    DADD 4,@PutPlace
    CHE 3,@PutPlace
    BR FirstColumn
    DST 2,@PutPlace

    FirstColumn:
    ST 1,@Column
    RTN

    ScrollScreen:
    XML SCROLL_SCREEN
    ST 1,@Column
    BR StartScreen::SetRow

    ToFile:
    CLOG PAB_VARIABLE,RAM(FILE_FLAGS(FileBlock))
    BR Write
    ST @Width,@NextColumn
    INC @NextColumn
    XML DO_SCREEN
    .byte SCREEN_BLANKS

    Write:
    DEC @Column
    ST @Column,RAM(FILE_COUNT(FileBlock))
    CLR RAM(FILE_USED(FileBlock))
    CALL DoFileOperation
    .byte PAB_WRITE
    CLR @StartColumn
    BR StartRecord::SetPlace
.endproc

;; Starts or goes on with a file's record.
;; Out: $06 = the next column, $07 = the record's length, $08 = the address of the place
.proc StartRecord
    FileBlock = $04
    Column = $06
    Width = $07
    PutPlace = $08
    StartColumn = $09
    OutputOffset = $17

    CLR @OutputOffset
    ST RAM(FILE_LENGTH(FileBlock)),@Width
    ST RAM(FILE_USED(FileBlock)),@StartColumn

    SetPlace:
    ST @StartColumn,@Column
    INC @Column
    CLR @PutPlace
    DADD RAM(FILE_BUFFER(FileBlock)),@PutPlace
    RTN
.endproc

;; Puts a string on the screen or in the record, on more than one row when it is too long.
;; In: Fac = the string's value
.proc PutString
    PartLength = $02
    FirstColumn = $03
    Column = $06
    Width = $07

    ST @StringLength+1,@StringSize

    NextPart:
    CZ @StringSize
    BS Return

    NextRow:
    ST @Column,@FirstColumn

    PutPart:
    ST @Width,@PartLength
    SUB @Column,@PartLength
    INC @PartLength
    CHE @StringSize,@PartLength
    BS AllFits
    CEQ 1,@FirstColumn
    BS PutIt
    CALL EndRecord
    BR NextRow
    RTN

    AllFits:
    ST @StringSize,@PartLength

    PutIt:
    SUB @PartLength,@StringSize
    ADD @PartLength,@Column
    XML DO_SCREEN
    .byte SCREEN_PUT

    More:
    BR NextPart

    Return:
    RTN
.endproc

;; Gets ready to print on the screen's last row.
;; Out: $17 = the screen's offset, $06 = the column, $07 = the width, $08 = the address of
;; the column's place on the row
.proc StartScreen
    Options = $04
    Column = $06
    Width = $07
    PutPlace = $08
    StartColumn = $09
    OutputOffset = $17

    CLR @Options
    ST SCREEN_OFFSET,@OutputOffset
    ST 1,@Column
    CH 2,@ScreenColumn
    BR HasColumn
    ST @ScreenColumn,@Column
    DECT @Column

    HasColumn:
    ST SCREEN_COLUMNS - 4,@Width

    SetRow:
    ST @Column,@StartColumn
    CLR @PutPlace
    DADD InputRow+1,@PutPlace
    RTN
.endproc

;; Has a file's device do an operation, or shows an I/O error. The byte after the call is the operation.
.proc DoFileOperation
    FileBlock = $04
    Operation = $56

    FETCH @Operation
    ST @Operation,RAM(FILE_OPERATION(FileBlock))

    Do:
    CALL TryFileOperation
    BR OpenError::IoError
    RTN
.endproc

;; Has a file's device do the operation in its block.
;; Out: condition = set when it worked, and clear after an error or without the device
.proc TryFileOperation
    FileBlock = $04
    NamePlace = $56

    ST SCREEN_OFFSET,RAM(FILE_OFFSET(FileBlock))
    MOVE 30,@Fac,RAM(SavedScratchpad)
    DST @FileBlock,@NamePlace
    DADD FILE_NAME_LENGTH,@NamePlace
    AND .lobyte(~PAB_ERROR),RAM(FILE_FLAGS(FileBlock))
    CALL CallDevice
    .byte LIST_DEVICES
    MOVE 30,RAM(SavedScratchpad),@Fac
    BS Return
    CLOG PAB_ERROR,RAM(FILE_FLAGS(FileBlock))

    Return:
    RTNC
.endproc

;; Drops the block of a file that couldn't be opened, and shows the I/O error.
;; Entry: IoError = without dropping the block; IoError2 = always as an error
.proc OpenError
    ReturnAddress = $8A

    CALL DropFileBlock

    IoError:
    ; DSK1.LOAD doesn't have to be there when Extended BASIC starts.
    MOVE 2,ROM(CommandBranches::AtMissingLoad),RAM(IoReturn)
    DCEQ RAM(IoReturn),@ReturnAddress
    BR NotLoading
    ST ONE_ADDRESS,@SubroutineStack
    RTN

    NotLoading:
    ; An error when all the files are closed is only a warning, so that the others are closed too.
    SUB 4,@SubroutineStack
    DCEQ CloseNext::Finished,*SubroutineStack
    BR Stop
    CALL EditorBranches::ToShowWarning
    .byte ERROR_IO_WARNING
    RTN

    Stop:
    ADD 4,@SubroutineStack

    IoError2:
    CALL EditorBranches::ToShowError
    .byte ERROR_IO
.endproc

.proc StringNumberError
    CALL EditorBranches::ToShowError
    .byte ERROR_MISMATCH
.endproc

.proc FileImageError
    CALL EditorBranches::ToShowError
    .byte ERROR_IMAGE
.endproc

.proc FileMemoryFull
    CALL EditorBranches::ToShowError
    .byte ERROR_MEMORY_FULL
.endproc

.proc FileBadValue
    CALL EditorBranches::ToShowError
    .byte ERROR_VALUE
.endproc

.proc FileInputError
    CALL EditorBranches::ToShowError
    .byte ERROR_INPUT_WARNING
.endproc

.proc DataError
    CALL EditorBranches::ToShowError
    .byte ERROR_DATA
.endproc

.proc FileError
    CALL EditorBranches::ToShowError
    .byte ERROR_FILE
.endproc

.proc FileProtectionError
    CALL EditorBranches::ToShowError
    .byte ERROR_PROTECTED
.endproc

.proc FileImproperName
    CALL EditorBranches::ToShowError
    .byte ERROR_IMPROPER_NAME
.endproc

;; Reads a variable's name from the statement and finds its value.
.proc ReadVariable
    CHE FIRST_TOKEN,@CurrentToken
    BS BadOpen::SyntaxError
    XML READ_NAME
    XML FIND_VALUE
    RTN
.endproc

    .res 19, 0

; The next GROM.
.org $A000

;; Branches for the other GROMs. The first instruction is where a subprogram of CALL comes back to: the one that ends it
;; drops the return address in the ROM's call, and the program goes on.
.proc StatementBranches
    XML CONTINUE_BASIC

    ToCopyDataString:
    BR CopyDataString

    ToRunStatements:
    BR RunStatements

    ToReadLineToken:
    BR ReadLineToken

    ToFindDataLine:
    BR FindDataLine

    ToPutThisLine:
    BR PutThisLine

    ToRunFrom:
    BR RunFrom

    ToKeepPlace:
    BR StopAtBreak::KeepPlace

    ToDropFunction:
    BR DropFunction

    ToConvertItem:
    BR ConvertItem

    ToDropStackEntry:
    BR DropStackEntry

    ToStringToNumber:
    BR StringToNumber

    ToStartRandom:
    BR StartRandom

    Unused3:
    BR Unused3

    ToEndCall:
    BR RestoreColumn::EndCall

    ToSetSpriteColor:
    BR SetSpriteColor

    ToClearBreakpoints:
    BR ClearBreakpoints

    Unused1:
    BR Unused1

    Unused2:
    BR Unused2
.endproc

;; The subprograms of CALL, in this GROM and the last one.
SoundEntry:
    subprogramentry ClearEntry, "SOUND", CallSound

ClearEntry:
    subprogramentry ColorEntry, "CLEAR", CallClear

ColorEntry:
    subprogramentry GcharEntry, "COLOR", CallColor

GcharEntry:
    subprogramentry HcharEntry, "GCHAR", CallGchar

HcharEntry:
    subprogramentry VcharEntry, "HCHAR", CallHchar

VcharEntry:
    subprogramentry CharEntry, "VCHAR", CallVchar

CharEntry:
    subprogramentry KeyEntry, "CHAR", CallChar

KeyEntry:
    subprogramentry JoystEntry, "KEY", CallKey

JoystEntry:
    subprogramentry ScreenEntry, "JOYST", CallJoyst

ScreenEntry:
    subprogramentry VersionEntry, "SCREEN", CallScreen

VersionEntry:
    subprogramentry ErrEntry, "VERSION", CallVersion

ErrEntry:
    subprogramentry SpriteEntry, "ERR", CallErr

;; Runs the program, or the statements of a typed line, with the ROM. The ROM asks <ServeRom> for what it doesn't do
;; itself, and calls GPL by the table after <ProgramServices>.
.proc RunStatements
    CZ @ProgramRuns
    BS RunFrom::Typed

    ; The program starts with its first line, whose entry is the table's last, or with RUN's.
    DST RAM(RunLine),@LinePointer
    DINCT @LinePointer
    CALL StartRandom
.endproc

.proc RunFrom
    ST 3,@ScreenColumn
    BR Start

    Typed:
    DST CrunchBuffer,@ProgramPointer

    Start:
    DST ServeRom,@BasicServices
    DST ProgramServices,@GplRoutines
    XML RUN_PROGRAM
.endproc

;; What the ROM wants from GPL, by its number.
.proc ServeRom
    CASE @BasicRequest
    BR Ended
    BR StopAtBreak
    BR Trace
    BR ShowRomError
    BR Warning
    BR OnError
    BR CallFunction
    BR OnBreak
    BR JoinStrings
    BR OnWarning
    BR CallDeviceSubprogram

    Warning:
    ; A number that is too large only gives a warning.
    CH SUBROUTINE_LIMIT,@SubroutineStack
    BS StackOverflow
    CALL EditorBranches::ToShowWarning
    .byte ERROR_OVERFLOW
    BR GoOn

    Ended:
    CZ @ProgramRuns
    BR ProgramEnded
    CALL CommandBranches::ToLoadScreen
    B CommandBranches::ToRestart

    ProgramEnded:
    CALL EditorBranches::ToShowError
    .byte ERROR_READY

    Trace:
    ; TRACE shows the line's number between < and >.
    CLR @ScreenPlace
    ST @ScreenColumn,@ScreenPlace+1
    DADD InputRow-1,@ScreenPlace
    DCH InputRow+24,@ScreenPlace
    BR PutTrace
    XML SCROLL_SCREEN
    DST InputRow+2,@ScreenPlace

    PutTrace:
    ST '<' + SCREEN_OFFSET,RAM(@ScreenPlace)
    DINC @ScreenPlace
    CALL PutThisLine
    ST '>' + SCREEN_OFFSET,RAM(@ScreenPlace)
    DSUB InputRow-2,@ScreenPlace
    ST @ScreenPlace+1,@ScreenColumn

    GoOn:
    DCLR @BasicError
    XML RETURN_TO_ROM
.endproc

;; BREAK, or a breakpoint: what CON needs is kept.
.proc StopAtBreak
    CZ @ProgramRuns
    BS Show
    DST @LinePointer,@Fac+8
    DDECT @Fac+8

    ; The breakpoint goes from the line.
    CALL ClearBreakpoint
    SCAN

    StopHere:
    DST @ProgramPointer,RAM(BreakPlace)

    KeepPlace:
    DST @LinePointer,RAM(BreakLine)
    DST @ValueStack,RAM(BreakStack)
    DST @CrunchCount,RAM(BreakCrunchCount)
    DST @LastCall,RAM(BreakCall)
    ST @BasicFlags,RAM(BreakFlags)
    AND FLAG_NUMBER | FLAG_NO_WARNING | $60,RAM(BreakFlags)

    Show:
    CALL EditorBranches::ToShowError
    .byte ERROR_BREAK
.endproc

;; The statements and functions that are in GPL, for the ROM: a token's entry in its tables has the place here.
.proc ProgramServices
    BR ToFunctionRec
    BR StatementBreak
    BR StatementUnbreak
    BR StatementTrace
    BR StatementUntrace
    BR ToStatementRead
    BR ToStatementPrint
    BR ToCommandRun
    BR ToStatementLinput
    BR ToStatementRestore
    BR StatementRandomize
    BR ToStatementInput
    BR ToStatementOpen
    BR ToStatementClose
    BR FunctionPi
    BR FunctionMax
    BR FunctionMin
    BR FunctionRpt
    BR ToStatementAccept
    BR ToFunctionEof
    BR FunctionAsc
    BR FunctionPos
    BR FunctionVal
    BR FunctionStr
    BR FunctionSeg
    BR ToStatementDelete
    BR ToStatementDisplay
    BR FunctionLen
    BR FunctionChr
    BR FunctionRnd

    ToFunctionEof:
    B FileBranches::ToFunctionEof

    ToCommandRun:
    B CommandBranches::ToCommandRun

    ToFunctionRec:
    B FileBranches::ToFunctionRec

    ToStatementRead:
    B FileBranches::ToStatementRead

    ToStatementPrint:
    B FileBranches::ToStatementPrint

    ToStatementRestore:
    B FileBranches::ToStatementRestore

    ToStatementInput:
    B FileBranches::ToStatementInput

    ToStatementOpen:
    B FileBranches::ToStatementOpen

    ToStatementClose:
    B FileBranches::ToStatementClose

    ToStatementAccept:
    B FileBranches::ToStatementAccept

    ToStatementDisplay:
    B FileBranches::ToStatementDisplay

    ToStatementDelete:
    B FileBranches::ToStatementDelete

    ToStatementLinput:
    B FileBranches::ToStatementLinput
.endproc

;; ON WARNING, with PRINT, STOP or NEXT.
.proc OnWarning
    XML GET_TOKEN
    CEQ TOKEN_PRINT,@CurrentToken
    BR NotPrint
    AND .lobyte(~(FLAG_NO_WARNING | FLAG_STOP_WARNING)),@BasicFlags
    B Next

    NotPrint:
    CEQ TOKEN_STOP,@CurrentToken
    BR NotStop
    AND .lobyte(~FLAG_NO_WARNING),@BasicFlags
    OR FLAG_STOP_WARNING,@BasicFlags
    BR Next

    NotStop:
    CEQ TOKEN_NEXT,@CurrentToken
    BR SyntaxError
    OR FLAG_NO_WARNING,@BasicFlags
    AND .lobyte(~FLAG_STOP_WARNING),@BasicFlags

    Next:
    XML GET_TOKEN

    CheckEnd:
    CALL EditorBranches::ToCheckStatementEnd
    BR SyntaxError
    DCLR @BasicError
    XML CONTINUE_BASIC
.endproc

;; ON ERROR, with STOP or a line's number.
.proc OnError
    ReadWord = $58

    XML GET_TOKEN
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR NotLine
    XML GET_TOKEN
    ST @CurrentToken,@Fac
    XML GET_TOKEN
    ST @CurrentToken,@Fac+1
    DST @LastLine,@ValueType
    DSUB 3,@ValueType

    FindLine:
    CALL FileBranches::ToReadNumberAt
    .byte ValueType
    DCEQ @ReadWord,@Fac
    BS Found
    DCH @FirstLine,@ValueType
    BR LineNotFound
    DSUB 4,@ValueType
    BR FindLine

    Found:
    DINCT @ValueType
    DST @ValueType,RAM(ErrorLine)
    BR Next

    NotLine:
    CEQ TOKEN_STOP,@CurrentToken
    BR SyntaxError
    DCLR RAM(ErrorLine)

    Next:
    BR OnWarning::Next
.endproc

;; ON BREAK, with STOP or NEXT.
.proc OnBreak
    XML GET_TOKEN
    CEQ TOKEN_STOP,@CurrentToken
    BR NotStop
    AND .lobyte(~FLAG_NO_BREAK),@BasicFlags
    B Next

    NotStop:
    CEQ TOKEN_NEXT,@CurrentToken
    BR SyntaxError
    OR FLAG_NO_BREAK,@BasicFlags

    Next:
    BR OnWarning::Next
.endproc

;; A CALL of a subprogram that is neither the program's nor in the lists here: the devices are asked.
;; In: $59 = the length of its name
.proc CallDeviceSubprogram
    NamePlace = $56
    NameSize = $59

    CZ @RunsInRam
    BR SubprogramNotFound
    DSRL @NameSize,8
    DSUB @NameSize,@ProgramPointer
    DDEC @ProgramPointer
    DST @ProgramPointer,@NamePlace
    CALL CallDevice
    .byte LIST_SUBPROGRAMS
    BR OnWarning::CheckEnd
    BR SubprogramNotFound
.endproc

.proc FunctionPi
    MOVE 8,ROM(Pi),@Fac
    XML CONTINUE_BASIC
.endproc

;; 3.14159265359.
Pi:
    .byte $40, $03, $0E, $0F, $5C, $41, $23, $5A

;; MAX: the larger one of two numbers.
.proc FunctionMax
    CALL ReadTwoNumbers
    GT
    BR Return

    Second:
    MOVE 8,@Arg,@Fac

    Return:
    XML CONTINUE_BASIC
.endproc

.proc FunctionMin
    CALL ReadTwoNumbers
    GT
    BR FunctionMax::Second
    XML CONTINUE_BASIC
.endproc

;; Reads the two arguments of MAX and MIN, and compares them.
.proc ReadTwoNumbers
    CALL ReadFirstArgument
    CH LAST_NUMBER,@ValueType
    BS StatementMismatchError
    XML PUSH_VALUE
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CH LAST_NUMBER,@ValueType
    BS StatementMismatchError
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_RIGHT_PARENTHESIS
    MOVE 8,@Fac,@Arg
    XML POP_VALUE
    XML FLOAT_COMPARE
    RTN
.endproc

;; Gives RND its first numbers, the same in every run.
.proc StartRandom
    MOVE 10,ROM(RandomStart),RAM(RandomHigh)
    RTN
.endproc

;; The first numbers of RND.
RandomStart:
    .byte $42, $03, $23, $15, $00
    .byte $43, $02, $3E, $2A, $17

;; RND: the next number of a sequence, from two parts of seven digits each, that are multiplied by two others.
.proc FunctionRnd
    MOVE 5,RAM(RandomLow),@Fac
    CLR @StringAddress+1
    DCLR @StringLength
    XML PUSH_VALUE
    MOVE 8,ROM(MultiplierLow),@Arg
    XML FLOAT_MULTIPLY
    MOVE 8,ROM(IncrementLow),@Arg
    XML FLOAT_ADD
    XML PUSH_VALUE
    MOVE 8,ROM(TenMillionth),@Arg
    XML FLOAT_MULTIPLY
    CALL GreatestInteger
    XML PUSH_VALUE
    MOVE 8,ROM(TenMillion),@Arg
    XML FLOAT_MULTIPLY
    DSUB 8,@ValueStack
    XML SUBTRACT_FROM_STACK
    MOVE 5,@Fac,RAM(RandomLow)
    XML PUSH_VALUE
    MOVE 5,RAM(RandomHigh),@Fac
    CLR @StringAddress+1
    DCLR @StringLength
    MOVE 8,ROM(MultiplierLow),@Arg
    XML FLOAT_MULTIPLY
    DADD 8,@ValueStack
    XML PUSH_VALUE
    DSUB 24,@ValueStack
    XML POP_VALUE
    DADD 32,@ValueStack
    MOVE 8,ROM(MultiplierHigh),@Arg
    XML FLOAT_MULTIPLY
    XML ADD_FROM_STACK
    MOVE 8,ROM(IncrementHigh),@Arg
    XML FLOAT_ADD
    XML ADD_FROM_STACK
    DSUB 16,@ValueStack
    XML PUSH_VALUE
    MOVE 8,ROM(TenMillionth),@Arg
    XML FLOAT_MULTIPLY
    CALL GreatestInteger
    MOVE 8,ROM(TenMillion),@Arg
    XML FLOAT_MULTIPLY
    XML SUBTRACT_FROM_STACK
    MOVE 5,@Fac,RAM(RandomHigh)
    MOVE 8,ROM(TenMillionth),@Arg
    XML FLOAT_MULTIPLY
    XML PUSH_VALUE
    DADD 8,@ValueStack
    XML POP_VALUE
    XML FLOAT_MULTIPLY
    XML FLOAT_MULTIPLY
    XML ADD_FROM_STACK
    XML CONTINUE_BASIC
.endproc

;; RND's number of 14 digits is multiplied by 14389820420821 and 21132486540519 is added. The numbers here are the two
;; halves of these, of seven digits: this one is 1438982.
MultiplierHigh:
    .byte $43, $01, $2B, $59, $52, $00, $00, $00

;; 420821.
MultiplierLow:
    .byte $42, $2A, $08, $15, $00, $00, $00, $00

;; 2113248.
IncrementHigh:
    .byte $43, $02, $0B, $20, $30, $00, $00, $00

;; 6540519.
IncrementLow:
    .byte $43, $06, $36, $05, $13, $00, $00, $00

;; 10000000, which makes a number of what is left of a half.
TenMillion:
    .byte $43, $0A, $00, $00, $00, $00, $00, $00

;; 0.0000001, which takes a half from a number.
TenMillionth:
    .byte $3C, $0A, $00, $00, $00, $00, $00, $00

;; RANDOMIZE, with a number, or with the console's random numbers, whose seed goes on while a key is awaited.
.proc StatementRandomize
    CALL EditorBranches::ToCheckStatementEnd
    BS FromWaiting

    ; The number gives the two parts.
    XML PARSE_UP_TO
    .byte TOKEN_TAIL_REMARK
    CALL CheckNumber
    DCZ @Fac
    BS ZeroStart
    ST $46,@Fac
    XML PUSH_VALUE
    MOVE 8,ROM(TenMillionth),@Arg
    XML FLOAT_MULTIPLY
    CALL GreatestInteger
    MOVE 5,@Fac,RAM(RandomHigh)
    MOVE 8,ROM(TenMillion),@Arg
    XML FLOAT_MULTIPLY
    XML SUBTRACT_FROM_STACK
    MOVE 5,@Fac,RAM(RandomLow)
    XML CONTINUE_BASIC

    ZeroStart:
    DST @Fac,RAM(RandomHigh)
    DST @Fac,RAM(RandomLow)
    XML CONTINUE_BASIC

    FromWaiting:
    ; Without a number, it depends on how long the editor has waited for keys.
    DST $4201,@Fac
    CLR @StringAddress
    CALL PutRandomPart
    .dbyt RandomLow
    CALL PutRandomPart
    .dbyt RandomHigh
    XML CONTINUE_BASIC
.endproc

;; Puts one of the parts, whose address is after the call.
.proc PutRandomPart
    FETCH @Fac+8
    FETCH @Fac+9
    RAND $63
    ST @RandomByte,@ValueType
    SRL @ValueType,2
    RAND $63
    ST @RandomByte,@Fac+3
    SRL @Fac+3,2
    MOVE 5,@Fac,RAM(@Fac+8)
    RTN
.endproc

;; Stops when the value isn't a number.
.proc CheckNumber
    CEQ TYPE_STRING,@ValueType
    BS StatementMismatchError

    Return:
    RTN
.endproc

;; The number 1.
OneNumber:
    .byte $40, $01, $00, $00, $00, $00, $00, $00

;; Makes a string of an item of DATA.
.proc CopyDataString
    CopyFrom = $54
    CopyCount = $56
    CopyTo = $58

    CLR @StringLength
    DST @StringLength,@StringSize
    ST @RamTop,@Fac+8

    GetSpace:
    XML GET_STRING_SPACE

    Copy:
    DST TEMPORARY_STRING,@Fac
    DST @NewString,@StringAddress
    DST STRING_WORD,@ValueType

    CopyCharacters:
    DCZ @StringSize
    BS Return
    CZ @Fac+8
    BR FromRam
    MOVE @StringSize,RAM(@StringSource),RAM(@NewString)
    RTN

    FromRam:
    DST @StringSize,@CopyCount
    DST @NewString,@CopyTo
    DST @StringSource,@CopyFrom
    XML RAM_TO_VDP

    Return:
    RTN
.endproc

;; Makes a string that belongs to no variable of characters in VDP RAM.
;; In: StringSource = the characters, StringSize = their count
.proc CopyVdpString
    CLR @Fac+8
    BR CopyDataString::GetSpace
.endproc

;; Pushes a string, or stops when the value is a number.
.proc PushString
    CEQ TYPE_STRING,@ValueType
    BR StatementMismatchError
    XML PUSH_VALUE
    RTN
.endproc

;; &: joins two strings.
.proc JoinStrings
    RightAddress = $60
    RightLength = $62
    JoinPlace = $64
    RestLength = $68

    CLR @BasicRequest
    CALL PushString
    XML PARSE_UP_TO
    .byte TOKEN_CONCATENATE
    CEQ TYPE_STRING,@ValueType
    BR StatementMismatchError
    DST @StringLength,@StringSize
    DADD RAM(6(ValueStack)),@StringSize

    ; What is over 255 characters goes, with a warning.
    DCH 255,@StringSize
    BR HasLength
    DST 255,@StringSize
    CALL EditorBranches::ToShowWarning
    .byte ERROR_TRUNCATED

    HasLength:
    DST @StringSize,@RestLength
    XML PUSH_VALUE
    XML GET_STRING_SPACE
    XML POP_VALUE
    MOVE 8,@Fac,@Arg
    XML POP_VALUE
    DST @StringAddress,@StringSource
    DST @StringLength,@StringSize
    CLR @Fac+8
    CALL CopyDataString::Copy
    DCZ @RightLength
    BS Return
    DST @NewString,@JoinPlace
    DADD @StringLength,@JoinPlace
    DSUB @StringLength,@RestLength
    BS Return
    MOVE @RestLength,RAM(@RightAddress),RAM(@JoinPlace)
    DADD @RestLength,@StringLength

    Return:
    XML CONTINUE_BASIC
.endproc

;; SEG$: a part of a string.
.proc FunctionSeg
    PartEnd = $56
    PartStart = $5E

    CALL ReadFirstArgument
    CALL PushString
    XML DO_TASK
    .byte TASK_ARGUMENT
    CALL TakeWord
    DCZ @Fac
    BS StatementBadValue
    XML PUSH_VALUE
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_RIGHT_PARENTHESIS
    CALL TakeWord
    DST @Fac,@Arg
    XML POP_VALUE
    DST @Fac,@PartStart
    XML POP_VALUE
    DST @PartStart,@PartEnd

    ; The part has to be in the string.
    DCH @StringLength,@PartEnd
    BS Nothing
    DADD @Arg,@PartEnd
    DSUB @StringLength,@PartEnd
    DDEC @PartEnd
    DCGE 0,@PartEnd
    BR HasLength
    DST @StringLength,@Arg
    DSUB @PartStart,@Arg
    DINC @Arg

    HasLength:
    DST @Arg,@StringSize
    XML PUSH_VALUE
    XML GET_STRING_SPACE
    XML POP_VALUE
    DST @StringAddress,@StringSource
    DADD @PartStart,@StringSource
    DDEC @StringSource
    DST @StringSize,@StringLength
    CLR @Fac+8
    CALL CopyDataString::Copy
    XML CONTINUE_BASIC

    Nothing:
    DCLR @Arg
    BR HasLength
.endproc

;; LEN: a string's length.
.proc FunctionLen
    CALL ReadArgument
    BR StatementMismatchError
    DST @StringLength,@Fac

    ReturnInteger:
    XML TO_FLOAT
    XML CONTINUE_BASIC
.endproc

;; CHR$: the string of a character's code.
.proc FunctionChr
    CALL ReadArgument
    CALL TakeWord
    DST 1,@StringSize
    ST @Fac+1,RAM(OneCharacter)
    DST OneCharacter,@StringSource
    CALL CopyVdpString
    DST 1,@StringLength
    XML CONTINUE_BASIC
.endproc

;; ASC: the code of a string's first character.
.proc FunctionAsc
    CALL ReadArgument
    BR StatementMismatchError
    CZ @StringLength+1
    BS StatementBadArgument
    ST RAM(@StringAddress),@Fac+1
    CLR @Fac
    BR FunctionLen::ReturnInteger
.endproc

;; STR$: a number as a string.
.proc FunctionStr
    TextPlace = $55
    TextLength = $56

    CALL ReadArgument
    BS StatementMismatchError
    CLR @TextPlace
    XML NUMBER_TO_STRING

    ; The space of a number that isn't negative goes.
    CEQ ' ',*TextPlace
    BR NoSpace
    INC @TextPlace
    DEC @TextLength

    NoSpace:
    CLR @StringSize
    ST @TextLength,@StringSize+1
    MOVE @StringSize,*TextPlace,RAM(SavedScratchpad)
    DST SavedScratchpad,@StringSource
    CALL CopyVdpString
    DST @StringSize,@StringLength
    XML CONTINUE_BASIC
.endproc

;; VAL: the number that a string has.
.proc FunctionVal
    CALL ReadArgument
    BR StatementMismatchError
    CZ @StringLength+1
    BS StatementBadArgument
    CALL StringToNumber
    BS StatementBadArgument
    XML CONTINUE_BASIC
.endproc

;; Reads a function's argument in parentheses.
;; Out: Fac = the value, condition = set for a string
.proc ReadArgument
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR SyntaxError
    XML PARSE_UP_TO
    .byte $FF
    CEQ TYPE_STRING,@ValueType
    RTNC
.endproc

;; Makes a string a number.
;; Out: Fac = the number, condition = set when there is none
.proc StringToNumber
    ConversionError = $54
    TextPlace = $56

    ; The spaces before and after it don't count.
    DST @StringAddress,@StringSource
    DADD @StringLength,@StringSource
    DST @StringLength,@StringSize
    DINC @StringSize

    DropSpaces:
    DDEC @StringSource
    DDEC @StringSize
    BS Bad
    CEQ ' ',RAM(@StringSource)
    BS DropSpaces
    DINC @StringSize
    XML PUSH_VALUE
    XML GET_STRING_SPACE
    XML POP_VALUE
    DST @StringAddress,@StringSource
    CLR @Fac+8
    CALL CopyDataString::CopyCharacters
    DADD @NewString,@StringSize
    DDEC @StringSize
    ST ' ',RAM(@StringSize)
    DST @NewString,@TextPlace

    SkipSpaces:
    CEQ ' ',RAM(@TextPlace)
    BR Convert
    DINC @TextPlace

    MoreSpaces:
    BR SkipSpaces

    Convert:
    CLR @ValueType
    CLR @ConversionError
    XML TO_NUMBER
    DCEQ @StringSize,@TextPlace
    BS ConvertItem::CheckOverflow

    Bad:
    CEQ @0,@0
    RTNC
.endproc

;; POS: the place of a string in another one.
.proc FunctionPos
    SoughtAddress = $60
    SoughtLength = $63
    CharactersLeft = $64

    CALL ReadFirstArgument
    CALL PushString
    XML DO_TASK
    .byte TASK_ARGUMENT
    CALL PushString
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_RIGHT_PARENTHESIS
    CALL TakeWord
    DCZ @Fac
    BS StatementBadValue
    DST @Fac,@StringSize
    DDEC @StringSize
    XML POP_VALUE
    MOVE 8,@Fac,@Arg
    XML POP_VALUE
    CZ @StringLength+1
    BS NotFound
    CH @StringSize+1,@StringLength+1
    BR NotFound
    CZ @SoughtLength
    BS Found

    ; The search starts at the place of the third argument.
    DADD @StringSize,@StringAddress
    SUB @StringSize+1,@StringLength+1

    NextPlace:
    CHE @SoughtLength,@StringLength+1
    BR NotFound
    DST @StringAddress,@Fac
    DST @SoughtAddress,@Arg
    ST @SoughtLength,@CharactersLeft

    Compare:
    CEQ RAM(@Fac),RAM(@Arg)
    BR NotHere
    DINC @Fac
    DINC @Arg
    DEC @CharactersLeft

    MoreCompare:
    BR Compare

    Found:
    INC @StringSize+1

    Return:
    DST @StringSize,@Fac
    BR FunctionLen::ReturnInteger

    NotHere:
    INC @StringSize+1
    DEC @StringLength+1
    DINC @StringAddress

    MorePlaces:
    BR NextPlace

    NotFound:
    CLR @StringSize+1
    BR Return
.endproc

;; RPT$: a string again and again.
.proc FunctionRpt
    CALL ReadFirstArgument
    CALL PushString
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_RIGHT_PARENTHESIS
    CALL TakeWord
    DMUL RAM(6(ValueStack)),@Fac
    DCZ @Fac+1
    BS HasLength

    ; What is over 255 characters goes, with a warning.
    CALL EditorBranches::ToShowWarning
    .byte ERROR_TRUNCATED
    DST 255,@ValueType

    HasLength:
    DST @ValueType,@StringSize
    XML GET_STRING_SPACE
    XML POP_VALUE
    DST @StringLength,@Arg
    DCZ @StringSize
    BR FirstCopy
    DCLR @Arg

    FirstCopy:
    DEX @Arg,@StringSize
    DST @StringAddress,@StringSource
    CLR @Fac+8
    CALL CopyDataString::Copy
    DST @Arg,@StringLength

    NextCopy:
    DSUB @StringSize,@Arg
    DCZ @Arg
    BS StatementTrace::Return
    DADD @StringSize,@NewString
    DCH @Arg,@StringSize
    BR CopyIt
    DST @Arg,@StringSize

    CopyIt:
    MOVE @StringSize,RAM(@StringSource),RAM(@NewString)

    MoreCopies:
    BR NextCopy
.endproc

.proc StatementTrace
    OR FLAG_TRACE,@BasicFlags

    Return:
    XML CONTINUE_BASIC
.endproc

.proc StatementUntrace
    AND .lobyte(~FLAG_TRACE),@BasicFlags
    XML CONTINUE_BASIC
.endproc

;; BREAK: stops the program, or sets breakpoints in lines.
.proc StatementBreak
    ST $FF,@Arg
    CALL EditorBranches::ToCheckStatementEnd
    BR StatementUnbreak::NextLine
    DDEC @ProgramPointer
    CZ @ProgramRuns
    BR StopAtBreak::StopHere

    ProgramOnly:
    CALL EditorBranches::ToShowError
    .byte ERROR_PROGRAM_ONLY
.endproc

;; UNBREAK: takes the breakpoints from lines, or from all.
.proc StatementUnbreak
    ReadWord = $58
    EntryPlace = $5E

    CLR @Arg
    CALL EditorBranches::ToCheckStatementEnd
    BS AllLines

    NextLine:
    CALL ReadLineToken
    DST @LastLine,@EntryPlace
    DSUB 3,@EntryPlace

    FindLine:
    DCHE @FirstLine,@EntryPlace
    BR NotThere
    CALL FileBranches::ToReadNumberAt
    .byte EntryPlace
    DCEQ @Fac,@ReadWord
    BS Found
    DSUB 4,@EntryPlace

    MoreLines:
    BR FindLine

    Found:
    ; A breakpoint is the first bit of the line's number.
    CZ @RamTop
    BS InVdp
    AND .lobyte(~BREAKPOINT),@ReadWord
    CZ @Arg
    BS PutInRam
    OR BREAKPOINT,@ReadWord

    PutInRam:
    CALL CommandBranches::ToWriteProgram
    .byte EntryPlace, ReadWord, 1
    B CheckEnd

    InVdp:
    AND .lobyte(~BREAKPOINT),RAM(@EntryPlace)
    CZ @Arg
    BS CheckEnd
    OR BREAKPOINT,RAM(@EntryPlace)

    CheckEnd:
    CALL EditorBranches::ToCheckStatementEnd
    BS Return
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA

    More:
    BR NextLine

    NotThere:
    CALL EditorBranches::ToShowWarning
    .byte ERROR_LINE_WARNING
    BR CheckEnd

    AllLines:
    CALL ClearBreakpoints

    Return:
    XML CONTINUE_BASIC
.endproc

;; Takes the breakpoints from all lines.
.proc ClearBreakpoints
    DST @FirstLine,@Fac+8

    Next:
    CALL ClearBreakpoint
    DADD 4,@Fac+8
    DCH @LastLine,@Fac+8
    BR Next
    RTN
.endproc

;; Takes the breakpoint from a line.
;; In: $52 = the line's place in the line number table
.proc ClearBreakpoint
    ReadWord = $58

    CALL FileBranches::ToReadNumberAt
    .byte Fac+8
    CALL CommandBranches::ToWriteProgram
    .byte Fac+8, ReadWord, 1
    RTN
.endproc

;; Calls a function that DEF has made: its parameter gets a symbol before all the others, and the expression is
;; evaluated.
.proc CallFunction
    SavedPlaces = $00
    ScanFlags = $16
    NameSize = $59
    EmptyName = $5E
    FunctionPlace = $64
    RamTopLow = $85

    CZ @ProgramRuns
    BR InProgram
    CZ @RamTopLow
    BR StatementBreak::ProgramOnly

    InProgram:
    CLR @StringLength+1
    DCLR @BasicError
    CLR @EmptyName
    CLR @ValueType

    ; The argument.
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR HasArgument
    XML PUSH_VALUE
    XML PARSE_UP_TO
    .byte $FF
    MOVE 8,@Fac,@Arg
    XML POP_VALUE
    INC @StringLength+1

    HasArgument:
    ST @StringLength+1,@StringSource
    DST @Fac,@FunctionPlace
    XML PUSH_VALUE
    MOVE 8,@Arg,@Fac
    XML PUSH_VALUE
    ST RAM(@FunctionPlace),@ValueType
    ST @ValueType,@Fac+3
    AND SYMBOL_DIMENSIONS,@ValueType

    ; The DEF has to have a parameter when there is an argument.
    CEQ @StringSource,@ValueType
    BR BadArgumentList

    ; The place in the program and the symbols go on the value stack.
    DST @ProgramPointer,@Fac
    ST TYPE_FUNCTION,@ValueType
    AND SYMBOL_STRING,@Fac+3
    DSUB 16,@ValueStack
    DST @SymbolTable,@StringAddress
    DST @SymbolsEnd,@StringLength
    XML PUSH_VALUE
    DADD 8,@ValueStack

    ; The program goes on at the DEF.
    DST RAM(6(FunctionPlace)),@ProgramPointer
    XML GET_TOKEN
    CH FUNCTION_LIMIT,@SubroutineStack
    BS StackOverflow
    MOVE 24,@SavedPlaces,RAM(SavedScratchpad)
    OR FLAG_PARAMETER,@BasicFlags
    ST SCAN_USE,@ScanFlags

    ; Without a parameter a symbol without a name stands for it.
    CEQ TOKEN_EQUAL,@CurrentToken
    BR Parameter
    CLR @NameSize
    CALL EditorBranches::ToEnterSymbol
    DDECT @ProgramPointer
    CLR RAM(2(ValueStack))
    BR ParameterEntered

    Parameter:
    CALL EditorBranches::ToEnterNextName

    ParameterEntered:
    XML GET_TOKEN
    AND .lobyte(~FLAG_PARAMETER),@BasicFlags
    MOVE 24,RAM(SavedScratchpad),@SavedPlaces

    ; The parameter's own type of entry, for what needs the symbols from here.
    ST TYPE_PARAMETER,RAM(-6(ValueStack))
    DST RAM(OuterSymbols),RAM(2(SymbolTable))

    ; The parameter gets the argument.
    DST @SymbolTable,@Fac
    XML FIND_VALUE
    MOVE 8,@Fac,@Fac+8
    XML POP_VALUE
    MOVE 8,@Fac,@Arg
    MOVE 8,@Fac+8,@Fac
    XML PUSH_VALUE
    MOVE 8,@Arg,@Fac
    CEQ TYPE_STRING,@ValueType
    BR ParameterSet
    DCEQ TEMPORARY_STRING,@Fac
    BS ParameterSet
    DST RAM(@Fac),@StringAddress

    ParameterSet:
    XML GET_TOKEN
    XML ASSIGN_VALUE

    ; The expression's value has to be of the function's type.
    XML PARSE_UP_TO
    .byte TOKEN_TAIL_REMARK
    CEQ TYPE_STRING,@ValueType
    BR IsNumber
    CZ RAM(3(ValueStack))
    BS StatementMismatchError
    BR TypeRight

    IsNumber:
    CZ RAM(3(ValueStack))
    BR StatementMismatchError

    TypeRight:
    CALL DropFunction
    DST RAM(8(ValueStack)),@ProgramPointer
    DDEC @ProgramPointer
    XML GET_TOKEN
    XML CONTINUE_BASIC
.endproc

;; Takes a function's entry from the value stack, and its parameter from the symbols.
.proc DropFunction
    StringOwner = $56

    DST @SymbolTable,@StringSource
    MOVE 4,RAM(4(ValueStack)),@SymbolTable
    CGE 0,RAM(@StringSource)
    BS Number

    ; The parameter's string belongs to no variable any more.
    DST RAM(6(StringSource)),@StringSource
    DCZ @StringSource
    BS StringFreed
    DST RAM(-3(StringSource)),@StringOwner
    DCHE @SymbolTable,@StringOwner
    BS StringFreed
    DCLR RAM(-3(StringSource))

    StringFreed:
    CEQ TYPE_STRING,@ValueType
    BR ToDrop
    DCHE @SymbolTable,@Fac
    BS ToDrop
    DCZ @StringAddress
    BS MakeTemporary
    DCLR RAM(-3(StringAddress))

    MakeTemporary:
    DST TEMPORARY_STRING,@Fac

    ToDrop:
    BR Drop

    Number:
    CZ @RamTop
    BS Drop
    DADD 8,@RamEnd

    Drop:
    DSUB 8,@ValueStack
    RTN
.endproc

;; Reads a volume of CALL SOUND.
;; Out: Fac = the sound chip's command in the second byte, without the generator
.proc ReadVolume
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL CheckNumber
    XML DO_TASK
    .byte TASK_INTEGER, 0
    .dbyt 30
    SRL @Fac+1,1
    OR $F0,@Fac+1
    RTN
.endproc

;; Finds the next DATA from a line on.
;; In: DataLine = the last byte of the line's entry in the line number table
;; Out: DataPointer = the first item, or 0 in its first byte
.proc FindDataLine
    ReadWord = $58

    DDEC @DataLine
    CALL FileBranches::ToReadProgramAt
    .byte DataLine
    DST @ReadWord,@DataPointer
    CALL FileBranches::ToFindDataStatement
    BR Return
    DDECT @DataLine
    DCEQ @FirstLine,@DataLine
    BS NoMore
    DDEC @DataLine
    BR FindDataLine

    NoMore:
    CLR @DataPointer

    Return:
    RTN
.endproc

;; Shows the number of the line that runs.
.proc PutThisLine
    CopyFrom = $54
    CopyCount = $56
    ReadWord = $58
    ShownNumber = $5E

    CZ @RunsInRam
    BR InRam
    DST RAM(-2(LinePointer)),@ShownNumber
    BR Show

    InRam:
    DST 2,@CopyCount
    DST @LinePointer,@CopyFrom
    DDECT @CopyFrom
    XML READ_PROGRAM_AT
    DST @ReadWord,@ShownNumber

    Show:
    AND .lobyte(~BREAKPOINT),@ShownNumber
    B EditorBranches::ToPutNumber
.endproc

;; Shows an error that the ROM has found.
.proc ShowRomError
    CASE @BasicError
    BR SyntaxError
    BR StatementMemoryFull
    BR StatementBadValue
    BR LineNotFound
    BR SyntaxError
    BR BadSubscript
    BR StatementMismatchError
    BR StackOverflow
    BR StatementBadArgument
    BR ReturnWithoutGosub
    BR BadArgumentList
    BR StatementNestingError
    BR StatementNextWithoutFor
    BR StatementImproperName
    BR BadArgumentList
    BR RecursiveCall
    BR SubprogramNotFound
    BR StatementBreak::ProgramOnly
    BR StatementNotInSubprogram
.endproc

;; Reads a line's number from the program.
;; Out: Fac = the number
.proc ReadLineToken
    CEQ TOKEN_LINE_NUMBER,@CurrentToken
    BR SyntaxError
    XML GET_TOKEN
    ST @CurrentToken,@Fac
    XML GET_TOKEN
    ST @CurrentToken,@Fac+1
    XML GET_TOKEN
    RTN
.endproc

;; Makes a number of the characters of an item.
;; In: $56 = the characters
;; Out: Fac = the number, $390 = the place after it
.proc ConvertItem
    ConversionError = $54
    TextPlace = $56

    CLR @ConversionError
    XML TO_NUMBER
    ST @ConversionError,RAM(ItemOverflow)
    DST @TextPlace,RAM(NumberEnd)

    CheckOverflow:
    CZ @ConversionError
    BS Return
    CALL EditorBranches::ToShowWarning
    .byte ERROR_OVERFLOW

    Return:
    RTN
.endproc

;; CALL GCHAR: the character at a place on the screen.
.proc CallGchar
    CALL ReadPosition
    CALL PushVariable
    MOVE 8,ROM(OneNumber),@Fac
    ST @CharacterBuffer,@Fac+1
    SUB SCREEN_OFFSET,@Fac+1
    CHE 100,@Fac+1
    BR Assign
    EX @Fac+1,@ValueType
    DIV 100,@Fac+1
    INC @Fac

    Assign:
    XML ASSIGN_VALUE
    BR RestoreColumn
.endproc

;; CALL COLOR: the colors of a character set, or of sprites.
.proc CallColor
    Colors = $0E

    XML DO_TASK
    .byte TASK_SKIP, TOKEN_LEFT_PARENTHESIS
    CEQ TOKEN_FILE,@CurrentToken
    BR NextSet
    CALL SpriteBranches::ToReadSprite

    NextSprite:
    CALL SetSpriteColor
    CEQ TOKEN_COMMA,@CurrentToken
    BR RestoreColumn::EndCall
    CALL SpriteBranches::ToReadNextSprite

    MoreSprites:
    BR NextSprite

    NextSet:
    XML DO_TASK
    .byte TASK_ARGUMENT
    XML DO_TASK
    .byte TASK_INTEGER, 0
    .dbyt 14

    ; Eight characters have one byte of the color table.
    DADD ColorTable+15,@Fac
    XML PUSH_VALUE
    XML DO_TASK
    .byte TASK_ARGUMENT
    CALL ReadSmallNumber
    ST @Fac+1,@Colors
    SLL @Colors,4
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL ReadSmallNumber
    OR @Fac+1,@Colors
    XML POP_VALUE
    ST @Colors,RAM(@Fac)
    CEQ TOKEN_COMMA,@CurrentToken
    BR RestoreColumn::EndCall
    XML GET_TOKEN

    MoreSets:
    BR NextSet
.endproc

;; Reads the color of a sprite and sets it.
;; In: $08 = the sprite's place in the table
.proc SetSpriteColor
    SpritePlace = $08

    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL ReadSmallNumber
    ST @Fac+1,RAM(3(SpritePlace))
    RTN
.endproc

;; Makes the value an integer from 0 up, or stops.
;; Out: Fac = the integer
.proc TakeWord
    ConversionError = $54
    ConversionLimit = $6C

    CH LAST_NUMBER,@ValueType
    BS StatementMismatchError
    CLR @ConversionError
    DCLR @ConversionLimit
    XML TO_INTEGER
    CZ @ConversionError
    BR StatementBadValue
    CGE 0,@Fac
    BR StatementBadValue
    RTN
.endproc

;; Assigns a joystick's direction, -4, 0 or 4, to a variable.
;; In: $00 = the direction
.proc AssignDirection
    Direction = $00

    ST @Direction,@Fac+1
    CZ @Direction
    BR NotZero
    CLR @Fac
    BR Assign

    NotZero:
    CGE 0,@Direction
    BS Assign
    ST $BF,@Fac

    Assign:
    XML ASSIGN_VALUE
    RTN
.endproc

;; Reads the two variables of CALL KEY and JOYST, and scans the keyboard.
;; In: Fac = the keyboard's number in the second byte
;; Out: Fac = the number 1, condition = set for a new key
.proc ScanKeyboard
    Keyboard = $00

    ST @Fac+1,@Keyboard
    CALL PushVariable
    CEQ TOKEN_COMMA,@CurrentToken
    BR SyntaxError
    XML GET_TOKEN
    CALL PushVariable
    ST @Keyboard,@KeyboardNumber
    MOVE 8,ROM(OneNumber),@Fac
    SCAN
    CLR @KeyboardNumber
    RTNC
.endproc

;; Finds a variable for a subprogram's result, and pushes it.
.proc PushVariable
    XML READ_NAME
    CLOG SYMBOL_FUNCTION | SYMBOL_STRING,RAM(@Fac)
    BR StatementImproperName
    XML FIND_VALUE
    XML PUSH_VALUE
    RTN
.endproc

;; CALL SOUND's words in the scratchpad: the commands for the frequencies, the commands for the volumes, all off, and
;; the places of the next ones.
SoundStart:
    .byte $80, $00, $A0, $00, $C0, $00, $9F, $BF, $DF, $FF, $00, $06

;; Stops when there is no left parenthesis.
.proc CheckParenthesis
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR SyntaxError

    Return:
    RTN
.endproc

;; Takes one entry from the value stack. That is right only for the top entry: when there are others above it, they are
;; moved 24 bytes down, over the two below it, as TI BASIC does for a loop's three entries, but the stack gets only
;; eight bytes shorter.
;; In: $52 = the entry
;; Out: Fac = the entry
.proc DropStackEntry
    EntriesAbove = $58

    MOVE 8,RAM(@Fac+8),@Fac
    DST @ValueStack,@EntriesAbove
    DSUB @Fac+8,@EntriesAbove
    BS Dropped
    MOVE @EntriesAbove,RAM(8(Fac+8)),RAM(-16(Fac+8))

    Dropped:
    DSUB 8,@ValueStack
    RTN
.endproc

.proc CallClear
    ALL BLANK
    ST 3,@ScreenColumn
    BR RestoreColumn::CheckEnd
.endproc

;; CALL VERSION: 110.
.proc CallVersion
    CALL CheckParenthesis
    CALL PushNextVariable::PushIt
    DST 110,@Fac
    XML TO_FLOAT
    BR CallKey::Assign
.endproc

;; 111834, about the sound chip's clock of 3579545 Hz through 32, for the frequencies.
SoundClock:
    .byte $42, $0B, $12, $22, $00, $00, $00, $00

;; The list for the sound: the noise's volume and the time are put in its first block, and the second one turns
;; everything off.
SoundEnd:
    .byte $01, $FF, $01, $04, $9F, $BF, $DF, $FF, $00

;; CALL SOUND: up to three tones and a noise for a time.
.proc CallSound
    SoundCommands = $00
    NoiseCommand = $09
    TonePlace = $0A
    VolumePlace = $0B
    NextCommand = $10

    ; The interrupt has to have taken the first block of the list before.
    DCEQ SoundBytes,@SoundList

    CheckPlaying:
    BS CallSound
    MOVE 9,ROM(SoundEnd),RAM(SoundBytes)
    CALL ReadFirstArgument

    ; A negative time ends the sound that plays.
    CGE 0,@Fac
    BS HasTime
    DNEG @Fac
    DCLR @SoundTimer

    HasTime:
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 4250

    ; The time is in 1/1000 seconds, and the list's in 1/60.
    DMUL 6,@Fac
    DDIV 100,@Fac
    CZ @Fac+1
    BR SetTime
    INC @Fac+1

    SetTime:
    ST @Fac+1,RAM(SoundBytes+2)
    MOVE 12,ROM(SoundStart),@SoundCommands

    NextSound:
    XML DO_TASK
    .byte TASK_ARGUMENT
    CALL CheckNumber

    ; A frequency, or the noise's kind as a negative number.
    CGE 0,@Fac
    BR Noise
    MOVE 8,ROM(SoundClock),@Arg
    XML FLOAT_DIVIDE
    XML DO_TASK
    .byte TASK_INTEGER, 3
    .dbyt 1023
    DSRC @Fac,4
    SRL @Fac,4
    DOR @Fac,*TonePlace
    INCT @TonePlace
    CALL ReadVolume
    AND @Fac+1,*VolumePlace
    INC @VolumePlace

    CheckEnd:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Play
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    CEQ 6,@TonePlace

    MoreSounds:
    BR NextSound
    XML DO_TASK
    .byte TASK_ARGUMENT
    CALL CheckNumber
    CGE 0,@Fac
    BS StatementBadValue

    Noise:
    CEQ $FF,@NoiseCommand
    BR StatementBadArgument
    DNEG @Fac
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 8
    DEC @Fac+1
    ST @Fac+1,@NoiseCommand
    OR $E0,@NoiseCommand
    CALL ReadVolume
    ST @Fac+1,RAM(SoundBytes+1)
    BR CheckEnd

    Play:
    ; The sound before has to end. CLEAR stops the program meanwhile.
    CLR @NextCommand

    Wait:
    CZ @SoundTimer
    BS NextByte
    SCAN
    BR Wait
    CEQ KEY_CLEAR,@KeyCode
    BR Wait
    BR StopAtBreak::StopHere

    NextByte:
    ST *NextCommand,@SoundPort
    INC @NextCommand
    CEQ 10,@NextCommand

    MoreBytes:
    BR NextByte

    ; The list turns the sound off.
    DST SoundBytes,@Fac
    IO @Fac,1
    BR RestoreColumn::EndCall
.endproc

;; CALL HCHAR: a character once or more to the right.
.proc CallHchar
    CALL ReadCharacters
    DCZ @Fac
    BS RestoreColumn

    Next:
    FMT
    hstr 1, 0
    fend
    DDEC @Fac

    More:
    BR Next
.endproc

;; The end of a CALL that has used the screen's place.
.proc RestoreColumn
    SavedColumn = $02

    ST @SavedColumn,@ScreenColumn

    EndCall:
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_RIGHT_PARENTHESIS

    CheckEnd:
    CALL EditorBranches::ToCheckStatementEnd
    BR SyntaxError
    CALL EndSubprogram
.endproc

;; CALL VCHAR: a character once or more down.
.proc CallVchar
    CALL ReadCharacters
    DCZ @Fac
    BS RestoreColumn

    Next:
    FMT
    hstr 1, 0
    hmov 31
    fend
    DDEC @Fac
    BS RestoreColumn
    CZ @ScreenRow

    More:
    BR Next
    INC @ScreenColumn
    B Next
.endproc

;; CALL CHAR: the patterns of characters.
.proc CallChar
    PatternPlace = $04
    DigitsPlace = $10
    DigitsLeft = $12
    DigitPlace = $14
    ByteCount = $15

    CALL CheckParenthesis

    NextCharacter:
    XML GET_TOKEN
    XML DO_TASK
    .byte TASK_ARGUMENT
    XML DO_TASK
    .byte TASK_INTEGER, 32
    .dbyt 143
    DSLL @Fac,3
    DADD CharacterPatterns,@Fac
    DST @Fac,@PatternPlace
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BR StatementMismatchError

    ; Up to 64 digits are taken, for four characters one after the other.
    MOVE 4,@StringAddress,@DigitsPlace
    DCH 64,@DigitsLeft
    BR NextPattern
    DST 64,@DigitsLeft

    NextPattern:
    ; The patterns end where the sprites' speeds start.
    DCHE SpriteSpeeds,@PatternPlace
    BS CheckMore

    ; What is missing of a pattern is 0.
    ST '0',@Fac
    MOVE 15,@Fac,@Fac+1
    DCZ @DigitsLeft
    BS Convert
    DCHE 16,@DigitsLeft
    BS Whole
    MOVE @DigitsLeft,RAM(@DigitsPlace),@Fac
    DCLR @DigitsLeft
    BR Convert

    Whole:
    MOVE 16,RAM(@DigitsPlace),@Fac
    DSUB 16,@DigitsLeft
    DADD 16,@DigitsPlace

    Convert:
    ST Fac,@DigitPlace
    ST 1,@ByteCount
    B CheckByte

    NextByte:
    INC @ByteCount

    CheckByte:
    CGT 8,@ByteCount
    BS MorePatterns
    CLR @StringSize

    NextDigit:
    SLL @StringSize,4
    ST *DigitPlace,@Arg
    CHE '0',@Arg
    BR StatementBadValue
    CGT '9',@Arg
    BR Digit
    CHE 'A',@Arg
    BR StatementBadValue
    CH 'F',@Arg
    BS StatementBadValue

    Digit:
    SUB '0',@Arg
    CH 10,@Arg
    BR PutDigit
    SUB 7,@Arg

    PutDigit:
    OR @Arg,@StringSize
    INC @DigitPlace
    CLOG 1,@DigitPlace

    MoreDigits:
    BR NextDigit
    ST @StringSize,RAM(@PatternPlace)
    DINC @PatternPlace
    BR NextByte

    MorePatterns:
    DCZ @DigitsLeft
    BR NextPattern

    CheckMore:
    CEQ TOKEN_COMMA,@CurrentToken
    BS NextCharacter
    BR RestoreColumn::EndCall
.endproc

;; CALL KEY: a key, and if it is new.
.proc CallKey
    CALL ReadFirstArgument
    XML DO_TASK
    .byte TASK_INTEGER, 0
    .dbyt 5

    ; The status: 1 for a new key, -1 for the same one, and 0 for none.
    CALL ScanKeyboard
    BS AssignStatus
    DNEG @Fac
    CEQ NO_KEY,@KeyCode
    BR AssignStatus
    DCLR @Fac

    AssignStatus:
    XML ASSIGN_VALUE

    ; The key's code, or -1 without a key.
    DST FLOAT_ONE,@Fac
    CZ @KeyCode
    BS ZeroCode
    CEQ NO_KEY,@KeyCode
    BS NoKey
    CHE 100,@KeyCode
    BR OneDigit

    ; A code from 100 up takes two digits of 100.
    INC @Fac
    SUB 100,@KeyCode
    ST @KeyCode,@ValueType
    B ToAssign

    OneDigit:
    ST @KeyCode,@Fac+1

    ToAssign:
    BR Assign

    NoKey:
    DNEG @Fac
    BR Assign

    ZeroCode:
    DCLR @Fac

    Assign:
    XML ASSIGN_VALUE
    BR RestoreColumn::EndCall
.endproc

;; CALL JOYST: a joystick's direction.
.proc CallJoyst
    Direction = $00

    CALL ReadFirstArgument
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 4
    CALL ScanKeyboard
    ST @JoystickY,@Direction
    CALL AssignDirection
    DST FLOAT_ONE,@Fac
    ST @JoystickX,@Direction
    CALL AssignDirection
    BR RestoreColumn::EndCall
.endproc

;; Reads a left parenthesis, the first argument and the comma after it.
.proc ReadFirstArgument
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_LEFT_PARENTHESIS
    XML PARSE_UP_TO
    .byte TOKEN_COMMA
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    RTN
.endproc

;; Makes the value an integer from 1 to 16, or stops.
;; Out: Fac = one less, in the second byte
.proc ReadSmallNumber
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 16
    DEC @Fac+1
    RTN
.endproc

;; Reads the row and the column of a place on the screen.
;; Out: $02 = the column of before
.proc ReadPosition
    SavedColumn = $02

    CALL ReadFirstArgument
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 24
    DEC @Fac+1
    ST @ScreenColumn,@SavedColumn
    ST @Fac+1,@ScreenRow
    XML DO_TASK
    .byte TASK_ARGUMENT
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 32
    DEC @Fac+1
    ST @Fac+1,@ScreenColumn
    RTN
.endproc

;; CALL SCREEN: the color of the border and of what is transparent.
.proc CallScreen
    CALL ReadArgument
    CALL ReadSmallNumber
    MOVE 1,@Fac+1,VDP(7)
    BR RestoreColumn::CheckEnd
.endproc

;; Reads the arguments of CALL HCHAR and VCHAR.
;; Out: $00 = the character as the screen has it, Fac = how often
.proc ReadCharacters
    Character = $00

    CALL ReadPosition
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL TakeWord
    ADD SCREEN_OFFSET,@Fac+1
    ST @Fac+1,@Character
    DST 1,@Fac
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Return
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL TakeWord

    Return:
    RTN
.endproc

;; CALL ERR: the number, the kind, the severity and the line of the last error.
.proc CallErr
    DST @ValueStack,@Fac+8

    Next:
    ; The entry that ON ERROR has put on the value stack is looked for.
    DCH @ValueStackBase,@Fac+8
    BR NoError
    ST RAM(2(Fac+8)),@Arg
    CEQ TYPE_ERROR,@Arg
    BR NotError
    CALL DropStackEntry
    XML PUSH_VALUE
    BR Push

    NotError:
    CEQ TYPE_LOOP,@Arg
    BR NotLoop
    DSUB 32,@Fac+8
    BR More

    NotLoop:
    CEQ TYPE_GOSUB,@Arg
    BR NotReturn
    DSUB 8,@Fac+8
    BR More

    NotReturn:
    CEQ TYPE_SUBPROGRAM,@Arg
    BR SyntaxError
    DSUB 16,@Fac+8

    More:
    BR Next

    NoError:
    DST $80,@Fac
    DST TYPE_ERROR * $100,@ValueType
    DCLR @StringAddress
    DCLR @StringLength

    Push:
    XML PUSH_VALUE
    CALL CheckParenthesis
    CALL PushNextVariable::PushIt

    ; The number.
    ST RAM(-8(ValueStack)),@Fac+1
    XML TO_FLOAT
    XML ASSIGN_VALUE
    CALL PushNextVariable

    ; The kind: the file's number, or -1 when no file has made it.
    CLOG ERROR_OF_FILE,RAM(-7(ValueStack))
    BR FromFile
    MOVE 8,ROM(OneNumber),@Fac
    DNEG @Fac
    BR AssignType

    FromFile:
    ST RAM(-5(ValueStack)),@Fac+1
    XML TO_FLOAT

    AssignType:
    XML ASSIGN_VALUE
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Return
    CALL PushNextVariable

    ; The severity.
    ST RAM(-7(ValueStack)),@Fac+1
    AND .lobyte(~ERROR_OF_FILE),@Fac+1
    XML TO_FLOAT
    XML ASSIGN_VALUE
    CALL PushNextVariable

    ; The line.
    DST RAM(-2(ValueStack)),@ValueType
    DST @ValueType,@Fac
    DCZ @ValueType
    BS AssignLine
    DDECT @ValueType
    CALL CommandBranches::ToReadProgramWord
    .byte ValueType
    DST @StringLength,@Fac
    AND .lobyte(~BREAKPOINT),@Fac

    AssignLine:
    XML TO_FLOAT
    XML ASSIGN_VALUE

    Return:
    XML POP_VALUE
    B RestoreColumn::EndCall
.endproc

;; Finds the next variable for CALL ERR's results, and pushes it.
.proc PushNextVariable
    CEQ TOKEN_COMMA,@CurrentToken
    BR SyntaxError

    PushIt:
    XML GET_TOKEN
    XML READ_NAME
    XML FIND_VALUE
    XML PUSH_VALUE
    CLR @Fac
    RTN
.endproc

.proc SyntaxError
    CALL EditorBranches::ToShowError
    .byte ERROR_SYNTAX
.endproc

.proc StatementMismatchError
    CALL EditorBranches::ToShowError
    .byte ERROR_MISMATCH
.endproc

.proc StatementImproperName
    CALL EditorBranches::ToShowError
    .byte ERROR_IMPROPER_NAME
.endproc

.proc StatementMemoryFull
    CALL EditorBranches::ToShowError
    .byte ERROR_MEMORY_FULL
.endproc

.proc StackOverflow
    CALL EditorBranches::ToShowError
    .byte ERROR_STACK_OVERFLOW
.endproc

.proc StatementNextWithoutFor
    CALL EditorBranches::ToShowError
    .byte ERROR_NEXT
.endproc

.proc StatementNestingError
    CALL EditorBranches::ToShowError
    .byte ERROR_NESTING
.endproc

.proc StatementNotInSubprogram
    CALL EditorBranches::ToShowError
    .byte ERROR_NOT_IN_SUBPROGRAM
.endproc

.proc RecursiveCall
    CALL EditorBranches::ToShowError
    .byte ERROR_RECURSIVE_CALL
.endproc

.proc ReturnWithoutGosub
    CALL EditorBranches::ToShowError
    .byte ERROR_RETURN
.endproc

.proc BadSubscript
    CALL EditorBranches::ToShowError
    .byte ERROR_SUBSCRIPT
.endproc

.proc LineNotFound
    CALL EditorBranches::ToShowError
    .byte ERROR_LINE_NOT_FOUND
.endproc

.proc StatementBadArgument
    CALL EditorBranches::ToShowError
    .byte ERROR_ARGUMENT
.endproc

.proc StatementBadValue
    CALL EditorBranches::ToShowError
    .byte ERROR_VALUE
.endproc

.proc BadArgumentList
    CALL EditorBranches::ToShowError
    .byte ERROR_ARGUMENT_LIST
.endproc

.proc SubprogramNotFound
    CALL EditorBranches::ToShowError
    .byte ERROR_SUBPROGRAM
    RTN
.endproc

    .res 104, 0

;; Branches for the other GROMs to the sprites' routines.
.proc SpriteBranches
    ToReadSprite:
    BR ReadNextSprite::ReadSprite

    ToReadNextSprite:
    BR ReadNextSprite

    Unused1:
    BR Unused1
.endproc

SpriteEntry:
    subprogramentry DelspriteEntry, "SPRITE", CallSprite

DelspriteEntry:
    subprogramentry PositionEntry, "DELSPRITE", CallDelsprite

PositionEntry:
    subprogramentry CoincEntry, "POSITION", CallPosition

CoincEntry:
    subprogramentry MagnifyEntry, "COINC", CallCoinc

MagnifyEntry:
    subprogramentry MotionEntry, "MAGNIFY", CallMagnify

MotionEntry:
    subprogramentry LocateEntry, "MOTION", CallMotion

LocateEntry:
    subprogramentry PatternEntry, "LOCATE", CallLocate

PatternEntry:
    subprogramentry DistanceEntry, "PATTERN", CallPattern

DistanceEntry:
    subprogramentry SayEntry, "DISTANCE", CallDistance

SayEntry:
    subprogramentry SpgetEntry, "SAY", CallSay

SpgetEntry:
    subprogramentry CharsetEntry, "SPGET", CallSpget

CharsetEntry:
    subprogramentry LinkEntry, "CHARSET", CallCharset

;; CALL SPRITE: makes sprites.
.proc CallSprite
    NewRow = $05
    SpritePlace = $08

    CALL CheckParenthesis2
    CALL ReadNextSprite

    NextSprite:
    CALL ReadPattern
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    CALL StatementBranches::ToSetSpriteColor
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    CALL ReadPlace

    ; The place is set last, so that the sprite is seen only when the rest is right.
    DST @NewRow,RAM(@SpritePlace)

    CheckMore:
    CEQ TOKEN_COMMA,@CurrentToken
    BR AssignZero::EndCall
    XML GET_TOKEN
    CEQ TOKEN_FILE,@CurrentToken
    BR Motion
    CALL ReadNextSprite::ReadSprite

    MoreSprites:
    BR NextSprite

    Motion:
    CALL ReadMotion

    More:
    BR CheckMore
.endproc

;; CALL DELSPRITE: takes sprites from the screen, or all.
.proc CallDelsprite
    SpritePlace = $08

    CALL CheckParenthesis2

    Next:
    XML GET_TOKEN
    CEQ TOKEN_FILE,@CurrentToken
    BR All
    XML GET_TOKEN
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL ReadNextSprite::TakeSprite
    DCLR RAM(SpriteSpeeds-SpriteTable(SpritePlace))
    DST DELETED_SPRITE,RAM(@SpritePlace)

    ; When it was the last one that moves, the next last one is looked for.
    CEQ @MovingSprites,RAM(SpriteNumber)
    BR CheckMore

    FindLast:
    DEC @MovingSprites
    BS CheckMore
    DSUB 4,@SpritePlace
    DCZ RAM(SpriteSpeeds-SpriteTable(SpritePlace))

    MoreFind:
    BS FindLast

    CheckMore:
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    BR Done

    All:
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_ALL
    CALL CommandBranches::ToClearSprites

    Done:
    BR AssignZero::EndCall
.endproc

;; CALL POSITION: the places of sprites.
.proc CallPosition
    SpriteRow = $00
    SpriteColumn = $01
    SpritePlace = $08

    CALL CheckParenthesis2

    Next:
    CALL ReadNextSprite
    CALL PushNumberVariable
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    DST RAM(@SpritePlace),@SpriteRow

    ; The screen's top row is -1 for the video chip, and 1 for the program.
    ST @SpriteRow,@Fac+1
    CEQ $FE,@Fac+1
    BR OtherRows
    DINCT @Fac
    BR Assign

    OtherRows:
    INCT @Fac+1

    Assign:
    CALL AssignPlace
    CALL PushNumberVariable
    ST @SpriteColumn,@Fac+1
    DINC @Fac
    CALL AssignPlace
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    BR AssignZero::EndCall
.endproc

;; Assigns a place, 0 when the sprite was deleted.
;; In: Fac = the place, $00 = the sprite's row and column
.proc AssignPlace
    SpriteRow = $00

    XML TO_FLOAT
    DCEQ DELETED_SPRITE,@SpriteRow
    BR Assign
    DCLR @Fac

    Assign:
    XML ASSIGN_VALUE
    RTN
.endproc

;; CALL COINC: -1 when sprites are near each other or a place, or any with ALL, and else 0.
.proc CallCoinc
    RowDistance = $00
    ColumnDistance = $04

    CALL CheckParenthesis2
    XML GET_TOKEN
    CEQ TOKEN_ALL,@CurrentToken
    BR NotAll
    XML GET_TOKEN
    CALL ReadComma::SkipComma
    CLOG VDP_COINCIDENCE,@VdpStatus
    BS AssignZero
    BR Found

    NotAll:
    CALL ReadTwoPlaces
    CALL ReadComma
    XML DO_TASK
    .byte TASK_INTEGER, 0
    .dbyt 255
    DCH @Fac,@RowDistance
    BS AssignZero
    DCH @Fac,@ColumnDistance
    BS AssignZero

    Found:
    CALL PushNumberVariable
    DST -FLOAT_ONE,@Fac
    BR AssignZero::Assign
.endproc

;; CALL MAGNIFY: how large all the sprites are.
.proc CallMagnify
    CALL CheckParenthesis2
    XML GET_TOKEN
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 4
    ADD $DF,@Fac+1
    MOVE 1,@Fac+1,VDP(1)
    BR AssignZero::EndCall
.endproc

;; CALL MOTION: the speeds of sprites.
.proc CallMotion
    CALL CheckParenthesis2

    Next:
    CALL ReadNextSprite
    CALL ReadMotion
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    BR AssignZero::EndCall
.endproc

;; CALL LOCATE: puts sprites at places.
.proc CallLocate
    NewRow = $05
    SpritePlace = $08

    CALL CheckParenthesis2

    Next:
    CALL ReadNextSprite
    CALL ReadPlace
    DST @NewRow,RAM(@SpritePlace)
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    BR AssignZero::EndCall
.endproc

;; CALL PATTERN: gives sprites other characters.
.proc CallPattern
    CALL CheckParenthesis2

    Next:
    CALL ReadNextSprite
    CALL ReadPattern
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    BR AssignZero::EndCall
.endproc

;; CALL DISTANCE: the square of the distance of two sprites, or of a sprite and a place.
.proc CallDistance
    RowDistance = $00
    Product = $02
    ColumnDistance = $04
    ColumnProduct = $06

    CALL CheckParenthesis2
    XML GET_TOKEN
    CALL ReadTwoPlaces
    CALL PushNumberVariable
    DMUL @RowDistance,@RowDistance
    DMUL @ColumnDistance,@ColumnDistance
    DADD @ColumnProduct,@Product
    OVF
    BS TooFar
    DST @Product,@Fac
    DCH 32767,@Product
    BR Assign

    TooFar:
    DST 32767,@Fac

    Assign:
    XML TO_FLOAT
    BR AssignZero::Assign
.endproc

;; Reads two sprites, or a sprite and a place, and takes the places' distance.
;; Out: $00 = the distance of the rows, $04 = that of the columns
.proc ReadTwoPlaces
    RowDistance = $00
    FirstRow = $01
    FirstColumnWord = $02
    FirstColumn = $03
    SecondRowWord = $04
    SecondRow = $05
    SecondColumn = $06
    SpritePlace = $08

    CLR @RowDistance
    MOVE 7,@RowDistance,@FirstRow
    CEQ TOKEN_FILE,@CurrentToken
    BR SyntaxError
    CALL ReadNextSprite::ReadSprite
    DST RAM(@SpritePlace),@FirstRow
    INC @FirstRow
    ST @FirstColumnWord,@FirstColumn
    CLR @FirstColumnWord
    CEQ TOKEN_FILE,@CurrentToken
    BR Place
    CALL ReadNextSprite::ReadSprite
    DST RAM(@SpritePlace),@SecondRow
    BR HasBoth

    Place:
    CALL ReadPlace
    CALL ReadComma::SkipComma

    HasBoth:
    INC @SecondRow
    DSUB @SecondRowWord,@RowDistance
    DABS @RowDistance
    CLR @SecondRow
    DSUB @FirstColumnWord,@SecondRow
    DABS @SecondRow
    ST @SecondColumn,@SecondRow
    RTN
.endproc

;; CALL CHARSET: the characters from 32 to 95, and the colors, are the usual ones again.
.proc CallCharset
    CALL EditorBranches::ToCheckStatementEnd
    BR SyntaxError
    DST CharacterPatterns + 8 * ' ',@Fac
    CALL LoadCapitals
    ST $10,RAM(ColorTable+15)
    MOVE 16,RAM(ColorTable+15),RAM(ColorTable+16)
    CALL EndSubprogram
.endproc

;; Stops when there is no left parenthesis.
.proc CheckParenthesis2
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR SyntaxError

    Return:
    RTN
.endproc

;; Reads # and a sprite's number after a token.
;; Out: $08 = the sprite's place in the table
.proc ReadNextSprite
    SpritePlace = $08

    XML GET_TOKEN
    CEQ TOKEN_FILE,@CurrentToken
    BR SyntaxError

    ReadSprite:
    XML GET_TOKEN
    CALL ReadComma

    TakeSprite:
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 28
    ST @Fac+1,RAM(SpriteNumber)
    DEC @Fac+1
    DSLL @Fac,2
    DADD SpriteTable,@Fac
    DST @Fac,@SpritePlace
    RTN
.endproc

;; Reads the row and the column of a sprite in dots.
;; Out: $05 = the row, as the video chip has it, $06 = the column
.proc ReadPlace
    RowWord = $04
    NewColumn = $06

    CALL ReadComma
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 256
    DECT @Fac+1
    DST @Fac,@RowWord
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    XML DO_TASK
    .byte TASK_INTEGER, 1
    .dbyt 256
    DEC @Fac+1
    ST @Fac+1,@NewColumn
    RTN
.endproc

;; Reads a sprite's character and sets it.
;; In: $08 = the sprite's place in the table
.proc ReadPattern
    SpritePlace = $08

    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    XML DO_TASK
    .byte TASK_INTEGER, 32
    .dbyt 143
    ADD SCREEN_OFFSET,@Fac+1
    ST @Fac+1,RAM(2(SpritePlace))
    RTN
.endproc

;; Reads a sprite's speeds and sets them.
;; In: $08 = the sprite's place in the table
.proc ReadMotion
    SpritePlace = $08
    RowSpeed = $0A

    CALL ReadComma
    CALL TakeSpeed
    ST @Fac+1,@RowSpeed
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CALL TakeSpeed
    ST @RowSpeed,@Fac
    DST @Fac,RAM(SpriteSpeeds-SpriteTable(SpritePlace))

    ; The sprites up to the last one that moves are moved by the console.
    CH @MovingSprites,RAM(SpriteNumber)
    BR Return
    ST RAM(SpriteNumber),@MovingSprites

    Return:
    RTN
.endproc

;; Makes the value a speed from -128 to 127, or stops.
;; Out: Fac = the speed
.proc TakeSpeed
    ConversionError = $54
    ConversionLimit = $6C

    CH LAST_NUMBER,@ValueType
    BS StatementMismatchError
    CLR @ConversionError
    DCLR @ConversionLimit
    XML TO_INTEGER
    CZ @ConversionError
    BR StatementBadValue
    DCGE 0,@Fac
    BR Negative
    DCH 127,@Fac
    BS StatementBadValue
    BR Return

    Negative:
    DCHE -128,@Fac
    BR StatementBadValue

    Return:
    RTN
.endproc

;; Reads a number and the comma after it.
.proc ReadComma
    XML PARSE_UP_TO
    .byte TOKEN_COMMA

    SkipComma:
    CEQ TOKEN_COMMA,@CurrentToken
    BR SyntaxError
    XML GET_TOKEN
    RTN
.endproc

;; Assigns 0 to CALL COINC's variable, and ends the CALL.
.proc AssignZero
    CALL PushNumberVariable

    Assign:
    XML ASSIGN_VALUE

    EndCall:
    B StatementBranches::ToEndCall
.endproc

;; Finds a number's variable, pushes it, and clears the value.
.proc PushNumberVariable
    XML READ_NAME
    XML FIND_VALUE
    CH LAST_NUMBER,@ValueType
    BS BadArgumentList
    XML PUSH_VALUE
    CLR @Fac
    MOVE 7,@Fac,@Fac+1
    RTN
.endproc

;; CALL SAY: speaks words, and strings of speech data.
.proc CallSay
    ListPlace = $00
    ListEnd = $02
    ListLimit = $04
    TextStart = $06
    TextPlace = $08
    TextEnd = $0A
    WordEnd = $10
    SpeechAddress = $12
    RoomLeft = $56
    SpeechReadPort = $58
    SpeechWritePort = $5A
    DataPlace = $5E
    PartLength = $60
    DataLength = $62
    SpeechStatus = $69

    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR SyntaxError
    DST @ValueStack,@ValueType
    XML PUSH_VALUE

    ; The list of what is said goes in a string of 255 bytes: for each word a pause and its address in the vocabulary.
    DST 255,@StringSize
    XML GET_STRING_SPACE
    DST TEMPORARY_STRING,@Fac
    DST STRING_WORD,@ValueType
    DST @NewString,@StringAddress
    DST @StringSize,@StringLength
    XML PUSH_VALUE
    DST @StringAddress,@ListPlace
    DST @StringAddress,@ListEnd
    DST @ListPlace,@ListLimit
    DADD @StringLength,@ListLimit
    CALL SetSpeechPorts
    CALL WaitForSpeech

    NextWords:
    CALL ReadWords
    BS NextArgument
    DST @StringAddress,@TextStart
    DST @StringLength,@TextEnd
    DADD @TextStart,@TextEnd
    DDEC @TextEnd
    CALL SetSpeechPorts
    DST @TextStart,@TextPlace
    CLR @ValueType
    CALL ClassifyCharacter
    CALL AddPauses

    NextWord:
    DCH @TextEnd,@TextPlace
    BS AtEnd
    CALL TakePhrase
    CZ @Fac+1
    BR CheckSpelling

    ; A word that the vocabulary doesn't have is spelled.
    CALL FindWord
    DCZ @Fac+3
    BR PutWord
    ST 1,@Fac+1
    BR CheckSpelling

    PutWord:
    CALL AddToList

    CheckSpelling:
    CEQ 1,@Fac+1
    BR AfterWord
    DST @WordEnd,@StringAddress+1
    ST PAUSE_POINT,@ValueType

    SpellNext:
    CEQ ' ',RAM(@StringSize)
    BR SpellOne
    DINC @StringSize
    BR SpellNext

    SpellOne:
    DST @StringSize,@WordEnd
    CALL FindWord
    DCZ @Fac+3
    BR PutSpelled
    DST SPEECH_UHOH,@Fac+3

    PutSpelled:
    CALL AddToList
    DINC @StringSize
    DCH @StringAddress+1,@StringSize
    BR SpellNext

    AfterWord:
    CLR @ValueType
    CALL AddPauses
    BR NextWord

    AtEnd:
    CEQ TEXT_ENDS,@ValueType
    BS NextArgument
    DCLR @Fac+3
    CALL AddToList

    NextArgument:
    CEQ TOKEN_COMMA,@CurrentToken
    BR Speak
    CALL ReadWords
    BS More

    ; A string of speech data is in the list with $FF, and its value on the stack.
    ST SPEECH_DATA,@ValueType
    XML PUSH_VALUE
    DST @ValueStack,@Fac+3
    CALL AddToList

    More:
    CEQ TOKEN_COMMA,@CurrentToken
    BS NextWords

    Speak:
    CALL SetSpeechPorts

    NextEntry:
    ; The list is said.
    DCHE @ListEnd,@ListPlace
    BS DropStack
    CALL WaitForSpeech
    CEQ SPEECH_DATA,RAM(@ListPlace)
    BS Direct
    ST RAM(@ListPlace),@VdpTimer
    NEG @VdpTimer
    DST RAM(1(ListPlace)),@SpeechAddress
    DADD 3,@ListPlace

    Pause:
    CGE 0,@VdpTimer
    BR Pause
    CZ @SpeechAddress
    BS ToNext

    ; The synthesizer speaks a word of the vocabulary.
    CALL SetSpeechAddress
    ST SPEECH_SPEAK,@0(SpeechWritePort)

    ToNext:
    BR ToNextEntry

    Direct:
    ; Speech data goes to the synthesizer in parts of 16 bytes and then 8, when it has room.
    DINC @ListPlace
    DST RAM(@ListPlace),@DataPlace
    DST RAM(4(DataPlace)),@DataPlace
    DINCT @ListPlace
    ST RAM(-1(DataPlace)),@DataLength

    NextString:
    SUB 3,@DataLength
    CEQ SPEECH_SPEAK_EXTERNAL,RAM(@DataPlace)
    BR StatementBadValue
    CALL WaitForSpeech
    DINCT @DataPlace
    ST RAM(@DataPlace),@PartLength
    DINC @DataPlace
    ST 16,@RoomLeft
    ST SPEECH_SPEAK_EXTERNAL,@0(SpeechWritePort)

    NextByte:
    ST RAM(@DataPlace),@0(SpeechWritePort)
    DINC @DataPlace
    DEC @DataLength
    BS ToNextEntry
    DEC @PartLength
    BS NextString
    DEC @RoomLeft
    BR NextByte

    WaitRoom:
    ST @0(SpeechReadPort),@SpeechStatus
    CLOG SPEECH_TALKS,@SpeechStatus
    BS ToNextEntry
    CLOG SPEECH_BUFFER_LOW,@SpeechStatus
    BS WaitRoom
    ST 8,@RoomLeft
    BR NextByte

    ToNextEntry:
    B NextEntry

    DropStack:
    XML POP_VALUE
    DCEQ @ValueType,@ValueStack
    BR DropStack
    BR AssignZero::EndCall
.endproc

;; CALL SPGET: gets the speech data of words into strings.
.proc CallSpget
    StringBytes = $00
    FoundAddress = $01
    TextStart = $06
    TextPlace = $08
    TextEnd = $0A
    WordEnd = $10
    SpeechAddress = $12
    BitCount = $54
    SpeechReadPort = $58
    SpeechWritePort = $5A
    DataLength = $64
    TurnedByte = $66
    CarriedBit = $67
    SpeechByte = $68

    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR SyntaxError
    CALL SetSpeechPorts
    CALL WaitForSpeech

    Next:
    CALL ReadWords
    DCZ @StringLength
    BS CheckMore
    DST @StringAddress,@TextStart
    DST @StringLength,@TextEnd
    DADD @TextStart,@TextEnd
    DDEC @TextEnd
    CALL SetSpeechPorts
    DST @TextStart,@TextPlace
    CLR @ValueType
    CALL ClassifyCharacter
    CALL AddPauses
    DCH @TextEnd,@TextPlace
    BS CheckMore
    CALL TakePhrase
    CEQ 1,@Fac+1
    BR Find
    DST @StringSize,@WordEnd

    Find:
    CALL FindWord
    DCZ @Fac+3
    BR HasWord

    ; A word that isn't in the vocabulary is "UHOH".
    DST SPEECH_UHOH,@Fac+3
    ST $51,@DataLength

    HasWord:
    DST @Fac+3,@FoundAddress
    ST @DataLength,@StringBytes
    ADD 3,@StringBytes
    XML DO_TASK
    .byte TASK_SKIP, TOKEN_COMMA
    XML READ_NAME
    XML FIND_VALUE
    XML PUSH_VALUE
    CLR @StringSize
    ST @StringBytes,@StringSize+1
    XML GET_STRING_SPACE
    CALL SetSpeechPorts
    DST TEMPORARY_STRING,@Fac
    DST STRING_WORD,@ValueType
    DST @NewString,@StringAddress
    DST @StringSize,@StringLength

    ; The string starts with $60, 0 and the count of the bytes.
    DST SPEECH_SPEAK_EXTERNAL * $100,RAM(@NewString)
    ST @StringBytes,RAM(2(NewString))
    DSUB 3,RAM(1(NewString))
    DST @FoundAddress,@SpeechAddress
    CALL SetSpeechAddress

    NextByte:
    CH 3,@StringBytes
    BR Assign

    ; The synthesizer gives the bits of a byte the other way around.
    ST SPEECH_READ,@0(SpeechWritePort)
    ST @0(SpeechReadPort),@SpeechByte
    CLR @CarriedBit
    ST 8,@BitCount

    TurnBit:
    DSRC @CarriedBit,1
    DSLL @TurnedByte,1
    DEC @BitCount

    MoreBits:
    BR TurnBit
    ST @TurnedByte,RAM(3(NewString))
    DINC @NewString
    DEC @StringBytes

    MoreBytes:
    BR NextByte

    Assign:
    XML ASSIGN_VALUE

    CheckMore:
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    BR AssignZero::EndCall
.endproc

;; Reads a string argument of CALL SAY and SPGET.
;; Out: condition = set when it was left out or empty
.proc ReadWords
    XML GET_TOKEN
    CEQ TOKEN_COMMA,@CurrentToken
    BS ReturnSet
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BR StatementMismatchError
    DCZ @StringLength
    RTNC

    ReturnSet:
    CEQ @0,@0
    RTNC
.endproc

;; Takes the next word of a string, or several between two #.
;; In: $08 = the place, $0A = the string's end
;; Out: StringSize = the first character's place, $10 = the last one's, Fac = 1 in the second byte for one that starts
;; below A, such as a number; with nothing between two #, only $08 moves on, past the second one
.proc TakePhrase
    TextPlace = $08
    TextEnd = $0A
    WordEnd = $10

    CEQ '#',@Fac
    BR Word
    DINC @TextPlace

    SkipSpaces:
    CEQ ' ',RAM(@TextPlace)
    BR CheckEmpty
    DINC @TextPlace

    MoreSpaces:
    BR SkipSpaces

    CheckEmpty:
    CEQ '#',RAM(@TextPlace)
    BR Phrase
    DINC @TextPlace
    RTN

    Phrase:
    DST @TextPlace,@StringSize

    NextOne:
    DINC @TextPlace
    DCH @TextEnd,@TextPlace
    BS PhraseEnd
    ST RAM(@TextPlace),@Fac
    CEQ '#',@Fac
    BR NextOne

    PhraseEnd:
    DST @TextPlace,@WordEnd
    DDEC @WordEnd
    DINC @TextPlace
    CALL ClassifyCharacter
    CLR @Fac+1
    BR Return

    Word:
    DST @TextPlace,@StringSize
    CLR @Fac+1
    CHE 'A',@Fac
    BS NextCharacter
    INC @Fac+1

    NextCharacter:
    DINC @TextPlace
    CALL ClassifyCharacter
    CEQ WORD_CHARACTER,@StringLength+1
    BS NextCharacter
    DST @TextPlace,@WordEnd
    DDEC @WordEnd

    Return:
    RTN
.endproc

;; Adds up the pauses of the separators before the next word.
;; Out: $4C = the pause
.proc AddPauses
    TextPlace = $08

    CHE TEXT_ENDS,@StringLength+1
    BS Return
    DADD @StringLength+1,@ValueType
    DINC @TextPlace
    CALL ClassifyCharacter
    BR AddPauses

    Return:
    RTN
.endproc

;; Finds what a character does in a phrase.
;; In: $08 = its place
;; Out: Fac = the character, $51 = $FF for a word's, $FE at the end, or the separator's pause
.proc ClassifyCharacter
    TextPlace = $08
    TextEnd = $0A
    CheckedPlace = $54

    ST RAM(@TextPlace),@Fac
    DST @TextPlace,@CheckedPlace
    DCH @TextEnd,@CheckedPlace
    BR InString
    ST TEXT_ENDS,@StringLength+1
    RTN

    InString:
    CH ';',@Fac
    BS WordCharacter
    CEQ ' ',@Fac
    BR NotSpace
    ST 6,@StringLength+1

    NextSpace:
    CEQ ' ',RAM(1(TextPlace))
    BR Return
    DINC @TextPlace

    MoreSpaces:
    BR NextSpace

    Return:
    RTN

    NotSpace:
    ; A plus is a separator, but not before a digit.
    CEQ '+',@Fac
    BR NotPlus
    DINC @CheckedPlace
    CALL CheckDigit
    BS WordCharacter
    CLR @StringLength+1
    RTN

    NotPlus:
    CEQ ',',@Fac
    BR NotComma
    ST 18,@StringLength+1
    RTN

    NotComma:
    CEQ '.',@Fac
    BR NotPoint

    ; A point between digits belongs to the number, and one after a word is a long pause.
    DDEC @CheckedPlace
    CALL CheckDigit
    BR Point
    DINCT @CheckedPlace
    CALL CheckDigit
    BS WordCharacter

    Point:
    ST PAUSE_POINT,@StringLength+1
    RTN

    NotPoint:
    CEQ '-',@Fac
    BR NotMinus
    DINC @CheckedPlace
    CALL CheckDigit
    BS WordCharacter
    ST 12,@StringLength+1
    RTN

    NotMinus:
    CEQ ':',@Fac
    BR NotColon
    ST 48,@StringLength+1
    RTN

    NotColon:
    CEQ ';',@Fac
    BR WordCharacter
    ST 30,@StringLength+1
    RTN

    WordCharacter:
    ST WORD_CHARACTER,@StringLength+1
    RTN
.endproc

;; Checks if a character of the string is a digit.
;; In: $54 = the character's place
;; Out: condition = set when it is one
.proc CheckDigit
    TextStart = $06
    TextEnd = $0A
    CheckedPlace = $54

    DCH @TextEnd,@CheckedPlace
    BS Return
    DCH @CheckedPlace,@TextStart
    BS Return
    CHE '0',RAM(@CheckedPlace)
    BR Return
    CH '9',RAM(@CheckedPlace)
    BR ReadWords::ReturnSet

    Return:
    RTNC
.endproc

;; Finds a phrase in the speech synthesizer's vocabulary.
;; In: StringSize = its first character, $10 = its last one
;; Out: $4D = the address of its data, or 0, $64 = the data's length
.proc FindWord
    SpeechAddress = $12
    SpeechReadPort = $58
    SpeechWritePort = $5A

    DCLR @StringSource

    NextModule:
    ; A vocabulary starts with $AA at $0000, or in a module's at $8000.
    DST @StringSource,@SpeechAddress
    CALL SetSpeechAddress
    ST SPEECH_READ,@0(SpeechWritePort)
    CEQ SPEECH_MARK,@0(SpeechReadPort)
    BR ToNextModule
    DINC @SpeechAddress
    CALL SearchTree
    DCZ @Fac+3
    BR Return

    ToNextModule:
    DADD SPEECH_MODULE,@StringSource
    DCZ @StringSource

    MoreModules:
    BR NextModule
    DCLR @Fac+3

    Return:
    RTN
.endproc

;; Looks for the phrase in one vocabulary, whose words are in a tree by the alphabet.
;; In: $12 = the root's address
.proc SearchTree
    WordPlace = $0E
    WordEnd = $10
    SpeechAddress = $12
    EntryPlace = $14
    EntryEnd = $16
    EntryEndLow = $17
    SpeechReadPort = $58
    SpeechWritePort = $5A
    DataLength = $64

    CALL SetSpeechAddress

    ; A word's entry: its length and its characters, the addresses of the words before and after it, and of its data.
    ST SPEECH_READ,@0(SpeechWritePort)
    CLR @EntryEnd
    ST @0(SpeechReadPort),@EntryEndLow
    DADD @SpeechAddress,@EntryEnd
    DST @SpeechAddress,@EntryPlace
    DINC @EntryPlace
    DST @StringSize,@WordPlace

    NextCharacter:
    ST SPEECH_READ,@0(SpeechWritePort)
    ST @0(SpeechReadPort),@Arg+1
    CEQ RAM(@WordPlace),@Arg+1
    BR Different
    DINC @EntryPlace
    DINC @WordPlace
    CEQ ' ',RAM(@WordPlace)
    BR CheckEnds

    SkipSpaces:
    CEQ ' ',RAM(1(WordPlace))
    BR CheckMark
    DINC @WordPlace

    MoreSpaces:
    BR SkipSpaces

    CheckMark:
    CEQ '#',RAM(1(WordPlace))
    BR CheckEnds
    DINC @WordPlace

    CheckEnds:
    DCH @EntryEnd,@EntryPlace
    BR NotAll
    DCH @WordEnd,@WordPlace
    BR Longer
    DST @EntryEnd,@SpeechAddress
    DADD 6,@SpeechAddress
    CALL ReadSpeechWord
    ST SPEECH_READ,@0(SpeechWritePort)
    ST @0(SpeechReadPort),@DataLength
    RTN

    Longer:
    DST 3,@SpeechAddress
    BR GoBranch

    NotAll:
    DCH @WordEnd,@WordPlace

    MoreCharacters:
    BR NextCharacter
    DST 1,@SpeechAddress
    BR GoBranch

    Different:
    DST 3,@SpeechAddress
    CH RAM(@WordPlace),@Arg+1
    BR GoBranch
    DDECT @SpeechAddress

    GoBranch:
    DADD @EntryEnd,@SpeechAddress
    CALL ReadSpeechWord
    DCZ @Fac+3
    BR ToBranch
    RTN

    ToBranch:
    DST @Fac+3,@SpeechAddress
    BR SearchTree
.endproc

;; Gives the synthesizer an address of the vocabulary, four bits at a time.
;; In: $12 = the address
.proc SetSpeechAddress
    SpeechAddress = $12
    HighDigits = $54
    HighDigitsLow = $55
    LowDigits = $56
    LowDigitsLow = $57
    SpeechWritePort = $5A

    DST @SpeechAddress,@HighDigits
    DST @SpeechAddress,@LowDigits
    SRL @HighDigits,4
    SRL @HighDigitsLow,4
    DAND $0F0F,@LowDigits
    DOR SPEECH_ADDRESS * $101,@HighDigits
    DOR SPEECH_ADDRESS * $101,@LowDigits
    ST @LowDigitsLow,@0(SpeechWritePort)
    ST @HighDigitsLow,@0(SpeechWritePort)
    ST @LowDigits,@0(SpeechWritePort)
    ST @HighDigits,@0(SpeechWritePort)
    ST SPEECH_ADDRESS,@0(SpeechWritePort)
    RTN
.endproc

;; Reads a word of the vocabulary.
;; In: $12 = its address
;; Out: $4D = the word
.proc ReadSpeechWord
    SpeechAddress = $12
    SpeechReadPort = $58
    SpeechWritePort = $5A

    CALL SetSpeechAddress
    ST SPEECH_READ,@0(SpeechWritePort)
    ST @0(SpeechReadPort),@Fac+3
    ST SPEECH_READ,@0(SpeechWritePort)
    ST @0(SpeechReadPort),@StringAddress
    RTN
.endproc

;; Adds a pause and an address to the list of CALL SAY.
;; In: $4C = the pause, $4D = the address, $02 = the list's end
.proc AddToList
    ListEnd = $02
    ListLimit = $04

    DCEQ @ListLimit,@ListEnd
    BS SpeechTooLong
    MOVE 3,@ValueType,RAM(@ListEnd)
    DADD 3,@ListEnd
    RTN
.endproc

;; Waits until the synthesizer doesn't speak any more.
.proc WaitForSpeech
    SpeechReadPort = $58
    SpeechStatus = $69

    ST @0(SpeechReadPort),@SpeechStatus
    CLOG SPEECH_TALKS,@SpeechStatus
    BR WaitForSpeech
    RTN
.endproc

;; Puts the synthesizer's addresses for reading and writing in the scratchpad.
.proc SetSpeechPorts
    SpeechReadPort = $58

    MOVE 4,ROM(SpeechPorts),@SpeechReadPort
    RTN
.endproc

.proc SpeechTooLong
    CALL EditorBranches::ToShowError
    .byte ERROR_SPEECH_LENGTH
    RTN
.endproc

    .res 672, 0
    .dbyt $E3F8               ; the CRC of the bytes before it, as at the end of the first GROM

; The next GROM.
.org $C000

;; A header without anything in its lists.
GromHeader4:
    .byte $AA, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

LinkEntry:
    subprogramentry LoadEntry, "LINK", CallLink

LoadEntry:
    subprogramentry InitEntry, "LOAD", CallLoad

InitEntry:
    subprogramentry PeekEntry, "INIT", CallInit

PeekEntry:
    subprogramentry CharpatEntry, "PEEK", CallPeek

CharpatEntry:
    subprogramentry 0, "CHARPAT", CallCharpat

;; CALL LOAD: loads files of machine code in the expansion memory, and puts values in the memory.
.proc CallLoad
    MoveTo = $00
    Checksum = $02
    LoadPlace = $04
    LoadStart = $06
    FreeStart = $08
    FreeStartLow = $09
    FreeEnd = $0A
    RecordPlace = $0E
    Tag = $10
    TagValue = $11
    TagValueLow = $12
    TagDigit3 = $13
    TagDigit4 = $14
    MoveFrom = $16
    ConversionError = $54
    DefinedName = $5E

    DST 1,@Checksum
    CALL CheckUtilities
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR LoadSyntaxError
    XML GET_TOKEN

    NextArgument:
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BS File

    ; A number is an address, and the numbers after it are the values from there on.
    XML TO_INTEGER
    CEQ 3,@ConversionError
    BS LoadNumberError
    DST @Fac,@LoadPlace

    NextValue:
    CEQ TOKEN_COMMA,@CurrentToken
    BR ValuesEnd
    XML GET_TOKEN
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BS File
    XML TO_INTEGER
    CEQ 3,@ConversionError
    BS LoadNumberError
    DST $8300 + Fac + 1,@MoveFrom
    DST @LoadPlace,@MoveTo
    DST 1,@Arg
    XML MOVE_DOWN
    DINC @LoadPlace
    B NextValue

    ValuesEnd:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Finish
    B LoadSyntaxError

    File:
    ; An empty string only separates one address from another.
    CZ @StringLength+1
    BS AfterArgument

    ; The loader's free place, from UtilitiesFreeStart, and the names' table below the last one from $2004.
    CALL OpenObjectFile
    DST UtilitiesFreeStart,@MoveFrom
    DST $8300 + FreeStart,@MoveTo
    DST 4,@Arg
    XML MOVE_DOWN
    DST @FreeStart,@LoadPlace
    DST @FreeStart,@LoadStart

    ClearCount:
    DST 0,@Checksum
    CALL ReadObjectRecord

    NextTag:
    ; A record has tags, each with four digits of 16 that belong to it.
    MOVE 5,RAM(@RecordPlace),@Tag
    CALL AddToChecksum
    .byte 5
    SUB '0',@TagValue
    CGT 9,@TagValue
    BR Digit1
    SUB 7,@TagValue

    Digit1:
    SLL @TagValue,4
    SUB '0',@TagValueLow
    CGT 9,@TagValueLow
    BR Digit2
    SUB 7,@TagValueLow

    Digit2:
    ADD @TagValueLow,@TagValue
    SUB '0',@TagDigit3
    CGT 9,@TagDigit3
    BR Digit3
    SUB 7,@TagDigit3

    Digit3:
    ST @TagDigit3,@TagValueLow
    SLL @TagValueLow,4
    SUB '0',@TagDigit4
    CGT 9,@TagDigit4
    BR Digit4
    SUB 7,@TagDigit4

    Digit4:
    ADD @TagDigit4,@TagValueLow
    SUB '0',@Tag
    CGE 0,@Tag
    BR LoadCharacterError
    CGT 10,@Tag
    BS LetterTag

    ; The tags 0 to 9, and : after them, which ends the file. What isn't known is an error.
    CASE @Tag
    BR TagSize
    BR NextTag
    BR NextTag
    BR LoadCharacterError
    BR LoadCharacterError
    BR TagDefinition
    BR TagDefinitionAbsolute
    BR TagCheck
    BR NextTag
    BR TagPlaceAbsolute
    BR TagEnd

    LetterTag:
    ; The tags from A on.
    SUB 'A' - '0',@Tag
    CGE 0,@Tag
    BR LoadCharacterError
    CEQ 8,@Tag
    BS SkipName
    CEQ 12,@Tag
    BR NotName
    CALL AddToChecksum
    .byte 10
    B NextTag

    NotName:
    CGT 5,@Tag
    BS LoadCharacterError
    CASE @Tag
    BR TagPlace
    BR TagWordAbsolute
    BR TagWord
    BR LoadCharacterError
    BR LoadCharacterError
    BR ClearCount

    TagSize:
    DST @FreeStart,@LoadStart
    DST @FreeStart,@LoadPlace
    DADD @TagValue,@FreeStart
    DCHE @FreeEnd,@FreeStart
    BS LoadMemoryFull

    SkipName:
    CALL AddToChecksum
    .byte 8
    B NextTag

    TagDefinition:
    DADD @LoadStart,@TagValue

    TagDefinitionAbsolute:
    MOVE 6,RAM(@RecordPlace),@DefinedName
    CALL AddToChecksum
    .byte 6
    DDECT @FreeEnd

    ; A name goes in the table, with its address, which has to stay above the code.
    DST $8300 + TagValue,@MoveFrom
    DST @FreeEnd,@MoveTo
    DST 2,@Arg
    XML MOVE_DOWN
    DSUB 6,@FreeEnd
    DST $8300 + DefinedName,@MoveFrom
    DST @FreeEnd,@MoveTo
    DST 6,@Arg
    XML MOVE_DOWN
    DCHE @FreeEnd,@FreeStart
    BS LoadMemoryFull
    B NextTag

    TagCheck:
    DNEG @TagValue
    DCEQ @TagValue,@Checksum
    BR LoadDataError
    B NextTag

    TagPlace:
    DADD @LoadStart,@TagValue

    TagPlaceAbsolute:
    DST @TagValue,@LoadPlace
    B NextTag

    TagWord:
    DADD @LoadStart,@TagValue

    TagWordAbsolute:
    DST @LoadPlace,@MoveTo
    DST $8300 + TagValue,@MoveFrom
    DST 2,@Arg
    XML MOVE_DOWN
    DINCT @LoadPlace
    B NextTag

    TagEnd:
    CLOG 1,@FreeStartLow

    ; The next file starts at an even address.
    BS AddressEven
    DINC @FreeStart

    AddressEven:
    DST $8300 + FreeStart,@MoveFrom
    DST UtilitiesFreeStart,@MoveTo
    DST 4,@Arg
    XML MOVE_DOWN
    CALL CloseObjectFile

    AfterArgument:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Finish
    CEQ TOKEN_COMMA,@CurrentToken
    BR LoadSyntaxError
    XML GET_TOKEN
    B NextArgument

    Finish:
    XML GET_TOKEN

    AtEnd:
    CALL EditorBranches::ToCheckStatementEnd
    BR LoadSyntaxError
    CALL EndSubprogram
.endproc

;; Stops when CALL INIT hasn't loaded the utilities.
.proc CheckUtilities
    MoveTo = $00
    MoveFrom = $16

    DST $8300 + Fac,@MoveTo
    DST UtilitiesMark,@MoveFrom
    DST 2,@Arg
    XML MOVE_DOWN
    DCEQ UTILITIES_LOADED,@Fac
    BR LoadSyntaxError::SyntaxError

    Return:
    RTN
.endproc

;; Adds characters of the record to its checksum. The byte after the call is their count.
.proc AddToChecksum
    Checksum = $02
    RecordPlace = $0E
    CharacterCount = $15

    FETCH @CharacterCount

    ; The checksum's own tag is the last thing that counts in it, and not its digits.
    CEQ '7',RAM(@RecordPlace)
    BR Next
    DADD '7',@Checksum
    DADD 5,@RecordPlace
    B Return

    Next:
    ST RAM(@RecordPlace),@Fac+1
    CLR @Fac
    DADD @Fac,@Checksum
    DINC @RecordPlace
    DEC @CharacterCount
    CZ @CharacterCount

    More:
    BR Next

    Return:
    RTN
.endproc

;; Opens a file of machine code, with a block in a string.
.proc OpenObjectFile
    DST @StringLength,@StringSize
    DADD 90,@StringSize
    XML PUSH_VALUE
    XML GET_STRING_SPACE
    XML POP_VALUE
    MOVE @StringLength,RAM(@StringAddress),RAM(10(NewString))
    CLR RAM(@NewString)
    MOVE 9,RAM(@NewString),RAM(1(NewString))
    ST @StringLength+1,RAM(9(NewString))
    ST SCREEN_OFFSET,RAM(8(NewString))
    ST 4,RAM(1(NewString))
    DADD @NewString,@StringLength
    DADD 10,@StringLength
    DST @StringLength,RAM(2(NewString))
    CALL CloseObjectFile::Do
    RTN
.endproc

;; Reads a record of the file.
;; Out: $0E = the record's address
.proc ReadObjectRecord
    RecordPlace = $0E

    DST RAM(2(NewString)),@RecordPlace
    ST 2,RAM(@NewString)
    ST RAM(4(NewString)),RAM(5(NewString))
    CALL CloseObjectFile::Do
    RTN
.endproc

;; Closes the file of machine code.
;; Entry: Do = does another operation, which is in the block
.proc CloseObjectFile
    FailedFile = $04
    NamePlace = $56

    ST 1,RAM(@NewString)

    Do:
    DST @NewString,@NamePlace
    DADD 9,@NamePlace
    CALL CallDevice
    .byte LIST_DEVICES
    BS Failed
    CLOG PAB_ERROR,RAM(1(NewString))
    BR Failed

    Return:
    RTN

    Failed:
    DST @SymbolsEnd,@FailedFile
    DSUB 6,@FailedFile
    DST RAM(@NewString),RAM(4(FailedFile))
    CALL CloseAfterError
    CALL EditorBranches::ToShowError
    .byte ERROR_IO
.endproc

;; Closes the file of machine code before an error is shown, unless none has been read yet.
.proc CloseAfterError
    Checksum = $02
    NamePlace = $56

    DCEQ 1,@Checksum
    BS Return
    ST 1,RAM(@NewString)
    DST @NewString,@NamePlace
    DADD 9,@NamePlace
    CALL CallDevice
    .byte LIST_DEVICES

    Return:
    RTN
.endproc

;; CALL INIT: puts the utilities in the expansion memory.
.proc CallInit
    CZ @RamTop
    BS LoadSyntaxError::SyntaxError
    MOVE 1536,ROM(Utilities),@$9D00
    B CallLoad::AtEnd
.endproc

;; CALL PEEK: gets bytes of the memory.
.proc CallPeek
    MoveTo = $00
    PeekedAddress = $04
    MoveFrom = $16
    ConversionError = $54

    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR LoadSyntaxError::SyntaxError
    XML GET_TOKEN
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BS LoadMismatchError
    XML TO_INTEGER
    CEQ 3,@ConversionError
    BS LoadNumberError::NumericOverflow
    DST @Fac,@PeekedAddress
    CEQ TOKEN_COMMA,@CurrentToken
    BR LoadSyntaxError::SyntaxError

    Next:
    XML GET_TOKEN
    XML READ_NAME
    XML FIND_VALUE
    XML PUSH_VALUE
    CZ @ValueType
    BR LoadMismatchError
    CLR @Fac
    MOVE 7,@Fac,@Fac+1
    DST @PeekedAddress,@MoveFrom
    DST $8300 + Fac + 1,@MoveTo
    DST 1,@Arg
    XML MOVE_DOWN
    XML TO_FLOAT
    XML ASSIGN_VALUE
    CEQ TOKEN_COMMA,@CurrentToken
    BR EndCall
    DINC @PeekedAddress
    B Next

    EndCall:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR LoadSyntaxError::SyntaxError
    XML GET_TOKEN
    CALL EditorBranches::ToCheckStatementEnd
    BR LoadSyntaxError::SyntaxError
    CALL EndSubprogram
.endproc

;; CALL LINK: starts a program in machine code, with up to 16 arguments that its utilities can use.
.proc CallLink
    StackBefore = $10
    ArgumentCount = $12
    NameAddress = $14
    SavedSize = $16

    CALL CheckUtilities
    DST @ValueStack,@StackBefore
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR LoadSyntaxError::SyntaxError
    XML GET_TOKEN
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BR ArgumentError
    DCZ @StringLength
    BS ArgumentError
    CH 6,@StringLength+1
    BS ArgumentError
    XML PUSH_VALUE
    CLR @ArgumentCount

    NextArgument:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Start
    CEQ TOKEN_COMMA,@CurrentToken
    BR LoadSyntaxError::SyntaxError

    ; A variable or an array goes itself, so that the program can change it, and all else as a value.
    DST @ProgramPointer,@BasicError
    XML GET_TOKEN
    CHE FIRST_TOKEN,@CurrentToken
    BS Expression
    CALL ClearValue
    XML READ_NAME
    CLOG SYMBOL_FUNCTION,RAM(@Fac)
    BR Expression
    CEQ TOKEN_COMMA,@CurrentToken
    BS Variable
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS Variable
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BS SkipCommas
    CHE FIRST_TOKEN,@CurrentToken
    BS Expression
    BR LoadSyntaxError::SyntaxError

    SkipCommas:
    ; An array has only commas in its parentheses.
    XML GET_TOKEN
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BS WholeArray
    CEQ TOKEN_COMMA,@CurrentToken

    MoreCommas:
    BS SkipCommas
    DDEC @ProgramPointer
    ST TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR Variable

    WholeArray:
    XML GET_TOKEN

    ; The kinds: 0 a number, 1 a string, 2 a number's variable, 3 a string's, 4 a number's array, 5 a string's.
    CLOG SYMBOL_STRING,RAM(@Fac)
    BR StringArray
    ST 4,*ArgumentCount
    BR FindArray

    StringArray:
    ST 5,*ArgumentCount

    FindArray:
    CLOG SYMBOL_SHARED,RAM(@Fac)
    BS OwnArray
    MOVE 2,RAM(SYMBOL_VALUE(Fac)),@StringAddress
    CLOG SYMBOL_SHARED,RAM(-6(StringAddress))
    BS AsArgument
    MOVE 2,RAM(@StringAddress),@StringAddress

    AsArgument:
    BR Pushed

    OwnArray:
    DST @Fac,@StringAddress
    DADD SYMBOL_VALUE,@StringAddress

    Pushed:
    BR PushArgument

    Expression:
    DST @BasicError,@ProgramPointer
    XML GET_TOKEN
    DST @StringSize,@SavedSize
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    DST @SavedSize,@StringSize
    CGT LAST_NUMBER,@ValueType
    BR NumberValue
    ST 1,*ArgumentCount
    BR Counted

    NumberValue:
    CLR *ArgumentCount

    Counted:
    BR PushArgument

    Variable:
    XML FIND_VALUE
    CHE TOKEN_CONCATENATE,@CurrentToken
    BS Expression
    CZ @ValueType
    BR StringVariable
    ST 2,*ArgumentCount
    BR PushArgument

    StringVariable:
    ST 3,*ArgumentCount

    PushArgument:
    INC @ArgumentCount
    CGT 16,@ArgumentCount
    BS ArgumentError
    XML PUSH_VALUE
    BR NextArgument

    Start:
    ; The name with spaces after it is looked for in the names' table by the utilities.
    ST ' ',@Fac
    MOVE 5,@Fac,@Fac+1
    MOVE 4,RAM(12(StackBefore)),@NameAddress
    MOVE @SavedSize,RAM(@NameAddress),@Fac

    ; The program can end with an error.
    DCLR @BasicError
    XML LINKED_PROGRAM
    BS ShowLinkError

    DropArguments:
    DCH @StackBefore,@ValueStack
    BR Done
    XML POP_VALUE
    B DropArguments

    Done:
    B StatementBranches::ToEndCall
.endproc

;; Clears the value.
.proc ClearValue
    CLR @Fac
    MOVE 7,@Fac,@Fac+1
    RTN
.endproc

;; CALL CHARPAT: the patterns of characters as digits of 16.
.proc CallCharpat
    PatternPlace = $10
    DigitPlace = $12
    ByteCount = $15
    ConversionError = $54

    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR LoadSyntaxError::SyntaxError

    Next:
    XML GET_TOKEN
    XML PARSE_UP_TO
    .byte TOKEN_RIGHT_PARENTHESIS
    CEQ TYPE_STRING,@ValueType
    BS LoadMismatchError
    XML TO_INTEGER
    CEQ 3,@ConversionError
    BS ArgumentError
    DCGE 32,@Fac
    BR ArgumentError
    DCGT 143,@Fac
    BS ArgumentError
    DSLL @Fac,3
    DST CharacterPatterns,@PatternPlace
    DADD @Fac,@PatternPlace
    DST 16,@StringSize
    XML GET_STRING_SPACE
    DST @NewString,@DigitPlace
    ST 8,@ByteCount

    NextByte:
    ST RAM(@PatternPlace),RAM(@DigitPlace)
    SRL RAM(@DigitPlace),4
    ADD '0',RAM(@DigitPlace)
    CGT '9',RAM(@DigitPlace)
    BR HighDigit
    ADD 7,RAM(@DigitPlace)

    HighDigit:
    DINC @DigitPlace
    ST RAM(@PatternPlace),RAM(@DigitPlace)
    AND 15,RAM(@DigitPlace)
    ADD '0',RAM(@DigitPlace)
    CGT '9',RAM(@DigitPlace)
    BR LowDigit
    ADD 7,RAM(@DigitPlace)

    LowDigit:
    DINC @PatternPlace
    DINC @DigitPlace
    DEC @ByteCount
    CZ @ByteCount

    MoreBytes:
    BR NextByte
    XML GET_TOKEN
    XML READ_NAME
    XML FIND_VALUE
    XML PUSH_VALUE

    CheckString:
    CEQ TYPE_STRING,@ValueType
    BR LoadMismatchError
    DST TEMPORARY_STRING,@Fac
    DST @NewString,@StringAddress
    DST 16,@StringLength
    XML ASSIGN_VALUE
    CEQ TOKEN_COMMA,@CurrentToken
    BS Next
    B CallPeek::EndCall
.endproc

;; Shows the error of a program in machine code, as the utility ERR has its number.
.proc ShowLinkError
    CASE @BasicError
    BR CallLink::DropArguments
    BR CallLink::DropArguments
    BR LoadNumberError::NumericOverflow
    BR LoadSyntaxError::SyntaxError
    BR AfterSubprogramError
    BR QuotesError
    BR NameTooLongError
    BR LoadMismatchError
    BR OptionBaseError
    BR ImproperNameError
    BR LoadImageError
    BR LoadMemoryFull::MemoryFull
    BR StackError
    BR NextError
    BR LoadNestingError
    BR NotInSubprogramError
    BR RecursiveError
    BR SubEndError
    BR ReturnError
    BR TruncatedError
    BR SubscriptError
    BR SpeechError
    BR LineNotFoundError
    BR LineNumberError
    BR LineTooLongError
    BR ContinueError
    BR CommandError
    BR ProgramOnlyError
    BR ArgumentError
    BR NoProgramError
    BR ValueError
    BR ArgumentListError
    BR LoadInputError
    BR LoadDataError::DataError
    BR LoadFileError
    BR CallLink::DropArguments
    BR IoError
    BR SubprogramError
    BR CallLink::DropArguments
    BR LoadProtectionError
    BR LoadCharacterError::CharacterError
    BR OverflowWarning
    BR TruncatedWarning
    BR NoProgramWarning
    BR InputWarning
    BR IoWarning
    BR LineWarning
.endproc

;; The errors. The first of some of them closes the file.
.proc LoadNumberError
    CALL CloseAfterError

    NumericOverflow:
    CALL EditorBranches::ToShowError
    .byte ERROR_OVERFLOW
.endproc

.proc LoadSyntaxError
    CALL CloseAfterError

    SyntaxError:
    CALL EditorBranches::ToShowError
    .byte ERROR_SYNTAX
.endproc

.proc AfterSubprogramError
    CALL EditorBranches::ToShowError
    .byte ERROR_AFTER_SUBPROGRAM
.endproc

.proc QuotesError
    CALL EditorBranches::ToShowError
    .byte ERROR_QUOTES
.endproc

.proc NameTooLongError
    CALL EditorBranches::ToShowError
    .byte ERROR_NAME_LENGTH
.endproc

.proc LoadMismatchError
    CALL EditorBranches::ToShowError
    .byte ERROR_MISMATCH
.endproc

.proc OptionBaseError
    CALL EditorBranches::ToShowError
    .byte ERROR_OPTION_BASE
.endproc

.proc ImproperNameError
    CALL EditorBranches::ToShowError
    .byte ERROR_IMPROPER_NAME
.endproc

.proc LoadImageError
    CALL EditorBranches::ToShowError
    .byte ERROR_IMAGE
.endproc

.proc LoadMemoryFull
    CALL CloseAfterError

    MemoryFull:
    CALL EditorBranches::ToShowError
    .byte ERROR_MEMORY_FULL
.endproc

.proc StackError
    CALL EditorBranches::ToShowError
    .byte ERROR_STACK_OVERFLOW
.endproc

.proc NextError
    CALL EditorBranches::ToShowError
    .byte ERROR_NEXT
.endproc

.proc LoadNestingError
    CALL EditorBranches::ToShowError
    .byte ERROR_NESTING
.endproc

.proc NotInSubprogramError
    CALL EditorBranches::ToShowError
    .byte ERROR_NOT_IN_SUBPROGRAM
.endproc

.proc RecursiveError
    CALL EditorBranches::ToShowError
    .byte ERROR_RECURSIVE_CALL
.endproc

.proc SubEndError
    CALL EditorBranches::ToShowError
    .byte ERROR_SUBEND
.endproc

.proc ReturnError
    CALL EditorBranches::ToShowError
    .byte ERROR_RETURN
.endproc

.proc TruncatedError
    CALL EditorBranches::ToShowError
    .byte ERROR_TRUNCATED
.endproc

.proc SubscriptError
    CALL EditorBranches::ToShowError
    .byte ERROR_SUBSCRIPT
.endproc

.proc SpeechError
    CALL EditorBranches::ToShowError
    .byte ERROR_SPEECH_LENGTH
.endproc

.proc LineNotFoundError
    CALL EditorBranches::ToShowError
    .byte ERROR_LINE_NOT_FOUND
.endproc

.proc LineNumberError
    CALL EditorBranches::ToShowError
    .byte ERROR_LINE_NUMBER
.endproc

.proc LineTooLongError
    CALL EditorBranches::ToShowError
    .byte ERROR_LINE_LENGTH
.endproc

.proc ContinueError
    CALL EditorBranches::ToShowError
    .byte ERROR_CONTINUE
.endproc

.proc CommandError
    CALL EditorBranches::ToShowError
    .byte ERROR_COMMAND
.endproc

.proc ProgramOnlyError
    CALL EditorBranches::ToShowError
    .byte ERROR_PROGRAM_ONLY
.endproc

.proc ArgumentError
    CALL EditorBranches::ToShowError
    .byte ERROR_ARGUMENT
.endproc

.proc NoProgramError
    CALL EditorBranches::ToShowError
    .byte ERROR_NO_PROGRAM
.endproc

.proc ValueError
    CALL EditorBranches::ToShowError
    .byte ERROR_VALUE
.endproc

.proc ArgumentListError
    CALL EditorBranches::ToShowError
    .byte ERROR_ARGUMENT_LIST
.endproc

.proc LoadInputError
    CALL EditorBranches::ToShowError
    .byte ERROR_INPUT
.endproc

.proc LoadDataError
    CALL CloseAfterError

    DataError:
    CALL EditorBranches::ToShowError
    .byte ERROR_DATA
.endproc

.proc LoadFileError
    CALL EditorBranches::ToShowError
    .byte ERROR_FILE
.endproc

.proc IoError
    CALL EditorBranches::ToShowError
    .byte ERROR_IO
.endproc

.proc SubprogramError
    CALL EditorBranches::ToShowError
    .byte ERROR_SUBPROGRAM
.endproc

.proc LoadProtectionError
    CALL EditorBranches::ToShowError
    .byte ERROR_PROTECTED
.endproc

.proc LoadCharacterError
    CALL CloseAfterError

    CharacterError:
    CALL EditorBranches::ToShowError
    .byte ERROR_CHARACTER
.endproc

.proc OverflowWarning
    CALL EditorBranches::ToShowWarning
    .byte ERROR_OVERFLOW
    BR CallLink::DropArguments
.endproc

.proc TruncatedWarning
    CALL EditorBranches::ToShowWarning
    .byte ERROR_TRUNCATED
    BR CallLink::DropArguments
.endproc

.proc NoProgramWarning
    CALL EditorBranches::ToShowWarning
    .byte ERROR_NO_PROGRAM
    BR CallLink::DropArguments
.endproc

.proc InputWarning
    CALL EditorBranches::ToShowWarning
    .byte ERROR_INPUT_WARNING
    BR CallLink::DropArguments
.endproc

.proc IoWarning
    CALL EditorBranches::ToShowWarning
    .byte ERROR_IO_WARNING
    BR CallLink::DropArguments
.endproc

.proc LineWarning
    CALL EditorBranches::ToShowWarning
    .byte ERROR_LINE_WARNING
    BR CallLink::DropArguments
    RTN
.endproc

    .res 15, 0

;; The utilities for programs in machine code, for the expansion memory from $2000 on.
Utilities:
    .include "Ti99ExtendedBasicUtilities.asm"

    .res 12, 0

;; The lists of the language's words, of one character and more. <Ti99ExtendedBasicRom.asm> looks a word up here.
LanguageWords:
    .dbyt Words1
    .dbyt Words2
    .dbyt Words3
    .dbyt Words4
    .dbyt Words5
    .dbyt Words6
    .dbyt Words7
    .dbyt Words8
    .dbyt Words9
    .dbyt Words10

Words1:
    .byte "!", TOKEN_TAIL_REMARK
    .byte "#", TOKEN_FILE
    .byte "&", TOKEN_CONCATENATE
    .byte "(", TOKEN_LEFT_PARENTHESIS
    .byte ")", TOKEN_RIGHT_PARENTHESIS
    .byte "*", TOKEN_MULTIPLY
    .byte "+", TOKEN_ADD
    .byte ",", TOKEN_COMMA
    .byte "-", TOKEN_SUBTRACT
    .byte "/", TOKEN_DIVIDE
    .byte ":", TOKEN_COLON
    .byte ";", TOKEN_SEMICOLON
    .byte "<", TOKEN_LESS
    .byte "=", TOKEN_EQUAL
    .byte ">", TOKEN_GREATER
    .byte "^", TOKEN_POWER
    .byte END_OF_WORDS

Words2:
    .byte "::", TOKEN_STATEMENT_END
    .byte "AT", TOKEN_AT
    .byte "GO", TOKEN_GO
    .byte "IF", TOKEN_IF
    .byte "ON", TOKEN_ON
    .byte "OR", TOKEN_OR
    .byte "PI", TOKEN_PI
    .byte "TO", TOKEN_TO
    .byte END_OF_WORDS

Words3:
    .byte "ABS", TOKEN_ABS
    .byte "ALL", TOKEN_ALL
    .byte "AND", TOKEN_AND
    .byte "ASC", TOKEN_ASC
    .byte "ATN", TOKEN_ATN
    .byte "BYE", COMMAND_BYE
    .byte "CON", COMMAND_CON
    .byte "COS", TOKEN_COS
    .byte "DEF", TOKEN_DEF
    .byte "DIM", TOKEN_DIM
    .byte "END", TOKEN_END
    .byte "EOF", TOKEN_EOF
    .byte "EXP", TOKEN_EXP
    .byte "FOR", TOKEN_FOR
    .byte "INT", TOKEN_INT
    .byte "LEN", TOKEN_LEN
    .byte "LET", TOKEN_LET
    .byte "LOG", TOKEN_LOG
    .byte "MAX", TOKEN_MAX
    .byte "MIN", TOKEN_MIN
    .byte "NEW", COMMAND_NEW
    .byte "NOT", TOKEN_NOT
    .byte "NUM", COMMAND_NUM
    .byte "OLD", COMMAND_OLD
    .byte "POS", TOKEN_POS
    .byte "REC", TOKEN_REC
    .byte "REM", TOKEN_REM
    .byte "RES", COMMAND_RES
    .byte "RND", TOKEN_RND
    .byte "RUN", TOKEN_RUN
    .byte "SGN", TOKEN_SGN
    .byte "SIN", TOKEN_SIN
    .byte "SQR", TOKEN_SQR
    .byte "SUB", TOKEN_SUB
    .byte "TAB", TOKEN_TAB
    .byte "TAN", TOKEN_TAN
    .byte "VAL", TOKEN_VAL
    .byte "XOR", TOKEN_XOR
    .byte END_OF_WORDS

Words4:
    .byte "BASE", TOKEN_BASE
    .byte "BEEP", TOKEN_BEEP
    .byte "CALL", TOKEN_CALL
    .byte "CHR$", TOKEN_CHR_STRING
    .byte "DATA", TOKEN_DATA
    .byte "ELSE", TOKEN_ELSE
    .byte "GOTO", TOKEN_GOTO
    .byte "LIST", COMMAND_LIST
    .byte "NEXT", TOKEN_NEXT
    .byte "OPEN", TOKEN_OPEN
    .byte "READ", TOKEN_READ
    .byte "RPT$", TOKEN_RPT_STRING
    .byte "SAVE", COMMAND_SAVE
    .byte "SEG$", TOKEN_SEG_STRING
    .byte "SIZE", TOKEN_SIZE
    .byte "STEP", TOKEN_STEP
    .byte "STOP", TOKEN_STOP
    .byte "STR$", TOKEN_STR_STRING
    .byte "THEN", TOKEN_THEN
    .byte END_OF_WORDS

Words5:
    .byte "BREAK", TOKEN_BREAK
    .byte "CLOSE", TOKEN_CLOSE
    .byte "DIGIT", TOKEN_DIGIT
    .byte "ERASE", TOKEN_ERASE
    .byte "ERROR", TOKEN_ERROR
    .byte "FIXED", TOKEN_FIXED
    .byte "GOSUB", TOKEN_GOSUB
    .byte "IMAGE", TOKEN_IMAGE
    .byte "INPUT", TOKEN_INPUT
    .byte "MERGE", COMMAND_MERGE
    .byte "PRINT", TOKEN_PRINT
    .byte "TRACE", TOKEN_TRACE
    .byte "USING", TOKEN_USING
    .byte END_OF_WORDS

Words6:
    .byte "ACCEPT", TOKEN_ACCEPT
    .byte "APPEND", TOKEN_APPEND
    .byte "DELETE", TOKEN_DELETE
    .byte "LINPUT", TOKEN_LINPUT
    .byte "NUMBER", COMMAND_NUMBER
    .byte "OPTION", TOKEN_OPTION
    .byte "OUTPUT", TOKEN_OUTPUT
    .byte "RETURN", TOKEN_RETURN
    .byte "SUBEND", TOKEN_SUBEND
    .byte "UALPHA", TOKEN_UALPHA
    .byte "UPDATE", TOKEN_UPDATE
    .byte END_OF_WORDS

Words7:
    .byte "DISPLAY", TOKEN_DISPLAY
    .byte "NUMERIC", TOKEN_NUMERIC
    .byte "RESTORE", TOKEN_RESTORE
    .byte "SUBEXIT", TOKEN_SUBEXIT
    .byte "UNBREAK", TOKEN_UNBREAK
    .byte "UNTRACE", TOKEN_UNTRACE
    .byte "WARNING", TOKEN_WARNING
    .byte END_OF_WORDS

Words8:
    .byte "CONTINUE", COMMAND_CONTINUE
    .byte "INTERNAL", TOKEN_INTERNAL
    .byte "RELATIVE", TOKEN_RELATIVE
    .byte "VALIDATE", TOKEN_VALIDATE
    .byte "VARIABLE", TOKEN_VARIABLE
    .byte END_OF_WORDS

Words9:
    .byte "PERMANENT", TOKEN_PERMANENT
    .byte "RANDOMIZE", TOKEN_RANDOMIZE
    .byte END_OF_WORDS

Words10:
    .byte "RESEQUENCE", COMMAND_RESEQUENCE
    .byte "SEQUENTIAL", TOKEN_SEQUENTIAL
    .byte END_OF_WORDS

;; The messages of the errors, and what CALL ERR says of them.
ErrorTable:
    errorentry ReadyMessage, 0, 0
    errorentry BreakMessage, 0, 0
    errorentry OverflowMessage, 10, 1
    errorentry SyntaxMessage, 14, 9
    errorentry AfterSubprogramMessage, 16, 9
    errorentry QuotesMessage, 17, 9
    errorentry NameLengthMessage, 19, 9
    errorentry MismatchMessage, 24, 9
    errorentry OptionBaseMessage, 25, 9
    errorentry ImproperNameMessage, 28, 9
    errorentry ImageMessage, 36, 9
    errorentry MemoryFullMessage, 39, 9
    errorentry StackMessage, 40, 9
    errorentry NextMessage, 43, 9
    errorentry NestingMessage, 44, 9
    errorentry NotInSubprogramMessage, 47, 9
    errorentry RecursiveMessage, 48, 9
    errorentry SubEndMessage, 49, 9
    errorentry ReturnMessage, 51, 9
    errorentry TruncatedMessage, 54, 1
    errorentry SubscriptMessage, 57, 9
    errorentry SpeechLengthMessage, 56, 9
    errorentry LineNotFoundMessage, 60, 9
    errorentry LineNumberMessage, 61, 9
    errorentry LineLengthMessage, 62, 9
    errorentry ContinueMessage, 67, 9
    errorentry CommandMessage, 69, 9
    errorentry ProgramOnlyMessage, 70, 9
    errorentry ArgumentMessage, 74, 9
    errorentry NoProgramMessage, 78, 1
    errorentry ValueMessage, 79, 9
    errorentry ArgumentListMessage, 81, 9
    errorentry InputMessage, 83, 1
    errorentry DataMessage, 84, 9
    errorentry FileMessage, 109, 9
    errorentry IoMessage, 130, 1
    errorentry IoMessage, 130, 9
    errorentry SubprogramMessage, 135, 9
    errorentry LineNotFoundMessage, 60, 1
    errorentry ProtectionMessage, 97, 9
    errorentry CharacterMessage, 20, 9
    errorentry InputMessage, 83, 9

;; Shows where an error was, in a subprogram that a program has called or in a function, and from where that was called.
;; Out: condition = set when it was shown
.proc TraceBack
    CallerEntry = $54
    NameSizeLow = $55
    PutPlace = $56
    ErrorSeverity = $57
    SubprogramPlace = $5A
    ShownNumber = $5E

    DST @ValueStack,@Fac+8

    Next:
    DCH @ValueStackBase,@Fac+8
    BR None
    CEQ TYPE_PARAMETER,RAM(2(Fac+8))
    BS Function
    CEQ TYPE_FUNCTION,RAM(2(Fac+8))
    BR NotError
    DSUB 8,@ValueStack
    BR Function

    NotError:
    CEQ TYPE_SUBPROGRAM,RAM(2(Fac+8))
    BS Subprogram
    DSUB 8,@Fac+8
    BR Next

    None:
    RTN

    Function:
    CLR @PutPlace
    EX @ProgramRuns,@PutPlace
    CEQ 1,@ErrorSeverity
    BR WithScreen
    CALL PrintMessage
    BR Shown

    WithScreen:
    CALL PrintErrorScreen

    Shown:
    ST @PutPlace,@ProgramRuns
    DST @ProgramPointer,@Arg
    CALL FindLineOf
    DST ('I' + SCREEN_OFFSET) * $100 | ('N' + SCREEN_OFFSET),RAM(InputRow+4)
    DST InputRow+7,@ScreenPlace
    CALL PutNumber
    XML SCROLL_SCREEN

    NextLevel:
    DST RAM(@Fac+8),@Arg

    Deeper:
    DSUB 8,@Fac+8
    DCH @ValueStackBase,@Fac+8
    BR LastLevel
    CEQ TYPE_PARAMETER,RAM(2(Fac+8))
    BR CheckEnd
    DCEQ @Arg,RAM(@Fac+8)
    BR FunctionFrom
    MOVE 15,ROM(SelfReferenceText),RAM(InputRow+4)
    XML SCROLL_SCREEN

    SkipSame:
    DSUB 8,@Fac+8

    CheckSame:
    CEQ TYPE_PARAMETER,RAM(2(Fac+8))
    BR NotSame
    DCEQ @Arg,RAM(@Fac+8)
    BR NextLevel
    DSUB 8,@Fac+8
    BR CheckSame

    NotSame:
    CGT TYPE_STRING,RAM(2(Fac+8))
    BR SkipSame

    FunctionFrom:
    MOVE 11,ROM(CalledFromText),RAM(InputRow+4)
    CALL FindLineOf
    DST InputRow+16,@ScreenPlace
    CALL PutNumber
    XML SCROLL_SCREEN
    BR NextLevel

    CheckEnd:
    CHE TYPE_GOSUB,RAM(2(Fac+8))
    BR Deeper

    FindSubprogram:
    DCH ValueStackStart,@Fac+8
    BR LastLevel
    CEQ TYPE_SUBPROGRAM,RAM(2(Fac+8))
    BS Subprograms
    DSUB 8,@Fac+8

    NotFound:
    BR FindSubprogram

    LastLevel:
    CZ @ProgramRuns
    BS Set
    MOVE 11,ROM(CalledFromText),RAM(InputRow+4)
    DST InputRow+16,@ScreenPlace
    CALL StatementBranches::ToPutThisLine
    XML SCROLL_SCREEN

    Set:
    BR ReturnSet

    Subprogram:
    CEQ 1,@ErrorSeverity
    BR WithScreen2
    CALL PrintMessage
    BR SubprogramShown

    WithScreen2:
    CALL PrintErrorScreen

    SubprogramShown:
    CZ @ProgramRuns
    BS ReturnSet

    Subprograms:
    CZ @ProgramRuns
    BS Return
    DST ('I' + SCREEN_OFFSET) * $100 | ('N' + SCREEN_OFFSET),RAM(InputRow+4)
    DST InputRow+8,@PutPlace

    NextSubprogram:
    DST RAM(@Fac+8),@SubprogramPlace
    CLR @CallerEntry
    ST RAM(1(SubprogramPlace)),@NameSizeLow
    DST RAM(4(SubprogramPlace)),@SubprogramPlace
    MOVE @CallerEntry,RAM(@SubprogramPlace),RAM(@PutPlace)

    NextCharacter:
    ADD SCREEN_OFFSET,RAM(@PutPlace)
    DINC @PutPlace
    DDEC @CallerEntry
    DCZ @CallerEntry
    BR NextCharacter
    XML SCROLL_SCREEN
    MOVE 11,ROM(CalledFromText),RAM(InputRow+4)
    DST @Fac+8,@CallerEntry
    DST RAM(6(Fac+8)),@Fac+8
    DCZ @Fac+8
    BS MainProgram
    DST InputRow+17,@PutPlace
    BR NextSubprogram

    MainProgram:
    DST RAM(-6(CallerEntry)),@ShownNumber
    CALL ReadLineAt
    DST InputRow+17,@ScreenPlace
    CALL PutNumber
    XML SCROLL_SCREEN

    ReturnSet:
    CEQ @0,@0

    Return:
    RTNC
.endproc

;; Reads the number of a line.
;; In: $5E = two more than its place in the line number table
;; Out: $5E = the number
.proc ReadLineAt
    ReadWord = $58
    ShownNumber = $5E

    DDECT @ShownNumber
    CALL FileBranches::ToReadProgramAt
    .byte ShownNumber
    DST @ReadWord,@ShownNumber
    RTN
.endproc

;; Finds the line that a place in the program belongs to.
;; In: Arg = the place
;; Out: $5E = the line's number
.proc FindLineOf
    ReadWord = $58
    ShownNumber = $5E
    EntryPlace = $60
    LargestStart = $62

    DST @FirstLine,@EntryPlace
    DINCT @EntryPlace
    DST @EntryPlace,@ShownNumber
    DCLR @LargestStart

    Next:
    DCHE @LastLine,@EntryPlace
    BS Found
    CALL FileBranches::ToReadProgramAt
    .byte EntryPlace
    DCGT @Arg,@ReadWord
    BS Skip
    DCH @LargestStart,@ReadWord
    BR Skip
    DST @EntryPlace,@ShownNumber
    DST @ReadWord,@LargestStart

    Skip:
    DADD 4,@EntryPlace

    Again:
    BR Next

    Found:
    CALL ReadLineAt
    AND .lobyte(~BREAKPOINT),@ShownNumber
    RTN
.endproc

    .res 93, 0

;; Shows a line to change it, when its number was typed with the up or down key.
.proc EditTypedNumber
    DCEQ @LastLine,@FirstLine
    BR Find
    B CommandRun::NoProgram

    Find:
    XML DO_TASK
    .byte TASK_FIND_LINE
    BR EditFoundLine::NotFound
.endproc

;; Shows a line and lets it be changed.
.proc EditFoundLine
    Options = $04
    OutputColumn = $06
    LastColumn = $07
    PutPlace = $08
    CrunchEnd = $0A
    CharacterOffset = $17
    ReadWord = $58
    LastPlace = $5E
    LastPlaceLow = $5F
    Unchanged = $60
    OtherNumber = $62

    ST SCREEN_COLUMNS - 3,@OutputColumn
    ST SCREEN_OFFSET,@CharacterOffset
    ST SCREEN_COLUMNS - 4,@LastColumn
    DCLR @Options
    CZ @RamTop
    BS List
    CALL FileBranches::ToCopyLine

    List:
    CALL EditorBranches::ToListLine
    CH @LastColumn,@OutputColumn
    BR Shown
    XML SCROLL_SCREEN
    DSUB SCREEN_COLUMNS,@ScreenPlace
    DSUB SCREEN_COLUMNS - 4,@PutPlace

    Shown:
    DST @ScreenPlace,@LastPlace
    AND .lobyte(-SCREEN_COLUMNS),@LastPlaceLow
    DADD 5 * SCREEN_COLUMNS - 3,@LastPlace
    DST @PutPlace,@InputEnd
    DCHE @InputEnd,@LastPlace
    BS Read
    DST InputRowEnd + SCREEN_COLUMNS - 1,@LastPlace

    Read:
    CALL EditorBranches::ToFrom
    CALL KeepForRedo
    CZ @RamTop
    BS CheckNumberMode
    DST @ReadWord,@LinePointer

    CheckNumberMode:
    ; The up and down keys go to the line before and the next one.
    CLOG FLAG_NUMBER,@BasicFlags
    BR AsEnter
    CEQ KEY_UP,@KeyCode
    BR CheckDown
    DADD 4,@LinePointer
    DCH @LastLine,@LinePointer
    BS AsEnter
    BR OtherLine

    CheckDown:
    CEQ KEY_DOWN,@KeyCode
    BR CheckChanged
    DSUB 4,@LinePointer
    DCHE @FirstLine,@LinePointer
    BS OtherLine

    AsEnter:
    ST KEY_ENTER,@KeyCode
    BR CheckChanged

    OtherLine:
    CALL FileBranches::ToReadNumberAt
    .byte LinePointer
    DST @ReadWord,@OtherNumber

    CheckChanged:
    ; A line that wasn't changed isn't stored.
    CZ @Unchanged
    BR Next
    DST CrunchBuffer,@CrunchEnd
    XML CRUNCH
    .byte CRUNCH_LINE
    DCZ @BasicError
    BS Crunched
    B NoProgramLeft::DoRequest

    Crunched:
    DCZ @Fac
    BR Store
    B NoProgramLeft::Do

    Store:
    CALL StoreLine

    Next:
    DST @OtherNumber,@Fac
    CEQ KEY_ENTER,@KeyCode
    BR EditTypedNumber::Find
    B NoProgramLeft::Restart

    NotFound:
    B NameTooLong::LineNotFound
.endproc

;; Keeps the line that was typed for the REDO key, and where on the screen it was.
;; Out: ScreenPlace = the start of the line's text
.proc KeepForRedo
    AND .lobyte(-SCREEN_COLUMNS),@ScreenPlace+1
    INCT @ScreenPlace+1
    DST @InputEnd,@Fac
    DSUB @ScreenPlace,@Fac
    BS Places

    ; What is longer than five rows isn't kept.
    DCH 5 * SCREEN_COLUMNS,@Fac
    BR Copy
    DST 5 * SCREEN_COLUMNS,@Fac

    Copy:
    MOVE @Fac,RAM(@ScreenPlace),RAM(RedoLine)

    Places:
    DST @ScreenPlace,RAM(RedoStart)
    DST @InputEnd,RAM(RedoEnd)

    NextRow:
    ; The places are for when the line is at the screen's bottom again.
    DCHE InputRow + 2 - 4 * SCREEN_COLUMNS,RAM(RedoStart)
    BS CheckEnd
    DADD SCREEN_COLUMNS,RAM(RedoEnd)
    DADD SCREEN_COLUMNS,RAM(RedoStart)

    Check:
    BR NextRow

    CheckEnd:
    DCH InputRowEnd,RAM(RedoEnd)
    BR Return
    DST InputRowEnd,RAM(RedoEnd)

    Return:
    RTN
.endproc

    .res 1802, 0
    .dbyt $DD3B               ; the CRC of the bytes before it, as at the end of the first GROM
