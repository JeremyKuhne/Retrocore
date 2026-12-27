; retrocore: style=strict

;; The start of the ROM: three entry points, the tables that say what each reserved word is and what runs it, the
;; error messages, the first values of BASIC's variables, and the search for a FOR loop on the stack.
;;
;; <StatementTable> holds each statement's routine by its token, and <FunctionTable> each function's by its number.
;; <ReservedWordIndex> points to each letter's list of reserved words. <OperatorCharacters> holds the operators that are
;; one character, and <OperatorPrecedence> each operator's precedence. <TypeConversions> makes a value another type, and
;; <DoubleOperators>, <SingleOperators> and <IntegerOperators> are the arithmetic for two operands of one type.
;; <ErrorMessages> holds the texts <ReportOrTrap> counts through, and <InitialMemory> what the first bytes of BASIC's
;; data segment start as.

;; Cassette BASIC's entry, at F600:0000. The BIOS comes here when it finds nothing to boot, and for interrupt $18.
.proc StartBasic
    jmp Initialize
.endproc

;; Converts the accumulator to an integer in BX, for a far call to F600:0003 from a machine language routine.
;;
;; A routine that `USR` calls has its argument in the accumulator.
;;
;; Out: BX = the integer
;; Errors: Type mismatch, Overflow
.proc ConvertToIntegerFar
    call CintFunction
    retf
.endproc

;; Stores BX in the accumulator as an integer, for a far call to F600:0007 from a machine language routine.
;;
;; A routine that `USR` calls returns its result this way.
;;
;; In: BX = the integer
.proc ReturnIntegerFar
    call StoreInteger
    retf
.endproc

.if VERSION = 1
;; The first byte makes the ROM's first 8K add up to zero, so that the BIOS can check it. Nothing uses the others.
ChecksumByte:
    .byte $C1, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00
.elseif VERSION = 2
;; The byte that makes the ROM's first 8K add up to zero, so that the BIOS can check it.
ChecksumByte:
    .byte $5D

;; Tests whether `LIST` writes to a file that Control-Break should not stop.
;;
;; C1.00 asked <IsFileActive>, so Control-Break could not stop a `LIST` to SCRN: or LPT1:.
;;
;; Out: zero = set for the console, SCRN: and LPT1:, clear for any other file
;; Keeps: BX, CX, DX
.proc IsListedToFile
    call IsFileActive
    je Tested                           ; no file: the console
    mov si, [ActiveFile]
    mov al, [si+46]                     ; the device's code, from the file's control block
    cmp al, $FE                         ; SCRN:
    je Tested
    cmp al, $FD                         ; LPT1:
    Tested:
    ret
.endproc

;; Nothing uses these bytes.
UnusedBeforeTables:
    .byte $00, $00, $00, $00, $00, $00
.else
;; The byte that makes the ROM's first 8K add up to zero, so that the BIOS can check it.
ChecksumByte:
    .byte $B2

;; Tests whether `LIST` writes to a file that Control-Break should not stop.
;;
;; C1.00 asked <IsFileActive>, so Control-Break could not stop a `LIST` to SCRN: or LPT1:.
;;
;; Out: zero = set for the console, SCRN: and LPT1:, clear for any other file
;; Keeps: BX, CX, DX
.proc IsListedToFile
    call IsFileActive
    je Tested                           ; no file: the console
    mov si, [ActiveFile]
    mov al, [si+46]                     ; the device's code, from the file's control block
    cmp al, $FE                         ; SCRN:
    je Tested
    cmp al, $FD                         ; LPT1:
    Tested:
    ret
.endproc

;; Nothing uses these bytes.
UnusedBeforeTables:
    .byte $00, $00, $00, $00, $00, $00
.endif

