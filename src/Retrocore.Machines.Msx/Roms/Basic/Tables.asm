; retrocore: style=strict

;; BASIC's tables: the statements' and functions' routines, the reserved words, the operators and the messages.

;; One statement's routine, at the offset of its token from `END`.
;; Parameters: handler = the routine, token = the token
.macro Statement handler, token
    .assert * - StatementTable = (token - TOKEN_END) * 2, "The handler is at its token."
    .word handler
.endmacro

;; One function's routine, at the offset of its number from `LEFT$`.
;; Parameters: handler = the routine, number = the function number
.macro Function handler, number
    .assert * - FunctionTable = ((number & $7F) - 1) * 2, "The function is at its number."
    .word handler
.endmacro

;; A reserved word: its letters after the first, the last with bit 7 set, then its token. A function's is its number
;; less $80 (for ABS, <FUNCTION_ABS> & $7F), which <Tokenize> stores after <TOKEN_FUNCTION>.
;; Parameters: rest = the letters after the first, token = the token
.macro ReservedWord rest, token
    .repeat .strlen(rest) - 1, index
        .byte .strat(rest, index)
    .endrepeat
    .byte .strat(rest, .strlen(rest) - 1) | $80, token
.endmacro

;; One operator's precedence, at the offset of its token from `+`.
;; Parameters: value = the precedence, token = the operator's token
.macro Precedence value, token
    .assert * - OperatorPrecedence = token - TOKEN_PLUS, "The precedence is at its token."
    .byte value
.endmacro

;; The routine that converts the <Accumulator> to a type, at twice the type's low three bits.
;; Parameters: handler = the routine, or zero, type = the type, as in <ValueType>
.macro TypeConversion handler, type
    .assert * - TypeConversions = (type & 7) * 2, "The conversion is at its type."
    .word handler
.endmacro

;; One arithmetic routine in an operator table: add, subtract, multiply, divide, power, then compare.
;; Parameters: table = the table, handler = the routine, index = 0 to 5
.macro Operator table, handler, index
    .assert * - table = index * 2, "The operator is in its place."
    .word handler
.endmacro

