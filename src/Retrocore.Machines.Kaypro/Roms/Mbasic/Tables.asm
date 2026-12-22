; retrocore: style=strict
;; MBASIC 5.21: statement and function dispatch, reserved words, operators and error messages
;;
;; The interpreter's constant tables, at $0103-$0773, after the jump to <Initialize>. GW-BASIC keeps the dispatch
;; tables and the reserved words in IBMRES.ASM, and the operator tables and the error messages in GWDATA.ASM.
;;
;; <IntegerConversions>, at $0103 and $0105, gives a USR routine the addresses of <CintFunction> and
;; <SingleToInteger::StoreInteger>. <StatementTable> holds each statement's routine by its token, and <FunctionTable>
;; each function's by its number. <ReservedWordIndex> points to each letter's list in <ReservedWords>.
;; <OperatorCharacters> holds the operators that are single characters, and <OperatorPrecedence> each operator's
;; precedence. <TypeConversions> makes a value a variable's type. <DoubleOperators>, <SingleOperators> and
;; <IntegerOperators> are the arithmetic for two operands of one type. <ErrorMessages> holds the texts <ReportError>
;; counts through.

;; One statement's routine, at the offset of its token from `END`. A handler of zero is not a statement.
;; Parameters: handler = the routine, or zero, token = the token
.macro Statement handler, token
    .assert * - StatementTable = (token - TOKEN_END) * 2, "The handler is at its token."
    .word handler
.endmacro

;; One function's routine, at the offset of its number from `LEFT$`. A handler of zero is not a function.
;; Parameters: handler = the routine, or zero, number = the function number
.macro Function handler, number
    .assert * - FunctionTable = ((number & $7F) - 1) * 2, "The function is at its number."
    .word handler
.endmacro

;; One operator's precedence, at the offset of its token from `+`.
;; Parameters: value = the precedence, token = the operator's token
.macro Precedence value, token
    .assert * - OperatorPrecedence = token - TOKEN_PLUS, "The precedence is at its token."
    .byte value
.endmacro

;; The routine that converts <Fac> to a type, at twice the type's low three bits.
;; Parameters: handler = the routine, or zero, type = the type, as in <ValueType>
.macro TypeConversion handler, type
    .assert * - TypeConversions = (type & 7) * 2, "The conversion is at its type."
    .word handler
.endmacro

;; One arithmetic routine in an operator table: add, subtract, multiply, divide, then compare.
;; Parameters: table = the table, handler = the routine, index = 0 to 4
.macro Operator table, handler, index
    .assert * - table = index * 2, "The operator is in its place."
    .word handler
.endmacro

.assert * = $0103, "USR routines read the integer conversions at $0103."

;; The addresses of <CintFunction> and <SingleToInteger::StoreInteger>, at $0103 and $0105, which the MBASIC manual
;; gives USR routines. <CintFunction> converts the number in the accumulator to an integer in HL.
;; <SingleToInteger::StoreInteger> stores HL into <AccumulatorLow> and sets the type to integer.
IntegerConversions:
    .word CintFunction, SingleToInteger::StoreInteger