;; Each statement's routine, by its token from <TOKEN_END>. <DispatchStatement> goes through it. A zero is a token
;; that no reserved word has.
;; Also: STMDSP (GWBAS)
StatementTable:
    .word EndStatement-ROM_BASE         ; $81 END
    .word ForStatement-ROM_BASE         ; $82 FOR
    .word NextLoopStatement-ROM_BASE    ; $83 NEXT
    .word DataStatement-ROM_BASE        ; $84 DATA
    .word InputStatement-ROM_BASE       ; $85 INPUT
    .word DimStatement-ROM_BASE         ; $86 DIM
    .word ReadStatement-ROM_BASE        ; $87 READ
    .word LetStatement-ROM_BASE         ; $88 LET
    .word GotoStatement-ROM_BASE        ; $89 GOTO
    .word RunStatement-ROM_BASE         ; $8A RUN
    .word IfStatement-ROM_BASE          ; $8B IF
    .word RestoreStatement-ROM_BASE     ; $8C RESTORE
    .word GosubStatement-ROM_BASE       ; $8D GOSUB
    .word ReturnStatement-ROM_BASE      ; $8E RETURN
    .word RemStatement-ROM_BASE         ; $8F REM
    .word StopStatement-ROM_BASE        ; $90 STOP
    .word PrintStatement-ROM_BASE       ; $91 PRINT
    .word ClearStatement-ROM_BASE       ; $92 CLEAR
    .word ListStatement-ROM_BASE        ; $93 LIST
    .word NewStatement-ROM_BASE         ; $94 NEW
    .word OnStatement-ROM_BASE          ; $95 ON
    .word WaitStatement-ROM_BASE        ; $96 WAIT
    .word DefStatement-ROM_BASE         ; $97 DEF
    .word PokeStatement-ROM_BASE        ; $98 POKE
    .word ContStatement-ROM_BASE        ; $99 CONT
    .word SyntaxError-ROM_BASE          ; $9A no reserved word
    .word SyntaxError-ROM_BASE          ; $9B no reserved word
    .word OutStatement-ROM_BASE         ; $9C OUT
    .word LprintStatement-ROM_BASE      ; $9D LPRINT
    .word LlistStatement-ROM_BASE       ; $9E LLIST
    .word 0                             ; $9F no reserved word
    .word WidthStatement-ROM_BASE       ; $A0 WIDTH
    .word RemStatement-ROM_BASE         ; $A1 ELSE: reached after THEN, so skipped like REM
    .word TronStatement-ROM_BASE        ; $A2 TRON
    .word TroffStatement-ROM_BASE       ; $A3 TROFF
    .word SwapStatement-ROM_BASE        ; $A4 SWAP
    .word EraseStatement-ROM_BASE       ; $A5 ERASE
    .word EditStatement-ROM_BASE        ; $A6 EDIT
    .word ErrorStatement-ROM_BASE       ; $A7 ERROR
    .word ResumeStatement-ROM_BASE      ; $A8 RESUME
    .word DeleteStatement-ROM_BASE      ; $A9 DELETE
    .word AutoStatement-ROM_BASE        ; $AA AUTO
    .word RenumStatement-ROM_BASE       ; $AB RENUM
    .word DefStrStatement-ROM_BASE      ; $AC DEFSTR
    .word DefIntStatement-ROM_BASE      ; $AD DEFINT
    .word DefSngStatement-ROM_BASE      ; $AE DEFSNG
    .word DefDblStatement-ROM_BASE      ; $AF DEFDBL
    .word LineStatement-ROM_BASE        ; $B0 LINE
    .word WhileStatement-ROM_BASE       ; $B1 WHILE
    .word WendStatement-ROM_BASE        ; $B2 WEND
    .word CallStatement-ROM_BASE        ; $B3 CALL
    .word 0                             ; $B4 no reserved word
    .word 0                             ; $B5 no reserved word
    .word 0                             ; $B6 no reserved word
    .word WriteStatement-ROM_BASE       ; $B7 WRITE
    .word OptionStatement-ROM_BASE      ; $B8 OPTION
    .word RandomizeStatement-ROM_BASE   ; $B9 RANDOMIZE
    .word OpenStatement-ROM_BASE        ; $BA OPEN
    .word CloseStatement-ROM_BASE       ; $BB CLOSE
    .word LoadStatement-ROM_BASE        ; $BC LOAD
    .word MergeStatement-ROM_BASE       ; $BD MERGE
    .word SaveStatement-ROM_BASE        ; $BE SAVE
    .word ColorStatement-ROM_BASE       ; $BF COLOR
    .word ClsStatement-ROM_BASE         ; $C0 CLS
    .word MotorStatement-ROM_BASE       ; $C1 MOTOR
    .word BsaveStatement-ROM_BASE       ; $C2 BSAVE
    .word BloadStatement-ROM_BASE       ; $C3 BLOAD
    .word SoundStatement-ROM_BASE       ; $C4 SOUND
    .word BeepStatement-ROM_BASE        ; $C5 BEEP
    .word PsetStatement-ROM_BASE        ; $C6 PSET
    .word PresetStatement-ROM_BASE      ; $C7 PRESET
    .word ScreenStatement-ROM_BASE      ; $C8 SCREEN
    .word KeyStatement-ROM_BASE         ; $C9 KEY
    .word LocateStatement-ROM_BASE      ; $CA LOCATE

