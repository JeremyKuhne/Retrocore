;; MBASIC 5.21: TABLES: STATEMENT AND FUNCTION DISPATCH, RESERVED WORDS, OPERATORS AND ERROR MESSAGES
;;
;; The interpreter's constant tables, at $0103-$0773, after the jump to INIT at $0100. GW-BASIC keeps them in
;; IBMRES.ASM (the dispatch tables and the reserved words) and GWDATA.ASM (the operator tables and the error
;; messages).
;;
;; - USRCNV, at the fixed addresses $0103 and $0105, gives a USR routine the addresses of FRCINT and MAKINT.
;; - STMDSP holds each statement's routine by its token, $81 on; GONE dispatches through it. FUNDSP holds each
;;   function's routine by its number, which follows the $FF prefix in the crunched text.
;; - ALPTAB points to each letter's list of reserved words, ATAB to ZTAB, each word written by the RESWORD
;;   macro (Mbasic.asm). CRUNCH looks a word up by its first letter, and LIST finds a token's word by scanning
;;   the whole list from RESLST. SPCTAB holds the operators that are single characters.
;; - OPTAB holds each operator's precedence for FRMEVL. FRCTBL holds the routines that convert a value to a
;;   type, for LET, and DBLDSP, SNGDSP and INTDSP the arithmetic routines that APPLOP calls once both operands
;;   have the same type.
;; - ERRTAB holds the error messages, which ERROR finds by counting zeros up to the error's code.

;; The addresses of FRCINT and MAKINT, at the fixed addresses $0103 and $0105 that the MBASIC manual gives USR
;; routines: FRCINT (CINT) converts the argument in FAC to an integer in HL, and MAKINT returns the integer in HL
;; as the function's value.
USRCNV:
    .word FN_CINT, MAKINT

;; Each statement's routine, by its token from END's, $81; a zero is a token that is not a statement.
STMDSP:
    .word ST_END                    ; $81 END
    .word ST_FOR                    ; $82 FOR
    .word ST_NEXT                   ; $83 NEXT
    .word ST_DATA                   ; $84 DATA
    .word ST_INPUT                  ; $85 INPUT
    .word ST_DIM                    ; $86 DIM
    .word ST_READ                   ; $87 READ
    .word LET                       ; $88 LET
    .word ST_GOTO                   ; $89 GOTO
    .word ST_RUN                    ; $8A RUN
    .word ST_IF                     ; $8B IF
    .word ST_RESTORE                ; $8C RESTORE
    .word ST_GOSUB                  ; $8D GOSUB
    .word ST_RETURN                 ; $8E RETURN
    .word ST_REM                    ; $8F REM
    .word ST_STOP                   ; $90 STOP
    .word ST_PRINT                  ; $91 PRINT
    .word ST_CLEAR                  ; $92 CLEAR
    .word ST_LIST                   ; $93 LIST
    .word ST_NEW                    ; $94 NEW
    .word ST_ON                     ; $95 ON
    .word ST_NULL                   ; $96 NULL
    .word ST_WAIT                   ; $97 WAIT
    .word ST_DEF                    ; $98 DEF
    .word ST_POKE                   ; $99 POKE
    .word ST_CONT                   ; $9A CONT
    .word SNERR                     ; $9B, no word: a syntax error
    .word SNERR                     ; $9C, no word: a syntax error
    .word ST_OUT                    ; $9D OUT
    .word ST_LPRINT                 ; $9E LPRINT
    .word ST_LLIST                  ; $9F LLIST
    .word 0                         ; $A0, no word
    .word ST_WIDTH                  ; $A1 WIDTH
    .word ST_REM                    ; $A2 ELSE: reached after THEN's part has run, so skipped like REM
    .word ST_TRON                   ; $A3 TRON
    .word ST_TROFF                  ; $A4 TROFF
    .word ST_SWAP                   ; $A5 SWAP
    .word ST_ERASE                  ; $A6 ERASE
    .word ST_EDIT                   ; $A7 EDIT
    .word ST_ERROR                  ; $A8 ERROR
    .word ST_RESUME                 ; $A9 RESUME
    .word ST_DELETE                 ; $AA DELETE
    .word ST_AUTO                   ; $AB AUTO
    .word ST_RENUM                  ; $AC RENUM
    .word ST_DEFSTR                 ; $AD DEFSTR
    .word ST_DEFINT                 ; $AE DEFINT
    .word ST_DEFSNG                 ; $AF DEFSNG
    .word ST_DEFDBL                 ; $B0 DEFDBL
    .word ST_LINE                   ; $B1 LINE
    .word 0                         ; $B2, no word
    .word 0                         ; $B3, no word
    .word ST_WHILE                  ; $B4 WHILE
    .word ST_WEND                   ; $B5 WEND
    .word ST_CALL                   ; $B6 CALL
    .word ST_WRITE                  ; $B7 WRITE
    .word ST_DATA                   ; $B8 COMMON: skipped like DATA; CHAIN reads it
    .word ST_CHAIN                  ; $B9 CHAIN
    .word ST_OPTION                 ; $BA OPTION
    .word ST_RANDOMIZE              ; $BB RANDOMIZE
    .word 0                         ; $BC, no word
    .word ST_SYSTEM                 ; $BD SYSTEM
    .word 0                         ; $BE, no word
    .word ST_OPEN                   ; $BF OPEN
    .word ST_FIELD                  ; $C0 FIELD
    .word ST_GET                    ; $C1 GET
    .word ST_PUT                    ; $C2 PUT
    .word ST_CLOSE                  ; $C3 CLOSE
    .word ST_LOAD                   ; $C4 LOAD
    .word ST_MERGE                  ; $C5 MERGE
    .word ST_FILES                  ; $C6 FILES
    .word ST_NAME                   ; $C7 NAME
    .word ST_KILL                   ; $C8 KILL
    .word ST_LSET                   ; $C9 LSET
    .word ST_RSET                   ; $CA RSET
    .word ST_SAVE                   ; $CB SAVE
    .word ST_RESET                  ; $CC RESET

