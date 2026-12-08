;; MODEL 100 ROM: THE RESTARTS AND THE INTERPRETER'S TABLES: FUNCTIONS, RESERVED WORDS, STATEMENTS, OPERATORS,
;; ERRORS, THE RAM IMAGE AND THE MESSAGES
;;
;; The 8085's restarts and interrupt entries, then BASIC's tables:
;;
;; - The restarts, each BASIC's short call: RST 1 is SYNCHR, RST 2 CHRGTR, RST 3 COMPAR (DCOMPR), RST 4 OUTDO,
;;   RST 5 GETYPE, RST 6 the FAC's sign and RST 7 a hook (HOOK). TRAP, RST 5.5, 6.5 and 7.5 are the interrupts:
;;   TRAP is the power failure's, 7.5 the clock's every 4 ms, which scans the keyboard, 6.5 the serial port's
;;   receiver's and 5.5 the bar code reader's.
;; - FUNDSP, the functions' routines from SGN; RESLST, the reserved words in token order, each with bit 7 set on
;;   its first letter; STMDSP, the statements' routines from END; OPTAB, the operators' precedences; DECDSP, four
;;   routines and an unused slot, and the types' dispatch tables, six each (+ - * / ^ and the comparison).
;; - ERRTAB, two letters per error code; RAMIMG, the code and variables the cold start copies to $F5F0; and the
;;   messages ERRMSG, INTXT, REDDY and BRKTXT.
;;
;; Runs at $0000-$0400. Model100.asm describes the ROM as a whole and how it is named.

.org $0000


.if MODEL = 100
;; The reset: the cold start (COLD) on the Model 100; on the Tandy 102, an entry that
;; enters COLD with A = 0, so that COLD's first loop runs 256 times. The menu's name, MENU, follows.
RESET:
    JMP COLD
.else
RESET:
    JMP L_1BA7
.endif

;; "MENU", the text after "Press space bar for " when ADDRSS or SCHEDL finds no file.
MNUMSG:
    .byte "MENU", $00

;; RST 1: checks that the text's character is the byte after the RST, and fetches the next, else a Syntax error.
;;
;; In:    HL = the text
;; Out:   HL = the text at the next character, A and the flags as CHRGTR gives them
SYNCHR:
    MOV A,M
    XTHL
    CMP M
    JNZ SNERR
    INX H
    XTHL

;; RST 2: CHRGTR, the next character of the text.
CHRGET:
    JMP CHRGTR

;; TEXT's: compares HL with the screen's top line, ROWTBL's second entry (<DCOMPR>), leaving that line in DE.
TOPCMP:
    XCHG
    LHLD ROWTBL+2
    XCHG

;; RST 3, COMPAR: compares HL with DE.
;;
;; Out:   zero = set when equal, carry = set when HL is lower
;; Uses:  A
;; Keeps: BC, DE, HL
DCOMPR:
    MOV A,H
    SUB D
    RNZ
    MOV A,L
    SUB E
    RET

;; Prints a space (<OUTDO>).
OUTSPC:
    MVI A,' '

;; RST 4: prints the character in A, to the screen, the printer or the file the output is going to.
OUTDO:
    JMP LCD

    .byte $00

;; The TRAP interrupt, the power failure's: through the hook at $F602, in the RAM code's block.
TRAP:
    JMP D_F602

    .byte $00

;; RST 5: the FAC's type's flags (<GETYPR>).
GETYPE:
    JMP GETYPR

    .byte $00

;; RST 5.5, the bar code reader's interrupt: through the hook at $F5F9.
RST55:
    DI
    JMP D_F5F9

;; RST 6: the sign of a single- or double-precision FAC (<SIGN>).
FSIGN:
    JMP SIGN

    .byte $00

;; RST 6.5, the serial port's interrupt, for a character received.
RST65:
    DI
    JMP RCVINT

;; RST 7: the hook whose number is the byte after it (<HOOK>).
RST38:
    JMP HOOK

    .byte $00

;; RST 7.5, the interrupt every 4 ms: the keyboard's scan, the clock and the events ON TIME$ and ON KEY wait for.
RST75:
    DI
    JMP TICK