;; Each function's routine, by its number from 1, the byte after <TOKEN_FUNCTION> less its bit 7.
;; Also: FUNDSP (GWBAS)
FunctionTable:
    .word LeftFunction-ROM_BASE         ; $81 LEFT$
    .word RightFunction-ROM_BASE        ; $82 RIGHT$
    .word MidFunction-ROM_BASE          ; $83 MID$
    .word SgnFunction-ROM_BASE          ; $84 SGN
    .word IntFunction-ROM_BASE          ; $85 INT
    .word AbsFunction-ROM_BASE          ; $86 ABS
    .word SqrFunction-ROM_BASE          ; $87 SQR
    .word RndFunction-ROM_BASE          ; $88 RND
    .word SinFunction-ROM_BASE          ; $89 SIN
    .word LogFunction-ROM_BASE          ; $8A LOG
    .word ExpFunction-ROM_BASE          ; $8B EXP
    .word CosFunction-ROM_BASE          ; $8C COS
    .word TanFunction-ROM_BASE          ; $8D TAN
    .word AtnFunction-ROM_BASE          ; $8E ATN
    .word FreFunction-ROM_BASE          ; $8F FRE
    .word InpFunction-ROM_BASE          ; $90 INP
    .word PosFunction-ROM_BASE          ; $91 POS
    .word LenFunction-ROM_BASE          ; $92 LEN
    .word StrFunction-ROM_BASE          ; $93 STR$
    .word ValFunction-ROM_BASE          ; $94 VAL
    .word AscFunction-ROM_BASE          ; $95 ASC
    .word ChrFunction-ROM_BASE          ; $96 CHR$
    .word PeekFunction-ROM_BASE         ; $97 PEEK
    .word SpaceFunction-ROM_BASE        ; $98 SPACE$
    .word OctFunction-ROM_BASE          ; $99 OCT$
    .word HexFunction-ROM_BASE          ; $9A HEX$
    .word LposFunction-ROM_BASE         ; $9B LPOS
    .word CintFunction-ROM_BASE         ; $9C CINT
    .word CsngFunction-ROM_BASE         ; $9D CSNG
    .word CdblFunction-ROM_BASE         ; $9E CDBL
    .word FixFunction-ROM_BASE          ; $9F FIX
    .word PenFunction-ROM_BASE          ; $A0 PEN
    .word StickFunction-ROM_BASE        ; $A1 STICK
    .word StrigFunction-ROM_BASE        ; $A2 STRIG
    .word EofFunction-ROM_BASE          ; $A3 EOF
    .word LocFunction-ROM_BASE          ; $A4 LOC
    .word LofFunction-ROM_BASE          ; $A5 LOF

;; Each letter's list of reserved words, A to Z. <TryReservedWord> picks a list by a word's first letter.
;;
;; A word in a list lacks its first letter, has bit 7 set in its last, and is followed by its token, or by a function's
;; number, which has bit 7 clear here. A zero ends the list. The first word that matches is taken, so a longer word
;; comes before a shorter one that it starts with.
;; Also: ALPTAB (GWBAS)
ReservedWordIndex:
    .word WordsA-ROM_BASE
    .word WordsB-ROM_BASE
    .word WordsC-ROM_BASE
    .word WordsD-ROM_BASE
    .word WordsE-ROM_BASE
    .word WordsF-ROM_BASE
    .word WordsG-ROM_BASE
    .word WordsH-ROM_BASE
    .word WordsI-ROM_BASE
    .word WordsJ-ROM_BASE
    .word WordsK-ROM_BASE
    .word WordsL-ROM_BASE
    .word WordsM-ROM_BASE
    .word WordsN-ROM_BASE
    .word WordsO-ROM_BASE
    .word WordsP-ROM_BASE
    .word WordsQ-ROM_BASE
    .word WordsR-ROM_BASE
    .word WordsS-ROM_BASE
    .word WordsT-ROM_BASE
    .word WordsU-ROM_BASE
    .word WordsV-ROM_BASE
    .word WordsW-ROM_BASE
    .word WordsX-ROM_BASE
    .word WordsY-ROM_BASE
    .word WordsZ-ROM_BASE

;; The reserved words that start with A.
;; Also: ATAB (GWBAS)
WordsA:
    .byte "UT", 'O'|$80, TOKEN_AUTO     ; AUTO
    .byte "N", 'D'|$80, TOKEN_AND       ; AND
    .byte "B", 'S'|$80, FUNCTION_ABS & $7F ; ABS
    .byte "T", 'N'|$80, FUNCTION_ATN & $7F ; ATN
    .byte "S", 'C'|$80, FUNCTION_ASC & $7F ; ASC
    .byte 0

;; The reserved words that start with B.
;; Also: BTAB (GWBAS)
WordsB:
    .byte "SAV", 'E'|$80, TOKEN_BSAVE   ; BSAVE
    .byte "LOA", 'D'|$80, TOKEN_BLOAD   ; BLOAD
    .byte "EE", 'P'|$80, TOKEN_BEEP     ; BEEP
    .byte 0

