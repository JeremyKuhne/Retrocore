; retrocore: style=strict
;
; TI-99/4 console GROM 0: the Equation Calculator
;
;; The program EQUATION CALCULATOR of the TI-99/4's menu, whose item is in TI BASIC's first GROM. The TI-99/4A has none.
;;
;; It takes an expression or an assignment on the screen's last line, and gives it to TI BASIC: an expression becomes a
;; PRINT statement. The variables' values stay in a table on the screen, of ten numbers. The last six rows are its work
;; area, which TI BASIC's scrolling keeps to while <CalculatorRuns> isn't 0. NEW starts it again, and BYE leaves it.
;;
;; The down arrow brings back the line at <KeptLine>, and the up arrow puts the last line there.
;;
;; Maintained by hand, a part of [the monitor](Ti99Monitor.asm).

; TI BASIC's scratchpad and VDP RAM. The names are those of [its source](Ti99Basic.asm), but for LineError and
; ValueAddress, which are BasicError and StringAddress there.
StringTop = $18
ValueStackLimit = $1A
ScreenPlace = $20
LineError = $22
ValueStackBase = $24
InputEnd = $2A
ProgramPointer = $2C
SymbolTable = $3E
FreeEnd = $40
CurrentToken = $42
InputLimit = $5E

;; Not 0 while the Equation Calculator runs.
CalculatorRuns = $82
BasicFlags = $88

;; A symbol's value, from <FIND_VALUE>.
ValueAddress = Fac + 4
CrunchBuffer = $0320
CursorPattern = $03F0
CalculatorStack = $0680
CalculatorMemoryTop = $0FEA

;; $FF for an assignment without LET, else 0. Only then does the variable go into the table.
IsAssignment = $0FEB

;; The addresses of the table's variables' symbols, or 0, by their rows.
TableSymbols = $0FEC
TABLE_ROWS = 10

; Entries of TI BASIC, and its data.
BasicPatterns = $201C
BasicCrunchLine = $214D
BasicCursor = $217D
BasicScan = $2840
BasicEditLine = $2870
BasicScroll = $4D00
BasicFramePatterns = $57D7
CantDoThatText = $20BD

; TI BASIC's screen has its characters at $60 more.
SCREEN_OFFSET = $60

;; The characters of TI's sign and the frame, as they are on the screen.
SIGN = $C0
FRAME_ACROSS = $C9
FRAME_DOWN = $CA
FRAME_TOP_LEFT = $CB
FRAME_TOP_RIGHT = $CC
FRAME_BOTTOM_RIGHT = $CD
FRAME_BOTTOM_LEFT = $CE

InputLine = 23 * SCREEN_COLUMNS + 2
INPUT_LENGTH = 28

;; A line that the arrow keys keep and bring back, in the frame's own part of the screen.
KeptLine = 16 * SCREEN_COLUMNS + 2

;; The column after the names in the table's first row, where its = is.
TableNames = 5 * SCREEN_COLUMNS + 17
VALUE_LENGTH = 12

; TI BASIC's tokens.
COMMAND_NEW = 1
COMMAND_BYE = 4
COMMAND_LAST = 9
TOKEN_DIM = $8A
TOKEN_LET = $8D
TOKEN_PRINT = $9C
TOKEN_COMMA = $B3
TOKEN_RIGHT_PARENTHESIS = $B6
TOKEN_LEFT_PARENTHESIS = $B7
TOKEN_EQUAL = $BE
TOKEN_QUOTED = $C7
TOKEN_UNQUOTED = $C8

; XML's routines for TI BASIC.
READ_NAME = $13
FIND_VALUE = $14
GET_TOKEN = $1B

; FMT's instructions that only this program needs.
;; One character to the right, by its code.
.macro htex1 character
    .byte 1 - 1, character
.endmacro

;; Characters to the right, as TI BASIC's screen has them.
.macro hscreen text
    .byte .strlen(text) - 1
    .repeat .strlen(text), place
        .byte .strat(text, place) + SCREEN_OFFSET
    .endrepeat
.endmacro

;; How many parentheses are open.
OpenParentheses = $02

;; Where the table's search is, and then where the value goes on the screen.
TablePlace = $00

;; Where a character of the name goes.
NamePlace = Fac + 8
NameAddress = Fac + 6