;; Each statement's routine, by its token from `END`. <ExecuteStatement> dispatches through it. A zero is not a
;; statement.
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
    Statement NullStatement, TOKEN_NULL
    Statement WaitStatement, TOKEN_WAIT
    Statement DefStatement, TOKEN_DEF
    Statement PokeStatement, TOKEN_POKE
    Statement ContStatement, TOKEN_CONT
    Statement SyntaxError, $9B      ; no reserved word
    Statement SyntaxError, $9C      ; no reserved word
    Statement OutStatement, TOKEN_OUT
    Statement LprintStatement, TOKEN_LPRINT
    Statement LlistStatement, TOKEN_LLIST
    Statement 0, $A0                ; no reserved word
    Statement WidthStatement, TOKEN_WIDTH
    Statement RemStatement, TOKEN_ELSE ; reached after THEN, so skipped like REM
    Statement TronStatement, TOKEN_TRON
    Statement TroffStatement, TOKEN_TROFF
    Statement SwapStatement, TOKEN_SWAP
    Statement EraseStatement, TOKEN_ERASE
    Statement EditStatement, TOKEN_EDIT
    Statement ErrorStatement, TOKEN_ERROR
    Statement ResumeStatement, TOKEN_RESUME
    Statement DeleteStatement, TOKEN_DELETE
    Statement AutoStatement, TOKEN_AUTO
    Statement RenumStatement, TOKEN_RENUM
    Statement DefString, TOKEN_DEFSTR
    Statement DefInteger, TOKEN_DEFINT
    Statement DefSingle, TOKEN_DEFSNG
    Statement DefDouble, TOKEN_DEFDBL
    Statement LineInputStatement, TOKEN_LINE
    Statement 0, $B2                ; no reserved word
    Statement 0, $B3                ; no reserved word
    Statement WhileStatement, TOKEN_WHILE
    Statement WendStatement, TOKEN_WEND
    Statement CallStatement, TOKEN_CALL
    Statement WriteStatement, TOKEN_WRITE
    Statement DataStatement, TOKEN_COMMON ; skipped like DATA; CHAIN reads it
    Statement ChainStatement, TOKEN_CHAIN
    Statement OptionStatement, TOKEN_OPTION
    Statement RandomizeStatement, TOKEN_RANDOMIZE
    Statement 0, $BC                ; no reserved word
    Statement SystemStatement, TOKEN_SYSTEM
    Statement 0, $BE                ; no reserved word
    Statement OpenStatement, TOKEN_OPEN
    Statement FieldStatement, TOKEN_FIELD
    Statement GetStatement, TOKEN_GET
    Statement PutStatement, TOKEN_PUT
    Statement CloseStatement, TOKEN_CLOSE
    Statement LoadStatement, TOKEN_LOAD
    Statement MergeStatement, TOKEN_MERGE
    Statement FilesStatement, TOKEN_FILES
    Statement NameStatement, TOKEN_NAME
    Statement KillStatement, TOKEN_KILL
    Statement LsetStatement, TOKEN_LSET
    Statement RsetStatement, TOKEN_RSET
    Statement SaveStatement, TOKEN_SAVE
    Statement ResetStatement, TOKEN_RESET

.assert * - StatementTable = (TOKEN_RESET - TOKEN_END + 1) * 2, "One handler for each token through RESET."

;; Each function's routine, by its number from `LEFT$`, the byte after <TOKEN_FUNCTION>. A zero is not a function.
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
    Function SpaceFunction, FUNCTION_SPACE
    Function OctFunction, FUNCTION_OCT
    Function HexFunction, FUNCTION_HEX
    Function LposFunction, FUNCTION_LPOS
    Function CintFunction, FUNCTION_CINT
    Function CsngFunction, FUNCTION_CSNG
    Function CdblFunction, FUNCTION_CDBL
    Function FixFunction, FUNCTION_FIX
    Function 0, $A0                 ; $20, no reserved word
    Function 0, $A1
    Function 0, $A2
    Function 0, $A3
    Function 0, $A4
    Function 0, $A5
    Function 0, $A6
    Function 0, $A7
    Function 0, $A8
    Function 0, $A9
    Function 0, $AA                 ; $2A, no reserved word
    Function CviFunction, FUNCTION_CVI
    Function CviFunction::Cvs, FUNCTION_CVS
    Function CviFunction::Cvd, FUNCTION_CVD
    Function 0, $AE                 ; $2E, no reserved word
    Function EofFunction, FUNCTION_EOF
    Function LocFunction, FUNCTION_LOC
    Function LofFunction, FUNCTION_LOF
    Function MkiFunction, FUNCTION_MKI
    Function MkiFunction::Mks, FUNCTION_MKS
    Function MkiFunction::Mkd, FUNCTION_MKD

.assert * - FunctionTable = (FUNCTION_MKD & $7F) * 2, "One handler for each number through MKD$."