;; Each function's routine, by its number from LEFT$'s, 1, which follows the $FF prefix in the program; a zero is
;; a number that is not a function.
FUNDSP:
    .word FN_LEFT                   ; $01 LEFT$
    .word FN_RIGHT                  ; $02 RIGHT$
    .word FN_MID                    ; $03 MID$
    .word FN_SGN                    ; $04 SGN
    .word FN_INT                    ; $05 INT
    .word FN_ABS                    ; $06 ABS
    .word FN_SQR                    ; $07 SQR
    .word FN_RND                    ; $08 RND
    .word FN_SIN                    ; $09 SIN
    .word FN_LOG                    ; $0A LOG
    .word FN_EXP                    ; $0B EXP
    .word FN_COS                    ; $0C COS
    .word FN_TAN                    ; $0D TAN
    .word FN_ATN                    ; $0E ATN
    .word FN_FRE                    ; $0F FRE
    .word FN_INP                    ; $10 INP
    .word FN_POS                    ; $11 POS
    .word FN_LEN                    ; $12 LEN
    .word FN_STR                    ; $13 STR$
    .word FN_VAL                    ; $14 VAL
    .word FN_ASC                    ; $15 ASC
    .word FN_CHR                    ; $16 CHR$
    .word FN_PEEK                   ; $17 PEEK
    .word FN_SPACE                  ; $18 SPACE$
    .word FN_OCT                    ; $19 OCT$
    .word FN_HEX                    ; $1A HEX$
    .word FN_LPOS                   ; $1B LPOS
    .word FN_CINT                   ; $1C CINT
    .word FN_CSNG                   ; $1D CSNG
    .word FN_CDBL                   ; $1E CDBL
    .word FN_FIX                    ; $1F FIX
    .word 0, 0, 0, 0, 0, 0          ; $20-$25, no word
    .word 0, 0, 0, 0, 0             ; $26-$2A, no word
    .word FN_CVI                    ; $2B CVI
    .word FN_CVS                    ; $2C CVS
    .word FN_CVD                    ; $2D CVD
    .word 0                         ; $2E, no word
    .word FN_EOF                    ; $2F EOF
    .word FN_LOC                    ; $30 LOC
    .word FN_LOF                    ; $31 LOF
    .word FN_MKI                    ; $32 MKI$
    .word FN_MKS                    ; $33 MKS$
    .word FN_MKD                    ; $34 MKD$