;; The reserved words that start with C.
;; Also: CTAB (GWBAS)
WordsC:
    .byte "OLO", 'R'|$80, TOKEN_COLOR   ; COLOR
    .byte "LOS", 'E'|$80, TOKEN_CLOSE   ; CLOSE
    .byte "ON", 'T'|$80, TOKEN_CONT     ; CONT
    .byte "LEA", 'R'|$80, TOKEN_CLEAR   ; CLEAR
    .byte "SRLI", 'N'|$80, TOKEN_CSRLIN ; CSRLIN
    .byte "IN", 'T'|$80, FUNCTION_CINT & $7F ; CINT
    .byte "SN", 'G'|$80, FUNCTION_CSNG & $7F ; CSNG
    .byte "DB", 'L'|$80, FUNCTION_CDBL & $7F ; CDBL
    .byte "O", 'S'|$80, FUNCTION_COS & $7F ; COS
    .byte "HR", '$'|$80, FUNCTION_CHR & $7F ; CHR$
    .byte "AL", 'L'|$80, TOKEN_CALL     ; CALL
    .byte "L", 'S'|$80, TOKEN_CLS       ; CLS
    .byte 0

;; The reserved words that start with D.
;; Also: DTAB (GWBAS)
WordsD:
    .byte "ELET", 'E'|$80, TOKEN_DELETE ; DELETE
    .byte "AT", 'A'|$80, TOKEN_DATA     ; DATA
    .byte "I", 'M'|$80, TOKEN_DIM       ; DIM
    .byte "EFST", 'R'|$80, TOKEN_DEFSTR ; DEFSTR
    .byte "EFIN", 'T'|$80, TOKEN_DEFINT ; DEFINT
    .byte "EFSN", 'G'|$80, TOKEN_DEFSNG ; DEFSNG
    .byte "EFDB", 'L'|$80, TOKEN_DEFDBL ; DEFDBL
    .byte "E", 'F'|$80, TOKEN_DEF       ; DEF
    .byte 0

;; The reserved words that start with E.
;; Also: ETAB (GWBAS)
WordsE:
    .byte "LS", 'E'|$80, TOKEN_ELSE     ; ELSE
    .byte "N", 'D'|$80, TOKEN_END       ; END
    .byte "RAS", 'E'|$80, TOKEN_ERASE   ; ERASE
    .byte "DI", 'T'|$80, TOKEN_EDIT     ; EDIT
    .byte "RRO", 'R'|$80, TOKEN_ERROR   ; ERROR
    .byte "R", 'L'|$80, TOKEN_ERL       ; ERL
    .byte "R", 'R'|$80, TOKEN_ERR       ; ERR
    .byte "X", 'P'|$80, FUNCTION_EXP & $7F ; EXP
    .byte "O", 'F'|$80, FUNCTION_EOF & $7F ; EOF
    .byte "Q", 'V'|$80, TOKEN_EQV       ; EQV
    .byte 0

;; The reserved words that start with F.
;; Also: FTAB (GWBAS)
WordsF:
    .byte "O", 'R'|$80, TOKEN_FOR       ; FOR
    .byte 'N'|$80, TOKEN_FN             ; FN
    .byte "R", 'E'|$80, FUNCTION_FRE & $7F ; FRE
    .byte "I", 'X'|$80, FUNCTION_FIX & $7F ; FIX
    .byte 0

;; The reserved words that start with G. `GO TO` is `GOTO` with a space.
;; Also: GTAB (GWBAS)
WordsG:
    .byte "OT", 'O'|$80, TOKEN_GOTO     ; GOTO
    .byte "O T", 'O'|$80, TOKEN_GOTO    ; GO TO
    .byte "OSU", 'B'|$80, TOKEN_GOSUB   ; GOSUB
    .byte 0

;; The reserved words that start with H.
;; Also: HTAB (GWBAS)
WordsH:
    .byte "EX", '$'|$80, FUNCTION_HEX & $7F ; HEX$
    .byte 0

;; The reserved words that start with I.
;; Also: ITAB (GWBAS)
WordsI:
    .byte "NPU", 'T'|$80, TOKEN_INPUT   ; INPUT
    .byte 'F'|$80, TOKEN_IF             ; IF
    .byte "NST", 'R'|$80, TOKEN_INSTR   ; INSTR
    .byte "N", 'T'|$80, FUNCTION_INT & $7F ; INT
    .byte "N", 'P'|$80, FUNCTION_INP & $7F ; INP
    .byte "M", 'P'|$80, TOKEN_IMP       ; IMP
    .byte "NKEY", '$'|$80, TOKEN_INKEY  ; INKEY$
    .byte 0

;; No reserved word starts with J.
;; Also: JTAB (GWBAS)
WordsJ:
    .byte 0

;; The reserved words that start with K.
;; Also: KTAB (GWBAS)
WordsK:
    .byte "E", 'Y'|$80, TOKEN_KEY       ; KEY
    .byte 0