;; The Equation Calculator.
.proc EquationCalculator
    MOVE 9*8,RAM(Patterns+1*8),RAM($0300+(SIGN-SCREEN_OFFSET)*8)

    Restart:
    ALL ' ' + SCREEN_OFFSET
    ST $88,@SubroutineStack
    CALL BasicPatterns
    MOVE 8,ROM(BasicCursor),RAM(CursorPattern)
    MOVE 41,ROM(BasicFramePatterns),RAM($0300+(FRAME_ACROSS-SCREEN_OFFSET)*8+4)

    ; TI's sign and the title, the table's frame, and the one of the work area's top
    FMT
    hmov 4
    vmov 1
    htex3 SIGN, SIGN + 1, SIGN + 2
    hmov 29
    htex3 SIGN + 3, SIGN + 4, SIGN + 5
    hmov 2
    hscreen "EQUATION CALCULATOR"
    hmov 8
    htex3 SIGN + 6, SIGN + 7, SIGN + 8
    hmov 26
    htex1 FRAME_TOP_LEFT
    hcha 28, FRAME_ACROSS
    htex1 FRAME_TOP_RIGHT
    hmov 2
    rptb TABLE_ROWS
    FrameRow:
    htex1 FRAME_DOWN
    hmov 28
    htex1 FRAME_DOWN
    hmov 2
    fend FrameRow
    htex1 FRAME_BOTTOM_LEFT
    hcha 28, FRAME_ACROSS
    htex1 FRAME_BOTTOM_RIGHT
    hmov 2
    vmov 1
    htex1 FRAME_BOTTOM_LEFT
    hcha 28, FRAME_ACROSS
    htex1 FRAME_BOTTOM_RIGHT
    fend

    ; No variables, and TI BASIC's memory below the table's symbols
    ST $FF,@CalculatorRuns
    DST CalculatorMemoryTop,@MemoryTop
    DST CalculatorStack,@ValueStack
    DST @ValueStack,@ValueStackBase
    DCLR @SymbolTable
    DST @MemoryTop,@FreeEnd
    DST @FreeEnd,@StringTop
    DDEC @StringTop
    DST @StringTop,@ValueStackLimit
    CLR RAM(TableSymbols)
    MOVE 2*TABLE_ROWS-1,RAM(TableSymbols),RAM(TableSymbols+1)
    CALL BasicScroll

    ReadLine:
    DST InputLine+INPUT_LENGTH-1,@InputLimit
    DST @InputLimit,@InputEnd
    DST InputLine,@ScreenPlace
    CLR @BasicFlags
    CLR @LineError
    CALL BasicEditLine
    CEQ 13,@KeyCode                         ; ENTER
    BS TakeLine
    CEQ 10,@KeyCode                         ; the down arrow
    BR KeepLine
    MOVE INPUT_LENGTH,RAM(KeptLine),RAM(InputLine)
    BR ToReadLine

    KeepLine:
    MOVE INPUT_LENGTH,RAM(InputLine),RAM(KeptLine)
    ST ' ' + SCREEN_OFFSET,RAM(InputLine)
    MOVE INPUT_LENGTH-1,RAM(InputLine),RAM(InputLine+1)

    ToReadLine:
    BR ReadLine

    TakeLine:
    ; The line is a row higher after the scrolling
    CALL BasicScroll
    DSUB SCREEN_COLUMNS,@ScreenPlace
    DSUB SCREEN_COLUMNS,@InputEnd
    CALL BasicCrunchLine
    CZ @LineError
    BR ReadLine
    CEQ 1,@CurrentToken                     ; nothing in the line
    BS ReadLine
    DST CrunchBuffer,@ProgramPointer
    XML GET_TOKEN
    CEQ COMMAND_BYE,@CurrentToken
    BR TestNew
    EXIT

    TestNew:
    CEQ COMMAND_NEW,@CurrentToken
    BS Restart
    CHE COMMAND_LAST+1,@CurrentToken
    BR CantDoThat

    ; Is it an assignment, with = outside of parentheses?
    CLR RAM(IsAssignment)
    CLR @OpenParentheses

    NextToken:
    CZ @CurrentToken
    BS LineEnds
    CGE 0,@CurrentToken                     ; a character of a name
    BS SkipToken
    CEQ TOKEN_LEFT_PARENTHESIS,@CurrentToken
    BR TestRight
    INC @OpenParentheses
    BR SkipToken

    TestRight:
    CEQ TOKEN_RIGHT_PARENTHESIS,@CurrentToken
    BR TestEqual
    DEC @OpenParentheses
    B SkipToken

    TestEqual:
    CEQ TOKEN_EQUAL,@CurrentToken
    BR TestFirst
    CZ @OpenParentheses
    BR TestExpression
    DEC RAM(IsAssignment)
    BR Run

    TestFirst:
    ; Only three statements are allowed, by the line's first token
    DCEQ CrunchBuffer+1,@ProgramPointer
    BR TestExpression
    CH TOKEN_COMMA-1,@CurrentToken
    BS TestExpression
    CEQ TOKEN_LET,@CurrentToken
    BS Run
    CEQ TOKEN_PRINT,@CurrentToken
    BS Run
    CEQ TOKEN_DIM,@CurrentToken
    BS Run

    CantDoThat:
    CALL MonitorEntries::Error
    .dbyt CantDoThatText
    BR ReadLine

    TestString:
    ; A string's or a number's text is passed over
    CEQ TOKEN_QUOTED,@CurrentToken
    BS SkipText
    CEQ TOKEN_UNQUOTED,@CurrentToken
    BR SkipToken

    SkipText:
    XML GET_TOKEN
    CLR @Fac
    ST @CurrentToken,@Fac+1
    DADD @Fac,@ProgramPointer

    SkipToken:
    XML GET_TOKEN
    BR NextToken

    LineEnds:
    CZ @OpenParentheses
    BR CantDoThat

    TestExpression:
    CZ @OpenParentheses
    BR TestString

    ; An expression: PRINT goes before it
    MOVE 75,RAM(CrunchBuffer),RAM(CrunchBuffer+76)
    MOVE 75,RAM(CrunchBuffer+76),RAM(CrunchBuffer+1)
    ST TOKEN_PRINT,RAM(CrunchBuffer)

    Run:
    CALL BasicScan
    CZ @LineError
    BR ReadLine
    CZ RAM(IsAssignment)
    BS EndLine

    ; The variable goes into the table when it is a number without subscripts
    DST CrunchBuffer,@ProgramPointer
    XML GET_TOKEN
    XML READ_NAME
    CZ RAM(@Fac)
    BR EndLine
    DST TableSymbols,@TablePlace

    NextRow:
    DCEQ @Fac,RAM(@TablePlace)
    BS ShowValue
    DCHE TableSymbols+2*TABLE_ROWS-1,@TablePlace
    BR TestRow

    ; The table is full: only the value is shown, in the line
    ST 5,@ScreenColumn
    DST InputLine,@TablePlace
    BR PutValue

    TestRow:
    DCZ RAM(@TablePlace)
    BR ToNextRow

    ; A new variable: its name, which ends before the =
    DST @TablePlace,@NamePlace
    DSUB TableSymbols,@NamePlace
    DSLL @NamePlace,4
    DADD TableNames,@NamePlace
    CLR @Fac+4
    ST RAM(1(Fac)),@Fac+5
    DSUB @Fac+4,@NamePlace
    DST RAM(4(Fac)),@NameAddress
    MOVE @Fac+4,RAM(@NameAddress),RAM(@NamePlace)
    DST @Fac,RAM(@TablePlace)

    NextLetter:
    ADD SCREEN_OFFSET,RAM(@NamePlace)
    DINC @NamePlace
    DDEC @Fac+4
    BR NextLetter
    ST '=' + SCREEN_OFFSET,RAM(@NamePlace)
    BR ShowValue

    ToNextRow:
    DINCT @TablePlace
    BR NextRow

    ShowValue:
    DSUB TableSymbols,@TablePlace
    DSLL @TablePlace,4
    DADD TableNames+1,@TablePlace

    PutValue:
    XML FIND_VALUE
    MOVE 8,RAM(@ValueAddress),@Fac
    CLR @NameLength
    CALL MonitorEntries::ToText
    ST @NamePointer,@Fac+1
    CLR @Fac                                ; the text's length, in a word
    ST @NameLength,@ValueAddress

    NextDigit:
    ADD SCREEN_OFFSET,*ValueAddress
    INC @ValueAddress
    DEC @NamePointer
    BR NextDigit
    ST ' ' + SCREEN_OFFSET,RAM(@TablePlace)
    MOVE VALUE_LENGTH-1,RAM(@TablePlace),RAM(1(TablePlace))
    MOVE @Fac,*NameLength,RAM(@TablePlace)

    EndLine:
    ; Scrolls when anything has been shown in the line
    CGT 3,@ScreenColumn
    BR ReadLine
    CALL BasicScroll
    BR ReadLine
.endproc