;; Each letter's list of reserved words in RESLST, A to Z, which CRUNCH picks by a word's first letter.
ALPTAB:
    .word ATAB, BTAB, CTAB, DTAB, ETAB, FTAB, GTAB
    .word HTAB, ITAB, JTAB, KTAB, LTAB, MTAB, NTAB
    .word OTAB, PTAB, QTAB, RTAB, STAB, TTAB, UTAB
    .word VTAB, WTAB, XTAB, YTAB, ZTAB

;; The reserved words, by their first letter, as ALPTAB points to them; RESLST starts the whole list.
;; Each letter's list ends with a zero. ATAB is the first: the words that start with A.
RESLST:
ATAB:
    RESWORD "UTO", TOKEN_AUTO
    RESWORD "ND", TOKEN_AND
    RESWORD "BS", FUNCTION_ABS & $7F
    RESWORD "TN", FUNCTION_ATN & $7F
    RESWORD "SC", FUNCTION_ASC & $7F
    .byte 0

;; No reserved word starts with B: an empty list.
BTAB:
    .byte 0

;; The reserved words that start with C.
CTAB:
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
DTAB:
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
ETAB:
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
FTAB:
    RESWORD "OR", TOKEN_FOR
    RESWORD "IELD", TOKEN_FIELD
    RESWORD "ILES", TOKEN_FILES
    RESWORD "N", TOKEN_FN
    RESWORD "RE", FUNCTION_FRE & $7F
    RESWORD "IX", FUNCTION_FIX & $7F
    .byte 0

;; The reserved words that start with G.
GTAB:
    RESWORD "OTO", TOKEN_GOTO
    RESWORD "O TO", TOKEN_GOTO
    RESWORD "OSUB", TOKEN_GOSUB
    RESWORD "ET", TOKEN_GET
    .byte 0

;; The reserved words that start with H.
HTAB:
    RESWORD "EX$", FUNCTION_HEX & $7F
    .byte 0

;; The reserved words that start with I.
ITAB:
    RESWORD "NPUT", TOKEN_INPUT
    RESWORD "F", TOKEN_IF
    RESWORD "NSTR", TOKEN_INSTR
    RESWORD "NT", FUNCTION_INT & $7F
    RESWORD "NP", FUNCTION_INP & $7F
    RESWORD "MP", TOKEN_IMP
    RESWORD "NKEY$", TOKEN_INKEY
    .byte 0

;; No reserved word starts with J: an empty list.
JTAB:
    .byte 0

;; The reserved words that start with K.
KTAB:
    RESWORD "ILL", TOKEN_KILL
    .byte 0

;; The reserved words that start with L.
LTAB:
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
MTAB:
    RESWORD "ERGE", TOKEN_MERGE
    RESWORD "OD", TOKEN_MOD
    RESWORD "KI$", FUNCTION_MKI & $7F
    RESWORD "KS$", FUNCTION_MKS & $7F
    RESWORD "KD$", FUNCTION_MKD & $7F
    RESWORD "ID$", FUNCTION_MID & $7F
    .byte 0

;; The reserved words that start with N.
NTAB:
    RESWORD "EXT", TOKEN_NEXT
    RESWORD "ULL", TOKEN_NULL
    RESWORD "AME", TOKEN_NAME
    RESWORD "EW", TOKEN_NEW
    RESWORD "OT", TOKEN_NOT
    .byte 0

