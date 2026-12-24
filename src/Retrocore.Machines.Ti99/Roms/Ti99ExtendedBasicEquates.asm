; retrocore: style=strict
;
; TI-99/4A TI Extended BASIC: the names that the GROMs' source and the ROM's share
;
;; The scratchpad, the tokens, the kinds of values, and the flags, for <Ti99ExtendedBasic.asm> and
;; <Ti99ExtendedBasicRom.asm>, which include this source. Each has set <Scratchpad> before: GPL has the scratchpad's
;; places from $8300, and the ROM addresses.

; The scratchpad, from $8300. What isn't here is used by one routine and another for different things.

;; How many bytes a string needs, in a word.
StringSize = Scratchpad + $0C

;; The strings' first address, the highest: they grow down.
StringTop = Scratchpad + $18

;; The strings' next free address, where the value stack has to end.
ValueStackLimit = Scratchpad + $1A

;; The last string that was made.
NewString = Scratchpad + $1C

;; The start of the statement that runs.
StatementStart = Scratchpad + $1E

;; The place on the screen that is read or written.
ScreenPlace = Scratchpad + $20

;; What the ROM wants of <ServeRom>, in the second byte, or its error for <ShowRomError> in the first.
BasicError = Scratchpad + $22
BasicRequest = Scratchpad + $23

;; <ValueStack> when it is empty.
ValueStackBase = Scratchpad + $24

;; The address of <ServeRom> for the ROM.
BasicServices = Scratchpad + $26

;; The address of <ProgramServices> for the ROM.
GplRoutines = Scratchpad + $28

;; The line's end on the screen, or in a file's record.
InputEnd = Scratchpad + $2A

;; The program's next byte.
ProgramPointer = Scratchpad + $2C

;; The line's address in the line number table, two bytes on while a program runs.
LinePointer = Scratchpad + $2E

;; The line number table's start, whose last entry is the program's first line.
FirstLine = Scratchpad + $30

;; The line number table's last byte. The two are the same without a program.
LastLine = Scratchpad + $32

;; The next DATA item, or 0 in the first byte when there are no more.
DataPointer = Scratchpad + $34

;; The DATA line's address in the line number table.
DataLine = Scratchpad + $36

;; Where the console's GROM has the constants for the ROM's functions.
FunctionConstants = Scratchpad + $38

;; The first of the subprograms that the program has or calls.
FirstSubprogram = Scratchpad + $3A

;; The first open file's block.
FirstFile = Scratchpad + $3C

;; The first symbol, of the program or of the subprogram that runs.
SymbolTable = Scratchpad + $3E

;; The first free byte below the symbols.
SymbolsEnd = Scratchpad + $40

;; The token or character that was read last.
CurrentToken = Scratchpad + $42

;; The arrays' first subscript, 0 or 1.
OptionBase = Scratchpad + $43

;; Not 0 while a program runs.
ProgramRuns = Scratchpad + $44

;; The FLAG_ bits.
BasicFlags = Scratchpad + $45

;; How often <CrunchBuffer> got another line, in a word: a FOR in a line that isn't there any more is no good.
CrunchCount = Scratchpad + $46

;; The value stack's entry of the subprogram that runs, or 0.
LastCall = Scratchpad + $48

;; The value: a number of eight bytes, or a string.
Fac = Scratchpad + $4A

;; The other value.
Arg = Scratchpad + $5C

;; Where a string is copied from.
StringSource = Scratchpad + $66

;; The value stack's top entry.
ValueStack = Scratchpad + $6E

;; VDP RAM's last address for BASIC.
MemoryTop = Scratchpad + $70
DataStack = Scratchpad + $72
SubroutineStack = Scratchpad + $73
KeyboardNumber = Scratchpad + $74
KeyCode = Scratchpad + $75
JoystickY = Scratchpad + $76
JoystickX = Scratchpad + $77
RandomByte = Scratchpad + $78
VdpTimer = Scratchpad + $79

;; The number of the last sprite that moves.
MovingSprites = Scratchpad + $7A