;; The reserved words that start with L.
;; Also: LTAB (GWBAS)
WordsL:
    .byte "OCAT", 'E'|$80, TOKEN_LOCATE ; LOCATE
    .byte "PRIN", 'T'|$80, TOKEN_LPRINT ; LPRINT
    .byte "LIS", 'T'|$80, TOKEN_LLIST   ; LLIST
    .byte "PO", 'S'|$80, FUNCTION_LPOS & $7F ; LPOS
    .byte "E", 'T'|$80, TOKEN_LET       ; LET
    .byte "IN", 'E'|$80, TOKEN_LINE     ; LINE
    .byte "OA", 'D'|$80, TOKEN_LOAD     ; LOAD
    .byte "IS", 'T'|$80, TOKEN_LIST     ; LIST
    .byte "O", 'G'|$80, FUNCTION_LOG & $7F ; LOG
    .byte "O", 'C'|$80, FUNCTION_LOC & $7F ; LOC
    .byte "E", 'N'|$80, FUNCTION_LEN & $7F ; LEN
    .byte "EFT", '$'|$80, FUNCTION_LEFT & $7F ; LEFT$
    .byte "O", 'F'|$80, FUNCTION_LOF & $7F ; LOF
    .byte 0

;; The reserved words that start with M.
;; Also: MTAB (GWBAS)
WordsM:
    .byte "OTO", 'R'|$80, TOKEN_MOTOR   ; MOTOR
    .byte "ERG", 'E'|$80, TOKEN_MERGE   ; MERGE
    .byte "O", 'D'|$80, TOKEN_MOD       ; MOD
    .byte "ID", '$'|$80, FUNCTION_MID & $7F ; MID$
    .byte 0

;; The reserved words that start with N.
;; Also: NTAB (GWBAS)
WordsN:
    .byte "EX", 'T'|$80, TOKEN_NEXT     ; NEXT
    .byte "E", 'W'|$80, TOKEN_NEW       ; NEW
    .byte "O", 'T'|$80, TOKEN_NOT       ; NOT
    .byte 0

;; The reserved words that start with O.
;; Also: OTAB (GWBAS)
WordsO:
    .byte "PE", 'N'|$80, TOKEN_OPEN     ; OPEN
    .byte "U", 'T'|$80, TOKEN_OUT       ; OUT
    .byte 'N'|$80, TOKEN_ON             ; ON
    .byte 'R'|$80, TOKEN_OR             ; OR
    .byte "CT", '$'|$80, FUNCTION_OCT & $7F ; OCT$
    .byte "PTIO", 'N'|$80, TOKEN_OPTION ; OPTION
    .byte "F", 'F'|$80, TOKEN_OFF       ; OFF
    .byte 0

;; The reserved words that start with P.
;; Also: PTAB (GWBAS)
WordsP:
    .byte "RIN", 'T'|$80, TOKEN_PRINT   ; PRINT
    .byte "OK", 'E'|$80, TOKEN_POKE     ; POKE
    .byte "O", 'S'|$80, FUNCTION_POS & $7F ; POS
    .byte "EE", 'K'|$80, FUNCTION_PEEK & $7F ; PEEK
    .byte "SE", 'T'|$80, TOKEN_PSET     ; PSET
    .byte "RESE", 'T'|$80, TOKEN_PRESET ; PRESET
    .byte "OIN", 'T'|$80, TOKEN_POINT   ; POINT
    .byte "E", 'N'|$80, FUNCTION_PEN & $7F ; PEN
    .byte 0

;; No reserved word starts with Q.
;; Also: QTAB (GWBAS)
WordsQ:
    .byte 0

;; The reserved words that start with R.
;; Also: RTAB (GWBAS)
WordsR:
    .byte "U", 'N'|$80, TOKEN_RUN       ; RUN
    .byte "ETUR", 'N'|$80, TOKEN_RETURN ; RETURN
    .byte "EA", 'D'|$80, TOKEN_READ     ; READ
    .byte "ESTOR", 'E'|$80, TOKEN_RESTORE ; RESTORE
    .byte "E", 'M'|$80, TOKEN_REM       ; REM
    .byte "ESUM", 'E'|$80, TOKEN_RESUME ; RESUME
    .byte "IGHT", '$'|$80, FUNCTION_RIGHT & $7F ; RIGHT$
    .byte "N", 'D'|$80, FUNCTION_RND & $7F ; RND
    .byte "ENU", 'M'|$80, TOKEN_RENUM   ; RENUM
    .byte "ANDOMIZ", 'E'|$80, TOKEN_RANDOMIZE ; RANDOMIZE
    .byte 0