;; The reserved words that start with O.
OTAB:
    RESWORD "PEN", TOKEN_OPEN
    RESWORD "UT", TOKEN_OUT
    RESWORD "N", TOKEN_ON
    RESWORD "R", TOKEN_OR
    RESWORD "CT$", FUNCTION_OCT & $7F
    RESWORD "PTION", TOKEN_OPTION
    .byte 0

;; The reserved words that start with P.
PTAB:
    RESWORD "RINT", TOKEN_PRINT
    RESWORD "UT", TOKEN_PUT
    RESWORD "OKE", TOKEN_POKE
    RESWORD "OS", FUNCTION_POS & $7F
    RESWORD "EEK", FUNCTION_PEEK & $7F
    .byte 0

;; No reserved word starts with Q: an empty list.
QTAB:
    .byte 0

;; The reserved words that start with R.
RTAB:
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
STAB:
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
TTAB:
    RESWORD "HEN", TOKEN_THEN
    RESWORD "RON", TOKEN_TRON
    RESWORD "ROFF", TOKEN_TROFF
    RESWORD "AB(", TOKEN_TAB
    RESWORD "O", TOKEN_TO
    RESWORD "AN", FUNCTION_TAN & $7F
    .byte 0

;; The reserved words that start with U.
UTAB:
    RESWORD "SING", TOKEN_USING
    RESWORD "SR", TOKEN_USR
    .byte 0

;; The reserved words that start with V.
VTAB:
    RESWORD "AL", FUNCTION_VAL & $7F
    RESWORD "ARPTR", TOKEN_VARPTR
    .byte 0

;; The reserved words that start with W.
WTAB:
    RESWORD "IDTH", TOKEN_WIDTH
    RESWORD "AIT", TOKEN_WAIT
    RESWORD "HILE", TOKEN_WHILE
    RESWORD "END", TOKEN_WEND
    RESWORD "RITE", TOKEN_WRITE
    .byte 0

;; The reserved words that start with X.
XTAB:
    RESWORD "OR", TOKEN_XOR
    .byte 0

;; No reserved word starts with Y: an empty list.
YTAB:
    .byte 0

;; No reserved word starts with Z: an empty list.
ZTAB:
    .byte 0

;; The operators that are single characters, each with bit 7 set and then its token, ending with a zero. CRUNCH
;; looks a character up here when no reserved word starts with it.
SPCTAB:
    .byte '+' | $80, TOKEN_PLUS
    .byte '-' | $80, TOKEN_MINUS
    .byte '*' | $80, TOKEN_TIMES
    .byte '/' | $80, TOKEN_DIVIDE
    .byte '^' | $80, TOKEN_POWER
    .byte $DC, TOKEN_IDIV              ; the backslash | $80: integer division
    .byte $A7, TOKEN_APOSTROPHE        ; the apostrophe | $80: a remark
    .byte '>' | $80, TOKEN_GREATER
    .byte '=' | $80, TOKEN_EQUAL
    .byte '<' | $80, TOKEN_LESS
    .byte 0

;; Each operator's precedence, by its token less TOKEN_PLUS: + - * / ^ AND OR XOR EQV IMP MOD and the backslash. FRMEVL
;; applies the operator on its left first when that one's precedence is at least as high.
OPTAB:
    .byte 121                       ; +
    .byte 121                       ; -
    .byte 124                       ; *
    .byte 124                       ; /
    .byte 127                       ; ^
    .byte 80                        ; AND
    .byte 70                        ; OR
    .byte 60                        ; XOR
    .byte 50                        ; EQV
    .byte 40                        ; IMP
    .byte 122                       ; MOD
    .byte 123                       ; the backslash, integer division