;; The video chip's status, as the console's interrupt has read it.
VdpStatus = Scratchpad + $7B
GplStatus = Scratchpad + $7C
CharacterBuffer = Scratchpad + $7D
ScreenRow = Scratchpad + $7E
ScreenColumn = Scratchpad + $7F

;; The last address for a program in the expansion memory, or 0 without that.
RamTop = Scratchpad + $84

;; The first free byte below the program and the numbers in the expansion memory.
RamEnd = Scratchpad + $86

;; Not 0 while the ROM takes the program from the expansion memory.
RunsInRam = Scratchpad + $89

;; The data stack's place for the count of an array's subscripts.
SubscriptCount = Scratchpad + $B0
RandomSeed = Scratchpad + $C0

;; The address of the sound list that plays.
SoundList = Scratchpad + $CC
SoundTimer = Scratchpad + $CE

;; Counts up to the time when the console blanks the screen.
ScreenTimer = Scratchpad + $D6

;; The sound chip's port.
SoundPort = Scratchpad + $100
; The value's parts for a string: a word that says whose it is, the kind, its address and its length.
ValueType = Fac + 2
StringAddress = Fac + 4
StringLength = Fac + 6

; VDP RAM.
SCREEN_COLUMNS = 32

;; The screen's last row, where lines are typed.
InputRow = 23 * SCREEN_COLUMNS
InputRowEnd = InputRow + SCREEN_COLUMNS - 2

;; The sprites' places, characters and colors, four bytes each.
SpriteTable = $0300

;; The patterns of the characters as the screen has them, from code 0. Those before the space aren't there.
CharacterPatterns = $0300

;; Ends the table of the 28 sprites.
SpriteTableEnd = $0370

;; Not 0 until DSK1.LOAD was tried.
LoadsAtStart = $0371

;; The line where RUN starts the program, in the line number table.
RunLine = $0372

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

;; Where the variables of INPUT are in the program.
StatementPlace = $03AA

;; The same place for CALL SPRITE and the others: the sprite's number, from 1.
SpriteNumber = $03AA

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

;; What <MoveProgram> needs: the last addresses of the program.
OldEnd = $03BC
NewEnd = $03BE

;; Where a part of the scratchpad is kept.
SavedScratchpad = $03C0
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
ProgramFile = ValueStackStart + 8
ListFile = ValueStackStart + 16

;; The lowest address for the program, and for what else grows down.
LowestProgram = $0A98

; What the screen's characters have more than their codes.
SCREEN_OFFSET = $60
BLANK = ' ' + SCREEN_OFFSET
CURSOR = $7E

;; The character at the ends of the screen's rows, which isn't part of a line.
EDGE = $7F

; <BasicFlags>' bits.
;; NUM gives the lines' numbers.
FLAG_NUMBER = $01

;; ON WARNING NEXT: the program goes on without a word.
FLAG_NO_WARNING = $02

;; ON WARNING STOP.
FLAG_STOP_WARNING = $04

;; The parameter of a function gets a symbol.
FLAG_PARAMETER = $08
FLAG_TRACE = $10

;; ON BREAK NEXT.
FLAG_NO_BREAK = $40

;; The program can't be listed or changed.
FLAG_PROTECTED = $80

; <ScanFlags>, for the scan of a program.
;; There was a SUBEND, after which only a SUB can come.
SCAN_ENDED = $01

;; There was an array or OPTION BASE, after which OPTION BASE can't be.
SCAN_ARRAY = $02

;; The name that DEF gives.
SCAN_FUNCTION = $04

;; In a subprogram.
SCAN_SUBPROGRAM = $08
SCAN_STRING = $10

;; A parameter of SUB.
SCAN_PARAMETER = $20

;; After THEN or ELSE.
SCAN_THEN = $40

;; The name is used, and not declared by DIM.
SCAN_USE = $80

; The kinds of <ValueType>, over the largest one of a number.
LAST_NUMBER = $63
TYPE_STRING = $65

;; <TYPE_STRING> in a word, with 0 in the byte after it.
STRING_WORD = $6500