;; Each statement's routine, by its token from `END`. <ExecuteStatement> dispatches through it.
;; Also: STMDSP (GWBAS)
StatementTable:
    Statement EndStatement, TOKEN_END
    Statement ForStatement, TOKEN_FOR
    Statement NextLoopStatement, TOKEN_NEXT
    Statement DataStatement, TOKEN_DATA
    Statement InputStatement, TOKEN_INPUT
    Statement DimStatement, TOKEN_DIM
    Statement ReadStatement, TOKEN_READ
    Statement LetStatement, TOKEN_LET
    Statement GotoStatement, TOKEN_GOTO
    Statement RunStatement, TOKEN_RUN
    Statement IfStatement, TOKEN_IF
    Statement RestoreStatement, TOKEN_RESTORE
    Statement GosubStatement, TOKEN_GOSUB
    Statement ReturnStatement, TOKEN_RETURN
    Statement RemStatement, TOKEN_REM
    Statement StopStatement, TOKEN_STOP
    Statement PrintStatement, TOKEN_PRINT
    Statement ClearStatement, TOKEN_CLEAR
    Statement ListStatement, TOKEN_LIST
    Statement NewStatement, TOKEN_NEW
    Statement OnStatement, TOKEN_ON
    Statement WaitStatement, TOKEN_WAIT
    Statement DefStatement, TOKEN_DEF
    Statement PokeStatement, TOKEN_POKE
    Statement ContStatement, TOKEN_CONT
    Statement CsaveStatement, TOKEN_CSAVE
    Statement CloadStatement, TOKEN_CLOAD
    Statement OutStatement, TOKEN_OUT
    Statement LprintStatement, TOKEN_LPRINT
    Statement LlistStatement, TOKEN_LLIST
    .if MODEL < MODEL_FSA1WX
    Statement Bios::ClearScreen, TOKEN_CLS
    .else
    Statement ClearScreenStatement, TOKEN_CLS
    .endif
    Statement WidthStatement, TOKEN_WIDTH
    Statement RemStatement, TOKEN_ELSE            ; the rest of the line is skipped
    Statement TronStatement, TOKEN_TRON
    Statement TroffStatement, TOKEN_TROFF
    Statement SwapStatement, TOKEN_SWAP
    Statement EraseStatement, TOKEN_ERASE
    Statement ErrorStatement, TOKEN_ERROR
    Statement ResumeStatement, TOKEN_RESUME
    Statement DeleteStatement, TOKEN_DELETE
    Statement AutoStatement, TOKEN_AUTO
    Statement RenumStatement, TOKEN_RENUM
    Statement DefstrStatement, TOKEN_DEFSTR
    Statement DefintStatement, TOKEN_DEFINT
    Statement DefsngStatement, TOKEN_DEFSNG
    Statement DefdblStatement, TOKEN_DEFDBL
    Statement LineStatement, TOKEN_LINE
    Statement OpenStatement, TOKEN_OPEN
    Statement FieldStatement, TOKEN_FIELD
    Statement GetStatement, TOKEN_GET
    Statement PutStatement, TOKEN_PUT
    Statement CloseStatement, TOKEN_CLOSE
    Statement LoadStatement, TOKEN_LOAD
    Statement MergeStatement, TOKEN_MERGE
    Statement FilesStatement, TOKEN_FILES
    Statement LsetStatement, TOKEN_LSET
    Statement RsetStatement, TOKEN_RSET
    Statement SaveStatement, TOKEN_SAVE
    Statement LfilesStatement, TOKEN_LFILES
    Statement CircleStatement, TOKEN_CIRCLE
    Statement ColorStatement, TOKEN_COLOR
    Statement DrawStatement, TOKEN_DRAW
    Statement PaintStatement, TOKEN_PAINT
    Statement Bios::Beep, TOKEN_BEEP
    Statement PlayStatement, TOKEN_PLAY
    Statement PsetStatement, TOKEN_PSET
    Statement PresetStatement, TOKEN_PRESET
    Statement SoundStatement, TOKEN_SOUND
    Statement ScreenStatement, TOKEN_SCREEN
    Statement VpokeStatement, TOKEN_VPOKE
    Statement SpriteStatement, TOKEN_SPRITE
    Statement VdpStatement, TOKEN_VDP
    Statement BaseStatement, TOKEN_BASE
    Statement CallStatement, TOKEN_CALL
    Statement TimeStatement, TOKEN_TIME
    Statement KeyStatement, TOKEN_KEY
    Statement MaxStatement, TOKEN_MAX
    Statement MotorStatement, TOKEN_MOTOR
    Statement BloadStatement, TOKEN_BLOAD
    Statement BsaveStatement, TOKEN_BSAVE
    Statement DskoStatement, TOKEN_DSKO
    Statement SetStatement, TOKEN_SET
    Statement NameStatement, TOKEN_NAME
    Statement KillStatement, TOKEN_KILL
    Statement IplStatement, TOKEN_IPL
    Statement CopyStatement, TOKEN_COPY
    Statement CmdStatement, TOKEN_CMD
    Statement LocateStatement, TOKEN_LOCATE