;; The routines that convert FAC to a type, for LET to make a value its variable's type, by twice the type's low
;; three bits: double (8) first, then integer (2), string (3) and single (4).
FRCTBL:
    .word FN_CDBL                   ; 8: FRCDBL
    .word 0                         ; no type 1
    .word FN_CINT                   ; 2: FRCINT
    .word CHKSTR                    ; 3: CHKSTR, a type mismatch unless it is a string
    .word FN_CSNG                   ; 4: FRCSNG

;; The double precision operators, which APPLOP calls when both operands are double: add, subtract, multiply,
;; divide and compare.
DBLDSP:
    .word DADD
    .word DSUB
    .word DMULT
    .word DDIV
    .word DCOMP

;; The single precision operators, which APPLOP calls when both operands are single: add, subtract, multiply,
;; divide and compare.
SNGDSP:
    .word FADD
    .word FSUB
    .word FMULT
    .word FDIV
    .word FCOMP

;; The integer operators, which APPLOP calls when both operands are integers: add, subtract, multiply, divide (in
;; single precision) and compare.
INTDSP:
    .word IADD
    .word ISUB
    .word IMULT
    .word INTDIV
    .word ICOMP

;; The error messages, each ending with a zero, by their code: 1-30, then the disk errors from 50. ERROR counts
;; the zeros from the first up to the code; "?" stands for a code with no message.
ERRTAB:
    .byte 0
    .byte "NEXT without FOR", 0     ; 1 NF
    .byte "Syntax error", 0         ; 2 SN
    .byte "RETURN without GOSUB", 0 ; 3 RG
    .byte "Out of DATA", 0          ; 4 OD
    .byte "Illegal function call", 0 ; 5 FC

;; The overflow message, which OVERRI points to.
OVRMSG:
    .byte "Overflow", 0             ; 6 OV
    .byte "Out of memory", 0        ; 7 OM
    .byte "Undefined line number", 0 ; 8 UL
    .byte "Subscript out of range", 0 ; 9 BS
    .byte "Duplicate Definition", 0 ; 10 DD

;; The division by zero message, which the math package puts in OVERRI to print it.
DIVMSG:
    .byte "Division by zero", 0     ; 11 /0
    .byte "Illegal direct", 0       ; 12 ID
    .byte "Type mismatch", 0        ; 13 TM
    .byte "Out of string space", 0  ; 14 OS
    .byte "String too long", 0      ; 15 LS
    .byte "String formula too complex", 0 ; 16 ST
    .byte "Can't continue", 0       ; 17 CN
    .byte "Undefined user function", 0 ; 18 UF
    .byte "No RESUME", 0            ; 19 NR
    .byte "RESUME without error", 0 ; 20 RW
    .byte "Unprintable error", 0    ; 21 UE
    .byte "Missing operand", 0      ; 22 MO
    .byte "Line buffer overflow", 0 ; 23 BO
    .byte "?", 0                    ; 24
    .byte "?", 0                    ; 25
    .byte "FOR Without NEXT", 0     ; 26 FN
    .byte "?", 0                    ; 27
    .byte "?", 0                    ; 28
    .byte "WHILE without WEND", 0   ; 29 WH
    .byte "WEND without WHILE", 0   ; 30 WE
    .byte "FIELD overflow", 0       ; 50 FO
    .byte "Internal error", 0       ; 51 IE
    .byte "Bad file number", 0      ; 52 BN
    .byte "File not found", 0       ; 53 FF
    .byte "Bad file mode", 0        ; 54 BM
    .byte "File already open", 0    ; 55 AO
    .byte "?", 0                    ; 56
    .byte "Disk I/O error", 0       ; 57 IO
    .byte "File already exists", 0  ; 58 FE
    .byte "?", 0                    ; 59
    .byte "?", 0                    ; 60
    .byte "Disk full", 0            ; 61 DF
    .byte "Input past end", 0       ; 62 EF
    .byte "Bad record number", 0    ; 63 RN
    .byte "Bad file name", 0        ; 64 NM
    .byte "?", 0                    ; 65
    .byte "Direct statement in file", 0 ; 66 DS
    .byte "Too many files", 0       ; 67 FL