TYPE_GOSUB = $66
TYPE_LOOP = $67
;; A function of DEF that is being evaluated, with its parameter.
TYPE_PARAMETER = $68
TYPE_ERROR = $69
TYPE_SUBPROGRAM = $6A
;; The entry of <TYPE_PARAMETER> before the parameter has its symbol.
TYPE_FUNCTION = $70

;; For a string's address when it belongs to no variable.
TEMPORARY_STRING = $001C

; Symbols.
;; Where a symbol has the address of the next one.
SYMBOL_LINK = 2

;; Where a symbol has the address of its name.
SYMBOL_NAME = 4

;; Where a symbol has its value, or its parameters.
SYMBOL_VALUE = 6

; The first byte of a symbol.
SYMBOL_STRING = $80
SYMBOL_FUNCTION = $40

;; The value is elsewhere, as for a parameter by reference.
SYMBOL_SHARED = $20

;; For a subprogram's symbol: it runs.
SYMBOL_RUNS = $80

;; How many subscripts an array has.
SYMBOL_DIMENSIONS = $07
SYMBOL_KIND = SYMBOL_STRING | SYMBOL_FUNCTION | SYMBOL_DIMENSIONS

; What `XML $73` makes of a number, as bits.
;; For a place of its own, with <FORMAT_SIGN>'s and the others' parts, and otherwise the shortest text.
FORMAT_FIXED = $01

;; The place has room for a sign.
FORMAT_SIGN = $02

;; An explicit sign for a number that isn't negative.
FORMAT_PLUS = $04

;; An exponent.
FORMAT_EXPONENT = $08

;; An exponent with three digits.
FORMAT_LONG_EXPONENT = $10

; An open file's block: the next one's address, its number, how far its record is used, and the peripheral access block
; (PAB).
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
PAB_OPEN = 0
PAB_CLOSE = 1
PAB_READ = 2
PAB_WRITE = 3
PAB_RESTORE = 4
PAB_LOAD = 5
PAB_SAVE = 6
PAB_DELETE = 7
PAB_STATUS = 9

; The tokens, and the bit that all of them have.
FIRST_TOKEN = $80
TOKEN_ELSE = $81
TOKEN_STATEMENT_END = $82
TOKEN_TAIL_REMARK = $83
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
TOKEN_IMAGE = $A3
TOKEN_ACCEPT = $A4
TOKEN_ERROR = $A5
TOKEN_WARNING = $A6
TOKEN_SUBEXIT = $A7
TOKEN_SUBEND = $A8
TOKEN_RUN = $A9
TOKEN_LINPUT = $AA
TOKEN_THEN = $B0
TOKEN_TO = $B1
TOKEN_STEP = $B2
TOKEN_COMMA = $B3
TOKEN_SEMICOLON = $B4
TOKEN_COLON = $B5
TOKEN_RIGHT_PARENTHESIS = $B6
TOKEN_LEFT_PARENTHESIS = $B7
TOKEN_CONCATENATE = $B8
TOKEN_OR = $BA
TOKEN_AND = $BB
TOKEN_XOR = $BC
TOKEN_NOT = $BD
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
TOKEN_PI = $DD
TOKEN_REC = $DE
TOKEN_MAX = $DF
TOKEN_MIN = $E0
TOKEN_RPT_STRING = $E1
TOKEN_NUMERIC = $E8
TOKEN_DIGIT = $E9
TOKEN_UALPHA = $EA
TOKEN_SIZE = $EB
TOKEN_ALL = $EC
TOKEN_USING = $ED
TOKEN_BEEP = $EE
TOKEN_ERASE = $EF
TOKEN_AT = $F0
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
TOKEN_VALIDATE = $FE
; The commands, which only a typed line can start with.
COMMAND_NEW = 0
COMMAND_CON = 1
COMMAND_CONTINUE = 1
COMMAND_LIST = 2
COMMAND_BYE = 3
COMMAND_NUM = 4
COMMAND_NUMBER = 4
COMMAND_OLD = 5
COMMAND_RES = 6
COMMAND_RESEQUENCE = 6
COMMAND_SAVE = 7
COMMAND_MERGE = 8

;; Ends a list of words.
END_OF_WORDS = $FF
