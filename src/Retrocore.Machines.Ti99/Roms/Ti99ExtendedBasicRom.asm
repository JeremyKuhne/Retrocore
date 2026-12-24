; retrocore: style=strict
;
; TI-99/4A TI Extended BASIC cartridge's ROM
;
;; What has to be fast in TI Extended BASIC: running a program's statements, expressions with numbers and strings, the
;; variables' values, the scan of a program before it runs, and the tokens of a typed line. The GROMs,
;; <Ti99ExtendedBasic.asm>, have the rest. The cartridge has 12K of ROM: 4K at $6000, and two banks of 4K at $7000. A
;; write to $6000 selects the first one, and to $6002 the second. The image here has the first bank from $7000 on, and
;; the second one behind it.
;;
;; GPL calls a routine here by `XML` with its number, by <RoutineTable> and <RoutineTable2>, and the routine goes back
;; to the console's GPL interpreter. All of them run in its workspace: R13 has the GROMs' address, R14 the interpreter's
;; flags, and R15 the VDP's address port. The interpreter's subroutine stack, <SubroutineStack>, keeps the return
;; addresses of routines that call others, and the value stack in VDP RAM, <ValueStack>, the values, eight bytes each.
;;
;; <Execute> runs a program. For a statement or a function that GPL has, the ROM goes to the routine in the GROMs by the
;; list there, whose address <GplRoutines> has, and GPL goes back by `XML`.
;;
;; <Parse> evaluates an expression. Each token has a level, its own number, and an operator takes what is on its right
;; as long as the tokens there have a higher one than the operator. A value's token is a jump by <ValueRoutines>, and an
;; operator's one by <OperatorRoutines>. The word after a `bl` with <Parse> has the level in its first byte.
;;
;; The functions such as SIN and LOG of the second bank take their constants from the list in the console's GROM 0,
;; [the monitor](Ti99Monitor.asm)'s, whose address <FunctionConstants> has.
;;
;; TI's documents don't describe this ROM, but for the names of the routines that XMLLNK reaches, which its manual of
;; Editor/Assembler lists (TIEA81 section 24.4.8). The other names are our own, from what the code does.
;;
;; Maintained by hand. Ti99RomSourceTests check that it assembles byte-identically to the ROM's two banks.

.cpu tms9900

;; The scratchpad's address.
;; Also: PAD (TIEA81)
Scratchpad = $8300

.include "Ti99ExtendedBasicEquates.asm"

;; A jump to the next instruction, which gives the VDP or a GROM time between two accesses.
.macro nop
    jmp  *+2
.endmacro

;; An entry of <StatementRoutines>: the token it is for, which has to be that of the place, and the routine.
.macro statemententry token, routine
    .assert * = StatementRoutines + 2 * ((token) - FIRST_STATEMENT), "The statements are by their tokens."
    .dbyt routine
.endmacro

;; An entry of <ValueRoutines>, as in <statemententry>.
.macro valueentry token, routine
    .assert * = ValueRoutines + 2 * ((token) - FIRST_VALUE), "The values are by their tokens."
    .dbyt routine
.endmacro

;; An entry of <OperatorRoutines>, as in <statemententry>.
.macro operatorentry token, routine
    .assert * = OperatorRoutines + 2 * ((token) - FIRST_OPERATOR), "The operators are by their tokens."
    .dbyt routine
.endmacro

;; An entry of <ScanRoutines>: a token, and how far its routine is behind <ScanProgram::Routines>, or a RESULT_ with
;; $80.
.macro scanentry token, routine
    .byte token, routine
.endmacro

;; An entry of <SpecialTokens>: a token, and its routine.
.macro specialentry token, routine
    .byte token, routine - WordStart::Special
.endmacro

; The tables' first tokens.
FIRST_STATEMENT = $80
LAST_STATEMENT = TOKEN_LINPUT
FIRST_VALUE = TOKEN_LEFT_PARENTHESIS
FIRST_OPERATOR = TOKEN_CONCATENATE

; More places in the scratchpad.
;; The constants' place for <EvaluateOdd>, and a count.
Coefficients = Scratchpad + $12

;; The text of a number, for <NumberToString>: a space or the sign, and the digits.
TextStart = Scratchpad + $59
TextEnd = Scratchpad + $6B

;; The last word that <SubroutineStack> can use.
STACK_END = $83BA

;; An error of the console's arithmetic, or 0.
FloatError = Fac + 10

;; The length of a name that is looked for.
NameLength = Fac + 15

; The low bytes of the workspace's registers.
R0_LOW = $83E1
R1_LOW = $83E3
R2_LOW = $83E5
R3_LOW = $83E7
R4_LOW = $83E9
R5_LOW = $83EB
R6_LOW = $83ED
R7_LOW = $83EF
R8_LOW = $83F1
R9_LOW = $83F3
R10_LOW = $83F5
R11_LOW = $83F7
R12_LOW = $83F9

; The ports.
;; Also: VDPRD (TIEA81)
VdpReadData = $8800

;; Also: VDPWD (TIEA81)
VdpWriteData = $8C00

;; The GROMs' address port, behind the data port that R13 has the address of.
GROM_ADDRESS = $0402

; Bits of the VDP's address, for a write to RAM and to a register.
VDP_WRITE = $4000
VDP_REGISTER = $8000

;; The expansion memory's last address for a program.
RAM_TOP = $FFE7

; VDP RAM.
;; The symbol of the subprogram that is called, until its own ones are used.
CalledSymbol = $0374

;; The sign of <PowerOf>'s result, behind the bytes of <SavedScratchpad>.
PowerSign = $03DC

; The keyboard.
;; The column output's address for the 9901, in R12.
KEYBOARD_COLUMN = $24
KEYBOARD_ROWS = 6