;; The reserved words that start with S.
;; Also: STAB (GWBAS)
WordsS:
    .byte "CREE", 'N'|$80, TOKEN_SCREEN ; SCREEN
    .byte "TO", 'P'|$80, TOKEN_STOP     ; STOP
    .byte "WA", 'P'|$80, TOKEN_SWAP     ; SWAP
    .byte "AV", 'E'|$80, TOKEN_SAVE     ; SAVE
    .byte "PC", '('|$80, TOKEN_SPC      ; SPC(
    .byte "TE", 'P'|$80, TOKEN_STEP     ; STEP
    .byte "G", 'N'|$80, FUNCTION_SGN & $7F ; SGN
    .byte "Q", 'R'|$80, FUNCTION_SQR & $7F ; SQR
    .byte "I", 'N'|$80, FUNCTION_SIN & $7F ; SIN
    .byte "TR", '$'|$80, FUNCTION_STR & $7F ; STR$
    .byte "TRING", '$'|$80, TOKEN_STRING ; STRING$
    .byte "PACE", '$'|$80, FUNCTION_SPACE & $7F ; SPACE$
    .byte "OUN", 'D'|$80, TOKEN_SOUND   ; SOUND
    .byte "TIC", 'K'|$80, FUNCTION_STICK & $7F ; STICK
    .byte "TRI", 'G'|$80, FUNCTION_STRIG & $7F ; STRIG
    .byte 0

;; The reserved words that start with T.
;; Also: TTAB (GWBAS)
WordsT:
    .byte "HE", 'N'|$80, TOKEN_THEN     ; THEN
    .byte "RO", 'N'|$80, TOKEN_TRON     ; TRON
    .byte "ROF", 'F'|$80, TOKEN_TROFF   ; TROFF
    .byte "AB", '('|$80, TOKEN_TAB      ; TAB(
    .byte 'O'|$80, TOKEN_TO             ; TO
    .byte "A", 'N'|$80, FUNCTION_TAN & $7F ; TAN
    .byte 0

;; The reserved words that start with U.
;; Also: UTAB (GWBAS)
WordsU:
    .byte "SIN", 'G'|$80, TOKEN_USING   ; USING
    .byte "S", 'R'|$80, TOKEN_USR       ; USR
    .byte 0

;; The reserved words that start with V.
;; Also: VTAB (GWBAS)
WordsV:
    .byte "A", 'L'|$80, FUNCTION_VAL & $7F ; VAL
    .byte "ARPT", 'R'|$80, TOKEN_VARPTR ; VARPTR
    .byte 0

;; The reserved words that start with W.
;; Also: WTAB (GWBAS)
WordsW:
    .byte "IDT", 'H'|$80, TOKEN_WIDTH   ; WIDTH
    .byte "AI", 'T'|$80, TOKEN_WAIT     ; WAIT
    .byte "HIL", 'E'|$80, TOKEN_WHILE   ; WHILE
    .byte "EN", 'D'|$80, TOKEN_WEND     ; WEND
    .byte "RIT", 'E'|$80, TOKEN_WRITE   ; WRITE
    .byte 0

;; The reserved words that start with X.
;; Also: XTAB (GWBAS)
WordsX:
    .byte "O", 'R'|$80, TOKEN_XOR       ; XOR
    .byte 0

;; No reserved word starts with Y.
;; Also: YTAB (GWBAS)
WordsY:
    .byte 0

;; No reserved word starts with Z.
;; Also: ZTAB (GWBAS)
WordsZ:
    .byte 0

;; The operators that are single characters, each with bit 7 set and then its token, ending with a zero. <TryOperator>
;; looks a character up here.
;; Also: SPCTAB (GWBAS)
OperatorCharacters:
    .byte '+'|$80, TOKEN_PLUS
    .byte '-'|$80, TOKEN_MINUS
    .byte '*'|$80, TOKEN_TIMES
    .byte '/'|$80, TOKEN_DIVIDE
    .byte '^'|$80, TOKEN_POWER
    .byte $5C|$80, TOKEN_IDIV           ; \
    .byte $27|$80, TOKEN_APOSTROPHE     ; '
    .byte '>'|$80, TOKEN_GREATER
    .byte '='|$80, TOKEN_EQUAL
    .byte '<'|$80, TOKEN_LESS
    .byte 0

;; Each operator's precedence, by its token from <TOKEN_PLUS>. The highest is applied first.
;; Also: OPTAB (GWBAS)
OperatorPrecedence:
    .byte $79                           ; +
    .byte $79                           ; -
    .byte $7C                           ; *
    .byte $7C                           ; /
    .byte $7F                           ; ^
    .byte $50                           ; AND
    .byte $46                           ; OR
    .byte $3C                           ; XOR
    .byte $32                           ; EQV
    .byte $28                           ; IMP
    .byte $7A                           ; MOD
    .byte $7B                           ; integer division

;; The routine that converts the accumulator to a type, at twice the type's low three bits. <ConvertToType> uses it.
;; Also: FRCTBL (GWBAS)
TypeConversions:
    .word CdblFunction-ROM_BASE         ; 8, double precision
    .word 0                             ; 1, no type
    .word CintFunction-ROM_BASE         ; 2, integer
    .word CheckString-ROM_BASE          ; 3, string: only a check
    .word CsngFunction-ROM_BASE         ; 4, single precision

;; The arithmetic for two double precision numbers, which <DispatchOperator> picks by the operator.
;; Also: DBLDSP (GWBAS)
DoubleOperators:
    .word AddDoubleOperands-ROM_BASE
    .word SubtractDouble-ROM_BASE       ; subtract
    .word MultiplyDoubleOperands-ROM_BASE ; multiply
    .word DivideDoubleOperands-ROM_BASE ; divide
    .word CompareDouble-ROM_BASE        ; compare

;; The arithmetic for two single precision numbers, which <DispatchOperator> picks by the operator.
;; Also: SNGDSP (GWBAS)
SingleOperators:
    .word AddSingle-ROM_BASE            ; add
    .word SubtractSingle-ROM_BASE       ; subtract
    .word MultiplySingle-ROM_BASE       ; multiply
    .word DivideSingle-ROM_BASE         ; divide
    .word CompareSingle-ROM_BASE        ; compare

;; The arithmetic for two integers, which <ApplyIntegerOperator> picks by the operator.
;; Also: INTDSP (GWBAS)
IntegerOperators:
    .word AddIntegers-ROM_BASE          ; add
    .word SubtractIntegers-ROM_BASE     ; subtract
    .word MultiplyIntegers-ROM_BASE     ; multiply
    .word DivideIntegers-ROM_BASE       ; divide
    .word CompareIntegerOperands-ROM_BASE ; compare

;; The error messages, each ending with a zero. <ReportOrTrap> counts zeros to find one, so there is one before the
;; first.
;;
;; Codes 1 to 30 are the first 30 texts. A code from 50 to 67 is 19 more than its text's place. "?" is a code
;; that has no message: it is reported as an `Unprintable error`.
;; Also: ERRTAB (GWBAS)
ErrorMessages:
    .byte 0
    .byte "NEXT without FOR", 0         ; 1
    .byte "Syntax error", 0             ; 2
    .byte "RETURN without GOSUB", 0     ; 3
    .byte "Out of DATA", 0              ; 4
    .byte "Illegal function call", 0    ; 5
    .byte "Overflow", 0                 ; 6
    .byte "Out of memory", 0            ; 7
    .byte "Undefined line number", 0    ; 8
    .byte "Subscript out of range", 0   ; 9
    .byte "Duplicate Definition", 0     ; 10
    .byte "Division by zero", 0         ; 11
    .byte "Illegal direct", 0           ; 12
    .byte "Type mismatch", 0            ; 13
    .byte "Out of string space", 0      ; 14
    .byte "String too long", 0          ; 15
    .byte "String formula too complex", 0 ; 16
    .byte "Can't continue", 0           ; 17
    .byte "Undefined user function", 0  ; 18
    .byte "No RESUME", 0                ; 19
    .byte "RESUME without error", 0     ; 20
    .byte "Unprintable error", 0        ; 21
    .byte "Missing operand", 0          ; 22
    .byte "Line buffer overflow", 0     ; 23
    .byte "Device Timeout", 0           ; 24
    .byte "Device Fault", 0             ; 25
    .byte "FOR Without NEXT", 0         ; 26
    .byte "Out of Paper", 0             ; 27
    .byte "?", 0                        ; 28
    .byte "WHILE without WEND", 0       ; 29
    .byte "WEND without WHILE", 0       ; 30
    .byte "FIELD overflow", 0           ; 50
    .byte "Internal error", 0           ; 51
    .byte "Bad file number", 0          ; 52
    .byte "File not found", 0           ; 53
    .byte "Bad file mode", 0            ; 54
    .byte "File already open", 0        ; 55
    .byte "?", 0                        ; 56
    .byte "Device I/O Error", 0         ; 57
    .byte "File already exists", 0      ; 58
    .byte "?", 0                        ; 59
    .byte "?", 0                        ; 60
    .byte "Disk full", 0                ; 61
    .byte "Input past end", 0           ; 62
    .byte "Bad record number", 0        ; 63
    .byte "Bad file name", 0            ; 64
    .byte "?", 0                        ; 65
    .byte "Direct statement in file", 0 ; 66
    .byte "Too many files", 0           ; 67

;; What the first 145 bytes of BASIC's data segment start as, copied from here to offset 0 when BASIC starts. The last
;; three that are copied are the start of <InText>.
InitialMemory:
    .byte $00, $00, $00                 ; $00
    .byte $C3                           ; $03: nothing uses it
    .byte $1E, $10                      ; $04: ConstantStandIn
    .byte $00                           ; $06: FakeLineEnd
    .byte $52, $C7, $4F, $80            ; $07: the first random number, 0.8116351, again
    .byte $52, $C7, $4F, $80            ; $0B: LastRandomNumber, 0.8116351
    .byte $E4, $00, $CB                 ; $0F: in al, 0 and retf: nothing calls it
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF ; $12: the addresses of USR0 to USR9, not set
    .byte $FF, $FF                      ; $1A
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF ; $1C
    .byte $FF, $FF                      ; $24
    .byte $01, $00                      ; $26
    .byte $00                           ; $28: LastError
    .byte $50                           ; $29: the width of the screen, 80
    .byte $38, $00                      ; $2A
    .byte $72, $07                      ; $2C: the top of the stack
    .byte $FE, $FF                      ; $2E: CurrentLine: BASIC is starting
    .byte $0F, $07                      ; $30: ProgramStart
    .byte $0A, $04                      ; $32
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; $34: the light pen
    .byte $00, $00, $00, $00, $00       ; $3C
    .byte $00, $00, $00, $00, $00, $00, $00 ; $41: the joysticks
    .byte $00, $00, $00                 ; $48: the screen mode and the pages
    .byte $07, $00, $00, $07, $07       ; $4B: the colors and the attributes
    .byte $20                           ; $50: the blank character
    .byte $00, $00, $00, $00, $00       ; $51
    .byte $00, $00, $00, $00, $00       ; $56: the cursor and the line being typed
    .byte $01, $18, $18                 ; $5B: the lines of the screen that scroll: 1 to 24
    .byte $00, $00, $00, $00            ; $5E
    .byte $50                           ; $62: the printer's width, 80
    .byte $00                           ; $63
    .byte $01                           ; $64: the cassette motor is off
    .byte $00, $00, $00                 ; $65
    .byte $07, $07                      ; $68: the cursor's scan lines, 7 to 7
    .byte $00, $00, $00, $00, $00, $00, $00 ; $6A
    .byte $01                           ; $71: line 25 shows the keys
    .byte $00, $00                      ; $72
    .byte $01, $01, $01, $01, $01, $01, $01, $01 ; $74: for each screen line, nonzero: it ends there
    .byte $01, $01, $01, $01, $01, $01, $01, $01 ; $7C
    .byte $01, $01, $01, $01, $01, $01, $01, $01 ; $84
    .byte $01, $01                      ; $8C

;; What <PrintInLineNumber> prints before a line number.
;; Also: INTXT (GWBAS)
InText:
    .byte " in ", 0

;; What <ReadyForCommand> prints when BASIC waits for a command. $FF comes before the Return.
;; Also: REDDY (GWBAS)
OkText:
    .byte "Ok", $FF, $0D, 0

;; What <FinishStop> prints when a program stops.
;; Also: BRKTXT (GWBAS)
BreakText:
    .byte "Break", 0

;; Searches the stack for the FOR entry of the loop variable at DX, or of the innermost loop when DX is 0.
;;
;; It passes over WHILE entries and the FOR entries of other variables, and stops at any other entry, such as a
;; GOSUB's. A FOR entry is 20 bytes: a word with the FOR token in its high byte, the loop variable's address, then 16
;; bytes that <ForStatement> describes. A WHILE entry is a word with the WHILE token in its high byte, then 6 bytes.
;;
;; In: DX = the loop variable's address, or 0 for any loop, SP = at the return address and one more word,
;;     above which the entries start
;; Out: zero = set when found, BX = the FOR entry past its variable's address, CX = 16, the rest of the entry, DX = the
;;     entry's variable. When not found, zero = clear, AL = the token of the entry that ended the search, BX = the entry
;;     past its token, DX = as given
;; Also: FNDFOR (GWBAS)
.proc FindForFrame
    mov bx, 4                           ; skip the two return addresses
    add bx, sp
    ; Falls into <NextFrame>.
.endproc

;; Searches for a FOR entry as <FindForFrame> does, from the entry at BX.
;;
;; In: BX = the first entry, DX = the loop variable's address, or 0 for any loop
;; Out: zero, BX, CX, DX, AL = as <FindForFrame> gives them
;; Also: LOOPER (GWBAS)
.proc NextFrame
    inc bx
    mov al, [bx]                        ; AL = the entry's token
    inc bx
    cmp al, TOKEN_WHILE
    jne MatchFor
    mov cx, 6                           ; step over the rest of the WHILE entry
    add bx, cx
    jmps NextFrame

    ;; Also: STKSRC (GWBAS)
    MatchFor:
    cmp al, TOKEN_FOR
    je CompareVariable
    Return:
    ret                                 ; any other entry ends the search
    CompareVariable:
    mov cl, [bx]                        ; CX = the loop variable's address
    inc bx
    mov ch, [bx]
    inc bx
    push bx
    mov bx, cx
    or dx, dx                           ; 0 takes any loop
    xchg bx, dx                         ; DX = this entry's variable
    je Compared
    xchg bx, dx
    cmp bx, dx                          ; zero when it is the variable wanted

    ;; Also: POPGOF (GWBAS)
    Compared:
    mov cx, $10                         ; the rest of the entry
    pop bx
    je Return

    ; Another variable's loop: go on with the entry after it.
    add bx, cx
    jmps NextFrame
.endproc