;; The functions' routines, from SGN ($DF), in token order.
FUNDSP:
    .word FN_SGN                        ; $DF SGN
    .word FN_INT                        ; $E0 INT
    .word FN_ABS                        ; $E1 ABS
    .word FN_FRE                        ; $E2 FRE
    .word FN_INP                        ; $E3 INP
    .word FN_LPOS                       ; $E4 LPOS
    .word FN_POS                        ; $E5 POS
    .word FN_SQR                        ; $E6 SQR
    .word FN_RND                        ; $E7 RND
    .word FN_LOG                        ; $E8 LOG
    .word FN_EXP                        ; $E9 EXP
    .word FN_COS                        ; $EA COS
    .word FN_SIN                        ; $EB SIN
    .word FN_TAN                        ; $EC TAN
    .word FN_ATN                        ; $ED ATN
    .word FN_PEEK                       ; $EE PEEK
    .word FN_EOF                        ; $EF EOF
    .word FN_LOC                        ; $F0 LOC
    .word FN_LOF                        ; $F1 LOF
    .word FN_CINT                       ; $F2 CINT
    .word FN_CSNG                       ; $F3 CSNG
    .word FN_CDBL                       ; $F4 CDBL
    .word FN_FIX                        ; $F5 FIX
    .word FN_LEN                        ; $F6 LEN
    .word FN_STR                        ; $F7 STR$
    .word FN_VAL                        ; $F8 VAL
    .word FN_ASC                        ; $F9 ASC
    .word FN_CHR                        ; $FA CHR$
    .word FN_SPACE                      ; $FB SPACE$
    .word FN_LEFT                       ; $FC LEFT$
    .word FN_RIGHT                      ; $FD RIGHT$
    .word FN_MID                        ; $FE MID$