; [The console's ROM](Ti99Console.asm).
;; Goes back to GPL with the condition bit reset.
ConsoleClearCondition = $006A

;; Goes on with the next GPL instruction.
ConsoleNext = $0070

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

; The GROMs: where a program goes on, the subprograms' list, and the lists of the language's words by length.
GromContinue = $A000
GromSubprograms = $A026
GromWordLists = $CB00

; Values and symbols.
;; The bytes of a number, and of the value stack's entries.
NUMBER_SIZE = 8

;; The bytes of a FOR on the value stack.
LOOP_SIZE = 4 * NUMBER_SIZE

; The kinds of <CharacterKinds>.
KIND_SPACE = $80

;; A sign that is a token by itself.
KIND_SIGN = $40
KIND_LETTER = $20
KIND_COLON = $10

;; A sign that is an operator.
KIND_OPERATOR = $08

;; Can be in a number.
KIND_NUMBER = $04
KIND_DIGIT = $02
KIND_SMALL = $01

;; The last character of <CharacterKinds> that is anything.
LAST_KIND = 'z'

; The numbers of < and > in <AnswerTable>.
LESS = $02
GREATER = $04

;; How many bytes of the scratchpad <SaveScratchpad> keeps for the functions.
SAVED_SIZE = 26

; What the ROM asks of the GROMs, in <BasicRequest>.
REQUEST_BREAK = 1
REQUEST_TRACE = 2
REQUEST_ON_ERROR = 5
REQUEST_FUNCTION = 6
REQUEST_ON_BREAK = 7
REQUEST_CONCATENATE = 8
REQUEST_ON_WARNING = 9
REQUEST_SUBPROGRAM = 10

; The errors, for <BasicError>: the number, and the request 3, which is for an error.
ERROR_SYNTAX = $0003
ERROR_MEMORY_FULL = $0103
ERROR_BAD_VALUE = $0203
ERROR_LINE_NOT_FOUND = $0303
ERROR_EMPTY_STACK = $0403
ERROR_BAD_SUBSCRIPT = $0503

;; A number in place of a string, or the other way.
ERROR_KIND = $0603
ERROR_ARGUMENT = $0803
ERROR_NO_GOSUB = $0903
ERROR_NESTING = $0B03
ERROR_NO_FOR = $0C03
ERROR_NAME = $0D03
ERROR_ARGUMENT_LIST = $0E03
ERROR_RECURSIVE = $0F03
ERROR_PROGRAM_ONLY = $1103
ERROR_NOT_IN_SUBPROGRAM = $1203

; What <ScanProgram> has found, by how far the GROM's branch for it is behind the `XML`: the tokens that GPL scans,
; and the errors.
RESULT_DEF = $02
RESULT_DIM = $04
RESULT_CALL = $06
RESULT_OPTION = $08
RESULT_SUB = $0A
RESULT_SUBEXIT = $0C
RESULT_SUBEND = $0E
RESULT_NAME = $10
RESULT_PROGRAM_ONLY = $12
RESULT_NO_FOR = $14
RESULT_NESTING = $16
RESULT_NO_SUBEND = $18
RESULT_SYNTAX_ERROR = $1A
RESULT_MEMORY_FULL = $1C
RESULT_AFTER_SUBPROGRAM = $1E

;; <SubroutineStack> while <ResolveCalls> looks for the subprograms, at the end of <ScanProgram>.
SCAN_STACK = $A0

; The statements and functions that GPL has, by their places in <GplRoutines>, with the bit that says so.
GPL_REC = $8000 + 2 * 0
GPL_BREAK = $8000 + 2 * 1
GPL_UNBREAK = $8000 + 2 * 2
GPL_TRACE = $8000 + 2 * 3
GPL_UNTRACE = $8000 + 2 * 4
GPL_READ = $8000 + 2 * 5
GPL_PRINT = $8000 + 2 * 6
GPL_RUN = $8000 + 2 * 7
GPL_LINPUT = $8000 + 2 * 8
GPL_RESTORE = $8000 + 2 * 9
GPL_RANDOMIZE = $8000 + 2 * 10
GPL_INPUT = $8000 + 2 * 11
GPL_OPEN = $8000 + 2 * 12
GPL_CLOSE = $8000 + 2 * 13
GPL_PI = $8000 + 2 * 14
GPL_MAX = $8000 + 2 * 15
GPL_MIN = $8000 + 2 * 16
GPL_RPT = $8000 + 2 * 17
GPL_ACCEPT = $8000 + 2 * 18
GPL_EOF = $8000 + 2 * 19
GPL_ASC = $8000 + 2 * 20
GPL_POS = $8000 + 2 * 21
GPL_VAL = $8000 + 2 * 22
GPL_STR = $8000 + 2 * 23
GPL_SEG = $8000 + 2 * 24
GPL_DELETE = $8000 + 2 * 25
GPL_DISPLAY = $8000 + 2 * 26
GPL_LEN = $8000 + 2 * 27
GPL_CHR = $8000 + 2 * 28
GPL_RND = $8000 + 2 * 29

; The functions' constants, by their places in the list of <FunctionConstants>. A polynomial's go from the highest
; power's on.
;; 127, over which 10 to a power is too large.
CONSTANT_LARGEST_POWER = $000

CONSTANT_HALF = $008
CONSTANT_ROOT_OF_TEN = $010

;; The logarithm of e to 10.
CONSTANT_LOG_OF_E = $018

;; The natural logarithm of 10.
CONSTANT_LN_OF_TEN = $020

CONSTANT_HALF_PI = $028
CONSTANT_TWO_OVER_PI = $030
CONSTANT_QUARTER_PI = $038

;; The tangent of an eighth of pi.
CONSTANT_TAN_OF_EIGHTH = $040

;; The tangent of three eighths of pi.
CONSTANT_TAN_OF_THREE_EIGHTHS = $048

CONSTANT_SQR_NUMERATOR = $050

;; 1, the denominator for the square root.
CONSTANT_ONE = $06A

CONSTANT_EXP_NUMERATOR = $07C
CONSTANT_EXP_DENOMINATOR = $096
CONSTANT_LOG_NUMERATOR = $0B8
CONSTANT_LOG_DENOMINATOR = $0E2
CONSTANT_SIN = $10C
CONSTANT_ATN = $14E

.org $6000

;; Constants. The first is the version too. A write to $6000 or $6002 selects the bank at $7000, whatever is written.
;; <REQUEST_TRACE> is taken from here too.
Two:
    .dbyt REQUEST_TRACE

Seven:
    .dbyt 7

;; The SCAN_ bits that a new statement clears, in the second byte.
StatementBits:
    .dbyt $0A00 | SCAN_USE | SCAN_STRING | SCAN_FUNCTION

Forty:
    .dbyt 40

Hundred:
    .dbyt 100

;; The key FCTN in a row of the keyboard.
FctnKey:
    .dbyt $1000

Zero:
    .dbyt 0

;; The first word of a number that is 1.
NumberOne:
    .dbyt $4001

;; The routines for `XML $70` and on.
RoutineTable:
    .dbyt CollectStringsForGpl         ; $70
    .dbyt GetStringSpaceForGpl         ; $71
    .dbyt MakeRoom                     ; $72
    .dbyt NumberToStringForGpl         ; $73
    .dbyt ParseForGpl                  ; $74
    .dbyt ContinueForGpl               ; $75
    .dbyt Execute                      ; $76
    .dbyt PushValueForGpl              ; $77
    .dbyt PopValue                     ; $78
    .dbyt GetCharacterForGpl           ; $79
    .dbyt ReadNameForGpl               ; $7A
    .dbyt FindValueForGpl              ; $7B
    .dbyt AssignValueForGpl            ; $7C
    .dbyt FindSymbolForGpl             ; $7D
    .dbyt DoTask::Start                ; $7E
    .dbyt CrunchForGpl                 ; $7F

;; The routines for `XML $80` and on.
RoutineTable2:
    .dbyt IntegerToFloat               ; $80
    .dbyt Execute::NextForGpl          ; $81
    .dbyt ReturnFromGpl                ; $82
    .dbyt ScrollScreen                 ; $83
    .dbyt DoScreenTask                 ; $84
    .dbyt ReadProgram                  ; $85
    .dbyt WriteProgram                 ; $86
    .dbyt DeleteText                   ; $87
    .dbyt MoveUp                       ; $88
    .dbyt MoveDown                     ; $89
    .dbyt VdpToRam                     ; $8A
    .dbyt RamToVdp                     ; $8B
    .dbyt ReadProgramAt                ; $8C
    .dbyt WriteProgramAt               ; $8D
    .dbyt FindRam                      ; $8E
    .dbyt ScanProgram                  ; $8F

;; Looks for the memory expansion: `XML FIND_RAM`.
;; Out: RamTop = the last address for a program, or 0 without the expansion
;; Uses: R0
.proc FindRam
    movb R11, @Two

    ; With another maker's memory at $E000 missing, the program ends at $DFFF.
    li   R0, RAM_TOP
    movb R11, *R0
    cb   R11, *R0
    jeq  Found
    li   R0, $DFFF
    movb R11, *R0
    cb   R11, *R0
    jeq  Found
    clr  R0

    Found:
    mov  R0, @RamTop
    b    *R11
.endproc

;; Makes a string of a number, `XML NUMBER_TO_STRING`, with <NumberToString> in the second bank.
;; Also: CNS (TIEA81)
.proc NumberToStringForGpl
    li   R2, NumberToString
    jmp  CrunchForGpl::InBank2
.endproc

;; Makes tokens of a typed line, or of the items of INPUT, `XML CRUNCH`, with <Crunch> in the second bank.
;; Entry: InBank2 = calls the routine in R2 in the second bank for GPL
.proc CrunchForGpl
    li   R2, Crunch

    InBank2:
    ; The return address goes on the subroutine stack of GPL, because the routines use all registers.
    inct @SubroutineStack
    movb @SubroutineStack, R7
    srl  R7, 8
    movb R11, @Scratchpad(R7)
    movb @R11_LOW, @Scratchpad + 1(R7)
    movb R11, @Seven
    bl   *R2
    movb R11, @Two
    movb @SubroutineStack, R7
    dect @SubroutineStack
    srl  R7, 8
    movb @Scratchpad(R7), R11
    movb @Scratchpad + 1(R7), @R11_LOW
    b    *R11
.endproc

;; Reads a byte of the text at R6 in VDP RAM. This routine and <ReadSourceRam> are what the console's conversion
;; of numbers gets in R3 from <NumberConstant> to read with. Nothing uses <ReadSourceGrom>.
;; Out: R6 = the next address; R8 = the byte
.proc ReadSourceVdp
    movb @R6_LOW, *R15
    nop
    movb R6, *R15
    inc  R6
    movb @VdpReadData, R8

    ToWord:
    srl  R8, 8
    b    *R11
.endproc

;; The same in GROM.
.proc ReadSourceGrom
    movb R6, @GROM_ADDRESS(R13)
    movb @R6_LOW, @GROM_ADDRESS(R13)
    inc  R6
    movb *R13, R8
    jmp  ReadSourceVdp::ToWord
.endproc

;; The same in the CPU's memory.
.proc ReadSourceRam
    movb *R6+, R8
    jmp  ReadSourceVdp::ToWord
.endproc

;; Takes the value stack's top entry to <Arg>.
;; Uses: R5, R6
.proc PopToArg
    li   R5, -NUMBER_SIZE
    movb @ValueStack + 1, *R15
    li   R6, Arg
    movb @ValueStack, *R15
    a    R5, @ValueStack

    NextByte:
    movb @VdpReadData, *R6+
    inc  R5
    jne  NextByte
    b    *R11
.endproc

;; Puts GPL's address on its subroutine stack.
;; Uses: R4
.proc PushGromAddress
    inct @SubroutineStack
    movb @SubroutineStack, R4
    srl  R4, 8
    movb @2(R13), @Scratchpad(R4)
    movb @2(R13), @Scratchpad + 1(R4)

    ; The address that is read is one byte on.
    dec  @Scratchpad(R4)

    Return:
    b    *R11
.endproc

;; Takes GPL's address from its subroutine stack.
;; Uses: R4
.proc PopGromAddress
    movb @SubroutineStack, R4
    srl  R4, 8
    dect @SubroutineStack
    movb @Scratchpad(R4), @GROM_ADDRESS(R13)
    movb @Scratchpad + 1(R4), @GROM_ADDRESS(R13)
    b    *R11
.endproc

;; Compares <Arg> with <Fac>, two numbers, like the console's routine, but with the return address in R3.
.proc Compare
    mov  R11, R3
    b    @ConsoleCompare
.endproc

;; What each character from the space on can be in a line, for <Crunch>.
CharacterKinds:
    .byte KIND_SPACE                   ; space
    .byte KIND_OPERATOR                ; !
    .byte 0                            ; "
    .byte KIND_OPERATOR                ; #
    .res 2, 0                         ; $ to %
    .byte KIND_OPERATOR                ; &
    .byte 0                            ; '
    .res 2, KIND_SIGN                 ; ( to )
    .byte KIND_OPERATOR                ; *
    .byte KIND_OPERATOR | KIND_NUMBER  ; +
    .byte KIND_SIGN                    ; ,
    .byte KIND_OPERATOR | KIND_NUMBER  ; -
    .byte KIND_NUMBER                  ; .
    .byte KIND_OPERATOR                ; /
    .res 10, KIND_NUMBER | KIND_DIGIT  ; 0 to 9

ColonKinds:
    jmp  CallForGpl::Call        ; also the kinds of : and ;
    .res 3, KIND_OPERATOR             ; < to >
    .byte 0                            ; ?
    .res 5, KIND_LETTER               ; @ to D
    .byte KIND_LETTER | KIND_NUMBER    ; E
    .res 24, KIND_LETTER               ; F to ]
    .byte KIND_OPERATOR                ; ^
    .byte KIND_LETTER                  ; _
    .byte 0                            ; `
    .res 26, KIND_LETTER | KIND_SMALL  ; a to z
    .byte 0                            ; {

;; The kind of a string's value, in a word for <ValueType>.
StringMark:
    .dbyt TYPE_STRING * $100

Six:
    .dbyt SYMBOL_VALUE

;; Looks for the name in <Fac> among the symbols, `XML FIND_SYMBOL`.
;; Out: GplStatus = condition when it is there; Fac = the symbol's address
;; Entry: SetCondition = goes back to GPL with the condition bit set
.proc FindSymbolForGpl
    bl   @ConsoleFindSymbol
    .dbyt ConsoleClearCondition

    SetCondition:
    socb @FindValue::CheckBase + 1, @GplStatus ; $20
    b    @ConsoleNext
.endproc

;; Moves the strings together, `XML COLLECT_STRINGS`.
;; Also: COMPCT (TIEA81)
.proc CollectStringsForGpl
    li   R6, CollectStrings
    jmp  CallForGpl
.endproc

;; Makes room for a string, `XML GET_STRING_SPACE`.
;; Also: GETSTR (TIEA81)
.proc GetStringSpaceForGpl
    li   R6, GetStringSpace
    jmp  CallForGpl
.endproc

;; Finds a variable's value, `XML FIND_VALUE`.
.proc FindValueForGpl
    li   R6, FindValue
    jmp  CallForGpl
.endproc

;; Gives a variable its value, `XML ASSIGN_VALUE`.
;; Also: ASSGNV (TIEA81)
.proc AssignValueForGpl
    li   R6, AssignValue
    jmp  CallForGpl
.endproc

;; Reads a name, and finds its symbol, `XML READ_NAME`.
.proc ReadNameForGpl
    li   R6, ReadName
    jmp  CallForGpl
.endproc

;; Puts <Fac> on the value stack, `XML PUSH_VALUE`.
;; Also: VPUSH (TIEA81)
.proc PushValueForGpl
    li   R6, PushValue
.endproc

;; Runs a routine of the ROM for GPL with the parser's registers, which are saved after it.
;; In: R6 = the routine
;; Entry: Call = with the parser's registers loaded, and the return address in R7
.proc CallForGpl
    mov  R11, R7
    bl   @PushGromAddress
    bl   @ConsoleLoadState

    Call:
    inct R9
    mov  R7, *R9
    bl   *R6
    mov  *R9, R7
    dect R9
    bl   @ConsoleSaveState
    bl   @PopGromAddress
    b    *R7
.endproc

;; Finds where a variable, an element of an array, or a parameter has its value.
;; In: Fac = the symbol's address; R8 = the token after the name
;; Out: ValueType = 0 for a number, whose address is in StringAddress, or $65 for a string: then Fac = where its address
;;   is, StringAddress = its address, and StringLength = its length; R8 = the next token
.proc FindValue
    inct R9
    mov  R11, *R9
    mov  @Fac, @StringAddress
    a    @Six, @StringAddress           ; $0006
    bl   @ConsoleReadVdpIndirect
    .dbyt Fac
    mov  R1, R4
    mov  R1, R2

    ; <Variable> has GPL evaluate a function before this. Where a variable is needed, as in LET, one is an error.
    sla  R1, 2
    joc  Function
    mov  R4, R4
    jlt  KindKnown
    clr  @ValueType

    KindKnown:
    ; A subprogram's parameter has the address of the value of the variable that was given.
    sla  R1, 1
    jnc  NotShared
    bl   @ReadVdpWordIndirect
    .dbyt StringAddress
    mov  R1, @StringAddress

    NotShared:
    ; A string goes its own way, which comes back to <CheckArray> when subscripts follow.
    movb R4, R4
    jlt  String

    CheckArray:
    sla  R4, 5
    srl  R4, 13
    jne  Array

    ; With the memory expansion a number is there, and VDP RAM has its address.
    movb @RamTop, R4
    jeq  Return
    sla  R2, 3
    jnc  InVdp
    bl   @ReadRamWordIndirect
    .dbyt StringAddress
    jmp  PutAddress

    InVdp:
    bl   @ReadVdpWordIndirect
    .dbyt StringAddress

    PutAddress:
    mov  R1, @StringAddress

    Return:
    mov  *R9, R11
    dect R9
    b    *R11

    Function:
    b    @StatementLet::BadName

    String:
    ci   R8, $B700
    jeq  CheckArray

    FindString:
    mov  @StringMark, @ValueType        ; $6500
    mov  @StringAddress, @Fac
    bl   @ReadVdpWordIndirect
    .dbyt Fac
    mov  R1, @StringAddress

    ; The byte before a string is its length.
    mov  R1, R3
    jeq  PutLength
    dec  R3
    bl   @ConsoleReadVdp
    srl  R1, 8

    PutLength:
    mov  R1, @StringLength
    jmp  Return

    Array:
    mov  R4, @ValueType
    clr  R2

    NextSubscript:
    ; The subscripts, one by one: R2 is the element's number so far, and <ValueType> how many are left.
    mov  R2, @StringLength
    bl   @GetCharacter
    bl   @ParseSecond
    .dbyt TOKEN_LEFT_PARENTHESIS * $100
    cb   @ValueType, @StringMark        ; $65
    jhe  Mismatch
    clr  @FloatError
    bl   @ConsoleToInteger
    movb @FloatError, R4
    jne  BadSubscript
    mov  @Fac, R5
    bl   @PopValue

    ; A size is the last subscript, in a word before the elements.
    bl   @ReadVdpWordIndirect
    .dbyt StringAddress
    c    R5, R1
    jh   BadSubscript

    CheckBase:
    movb @OptionBase, R4
    jeq  FromZero
    dec  R5
    jlt  BadSubscript
    jmp  AddSubscript

    FromZero:
    inc  R1

    AddSubscript:
    mpy  @StringLength, R1
    a    R5, R2
    inct @StringAddress
    dec  @ValueType
    jeq  LastSubscript
    ci   R8, $B300
    jeq  NextSubscript

    GoSyntaxError:
    b    @SyntaxError

    LastSubscript:
    ci   R8, $B600
    jne  GoSyntaxError

    ; A number has eight bytes, and a string's address two.
    bl   @GetCharacter
    bl   @ConsoleReadVdpIndirect
    .dbyt Fac
    jlt  StringElement
    sla  R2, 3
    movb @RamTop, R3
    jeq  AddOffset
    bl   @ReadVdpWordIndirect
    .dbyt StringAddress
    mov  R1, @StringAddress

    AddOffset:
    a    R2, @StringAddress
    jmp  Return

    StringElement:
    sla  R2, 1
    a    R2, @StringAddress
    jmp  FindString

    BadSubscript:
    li   R0, ERROR_BAD_SUBSCRIPT

    Stop:
    b    @SyntaxError::Stop
.endproc

;; Stops: a string where a number has to be, or the other way round.
.proc Mismatch
    li   R0, ERROR_KIND
    jmp  FindValue::Stop
.endproc

;; Reads a name from the program, and finds its symbol.
;; In: R8 = the first character
;; Out: Fac = the symbol's address; R8 = the token after the name
.proc ReadName
    clr  @NameLength
    li   R2, Fac
    mov  R11, R1
    movb R8, R8
    jlt  FindValue::GoSyntaxError

    NextCharacter:
    movb R8, *R2+
    inc  @NameLength
    bl   @GetCharacter
    jgt  NextCharacter
    bl   @ConsoleFindSymbol
    .dbyt FindValue::GoSyntaxError
    b    *R1
.endproc

;; Gives a variable its value.
;; In: Fac = the value; the value stack's top = what <FindValue> says of the variable
;; Out: R6 = the string's address, unless it was the variable's already
.proc AssignValue
    mov  R11, R10
    bl   @CheckSameKind
    stst R12
    bl   @PopToArg

    ; The status says from the kinds whether both are strings: <CheckSameKind> has it equal then.
    sla  R12, 3
    jnc  Number

    ; The variable's old string belongs to nobody from now on. It has a word before it with its owner's address.
    mov  @Arg + 4, R1
    jeq  OldFreed
    bl   @ReadVdpWordIndirect
    .dbyt Arg
    mov  R1, @Arg + 4
    c    R1, @StringAddress
    jeq  Return
    clr  R6
    bl   @ConsoleSetStringOwner

    OldFreed:
    mov  @StringLength, R4
    jeq  SetAddress

    ; A string that belongs to nobody yet can be the variable's. Another variable's has to be copied.
    mov  @Fac, R3
    ci   R3, TEMPORARY_STRING
    jne  CopyString
    mov  @StringAddress, R4

    SetOwner:
    mov  @Arg, R6
    mov  R4, R1
    bl   @ConsoleSetStringOwner

    SetAddress:
    mov  @Arg, R1
    mov  R4, R6
    bl   @ConsoleWriteVdpWord

    Return:
    b    *R10

    CopyString:
    mov  @StringLength, @StringSize

    ; The value stays on the stack while there is room made, which can move it.
    bl   @PushValue
    mov  R10, @Fac
    bl   @GetStringSpace
    mov  @Fac, R10
    bl   @PopValue
    mov  @StringAddress, R3
    mov  @NewString, R5
    mov  R5, R4
    mov  @StringLength, R2
    ori  R5, VDP_WRITE

    NextCharacter:
    bl   @ConsoleReadVdp
    movb @R5_LOW, *R15
    inc  R3
    movb R5, *R15
    inc  R5
    movb R1, @VdpWriteData
    dec  R2
    jgt  NextCharacter
    jmp  SetOwner

    Number:
    li   R2, NUMBER_SIZE
    mov  @Arg + 4, R5
    mov  @RamTop, R3
    jne  InRam
    movb @R5_LOW, *R15
    ori  R5, VDP_WRITE
    movb R5, *R15
    li   R4, Fac

    NextByte:
    movb *R4+, @VdpWriteData
    dec  R2
    jgt  NextByte
    b    *R10

    InRam:
    li   R4, Fac

    NextRamByte:
    movb *R4+, *R5+
    dec  R2
    jgt  NextRamByte
    b    *R10
.endproc

;; Skips the token that is the next byte in GPL, by <GetCharacterForGpl>, or stops when the program has another.
;; Also: NEXT (TIEA81)
.proc SkipToken
    movb *R13, R0
    cb   R0, @CurrentToken
    jeq  GetCharacterForGpl
    bl   @ConsoleLoadState
    b    @SyntaxError
.endproc

;; Gets the next token or character of the program, `XML GET_TOKEN`.
;; Out: CurrentToken = the token
.proc GetCharacterForGpl
    mov  R11, R12
    bl   @GetCharacter
    movb R8, @CurrentToken
    b    *R12
.endproc

;; A return that nothing uses.
.proc Unused3
    b    *R11
.endproc

;; Writes a byte to VDP RAM at the address in a variable, which the word after the call names.
;; In: R1 = the byte, in the high half
;; Entry: WriteVdp = to the address in R4
.proc WriteVdpIndirect
    mov  *R11+, R4
    mov  *R4, R4

    WriteVdp:
    movb @R4_LOW, *R15
    ori  R4, VDP_WRITE
    movb R4, *R15
    nop
    movb R1, @VdpWriteData
    b    *R11
.endproc

;; Gets a number's value.
;; In: StringAddress = its address, in the memory expansion or in VDP RAM
;; Out: Fac = the number
;; Uses: R0, R1, R2, R3, R5
.proc LoadNumber
    mov  @StringAddress, R1
    li   R2, NUMBER_SIZE
    li   R3, Fac
    mov  @RamTop, R0
    jne  NextRamByte
    swpb R1
    movb R1, *R15
    swpb R1
    movb R1, *R15
    li   R5, VdpReadData

    NextByte:
    movb *R5, *R3+
    dec  R2
    jgt  NextByte
    b    *R11

    NextRamByte:
    movb *R1+, *R3+
    dec  R2
    jne  NextRamByte
    b    *R11
.endproc

;; A return that nothing uses.
.proc Unused4
    b    *R11
.endproc

;; The size of three entries of the value stack.
ThreeEntries:
    .dbyt 3 * NUMBER_SIZE

;; What <Execute> puts on the stack for a statement: <Execute::AfterStatement>.
EndAddress:
    .dbyt Execute::AfterStatement

;; Stops when the subroutine stack is full.
.proc StackOverflow
    .dbyt $0200

    ; The error is $0703, for "STACK OVERFLOW".
    seto R3
    b    @SyntaxError::Stop
.endproc

;; Evaluates an expression, `XML PARSE_UP_TO`. The byte after it in GPL is the token that ends the expression: operators
;; with a smaller token than that aren't taken either.
;; Out: Fac = the value; CurrentToken = the token after it
.proc ParseForGpl
    bl   @ConsoleLoadState

    ; The return address is that of the byte in GROM. It is negative from $8000 on, which tells it from the ROM's.
    movb @2(R13), R11
    movb @2(R13), @R11_LOW
    dec  R11
.endproc

;; Evaluates an expression. The word after the call has the token that ends it, as in <ParseForGpl>, in the high byte.
;; Its low byte isn't used here, and often is a constant for something else.
;; Out: Fac = the value; R8 = the token after it
;; Entry: Value = the return address is on the stack; CallGpl = goes on with the routine of GPL at R7; GplRoutine = the
;; same for its place in <GplRoutines>, with $8000
.proc Parse
    inct R9
    ci   R9, STACK_END
    jh   StackOverflow
    mov  R11, *R9

    Value:
    ; A letter is a variable's name. A token from ( on has a routine in the table.
    movb R8, R7
    jlt  Token
    b    @Variable

    Token:
    bl   @GetCharacter
    srl  R7, 7
    ai   R7, -2 * TOKEN_LEFT_PARENTHESIS
    ci   R7, OperatorRoutines - ValueRoutines
    jh   Continue::CheckRange
    mov  @ValueRoutines(R7), R7
    jgt  Continue::Go

    GplRoutine:
    andi R7, $7FFF
    a    @GplRoutines, R7

    CallGpl:
    bl   @ConsoleSaveState
    movb R7, @GROM_ADDRESS(R13)
    swpb R7
    movb R7, @GROM_ADDRESS(R13)
    b    @ConsoleClearCondition

    ToGplRoutine:
    jmp  GplRoutine
.endproc

;; Goes on with an expression after GPL has done a part, `XML CONTINUE_BASIC`.
.proc ContinueForGpl
    bl   @ConsoleLoadState
.endproc

;; Goes on with an expression after a value: with the next operator, or back to the caller of <Parse> when the token
;; ends the expression.
;; Entry: Go = runs the routine in R7; ReturnToGpl = returns to GPL behind the byte that the stack's address has;
;; CheckRange = a syntax error for a larger token
.proc Continue
    mov  *R9, R6
    jgt  Compare

    ; The byte in GROM is read again.
    movb R6, @GROM_ADDRESS(R13)
    swpb R6
    movb R6, @GROM_ADDRESS(R13)
    mov  R13, R6

    Compare:
    cb   *R6, R8
    jhe  ToReturn
    srl  R8, 7
    ai   R8, -2 * TOKEN_CONCATENATE
    ci   R8, Less - OperatorRoutines

    CheckRange:
    jh   NoOperator
    mov  @OperatorRoutines(R8), R7
    clr  R8
    bl   @GetCharacter

    Go:
    b    *R7

    ReturnToGpl:
    dect R9
    inc  R7
    jmp  Parse::CallGpl

    NoOperator:
    b    @SyntaxError

    ToReturn:
    jmp  CheckEnd::Return
.endproc

;; Runs a program, or the statements of a typed line, `XML RUN_PROGRAM`.
;; In: LinePointer = two bytes on from the line's entry in the line number table; ProgramPointer = the text of a typed
;; line
;; Entry: NextForGpl = goes on with the next statement, `XML RUN_STATEMENT`; Statement = the same; Line = runs the line
;; of <LinePointer>
.proc Execute
    bl   @ConsoleLoadState
    clr  @BasicError
    movb @ProgramRuns, R0
    jeq  Statement

    Line:
    ; TRACE shows the line's number first.
    movb @BasicFlags, R0
    sla  R0, 3

    Traced:
    jlt  ToTrace

    ; A line's number is negative with a breakpoint. The status is kept from its first byte.
    mov  @LinePointer, @ProgramPointer
    dect @ProgramPointer
    bl   @GetCharacter
    stst R0
    inc  @ProgramPointer
    bl   @GetCharacter
    swpb R8
    bl   @GetCharacter
    swpb R8
    mov  R8, @ProgramPointer
    clr  R8

    ; A bit for equal is for a number under 256, and one for greater for any other without a breakpoint.
    sla  R0, 2
    jlt  Statement
    jnc  Breakpoint

    Statement:
    ; The console's interrupts are taken here only.
    limi 3

    Column0:
    limi 0
    clr  @ScreenTimer

    ; CLEAR, which is FCTN and 4, stops the program. The two are in columns 0 and 3 of the keyboard.
    li   R12, KEYBOARD_COLUMN
    ldcr @Column0 + 2, 3                ; $0000
    li   R12, KEYBOARD_ROWS
    stcr R0, 8
    czc  @FctnKey, R0                   ; $1000
    jne  NoClear
    li   R12, KEYBOARD_COLUMN
    ldcr @Statement + 3, 3              ; $03
    li   R12, KEYBOARD_ROWS
    stcr R0, 8
    czc  @FctnKey, R0                   ; $1000
    jeq  ToClear

    NoClear:
    mov  @ProgramPointer, @StatementStart
    inct R9
    mov  @EndAddress, *R9               ; $65A6
    bl   @GetCharacter
    jeq  EndOfLine

    CheckToken:
    jlt  Token
    b    @StatementLet

    Token:
    ; The token's routine is in the ROM, or in GPL when the word is negative.
    mov  R8, R7
    inc  @ProgramPointer
    movb *R10, R8
    srl  R7, 7
    ai   R7, -2 * LAST_STATEMENT
    jgt  SyntaxError
    mov  @LastStatementEntry(R7), R7
    jlt  Parse::ToGplRoutine
    b    *R7

    AfterStatement:
    ; <Continue> comes here at the statement's end: the word has the token.
    .dbyt TOKEN_TAIL_REMARK * $100 | TYPE_STRING
    ci   R8, TOKEN_STATEMENT_END * $100
    jeq  Statement

    NextLine:
    movb @ProgramRuns, R0
    jeq  SyntaxError::Request
    s    @Less::Greater + 2, @LinePointer ; $0004
    c    @LinePointer, @FirstLine
    jhe  Line
    jmp  SyntaxError::Request

    Empty:
    movb R8, R8
    jne  CheckToken

    EndOfLine:
    dect R9
    jmp  NextLine

    NextForGpl:
    bl   @ConsoleLoadState

    ToStatement:
    jmp  Statement

    ToClear:
    jmp  Breakpoint::Clear

    ToTrace:
    jmp  Trace
.endproc

;; Ends a statement, or stops when there is more than the statement should have.
;; Entry: Return = goes back to the address on the stack
.proc CheckEnd
    movb R8, R8
    jeq  Return
    ci   R8, TOKEN_TAIL_REMARK * $100
    jh   SyntaxError
    ci   R8, TOKEN_ELSE * $100
    jl   SyntaxError

    Return:
    mov  *R9, R7

    ; A negative address is in GROM. The others are those of the word after the call.
    jlt  Continue::ReturnToGpl
    dect R9
    b    @2(R7)
.endproc

;; Skips the rest of a statement: DEF, DIM and OPTION BASE, which the scan before the program has read.
;; Entry: Rest = the same, with the next token first
.proc SkipStatement
    movb R8, R8
    jeq  CheckEnd::Return

    CheckToken:
    ci   R8, TOKEN_QUOTED * $100
    jl   Other
    ci   R8, TOKEN_LINE_NUMBER * $100
    jeq  LineNumber
    jl   String

    Next:
    bl   @GetCharacter
    jeq  CheckEnd::Return
    jmp  CheckToken

    Other:
    ci   R8, TOKEN_TAIL_REMARK * $100
    jh   Next
    ci   R8, TOKEN_STATEMENT_END * $100
    jl   Next
    jmp  CheckEnd::Return

    String:
    bl   @GetCharacter
    swpb R8
    a    R8, @ProgramPointer
    clr  R8

    Rest:
    bl   @GetCharacter
    jmp  SkipStatement

    LineNumber:
    inct @ProgramPointer
    jmp  Rest
.endproc

;; Goes back to the ROM from a routine of GPL that <Parse> or <Execute> has called, `XML RETURN_TO_ROM`.
.proc ReturnFromGpl
    bl   @ConsoleLoadState
    jmp  CheckEnd::Return
.endproc

;; Stops the program at a breakpoint or by CLEAR, unless ON BREAK NEXT was used.
;; Entry: Clear = for CLEAR
.proc Breakpoint
    movb @BasicFlags, R0
    sla  R0, 1
    jlt  Execute::ToStatement

    Stop:
    li   R0, REQUEST_BREAK
    jmp  SyntaxError::Stop

    Clear:
    movb @BasicFlags, R0
    sla  R0, 1
    jlt  Execute::NoClear
    jmp  Stop
.endproc

;; Stops with an error.
;; Entry: Stop = with the error in R0; Request = asks GPL for what <BasicError> says
.proc SyntaxError
    li   R0, ERROR_SYNTAX

    Stop:
    mov  R0, @BasicError

    Request:
    mov  @BasicServices, R7
    b    @Parse::CallGpl
.endproc

;; END, STOP and SUB: the program ends.
.proc StatementEnd
    dect R9
    jmp  SyntaxError::Request
.endproc

;; Has GPL show the warning for a number that is too large, and goes on with the expression after it.
;; Entry: Call = has GPL do what <BasicError> says, and returns to the address in R11, plus 2
.proc WarnOverflow
    mov  @Less::Greater + 2, @BasicError  ; $0004
    li   R11, Continue - 2

    Call:
    inct R9
    mov  R11, *R9
    jmp  SyntaxError::Request
.endproc

;; Has GPL show the line's number for TRACE.
.proc Trace
    mov  @Two, @BasicError              ; $0002
    li   R11, Execute::Traced
    jmp  WarnOverflow::Call
.endproc

;; The operator &, which is GPL's.
.proc Concatenate
    li   R0, REQUEST_CONCATENATE
    jmp  SyntaxError::Stop
.endproc

;; A number in the program, as characters.
.proc NumberConstant
    mov  @ProgramPointer, @Fac + 12
    swpb R8

    ; The number ends where the conversion has to.
    a    R8, @ProgramPointer
    clr  @FloatError
    bl   @ConsoleSaveStack
    li   R3, ReadSourceVdp
    movb @RunsInRam, R4
    jeq  Convert
    li   R3, ReadSourceRam

    Convert:
    bl   @ConsoleConvert
    bl   @ConsoleLoadState
    c    @Fac + 12, @ProgramPointer
    jne  SyntaxError
    bl   @GetCharacter
    movb @FloatError, R0
    jne  WarnOverflow
    b    @Continue
.endproc

;; ON ERROR, ON WARNING and ON BREAK are GPL's.
;; Entry: Warning = for ON WARNING; Break = for ON BREAK
.proc OnError
    li   R0, REQUEST_ON_ERROR
    jmp  SyntaxError::Stop

    Warning:
    li   R0, REQUEST_ON_WARNING
    jmp  SyntaxError::Stop

    Break:
    li   R0, REQUEST_ON_BREAK
    jmp  SyntaxError::Stop
.endproc

;; GO TO and GO SUB with a space.
.proc StatementGo
    clr  R3
    jmp  StatementOn::GoWord
.endproc

;; ON, with GOTO or GOSUB: the count goes to R3.
;; Entry: BadValue = stops with an error; Stop = with the one in R0; GoWord = for what is after GO; ToError = stops
.proc StatementOn
    ci   R8, TOKEN_WARNING * $100
    jeq  OnError::Warning
    ci   R8, TOKEN_ERROR * $100
    jeq  OnError
    ci   R8, TOKEN_BREAK * $100
    jeq  OnError::Break
    bl   @Parse

    Comma:
    .dbyt TOKEN_COMMA * $100 | TYPE_GOSUB
    bl   @CheckSameKind::Number
    clr  @FloatError
    bl   @ConsoleToInteger
    movb @FloatError, R0
    jne  BadValue
    mov  @Fac, R3
    jgt  CheckGo

    BadValue:
    li   R0, ERROR_BAD_VALUE

    Stop:
    jmp  SyntaxError::Stop

    CheckGo:
    ci   R8, TOKEN_GO * $100
    jne  OneWord
    bl   @GetCharacter

    GoWord:
    ci   R8, TOKEN_TO * $100
    jeq  StatementGoto::AfterWord
    ci   R8, TOKEN_SUB * $100
    jmp  CheckGosub

    OneWord:
    ci   R8, TOKEN_GOTO * $100
    jeq  StatementGoto::AfterWord
    ci   R8, TOKEN_GOSUB * $100

    CheckGosub:
    jne  SyntaxError
    bl   @GetCharacter
    jmp  StatementGosub::Save

    ToError:
    jmp  SyntaxError
.endproc

;; GOSUB: the value stack keeps the place after the statement.
;; Entry: Save = with the count for ON in R3
.proc StatementGosub
    clr  R3

    Save:
    li   R1, Fac
    mov  R3, *R1+
    movb @StatementOn::Comma + 1, *R1+    ; $66
    inc  R1
    mov  @ProgramPointer, *R1
    inct *R1+
    mov  @LinePointer, *R1
    bl   @PushValue
    mov  @Fac, R3
    jmp  StatementGoto::Check
.endproc

;; GOTO: finds the line, and goes on there.
;; Entry: Check = with the count for ON in R3; Find = the same with the token C9 already seen
.proc StatementGoto
    clr  R3

    Check:
    ci   R8, TOKEN_LINE_NUMBER * $100
    jne  StatementOn::ToError

    Find:
    bl   @GetCharacter
    movb R8, R0
    bl   @GetCharacter
    dec  R3
    jgt  NextNumber

    ; The line number table is in the memory expansion or in VDP RAM. A line with a breakpoint is negative.
    mov  @FirstLine, R1
    movb @RunsInRam, R2
    jeq  InVdp
    mov  R1, R2

    NextLine:
    c    R1, @LastLine
    jhe  NotFound
    movb *R2+, R3
    andi R3, $7FFF
    cb   R3, R0
    jne  Different
    cb   *R2+, R8
    jeq  Found

    Before:
    inct R2
    mov  R2, R1
    jmp  NextLine

    Different:
    movb *R2+, R3
    jmp  Before

    InVdp:
    movb @R1_LOW, *R15
    li   R2, VdpReadData
    movb R1, *R15

    NextInVdp:
    c    R1, @LastLine
    jhe  NotFound
    movb *R2, R3
    andi R3, $7FFF
    cb   R3, R0
    jne  DifferentInVdp
    cb   *R2, R8
    jeq  Found

    SkipAddress:
    movb *R2, R3
    ai   R1, 4
    movb *R2, R3
    jmp  NextInVdp

    DifferentInVdp:
    movb *R2, R3
    jmp  SkipAddress

    NotFound:
    li   R0, ERROR_LINE_NOT_FOUND
    jmp  StatementOn::Stop

    Found:
    inct R1
    mov  R1, @LinePointer
    dect R9
    b    @Execute::Line

    NextNumber:
    ; ON takes a later one of the lines.
    bl   @GetCharacter
    bl   @CheckStatementEnd
    jeq  StatementOn::BadValue
    ci   R8, TOKEN_COMMA * $100
    jne  BadStatement

    AfterWord:
    bl   @GetCharacter
    jmp  Check
.endproc

.proc BadStatement
    jmp  StatementOn::ToError
.endproc

;; Stops because of a RETURN without GOSUB.
.proc NoGosub
    li   R0, ERROR_NO_GOSUB
    jmp  StatementOn::Stop
.endproc

;; RETURN: takes entries from the value stack up to the one of a GOSUB or of an error.
.proc StatementReturn
    c    @ValueStack, @ValueStackBase
    jle  NoGosub
    bl   @PopValue
    cb   @StatementOn::Comma + 1, @ValueType ; $66
    jne  NotGosub
    bl   @CheckStatementEnd
    jne  StatementReturn
    mov  @StringAddress, @ProgramPointer
    mov  @StringLength, @LinePointer
    b    @SkipStatement::Rest

    NotGosub:
    cb   @Less::Level + 1, @ValueType     ; $69
    jeq  Error
    cb   @SubprogramKind, @ValueType    ; $6A
    jne  StatementReturn

    ; The entry of a subprogram has to stay.
    bl   @PushValue
    jmp  NoGosub

    Error:
    ; After an error, RETURN can have the line to go to, or NEXT for the statement after the wrong one.
    clr  R3
    ci   R8, TOKEN_LINE_NUMBER * $100
    jeq  StatementGoto::Find
    mov  @StringAddress, @ProgramPointer
    mov  @StringLength, @LinePointer
    bl   @CheckStatementEnd
    jeq  Again
    ci   R8, TOKEN_NEXT * $100
    jne  BadStatement
    b    @SkipStatement::Rest

    Again:
    b    @Execute::Statement
.endproc

;; The kind of a subprogram's entry on the value stack, in a word.
SubprogramKind:
    .dbyt TYPE_SUBPROGRAM * $100

;; Looks for the end of a statement.
;; In: R8 = the token
;; Out: equal = set at the end: of the line, or a token from ELSE to !
.proc CheckStatementEnd
    movb R8, R8
    jeq  Return
    jgt  Return
    ci   R8, TOKEN_TAIL_REMARK * $100
    jh   Return
    c    R8, R8

    Return:
    b    *R11
.endproc

;; Looks for the end of a line in the same way.
.proc CheckLineEnd
    movb R8, R8
    jeq  Return
    ci   R8, TOKEN_TAIL_REMARK * $100

    Return:
    b    *R11
.endproc

;; A function of the program is GPL's.
.proc CallFunction
    li   R0, REQUEST_FUNCTION
    b    @StatementOn::Stop
.endproc

;; A variable's value.
.proc Variable
    bl   @ReadName
    bl   @ConsoleReadVdpIndirect
    .dbyt Fac
    sla  R1, 1
    jlt  CallFunction
    bl   @FindValue
    cb   @ValueType, @Execute::AfterStatement + 1 ; $65
    jeq  Variable + 30
    bl   @LoadNumber
    b    @Continue
.endproc

;; IF.
;; Entry: SkipThen = skips statements up to an ELSE
.proc StatementIf
    bl   @Parse

    Condition:
    .dbyt TOKEN_COMMA * $100 | TYPE_LOOP
    bl   @CheckSameKind::Number
    clr  R3
    ci   R8, TOKEN_THEN * $100
    jne  BadStatement

    ; Any number but 0 is true.
    neg  @Fac
    jne  Do
    bl   @GetCharacter
    ci   R8, TOKEN_LINE_NUMBER * $100
    jne  SkipThen
    inct @ProgramPointer
    bl   @GetCharacter

    CheckElse:
    ci   R8, TOKEN_ELSE * $100
    jeq  Do
    b    @CheckEnd

    GoToLine:
    b    @StatementGoto::Find

    Do:
    ; What is after THEN or ELSE is a line's number, or a statement: <Execute> takes that as if after ::.
    bl   @GetCharacter
    ci   R8, TOKEN_LINE_NUMBER * $100
    jeq  GoToLine
    bl   @CheckStatementEnd

    NoStatement:
    jeq  BadStatement
    li   R8, TOKEN_STATEMENT_END * $100
    dec  @ProgramPointer
    b    @Continue

    SkipThen:
    ; R3 counts the IFs among the statements after THEN, whose ELSE isn't this one's.
    li   R3, 1
    bl   @CheckLineEnd
    jeq  NoStatement

    NextToken:
    ci   R8, TOKEN_ELSE * $100
    jne  NotElse
    dec  R3
    jeq  Do
    jmp  Next

    NotElse:
    ci   R8, TOKEN_IF * $100
    jne  NotIf
    inc  R3
    jmp  Next

    NotIf:
    ci   R8, TOKEN_QUOTED * $100
    jl   CheckLine
    ci   R8, TOKEN_LINE_NUMBER * $100
    jeq  SkipNumber
    jl   SkipString

    CheckLine:
    bl   @CheckLineEnd
    jeq  CheckElse

    Next:
    bl   @GetCharacter
    jmp  NextToken

    SkipNumber:
    inct @ProgramPointer
    jmp  Next

    SkipString:
    bl   @GetCharacter
    swpb R8
    a    R8, @ProgramPointer
    clr  R8
    jmp  Next
.endproc

;; LET, or a statement that starts with a name. Several variables with commas between them can get the value.
;; Entry: BadName = stops because of a function's name; ToError = with a syntax error
.proc StatementLet
    clr  @Scratchpad

    NextVariable:
    bl   @ReadName
    bl   @FindValue
    bl   @PushValue
    inc  @Scratchpad
    ci   R8, TOKEN_EQUAL * $100
    jeq  Assign
    ci   R8, TOKEN_COMMA * $100
    jne  ToError
    bl   @GetCharacter
    jgt  NextVariable
    jmp  ToError

    BadName:
    li   R0, ERROR_NAME
    b    @SyntaxError::Stop

    Assign:
    bl   @GetCharacter
    bl   @Parse

    End:
    .dbyt TOKEN_TAIL_REMARK * $100 | TYPE_STRING

    AssignNext:
    bl   @AssignValue
    dec  @Scratchpad
    jeq  Done
    cb   @ValueType, @End + 1             ; $65
    jne  AssignNext

    ; The next variable gets a copy of the string, which has an owner now. R6 has something else when the variable had
    ; the string already, as in A$,B$=B$.
    mov  R6, @StringAddress
    mov  @Arg, @Fac
    jmp  AssignNext

    Done:
    b    @CheckEnd

    ToError:
    b    @BadStatement
.endproc

;; The statements' routines, for the tokens from $80 on. One of GPL's has a place in <GplRoutines>, with $8000.
StatementRoutines:
    statemententry $80, SyntaxError
    statemententry TOKEN_ELSE, SyntaxError
    statemententry TOKEN_STATEMENT_END, Execute::Empty
    statemententry TOKEN_TAIL_REMARK, CheckEnd::Return
    statemententry TOKEN_IF, StatementIf
    statemententry TOKEN_GO, StatementGo
    statemententry TOKEN_GOTO, StatementGoto
    statemententry TOKEN_GOSUB, StatementGosub
    statemententry TOKEN_RETURN, StatementReturn
    statemententry TOKEN_DEF, SkipStatement
    statemententry TOKEN_DIM, SkipStatement
    statemententry TOKEN_END, StatementEnd
    statemententry TOKEN_FOR, StatementFor
    statemententry TOKEN_LET, StatementLet
    statemententry TOKEN_BREAK, GPL_BREAK
    statemententry TOKEN_UNBREAK, GPL_UNBREAK
    statemententry TOKEN_TRACE, GPL_TRACE
    statemententry TOKEN_UNTRACE, GPL_UNTRACE
    statemententry TOKEN_INPUT, GPL_INPUT
    statemententry TOKEN_DATA, CheckEnd::Return
    statemententry TOKEN_RESTORE, GPL_RESTORE
    statemententry TOKEN_RANDOMIZE, GPL_RANDOMIZE
    statemententry TOKEN_NEXT, NextOfLoop
    statemententry TOKEN_READ, GPL_READ
    statemententry TOKEN_STOP, StatementEnd
    statemententry TOKEN_DELETE, GPL_DELETE
    statemententry TOKEN_REM, CheckEnd::Return
    statemententry TOKEN_ON, StatementOn
    statemententry TOKEN_PRINT, GPL_PRINT
    statemententry TOKEN_CALL, StatementCall
    statemententry TOKEN_OPTION, SkipStatement
    statemententry TOKEN_OPEN, GPL_OPEN
    statemententry TOKEN_CLOSE, GPL_CLOSE
    statemententry TOKEN_SUB, StatementEnd
    statemententry TOKEN_DISPLAY, GPL_DISPLAY
    statemententry TOKEN_IMAGE, CheckEnd::Return
    statemententry TOKEN_ACCEPT, GPL_ACCEPT
    statemententry TOKEN_ERROR, SyntaxError
    statemententry TOKEN_WARNING, SyntaxError
    statemententry TOKEN_SUBEXIT, StatementSubend
    statemententry TOKEN_SUBEND, StatementSubend
    statemententry TOKEN_RUN, GPL_RUN

LastStatementEntry:
    statemententry TOKEN_LINPUT, GPL_LINPUT

;; The routines of what a value can start with, for the tokens from ( on.
ValueRoutines:
    valueentry TOKEN_LEFT_PARENTHESIS, Parentheses
    valueentry TOKEN_CONCATENATE, SyntaxError
    valueentry $B9, SyntaxError
    valueentry TOKEN_OR, SyntaxError
    valueentry TOKEN_AND, SyntaxError
    valueentry TOKEN_XOR, SyntaxError
    valueentry TOKEN_NOT, And::Not
    valueentry TOKEN_EQUAL, SyntaxError
    valueentry TOKEN_LESS, SyntaxError
    valueentry TOKEN_GREATER, SyntaxError
    valueentry TOKEN_ADD, UnaryPlus
    valueentry TOKEN_SUBTRACT, UnaryMinus
    valueentry TOKEN_MULTIPLY, SyntaxError
    valueentry TOKEN_DIVIDE, SyntaxError
    valueentry TOKEN_POWER, SyntaxError
    valueentry $C6, SyntaxError
    valueentry TOKEN_QUOTED, StringConstant
    valueentry TOKEN_UNQUOTED, NumberConstant
    valueentry TOKEN_LINE_NUMBER, SyntaxError
    valueentry TOKEN_EOF, GPL_EOF
    valueentry TOKEN_ABS, FunctionAbs
    valueentry TOKEN_ATN, FunctionAtn
    valueentry TOKEN_COS, FunctionCos
    valueentry TOKEN_EXP, FunctionExp
    valueentry TOKEN_INT, FunctionInt
    valueentry TOKEN_LOG, FunctionLog
    valueentry TOKEN_SGN, FunctionSgn
    valueentry TOKEN_SIN, FunctionSin
    valueentry TOKEN_SQR, FunctionSqr
    valueentry TOKEN_TAN, FunctionTan
    valueentry TOKEN_LEN, GPL_LEN
    valueentry TOKEN_CHR_STRING, GPL_CHR
    valueentry TOKEN_RND, GPL_RND
    valueentry TOKEN_SEG_STRING, GPL_SEG
    valueentry TOKEN_POS, GPL_POS
    valueentry TOKEN_VAL, GPL_VAL
    valueentry TOKEN_STR_STRING, GPL_STR
    valueentry TOKEN_ASC, GPL_ASC
    valueentry TOKEN_PI, GPL_PI
    valueentry TOKEN_REC, GPL_REC
    valueentry TOKEN_MAX, GPL_MAX
    valueentry TOKEN_MIN, GPL_MIN
    valueentry TOKEN_RPT_STRING, GPL_RPT

;; The operators' routines, for the tokens from & on.
OperatorRoutines:
    operatorentry TOKEN_CONCATENATE, Concatenate
    operatorentry $B9, SyntaxError
    operatorentry TOKEN_OR, And::Or
    operatorentry TOKEN_AND, And
    operatorentry TOKEN_XOR, And::Xor
    operatorentry TOKEN_NOT, SyntaxError
    operatorentry TOKEN_EQUAL, Less::Equal
    operatorentry TOKEN_LESS, Less
    operatorentry TOKEN_GREATER, Less::Greater
    operatorentry TOKEN_ADD, Add
    operatorentry TOKEN_SUBTRACT, Add::Subtract
    operatorentry TOKEN_MULTIPLY, Add::Multiply
    operatorentry TOKEN_DIVIDE, Add::Divide
    operatorentry TOKEN_POWER, RaiseToPower

;; The comparisons for less, greater and equal, and those that are two of them.
;; Entry: Greater = for greater; Equal = for equal; Decide = goes to R12's part of the answers
.proc Less
    li   R2, LESS
    ci   R8, TOKEN_GREATER * $100
    jne  CheckEqual
    dect R2
    jmp  TwoSigns

    Greater:
    li   R2, GREATER

    CheckEqual:
    ci   R8, TOKEN_EQUAL * $100
    jne  Compare

    TwoSigns:
    bl   @GetCharacter
    jmp  WithEqual

    Equal:
    seto R2

    WithEqual:
    inc  R2

    Compare:
    ; R2 is 0 for =, 1 for <>, 2 for <, 3 for <=, 4 for > and 5 for >=.
    inct R9
    mov  R2, *R9
    bl   @ParseSecond

    Level:
    .dbyt TOKEN_GREATER * $100 | TYPE_ERROR

    ; The operator's part of the answers.
    mov  *R9, R4
    dect R9
    movb @AnswerTable(R4), R12
    sra  R12, 8
    bl   @CheckSameKind
    jeq  CompareStrings
    bl   @ConsoleCompareStack

    Decide:
    b    @GreaterEqual(R12)

    GreaterEqual:
    jgt  True

    IsEqual:
    jeq  True

    False:
    clr  R4
    jmp  PutAnswer

    NotEqual:
    jeq  False

    True:
    ; True is -1, and false 0.
    li   R4, -$4001

    PutAnswer:
    li   R3, Fac
    mov  R4, *R3+
    clr  *R3+
    clr  *R3+
    clr  *R3+
    jmp  Add::ToContinue

    LessEqual:
    jeq  True

    IsLess:
    jlt  True
    jmp  False

    IsGreater:
    jgt  True
    jmp  False
.endproc

;; The parts of the answers, from <Less::GreaterEqual> on.
AnswerTable:
    .byte Less::IsEqual - Less::GreaterEqual
    .byte Less::NotEqual - Less::GreaterEqual
    .byte Less::IsLess - Less::GreaterEqual
    .byte Less::LessEqual - Less::GreaterEqual
    .byte Less::IsGreater - Less::GreaterEqual
    .byte Less::GreaterEqual - Less::GreaterEqual

;; Compares two strings for <Less>. The one before the operator is on the value stack.
.proc CompareStrings
    mov  @StringAddress, R10
    movb @StringLength + 1, R7
    bl   @PopValue
    mov  @StringAddress, R4
    movb @StringLength + 1, R6
    movb R6, R5
    cb   R6, R7
    jlt  ShorterKnown
    movb R7, R5

    ShorterKnown:
    srl  R5, 8
    jeq  CompareLengths

    NextCharacter:
    mov  R10, R3
    inc  R10
    bl   @ConsoleReadVdp
    movb R1, R0
    mov  R4, R3
    inc  R4
    bl   @ConsoleReadVdp
    cb   R1, R0
    jne  Less::Decide
    dec  R5
    jgt  NextCharacter

    CompareLengths:
    cb   R6, R7
    jmp  Less::Decide
.endproc

;; The operators +, -, * and /.
;; Entry: Do = runs the console's routine in R2 for the value stack's top and <Fac>; ToContinue = goes on with the
;; expression; Subtract, Multiply and Divide = for the other three
.proc Add
    bl   @ParseSecond
    .dbyt TOKEN_SUBTRACT * $100
    li   R2, ConsoleAddFromStack

    Do:
    clr  @FloatError
    bl   @CheckSameKind
    jeq  CheckSameKind::ToMismatch
    bl   @ConsoleSaveState
    bl   *R2
    bl   @ConsoleLoadState
    movb @FloatError, R2
    jne  Overflow

    ToContinue:
    b    @Continue

    Overflow:
    b    @WarnOverflow

    Subtract:
    bl   @ParseSecond
    .dbyt TOKEN_SUBTRACT * $100
    li   R2, ConsoleSubtractFromStack
    jmp  Do

    Multiply:
    bl   @ParseSecond
    .dbyt TOKEN_DIVIDE * $100
    li   R2, ConsoleMultiplyStack
    jmp  Do

    Divide:
    bl   @ParseSecond
    .dbyt TOKEN_DIVIDE * $100
    li   R2, ConsoleDivideStack
    jmp  Do
.endproc

;; Stops when one of <Fac> and the value stack's top is a string and the other a number.
;; Out: equal = set for strings
;; Uses: R6
.proc CheckSameKind
    mov  @ValueStack, R6
    inct R6
    movb @R6_LOW, *R15
    nop
    movb R6, *R15
    nop
    cb   @VdpReadData, @Execute::AfterStatement + 1 ; $65
    jne  Number
    cb   @ValueType, @Execute::AfterStatement + 1 ; $65
    jeq  Return

    ToMismatch:
    b    @Mismatch

    Number:
    cb   @ValueType, @Execute::AfterStatement + 1 ; $65
    jeq  ToMismatch

    Return:
    b    *R11
.endproc

;; Puts <Fac> on the value stack, and evaluates the second value of an operator. The word after the call is as for
;; <Parse>.
;; Out: Fac = the second value
.proc ParseSecond
    inct R9
    ci   R9, STACK_END
    jh   PushValue::ToStackOverflow
    mov  R11, *R9
    li   R11, Parse::Value
.endproc

;; Puts <Fac> on the value stack in VDP RAM. A string that belongs to nobody belongs to the stack's entry then.
;; In: Fac = the value
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7
;; Entry: MemoryFull = stops because there is no room; Stop = with the error in R0; ToStackOverflow = stops because of
;; the subroutine stack
.proc PushValue
    li   R0, NUMBER_SIZE
    a    R0, @ValueStack
    mov  @ValueStack, R1
    movb @R1_LOW, *R15
    ori  R1, VDP_WRITE
    movb R1, *R15
    li   R1, Fac

    NextByte:
    movb *R1+, @VdpWriteData
    dec  R0
    jgt  NextByte
    mov  R11, R0
    cb   @ValueType, @Execute::AfterStatement + 1 ; $65
    jne  CheckRoom
    mov  @ValueStack, R6
    ai   R6, StringAddress - Fac
    mov  @Fac, R1
    ci   R1, TEMPORARY_STRING
    jne  CheckRoom

    SetOwner:
    mov  @StringAddress, R1
    jeq  CheckRoom
    bl   @ConsoleSetStringOwner

    CheckRoom:
    ; One more entry has to fit under the strings. Else the strings are moved together.
    mov  @ValueStack, R1

    Sixteen:
    ai   R1, 2 * NUMBER_SIZE
    c    R1, @ValueStackLimit
    jle  PopValue::Return
    inct R9
    mov  R0, *R9
    bl   @CollectStrings
    mov  *R9, R0
    dect R9
    mov  @ValueStack, R1
    ai   R1, 2 * NUMBER_SIZE
    c    R1, @ValueStackLimit
    jle  PopValue::Return

    MemoryFull:
    li   R0, ERROR_MEMORY_FULL

    Stop:
    bl   @ConsoleLoadState
    b    @SyntaxError::Stop

    ToStackOverflow:
    b    @StackOverflow
.endproc

;; Takes the value stack's top entry to <Fac>, `XML POP_VALUE`. A string of a variable can have moved, so that its
;; address is read again; one that belonged to the entry belongs to nobody again.
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7
;; Entry: Return = returns to the address in R0; Empty = stops because the stack is empty
;; Also: VPOP (TIEA81)
.proc PopValue
    li   R2, Fac
    mov  @ValueStack, R1
    c    R1, @ValueStackBase
    jle  Empty
    movb @R1_LOW, *R15
    li   R0, NUMBER_SIZE
    movb R1, *R15
    s    R0, @ValueStack

    NextByte:
    movb @VdpReadData, *R2+
    dec  R0
    jgt  NextByte
    mov  R11, R0
    cb   @ValueType, @Execute::AfterStatement + 1 ; $65
    jne  Return
    clr  R6
    mov  @Fac, R3
    ci   R3, TEMPORARY_STRING
    jeq  PushValue::SetOwner
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, @StringAddress

    Return:
    b    *R0

    Empty:
    li   R0, ERROR_EMPTY_STACK
    jmp  PushValue::Stop
.endproc

;; Gets the next token or character of the program, from the memory expansion or VDP RAM.
;; Out: R8 = the character, in the high half; R10 = where one more can be read at; status = the character compared with
;;   0
;; Entry: FromVdp = from VDP RAM
.proc GetCharacter
    movb @RunsInRam, R8
    jne  FromRam

    FromVdp:
    movb @ProgramPointer + 1, *R15
    li   R10, VdpReadData
    movb @ProgramPointer, *R15
    inc  @ProgramPointer
    movb *R10, R8
    b    *R11

    FromRam:
    mov  @ProgramPointer, R10
    inc  @ProgramPointer
    movb *R10+, R8
    b    *R11
.endproc

;; Reads a word of VDP RAM at the address in a variable, which the word after the call names.
;; Out: R1 = the word; R3 = the address
;; Entry: ReadVdpWord = at the address in R3
.proc ReadVdpWordIndirect
    mov  *R11+, R3
    mov  *R3, R3

    ReadVdpWord:
    movb @R3_LOW, *R15
    movb R3, *R15
    nop
    movb @VdpReadData, R1
    movb @VdpReadData, @R1_LOW
    b    *R11
.endproc

;; Writes the word in R1 to VDP RAM at R4.
;; Out: R4 = the address with the bit for writing
.proc WriteVdpWord
    movb @R4_LOW, *R15
    ori  R4, VDP_WRITE
    movb R4, *R15
    nop
    movb R1, @VdpWriteData
    movb @R1_LOW, @VdpWriteData
    b    *R11
.endproc

;; Reads a word of the memory expansion, which can be at an odd address, at the address in a variable, which the word
;; after the call names.
;; Out: R1 = the word; R3 = the address
;; Entry: ReadRamWord = at the address in R3
.proc ReadRamWordIndirect
    mov  *R11+, R3
    mov  *R3, R3

    ReadRamWord:
    movb *R3+, R1
    movb *R3, @R1_LOW
    dec  R3
    b    *R11
.endproc

;; Writes the word in R1 to the memory expansion at R4.
.proc WriteRamWord
    movb R1, *R4+
    movb @R1_LOW, *R4
    dec  R4
    b    *R11
.endproc

;; The operator ^, with <PowerOf> in the second bank.
.proc RaiseToPower
    cb   @ValueType, @FunctionAbs::Argument + 1 ; $63
    jh   FunctionSgn::ToMismatch
    bl   @ParseSecond
    .dbyt TOKEN_POWER * $100
    bl   @CheckStacks
    li   R2, PowerOf
    jmp  FunctionTan::Call
.endproc

;; ABS.
;; Entry: ToContinue = goes on with the expression
.proc FunctionAbs
    ci   R8, TOKEN_LEFT_PARENTHESIS * $100
    jne  FunctionSgn::ToSyntaxError
    bl   @Parse

    Argument:
    .dbyt TOKEN_ABS * $100 | LAST_NUMBER
    cb   @ValueType, @Argument + 1        ; $63
    jh   FunctionSgn::ToMismatch
    abs  @Fac

    ToContinue:
    b    @Continue
.endproc

;; ATN, and the others that the second bank has a routine for.
.proc FunctionAtn
    li   R2, Arctangent
    jmp  FunctionTan::Function
.endproc

;; COS.
.proc FunctionCos
    li   R2, Cosine
    jmp  FunctionTan::Function
.endproc

;; EXP.
.proc FunctionExp
    li   R2, Exponential
    jmp  FunctionTan::Function
.endproc

;; INT.
.proc FunctionInt
    li   R2, Integer
    jmp  FunctionTan::Function
.endproc

;; LOG.
.proc FunctionLog
    li   R2, Logarithm
    jmp  FunctionTan::Function
.endproc

;; SGN.
;; Entry: ToMismatch = stops because of a string; ToSyntaxError = with a syntax error
.proc FunctionSgn
    ci   R8, TOKEN_LEFT_PARENTHESIS * $100
    jne  ToSyntaxError
    bl   @Parse
    .dbyt TOKEN_SGN * $100
    cb   @ValueType, @FunctionAbs::Argument + 1 ; $63
    jh   ToMismatch

    ; The first word of 1.
    li   R4, $4001
    mov  @Fac, R0
    jeq  FunctionAbs::ToContinue
    jgt  PutSign
    b    @Less::True

    PutSign:
    b    @Less::PutAnswer

    ToMismatch:
    b    @Mismatch

    ToSyntaxError:
    b    @SyntaxError
.endproc

;; SIN.
.proc FunctionSin
    li   R2, Sine
    jmp  FunctionTan::Function
.endproc

;; SQR.
.proc FunctionSqr
    li   R2, SquareRoot
    jmp  FunctionTan::Function
.endproc

;; TAN.
;; Entry: Function = for the function whose routine in the second bank is in R2; Call = runs that for <Fac>
.proc FunctionTan
    li   R2, Tangent

    Function:
    bl   @CheckStacks
    ci   R8, TOKEN_LEFT_PARENTHESIS * $100
    jne  FunctionSgn::ToSyntaxError
    inct R9
    mov  R2, *R9
    bl   @Parse
    .dbyt $FF00
    mov  *R9, R2
    dect R9

    Call:
    cb   @ValueType, @FunctionAbs::Argument + 1 ; $63
    jh   FunctionSgn::ToMismatch
    clr  @FloatError
    bl   @ConsoleSaveState
    mov  R2, @Seven
    bl   *R2
    mov  R2, @Two
    bl   @ConsoleLoadState
    movb @FloatError, R0

    ; An error of 1 is a number that is too large, and another one a wrong argument.
    jeq  FunctionAbs::ToContinue
    srl  R0, 9
    jeq  Overflow
    li   R0, ERROR_ARGUMENT
    b    @SyntaxError::Stop

    Overflow:
    b    @WarnOverflow
.endproc

;; Makes sure of room on both stacks for the second bank's routines, which don't look at it.
;; Entry: Return = takes the return address from the stack
.proc CheckStacks
    ci   R9, STACK_END - 12
    jh   ToStackOverflow
    mov  @ValueStack, R0
    ai   R0, 6 * NUMBER_SIZE
    c    R0, @ValueStackLimit
    jl   Enough
    inct R9
    mov  R11, *R9+
    mov  R2, *R9+
    mov  R0, *R9
    bl   @CollectStrings
    c    *R9, @ValueStackLimit
    jhe  ToMemoryFull
    dect R9
    mov  *R9, R2
    dect R9

    Return:
    mov  *R9, R11
    dect R9

    Enough:
    b    *R11

    ToMemoryFull:
    b    @PushValue::MemoryFull

    ToStackOverflow:
    b    @StackOverflow
.endproc

;; The operators AND, OR and XOR, which take the values' integers bit by bit, and NOT.
;; Entry: PutArg = the answer is in <Arg>; PutInteger = in <Fac>; Or, Xor = for these operators; Not = for NOT
.proc And
    bl   @ParseSecond
    .dbyt TOKEN_AND * $100
    bl   @GetIntegers
    inv  @Fac
    szc  @Fac, @Arg

    PutArg:
    mov  @Arg, @Fac

    PutInteger:
    bl   @IntegerToFloat
    b    @Continue

    Or:
    bl   @ParseSecond
    .dbyt TOKEN_OR * $100
    bl   @GetIntegers
    soc  @Fac, @Arg
    jmp  PutArg

    Not:
    bl   @Parse
    .dbyt TOKEN_NOT * $100
    cb   @ValueType, @FunctionAbs::Argument + 1 ; $63
    jh   GetIntegers::ToMismatch
    clr  @FloatError
    bl   @ConsoleToInteger
    movb @FloatError, R0
    jne  FunctionSgn::ToSyntaxError
    inv  @Fac
    jmp  PutInteger

    Xor:
    bl   @ParseSecond
    .dbyt TOKEN_XOR * $100
    bl   @GetIntegers
    mov  @Arg, R0
    xor  @Fac, R0
    mov  R0, @Fac
    jmp  PutInteger
.endproc

;; An expression in parentheses.
;; Entry: ToContinue = goes on with the expression
.proc Parentheses
    ci   R8, TOKEN_RIGHT_PARENTHESIS * $100
    jeq  GetIntegers::ToSyntaxError
    bl   @Parse
    .dbyt TOKEN_LEFT_PARENTHESIS * $100
    ci   R8, TOKEN_RIGHT_PARENTHESIS * $100
    jne  GetIntegers::ToSyntaxError
    bl   @GetCharacter

    ToContinue:
    b    @Continue
.endproc

;; The sign - before a value.
;; Entry: CheckNumber = stops because of a string, or goes on
.proc UnaryMinus
    bl   @Parse
    .dbyt TOKEN_SUBTRACT * $100
    neg  @Fac

    CheckNumber:
    cb   @ValueType, @FunctionAbs::Argument + 1 ; $63
    jh   GetIntegers::ToMismatch
    jmp  Parentheses::ToContinue
.endproc

;; The sign + before a value.
.proc UnaryPlus
    bl   @Parse
    .dbyt TOKEN_ADD * $100
    jmp  UnaryMinus::CheckNumber
.endproc

;; Makes integers of the value stack's top and <Fac>.
;; Out: Arg = the second one; Fac = the first one
;; Entry: ToBadValue, ToMismatch, ToSyntaxError = stops
.proc GetIntegers
    inct R9
    mov  R11, *R9
    bl   @CheckSameKind
    jeq  ToMismatch
    clr  @FloatError
    bl   @ConsoleToInteger
    movb @FloatError, R0
    jne  ToBadValue
    mov  @Fac, @Arg
    bl   @PopValue
    bl   @ConsoleToInteger
    movb @FloatError, R0
    jeq  CheckStacks::Return

    ToBadValue:
    b    @StatementOn::BadValue

    ToMismatch:
    b    @Mismatch

    ToSyntaxError:
    b    @SyntaxError
.endproc

;; A few small things for GPL, `XML DO_TASK`. The byte after it says which: 0 skips the token after that, 1 evaluates an
;; argument up to a comma, 2 makes <Fac> an integer between the byte and the word after that, and 3 finds the line of
;; <Fac>.
;; Entry: Start = where it starts; ToSyntaxError, ToMismatch = stops
.proc DoTask
    b    @SkipToken

    ToSyntaxError:
    b    @SyntaxError

    ToMismatch:
    b    @Mismatch

    Start:
    movb *R13, R0
    srl  R0, 8
    jeq  DoTask
    dec  R0
    jeq  Argument
    dec  R0
    jeq  Integer

    ; The line is looked for from the first one on. When it isn't there, the next one is taken.
    li   R10, FindSymbolForGpl::SetCondition
    li   R7, ReadVdpWordIndirect::ReadVdpWord
    movb @RamTop, R0
    jeq  FromStart
    li   R7, ReadRamWordIndirect::ReadRamWord

    FromStart:
    mov  @LastLine, R3
    ai   R3, -3

    NextLine:
    bl   *R7
    andi R1, $7FFF
    c    R1, @Fac
    jeq  PutLine
    jh   NotThere
    ai   R3, -4
    c    R3, @FirstLine
    jhe  NextLine
    mov  @FirstLine, R3

    NotThere:
    li   R10, ConsoleClearCondition

    PutLine:
    mov  R3, @LinePointer
    b    *R10

    Integer:
    mov  R11, R12
    cb   @ValueType, @FunctionAbs::Argument + 1 ; $63
    jh   ToMismatch
    clr  @FloatError
    bl   @ConsoleToInteger
    movb @FloatError, R0
    jne  BadValue
    movb *R13, R0
    srl  R0, 8
    movb *R13, R1
    swpb R1
    movb *R13, R1
    swpb R1
    mov  @Fac, R2
    jlt  BadValue
    c    R2, R0
    jlt  BadValue
    c    R2, R1
    jh   BadValue
    b    *R12

    BadValue:
    bl   @ConsoleLoadState
    b    @StatementOn::BadValue

    ; Nothing goes here: the argument would start with a parenthesis.
    cb   @CurrentToken, @Comma + 1        ; $B7
    jne  ToSyntaxError

    Argument:
    bl   @PushGromAddress
    bl   @ConsoleLoadState
    bl   @Parse

    Comma:
    .dbyt TOKEN_COMMA * $100 | TOKEN_LEFT_PARENTHESIS
    ci   R8, TOKEN_COMMA * $100
    jne  ToSyntaxError
    bl   @GetCharacter
    bl   @ConsoleSaveState
    bl   @PopGromAddress
    b    @ConsoleClearCondition
.endproc

;; Moves a part of the memory expansion to a lower address, `XML MOVE_DOWN`. A length of 0 would be one of 65536.
;; In: Arg = the length; $8316 = from; $8300 = to
.proc MoveDown
    mov  @Arg, R1
    mov  @Scratchpad + $16, R3
    mov  @Scratchpad, R5

    NextByte:
    movb *R3+, *R5+
    dec  R1
    jne  NextByte
    b    *R11
.endproc

;; Gets the next character of a typed line that isn't a space.
;; Out: R1 = the character
;; Entry: Get = with the return address in R0
.proc GetNextCharacter
    mov  R11, R0

    Get:
    bl   @GetScreenCharacter
    ci   R1, $2000
    jeq  Get
    b    *R0
.endproc

;; Gets the next character of a typed line from the screen.
;; Out: R1 = the character without <SCREEN_OFFSET>, in the high half, or 0 at the end
.proc GetScreenCharacter
    c    @ScreenPlace, @InputEnd
    jh   End
    movb @ScreenPlace + 1, *R15

    ; The edge of a row is skipped.
    li   R1, -SCREEN_OFFSET * $100
    movb @ScreenPlace, *R15
    inc  @ScreenPlace
    ab   @VdpReadData, R1
    ci   R1, (EDGE - SCREEN_OFFSET) * $100
    jeq  GetScreenCharacter
    b    *R11

    End:
    clr  R1
    b    *R11
.endproc

;; Puts the length of the text that <Crunch> has just put before it.
;; In: R5 = the length's place; $830A = the text's end
;; Uses: R0, R1, R3, R8
.proc PutLength
    mov  R11, R3
    mov  @Scratchpad + $0A, R0
    mov  R0, R8
    s    R5, R8
    dec  R8
    mov  R5, @Scratchpad + $0A
    bl   @PutByte
    mov  R0, @Scratchpad + $0A
    b    *R3
.endproc

Unused5:
    .dbyt 0

CommonCrc:
    .dbyt $EF71                 ; the CRC of the 4K before it: CCITT's polynomial, from $FFFF on

;; FOR. The loop has four entries on the value stack: from the bottom the limit, the step, the place of the statement
;; after this one, and the variable, whose kind says that they are a loop's, with <CrunchCount>.
;; Entry: ToSyntaxError, ToMismatch, BadName, BadStep = stops
.proc StatementFor
    movb R8, R8
    jgt  Name
    jmp  ToSyntaxError

    Name:
    bl   @ReadName
    bl   @ConsoleReadVdpIndirect
    .dbyt Fac
    andi R1, SYMBOL_KIND * $100
    jne  BadName
    ci   R8, TOKEN_EQUAL * $100
    jne  ToSyntaxError
    bl   @FindValue
    clr  @ValueType

    ; A loop with the same variable goes from the stack, as far as this subprogram's entries go.
    mov  @CrunchCount, @StringLength
    mov  @ValueStack, R3

    NextEntry:
    c    R3, @ValueStackBase
    jle  NoOldLoop
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R0
    movb @VdpReadData, R1
    cb   R1, @StatementIf::Condition + 1  ; $67
    jne  NotLoop
    c    R0, @Fac
    jeq  SameVariable
    ai   R3, -LOOP_SIZE
    jmp  NextEntry

    NotLoop:
    cb   R1, @Limit + 1                   ; $6A
    jeq  NoOldLoop
    ai   R3, -NUMBER_SIZE
    jmp  NextEntry

    SameVariable:
    ; The entries above it move down.
    mov  @ValueStack, R2
    s    R3, R2
    jeq  Drop
    mov  R3, R4
    ai   R4, NUMBER_SIZE - LOOP_SIZE

    OneEntry:
    ai   R3, NUMBER_SIZE

    NextByte:
    bl   @ConsoleReadVdp
    bl   @WriteVdpIndirect::WriteVdp
    inc  R3
    inc  R4
    dec  R2
    jne  NextByte

    Drop:
    s    @LoopSize + 2, @ValueStack       ; $0020

    NoOldLoop:
    ; Three entries' room for what comes now, and the variable's above that. The first value goes above that one.
    bl   @PushValue
    bl   @PushValue
    bl   @PushValue
    movb @StatementIf::Condition + 1, @ValueType ; $67
    bl   @GetCharacter
    bl   @ParseSecond

    FirstValue:
    .dbyt TOKEN_TO * $100 | LAST_NUMBER
    ci   R8, $B100
    jne  ToSyntaxError
    bl   @GetCharacter
    bl   @ParseSecond

    Limit:
    .dbyt TOKEN_STEP * $100 | TYPE_SUBPROGRAM
    cb   @FirstValue + 1, @ValueType      ; $63
    jl   ToMismatch

    ; The limit goes to the bottom.
    s    @Forty, @ValueStack            ; $0028
    bl   @PushValue

    ; STEP, or 1.
    bl   @CheckStatementEnd
    jeq  StepOne
    ci   R8, TOKEN_STEP * $100
    jne  ToSyntaxError
    a    @LoopSize + 2, @ValueStack       ; $0020
    bl   @GetCharacter
    bl   @Parse

    Step:
    .dbyt TOKEN_TAIL_REMARK * $100
    s    @LoopSize + 2, @ValueStack       ; $0020
    mov  @Fac, R0
    jeq  BadStep
    cb   @FirstValue + 1, @ValueType      ; $63
    jhe  PutStep

    ToMismatch:
    b    @Mismatch

    BadName:
    b    @StatementLet::BadName

    BadStep:
    b    @StatementOn::BadValue

    ToSyntaxError:
    b    @SyntaxError

    StepOne:
    li   R0, Fac
    mov  @NumberOne, *R0+               ; $4001
    clr  *R0+
    clr  *R0+
    clr  *R0

    PutStep:
    bl   @PushValue
    li   R1, Fac

    ; The line, and the place in it: one byte back, so that <GetCharacter> reads the token again.
    mov  @LinePointer, *R1+
    mov  @ProgramPointer, *R1
    dec  *R1
    bl   @PushValue

    ; The variable gets its first value.
    a    @StepPlace + 2, @ValueStack      ; $0010
    bl   @PopValue
    bl   @AssignValue
    a    @OneEntry + 2, @ValueStack       ; $0008
    bl   @PopValue
    bl   @LoadNumber

    ; The loop isn't run when the value is behind the limit already. Which side that is depends on the step.
    s    @StepPlace + 2, @ValueStack      ; $0010
    bl   @ConsoleCompareStack
    stst R4
    jeq  Run
    mov  @ValueStack, R3

    StepPlace:
    ai   R3, 2 * NUMBER_SIZE
    bl   @ConsoleReadVdp
    jlt  Negative
    sla  R4, 1
    jgt  Skip

    Run:
    a    @LoopSize + 2, @ValueStack       ; $0020
    b    @Continue

    Negative:
    sla  R4, 1
    jgt  Run

    Skip:
    ; The NEXT of this loop is looked for: R3 counts the loops inside.
    li   R3, 1

    CheckLine:
    bl   @CheckLineEnd
    jeq  EndOfLine
    bl   @GetCharacter

    CheckToken:
    ci   R8, TOKEN_NEXT * $100
    jne  NotNext
    dec  R3
    jne  Next
    bl   @GetCharacter
    bl   @ReadName
    mov  @ValueStack, R3

    LoopSize:
    ai   R3, LOOP_SIZE
    bl   @ReadVdpWordIndirect::ReadVdpWord
    c    R1, @Fac
    jne  NestingError
    b    @Continue

    PreviousLine:
    a    @Less::Greater + 2, @LinePointer ; $0004

    NestingError:
    li   R0, ERROR_NESTING
    b    @SyntaxError::Stop

    NotNext:
    ci   R8, TOKEN_SUB * $100
    jeq  NestingError
    ci   R8, TOKEN_FOR * $100
    jne  SkipToken
    inc  R3

    SkipToken:
    ci   R8, TOKEN_LINE_NUMBER * $100
    jne  NotLineNumber
    inct @ProgramPointer

    NotLineNumber:
    ci   R8, TOKEN_QUOTED * $100
    jne  Next
    bl   @GetCharacter
    swpb R8
    a    R8, @ProgramPointer
    clr  R8

    Next:
    bl   @GetCharacter
    bl   @CheckStatementEnd
    jne  SkipToken
    jmp  CheckLine

    EndOfLine:
    movb @ProgramRuns, R0
    jeq  NestingError
    s    @Less::Greater + 2, @LinePointer ; $0004
    c    @LinePointer, @FirstLine
    jl   PreviousLine
    mov  @LinePointer, @ProgramPointer
    bl   @GetCharacter
    movb R8, @ProgramPointer
    movb *R10, @ProgramPointer + 1
    bl   @GetCharacter
    bl   @CheckStatementEnd
    jeq  CheckLine
    jmp  CheckToken
.endproc

;; Takes another loop from the value stack, for <NextOfLoop>.
.proc DropLoop
    s    @ThreeEntries, @ValueStack     ; $0018
    jmp  NextOfLoop::NextLoop
.endproc

;; Stops because of a NEXT without its FOR. The entry stays on the stack.
;; Entry: Stop = when the stack is empty
.proc NoLoop
    bl   @PushValue

    Stop:
    li   R0, ERROR_NO_FOR
    b    @SyntaxError::Stop
.endproc

;; NEXT: adds the step to the loop's variable, and goes back to the statement after FOR unless that is behind the limit.
;; Entry: NextLoop = looks for the loop at the stack's top
.proc NextOfLoop
    bl   @ReadName

    NextLoop:
    c    @ValueStack, @ValueStackBase
    jle  NoLoop::Stop
    bl   @PopValue
    cb   @ValueType, @StatementIf::Condition + 1 ; $67
    jne  NoLoop
    c    R4, @Fac
    jne  DropLoop

    ; A loop that began in a typed line can't go on in another one.
    mov  @ValueStack, R3
    ai   R3, NUMBER_SIZE + StringLength - Fac
    bl   @ReadVdpWordIndirect::ReadVdpWord
    c    R1, @CrunchCount
    jne  StatementFor::NestingError
    s    @StatementFor::OneEntry + 2, @ValueStack ; $0008
    bl   @LoadNumber
    bl   @ConsoleSaveState
    bl   @ConsoleAddFromStack
    bl   @ConsoleLoadState

    ; The sum goes to the variable, and is compared with the limit.
    a    @ThreeEntries, @ValueStack     ; $0018
    bl   @AssignValue
    s    @StatementFor::StepPlace + 2, @ValueStack ; $0010
    bl   @ConsoleCompareStack
    stst R4
    jeq  Again
    mov  @ValueStack, R3
    ai   R3, 2 * NUMBER_SIZE
    bl   @ConsoleReadVdp
    jlt  NegativeStep
    sla  R4, 1
    jgt  ToContinue

    Again:
    a    @StatementFor::LoopSize + 2, @ValueStack ; $0020
    mov  @ValueStack, R3
    ai   R3, -NUMBER_SIZE
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, @LinePointer
    inct R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, @ProgramPointer
    bl   @GetCharacter

    ToContinue:
    b    @Continue

    NegativeStep:
    sla  R4, 1
    jgt  Again
    jmp  ToContinue
.endproc

;; Makes room for symbols, `XML MAKE_ROOM`.
;; In: Fac = the number of bytes
;; Out: GplStatus = condition when there is no room
;; Also: MEMCHK (TIEA81)
.proc MakeRoom
    bl   @GetRoom
    .dbyt FindSymbolForGpl::SetCondition
    b    @ConsoleClearCondition
.endproc

;; Makes room between the symbols and the strings, which move down when there isn't enough. The word after the call is
;; where to go when there is no room.
;; In: Fac = the number of bytes
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R10, R12
;; Entry: ToMemoryFull = stops
.proc GetRoom
    mov  R11, R12
    mov  @SymbolsEnd, R0
    s    @StringTop, R0
    c    @Fac, R0
    jl   Enough
    bl   @CollectStrings
    mov  @ValueStackLimit, R0
    s    @ValueStack, R0
    ai   R0, -8 * NUMBER_SIZE
    mov  @Fac, R10
    c    R0, R10
    jl   Failed

    ; The strings move down by that number, their first bytes first.
    mov  @StringTop, R0
    mov  @ValueStackLimit, R2
    s    R2, R0
    s    R10, @ValueStackLimit
    mov  R0, R0
    jeq  Moved
    mov  R2, R3
    inc  R3
    mov  @ValueStackLimit, R4
    inc  R4

    NextByte:
    bl   @ConsoleReadVdp
    bl   @WriteVdpIndirect::WriteVdp
    inc  R3
    inc  R4
    dec  R0
    jgt  NextByte

    Moved:
    s    R10, @StringTop
    mov  @StringTop, R0

    NextString:
    ; The variables get their strings' new addresses.
    c    @ValueStackLimit, R0
    jhe  Enough
    clr  R1
    mov  R0, R3
    bl   @ConsoleReadVdp
    swpb R1
    s    R1, R0
    mov  R0, R3
    ai   R3, -3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R1
    jeq  NextLower
    mov  R0, R6
    bl   @ConsoleWriteVdpWord

    NextLower:
    ai   R0, -4
    jmp  NextString

    Enough:
    b    @2(R12)

    Failed:
    mov  *R12, R12
    b    *R12

    ToMemoryFull:
    b    @PushValue::MemoryFull
.endproc

;; Makes room for a string under the others. A string has the address of the word with its address before it, or 0, then
;; its length, its characters and the length again.
;; In: StringSize = the string's length
;; Out: NewString = the address of the first character
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R12
.proc GetStringSpace
    mov  @StringSize, R0
    mov  R11, R12
    c    *R0+, *R0+
    mov  @ValueStackLimit, R1
    s    R0, R1
    mov  @ValueStack, R2

    ; There has to be room for eight more entries of the value stack.
    ai   R2, 8 * NUMBER_SIZE
    c    R1, R2
    jh   Enough
    bl   @CollectStrings
    mov  @ValueStack, R2
    ai   R2, 8 * NUMBER_SIZE
    mov  @StringSize, R0
    c    *R0+, *R0+
    mov  @ValueStackLimit, R1
    s    R0, R1
    c    R1, R2
    jle  GetRoom::ToMemoryFull

    Enough:
    ai   R0, -4
    movb @R0_LOW, R1
    bl   @WriteVdpIndirect
    .dbyt ValueStackLimit
    s    R0, @ValueStackLimit
    mov  @ValueStackLimit, @NewString
    dec  @ValueStackLimit
    bl   @WriteVdpIndirect
    .dbyt ValueStackLimit
    dect @ValueStackLimit
    clr  R6
    mov  @ValueStackLimit, R1
    bl   @ConsoleWriteVdpWord
    dec  @ValueStackLimit
    b    *R12
.endproc

;; Moves the strings together to the highest addresses, without those that belong to nobody.
;; Out: StringTop, ValueStackLimit = the strings' new place
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7
.proc CollectStrings
    mov  R11, R7

    ; From the highest one down: R5 is the next one's end, and R0 the free address for it.
    mov  @SymbolsEnd, R0
    mov  @StringTop, R5
    mov  R0, @StringTop
    inc  R5

    NextString:
    dec  R5
    c    @ValueStackLimit, R5
    jl   String
    mov  R0, @ValueStackLimit
    b    *R7

    String:
    mov  R5, R2
    mov  R5, R3
    bl   @ConsoleReadVdp
    movb R1, R6
    srl  R6, 8
    s    R6, R5
    ai   R5, -3
    mov  R5, R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R1
    jeq  NextString
    c    *R6+, *R6+
    mov  R2, R3

    ; The length after it, the characters, the length and the owner's word go up.
    mov  R0, R4

    NextByte:
    bl   @ConsoleReadVdp
    bl   @WriteVdpIndirect::WriteVdp
    dec  R3
    dec  R4
    dec  R6
    jgt  NextByte
    andi R4, $FFFF - VDP_WRITE - VDP_REGISTER
    mov  R4, R0
    inc  R4
    mov  R4, R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R3, R6
    ai   R6, 3
    bl   @ConsoleWriteVdpWord
    jmp  NextString
.endproc

;; A string in quotes in the program.
.proc StringConstant
    swpb R8
    mov  R8, @StringLength
    mov  R8, @StringSize
    swpb R8
    bl   @GetStringSpace
    li   R0, TEMPORARY_STRING
    li   R1, Fac
    mov  R0, *R1+
    movb @Execute::AfterStatement + 1, *R1+ ; $65
    movb R0, *R1+
    mov  @NewString, *R1
    mov  @StringSize, R2
    jeq  Copied

    ; The characters come from the program.
    mov  *R1, R4
    mov  @ProgramPointer, R3
    movb @RunsInRam, R0
    jne  FromRam

    NextFromVdp:
    bl   @ConsoleReadVdp
    bl   @WriteVdpIndirect::WriteVdp
    inc  R3
    inc  R4
    dec  R2
    jne  NextFromVdp
    jmp  Copied

    FromRam:
    movb @R4_LOW, *R15
    ori  R4, VDP_WRITE
    movb R4, *R15

    NextFromRam:
    movb *R3+, @VdpWriteData
    dec  R2
    jne  NextFromRam

    Copied:
    a    @StringLength, @ProgramPointer
    bl   @GetCharacter
    b    @Continue
.endproc

;; Makes a number of an integer, `XML TO_FLOAT`.
;; In: Fac = the integer
;; Out: Fac = the number
;; Uses: R0, R1, R3, R4, R5, R6
;; Also: CIF (TIEA81)
.proc IntegerToFloat
    li   R4, Fac
    mov  *R4, R0
    mov  R4, R6
    clr  *R6+
    clr  *R6+
    mov  R0, R5
    jeq  Return
    abs  R0

    ; The exponent for one digit in base 100, and the digits from the last on.
    li   R3, $40
    clr  *R6+
    clr  *R6
    ci   R0, 100
    jl   OneDigit
    ci   R0, 10000
    jl   TwoDigits
    inc  R3
    mov  R0, R1
    clr  R0
    div  @Hundred, R0                   ; $0064
    movb @R1_LOW, @3(R4)

    TwoDigits:
    inc  R3
    mov  R0, R1
    clr  R0
    div  @Hundred, R0                   ; $0064
    movb @R1_LOW, @2(R4)

    OneDigit:
    movb @R0_LOW, @1(R4)
    movb @R3_LOW, *R4
    inv  R5
    jlt  Return
    neg  *R4

    Return:
    b    *R11
.endproc

;; Where GPL goes after one of its subprograms for CALL: `XML CONTINUE_BASIC` at the start of the third GROM.
SubprogramReturn:
    .dbyt GromContinue

;; The bits of a subprogram's symbol, and of a variable's, whose first bytes these words have.
RunningBit:
    .dbyt SYMBOL_RUNS * $100

FunctionBit:
    .dbyt SYMBOL_FUNCTION * $100

SharedBit:
    .dbyt SYMBOL_SHARED * $100

;; CALL: finds the subprogram, and gives it its arguments.
;; Entry: Missing = has GPL look for it on the cards; Stop = stops with the error in R0; Defined = one of the program's;
;; ToSyntaxError, ToArgumentError = stops; ArgumentDone = the value of an argument is assigned; CheckNext = looks at the
;; token after an argument; GoAfterLast = after the last argument
.proc StatementCall
    bl   @GetCharacter
    movb R8, @NameLength
    movb R8, R4
    srl  R4, 8

    ; The name goes to <Fac>, for the console's search. From the memory expansion it goes to VDP RAM first.
    mov  @ProgramPointer, R0
    movb @RunsInRam, R1
    jeq  InVdp
    mov  R0, R5
    li   R0, CrunchBuffer
    mov  R4, R3
    movb @R0_LOW, *R15
    ori  R0, VDP_WRITE
    movb R0, *R15

    NextCharacter:
    movb *R5+, @VdpWriteData
    dec  R3
    jne  NextCharacter

    InVdp:
    a    R4, @ProgramPointer
    li   R1, Fac
    movb @R0_LOW, *R15
    andi R0, $FFFF - VDP_WRITE - VDP_REGISTER
    movb R0, *R15
    nop

    NextOfName:
    movb @VdpReadData, *R1+
    dec  R4
    jne  NextOfName
    mov  @FirstSubprogram, R4
    jeq  Missing
    bl   @ConsoleFindSymbolFrom
    .dbyt Missing
    bl   @GetCharacter

    ; The symbol says whether the subprogram runs already, and whether it is GPL's.
    mov  R4, R3
    bl   @ConsoleReadVdp
    jlt  Recursive
    sla  R1, 1
    jlt  InGpl
    movb @ProgramRuns, R11
    jne  Defined
    li   R0, ERROR_PROGRAM_ONLY
    jmp  Stop

    InGpl:
    ; GPL's subprogram drops one address from its stack at the end, and returns to the next one.
    inct R9
    mov  @SubprogramReturn, *R9+        ; $A000
    mov  R13, *R9
    ai   R3, SYMBOL_VALUE
    bl   @ReadVdpWordIndirect::ReadVdpWord
    movb R1, @GROM_ADDRESS(R13)
    swpb R1
    movb R1, @GROM_ADDRESS(R13)
    bl   @ConsoleSaveState
    b    @ConsoleClearCondition

    Defined:
    li   R4, CalledSymbol
    mov  R3, R1
    bl   @WriteVdpWord
    mov  R3, R12
    clr  @ValueType

    ; Room for an entry, which the end of the arguments fills.
    bl   @PushValue
    mov  R12, R4
    mov  R4, R7
    ai   R7, SYMBOL_VALUE
    mov  R7, R3

    ; The symbol has the parameters' symbols, up to a 0.
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R1
    jeq  GoCheckEnd
    ci   R8, TOKEN_LEFT_PARENTHESIS * $100
    jne  ToArgumentError
    jmp  Argument

    Recursive:
    li   R0, ERROR_RECURSIVE
    jmp  Stop

    Missing:
    li   R0, REQUEST_SUBPROGRAM

    Stop:
    b    @SyntaxError::Stop

    GoSyntaxError:
    jmp  ToSyntaxError

    ArgumentDone:
    bl   @PopToArg
    mov  @Arg + 4, R7
    inct R7

    CheckNext:
    ci   R8, TOKEN_RIGHT_PARENTHESIS * $100
    jeq  GoAfterLast
    ci   R8, TOKEN_COMMA * $100
    jne  ToSyntaxError

    Argument:
    ; A variable, a whole array or an element alone is shared with the subprogram. Everything else is an expression,
    ; whose value is copied.
    mov  @ProgramPointer, @BasicError
    bl   @GetCharacter
    jlt  Expression
    mov  R7, R12
    bl   @ReadName
    bl   @ConsoleReadVdpIndirect
    .dbyt Fac
    mov  R12, R7
    czc  @FunctionBit, R1               ; $4000
    jne  Expression
    ci   R8, TOKEN_LEFT_PARENTHESIS * $100
    jne  CheckAlone
    bl   @GetCharacter
    ci   R8, TOKEN_RIGHT_PARENTHESIS * $100
    jeq  AfterArray
    ci   R8, TOKEN_COMMA * $100
    jne  GoElement

    NextComma:
    ; A whole array: ( with commas, and ).
    bl   @GetCharacter
    bl   @CheckStatementEnd
    jeq  ToSyntaxError
    ci   R8, TOKEN_COMMA * $100
    jeq  NextComma
    ci   R8, TOKEN_RIGHT_PARENTHESIS * $100
    jeq  AfterArray

    ToSyntaxError:
    b    @SyntaxError

    GoCheckEnd:
    b    @EnterSubprogram::CheckEnd

    GoAfterLast:
    b    @EnterSubprogram

    ToArgumentError:
    b    @EnterSubprogram::ArgumentError

    GoElement:
    b    @Element

    ToCheckNext:
    jmp  CheckNext

    AfterArray:
    bl   @GetCharacter

    CheckAlone:
    ci   R8, TOKEN_COMMA * $100
    jeq  Shared
    ci   R8, TOKEN_RIGHT_PARENTHESIS * $100
    jne  Expression

    Shared:
    bl   @ConsoleReadVdpIndirect
    .dbyt Fac

    ; The kind and the number of subscripts have to be the same as the parameter's.
    movb R1, R2
    bl   @GetParameter
    movb R2, R1
    andi R1, SYMBOL_KIND * $100
    mov  R6, R0
    andi R0, SYMBOL_KIND * $100
    c    R1, R0
    jne  ToArgumentError
    soc  @SharedBit, R6                 ; $2000
    movb R6, R1
    mov  R5, R4
    bl   @WriteVdpIndirect::WriteVdp
    andi R4, $FFFF - VDP_WRITE - VDP_REGISTER
    mov  @Fac, R1
    ai   R1, SYMBOL_VALUE
    andi R6, (SYMBOL_STRING | SYMBOL_DIMENSIONS) * $100
    andi R2, SYMBOL_SHARED * $100
    jeq  OwnValue

    ; A parameter of the subprogram that calls has the value's address itself.
    mov  R1, R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    movb R6, R6
    jne  PutAddress
    movb @RamTop, R2
    jeq  PutAddress
    mov  R1, R3
    bl   @ReadRamWordIndirect::ReadRamWord
    jmp  PutAddress

    OwnValue:
    movb R6, R6
    jne  PutAddress
    movb @RamTop, R2
    jeq  PutAddress
    mov  R1, R3
    bl   @ReadVdpWordIndirect::ReadVdpWord

    PutAddress:
    ; R1 is the value's address: a number's is in the memory expansion, if there is one.
    ai   R4, SYMBOL_VALUE
    movb R6, R6
    jne  PutInVdp
    movb @RamTop, R6
    jeq  PutInVdp
    mov  R1, R6
    mov  R4, R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R4
    mov  R6, R1
    bl   @WriteRamWord
    jmp  ToCheckNext

    PutInVdp:
    bl   @WriteVdpWord
    jmp  ToCheckNext

    Expression:
    mov  @BasicError, @ProgramPointer
    mov  R7, @StringAddress
    clr  @ValueType

    Evaluate:
    ; The parameter's place in the list, on the stack, is below the value.
    bl   @GetCharacter
    bl   @ParseSecond

    End:
    .dbyt TOKEN_RIGHT_PARENTHESIS * $100 | TYPE_SUBPROGRAM
    bl   @PopToArg
    a    @PushValue::Sixteen + 2, @ValueStack ; $0010
    bl   @PushValue

    ; The parameter is a variable of its own.
    mov  @Arg + 4, R7
    bl   @GetParameter
    mov  R5, @Fac
    bl   @FindValue
    s    @PushValue::Sixteen + 2, @ValueStack ; $0010
    bl   @PushValue
    a    @StatementFor::OneEntry + 2, @ValueStack ; $0008
    bl   @PopValue
    bl   @AssignValue
    b    @ArgumentDone
.endproc

;; An element of an array as an argument, for <StatementCall>: shared with the subprogram when nothing follows it.
.proc Element
    dec  @ProgramPointer
    li   R11, ValueType
    clr  *R11+
    mov  R7, *R11+
    mov  @BasicError, *R11
    bl   @PushValue
    li   R8, TOKEN_LEFT_PARENTHESIS * $100
    mov  @Fac, @Scratchpad
    bl   @FindValue
    ci   R8, TOKEN_COMMA * $100
    jeq  Shared
    ci   R8, TOKEN_RIGHT_PARENTHESIS * $100
    jeq  Shared

    ; It was the start of an expression.
    bl   @PopValue
    mov  @StringLength, @ProgramPointer
    jmp  StatementCall::Evaluate

    Shared:
    bl   @PopToArg
    mov  @Arg + 4, R7
    bl   @GetParameter
    bl   @ConsoleReadVdpIndirect
    .dbyt Scratchpad
    andi R1, (SYMBOL_STRING | SYMBOL_FUNCTION) * $100
    cb   R6, R1
    jne  EnterSubprogram::Checked
    socb @SharedBit, R1                 ; $20
    mov  R5, R4
    bl   @WriteVdpIndirect::WriteVdp
    andi R4, $FFFF - VDP_WRITE - VDP_REGISTER
    mov  @Fac, R1
    movb R6, R6
    jlt  StatementCall::PutAddress
    mov  @StringAddress, R1
    jmp  StatementCall::PutAddress
.endproc

;; Goes to the subprogram after its arguments, for <StatementCall>.
;; Entry: CheckEnd = the token after ) is there; Checked = stops unless the status says equal; ArgumentError =
;; stops
.proc EnterSubprogram
    bl   @GetCharacter

    CheckEnd:
    bl   @CheckStatementEnd

    Checked:
    jne  ArgumentError
    mov  R7, R3
    inct R7
    mov  R7, @Fac
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R1
    jne  ArgumentError

    ; Two entries of the stack keep where the program goes on: the place, the line and the symbols, then the
    ; subprogram's symbol, some flags and <LastCall>.
    bl   @PushValue
    s    @StatementFor::OneEntry + 2, @ValueStack ; $0008
    bl   @PopToArg
    li   R12, Fac
    mov  R12, R1
    mov  *R12, @Arg + 2
    li   R0, ProgramPointer
    mov  *R0+, *R1+
    mov  *R0+, *R1+
    mov  @SymbolTable, *R1+
    li   R3, OuterSymbols
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, @StringLength
    bl   @PushValue
    mov  R12, R4
    mov  @Arg, *R4+
    movb @StatementCall::End + 1, *R4+    ; $6A
    movb @BasicFlags, R2
    andi R2, (FLAG_NO_WARNING | FLAG_STOP_WARNING) * $100
    movb R2, *R4+
    mov  @LastCall, @StringLength
    bl   @PushValue
    mov  @ValueStack, @LastCall

    ; The subprogram's symbol has its place, its line and its symbols after the parameters.
    li   R0, ProgramPointer
    movb @Arg + 3, *R15
    li   R1, VdpReadData
    movb @Arg + 2, *R15
    li   R4, 4

    NextByte:
    movb *R1, *R0+
    dec  R4
    jne  NextByte
    movb *R1, @SymbolTable
    li   R4, OuterSymbols
    movb *R1, @SymbolTable + 1
    mov  @SymbolTable, R1
    bl   @WriteVdpWord
    clr  @BasicError

    ; The subprogram runs now, and its SUB is skipped.
    bl   @GetCharacter
    li   R3, CalledSymbol
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R3
    bl   @ConsoleReadVdp
    socb @RunningBit, R1                ; $80
    mov  R3, R4
    bl   @WriteVdpIndirect::WriteVdp
    b    @SkipStatement

    ArgumentError:
    li   R0, ERROR_ARGUMENT_LIST
    jmp  StatementSubend::Stop
.endproc

;; Gets a subprogram's parameter ready for a new value.
;; In: R7 = its place in the subprogram's list
;; Out: R5 = the parameter's symbol; R6 = the symbol's first word, without <SYMBOL_SHARED>; R7 = the next place
;; Uses: R1, R3, R4, R12
.proc GetParameter
    mov  R11, R12
    mov  R7, R3
    inct R7
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R3
    jeq  EnterSubprogram::ArgumentError
    mov  R1, R4
    mov  R1, R5
    bl   @ReadVdpWordIndirect::ReadVdpWord
    coc  @SharedBit, R1                 ; $2000
    jeq  WasShared
    mov  R1, R6
    jlt  String
    b    *R12

    String:
    ; Its old string belongs to nobody from now on.
    ai   R3, SYMBOL_VALUE
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R4
    jeq  Return
    clr  R1
    ai   R4, -3
    bl   @WriteVdpWord
    mov  R3, R4

    ClearValue:
    clr  R1
    bl   @WriteVdpWord
    b    *R12

    WasShared:
    andi R1, $FFFF - SYMBOL_SHARED * $100
    bl   @WriteVdpIndirect::WriteVdp
    ai   R4, SYMBOL_VALUE
    mov  R1, R6
    jlt  ClearValue

    Return:
    b    *R12
.endproc

;; SUBEND and SUBEXIT: goes back to the statement after CALL.
.proc StatementSubend
    mov  @LastCall, R5
    jeq  NotInSubprogram
    c    R5, @ValueStack
    jh   NotInSubprogram

    NextEntry:
    ; What the subprogram has left on the stack goes.
    bl   @PopValue
    cb   @ValueType, @StatementCall::End + 1 ; $6A
    jne  NextEntry
    li   R12, Fac
    mov  R12, R0
    mov  *R0+, R3
    bl   @ConsoleReadVdp
    szcb @RunningBit, R1                ; $80
    mov  R3, R4
    bl   @WriteVdpIndirect::WriteVdp
    mov  *R0+, R1
    movb @BasicFlags, R4
    andi R4, ($FF - (FLAG_NO_WARNING | FLAG_STOP_WARNING)) * $100
    socb @R1_LOW, R4
    movb R4, @BasicFlags
    inct R0
    mov  *R0+, @LastCall
    bl   @PopValue
    mov  R12, R0
    li   R1, ProgramPointer
    mov  *R0+, *R1
    dec  *R1+
    mov  *R0+, *R1+
    mov  *R0+, @SymbolTable
    mov  *R0+, R1
    li   R4, OuterSymbols
    bl   @WriteVdpWord
    bl   @GetCharacter
    b    @CheckEnd

    NotInSubprogram:
    li   R0, ERROR_NOT_IN_SUBPROGRAM

    Stop:
    b    @SyntaxError::Stop
.endproc

;; Finds the subprograms that the program calls, after the scan of it: its own ones, or GPL's, which get a symbol then.
;; In: $830A = the names after CALL, a list like the symbols
;; Out: R3 = 0, or <RESULT_MEMORY_FULL>
.proc ResolveCalls
    inct R9
    mov  R11, *R9
    mov  @Scratchpad + $0A, R5
    jeq  Resolved

    NextCall:
    mov  @FirstSubprogram, R6

    NextSubprogram:
    jeq  AfterCall
    mov  R6, R3
    inc  R3
    bl   @ConsoleReadVdp
    srl  R1, 8
    mov  R1, R4
    ai   R3, 3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R7
    mov  R1, @ProgramPointer
    mov  R5, R3
    inc  R3
    bl   @ConsoleReadVdp
    cb   R1, @R4_LOW
    jne  Different
    mov  R4, R0
    ai   R3, 3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R3

    NextCharacter:
    bl   @ConsoleReadVdp
    bl   @GetCharacter::FromVdp
    cb   R1, R8
    jne  Different
    inc  R3
    dec  R0
    jne  NextCharacter

    ; A name that was found gets $FF as its first byte.
    mov  R5, R4
    seto R1
    bl   @WriteVdpIndirect::WriteVdp

    AfterCall:
    mov  R5, R3
    inct R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R5
    jeq  CheckGpl
    jne  NextCall

    Different:
    mov  R6, R3
    inct R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R6
    jmp  NextSubprogram

    Resolved:
    clr  R3

    Return:
    mov  *R9, R11
    dect R9
    b    *R11

    NoRoom:
    li   R3, RESULT_MEMORY_FULL
    jmp  Return

    CheckGpl:
    ; What is left is looked for among GPL's subprograms.
    mov  @Scratchpad + $0A, R5

    NextName:
    mov  R5, R3
    jeq  Resolved
    bl   @ConsoleReadVdp
    jeq  NotFound

    AfterName:
    inct R3
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, R5
    jne  NextName
    jmp  Resolved

    NotFound:
    li   R7, GromSubprograms
    mov  R5, R3
    inc  R3
    bl   @ConsoleReadVdp
    srl  R1, 8
    mov  R1, R0
    clr  R10
    ai   R3, 3

    NextInGpl:
    ; An entry has the next one's address, the name's length, the name, and the start.
    movb R7, @GROM_ADDRESS(R13)
    swpb R7
    movb R7, @GROM_ADDRESS(R13)
    swpb R7
    movb *R13, R8
    movb *R13, @R8_LOW
    inct R7
    movb R7, @GROM_ADDRESS(R13)
    swpb R7
    movb R7, @GROM_ADDRESS(R13)
    swpb R7
    movb *R13, @R10_LOW

    CompareLengths:
    c    R0, R10
    jeq  SameLength

    AfterEntry:
    mov  R8, R7
    jne  NextInGpl
    mov  R5, R3
    jmp  AfterName

    SameLength:
    bl   @ReadVdpWordIndirect::ReadVdpWord
    movb @R1_LOW, *R15
    nop
    movb R1, *R15

    NextOfName:
    cb   *R13, @VdpReadData
    jne  AfterEntry
    dec  R10
    jne  NextOfName

    ; The new symbol, from <ValueType> on.
    li   R12, ValueType
    mov  R0, *R12
    soc  @FunctionBit, *R12+            ; $4000
    mov  @FirstSubprogram, *R12+
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, *R12+
    movb *R13, *R12+
    nop
    movb *R13, *R12+
    mov  R5, *R12
    movb @RunsInRam, R6
    jne  CopyName
    movb @ProgramRuns, R6
    jne  MakeSymbol

    CopyName:
    ; The name is on the value stack or in a typed line, where it doesn't stay, so that the symbol needs its own copy.
    mov  R0, @Fac
    bl   @GetRoom
    .dbyt NoRoom
    mov  @StringLength, R3
    s    @Fac, @SymbolsEnd
    mov  @SymbolsEnd, R4
    inc  R4
    mov  R4, @StringLength
    mov  @Fac, R2

    NextByte:
    bl   @ConsoleReadVdp
    bl   @WriteVdpIndirect::WriteVdp
    inc  R3
    inc  R4
    dec  R2
    jne  NextByte

    MakeSymbol:
    mov  @StatementFor::OneEntry + 2, @Fac ; $0008
    bl   @GetRoom
    .dbyt NoRoom
    s    @StatementFor::OneEntry + 2, @SymbolsEnd ; $0008
    mov  @SymbolsEnd, R0
    inc  R0
    mov  R0, @FirstSubprogram
    li   R1, ValueType
    movb @R0_LOW, *R15
    ori  R0, VDP_WRITE
    movb R0, *R15
    li   R0, VdpWriteData
    li   R3, NUMBER_SIZE

    NextOfSymbol:
    movb *R1+, *R0
    dec  R3
    jne  NextOfSymbol
    mov  *R1, R3
    b    @AfterName
.endproc

;; Moves the screen up by a row, and clears the last one, `XML SCROLL_SCREEN`.
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
;; Also: SCROLL (TIEA81)
.proc ScrollScreen
    li   R12, InputRow
    li   R10, SCREEN_COLUMNS
    clr  R9
    mov  R11, R6
    bl   @CopyInVdp
    li   R5, VdpWriteData
    li   R4, InputRow
    li   R1, EDGE * $100 | BLANK
    li   R2, SCREEN_COLUMNS - 4
    bl   @WriteVdpIndirect::WriteVdp
    movb R1, *R5
    swpb R1

    NextBlank:
    movb R1, *R5
    dec  R2
    jne  NextBlank
    swpb R1
    movb R1, *R5
    movb R1, *R5
    b    *R6
.endproc

;; Copies bytes in VDP RAM, twelve at a time in the registers from R0 to R5.
;; In: R9 = to; R10 = from; R12 = how many
;; Uses: R0, R1, R2, R3, R4, R5, R7, R8, R9, R10, R12
.proc CopyInVdp
    clr  R8
    movb @R10_LOW, *R15
    stwp R7
    movb R10, *R15

    NextRead:
    movb @VdpReadData, *R7+
    inc  R10
    inc  R8
    dec  R12
    jeq  Write
    ci   R8, 12
    jlt  NextRead

    Write:
    movb @R9_LOW, *R15
    ori  R9, VDP_WRITE
    movb R9, *R15
    stwp R7

    NextWrite:
    movb *R7+, @VdpWriteData
    inc  R9
    dec  R8
    jne  NextWrite
    mov  R12, R12
    jne  CopyInVdp
    b    *R11
.endproc

;; Things for LIST, PRINT and others, `XML DO_SCREEN`. The byte after it says which: 0 is <FindWord>, 1 <PutBlanks>, 2
;; <PutCharacters>, and 3 clears a part of the memory expansion, whose address and length are in the scratchpad words
;; that the next two bytes name.
.proc DoScreenTask
    movb *R13, R0
    srl  R0, 8
    jeq  FindWord
    dec  R0
    jeq  PutBlanks
    dec  R0
    jeq  PutCharacters
    li   R1, Scratchpad
    mov  R1, R2
    ab   *R13, @R1_LOW
    mov  *R1, R1
    ab   *R13, @R2_LOW
    mov  *R2, R2
    clr  R0

    NextByte:
    movb R0, *R1+
    dec  R2
    jne  NextByte
    b    *R11
.endproc

;; Puts characters on the screen or in a file's record.
;; In: StringAddress = the characters; $8302 = how many; $8308 = to; $8317 = what is added to them
;; Out: StringAddress, $8308 = the places after them; $8302 = 0
;; Entry: Finish = saves the place in R4; Return = returns to the address in R5
.proc PutCharacters
    mov  R11, R5
    movb @Scratchpad + 2, R0
    jeq  Return
    srl  R0, 8
    mov  @Scratchpad + 8, R4
    mov  @StringAddress, R3

    NextCharacter:
    bl   @ConsoleReadVdp
    ab   @Scratchpad + $17, R1
    bl   @WriteVdpIndirect::WriteVdp
    inc  R3
    inc  R4
    dec  R0
    jne  NextCharacter
    mov  R3, @StringAddress

    Finish:
    movb R0, @Scratchpad + 2

    NoWriteBit:
    andi R4, $FFFF - VDP_WRITE
    mov  R4, @Scratchpad + 8

    Return:
    b    *R5
.endproc

;; Puts blanks up to a column.
;; In: $8303 = the column; $8306 = the column where it starts; $8308 = to; $8317 = <SCREEN_OFFSET>, or 0 for a file,
;;   whose block is at $8304
;; Out: $8306 = the new column; $8308 = the place after them
.proc PutBlanks
    mov  R11, R5
    movb @Scratchpad + 3, R2
    jne  HasColumn
    cb   R2, @Scratchpad + 6
    jne  Count
    b    *R5

    HasColumn:
    cb   R2, @Scratchpad + 6
    jle  PutCharacters::Return

    Count:
    sb   @Scratchpad + 6, R2
    ab   R2, @Scratchpad + 6
    movb @Scratchpad + $17, R0
    jne  Screen

    ; A file of the internal format gets bytes of 0 in place of blanks.
    mov  @Scratchpad + 4, R3
    ai   R3, FILE_FLAGS
    clr  R1
    bl   @ConsoleReadVdp
    andi R1, PAB_INTERNAL * $100
    jne  CharacterKnown

    Screen:
    ai   R0, ' ' * $100

    CharacterKnown:
    srl  R2, 8
    mov  @Scratchpad + 8, R4
    movb R0, R1

    NextBlank:
    bl   @WriteVdpIndirect::WriteVdp
    inc  R4
    dec  R2
    jne  NextBlank
    movb R2, @Scratchpad + 3
    jmp  PutCharacters::Finish
.endproc

;; Finds the word of a token in GROM, for LIST.
;; In: Fac = <LanguageWords> there; CurrentToken = the token
;; Out: $8352 = the word's address; StringAddress = its length; Fac = the token in the first byte
.proc FindWord
    mov  R11, R12
    bl   @PushGromAddress
    mov  @Fac, R0
    movb @CurrentToken, R8
    li   R1, 1

    NextList:
    ; The words of a list have the same length, R1.
    movb R0, @GROM_ADDRESS(R13)
    movb @R0_LOW, @GROM_ADDRESS(R13)
    movb *R13, R3
    movb *R13, @R3_LOW

    NextWord:
    a    R1, R3
    movb R3, @GROM_ADDRESS(R13)
    movb @R3_LOW, @GROM_ADDRESS(R13)
    movb *R13, R4
    movb *R13, R5
    cb   R4, R8
    jeq  Found
    inc  R3
    cb   R5, @PutCharacters::NoWriteBit + 3 ; $FF
    jne  NextWord
    inct R0
    inc  R1
    jmp  NextList

    Found:
    s    R1, R3
    mov  R3, @Fac + 8
    mov  R1, @StringAddress
    movb R8, @Fac
    bl   @PopGromAddress
    b    *R12
.endproc

;; Reads through the program before it runs, `XML SCAN_PROGRAM`: names need symbols, and FOR and NEXT have to match. It
;; returns to GPL for the names, and for the statements that GPL has a routine for: behind the address that
;; <BasicServices> has meanwhile, by a number of <Ti99ExtendedBasic.asm>'s table.
;;
;; The byte after the instruction says what to do: 0 starts the scan, 1 goes on after GPL did its part, and 2 scans a
;; typed line.
;; Entry: CheckLine = looks for the next line; End = the program's end; Then = goes on with a statement after THEN or
;; ELSE; Statement = with the next one; NextToken = with the next token; Exit = returns to GPL with R3
.proc ScanProgram
    movb *R13, R0
    bl   @PushGromAddress
    bl   @ConsoleLoadState
    srl  R0, 8
    jeq  Start
    dec  R0
    jeq  ToCheckToken
    mov  *R9, @BasicServices
    jmp  FindStatement

    Start:
    ; The table is three bytes farther for this one.
    a    @Execute::Statement + 2, *R9   ; $0003
    mov  *R9, @BasicServices
    clr  @DataPointer

    CheckLine:
    c    @Scratchpad + $12, @LinePointer
    jne  NextLine

    End:
    movb @Scratchpad + $17, R0
    jne  ToOpenLoops
    movb @Scratchpad + $16, R0

    FlagShift:
    sla  R0, 4
    jlt  InSubprogram

    Resolve:
    li   R0, SCAN_STACK * $100
    movb R0, @SubroutineStack
    bl   @ResolveCalls
    b    @Exit

    InSubprogram:
    ; After the last SUBEND, the program's own symbols are used again.
    sla  R0, 4
    jnc  NoSubend
    li   R3, ProgramSymbols
    bl   @ReadVdpWordIndirect::ReadVdpWord
    mov  R1, @SymbolTable
    jmp  Resolve

    NoSubend:
    li   R3, RESULT_NO_SUBEND
    jmp  ToExit

    NextLine:
    s    @Less::Greater + 2, @LinePointer ; $0004
    movb @RamTop, R0
    jne  FromRam
    bl   @ReadVdpWordIndirect
    .dbyt LinePointer
    jmp  SetLine + 2

    FromRam:
    bl   @ReadRamWordIndirect

    SetLine:
    .dbyt LinePointer
    mov  R1, @ProgramPointer
    szcb @FlagShift + 1, @Scratchpad + $16 ; $40

    Statement:
    ; !@P- turns this scan off up to !@P+, so that only comments are looked at.
    bl   @GetCharacter
    li   R3, AcceptsAgain
    bl   @ConsoleReadVdp
    jeq  SwitchedOff
    szcb @StatementBits + 1, @Scratchpad + $16 ; $94

    ; After SUBEND only a few statements can follow, up to the next SUB.
    movb @Scratchpad + $16, R0
    sla  R0, 8
    jnc  FindStatement
    movb R8, R8
    jlt  CheckAllowed

    AfterSubprogram:
    li   R3, RESULT_AFTER_SUBPROGRAM
    jmp  ToExit

    CheckAllowed:
    seto R6

    NextAllowed:
    inc  R6
    cb   R8, @AllowedTable(R6)
    jh   NextAllowed
    jl   AfterSubprogram

    FindStatement:
    clr  R6

    NextStatement:
    ; A word has the token, and what to do: more than $80 is for GPL, and else it is from <Routines> on.
    mov  @ScanRoutines(R6), R3
    cb   R3, R8
    jeq  Found
    jh   CheckToken
    inct R6
    ci   R6, AllowedTable - ScanRoutines
    jne  NextStatement

    ToCheckToken:
    jmp  CheckToken

    Found:
    sla  R3, 8
    jlt  ToGpl
    swpb R3

    Go:
    b    @Routines(R3)

    ToGpl:
    b    @GplNumber

    ToOpenLoops:
    b    @OpenLoops

    Remark:
    movb @ProgramRuns, R0
    jeq  End

    CheckSwitch:
    ; !@P+ and !@P-.
    bl   @GetCharacter
    ci   R8, '@' * $100
    jne  CheckLine
    bl   @GetCharacter
    ci   R8, 'P' * $100
    jeq  ItIsP
    ci   R8, 'p' * $100
    jne  CheckLine

    ItIsP:
    bl   @GetCharacter
    ci   R8, '+' * $100
    jeq  SwitchOn
    ci   R8, '-' * $100
    jne  CheckLine
    li   R1, $0000

    SetSwitch:
    li   R4, AcceptsAgain
    bl   @WriteVdpIndirect::WriteVdp
    jmp  CheckLine

    SwitchOn:
    li   R1, $FF00
    jmp  SetSwitch

    SwitchedOff:
    ci   R8, TOKEN_TAIL_REMARK * $100
    jeq  CheckSwitch
    b    @CheckLine

    Routines:
    jmp  Remark

    EndOfLine:
    movb @ProgramRuns, R0
    jeq  ToEnd
    b    @CheckLine

    ToEnd:
    b    @End

    If:
    socb @FlagShift + 1, @Scratchpad + $16 ; $40

    ProgramOnly:
    movb @ProgramRuns, R0
    jne  NextToken

    NotInProgram:
    li   R3, RESULT_PROGRAM_ONLY

    ToExit:
    jmp  Exit

    Data:
    ; The first DATA is where READ starts.
    movb @DataPointer, R0
    jne  Image
    mov  @LinePointer, @Scratchpad + $36
    mov  @ProgramPointer, @DataPointer

    Image:
    movb @ProgramRuns, R0
    b    @CheckLine

    ToNotInProgram:
    jmp  NotInProgram

    For:
    ; The word of <ScanFlags> counts the open loops in its second byte. FOR and NEXT can't be after THEN.
    inc  @Scratchpad + $16
    movb @Scratchpad + $16, R0
    andi R0, SCAN_THEN * $100
    jeq  NextToken

    SyntaxError:
    li   R3, RESULT_SYNTAX_ERROR
    jmp  Exit

    Next:
    mov  @Scratchpad + $16, R0
    andi R0, SCAN_THEN * $100 | $FF
    movb R0, R0
    jne  SyntaxError
    dec  R0
    movb @R0_LOW, @Scratchpad + $17
    jeq  NextToken
    jgt  NextToken
    li   R3, RESULT_NO_FOR
    jmp  Exit

    Then:
    movb @Scratchpad + $16, R0
    andi R0, SCAN_THEN * $100
    jeq  SyntaxError

    ToStatement:
    b    @Statement

    CheckToken:
    ; The rest of the statement is only looked at for names.
    ci   R8, TOKEN_STATEMENT_END * $100
    jeq  ToStatement
    ci   R8, TOKEN_TAIL_REMARK * $100
    jeq  EndOfLine
    movb R8, R8
    jeq  EndOfLine
    jgt  Name
    ci   R8, TOKEN_LINE_NUMBER * $100
    jeq  LineNumber
    ci   R8, TOKEN_QUOTED * $100
    jeq  String
    ci   R8, TOKEN_UNQUOTED * $100
    jeq  String
    ci   R8, TOKEN_THEN * $100
    jeq  Then
    ci   R8, TOKEN_ELSE * $100
    jeq  Then

    NextToken:
    bl   @GetCharacter
    jmp  CheckToken

    LineNumber:
    inct @ProgramPointer
    jmp  NextToken

    String:
    bl   @GetCharacter
    swpb R8
    a    R8, @ProgramPointer
    clr  R8
    jmp  NextToken

    OpenLoops:
    li   R3, RESULT_NESTING
    jmp  Exit

    Name:
    li   R3, RESULT_NAME
    jmp  Exit

    GplNumber:
    andi R3, $7F00
    srl  R3, 8

    Exit:
    mov  @BasicServices, *R9
    a    R3, *R9
    bl   @ConsoleSaveState
    bl   @PopGromAddress
    b    @ConsoleClearCondition
.endproc

;; The statements that the scan has a routine for.
ScanRoutines:
    scanentry TOKEN_ELSE, ScanProgram::Then - ScanProgram::Routines
    scanentry TOKEN_STATEMENT_END, ScanProgram::ToStatement - ScanProgram::Routines
    scanentry TOKEN_TAIL_REMARK, ScanProgram::Routines - ScanProgram::Routines
    scanentry TOKEN_IF, ScanProgram::If - ScanProgram::Routines
    scanentry TOKEN_GO, ScanProgram::ProgramOnly - ScanProgram::Routines
    scanentry TOKEN_GOTO, ScanProgram::ProgramOnly - ScanProgram::Routines
    scanentry TOKEN_GOSUB, ScanProgram::ProgramOnly - ScanProgram::Routines
    scanentry TOKEN_RETURN, ScanProgram::ProgramOnly - ScanProgram::Routines
    scanentry TOKEN_DEF, $80 | RESULT_DEF
    scanentry TOKEN_DIM, $80 | RESULT_DIM
    scanentry TOKEN_FOR, ScanProgram::For - ScanProgram::Routines
    scanentry TOKEN_INPUT, ScanProgram::ProgramOnly - ScanProgram::Routines
    scanentry TOKEN_DATA, ScanProgram::Data - ScanProgram::Routines
    scanentry TOKEN_NEXT, ScanProgram::Next - ScanProgram::Routines
    scanentry TOKEN_REM, ScanProgram::EndOfLine - ScanProgram::Routines
    scanentry TOKEN_ON, ScanProgram::ProgramOnly - ScanProgram::Routines
    scanentry TOKEN_CALL, $80 | RESULT_CALL
    scanentry TOKEN_OPTION, $80 | RESULT_OPTION
    scanentry TOKEN_SUB, $80 | RESULT_SUB
    scanentry TOKEN_IMAGE, ScanProgram::Image - ScanProgram::Routines
    scanentry TOKEN_SUBEXIT, $80 | RESULT_SUBEXIT
    scanentry TOKEN_SUBEND, $80 | RESULT_SUBEND
    scanentry TOKEN_LINPUT, ScanProgram::ProgramOnly - ScanProgram::Routines
    scanentry TOKEN_THEN, ScanProgram::Then - ScanProgram::Routines

;; The tokens that a statement after SUBEND can have.
AllowedTable:
    .byte TOKEN_STATEMENT_END
    .byte TOKEN_TAIL_REMARK
    .byte TOKEN_END
    .byte TOKEN_REM
    .byte TOKEN_SUB
    .byte END_OF_WORDS

;; <ReadProgram> with other variables, `XML READ_PROGRAM_AT`: from `Fac + 10` to `Fac + 14`, with the length in `Fac +
;; 12`.
.proc ReadProgramAt
    li   R3, Fac + 12
    li   R2, Fac + 10
    li   R1, Fac + 14
    jmp  ReadProgram::Copy
.endproc

;; Reads bytes from the memory expansion to the scratchpad, `XML READ_PROGRAM`.
;; In: ValueType = from; StringAddress = how many
;; Out: StringLength = the bytes; StringAddress = 0
;; Entry: Copy = with the addresses of these variables in R2, R3 and R1
.proc ReadProgram
    li   R3, StringAddress
    li   R2, ValueType
    li   R1, StringLength

    Copy:
    mov  *R2, R4

    NextByte:
    movb *R4+, *R1+
    dec  *R3
    jne  NextByte
    b    *R11
.endproc

;; <WriteProgram> with other variables, `XML $8D`: to `Scratchpad + 2`, how many in `Scratchpad + 8`, and from the place
;; in <StringSize>.
.proc WriteProgramAt
    li   R3, Scratchpad + 8
    li   R2, Scratchpad + 2
    li   R1, StringSize
    jmp  WriteProgram::Copy
.endproc

;; Writes bytes from the scratchpad to the memory expansion, `XML WRITE_PROGRAM`.
;; In: ValueType = to; StringAddress = how many; StringLength = their place in the scratchpad
;; Out: StringAddress = 0
;; Entry: Copy = with the addresses of these variables in R2, R3 and R1
.proc WriteProgram
    li   R3, StringAddress
    li   R2, ValueType
    li   R1, StringLength

    Copy:
    mov  *R2, R4
    mov  *R1, R1
    ai   R1, Scratchpad

    NextByte:
    movb *R1+, *R4+
    dec  *R3
    jne  NextByte
    b    *R11
.endproc

;; Takes a line's text out of the program, `XML DELETE_TEXT`.
;; In: LinePointer = the line's entry in the line number table
;; Uses: R1, R2, R3, R4, R5, R7, R8, R9
.proc DeleteText
    mov  R11, R8
    inct @LinePointer
    mov  @LinePointer, R3
    mov  @RamTop, R7
    jne  LineInRam
    bl   @ReadVdpWordIndirect::ReadVdpWord
    jmp  GotLine

    LineInRam:
    bl   @ReadRamWordIndirect::ReadRamWord

    GotLine:
    ; The text has its length before it, and one byte more.
    dec  R1
    mov  R1, R3
    mov  R1, R9
    mov  R7, R7
    jne  LengthInRam
    bl   @ConsoleReadVdp
    jmp  GotLength

    LengthInRam:
    movb *R3, R1

    GotLength:
    movb R1, R2
    srl  R2, 8
    inc  R2
    mov  @LastLine, R3

    ; The texts at lower addresses move up, and so their addresses in the table do.
    inc  R3

    NextLine:
    dect R3
    mov  R7, R7
    jne  InRam
    bl   @ReadVdpWordIndirect::ReadVdpWord
    jmp  Compare

    InRam:
    bl   @ReadRamWordIndirect::ReadRamWord

    Compare:
    mov  R1, R5
    dec  R5
    c    R9, R5
    jle  AfterLine
    a    R2, R1
    mov  R3, R4
    mov  R7, R7
    jne  WriteInRam
    bl   @WriteVdpWord
    jmp  AfterLine

    WriteInRam:
    bl   @WriteRamWord

    AfterLine:
    dect R3
    c    R3, @FirstLine
    jne  NextLine

    ; The table moves with them.
    dec  R9
    mov  R9, R3
    mov  R9, R5
    a    R2, R5
    mov  R3, R1
    s    @FirstLine, R1
    inc  R1

    Move:
    bl   @MoveUp::Move
    li   R1, LinePointer
    a    R2, *R1+
    a    R2, *R1+
    a    R2, *R1
    b    *R8
.endproc

;; Moves bytes to a higher address, in the memory expansion or else in VDP RAM, `XML MOVE_UP`.
;; In: Arg = how many; $8306 = the last address to move to; $8300 = the last one from which
;; Uses: R1, R3, R5, R7
;; Entry: Move = with these in R1, R5 and R3
.proc MoveUp
    mov  @Arg, R1
    mov  @Scratchpad + 6, R5
    mov  @Scratchpad, R3

    Move:
    mov  @RamTop, R7
    jne  InRam
    jmp  InVdp

    NextByte:
    dec  R5
    dec  R3

    InVdp:
    movb @R3_LOW, *R15
    movb R3, *R15
    movb @VdpReadData, R7
    movb @R5_LOW, *R15
    ori  R5, VDP_WRITE
    movb R5, *R15
    movb R7, @VdpWriteData
    dec  R1
    jne  NextByte
    b    *R11

    InRam:
    movb *R3, *R5
    dec  R3
    dec  R5
    dec  R1
    jne  InRam
    b    *R11
.endproc

;; Copies bytes from VDP RAM to the CPU's memory, `XML VDP_TO_RAM`.
;; In: ValueType = from; StringLength = to; StringAddress = how many
;; Also: VGWITE (TIEA81)
.proc VdpToRam
    movb @ValueType + 1, *R15
    mov  @StringLength, R2
    movb @ValueType, *R15
    nop

    NextByte:
    movb @VdpReadData, *R2+
    dec  @StringAddress
    jne  NextByte
    b    *R11
.endproc

;; Copies bytes from the CPU's memory to VDP RAM, `XML RAM_TO_VDP`.
;; In: $8358 = to; $8354 = from; $8356 = how many
;; Also: GVWITE (TIEA81)
.proc RamToVdp
    mov  @Fac + 14, R2
    movb @R2_LOW, *R15
    ori  R2, VDP_WRITE
    movb R2, *R15
    mov  @FloatError, R3

    NextByte:
    movb *R3+, @VdpWriteData
    dec  @Fac + 12
    jne  NextByte
    b    *R11
.endproc

Unused6:
    .res 6, 0

Bank1Crc:
    .dbyt $9226                 ; the CRC of the bank, as in <CommonCrc>

; Bank 2 of $7000.
.logicalorg $7000

;; The bits of the format for <NumberToString>, as words.
ShowPlus:
    .dbyt FORMAT_PLUS

ShowExponent:
    .dbyt FORMAT_EXPONENT

LongExponent:
    .dbyt FORMAT_LONG_EXPONENT

;; For the digits of an integer.
PowersOfTen:
    .dbyt 10000
    .dbyt 1000
    .dbyt 100

Ten:
    .dbyt 10
    .dbyt 1

;; Characters for the text. An asterisk fills a field that is too small.
SpaceCharacter:
    .byte ' '

AsteriskCharacter:
    .byte '*'

PointCharacter:
    .byte '.'

ExponentCharacter:
    .byte 'E'

ZeroCharacter:
    .byte '0', 0

; <NumberToString> has these in words of the scratchpad that <SaveScratchpad> has put aside.
;; The FORMAT_ bits of the text, 0 for the shortest one.
TextFormat = ValueStackLimit

;; The places before the point and from the point on, as they were given.
PlacesBefore = NewString
PlacesAfter = StatementStart

;; The digits before and after the point that these leave.
DigitsBefore = ScreenPlace
DigitsAfter = BasicError

;; Makes a text of a number: the shortest one, or for an image of USING.
;; In: Fac = the number; $8355 = the FORMAT_ bits, 0 for the shortest text; $8356 = the places before the point; $8357 =
;;   the places from the point on
;; Out: $8355 = the text's place in the scratchpad; $8356 = its length
;; Entry: Zero = the text for 0; Failed = puts asterisks in the field
.proc NumberToString
    mov  R11, R10
    bl   @SaveScratchpad
    inct R9
    mov  R13, *R9
    li   R6, Fac + 11
    movb *R6+, R0
    srl  R0, 8
    movb *R6+, R1
    srl  R1, 8
    movb *R6+, R2
    srl  R2, 8

    ; A space, and then the sign: - or a space, or + for an image that has one.
    movb @SpaceCharacter, *R6+          ; $20
    li   R3, '-' * $100
    abs  @Fac
    jlt  PutSign
    li   R3, ' ' * $100
    czc  @ShowPlus, R0                  ; $0004
    jeq  PutSign
    li   R3, '+' * $100

    PutSign:
    movb R3, *R6+
    mov  R0, @TextFormat

    ; The shortest text: 0 is an easy one.
    jne  Image
    mov  @Fac, R4
    jne  NotZero
    dec  R6
    li   R4, ' ' * $100 | '0'
    movb R4, *R6+
    movb @R4_LOW, *R6+
    clr  R4
    movb R4, *R6

    SmallText:
    li   R4, $5902

    PutPlace:
    movb R4, @FloatError + 1
    movb @R4_LOW, @Fac + 12
    b    @RestoreScratchpad

    NotZero:
    ; An integer under 10000000000 has all its digits, and no point. Else there are ten digits, without the last zeros.
    bl   @GetExponent
    jlt  Fraction
    ci   R13, 9
    jgt  Fraction
    movb @Fac, @R0_LOW
    ai   R0, Scratchpad
    ai   R0, Fac + 2 - Scratchpad - $40

    NextByte:
    clr  R1
    movb *R0+, R1
    jne  Fraction
    ci   R0, Fac + 8
    jl   NextByte
    clr  R10
    jmp  Rounded

    Fraction:
    li   R1, 5
    ci   R13, 9
    jgt  Round
    ci   R13, -4
    jlt  Round
    c    *R1+, *R1+
    ci   R13, -2
    jgt  Round
    inc  R1
    a    R13, R1

    Round:
    bl   @RoundDigits
    seto R10

    Rounded:
    ; From .00001 on the text is without an exponent, and also for smaller numbers when all the digits fit.
    ci   R13, 9
    jgt  WithExponent
    ci   R13, -6
    jgt  WithoutExponent
    ci   R13, -10
    jlt  WithExponent
    li   R0, Fac + 8
    clr  R1
    li   R3, 4
    a    R7, R3

    NextPair:
    dect R3
    dec  R0
    movb *R0, R1
    jeq  NextPair
    clr  R0
    swpb R1

    Divide:
    div  @Ten, R0                       ; $000A
    mov  R1, R1
    jne  CompareDigits
    dec  R3

    CompareDigits:
    c    R3, R13
    jgt  WithExponent

    WithoutExponent:
    s    R7, R13
    jlt  Small
    li   R4, 3
    a    R13, R4

    PutTenDigits:
    li   R3, 12
    bl   @PutDigits
    bl   @DropZeros::Start
    jmp  ToEnd

    Small:
    seto R0
    s    R13, R0
    bl   @PutPoint
    clr  R4
    jmp  PutTenDigits

    WithExponent:
    li   R3, 8
    li   R4, 3
    s    R7, R4
    bl   @PutDigits
    bl   @DropZeros::Start
    bl   @PutExponent

    ToEnd:
    b    @EndShortest

    Image:
    ; An image: the places for the digits, without that for the sign.
    mov  R1, @PlacesBefore
    mov  R2, @PlacesAfter
    czc  @ShowExponent, R0              ; $0008
    jne  DropPlace
    ci   R3, '-' * $100
    jeq  DropPlace
    czc  @Two, R0
    jeq  PlacesKnown

    DropPlace:
    dec  R1
    jgt  PlacesKnown
    ci   R3, '-' * $100
    jeq  PlacesKnown

    NoPlace:
    clr  R1

    PlacesKnown:
    mov  R1, @DigitsBefore
    jlt  Failed
    dec  R2
    jgt  PutPlaces
    clr  R2

    PutPlaces:
    mov  R2, @DigitsAfter

    ; A field without any digit, or with too few of them, gets asterisks.
    mov  R1, R4
    a    R2, R4
    jeq  Failed
    bl   @GetExponent
    czc  @ShowExponent, R0              ; $0008
    jne  ImageExponent
    c    R13, @DigitsBefore
    jlt  Fits

    Failed:
    b    @EndImage::Failed

    Fits:
    mov  R13, R1
    a    R2, R1
    ci   R1, -1
    jlt  Zero
    bl   @RoundDigits
    s    R7, R13
    jlt  OnlyFraction
    seto R0
    a    @DigitsBefore, R0
    s    R13, R0
    bl   @PutPoint::PutZeros

    PutImage:
    li   R3, 3
    a    R13, R3
    mov  R3, R4
    a    @DigitsAfter, R3
    jmp  PutRest

    OnlyFraction:
    mov  @DigitsAfter, R3
    jeq  Zero
    mov  @DigitsBefore, R0
    inc  R0
    bl   @PutPoint::PutZeros
    mov  R6, R12
    seto R0
    s    R13, R0
    bl   @PutPoint
    a    R13, R3
    ai   R3, 3
    clr  R4

    PutRest:
    bl   @PutDigits
    mov  @PlacesAfter, R0
    jne  ToImageEnd
    movb R0, *R12

    ToImageEnd:
    b    @EndImage

    Zero:
    mov  @DigitsBefore, R0
    inc  R0
    bl   @PutPoint::PutZeros
    mov  R6, R12
    mov  @PlacesAfter, R0
    jeq  CheckExponent
    bl   @PutPoint

    CheckExponent:
    mov  @TextFormat, R0
    czc  @ShowExponent, R0              ; $0008
    jeq  ToImageEnd
    jmp  AddExponent

    ImageExponent:
    mov  @Fac, R5
    jne  NotZeroHere
    clr  R7
    clr  R13
    jmp  Zero

    NotZeroHere:
    a    R2, R1

    ; As many digits before the point as the image has places.
    dec  R1
    bl   @RoundDigits
    mov  @DigitsBefore, R3
    s    R3, R13
    inc  R13
    s    R7, R3
    inct R3
    mov  R3, R4
    a    @DigitsAfter, R3
    bl   @PutDigits
    mov  @PlacesAfter, R0
    jne  AddExponent
    dec  R6

    AddExponent:
    bl   @PutExponent
    jmp  ToImageEnd
.endproc

;; Rounds <Fac> to a number of digits, for the text.
;; In: R1 = the digit; R7, R13 = from <GetExponent>
;; Out: R7, R13 = new ones
.proc RoundDigits
    inct R9
    mov  R11, *R9
    s    R1, R13
    s    R7, R1
    sra  R1, 1
    inct R1
    li   R3, $3100
    sra  R13, 1
    jnc  HasStep
    li   R3, $0400

    HasStep:
    ci   R1, 7
    jgt  Done
    li   R7, Fac
    clr  R12
    movb *R7, R13
    movb R13, R10
    srl  R13, 8
    a    R1, R7
    ab   R3, *R7
    mov  R3, R11
    mov  R10, R4
    li   R10, RoundDigits::Back
    movb @Fac, R5
    srl  R5, 8
    mov  R5, @Fac + 44
    movb R5, @Fac + 43
    mov  R9, R5
    b    @ConsoleRoundAt

    Back:
    ; The digits after the last one are zeros.
    mov  R4, R10
    mov  R11, R3
    mov  R5, R9
    clr  R1
    ci   R7, Fac + 1
    jne  LastPair
    cb   @Fac, R10
    jne  NextPair

    LastPair:
    ci   R3, $0400
    jne  Clear
    clr  R0
    movb *R7, @R1_LOW
    div  @Ten, R0                       ; $000A
    mpy  @Ten, R0                       ; $000A
    movb @R1_LOW, *R7

    NextPair:
    inc  R7

    Clear:
    movb R1, *R7+
    ci   R7, Fac + 8
    jl   Clear

    Done:
    mov  *R9, R11
    dect R9
.endproc

;; Gets a number's exponent.
;; Out: R7 = 1 when the first byte has two digits, or 0; R13 = the exponent for 10; status = R13 compared with 0
.proc GetExponent
    li   R13, $C000
    ab   @Fac, R13
    sra  R13, 7
    clr  R7
    cb   @Fac + 1, @StatementBits
    jlt  Return
    inc  R13
    inc  R7

    Return:
    mov  R13, R13
    b    *R11
.endproc

;; Adds the number's digits to the text.
;; In: R3 = how many places there are at most, plus 1; R4 = the digits before the point, plus 1, or 0 for none; R6 = the
;;   text's end
;; Out: R6 = the new end; R12 = the point's place
;; Entry: Done = returns to the address on the stack
.proc PutDigits
    inct R9
    mov  R11, *R9
    clr  @Fac + 8
    clr  R1
    li   R2, Fac + 1
    bl   @CheckPoint

    NextByte:
    clr  R0

    ; A byte has two digits. The second one is put with <NextByte> as the return address.
    movb *R2+, @R1_LOW
    div  @Ten, R0                       ; $000A
    bl   @PutDigit
    mov  R1, R0
    li   R11, PutDigits::NextByte

    PutDigit:
    ai   R0, '0'
    movb @R0_LOW, *R6+

    CheckPoint:
    dec  R4
    jne  CheckEnd
    mov  R6, R12
    movb @PointCharacter, *R6+          ; $2E

    CheckEnd:
    ci   R6, TextEnd
    jhe  EndText
    dec  R3
    jgt  Return

    EndText:
    movb R3, *R6

    Done:
    mov  *R9, R11
    dect R9

    Return:
    b    *R11
.endproc

;; Adds the exponent to the text: E, the sign, and two or three digits.
;; In: R13 = the exponent; R6 = the text's end
.proc PutExponent
    inct R9
    mov  R11, *R9+
    mov  R12, *R9
    movb @ExponentCharacter, *R6+       ; $45
    li   R0, '-' * $100
    abs  R13
    jlt  PutSign
    li   R0, '+' * $100

    PutSign:
    movb R0, *R6+

    ; An exponent of three digits is two asterisks when there is no room for it.
    ci   R13, 100
    jlt  Digits
    mov  @TextFormat, R0
    jeq  Asterisks
    czc  @LongExponent, R0              ; $0010
    jne  Digits

    Asterisks:
    li   R0, '*' * $100
    movb R0, *R6+
    movb R0, *R6+
    jmp  PutEnd

    Digits:
    bl   @PutInteger

    ; <PutInteger> has put five digits.
    ai   R6, -5
    mov  @TextFormat, R0
    jeq  TwoDigits
    czc  @LongExponent, R0              ; $0010
    jeq  TwoDigits
    movb @2(R6), *R6+
    movb @2(R6), *R6+
    movb @2(R6), *R6+
    jmp  PutEnd

    TwoDigits:
    movb @3(R6), *R6+
    movb @3(R6), *R6+

    PutEnd:
    movb @Ten, *R6                      ; $00
    mov  *R9, R12
    dect R9
    jmp  PutDigits::Done
.endproc

;; Adds the five digits of an integer to the text.
;; In: R13 = the integer; R6 = the text's end
;; Out: R6 = the new end
;; Uses: R0, R12, R13
.proc PutInteger
    li   R0, PowersOfTen

    NextDigit:
    clr  R12
    div  *R0+, R12
    ai   R12, '0'
    movb @R12_LOW, *R6+
    ci   R0, SpaceCharacter
    jl   NextDigit
    movb R12, *R6
    b    *R11
.endproc

;; Adds a point and zeros to the text.
;; In: R0 = the number of zeros, plus 1
;; Entry: PutZeros = without the point
.proc PutPoint
    movb @PointCharacter, *R6+          ; $2E
    jmp  PutZeros

    PutZero:
    movb @ZeroCharacter, *R6+           ; $30

    PutZeros:
    dec  R0
    jgt  PutZero
    movb R0, *R6
    b    *R11
.endproc

;; Puts the sign in front of the first digit of the text, and ends it.
;; Entry: MoveSign = returns after the sign is there; R1 = the sign; R6 = its place
.proc EndShortest
    li   R11, FinishText

    MoveSign:
    li   R6, TextStart
    movb *R6, R1

    NextZero:
    ; Zeros in front go.
    movb @SpaceCharacter, *R6+          ; $20
    cb   *R6, @ZeroCharacter            ; $30
    jeq  NextZero
    movb *R6, R0
    jeq  NeedZero
    cb   R0, @ExponentCharacter         ; $45
    jeq  NeedZero
    cb   R0, @PointCharacter            ; $2E
    jne  PutSign
    mov  @TextFormat, R0
    jne  PutSign
    movb @1(R6), R0
    jeq  NeedZero
    cb   R0, @ExponentCharacter         ; $45
    jne  PutSign

    NeedZero:
    ; One 0 stays when the end or the exponent comes first, or in the shortest text a point without a digit after it.
    dec  R6
    movb @ZeroCharacter, *R6            ; $30

    PutSign:
    dec  R6
    movb R1, *R6
    b    *R11
.endproc

;; Takes the zeros at the end off the text, and an integer's point too.
;; In: R6 = the text's end; R10 = 0 when there is no fraction; R12 = the point's place
;; Entry: Start = here
.proc DropZeros
    dec  R6

    Start:
    cb   @-1(R6), @ZeroCharacter        ; $30
    jeq  DropZeros
    mov  R10, R10
    jne  PutEnd
    mov  R12, R6

    PutEnd:
    movb R3, *R6
    b    *R11
.endproc

;; Ends the text for an image: the point's place is fixed.
;; Entry: Failed = puts asterisks in the field
.proc EndImage
    bl   @EndShortest::MoveSign
    mov  R12, R6
    s    @PlacesBefore, R6

    ; Before the text there can't be another digit, and the sign has to fit.
    cb   @-1(R6), @SpaceCharacter       ; $20
    jne  Failed
    mov  @TextFormat, R0
    czc  @Two, R0
    jeq  FinishText
    cb   *R6, @SpaceCharacter           ; $20
    jeq  FinishText
    cb   *R6, R1
    jeq  FinishText

    Failed:
    li   R6, Scratchpad + $1A
    mov  *R6+, R0
    mov  *R6+, R1
    a    *R6+, R1
    czc  @ShowExponent, R0              ; $0008
    jeq  Fill
    c    *R1+, *R1+
    czc  @LongExponent, R0              ; $0010
    jeq  Fill
    inc  R1

    Fill:
    li   R6, TextStart
    mov  R6, R0

    NextAsterisk:
    movb @AsteriskCharacter, *R0+       ; $2A
    dec  R1
    jgt  NextAsterisk
    movb R1, *R0
.endproc

;; Gives the text's place and length.
;; In: R6 = the text, up to a 0
.proc FinishText
    mov  R6, R0

    NextCharacter:
    movb *R0+, R1
    jne  NextCharacter
    dec  R0
    s    R6, R0
    movb @R0_LOW, @Fac + 12
    li   R0, Scratchpad
    s    R0, R6
    movb @R6_LOW, @FloatError + 1
    mov  *R9, R13
    dect R9
    b    @RestoreScratchpad
.endproc

;; The first word of a number that is 100.
HundredWord:
    .dbyt $4101

;; The first byte of a number under 1, and the largest one for <Sine>.
FractionByte:
    .byte $3F

SineLimit:
    .byte $44

;; Raises the number at the value stack's top to a power, for the operator ^.
;; In: Fac = the power
;; Out: Fac = the result; FloatError = 0 without an error
;; Entry: Return = returns to the address on the stack
.proc PowerOf
    mov  R11, R10
    bl   @PushReturn
    bl   @PopToArg
    mov  @Fac, R0
    jeq  MakeOne
    mov  @Arg, R0
    jeq  ZeroToPower
    a    @PushNumber + 2, @ValueStack     ; $0008

    ; An integer power multiplies.
    bl   @PushNumber
    bl   @Integer
    movb @PushNumber + 2, @Fac + 43       ; $00
    bl   @ExchangeNumber
    bl   @ConsoleCompareStack
    jne  NotInteger
    bl   @PushNumber
    movb @PushNumber + 2, @FloatError     ; $00
    bl   @ConsoleToInteger

    ToInteger:
    abs  @Fac
    mov  @Fac, R12
    bl   @PopNumber
    movb @FloatError, R0
    jne  LargePower
    bl   @ExchangeNumber
    bl   @PushNumber
    dec  R12
    jeq  Multiplied

    NextBit:
    ; A bit of the power, which multiplies the result by the number, and the number's square then.
    srl  R12, 1
    jnc  CheckRest
    bl   @ConsoleMultiplyStack
    a    @PushNumber + 2, @ValueStack     ; $0008

    CheckRest:
    mov  R12, R12
    jeq  Multiplied
    bl   @ExchangeNumber
    bl   @PushNumber
    bl   @ConsoleMultiplyStack
    bl   @ExchangeNumber
    jmp  NextBit

    Multiplied:
    ; A negative power gives 1 divided by that.
    s    @PushValue::Sixteen + 2, @ValueStack
    mov  @ValueStack, R3
    ai   R3, 8
    bl   @ConsoleReadVdp
    jlt  Invert

    Return:
    b    @RestoreScratchpad::PopReturn

    Invert:
    movb @FloatError, R0
    jne  MakeZero
    bl   @ConstantToArg
    .dbyt CONSTANT_ONE
    bl   @ConsoleDivide
    jmp  Return

    MakeZero:
    clr  @Fac
    movb @Fac, @FloatError
    jmp  Return

    ZeroToPower:
    ; 0 to a negative power is too large, and else it is 0.
    movb @Fac, R0
    jlt  TooLarge
    jmp  MakeZero

    MakeOne:
    li   R0, Fac
    bl   @ConstantToArg::ConstantTo
    .dbyt CONSTANT_ONE
    jmp  Return

    NotInteger:
    ; Only a positive number can have such a power.
    bl   @ConsoleReadVdpIndirect
    .dbyt ValueStack
    jgt  ByLogarithm
    movb @Negative, @FloatError         ; $05
    s    @PushNumber + 2, @ValueStack     ; $0008
    jmp  Return

    LargePower:
    ; With a large power, a negative number's sign depends on the last digit.
    bl   @ConsoleReadVdpIndirect
    .dbyt ValueStack
    jgt  ByLogarithm

    Sign:
    clr  R1
    movb @Fac, R1
    abs  R1
    ci   R1, $4600
    jgt  ByLogarithm
    swpb R1
    ai   R1, Scratchpad + $0B
    movb *R1, R1
    sla  R1, 7

    ByLogarithm:
    ; The exponential of the power times the logarithm.
    li   R4, PowerSign
    bl   @WriteVdpIndirect::WriteVdp
    bl   @ExchangeNumber
    abs  @Fac
    bl   @Logarithm
    bl   @ConsoleMultiplyStack
    bl   @Exponential
    li   R3, PowerSign
    bl   @ConsoleReadVdp
    jlt  Negative
    jmp  Return

    Negative:
    neg  @Fac
    jmp  Return

    TooLarge:
    bl   @ConsoleCheckRange
    jmp  Return
.endproc

;; e to the power of <Fac>. The part after the point of its logarithm to 10 goes through a quotient of polynomials, and
;; the rest is the exponent.
.proc Exponential
    mov  R11, R10
    bl   @SaveScratchpad
    bl   @ConstantToArg
    .dbyt CONSTANT_LOG_OF_E
    bl   @ConsoleMultiply
    bl   @PushNumber
    bl   @Integer
    bl   @ConstantToArg
    .dbyt CONSTANT_LARGEST_POWER
    bl   @Compare
    jeq  InRange
    jlt  OutOfRange
    neg  @Arg
    bl   @Compare
    jlt  InRange
    jeq  InRange

    OutOfRange:
    ; The result is 0, or the largest number with a warning.
    s    @PushNumber + 2, @ValueStack     ; $0008
    mov  @Fac, @Fac + 44
    movb @PushNumber + 2, @Fac + 43       ; $00
    bl   @ConsoleCheckRange
    jmp  Return

    InRange:
    ; R12 gets twice the exponent, and one more when the rest is at least a half.
    bl   @PushNumber
    bl   @ConsoleToInteger
    mov  @Fac, R12
    sla  R12, 1
    bl   @PopNumber
    bl   @ConsoleSubtractFromStack
    bl   @ConstantToArg
    .dbyt CONSTANT_HALF
    bl   @Compare
    jgt  HasRest
    neg  @Arg
    bl   @ConsoleAdd
    inc  R12

    HasRest:
    bl   @PushNumber
    bl   @EvaluateOdd
    .dbyt CONSTANT_EXP_NUMERATOR
    bl   @ExchangeNumber
    bl   @EvaluateEven
    .dbyt CONSTANT_EXP_DENOMINATOR
    bl   @PopToArg
    a    @PushNumber + 2, @ValueStack     ; $0008
    bl   @PushNumber
    bl   @ConsoleAdd
    li   R3, $834A
    li   R4, $831A
    mov  *R3+, *R4+
    mov  *R3+, *R4+
    mov  *R3+, *R4+
    mov  *R3, *R4
    bl   @PopNumber
    bl   @ExchangeNumber
    bl   @ConsoleSubtractFromStack
    li   R3, $831A
    li   R4, $835C
    mov  *R3+, *R4+
    mov  *R3+, *R4+
    mov  *R3+, *R4+
    mov  *R3, *R4
    bl   @ConsoleDivide

    SetExponent:
    ; An odd half is a factor of the root of 10, and an odd exponent one of 10.
    sra  R12, 1
    jnc  WholeExponent
    bl   @ConstantToArg
    .dbyt CONSTANT_ROOT_OF_TEN
    bl   @ConsoleMultiply

    WholeExponent:
    bl   @ConstantToArg
    .dbyt CONSTANT_ONE
    sra  R12, 1
    jnc  EvenExponent
    movb @StatementBits, @Arg + 1

    EvenExponent:
    ab   @R12_LOW, @Arg
    bl   @ConsoleMultiply

    Return:
    b    @RestoreScratchpad
.endproc

;; The natural logarithm of <Fac>, by a quotient of polynomials for a number between the tenth's root and that of 10.
.proc Logarithm
    mov  R11, R10
    bl   @SaveScratchpad
    mov  @Fac, R0
    jgt  Positive
    movb @Positive, @FloatError         ; $06
    jmp  Exponential::Return

    Positive:
    bl   @GetTenExponent
    jne  NextExponent
    bl   @ConstantToArg
    .dbyt CONSTANT_ONE
    movb @StatementBits, @Arg + 1
    bl   @ConsoleMultiply
    bl   @GetTenExponent
    jmp  Scaled

    NextExponent:
    inc  @Fac + 44

    Scaled:
    movb @FractionByte, @Fac            ; $3F
    mov  @Fac + 44, R12
    bl   @ConstantToArg
    .dbyt CONSTANT_ROOT_OF_TEN
    bl   @ConsoleMultiply
    bl   @MinusOneOverPlusOne
    bl   @PushNumber
    bl   @EvaluateOdd
    .dbyt CONSTANT_LOG_NUMERATOR
    bl   @ExchangeNumber
    bl   @EvaluateEven
    .dbyt CONSTANT_LOG_DENOMINATOR
    bl   @ConsoleDivideStack
    bl   @PushNumber
    li   R0, Arg
    mov  R12, *R0+
    clr  *R0+
    clr  *R0+
    clr  *R0
    jeq  AddExponent
    abs  @Arg
    mov  @Arg, R0
    ci   R0, 99
    jgt  ThreeDigits
    movb @NumberOne, @Arg

    SetSign:
    movb R12, R12
    jeq  AddExponent
    neg  @Arg

    AddExponent:
    bl   @ConstantToFac
    .dbyt CONSTANT_HALF
    bl   @ConsoleSubtract
    bl   @ConstantToArg
    .dbyt CONSTANT_LN_OF_TEN
    bl   @ConsoleMultiply
    bl   @ConsoleAddFromStack
    jmp  Exponential::Return

    ThreeDigits:
    s    @Hundred, @Arg
    movb @Arg + 1, @Arg + 2
    mov  @HundredWord, @Arg             ; $4101
    jmp  SetSign
.endproc

;; Changes <Fac>, x, to x P(x x) for a polynomial, whose constants' place is in the word after the call.
.proc EvaluateOdd
    mov  *R11+, @Scratchpad + $12
    mov  R11, R10
    bl   @PushReturn
    bl   @PushNumber
    bl   @EvaluateEven::Square
    bl   @ConsoleMultiplyStack
    jmp  SubtractHalf::Return
.endproc

;; Changes <Fac>, x, to P(x) for a polynomial.
.proc Evaluate
    mov  *R11+, @Scratchpad + $12
    mov  R11, R10
    bl   @PushReturn
    jmp  EvaluateEven::Start
.endproc

;; Changes <Fac>, x, to P(x x) for a polynomial.
;; Entry: Square = with the constants' place in <Coefficients>; Start = for P(x)
.proc EvaluateEven
    mov  *R11+, @Scratchpad + $12

    Square:
    mov  R11, R10
    bl   @PushReturn
    bl   @PushNumber
    bl   @ConsoleMultiplyStack

    Start:
    bl   @PushNumber

    ; The constants start with the highest power's, and $80 is behind the last one.
    mov  @Scratchpad + $12, R3
    li   R0, Fac
    bl   @ConstantToArg::Read
    jmp  CheckEnd

    NextTerm:
    bl   @PopToArg
    a    @PushNumber + 2, @ValueStack     ; $0008
    bl   @ConsoleMultiply
    mov  @Scratchpad + $12, R3
    li   R0, Arg
    bl   @ConstantToArg::Read
    bl   @ConsoleAdd

    CheckEnd:
    a    @PushNumber + 2, @Scratchpad + $12 ; $0008
    cb   *R13, @Sine::Shift + 1           ; $80
    jne  NextTerm
    s    @PushNumber + 2, @ValueStack     ; $0008
    jmp  SubtractHalf::Return
.endproc

;; Changes <Fac>, x, to (x - 1) / (x + 1).
.proc MinusOneOverPlusOne
    mov  R11, R10
    bl   @PushReturn
    bl   @PushNumber
    bl   @SubtractHalf
    bl   @SubtractHalf
    bl   @ExchangeNumber
    bl   @ConstantToArg
    .dbyt CONSTANT_ONE
    bl   @ConsoleAdd
    bl   @ConsoleDivideStack
    jmp  SubtractHalf::Return
.endproc

;; Takes a half from <Fac>.
;; Entry: Return = returns to the address on the stack
.proc SubtractHalf
    mov  R11, R10
    bl   @PushReturn
    bl   @ConstantToArg
    .dbyt CONSTANT_HALF
    neg  @Arg
    bl   @ConsoleAdd

    Return:
    b    @RestoreScratchpad::PopReturn
.endproc

;; The square root of <Fac>: a first value from a quotient of polynomials, and then Newton's way.
.proc SquareRoot
    mov  R11, R10
    bl   @SaveScratchpad
    mov  @Fac, R12
    jeq  Zero
    jlt  Negative
    movb @FractionByte, @Fac            ; $3F
    ai   R12, -$3F00
    sra  R12, 8
    sla  R12, 1
    bl   @PushNumber
    bl   @PushNumber
    bl   @Evaluate
    .dbyt CONSTANT_SQR_NUMERATOR
    bl   @ExchangeNumber
    bl   @Evaluate
    .dbyt CONSTANT_ONE
    bl   @ConsoleDivideStack
    mov  @Sine::Quarter + 2, @Scratchpad + $12 ; $0003

    NextStep:
    ; The half of the value plus the number divided by it.
    bl   @PopToArg
    a    @PushNumber + 2, @ValueStack     ; $0008
    bl   @PushNumber
    bl   @ConsoleDivide
    bl   @ConsoleAddFromStack
    bl   @ConstantToArg
    .dbyt CONSTANT_HALF
    bl   @ConsoleMultiply
    dec  @Scratchpad + $12
    jne  NextStep
    s    @PushNumber + 2, @ValueStack     ; $0008
    b    @Exponential::SetExponent

    Negative:
    movb @Zero, @FloatError             ; $04

    Zero:
    b    @RestoreScratchpad
.endproc

;; The cosine of <Fac>: the sine of a quarter of a circle more.
.proc Cosine
    mov  R11, R12
    bl   @ConstantToArg
    .dbyt CONSTANT_HALF_PI
    bl   @ConsoleAdd
    mov  R12, R11
.endproc

;; The sine of <Fac>.
.proc Sine
    mov  R11, R10
    bl   @SaveScratchpad

    ; The number of quarters of a circle: the integer's last two bits say which one it is, and the rest is the angle.
    bl   @ConstantToArg
    .dbyt CONSTANT_TWO_OVER_PI
    bl   @ConsoleMultiply
    movb @Fac, R12
    abs  @Fac
    cb   @Fac, @SineLimit               ; $44
    jgt  TooLarge
    bl   @PushNumber
    bl   @Integer
    clr  R1
    clr  R0
    movb @Fac, R0
    jeq  QuarterKnown
    ai   R0, -$4600
    jgt  Quarter
    ai   R0, $5100

    Shift:
    srl  R0, 8
    ai   R0, Scratchpad
    movb *R0, @R1_LOW

    Quarter:
    andi R1, 3

    QuarterKnown:
    mov  R1, @Scratchpad + $16
    bl   @ConsoleSubtractFromStack
    mov  @Scratchpad + $16, R1
    srl  R1, 1
    mov  R1, @Scratchpad + $16
    jnc  CheckHalf
    bl   @ConstantToArg
    .dbyt CONSTANT_ONE
    bl   @ConsoleSubtract

    CheckHalf:
    mov  @Scratchpad + $16, R1
    jeq  Evaluate
    inv  R12

    Evaluate:
    bl   @EvaluateOdd
    .dbyt CONSTANT_SIN
    jmp  Arctangent::SetSign

    TooLarge:
    movb @PowerOf::ToInteger, @FloatError ; $07
    jmp  Arctangent::End
.endproc

;; The tangent of <Fac>: the sine divided by the cosine.
.proc Tangent
    mov  R11, R10
    bl   @PushReturn
    bl   @PushNumber
    bl   @Sine
    bl   @ExchangeNumber
    bl   @Cosine
    bl   @PopToArg
    cb   @FloatError, @PowerOf::ToInteger ; $07
    jeq  Return
    mov  @Fac, R0
    jeq  Infinite
    bl   @ConsoleDivide

    Return:
    b    @RestoreScratchpad::PopReturn

    Infinite:
    movb @Arg, @Fac + 43
    bl   @ConsoleCheckRange
    jmp  Return
.endproc

;; The arctangent of <Fac>.
.proc Arctangent
    mov  R11, R10
    bl   @SaveScratchpad
    movb @Fac, R12
    abs  @Fac

    ; Numbers over the tangent of an eighth of pi are taken from pi / 4 or pi / 2.
    clr  @Scratchpad + $16
    bl   @ConstantToArg
    .dbyt CONSTANT_TAN_OF_EIGHTH
    bl   @Compare
    jeq  Evaluate
    jgt  Evaluate
    bl   @ConstantToArg
    .dbyt CONSTANT_TAN_OF_THREE_EIGHTHS
    bl   @Compare
    jgt  Middle
    bl   @ConstantToArg
    .dbyt CONSTANT_ONE
    neg  @Arg
    bl   @ConsoleDivide
    li   R3, CONSTANT_HALF_PI
    jmp  SetAdded

    Middle:
    bl   @MinusOneOverPlusOne
    li   R3, CONSTANT_QUARTER_PI

    SetAdded:
    mov  R3, @Scratchpad + $16

    Evaluate:
    bl   @EvaluateOdd
    .dbyt CONSTANT_ATN
    mov  @Scratchpad + $16, R3
    jeq  SetSign
    li   R0, Arg
    bl   @ConstantToArg::Read
    bl   @ConsoleAdd

    SetSign:
    inv  R12
    jlt  End
    neg  @Fac

    End:
    b    @RestoreScratchpad
.endproc

;; The greatest integer that isn't greater than <Fac>.
;; Out: Fac = the integer; FloatError = 0; $8375 = the number's first byte
.proc Integer
    mov  R11, R7
    movb @Fac, @Fac + 43
    abs  @Fac
    movb @Fac, R5
    srl  R5, 8
    mov  R5, @Fac + 44
    ci   R5, $40
    jlt  Fraction
    ci   R5, $45
    jgt  SetSign
    ai   R5, -$46
    movb @R5_LOW, @FloatError
    clr  R2
    li   R3, Fac + 8
    a    R5, R3

    NextByte:
    ; The bytes behind the point become 0. Of a negative number they count, when they aren't all 0 already.
    socb *R3, R2
    movb @R2_LOW, *R3+
    inc  R5
    jne  NextByte
    movb @Fac + 43, R0
    jgt  Return
    movb R2, R2
    jeq  SetSign
    ab   @PowerOf::ToInteger, @FloatError ; $07
    bl   @ConsoleRoundToDigit
    jmp  Return

    SetSign:
    movb @Fac + 43, R0
    jgt  Return
    neg  @Fac

    Return:
    clr  @FloatError
    b    *R7

    Fraction:
    ; A number under 1 is 0 then, or -1.
    li   R0, Fac
    li   R1, -$4001
    movb @Fac + 43, R2
    jlt  Put
    clr  R1

    Put:
    mov  R1, *R0+
    clr  *R0+
    clr  *R0+
    clr  *R0
    jmp  Return
.endproc

;; Reads a constant in the console's GROM, whose place there is in the word after the call.
;; Out: Fac = the constant
.proc ConstantToFac
    li   R0, Fac
    jmp  ConstantToArg::ConstantTo
.endproc

;; The same for <Arg>.
;; Entry: ConstantTo = for the address in R0; Read = with the constant's place in R3
.proc ConstantToArg
    li   R0, Arg

    ConstantTo:
    mov  *R11+, R3

    Read:
    li   R2, NUMBER_SIZE
    a    @FunctionConstants, R3
    movb R3, @GROM_ADDRESS(R13)
    swpb R3
    movb R3, @GROM_ADDRESS(R13)

    NextByte:
    movb *R13, *R0+
    dec  R2
    jne  NextByte
    b    *R11
.endproc

;; Saves a part of the scratchpad in VDP RAM, and puts the return address in R10 on the stack.
.proc SaveScratchpad
    li   R1, Scratchpad + $10

    Place:
    li   R3, SavedScratchpad
    movb @R3_LOW, *R15
    ori  R3, VDP_WRITE
    movb R3, *R15
    li   R0, SAVED_SIZE

    NextByte:
    movb *R1+, @VdpWriteData
    dec  R0
    jne  NextByte
    clr  @Fac + 8
.endproc

;; Puts the return address in R10 on the subroutine stack.
;; Out: R9 = the stack's address
.proc PushReturn
    inct @SubroutineStack
    movb @SubroutineStack, R9
    srl  R9, 8
    ai   R9, Scratchpad
    mov  R10, *R9
    b    *R11
.endproc

;; Gives the scratchpad its part back, and returns to the address on the stack.
;; Entry: PopReturn = without that
.proc RestoreScratchpad
    li   R1, Scratchpad + $10
    movb @SaveScratchpad::Place + 3, *R15 ; $C0
    movb @SaveScratchpad::Place + 2, *R15 ; $03
    li   R0, SAVED_SIZE

    NextByte:
    movb @VdpReadData, *R1+
    dec  R0
    jne  NextByte
    clr  @Fac + 8

    PopReturn:
    movb @SubroutineStack, R9
    srl  R9, 8
    ai   R9, Scratchpad
    mov  *R9, R11
    dect @SubroutineStack
    b    *R11
.endproc

;; Puts <Fac> on the value stack.
.proc PushNumber

    ;; Puts <Fac> on the value stack.
    EntrySize:
    li   R0, NUMBER_SIZE
    a    R0, @ValueStack
    mov  @ValueStack, R1
    movb @R1_LOW, *R15
    ori  R1, VDP_WRITE
    movb R1, *R15
    li   R1, Fac

    NextByte:
    movb *R1+, @VdpWriteData
    dec  R0
    jgt  NextByte
    b    *R11
.endproc

;; Takes the value stack's top to <Fac>.
;; Entry: PopTo = to the address in R2
.proc PopNumber
    li   R2, Fac

    PopTo:
    movb @ValueStack + 1, *R15
    li   R0, NUMBER_SIZE
    movb @ValueStack, *R15
    s    R0, @ValueStack

    NextByte:
    movb @VdpReadData, *R2+
    dec  R0
    jgt  NextByte
    b    *R11
.endproc

;; Exchanges <Fac> with the value stack's top.
.proc ExchangeNumber
    mov  R11, R10
    bl   @PushNumber
    li   R3, NUMBER_SIZE
    mov  R3, R5
    s    R3, @ValueStack
    bl   @PopNumber
    a    R3, @ValueStack
    mov  @ValueStack, R4
    a    R4, R3

    NextByte:
    bl   @ConsoleReadVdp
    bl   @WriteVdpIndirect::WriteVdp
    inc  R3
    inc  R4
    dec  R5
    jne  NextByte
    b    *R10
.endproc

;; Gets a number's exponent for 10, for <Logarithm>.
;; Out: $8376 = the exponent; R3 = 1 when the first byte has two digits, or 0; zero = set for one digit
.proc GetTenExponent
    clr  R0
    movb @Fac, R0
    ai   R0, -$4000
    sla  R0, 1
    sra  R0, 8
    clr  R3
    cb   @Fac + 1, @StatementBits
    jlt  Put
    inc  R0
    inc  R3

    Put:
    mov  R0, @Fac + 44
    mov  R3, R3
    b    *R11
.endproc

;; Makes tokens of a typed line, or of the items of INPUT, in <CrunchBuffer>. A character goes to the routine that R7
;; has for what is there: the start of a word, or the inside of a name, a number or a text.
;;
;; The byte after the instruction in GPL is 0 for a line, and else for items.
;; In: ScreenPlace = the text on the screen; InputEnd = its end; $830A = where the tokens go
;; Out: CurrentToken = their length; BasicError = what is wrong, in the second byte, or 0; Fac = the line's number, or
;;   0; $8310 = one more for each comma between items
;; Uses: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R12
;; Entry: PutNext, Next, KeepNumbers, NoLineNumbers = the parts of it that the characters' routines go back to
.proc Crunch
    mov  R11, R12
    movb *R13, R3
    bl   @PushGromAddress
    clr  @Fac

    ; The character is put in R8's low byte by R4.
    li   R4, R8_LOW
    clr  R8
    bl   @GetNextCharacter
    movb R1, *R4
    jeq  WordStart::Finish
    srl  R3, 8
    jeq  Line
    li   R2, ItemText

    Items:
    li   R10, AfterItem
    li   R7, ItemStart
    jmp  CheckKind

    Line:
    ; A line can start with its number.
    inc  @CrunchCount
    clr  @Arg + 4
    movb R8, @ProgramRuns

    Number:
    bl   @ReadLineNumber
    mov  R0, @Fac
    jeq  Statement
    bl   @GetNextCharacter
    movb R1, *R4
    jeq  WordStart::Finish

    Statement:
    li   R7, WordStart
    li   R6, NumberStart
    jmp  CheckKind

    NoLineNumbers:
    li   R6, NumberStart

    KeepNumbers:
    li   R7, WordStart

    PutNext:
    bl   @PutByte

    Next:
    bl   @GetScreenCharacter
    clr  R0

    GotCharacter:
    movb R1, *R4
    jeq  Go

    CheckKind:
    ; The character's kind goes to R0, with the status of it.
    cb   *R4, @RemarkText::LastKind     ; $7B
    jhe  NoKind
    movb @PushGromAddress::Return(R8), R0
    b    *R7

    NoKind:
    movb R0, R0

    Go:
    b    *R7
.endproc

;; The routine for characters of a remark. All of them are kept but the spaces at the end.
.proc RemarkText
    mov  R8, R8
    jne  Crunch::PutNext

    NextSpace:
    mov  @Scratchpad + $0A, R3
    dec  R3
    bl   @ConsoleReadVdp
    cb   R1, @WordStart::NameTooLong + 1  ; $20
    jne  WordStart::Finish
    dec  @Scratchpad + $0A
    jmp  NextSpace

    LastKind:
    .dbyt (LAST_KIND + 1) * $100
.endproc

;; The routine for the start of a word or a sign.
;; Entry: Text = a text up to the next quote; TextToken = the same with the token in R8; Number = b *R6; OneSign = for a
;; sign of one character; AddCharacter = looks for a word with one more character; FindWord = looks for the word that
;; was put; NotFirst = stops with a syntax error; ToEnd = puts R8, and ends; Finish = the end of the line
.proc WordStart
    movb *R4, *R4
    jeq  Finish
    movb R0, R0
    jlt  Crunch::Next

    ; R9 has the place of the word.
    mov  @Scratchpad + $0A, R9
    sla  R0, 2
    joc  OneSign
    jlt  Letter
    sla  R0, 2
    jnc  NotColon

    ; Two colons are one sign.
    bl   @GetScreenCharacter
    srl  R1, 8
    jeq  OneSign
    bl   @BackUp
    cb   @PushGromAddress::Return(R1), @ColonKinds
    jne  OneSign
    bl   @PutByte
    jmp  AddCharacter

    Letter:
    li   R7, NameText
    srl  R0, 2
    bl   @MakeCapital
    jmp  Crunch::PutNext

    NotColon:
    jlt  OneSign
    sla  R0, 2
    joc  Point
    jlt  Number
    ci   R8, '"'
    jne  BadCharacter
    mov  R7, R10

    Text:
    li   R8, TOKEN_QUOTED

    TextToken:
    ; The token's place gets the length's too.
    bl   @PutByte
    li   R7, QuotedText
    mov  @Scratchpad + $0A, R5

    ToPutNext:
    jmp  Crunch::PutNext

    Point:
    ci   R8, '.'
    jne  Number

    PointNumber:
    li   R6, NumberStart

    Number:
    b    *R6

    NotFirst:
    b    @TooLong::Syntax

    ToEnd:
    bl   @PutByte

    SkipCharacter:
    inc  @ScreenPlace

    Finish:
    swpb R8
    bl   @PutByte

    Buffer:
    li   R0, CrunchBuffer
    neg  R0
    a    @Scratchpad + $0A, R0
    movb @R0_LOW, @CurrentToken
    bl   @PopGromAddress
    b    *R12

    OneSign:
    bl   @BackUp

    AddCharacter:
    bl   @GetScreenCharacter

    PutCharacter:
    movb R1, *R4
    bl   @PutByte

    FindWord:
    ; The lists of the language's words are by length, up to ten characters.
    mov  @Scratchpad + $0A, R3
    s    R9, R3
    ci   R3, 10
    jh   LongName
    mov  R3, R2
    dec  R2
    sla  R2, 1
    ai   R2, GromWordLists
    movb R2, @GROM_ADDRESS(R13)
    swpb R2
    movb R2, @GROM_ADDRESS(R13)
    movb *R13, R2
    movb *R13, @R2_LOW

    NextWord:
    ; A list is in the order of the alphabet, and has the token after each word.
    movb R2, @GROM_ADDRESS(R13)
    mov  R3, R0
    movb @R2_LOW, @GROM_ADDRESS(R13)
    movb @R9_LOW, *R15
    a    R3, R2
    movb R9, *R15
    inc  R2

    NextOfWord:
    cb   @VdpReadData, *R13
    jl   IsName
    jne  NextWord
    dec  R0
    jne  NextOfWord

    ; The token goes in the word's place.
    mov  R9, @Scratchpad + $0A
    movb *R13, *R4
    clr  @Arg + 4

    GotToken:
    li   R7, RemarkText
    li   R0, SpecialTokens - 1
    ci   R8, COMMAND_MERGE
    jh   NextSpecial

    ; A command can't have a line number, and has to be the first word.
    mov  @Fac, R3
    jne  NotInProgram

    CheckFirst:
    ci   R9, CrunchBuffer
    jne  NotFirst

    NextSpecial:
    inc  R0
    cb   *R4, *R0+
    jeq  IsSpecial
    jh   NextSpecial

    NotSpecial:
    ci   R8, COMMAND_MERGE
    jl   ToEnd
    li   R0, LineNumberTokens

    NextLineToken:
    cb   *R4, *R0+
    jeq  LineNumbers
    jh   NextLineToken
    ci   R8, TOKEN_COMMA
    jeq  ToKeepNumbers
    ci   R8, TOKEN_TO
    jne  Special

    ToKeepNumbers:
    b    @Crunch::KeepNumbers

    LineNumbers:
    ; Numbers are lines' numbers from here on, with TO and commas between them.
    li   R6, LineNumber

    ToKeepToo:
    jmp  ToKeepNumbers

    BadCharacter:
    ; The error's number is the sum of the additions from here on.
    inc  @BasicError

    NotInProgram:
    inc  @BasicError

    NoQuote:
    inc  @BasicError

    NameTooLong:
    a    @Less::Greater + 2, @BasicError

    ToFinish:
    jmp  Finish

    Special:
    ; The routines of <SpecialTokens> are from here on.
    b    @Crunch::NoLineNumbers

    IsSpecial:
    movb *R0, R1
    srl  R1, 8
    b    @Special(R1)

    List:
    ; LIST with the name of a device.
    bl   @PutByte
    bl   @GetNextCharacter
    ci   R1, '"' * $100
    jne  Finish
    li   R10, AfterDevice
    b    @Text

    Image:
    li   R10, AfterImage
    jmp  CheckPlace

    Data:
    li   R10, AfterItem

    CheckPlace:
    c    @Scratchpad + $0A, @Buffer + 2   ; $0820
    jne  AfterImage::NotEnded

    ItemsFollow:
    li   R2, ItemText

    NextItem:
    li   R7, ItemStart

    ToPutNextToo:
    b    @Crunch::PutNext

    LongName:
    ; A name of the program's own has up to 15 characters. Two names can't follow each other.
    ci   R3, 15
    jh   NameTooLong

    IsName:
    mov  @Arg + 4, R0
    jne  AfterImage::NotEnded
    dec  @Arg + 4

    EndOfWord:
    li   R7, WordStart
    li   R6, NumberStart

    ToNext:
    b    @Crunch::Next

    Sub:
    ; GO SUB has a line's number after it, and else SUB a name.
    mov  @Scratchpad + $0A, R3
    dec  R3
    bl   @ConsoleReadVdp
    cb   R1, @LineNumberTokens + 1        ; $85
    jeq  LineNumbers

    Call:
    li   R7, CallNameStart
    jmp  ToPutNextToo

    ToOneSign:
    b    @OneSign
.endproc

;; The routine for characters of a text in quotes. Two quotes are one in the text.
;; Entry: EndText = puts the text's length, and goes on with R7
.proc QuotedText
    mov  R8, R8
    jeq  WordStart::NoQuote
    ci   R8, '"'
    jne  WordStart::ToPutNextToo
    bl   @GetScreenCharacter
    movb R1, R1
    jeq  Ended
    ci   R1, '"' * $100
    jeq  WordStart::ToPutNextToo
    bl   @BackUp

    Ended:
    mov  R10, R7

    EndText:
    bl   @PutLength
    jmp  WordStart::ToNext
.endproc

;; The routine for characters of a name or a word.
;; Entry: ToText = for a text in quotes
.proc NameText
    andi R0, (KIND_LETTER | KIND_DIGIT | KIND_SMALL) * $100
    jne  PutLetter
    ci   R8, '$'
    jeq  WordStart::ToOneSign
    movb *R4, *R4
    jeq  ToFindWord
    bl   @BackUp

    ToFindWord:
    b    @WordStart::FindWord

    ToText:
    b    @WordStart::Text

    PutLetter:
    bl   @MakeCapital
    jmp  WordStart::ToPutNextToo
.endproc

;; The routine for what is after an item in quotes: a comma, or the end.
.proc AfterItem
    ci   R8, ','
    jeq  ItemText::Comma
.endproc

;; The routine for what is after a text in quotes of IMAGE: only the end.
;; Entry: NotEnded = stops with a syntax error when the status isn't equal
.proc AfterImage
    movb R0, R0
    jlt  WordStart::ToNext
    mov  R8, R8
    jeq  WordStart::EndOfWord

    NotEnded:
    jmp  NumberText::OnlyOnce
.endproc

;; A space in an item without quotes: it belongs to the item when something else follows it.
;; Entry: PutNext = goes on with it
.proc ItemSpace
    mov  @ScreenPlace, @Arg + 2
    bl   @GetNextCharacter
    movb R1, R1
    jeq  CallName::End
    ci   R10, AfterImage
    jeq  Inside
    ci   R1, ',' * $100
    jeq  ItemText::EndItem

    Inside:
    mov  @Arg + 2, @ScreenPlace

    PutNext:
    jmp  WordStart::ToPutNextToo
.endproc

;; The routine for characters of an item without quotes. IMAGE can have commas in it.
;; Entry: EndItem = the end by a comma; Comma = puts the comma
.proc ItemText
    jlt  ItemSpace
    mov  R8, R8
    jeq  CallName::End
    ci   R8, ','
    jne  WordStart::ToPutNextToo
    ci   R10, AfterImage
    jeq  WordStart::ToPutNextToo

    EndItem:
    bl   @PutLength

    Comma:
    li   R8, TOKEN_COMMA
    inc  @Scratchpad + $10
    jmp  WordStart::NextItem
.endproc

;; The routine for the start of an item.
;; Entry: Constant = starts a text without quotes; ToPutNext = goes on
.proc ItemStart
    jlt  WordStart::ToNext
    ci   R8, '"'
    jeq  NameText::ToText
    mov  R8, R8
    jeq  TooLong::Finish
    ci   R10, AfterImage
    jeq  Unquoted
    ci   R8, ','
    jeq  ItemText::Comma

    Unquoted:
    mov  R2, R7

    Constant:
    li   R8, TOKEN_UNQUOTED
    bl   @PutByte

    ; The place after the token is the length's, and the character is read again.
    mov  @Scratchpad + $0A, R5

    ReadAgain:
    bl   @BackUp

    ToPutNext:
    jmp  WordStart::ToPutNextToo
.endproc

;; The routine for characters of a name after CALL or SUB.
;; Entry: Back = ends the text before this character; End = the same at the line's end
.proc CallName
    andi R0, (KIND_LETTER | KIND_DIGIT | KIND_SMALL) * $100
    jne  PutLetter
    mov  R8, R8
    jeq  End

    Back:
    bl   @BackUp

    End:
    li   R7, WordStart
    jmp  QuotedText::EndText

    PutLetter:
    bl   @MakeCapital
    b    @WordStart::ToPutNextToo
.endproc

;; The routine for the start of a name after CALL or SUB.
.proc CallNameStart
    jlt  WordStart::ToNext
    mov  R0, R0
    jeq  TooLong::Syntax
    andi R0, (KIND_LETTER | KIND_SMALL) * $100
    jeq  TooLong::Syntax
    li   R7, CallName
    jmp  ItemStart::Constant
.endproc

;; Starts a number.
.proc NumberStart
    li   R7, NumberText
    clr  @Arg
    jmp  ItemStart::Constant
.endproc

;; The routine for characters of a number. A sign can only be after the E.
;; Entry: OnlyOnce = stops with a syntax error when the status isn't equal
.proc NumberText
    mov  R8, R8
    jeq  CallName::End
    sla  R0, 2
    jlt  Letter
    sla  R0, 3
    jnc  NoSign
    mov  @Arg, R0

    NoSign:
    clr  @Arg
    jlt  ItemStart::ToPutNext
    jmp  CallName::Back

    Letter:
    ci   R8, 'E'
    jne  CallName::Back
    mov  @Arg, R0

    OnlyOnce:
    jne  TooLong::Syntax
    seto @Arg
    jmp  ItemStart::ToPutNext
.endproc

;; The routine for a number that is a line's.
;; Entry: NoNumber = something else is there
.proc LineNumber
    mov  R8, R8
    jeq  TooLong::Finish
    bl   @ReadLineNumber
    mov  R0, R0
    jeq  NoNumber
    li   R8, TOKEN_LINE_NUMBER
    bl   @PutByte
    mov  R0, R8
    swpb R8
    bl   @PutByte
    srl  R8, 8
    jmp  ItemStart::ToPutNext

    NoNumber:
    b    @Crunch::NoLineNumbers
.endproc

;; The routine for what is after the device's name of LIST: a colon.
.proc AfterDevice
    jlt  CallNameStart
    mov  R8, R8
    jeq  TooLong::Finish
    ci   R8, ':'
    jne  TooLong::Syntax
    li   R8, TOKEN_COLON
    b    @WordStart::ToEnd
.endproc

;; Ends with an error: the line is too long.
;; Entry: BadLineNumber, Syntax = with another one; Finish = without one
.proc TooLong
    inc  @BasicError
    dect @Scratchpad + $0A

    BadLineNumber:
    inc  @BasicError

    Syntax:
    inc  @BasicError

    Finish:
    b    @WordStart::Finish
.endproc

;; Goes back by a character on the screen, but for those at the rows' ends.
;; Out: ScreenPlace = the last character's place
.proc BackUp
    dec  @ScreenPlace
    movb @ScreenPlace + 1, *R15
    nop
    movb @ScreenPlace, *R15
    li   R0, EDGE * $100
    sb   @VdpReadData, R0
    jeq  BackUp
    b    *R11
.endproc

;; Puts a byte with the tokens.
;; In: R4 = the byte's address, R8's low byte
;; Entry: Return = returns
.proc PutByte
    mov  @Scratchpad + $0A, R1
    ci   R1, CrunchBuffer + $9E
    jh   TooLong
    movb @R1_LOW, *R15
    ori  R1, VDP_WRITE
    movb R1, *R15
    inc  @Scratchpad + $0A
    movb *R4, @VdpWriteData

    Return:
    b    *R11
.endproc

;; Reads a line's number from the screen.
;; In: R8 = the first character
;; Out: R0 = the number, or 0 without one; R8 = 0 after a number, and unchanged without one
;; Uses: R1, R2, R3
.proc ReadLineNumber
    mov  R11, R3
    mov  R8, R0
    li   R2, 10
    ai   R0, -'0'
    c    R0, R2
    jl   Next
    clr  R0
    b    *R3

    NextDigit:
    mpy  R2, R0
    mov  R0, R0
    jne  TooLong::BadLineNumber
    mov  R1, R0
    a    R8, R0
    jlt  TooLong::BadLineNumber

    Next:
    bl   @GetScreenCharacter
    movb R1, *R4
    jeq  Done
    ai   R8, -'0'
    c    R8, R2
    jl   NextDigit
    dec  @ScreenPlace

    Done:
    clr  R8
    mov  R0, R0
    jeq  TooLong::BadLineNumber
    b    *R3
.endproc

;; The words that can have lines' numbers after them.
LineNumberTokens:
    .byte TOKEN_ELSE
    .byte TOKEN_GO
    .byte TOKEN_GOTO
    .byte TOKEN_GOSUB
    .byte TOKEN_RETURN
    .byte TOKEN_BREAK
    .byte TOKEN_UNBREAK
    .byte TOKEN_RESTORE
    .byte TOKEN_ERROR
    .byte TOKEN_RUN
    .byte TOKEN_THEN
    .byte TOKEN_USING
    .byte END_OF_WORDS, 0

;; The words with a routine of their own in <WordStart>, which is that far behind <WordStart::Special>.
SpecialTokens:
    specialentry COMMAND_LIST, WordStart::List
    specialentry COMMAND_OLD, WordStart::Data
    specialentry COMMAND_SAVE, WordStart::Data
    specialentry COMMAND_MERGE, WordStart::Data
    specialentry TOKEN_STATEMENT_END, WordStart::Special
    specialentry TOKEN_TAIL_REMARK, WordStart::ToPutNextToo
    specialentry TOKEN_DATA, WordStart::Data
    specialentry TOKEN_REM, WordStart::ToPutNextToo
    specialentry TOKEN_CALL, WordStart::Call
    specialentry TOKEN_SUB, WordStart::Sub
    specialentry TOKEN_IMAGE, WordStart::Image
    .byte END_OF_WORDS, 0

;; Makes a capital of a small letter.
;; In: R0 = the character's kind; R8 = the character
.proc MakeCapital
    andi R0, KIND_SMALL * $100
    jeq  Return
    sb   @WordStart::NameTooLong + 1, *R4 ; $20

    Return:
    b    *R11
.endproc

Unused7:
    .res 4, 0

Bank2Crc:
    .dbyt $C68C                 ; the CRC of the bank, as in <CommonCrc>