;; Each letter's list in <ReservedWords>, A to Z. <Tokenize> picks a list by a word's first letter.
;; Also: ALPTAB (GWBAS)
ReservedWordIndex:
    .word WordsA, WordsB, WordsC, WordsD, WordsE, WordsF, WordsG
    .word WordsH, WordsI, WordsJ, WordsK, WordsL, WordsM, WordsN
    .word WordsO, WordsP, WordsQ, WordsR, WordsS, WordsT, WordsU
    .word WordsV, WordsW, WordsX, WordsY, WordsZ

.assert * - ReservedWordIndex = 26 * 2, "One list for each letter."

;; The reserved words, by their first letter. Each list ends with a zero. `LIST` scans from here for a token's word.
;; Also: RESLST (GWBAS)
ReservedWords:

;; The reserved words that start with A.
;; Also: ATAB (GWBAS)
WordsA:
    RESWORD "UTO", TOKEN_AUTO
    RESWORD "ND", TOKEN_AND
    RESWORD "BS", FUNCTION_ABS & $7F
    RESWORD "TN", FUNCTION_ATN & $7F
    RESWORD "SC", FUNCTION_ASC & $7F
    .byte 0

;; No reserved word starts with B.
;; Also: BTAB (GWBAS)
WordsB:
    .byte 0

;; The reserved words that start with C.
;; Also: CTAB (GWBAS)
WordsC:
    RESWORD "LOSE", TOKEN_CLOSE
    RESWORD "ONT", TOKEN_CONT
    RESWORD "LEAR", TOKEN_CLEAR
    RESWORD "INT", FUNCTION_CINT & $7F
    RESWORD "SNG", FUNCTION_CSNG & $7F
    RESWORD "DBL", FUNCTION_CDBL & $7F
    RESWORD "VI", FUNCTION_CVI & $7F
    RESWORD "VS", FUNCTION_CVS & $7F
    RESWORD "VD", FUNCTION_CVD & $7F
    RESWORD "OS", FUNCTION_COS & $7F
    RESWORD "HR$", FUNCTION_CHR & $7F
    RESWORD "ALL", TOKEN_CALL
    RESWORD "OMMON", TOKEN_COMMON
    RESWORD "HAIN", TOKEN_CHAIN
    .byte 0

;; The reserved words that start with D.
;; Also: DTAB (GWBAS)
WordsD:
    RESWORD "ELETE", TOKEN_DELETE
    RESWORD "ATA", TOKEN_DATA
    RESWORD "IM", TOKEN_DIM
    RESWORD "EFSTR", TOKEN_DEFSTR
    RESWORD "EFINT", TOKEN_DEFINT
    RESWORD "EFSNG", TOKEN_DEFSNG
    RESWORD "EFDBL", TOKEN_DEFDBL
    RESWORD "EF", TOKEN_DEF
    .byte 0

;; The reserved words that start with E.
;; Also: ETAB (GWBAS)
WordsE:
    RESWORD "LSE", TOKEN_ELSE
    RESWORD "ND", TOKEN_END
    RESWORD "RASE", TOKEN_ERASE
    RESWORD "DIT", TOKEN_EDIT
    RESWORD "RROR", TOKEN_ERROR
    RESWORD "RL", TOKEN_ERL
    RESWORD "RR", TOKEN_ERR
    RESWORD "XP", FUNCTION_EXP & $7F
    RESWORD "OF", FUNCTION_EOF & $7F
    RESWORD "QV", TOKEN_EQV
    .byte 0

;; The reserved words that start with F.
;; Also: FTAB (GWBAS)
WordsF:
    RESWORD "OR", TOKEN_FOR
    RESWORD "IELD", TOKEN_FIELD
    RESWORD "ILES", TOKEN_FILES
    RESWORD "N", TOKEN_FN
    RESWORD "RE", FUNCTION_FRE & $7F
    RESWORD "IX", FUNCTION_FIX & $7F
    .byte 0