;; Each function's routine, by its number from `LEFT$`.
;; Also: FUNDSP (GWBAS)
FunctionTable:
    Function LeftFunction, FUNCTION_LEFT
    Function RightFunction, FUNCTION_RIGHT
    Function MidFunction, FUNCTION_MID
    Function SgnFunction, FUNCTION_SGN
    Function IntFunction, FUNCTION_INT
    Function AbsFunction, FUNCTION_ABS
    Function SqrFunction, FUNCTION_SQR
    Function RndFunction, FUNCTION_RND
    Function SinFunction, FUNCTION_SIN
    Function LogFunction, FUNCTION_LOG
    Function ExpFunction, FUNCTION_EXP
    Function CosFunction, FUNCTION_COS
    Function TanFunction, FUNCTION_TAN
    Function AtnFunction, FUNCTION_ATN
    Function FreFunction, FUNCTION_FRE
    Function InpFunction, FUNCTION_INP
    Function PosFunction, FUNCTION_POS
    Function LenFunction, FUNCTION_LEN
    Function StrFunction, FUNCTION_STR
    Function ValFunction, FUNCTION_VAL
    Function AscFunction, FUNCTION_ASC
    Function ChrFunction, FUNCTION_CHR
    Function PeekFunction, FUNCTION_PEEK
    Function VpeekFunction, FUNCTION_VPEEK
    Function SpaceFunction, FUNCTION_SPACE
    Function OctFunction, FUNCTION_OCT
    Function HexFunction, FUNCTION_HEX
    Function LposFunction, FUNCTION_LPOS
    Function BinFunction, FUNCTION_BIN
    Function CintFunction, FUNCTION_CINT
    Function CsngFunction, FUNCTION_CSNG
    Function CdblFunction, FUNCTION_CDBL
    Function FixFunction, FUNCTION_FIX
    Function StickFunction, FUNCTION_STICK
    Function StrigFunction, FUNCTION_STRIG
    Function PdlFunction, FUNCTION_PDL
    Function PadFunction, FUNCTION_PAD
    Function DskfFunction, FUNCTION_DSKF
    Function FposFunction, FUNCTION_FPOS
    Function CviFunction, FUNCTION_CVI
    Function CvsFunction, FUNCTION_CVS
    Function CvdFunction, FUNCTION_CVD
    Function EofFunction, FUNCTION_EOF
    Function LocFunction, FUNCTION_LOC
    Function LofFunction, FUNCTION_LOF
    Function MkiFunction, FUNCTION_MKI
    Function MksFunction, FUNCTION_MKS
    Function MkdFunction, FUNCTION_MKD

;; Each letter's list of reserved words, A to Z. <Tokenize> picks a list by a word's first letter.
;; Also: ALPTAB (GWBAS)
ReservedWordIndex:
    .word WordsA, WordsB, WordsC, WordsD, WordsE, WordsF, WordsG
    .word WordsH, WordsI, WordsJ, WordsK, WordsL, WordsM, WordsN
    .word WordsO, WordsP, WordsQ, WordsR, WordsS, WordsT, WordsU
    .word WordsV, WordsW, WordsX, WordsY, WordsZ

;; The reserved words that start with A. The list ends with a zero.
;; Also: ATAB (GWBAS)
WordsA:
    ReservedWord "UTO", TOKEN_AUTO
    ReservedWord "ND", TOKEN_AND
    ReservedWord "BS", FUNCTION_ABS & $7F
    ReservedWord "TN", FUNCTION_ATN & $7F
    ReservedWord "SC", FUNCTION_ASC & $7F
    ReservedWord "TTR$", TOKEN_ATTR
    .byte 0

;; The reserved words that start with B. The list ends with a zero.
;; Also: BTAB (GWBAS)
WordsB:
    ReservedWord "ASE", TOKEN_BASE
    ReservedWord "SAVE", TOKEN_BSAVE
    ReservedWord "LOAD", TOKEN_BLOAD
    ReservedWord "EEP", TOKEN_BEEP
    ReservedWord "IN$", FUNCTION_BIN & $7F
    .byte 0

;; The reserved words that start with C. The list ends with a zero.
;; Also: CTAB (GWBAS)
WordsC:
    ReservedWord "ALL", TOKEN_CALL
    ReservedWord "LOSE", TOKEN_CLOSE
    ReservedWord "OPY", TOKEN_COPY
    ReservedWord "ONT", TOKEN_CONT
    ReservedWord "LEAR", TOKEN_CLEAR
    ReservedWord "LOAD", TOKEN_CLOAD
    ReservedWord "SAVE", TOKEN_CSAVE
    ReservedWord "SRLIN", TOKEN_CSRLIN
    ReservedWord "INT", FUNCTION_CINT & $7F
    ReservedWord "SNG", FUNCTION_CSNG & $7F
    ReservedWord "DBL", FUNCTION_CDBL & $7F
    ReservedWord "VI", FUNCTION_CVI & $7F
    ReservedWord "VS", FUNCTION_CVS & $7F
    ReservedWord "VD", FUNCTION_CVD & $7F
    ReservedWord "OS", FUNCTION_COS & $7F
    ReservedWord "HR$", FUNCTION_CHR & $7F
    ReservedWord "IRCLE", TOKEN_CIRCLE
    ReservedWord "OLOR", TOKEN_COLOR
    ReservedWord "LS", TOKEN_CLS
    ReservedWord "MD", TOKEN_CMD
    .byte 0