;; The reserved words, in token order from END ($80): each word's first letter has bit 7 set, and a $80 alone
;; ends the list. The operators' entries are their characters with bit 7 set; their tokens are $D0-$DE.
RESLST:
    KEYWORD "END"                       ; $80
    KEYWORD "FOR"                       ; $81
    KEYWORD "NEXT"                      ; $82
    KEYWORD "DATA"                      ; $83
    KEYWORD "INPUT"                     ; $84
    KEYWORD "DIM"                       ; $85
    KEYWORD "READ"                      ; $86
    KEYWORD "LET"                       ; $87
    KEYWORD "GOTO"                      ; $88
    KEYWORD "RUN"                       ; $89
    KEYWORD "IF"                        ; $8A
    KEYWORD "RESTORE"                   ; $8B
    KEYWORD "GOSUB"                     ; $8C
    KEYWORD "RETURN"                    ; $8D
    KEYWORD "REM"                       ; $8E
    KEYWORD "STOP"                      ; $8F
    KEYWORD "WIDTH"                     ; $90
    KEYWORD "ELSE"                      ; $91
    KEYWORD "LINE"                      ; $92
    KEYWORD "EDIT"                      ; $93
    KEYWORD "ERROR"                     ; $94
    KEYWORD "RESUME"                    ; $95
    KEYWORD "OUT"                       ; $96
    KEYWORD "ON"                        ; $97
    KEYWORD "DSKO$"                     ; $98
    KEYWORD "OPEN"                      ; $99
    KEYWORD "CLOSE"                     ; $9A
    KEYWORD "LOAD"                      ; $9B
    KEYWORD "MERGE"                     ; $9C
    KEYWORD "FILES"                     ; $9D
    KEYWORD "SAVE"                      ; $9E
    KEYWORD "LFILES"                    ; $9F
    KEYWORD "LPRINT"                    ; $A0
    KEYWORD "DEF"                       ; $A1
    KEYWORD "POKE"                      ; $A2
    KEYWORD "PRINT"                     ; $A3
    KEYWORD "CONT"                      ; $A4
    KEYWORD "LIST"                      ; $A5
    KEYWORD "LLIST"                     ; $A6
    KEYWORD "CLEAR"                     ; $A7
    KEYWORD "CLOAD"                     ; $A8
    KEYWORD "CSAVE"                     ; $A9
    KEYWORD "TIME$"                     ; $AA
    KEYWORD "DATE$"                     ; $AB
    KEYWORD "DAY$"                      ; $AC
    KEYWORD "COM"                       ; $AD
    KEYWORD "MDM"                       ; $AE
    KEYWORD "KEY"                       ; $AF
    KEYWORD "CLS"                       ; $B0
    KEYWORD "BEEP"                      ; $B1
    KEYWORD "SOUND"                     ; $B2
    KEYWORD "LCOPY"                     ; $B3
    KEYWORD "PSET"                      ; $B4
    KEYWORD "PRESET"                    ; $B5
    KEYWORD "MOTOR"                     ; $B6
    KEYWORD "MAX"                       ; $B7
    KEYWORD "POWER"                     ; $B8
    KEYWORD "CALL"                      ; $B9
    KEYWORD "MENU"                      ; $BA
    KEYWORD "IPL"                       ; $BB
    KEYWORD "NAME"                      ; $BC
    KEYWORD "KILL"                      ; $BD
    KEYWORD "SCREEN"                    ; $BE
    KEYWORD "NEW"                       ; $BF
    KEYWORD "TAB("                      ; $C0
    KEYWORD "TO"                        ; $C1
    KEYWORD "USING"                     ; $C2
    KEYWORD "VARPTR"                    ; $C3
    KEYWORD "ERL"                       ; $C4
    KEYWORD "ERR"                       ; $C5
    KEYWORD "STRING$"                   ; $C6
    KEYWORD "INSTR"                     ; $C7
    KEYWORD "DSKI$"                     ; $C8
    KEYWORD "INKEY$"                    ; $C9
    KEYWORD "CSRLIN"                    ; $CA
    KEYWORD "OFF"                       ; $CB
    KEYWORD "HIMEM"                     ; $CC
    KEYWORD "THEN"                      ; $CD
    KEYWORD "NOT"                       ; $CE
    KEYWORD "STEP"                      ; $CF
    .byte $AB                           ; $D0 +
    .byte $AD                           ; $D1 -
    .byte $AA                           ; $D2 *
    .byte $AF                           ; $D3 /
    .byte $DE                           ; $D4 ^
    KEYWORD "AND"                       ; $D5
    KEYWORD "OR"                        ; $D6
    KEYWORD "XOR"                       ; $D7
    KEYWORD "EQV"                       ; $D8
    KEYWORD "IMP"                       ; $D9
    KEYWORD "MOD"                       ; $DA
    .byte $DC                           ; $DB \
    .byte $BE                           ; $DC >
    .byte $BD                           ; $DD =
    .byte $BC                           ; $DE <
    KEYWORD "SGN"                       ; $DF
    KEYWORD "INT"                       ; $E0
    KEYWORD "ABS"                       ; $E1
    KEYWORD "FRE"                       ; $E2
    KEYWORD "INP"                       ; $E3
    KEYWORD "LPOS"                      ; $E4
    KEYWORD "POS"                       ; $E5
    KEYWORD "SQR"                       ; $E6
    KEYWORD "RND"                       ; $E7
    KEYWORD "LOG"                       ; $E8
    KEYWORD "EXP"                       ; $E9
    KEYWORD "COS"                       ; $EA
    KEYWORD "SIN"                       ; $EB
    KEYWORD "TAN"                       ; $EC
    KEYWORD "ATN"                       ; $ED
    KEYWORD "PEEK"                      ; $EE
    KEYWORD "EOF"                       ; $EF
    KEYWORD "LOC"                       ; $F0
    KEYWORD "LOF"                       ; $F1
    KEYWORD "CINT"                      ; $F2
    KEYWORD "CSNG"                      ; $F3
    KEYWORD "CDBL"                      ; $F4
    KEYWORD "FIX"                       ; $F5
    KEYWORD "LEN"                       ; $F6
    KEYWORD "STR$"                      ; $F7
    KEYWORD "VAL"                       ; $F8
    KEYWORD "ASC"                       ; $F9
    KEYWORD "CHR$"                      ; $FA
    KEYWORD "SPACE$"                    ; $FB
    KEYWORD "LEFT$"                     ; $FC
    KEYWORD "RIGHT$"                    ; $FD
    KEYWORD "MID$"                      ; $FE
    .byte $A7                           ; $FF '
    .byte $80                           ; the end