;; The reserved words that start with G. `GO TO` is `GOTO` with a space.
;; Also: GTAB (GWBAS)
WordsG:
    RESWORD "OTO", TOKEN_GOTO
    RESWORD "O TO", TOKEN_GOTO
    RESWORD "OSUB", TOKEN_GOSUB
    RESWORD "ET", TOKEN_GET
    .byte 0

;; The reserved words that start with H.
;; Also: HTAB (GWBAS)
WordsH:
    RESWORD "EX$", FUNCTION_HEX & $7F
    .byte 0

;; The reserved words that start with I.
;; Also: ITAB (GWBAS)
WordsI:
    RESWORD "NPUT", TOKEN_INPUT
    RESWORD "F", TOKEN_IF
    RESWORD "NSTR", TOKEN_INSTR
    RESWORD "NT", FUNCTION_INT & $7F
    RESWORD "NP", FUNCTION_INP & $7F
    RESWORD "MP", TOKEN_IMP
    RESWORD "NKEY$", TOKEN_INKEY
    .byte 0

;; No reserved word starts with J.
;; Also: JTAB (GWBAS)
WordsJ:
    .byte 0

;; The reserved words that start with K.
;; Also: KTAB (GWBAS)
WordsK:
    RESWORD "ILL", TOKEN_KILL
    .byte 0

;; The reserved words that start with L.
;; Also: LTAB (GWBAS)
WordsL:
    RESWORD "PRINT", TOKEN_LPRINT
    RESWORD "LIST", TOKEN_LLIST
    RESWORD "POS", FUNCTION_LPOS & $7F
    RESWORD "ET", TOKEN_LET
    RESWORD "INE", TOKEN_LINE
    RESWORD "OAD", TOKEN_LOAD
    RESWORD "SET", TOKEN_LSET
    RESWORD "IST", TOKEN_LIST
    RESWORD "OG", FUNCTION_LOG & $7F
    RESWORD "OC", FUNCTION_LOC & $7F
    RESWORD "EN", FUNCTION_LEN & $7F
    RESWORD "EFT$", FUNCTION_LEFT & $7F
    RESWORD "OF", FUNCTION_LOF & $7F
    .byte 0

;; The reserved words that start with M.
;; Also: MTAB (GWBAS)
WordsM:
    RESWORD "ERGE", TOKEN_MERGE
    RESWORD "OD", TOKEN_MOD
    RESWORD "KI$", FUNCTION_MKI & $7F
    RESWORD "KS$", FUNCTION_MKS & $7F
    RESWORD "KD$", FUNCTION_MKD & $7F
    RESWORD "ID$", FUNCTION_MID & $7F
    .byte 0

;; The reserved words that start with N.
;; Also: NTAB (GWBAS)
WordsN:
    RESWORD "EXT", TOKEN_NEXT
    RESWORD "ULL", TOKEN_NULL
    RESWORD "AME", TOKEN_NAME
    RESWORD "EW", TOKEN_NEW
    RESWORD "OT", TOKEN_NOT
    .byte 0

;; The reserved words that start with O.
;; Also: OTAB (GWBAS)
WordsO:
    RESWORD "PEN", TOKEN_OPEN
    RESWORD "UT", TOKEN_OUT
    RESWORD "N", TOKEN_ON
    RESWORD "R", TOKEN_OR
    RESWORD "CT$", FUNCTION_OCT & $7F
    RESWORD "PTION", TOKEN_OPTION
    .byte 0

;; The reserved words that start with P.
;; Also: PTAB (GWBAS)
WordsP:
    RESWORD "RINT", TOKEN_PRINT
    RESWORD "UT", TOKEN_PUT
    RESWORD "OKE", TOKEN_POKE
    RESWORD "OS", FUNCTION_POS & $7F
    RESWORD "EEK", FUNCTION_PEEK & $7F
    .byte 0

;; No reserved word starts with Q.
;; Also: QTAB (GWBAS)
WordsQ:
    .byte 0