;; The reserved words that start with D. The list ends with a zero.
;; Also: DTAB (GWBAS)
WordsD:
    ReservedWord "ELETE", TOKEN_DELETE
    ReservedWord "ATA", TOKEN_DATA
    ReservedWord "IM", TOKEN_DIM
    ReservedWord "EFSTR", TOKEN_DEFSTR
    ReservedWord "EFINT", TOKEN_DEFINT
    ReservedWord "EFSNG", TOKEN_DEFSNG
    ReservedWord "EFDBL", TOKEN_DEFDBL
    ReservedWord "SKO$", TOKEN_DSKO
    ReservedWord "EF", TOKEN_DEF
    ReservedWord "SKI$", TOKEN_DSKI
    ReservedWord "SKF", FUNCTION_DSKF & $7F
    ReservedWord "RAW", TOKEN_DRAW
    .byte 0

;; The reserved words that start with E. The list ends with a zero.
;; Also: ETAB (GWBAS)
WordsE:
    ReservedWord "LSE", TOKEN_ELSE
    ReservedWord "ND", TOKEN_END
    ReservedWord "RASE", TOKEN_ERASE
    ReservedWord "RROR", TOKEN_ERROR
    ReservedWord "RL", TOKEN_ERL
    ReservedWord "RR", TOKEN_ERR
    ReservedWord "XP", FUNCTION_EXP & $7F
    ReservedWord "OF", FUNCTION_EOF & $7F
    ReservedWord "QV", TOKEN_EQV
    .byte 0

;; The reserved words that start with F. The list ends with a zero.
;; Also: FTAB (GWBAS)
WordsF:
    ReservedWord "OR", TOKEN_FOR
    ReservedWord "IELD", TOKEN_FIELD
    ReservedWord "ILES", TOKEN_FILES
    ReservedWord "N", TOKEN_FN
    ReservedWord "RE", FUNCTION_FRE & $7F
    ReservedWord "IX", FUNCTION_FIX & $7F
    ReservedWord "POS", FUNCTION_FPOS & $7F
    .byte 0

;; The reserved words that start with G. The list ends with a zero.
;; Also: GTAB (GWBAS)
WordsG:
    ReservedWord "OTO", TOKEN_GOTO
    ReservedWord "O TO", TOKEN_GOTO
    ReservedWord "OSUB", TOKEN_GOSUB
    ReservedWord "ET", TOKEN_GET
    .byte 0

;; The reserved words that start with H. The list ends with a zero.
;; Also: HTAB (GWBAS)
WordsH:
    ReservedWord "EX$", FUNCTION_HEX & $7F
    .byte 0

;; The reserved words that start with I. The list ends with a zero.
;; Also: ITAB (GWBAS)
WordsI:
    ReservedWord "NPUT", TOKEN_INPUT
    ReservedWord "F", TOKEN_IF
    ReservedWord "NSTR", TOKEN_INSTR
    ReservedWord "NT", FUNCTION_INT & $7F
    ReservedWord "NP", FUNCTION_INP & $7F
    ReservedWord "MP", TOKEN_IMP
    ReservedWord "NKEY$", TOKEN_INKEY
    ReservedWord "PL", TOKEN_IPL
    .byte 0

;; No reserved word starts with J.
;; Also: JTAB (GWBAS)
WordsJ:
    .byte 0

;; The reserved words that start with K. The list ends with a zero.
;; Also: KTAB (GWBAS)
WordsK:
    ReservedWord "ILL", TOKEN_KILL
    ReservedWord "EY", TOKEN_KEY
    .byte 0