;; The statements' routines, from END ($80), in token order.
STMDSP:
    .word ST_END                        ; $80 END
    .word ST_FOR                        ; $81 FOR
    .word ST_NEXT                       ; $82 NEXT
    .word ST_DATA                       ; $83 DATA
    .word ST_INPUT                      ; $84 INPUT
    .word ST_DIM                        ; $85 DIM
    .word ST_READ                       ; $86 READ
    .word ST_LET                        ; $87 LET
    .word ST_GOTO                       ; $88 GOTO
    .word ST_RUN                        ; $89 RUN
    .word ST_IF                         ; $8A IF
    .word ST_RESTORE                    ; $8B RESTORE
    .word ST_GOSUB                      ; $8C GOSUB
    .word ST_RETURN                     ; $8D RETURN
    .word ST_REM                        ; $8E REM
    .word ST_STOP                       ; $8F STOP
    .word ST_WIDTH                      ; $90 WIDTH
    .word ST_REM                        ; $91 ELSE
    .word ST_LINE                       ; $92 LINE
    .word ST_EDIT                       ; $93 EDIT
    .word ST_ERROR                      ; $94 ERROR
    .word ST_RESUME                     ; $95 RESUME
    .word ST_OUT                        ; $96 OUT
    .word ST_ON                         ; $97 ON
    .word ST_DSKO                       ; $98 DSKO$
    .word ST_OPEN                       ; $99 OPEN
    .word ST_CLOSE                      ; $9A CLOSE
    .word ST_LOAD                       ; $9B LOAD
    .word ST_MERGE                      ; $9C MERGE
    .word ST_FILES                      ; $9D FILES
    .word ST_SAVE                       ; $9E SAVE
    .word ST_LFILES                     ; $9F LFILES
    .word ST_LPRINT                     ; $A0 LPRINT
    .word ST_DEF                        ; $A1 DEF
    .word ST_POKE                       ; $A2 POKE
    .word ST_PRINT                      ; $A3 PRINT
    .word ST_CONT                       ; $A4 CONT
    .word ST_LIST                       ; $A5 LIST
    .word ST_LLIST                      ; $A6 LLIST
    .word ST_CLEAR                      ; $A7 CLEAR
    .word ST_CLOAD                      ; $A8 CLOAD
    .word ST_CSAVE                      ; $A9 CSAVE
    .word ST_TIME                       ; $AA TIME$
    .word ST_DATE                       ; $AB DATE$
    .word ST_DAY                        ; $AC DAY$
    .word ST_COM                        ; $AD COM
    .word ST_COM                        ; $AE MDM
    .word ST_KEY                        ; $AF KEY
    .word CLS                           ; $B0 CLS
    .word ST_BEEP                       ; $B1 BEEP
    .word ST_SOUND                      ; $B2 SOUND
    .word PRTLCD                        ; $B3 LCOPY
    .word ST_PSET                       ; $B4 PSET
    .word ST_PRESET                     ; $B5 PRESET
    .word ST_MOTOR                      ; $B6 MOTOR
    .word ST_MAX                        ; $B7 MAX
    .word ST_POWER                      ; $B8 POWER
    .word ST_CALL                       ; $B9 CALL
    .word MENU                          ; $BA MENU
    .word ST_IPL                        ; $BB IPL
    .word ST_NAME                       ; $BC NAME
    .word ST_KILL                       ; $BD KILL
    .word ST_SCREEN                     ; $BE SCREEN
    .word ST_NEW                        ; $BF NEW

;; The operators' precedences, from + ($D0), in token order: the higher binds the tighter.
OPTAB:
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
    .byte $7B                           ; \

;; The conversions to each type, by the type's low three bits (DOCNVF).
DECDSP:
    .word FN_CDBL                       ; to double
    .word 0                             ; (unused)
    .word FN_CINT                       ; to integer
    .word CHKSTR                        ; string check
    .word FN_CSNG                       ; to single