;; The reserved words that start with R.
;; Also: RTAB (GWBAS)
WordsR:
    RESWORD "ETURN", TOKEN_RETURN
    RESWORD "EAD", TOKEN_READ
    RESWORD "UN", TOKEN_RUN
    RESWORD "ESTORE", TOKEN_RESTORE
    RESWORD "EM", TOKEN_REM
    RESWORD "ESUME", TOKEN_RESUME
    RESWORD "SET", TOKEN_RSET
    RESWORD "IGHT$", FUNCTION_RIGHT & $7F
    RESWORD "ND", FUNCTION_RND & $7F
    RESWORD "ENUM", TOKEN_RENUM
    RESWORD "ESET", TOKEN_RESET
    RESWORD "ANDOMIZE", TOKEN_RANDOMIZE
    .byte 0

;; The reserved words that start with S.
;; Also: STAB (GWBAS)
WordsS:
    RESWORD "TOP", TOKEN_STOP
    RESWORD "WAP", TOKEN_SWAP
    RESWORD "AVE", TOKEN_SAVE
    RESWORD "PC(", TOKEN_SPC
    RESWORD "TEP", TOKEN_STEP
    RESWORD "GN", FUNCTION_SGN & $7F
    RESWORD "QR", FUNCTION_SQR & $7F
    RESWORD "IN", FUNCTION_SIN & $7F
    RESWORD "TR$", FUNCTION_STR & $7F
    RESWORD "TRING$", TOKEN_STRING
    RESWORD "PACE$", FUNCTION_SPACE & $7F
    RESWORD "YSTEM", TOKEN_SYSTEM
    .byte 0

;; The reserved words that start with T.
;; Also: TTAB (GWBAS)
WordsT:
    RESWORD "HEN", TOKEN_THEN
    RESWORD "RON", TOKEN_TRON
    RESWORD "ROFF", TOKEN_TROFF
    RESWORD "AB(", TOKEN_TAB
    RESWORD "O", TOKEN_TO
    RESWORD "AN", FUNCTION_TAN & $7F
    .byte 0

;; The reserved words that start with U.
;; Also: UTAB (GWBAS)
WordsU:
    RESWORD "SING", TOKEN_USING
    RESWORD "SR", TOKEN_USR
    .byte 0

;; The reserved words that start with V.
;; Also: VTAB (GWBAS)
WordsV:
    RESWORD "AL", FUNCTION_VAL & $7F
    RESWORD "ARPTR", TOKEN_VARPTR
    .byte 0

;; The reserved words that start with W.
;; Also: WTAB (GWBAS)
WordsW:
    RESWORD "IDTH", TOKEN_WIDTH
    RESWORD "AIT", TOKEN_WAIT
    RESWORD "HILE", TOKEN_WHILE
    RESWORD "END", TOKEN_WEND
    RESWORD "RITE", TOKEN_WRITE
    .byte 0

;; The reserved words that start with X.
;; Also: XTAB (GWBAS)
WordsX:
    RESWORD "OR", TOKEN_XOR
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
    .byte $DC, TOKEN_IDIV           ; '\' | $80, integer division
    .byte $A7, TOKEN_APOSTROPHE     ; apostrophe with bit 7 set: a remark
    .byte '>' | $80, TOKEN_GREATER
    .byte '=' | $80, TOKEN_EQUAL
    .byte '<' | $80, TOKEN_LESS
    .byte 0