;; The reserved words that start with L. The list ends with a zero.
;; Also: LTAB (GWBAS)
WordsL:
    ReservedWord "PRINT", TOKEN_LPRINT
    ReservedWord "LIST", TOKEN_LLIST
    ReservedWord "POS", FUNCTION_LPOS & $7F
    ReservedWord "ET", TOKEN_LET
    ReservedWord "OCATE", TOKEN_LOCATE
    ReservedWord "INE", TOKEN_LINE
    ReservedWord "OAD", TOKEN_LOAD
    ReservedWord "SET", TOKEN_LSET
    ReservedWord "IST", TOKEN_LIST
    ReservedWord "FILES", TOKEN_LFILES
    ReservedWord "OG", FUNCTION_LOG & $7F
    ReservedWord "OC", FUNCTION_LOC & $7F
    ReservedWord "EN", FUNCTION_LEN & $7F
    ReservedWord "EFT$", FUNCTION_LEFT & $7F
    ReservedWord "OF", FUNCTION_LOF & $7F
    .byte 0

;; The reserved words that start with M. The list ends with a zero.
;; Also: MTAB (GWBAS)
WordsM:
    ReservedWord "OTOR", TOKEN_MOTOR
    ReservedWord "ERGE", TOKEN_MERGE
    ReservedWord "OD", TOKEN_MOD
    ReservedWord "KI$", FUNCTION_MKI & $7F
    ReservedWord "KS$", FUNCTION_MKS & $7F
    ReservedWord "KD$", FUNCTION_MKD & $7F
    ReservedWord "ID$", FUNCTION_MID & $7F
    ReservedWord "AX", TOKEN_MAX
    .byte 0

;; The reserved words that start with N. The list ends with a zero.
;; Also: NTAB (GWBAS)
WordsN:
    ReservedWord "EXT", TOKEN_NEXT
    ReservedWord "AME", TOKEN_NAME
    ReservedWord "EW", TOKEN_NEW
    ReservedWord "OT", TOKEN_NOT
    .byte 0

;; The reserved words that start with O. The list ends with a zero.
;; Also: OTAB (GWBAS)
WordsO:
    ReservedWord "PEN", TOKEN_OPEN
    ReservedWord "UT", TOKEN_OUT
    ReservedWord "N", TOKEN_ON
    ReservedWord "R", TOKEN_OR
    ReservedWord "CT$", FUNCTION_OCT & $7F
    ReservedWord "FF", TOKEN_OFF
    .byte 0

;; The reserved words that start with P. The list ends with a zero.
;; Also: PTAB (GWBAS)
WordsP:
    ReservedWord "RINT", TOKEN_PRINT
    ReservedWord "UT", TOKEN_PUT
    ReservedWord "OKE", TOKEN_POKE
    ReservedWord "OS", FUNCTION_POS & $7F
    ReservedWord "EEK", FUNCTION_PEEK & $7F
    ReservedWord "SET", TOKEN_PSET
    ReservedWord "RESET", TOKEN_PRESET
    ReservedWord "OINT", TOKEN_POINT
    ReservedWord "AINT", TOKEN_PAINT
    ReservedWord "DL", FUNCTION_PDL & $7F
    ReservedWord "AD", FUNCTION_PAD & $7F
    ReservedWord "LAY", TOKEN_PLAY
    .byte 0

;; No reserved word starts with Q.
;; Also: QTAB (GWBAS)
WordsQ:
    .byte 0

;; The reserved words that start with R. The list ends with a zero.
;; Also: RTAB (GWBAS)
WordsR:
    ReservedWord "ETURN", TOKEN_RETURN
    ReservedWord "EAD", TOKEN_READ
    ReservedWord "UN", TOKEN_RUN
    ReservedWord "ESTORE", TOKEN_RESTORE
    ReservedWord "EM", TOKEN_REM
    ReservedWord "ESUME", TOKEN_RESUME
    ReservedWord "SET", TOKEN_RSET
    ReservedWord "IGHT$", FUNCTION_RIGHT & $7F
    ReservedWord "ND", FUNCTION_RND & $7F
    ReservedWord "ENUM", TOKEN_RENUM
    .byte 0