;; The double-precision operators: + - * / ^ and the comparison.
DBLDSP:
    .word DADD                          ; double +
    .word DSUB                          ; double -
    .word DMULT                         ; double *
    .word DDIV                          ; double /
    .word DPWR                          ; double ^
    .word DCOMP                         ; double compare

;; The single-precision operators: + - * / ^ and the comparison. The arithmetic goes on in the double routines;
;; the comparison gives its result in A, for DOCMP.
SNGDSP:
    .word FADD                          ; single +
    .word FSUB                          ; single -
    .word FMULT                         ; single *
    .word FDIV                          ; single /
    .word FPWR                          ; single ^
    .word FCOMP                         ; single compare

;; The integer operators: + - * / ^ and the comparison.
INTDSP:
    .word IADD                          ; integer +
    .word ISUB                          ; integer -
    .word IMULT                         ; integer *
    .word INTDIV                        ; integer /
    .word IPWR                          ; integer ^
    .word ICOMP                         ; integer compare

;; The errors' two letters, codes 1 to 22 and then 50 to 58 (ERRMOR).
ERRTAB:
    .byte "NF"                          ; 1
    .byte "SN"                          ; 2
    .byte "RG"                          ; 3
    .byte "OD"                          ; 4
    .byte "FC"                          ; 5
    .byte "OV"                          ; 6
    .byte "OM"                          ; 7
    .byte "UL"                          ; 8
    .byte "BS"                          ; 9
    .byte "DD"                          ; 10
    .byte "/0"                          ; 11
    .byte "ID"                          ; 12
    .byte "TM"                          ; 13
    .byte "OS"                          ; 14
    .byte "LS"                          ; 15
    .byte "ST"                          ; 16
    .byte "CN"                          ; 17
    .byte "IO"                          ; 18
    .byte "NR"                          ; 19
    .byte "RW"                          ; 20
    .byte "UE"                          ; 21
    .byte "MO"                          ; 22
    .byte "IE"                          ; 50
    .byte "BN"                          ; 51
    .byte "FF"                          ; 52
    .byte "AO"                          ; 53
    .byte "EF"                          ; 54
    .byte "NM"                          ; 55
    .byte "DS"                          ; 56
    .byte "FL"                          ; 57
    .byte "CF"                          ; 58

;; The block the cold start copies to $F5F0, $90 bytes: the hooks and routines the ROM runs in RAM (the
;; interrupts', INP's and OUT's among them) and their variables.
RAMIMG:
    .byte $4D, $8A, $00, $00, $F0, $F5, $C9, $00, $00, $FB, $C9, $00, $C9, $00, $00, $C9
    .byte $00, $00, $C3, $31, $14, $3E, $01, $D3, $E8, $21, $40, $00, $11, $A4, $FA, $7E
    .byte $12, $23, $13, $7D, $D6, $48, $C2, $0F, $F6, $D3, $E8, $2A, $A4, $FA, $11

.if MODEL = 100
    .byte $54, $43
.else
    .byte $41, $42
.endif

    .byte $C3, $18, $00, $F3, $3E, $01, $D3, $E8, $C7, $00, $01, $00, $00, $FF, $FF, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $01, $01, $08, $28, $00, $00, $00, $01
    .byte $01, $01, $01, $19, $28, $00, $00, $00, $50, $38, $30, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $64, $FF, $00, $00, $4D, $37, $49, $31

.if MODEL = 100
    .byte $45
.else
    .byte $44
.endif

    .byte $C3, $00, $00, $00, $C9, $00, $C9, $D3, $00, $C9, $DB, $00, $C9, $3A, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $0E, $00, $15, $FD, $FE, $FF, $B2, $FC, $00, $00

;; " Error", after an error's letters.
ERRMSG:
    .byte " Error", $00

;; " in ", before an error's or a BREAK's line number.
INTXT:
    .byte " in ", $00

;; "Ok", BASIC's prompt.
REDDY:
    .byte "Ok", Ascii::CR, Ascii::LF, $00

;; "Break", when BREAK stops a program.
BRKTXT:
    .byte "Break", $00