;; Each operator's precedence, by its token less `+`: `+` `-` `*` `/` `^` `AND` `OR` `XOR` `EQV` `IMP` `MOD`
;; and `\`. <EvaluateExpression> applies the operator on its left first when that one's precedence is at least as high.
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

;; The routines that convert <Fac> to a type, for `LET` to make a value its variable's type. The index is the
;; type's low three bits: double (8), then none, integer (2), string (3) and single (4).
;; Also: FRCTBL (GWBAS)
TypeConversions:
    TypeConversion CdblFunction, 8
    TypeConversion 0, 1
    TypeConversion CintFunction, 2
    TypeConversion CheckString, 3   ; a type mismatch unless it is a string
    TypeConversion CsngFunction, 4

;; The double precision operators <ApplyOperator> calls when both operands are double: add, subtract, multiply,
;; divide and compare.
;; Also: DBLDSP (GWBAS)
DoubleOperators:
    Operator DoubleOperators, AddDouble, 0
    Operator DoubleOperators, SubtractDouble, 1
    Operator DoubleOperators, MultiplyDouble, 2
    Operator DoubleOperators, DivideDouble, 3
    Operator DoubleOperators, CompareDouble, 4

;; The single precision operators <ApplyOperator> calls when both operands are single: add, subtract, multiply,
;; divide and compare.
;; Also: SNGDSP (GWBAS)
SingleOperators:
    Operator SingleOperators, AddSingle, 0
    Operator SingleOperators, SubtractSingle, 1
    Operator SingleOperators, MultiplySingle, 2
    Operator SingleOperators, DivideSingle, 3
    Operator SingleOperators, CompareSingle, 4

;; The integer operators <ApplyOperator> calls when both operands are integers. Division is done in single precision.
;; Also: INTDSP (GWBAS)
IntegerOperators:
    Operator IntegerOperators, AddIntegers, 0
    Operator IntegerOperators, SubtractIntegers, 1
    Operator IntegerOperators, MultiplyIntegers, 2
    Operator IntegerOperators, DivideIntegers, 3
    Operator IntegerOperators, CompareIntegers, 4

;; The error messages, each ending with a zero, packed in order. Codes 1 to 30 are the first 30 texts.
;; <ReportError> counts zeros from the first. A disk code, 50 to 67, is reduced by 19 first, so those texts
;; follow code 30 with no gap. "?" stands for a code with no message.
;; Also: ERRTAB (GWBAS)
ErrorMessages:
    .byte 0
    .byte "NEXT without FOR", 0
    .byte "Syntax error", 0
    .byte "RETURN without GOSUB", 0
    .byte "Out of DATA", 0
    .byte "Illegal function call", 0

;; The overflow message. <MathErrorMessage> points here, or at <DivisionByZeroMessage> for a division by zero.
;; Also: OVRMSG (GWBAS)
OverflowMessage:
    .byte "Overflow", 0
    .byte "Out of memory", 0
    .byte "Undefined line number", 0
    .byte "Subscript out of range", 0
    .byte "Duplicate Definition", 0

;; The division by zero message, which the math package stores in <MathErrorMessage> to print it.
;; Also: DIVMSG (GWBAS)
DivisionByZeroMessage:
    .byte "Division by zero", 0
    .byte "Illegal direct", 0
    .byte "Type mismatch", 0
    .byte "Out of string space", 0
    .byte "String too long", 0
    .byte "String formula too complex", 0
    .byte "Can't continue", 0
    .byte "Undefined user function", 0
    .byte "No RESUME", 0
    .byte "RESUME without error", 0
    .byte "Unprintable error", 0
    .byte "Missing operand", 0
    .byte "Line buffer overflow", 0
    .byte "?", 0
    .byte "?", 0
    .byte "FOR Without NEXT", 0
    .byte "?", 0
    .byte "?", 0
    .byte "WHILE without WEND", 0
    .byte "WEND without WHILE", 0
    .byte "FIELD overflow", 0
    .byte "Internal error", 0
    .byte "Bad file number", 0
    .byte "File not found", 0
    .byte "Bad file mode", 0
    .byte "File already open", 0
    .byte "?", 0
    .byte "Disk I/O error", 0
    .byte "File already exists", 0
    .byte "?", 0
    .byte "?", 0
    .byte "Disk full", 0
    .byte "Input past end", 0
    .byte "Bad record number", 0
    .byte "Bad file name", 0
    .byte "?", 0
    .byte "Direct statement in file", 0
    .byte "Too many files", 0