;; The reserved words that start with S. The list ends with a zero.
;; Also: STAB (GWBAS)
WordsS:
    ReservedWord "CREEN", TOKEN_SCREEN
    ReservedWord "PRITE", TOKEN_SPRITE
    ReservedWord "TOP", TOKEN_STOP
    ReservedWord "WAP", TOKEN_SWAP
    ReservedWord "ET", TOKEN_SET
    ReservedWord "AVE", TOKEN_SAVE
    ReservedWord "PC(", TOKEN_SPC
    ReservedWord "TEP", TOKEN_STEP
    ReservedWord "GN", FUNCTION_SGN & $7F
    ReservedWord "QR", FUNCTION_SQR & $7F
    ReservedWord "IN", FUNCTION_SIN & $7F
    ReservedWord "TR$", FUNCTION_STR & $7F
    ReservedWord "TRING$", TOKEN_STRING
    ReservedWord "PACE$", FUNCTION_SPACE & $7F
    ReservedWord "OUND", TOKEN_SOUND
    ReservedWord "TICK", FUNCTION_STICK & $7F
    ReservedWord "TRIG", FUNCTION_STRIG & $7F
    .byte 0

;; The reserved words that start with T. The list ends with a zero.
;; Also: TTAB (GWBAS)
WordsT:
    ReservedWord "HEN", TOKEN_THEN
    ReservedWord "RON", TOKEN_TRON
    ReservedWord "ROFF", TOKEN_TROFF
    ReservedWord "AB(", TOKEN_TAB
    ReservedWord "O", TOKEN_TO
    ReservedWord "IME", TOKEN_TIME
    ReservedWord "AN", FUNCTION_TAN & $7F
    .byte 0

;; The reserved words that start with U. The list ends with a zero.
;; Also: UTAB (GWBAS)
WordsU:
    ReservedWord "SING", TOKEN_USING
    ReservedWord "SR", TOKEN_USR
    .byte 0

;; The reserved words that start with V. The list ends with a zero.
;; Also: VTAB (GWBAS)
WordsV:
    ReservedWord "AL", FUNCTION_VAL & $7F
    ReservedWord "ARPTR", TOKEN_VARPTR
    ReservedWord "DP", TOKEN_VDP
    ReservedWord "POKE", TOKEN_VPOKE
    ReservedWord "PEEK", FUNCTION_VPEEK & $7F
    .byte 0

;; The reserved words that start with W. The list ends with a zero.
;; Also: WTAB (GWBAS)
WordsW:
    ReservedWord "IDTH", TOKEN_WIDTH
    ReservedWord "AIT", TOKEN_WAIT
    .byte 0

;; The reserved words that start with X. The list ends with a zero.
;; Also: XTAB (GWBAS)
WordsX:
    ReservedWord "OR", TOKEN_XOR
    .byte 0

;; No reserved word starts with Y.
;; Also: YTAB (GWBAS)
WordsY:
    .byte 0

;; No reserved word starts with Z.
;; Also: ZTAB (GWBAS)
WordsZ:
    .byte 0

;; The operators that are single characters, each with bit 7 set and then its token, ending with a zero.
;; <Tokenize> looks a character up here when no reserved word starts with it.
;; Also: SPCTAB (GWBAS)
OperatorCharacters:
    .byte '+' | $80, TOKEN_PLUS
    .byte '-' | $80, TOKEN_MINUS
    .byte '*' | $80, TOKEN_TIMES
    .byte '/' | $80, TOKEN_DIVIDE
    .byte '^' | $80, TOKEN_POWER
    .byte $DC, TOKEN_IDIV                ; '\' | $80, integer division
    .byte $A7, TOKEN_APOSTROPHE          ; apostrophe with bit 7 set: a remark
    .byte '>' | $80, TOKEN_GREATER
    .byte '=' | $80, TOKEN_EQUAL
    .byte '<' | $80, TOKEN_LESS
    .byte 0

;; Each operator's precedence, by its token less `+`. <EvaluateExpression> applies the operator on its left first when
;; that one's precedence is at least as high.
;; Also: OPTAB (GWBAS)
OperatorPrecedence:
    Precedence 121, TOKEN_PLUS
    Precedence 121, TOKEN_MINUS
    Precedence 124, TOKEN_TIMES
    Precedence 124, TOKEN_DIVIDE
    Precedence 127, TOKEN_POWER
    Precedence 80, TOKEN_AND
    Precedence 70, TOKEN_OR
    Precedence 60, TOKEN_XOR
    Precedence 50, TOKEN_EQV
    Precedence 40, TOKEN_IMP
    Precedence 122, TOKEN_MOD
    Precedence 123, TOKEN_IDIV

;; The routines that convert the <Accumulator> to a type, for `LET` to make a value its variable's type. The index is
;; the type's low three bits: double (8), then none, integer (2), string (3) and single (4).
;; Also: FRCTBL (GWBAS)
TypeConversions:
    TypeConversion CdblFunction, 8
    TypeConversion 0, 1
    TypeConversion CintFunction, 2
    TypeConversion CheckString, 3           ; a type mismatch unless it is a string
    TypeConversion CsngFunction, 4

;; The operators for two double-precision operands, which <ApplyOperator> calls.
;; Also: DBLDSP (GWBAS)
DoubleOperators:
    Operator DoubleOperators, AddDouble, 0
    Operator DoubleOperators, SubtractDouble, 1
    Operator DoubleOperators, MultiplyDouble, 2
    Operator DoubleOperators, DivideDouble, 3
    Operator DoubleOperators, PowerDouble, 4
    Operator DoubleOperators, CompareDouble, 5

;; The operators for two single-precision operands, which <ApplyOperator> calls.
;; Also: SNGDSP (GWBAS)
SingleOperators:
    Operator SingleOperators, AddSingle, 0
    Operator SingleOperators, SubtractSingle, 1
    Operator SingleOperators, MultiplySingle, 2
    Operator SingleOperators, DivideSingle, 3
    Operator SingleOperators, PowerSingle, 4
    Operator SingleOperators, CompareSingle, 5

;; The operators for two integers, which <ApplyOperator> calls. The division gives a real number.
;; Also: INTDSP (GWBAS)
IntegerOperators:
    Operator IntegerOperators, AddIntegers, 0
    Operator IntegerOperators, SubtractIntegers, 1
    Operator IntegerOperators, MultiplyIntegers, 2
    Operator IntegerOperators, DivideIntegers, 3
    Operator IntegerOperators, PowerIntegers, 4
    Operator IntegerOperators, CompareIntegers, 5

;; The error messages, each ending with a zero, packed in order. <ReportError> counts zeros from the first. A code from
;; 50 on is reduced by 24 first, so those texts follow code 25's.
;; Also: ERRTAB (GWBAS)
ErrorMessages:
    .byte 0
    .byte "NEXT without FOR", 0
    .byte "Syntax error", 0
    .byte "RETURN without GOSUB", 0
    .byte "Out of DATA", 0
    .byte "Illegal function call", 0
    .byte "Overflow", 0
    .byte "Out of memory", 0
    .byte "Undefined line number", 0
    .byte "Subscript out of range", 0
    .byte "Redimensioned array", 0
    .byte "Division by zero", 0
    .byte "Illegal direct", 0
    .byte "Type mismatch", 0
    .byte "Out of string space", 0
    .byte "String too long", 0
    .byte "String formula too complex", 0
    .byte "Can't CONTINUE", 0
    .byte "Undefined user function", 0
    .byte "Device I/O error", 0
    .byte "Verify error", 0
    .byte "No RESUME", 0
    .byte "RESUME without error", 0
    .byte "Unprintable error", 0
    .byte "Missing operand", 0
    .byte "Line buffer overflow", 0
    .byte "FIELD overflow", 0
    .byte "Internal error", 0
    .byte "Bad file number", 0
    .byte "File not found", 0
    .byte "File already open", 0
    .byte "Input past end", 0
    .byte "Bad file name", 0
    .byte "Direct statement in file", 0
    .byte "Sequential I/O only", 0
    .byte "File not OPEN", 0

;; Printed between a message and its line number.
;; Also: INTXT (GWBAS)
InText:
    .byte " in "

;; A text of no characters: the zero that ends <InText>.
EmptyText:
    .byte 0

;; Printed when BASIC waits for a command.
;; Also: REDDY (GWBAS)
ReadyMessage:
    .byte "Ok", CHAR_RETURN, CHAR_LINE_FEED, 0

;; Printed where a program stops.
;; Also: BRKTXT (GWBAS)
BreakMessage:
    .byte "Break", 0
