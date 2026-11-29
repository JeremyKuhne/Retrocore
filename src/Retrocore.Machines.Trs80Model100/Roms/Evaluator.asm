;; MODEL 100 ROM: THE FORMULA EVALUATOR, THE OPERATORS, LPOS, POS, INP, OUT AND THE ARGUMENT HELPERS
;;
;; Microsoft's evaluator, in MBASIC's order and nearly its code (Mbasic/Evaluator.asm), for the Model 100's BCD
;; numbers. In order:
;;
;; - FRMEVL evaluates an expression into the FAC ($FC18) by precedence: EVAL reads an operand, RETAOP applies the
;;   operators after it through OPTAB's precedences, and APPLOP brings both operands to the wider type and
;;   dispatches through INTDSP, SNGDSP or DBLDSP. Relations, AND to IMP, MOD and \ have routines of their own.
;; - EVAL reads a number, a variable, a string, a parenthesized expression, a unary minus or NOT, and the
;;   functions: ERR, ERL, TIME$, DATE$, DAY$, MAXFILES and MAXRAM, HIMEM, VARPTR, INPUT$ (INPUT's token and a
;;   dollar sign), the functions whose tokens follow the statements' ($C6-$CA: STRING$, INSTR, DSKI$, INKEY$ and
;;   CSRLIN), and the rest through FUNDSP.
;; - LPOS, POS, INP and OUT, and the argument helpers GETINT and GETBYT.
;;
;; The FAC's value takes VALTYP's bytes: a single 4 bytes from $FC18, a double 8, an integer 2 at $FC1A, and a
;; string's descriptor's address at $FC1A. The types are 2 integer, 3 string, 4 single and 8 double.
;;
;; Runs at $0DA9-$113A. Model100.asm describes the ROM as a whole and how it is named.

;; Requires an opening parenthesis, then evaluates the expression after it.
;;
;; In:    HL = the text, at the parenthesis
;; Out:   HL = the text after the expression, FAC = the value, VALTYP = its type
;; Errors: Syntax error without the parenthesis
FRMPRN:
    RST 1
    .byte '('                           ; SYNCHR

;; Evaluates the expression at HL into the FAC.
;;
;; In:    HL = the text, at the expression's first character
;; Out:   HL = the text after the expression, FAC = the value, VALTYP = its type
;; Errors: Missing operand without an operand, Syntax error, Type mismatch, Overflow, and the errors of the
;;   functions called
;; Entry: FRMCHK = HL at the character before the expression, LPOPER = evaluates only the operators
;;   that bind tighter than the precedence in D
FRMEVL:
    DCX H                               ; fetch the first character again

FRMCHK:
    MVI D,$00                           ; any operator binds tighter than 0

LPOPER:
    PUSH D                              ; keep the pending operator's precedence
    MVI C,$01                           ; room for the recursion
    CALL GETSTK
    CALL EVAL                           ; the operand

;; Goes on with an expression after an operand: keeps the text pointer, then applies the next operator.
;;
;; In:    HL = the text after the operand
TSTOP:
    SHLD TEMP2

;; Applies the operator after an operand, or returns at the end of the expression.
;;
;; Remarks: The operators are the tokens + to \ ($D0-$DB), the relations > = < ($DC-$DE) going to DORELS. An
;; operator that binds no tighter than the pending one in B returns, so that the caller applies the pending one
;; first. + of two strings goes to CAT.
;;
;; In:    TEMP2 = the text after the operand, the pending precedence on the stack
;; Out:   HL = the text at the character that ended the expression, TEMP3 = the same
RETAOP:
    LHLD TEMP2                          ; HL = the text after the operand
    POP B                               ; B = the pending precedence
    MOV A,M
    SHLD TEMP3
    CPI TK_PLUS
    RC                                  ; not an operator
    CPI TK_SGN
    RNC
    CPI TK_GREATER
    JNC DORELS                          ; a relation
    SUI TK_PLUS
    MOV E,A                             ; E = the operator, from 0 for +
    JNZ NTPLUS
    LDA VALTYP                          ; + of a string joins strings
    CPI $03
    MOV A,E
    JZ CAT

NTPLUS:
    LXI H,OPTAB
    MVI D,$00
    DAD D
    MOV A,B                             ; A = the pending precedence
    MOV D,M                             ; D = this operator's
    CMP D                               ; binds no tighter: apply the pending one first
    RNC
    PUSH B                              ; keep the pending precedence
    LXI B,RETAOP                        ; come back there after applying it
    PUSH B
    MOV A,D
    CPI $51                             ; AND, OR, XOR, EQV and IMP work in integers,
    JC ANDORD
    ANI $FE                             ; and so do MOD (122) and \ (123)
    CPI $7A
    JZ ANDORD

;; Pushes the FAC as an operator's left operand, then evaluates the right one and applies them at APPLOP.
;;
;; Remarks: The value is pushed a word at a time: the word at D_FC1A, all an integer has; then the FAC's first
;; word, which completes a single; then the words at D_FC1E and D_FC1C, which complete a double; then the type
;; and operator as one word.
;;
;; In:    D = the operator's precedence, E = the operator
;; Errors: Type mismatch for a string
;; Entry: VPUSHD = pushes the type and operator, with A the type less 3
NUMREL:
    LXI H,D_FC1A
    LDA VALTYP
    SUI $03                             ; zero for a string,
    JZ TMERR
    ORA A                               ; negative for an integer, odd parity for a single
    LHLD D_FC1A
    PUSH H
    JM VPUSHD
    LHLD FAC
    PUSH H
    JPO VPUSHD
    LHLD D_FC1E
    PUSH H
    LHLD D_FC1C
    PUSH H

VPUSHD:
    ADI $03                             ; A = the type
    MOV C,E                             ; C = the operator
    MOV B,A                             ; B = the left operand's type
    PUSH B
    LXI B,APPLOP                        ; apply it at APPLOP

;; Pushes the routine that will apply the operator, then evaluates the right operand from the operator.
;;
;; In:    BC = the routine, D = the operator's precedence, TEMP3 = the text at the operator
FINTMP:
    PUSH B
    LHLD TEMP3
    JMP LPOPER

;; Gathers the relational operators after an operand into a mask in D: 1 for >, 2 for =, 4 for <.
;;
;; In:    A = the first relational token, HL = the text there
;; Errors: Syntax error for the same relation twice
;; Entry: LOPREL = takes the next token, with D the mask so far
DORELS:
    MVI D,$00

LOPREL:
    SUI TK_GREATER
    JC FINREL                           ; not a relation: the mask is done
    CPI $03
    JNC FINREL
    CPI $01                             ; 1 2 4 for > = <
    RAL
    XRA D                               ; add the bit, a smaller result if it was there
    CMP D
    MOV D,A
    JC SNERR
    SHLD TEMP3                          ; the operator's position
    RST 2                               ; CHRGTR
    JMP LOPREL

;; Pushes the left operand of AND, OR, XOR, EQV, IMP, MOD or \ as an integer, then evaluates the right one.
;;
;; In:    D = the operator's precedence, which tells DANDOR the operator
ANDORD:
    PUSH D
    CALL FN_CINT                        ; HL = the integer
    POP D
    PUSH H
    LXI B,DANDOR
    JMP FINTMP

;; Pushes the left operand of a relation and evaluates the right one, comparing them at DOCMP.
;;
;; Remarks: Numbers go through APPLOP as operator 5, each type's comparison; strings push their descriptor for
;; STRCMP. If the pending operator binds at least as tightly, it returns at once, the relation unapplied.
;;
;; In:    D = the relations' mask, B = the pending precedence
FINREL:
    MOV A,B                             ; relations have precedence 100
    CPI $64
    RNC
    PUSH B                              ; keep the pending precedence
    PUSH D                              ; and the mask, for DOCMP
    LXI D,$6405                         ; D = precedence 100, E = operator 5, compare
    LXI H,DOCMP                         ; the result becomes true or false there
    PUSH H
    RST 5                               ; GETYPE
    JNZ NUMREL                          ; a number
    LHLD D_FC1A                         ; a string: its descriptor
    PUSH H
    LXI B,STRCMP
    JMP FINTMP

;; Applies an arithmetic operator or a numeric comparison to the left operand on the stack and the FAC.
;;
;; Remarks: Both are brought to the wider of their types first. Integer routines get the left operand in DE and
;; the right in HL; single ones the left in BC and DE and the right in the FAC; double ones the left in the FAC
;; and the right at D_FC69 (L_3484 copies it there). The stack holds the left operand's type (B) and the operator
;; (C) as a word, then the left operand.
;;
;; Errors: Type mismatch for a string on the right
APPLOP:
    POP B                               ; B = the left type, C = the operator
    MOV A,C
    STA DORES                           ; kept for the dispatch
    LDA VALTYP
    CMP B                               ; the same types?
    JNZ VALNSM
    CPI $02
    JZ INTDPC
    CPI $04
    JZ SNGDPC
    JNC DBLDPC

;; Converts the operand of the narrower type, for APPLOP's operands of two types.
;;
;; In:    A = the FAC's type, B = the left operand's type
;; Errors: Type mismatch for a string in the FAC
VALNSM:
    MOV D,A                             ; D = the FAC's type
    MOV A,B
    CPI $08                             ; the left one double
    JZ STKDBL
    MOV A,D
    CPI $08                             ; the right one double
    JZ FACDBL
    MOV A,B
    CPI $04                             ; the left one single
    JZ STKSNG
    MOV A,D
    CPI $03                             ; a string on the right
    JZ TMERR
    JNC FACSNG                          ; the right one single

;; Applies an integer operator through INTDSP, with the left operand in DE and the right in HL.
;;
;; In:    C = the operator, the left operand on the stack
INTDPC:
    LXI H,INTDSP
    MVI B,$00
    DAD B                               ; two bytes an entry
    DAD B
    MOV C,M                             ; BC = the routine
    INX H
    MOV B,M
    POP D                               ; DE = the left operand
    LHLD D_FC1A                         ; HL = the right operand
    PUSH B                              ; run the routine
    RET

;; Applies a double-precision operator whose left operand is double, converting the FAC to double.
;;
;; Remarks: The left operand is on the stack.
;;
;; Entry: DBLDPC = the FAC already double, SNGDBL = pops a single into the FAC, SETDBL = makes the FAC double and
;;   dispatches, DODSP = dispatches through the table in HL
STKDBL:
    CALL FN_CDBL

DBLDPC:
    CALL L_3484                         ; the right operand out of the FAC
    POP H                               ; the left one's last half into the FAC
    SHLD D_FC1C
    POP H
    SHLD D_FC1E

SNGDBL:
    POP B                               ; and its first half
    POP D
    CALL L_3432                         ; BCDE into the FAC

SETDBL:
    CALL FN_CDBL                        ; the left operand double
    LXI H,DBLDSP

DODSP:
    LDA DORES                           ; the operator's entry,
    RLC                                 ; two bytes each
    ADD L
    MOV L,A
    ADC H
    SUB L
    MOV H,A
    MOV A,M                             ; HL = the routine
    INX H
    MOV H,M
    MOV L,A
    PCHL

;; Applies an operator to a double FAC and an integer or single left operand, which becomes double.
;;
;; In:    B = the left operand's type, the left operand on the stack
FACDBL:
    MOV A,B
    PUSH PSW
    CALL L_3484                         ; the right operand out of the FAC
    POP PSW
    STA VALTYP                          ; the FAC takes the left one's type
    CPI $04
    JZ SNGDBL                           ; a single
    POP H                               ; an integer
    SHLD D_FC1A
    JMP SETDBL

;; Applies an operator whose left operand is single, converting the FAC to single.
;;
;; Remarks: The left operand is on the stack.
;;
;; Entry: SNGDPC = the FAC already single, SNGDO = dispatches, with BC and DE the left operand
STKSNG:
    CALL FN_CSNG

SNGDPC:
    POP B                               ; BC and DE = the left operand
    POP D

SNGDO:
    LXI H,SNGDSP
    JMP DODSP

;; Applies an operator to a single FAC and an integer left operand, which becomes single.
;;
;; Remarks: The left operand is on the stack.
FACSNG:
    POP H                               ; HL = the left integer
    CALL L_3422                         ; push the right operand
    CALL L_3543                         ; the left one single,
    CALL L_343D                         ; into BC and DE
    POP H                               ; the right one back into the FAC
    SHLD FAC
    POP H
    SHLD D_FC1A
    JMP SNGDO

;; Divides two integers with /, as singles, so that 1/3 is not 0.
;;
;; Remarks: The single division (L_380E) goes on in the double one (L_2DC7), so the result is a double.
;;
;; In:    DE = the dividend, HL = the divisor
;; Out:   FAC = the quotient
INTDIV:
    PUSH H
    XCHG
    CALL L_3543                         ; the dividend single,
    POP H
    CALL L_3422                         ; pushed
    CALL L_3543                         ; the divisor single
    JMP L_380C

;; Evaluates one operand at HL into the FAC.
;;
;; In:    HL = the text before the operand
;; Out:   HL = the text after the operand, FAC = the value, VALTYP = its type
;; Errors: Missing operand if there is no operand
EVAL:
    RST 2                               ; CHRGTR
    JZ MOERR                            ; nothing there
    JC L_3840                           ; FIN: a digit starts a number
    CALL ISLET2                         ; a letter starts a variable
    JNC ISVAR
    CPI TK_PLUS                         ; a unary plus is skipped
    JZ EVAL
    CPI '.'                             ; a number
    JZ L_3840
    CPI TK_MINUS
    JZ DOMIN
    CPI '"'
    JZ STRLTI
    CPI TK_NOT
    JZ NOTER
    CPI TK_ERR
    JNZ NTERC
    RST 2                               ; CHRGTR
    LDA ERRFLG                          ; the last error's code
    PUSH H
    CALL SNGFLT                         ; as an integer
    POP H
    RET

NTERC:
    CPI TK_ERL
    JNZ NTERL
    RST 2                               ; CHRGTR
    PUSH H
    LHLD ERRLIN
    CALL L_37DB                         ; unsigned, as a single
    POP H
    RET

NTERL:
    CPI TK_TIME
    JZ L_1904                           ; TIME$
    CPI TK_DATE
    JZ L_1924                           ; DATE$
    CPI TK_DAY
    JZ L_1955                           ; DAY$
    CPI TK_MAX
    JZ FN_MAX                           ; MAXFILES and MAXRAM
    CPI TK_HIMEM
    JZ FN_HIMEM                         ; HIMEM
    CPI TK_VARPTR
    JNZ NTVARP
    RST 2                               ; CHRGTR
    RST 1
    .byte '('                           ; SYNCHR
    CPI '#'                             ; a file?
    JNZ NVRFIL
    CALL GTBYTC                         ; the file's number
    PUSH H
    CALL L_4C84                         ; its block
    XCHG
    POP H
    JMP VARRET

;; Finds VARPTR's variable, without creating it.
;;
;; In:    HL = the text at the variable
;; Entry: VARRET = returns the address in DE as an integer
NVRFIL:
    CALL PTRGTN                         ; DE = the variable, 0 for a missing simple one

VARRET:
    RST 1
    .byte ')'                           ; SYNCHR
    PUSH H
    XCHG
    MOV A,H                             ; zero: it does not exist
    ORA L
    JZ FCERR
    CALL L_3510                         ; MAKINT: the address as an integer
    POP H
    RET

;; Evaluates INPUT$ (INPUT's token and a dollar sign) and the functions whose tokens follow the statements'
;; ($C6-$CA), then the rest through FUNDSP.
NTVARP:
    CPI TK_INSTR
    JZ FN_INSTR
    CPI TK_INKEY
    JZ FN_INKEY
    CPI TK_STRING
    JZ FN_STRING
    CPI TK_INPUT
    JZ FN_INPUT                         ; INPUT$
    CPI TK_CSRLIN
    JZ FN_CSRLIN
    CPI TK_DSKI
    JZ FN_DSKI
    SUI TK_SGN                          ; the functions from SGN
    JNC NTMRND

;; Evaluates an expression in parentheses.
;;
;; In:    HL = the text at the opening parenthesis
;; Out:   HL = the text after the closing one, FAC = the value, VALTYP = its type
;; Errors: Syntax error without either parenthesis
PARCHK:
    CALL FRMPRN
    RST 1
    .byte ')'                           ; SYNCHR
    RET

;; Evaluates unary minus: the operand, at a precedence above everything but ^, then negates it.
;;
;; In:    HL = the text at the minus
;; Out:   HL = the text after the operand, FAC = the value
;; Entry: LABBCK = pops HL and returns, where the functions return
DOMIN:
    MVI D,$7D                           ; below ^, above the rest
    CALL LPOPER
    LHLD TEMP2
    PUSH H
    CALL L_33F6                         ; negate it

LABBCK:
    POP H
    RET

;; Evaluates a variable: a number's value into the FAC, a string's descriptor address into $FC1A.
;;
;; In:    HL = the text at the name
;; Out:   HL = the text after the name, FAC = the value or descriptor
;; Entry: RETVAR = PTRGET's return address here
ISVAR:
    CALL PTRGET                         ; DE = the variable

RETVAR:
    PUSH H
    XCHG
    SHLD D_FC1A                         ; a string's descriptor
    RST 5                               ; GETYPE
    CNZ L_347E                          ; a number's value into the FAC
    POP H
    RET

;; Turns a lowercase letter into a capital.
;;
;; In:    HL = the character, for MAKUPL, A = the character, for MAKUPS
;; Out:   A = the character, in capitals
;; Keeps: BC, DE, HL
;; Entry: MAKUPS = takes the character in A
MAKUPL:
    MOV A,M

MAKUPS:
    CPI 'a'
    RC
    CPI 'z'+1
    RNC
    ANI $5F
    RET

;; Calls the function whose number, from 0 for SGN, is in A.
;;
;; Remarks: LEFT$, RIGHT$ and MID$ (offsets from $3A) get their string's descriptor and their first number on the
;; stack; the others their argument in parentheses (OKNORM).
;;
;; In:    A = the function's number, HL = the text at its token
;; Out:   HL = the text after the function, FAC = the value
NTMRND:
    MVI B,$00
    RLC                                 ; BC = its offset in FUNDSP
    MOV C,A
    PUSH B
    RST 2                               ; CHRGTR
    MOV A,C
    CPI $39
    JC OKNORM
    CALL FRMPRN                         ; the string
    RST 1
    .byte ','                           ; SYNCHR
    CALL CHKSTR                         ; it must be a string
    XCHG
    LHLD D_FC1A                         ; its descriptor
    XTHL                                ; under the offset
    PUSH H
    XCHG
    CALL GETBYT                         ; E = the number
    XCHG                                ; DE = the text, HL = the number
    XTHL                                ; under the offset
    JMP FINGO

;; Evaluates a function's argument in parentheses, in double precision for SQR to ATN, and calls it.
;;
;; In:    HL = the text at the parenthesis, the function's offset on the stack
;; Out:   HL = the text after the function, FAC = the value
OKNORM:
    CALL PARCHK
    XTHL                                ; stack the text, HL = the offset
    MOV A,L
    CPI $0E                             ; SQR
    JC NOTFRF
    CPI $1D                             ; past ATN
    JNC NOTFRF
    RST 5                               ; GETYPE: carry for anything but a double
    PUSH H
    CC FN_CDBL
    POP H

;; Calls the function at offset HL in FUNDSP, returning through LABBCK.
;;
;; In:    HL = the offset, the text pointer on the stack
;; Entry: FINGO = calls it without returning through LABBCK
NOTFRF:
    LXI D,LABBCK                        ; restore the text pointer after
    PUSH D

FINGO:
    LXI B,FUNDSP

;; Jumps to the address in the table at BC, entry HL.
;;
;; In:    BC = the table, HL = the entry's offset
DISPAT:
    DAD B
    MOV C,M
    INX H
    MOV H,M
    MOV L,C
    PCHL

;; Reads the sign of a number's exponent, for FIN.
;;
;; In:    A = the character after the E, D = the exponent's sign flag, HL = the text
;; Out:   D = one less for a minus, zero = set for a sign, else HL = the text before the character
MINPLS:
    DCR D                               ; assume minus
    CPI TK_MINUS
    RZ
    CPI '-'
    RZ
    INR D                               ; plus
    CPI '+'
    RZ
    CPI TK_PLUS
    RZ
    DCX H                               ; no sign: read the digit again
    RET

;; Turns a comparison's result into -1 for true or 0 for false, by the relations written.
;;
;; In:    A = the comparison: 1 for less, 0 for equal, -1 for greater (carry set with -1), the mask from DORELS on
;;   the stack
DOCMP:
    INR A                               ; 1 2 4 for > = <
    ADC A
    POP B                               ; B = the mask
    ANA B                               ; any match?
    ADI $FF                             ; carry if so
    SBB A                               ; -1 or 0
    CALL L_340A                         ; as an integer
    JMP RETAPG

;; Evaluates NOT: its operand, at precedence 90, below the relations and above AND, complemented as an integer.
;;
;; In:    HL = the text at the NOT
NOTER:
    MVI D,$5A                           ; precedence 90
    CALL LPOPER
    CALL FN_CINT
    MOV A,L
    CMA
    MOV L,A
    MOV A,H
    CMA
    MOV H,A
    SHLD D_FC1A
    POP B                               ; drop EVAL's return: the text pointer is in TEMP2

;; Goes back to RETAOP, to apply the operator after the operand.
RETAPG:
    JMP RETAOP

;; Sets the flags for the FAC's type.
;;
;; Out:   A = the type less 3, carry = clear for a double, zero = set for a string, negative = set for an
;;   integer, parity = clear (odd) for a single
;; Keeps: BC, DE, HL
GETYPR:
    LDA VALTYP
    CPI $08                             ; carry for anything but a double
    DCR A
    DCR A
    DCR A
    RET

;; Applies AND, OR, XOR, EQV, IMP, MOD or \ to the integer on the stack and the FAC.
;;
;; Remarks: The operator's precedence in B tells which (OPTAB): 40 IMP, 50 EQV, 60 XOR, 70 OR, 80 AND, 122 MOD,
;; 123 \.
;;
;; In:    B = the precedence, the left operand on the stack
;; Out:   FAC = the integer result
DANDOR:
    MOV A,B
    PUSH PSW
    CALL FN_CINT                        ; HL = the right operand
    POP PSW
    POP D                               ; DE = the left one
    CPI $7A                             ; MOD
    JZ L_37DF
    CPI $7B                             ; \
    JZ L_377E
    LXI B,GIVINT                        ; A and L become the result
    PUSH B
    CPI $46                             ; OR?
    JNZ NOTOR
    MOV A,E
    ORA L
    MOV L,A
    MOV A,H
    ORA D
    RET

;; Applies AND, or tries the next operator, for DANDOR.
;;
;; In:    A = the precedence, DE, HL = the operands
;; Out:   A, L = the result
NOTOR:
    CPI $50                             ; AND?
    JNZ NOTAND
    MOV A,E
    ANA L
    MOV L,A
    MOV A,H
    ANA D
    RET

;; Applies XOR, or tries the next operator, for DANDOR.
;;
;; In:    A = the precedence, DE, HL = the operands
;; Out:   A, L = the result
NOTAND:
    CPI $3C                             ; XOR?
    JNZ NOTXOR
    MOV A,E
    XRA L
    MOV L,A
    MOV A,H
    XRA D
    RET

;; Applies EQV, or IMP, for DANDOR.
;;
;; In:    A = the precedence, DE, HL = the operands
;; Out:   A, L = the result
NOTXOR:
    CPI $32                             ; EQV?
    JNZ NOTEQV
    MOV A,E
    XRA L
    CMA
    MOV L,A
    MOV A,H
    XRA D
    CMA
    RET

;; Applies IMP for DANDOR: left IMP right is NOT (left AND NOT right).
;;
;; In:    DE = the left operand, HL = the right one
;; Out:   A, L = the result
NOTEQV:
    MOV A,L
    CMA
    ANA E
    CMA
    MOV L,A
    MOV A,H
    CMA
    ANA D
    CMA
    RET

;; Subtracts DE from HL and gives the result, unsigned, in the FAC.
;;
;; In:    HL, DE = the numbers
;; Out:   FAC = HL - DE
GIVDBL:
    MOV A,L
    SUB E
    MOV L,A
    MOV A,H
    SBB D
    MOV H,A
    JMP L_37DB

;; LPOS: the printer's column.
;;
;; Out:   FAC = the column, an integer
FN_LPOS:
    LDA LPTPOS
    JMP SNGFLT

;; POS: the cursor's column.
;;
;; Out:   FAC = the column, an integer
FN_POS:
    LDA TTYPOS

;; Returns the byte in A as an integer in the FAC.
;;
;; In:    A = the byte
;; Out:   FAC = the integer, VALTYP = 2
;; Entry: GIVINT = returns A and L as the high and low bytes
SNGFLT:
    MOV L,A
    XRA A

GIVINT:
    MOV H,A
    JMP L_3510                          ; MAKINT

;; Converts the FAC to the type in A through DECDSP.
;;
;; In:    A = the type
;; Out:   FAC = the value, of that type
;; Errors: Type mismatch for a string to a number or a number to a string
;; Keeps: HL
DOCNVF:
    PUSH H
    ANI $07                             ; 8 becomes 0
    LXI H,DECDSP
    MOV C,A
    MVI B,$00
    DAD B
    CALL DISPAT
    POP H
    RET

;; Gives an Illegal direct error in direct mode.
;;
;; Keeps: BC, DE, HL
;; Errors: Illegal direct
ERRDIR:
    PUSH H
    LHLD CURLIN                         ; direct mode is line 65535
    INX H
    MOV A,H
    ORA L
    POP H
    RNZ
    MVI E,ERR_ID
    JMP ERROR

;; Runs a statement token past the statements' range: MID$ as an assignment (LHSMID), else a Syntax error.
;;
;; In:    A = the token less $80, HL = the text at it
ISMID:
    CPI TK_MID-$80
    JNZ SNERR
    INX H
    JMP LHSMID

    ; Nothing reaches this jump.
    JMP SNERR

;; INP: reads the port given, through the IN instruction at $F66A whose port byte it sets.
;;
;; Out:   FAC = the byte read, an integer
FN_INP:
    CALL CONINT                         ; the port
    STA INPORT
    CALL INPSUB
    JMP SNGFLT

;; Runs OUT: writes the value to the port, through the OUT instruction at $F667 whose port byte SETIO sets.
ST_OUT:
    CALL SETIO                          ; A = the value
    JMP OUTSUB

;; Evaluates the expression after the next character as an integer.
;;
;; In:    HL = the text, at the character before the expression's
;; Out:   DE = the integer, HL = the text after it, A = D, zero = set if it is 0-255, negative = set if it is
;;   negative
;; Errors: Overflow past the integer range
;; Entry: GETIN2 = HL at the expression's first character, INTFR2 = the value is in the FAC
GETINT:
    RST 2                               ; CHRGTR

GETIN2:
    CALL FRMEVL

INTFR2:
    PUSH H
    CALL FN_CINT                        ; HL = the integer
    XCHG
    POP H
    MOV A,D                             ; flags for the high byte
    ORA A
    RET

;; Reads OUT's port and value, setting the port in OUT's instruction and INP's.
;;
;; In:    HL = the text at the port
;; Out:   A, E = the value, HL = the text after it
;; Errors: Syntax error without the comma, Illegal function call for a value past 255
SETIO:
    CALL GETBYT                         ; the port
    STA INPORT
    STA OUTPRT
    RST 1
    .byte ','                           ; SYNCHR
    JMP GETBYT

;; Evaluates the expression after the next character as a byte.
;;
;; In:    HL = the text, at the character before the expression's
;; Out:   A, E = the byte, HL = the text after it, zero = set at the end of the statement
;; Errors: Illegal function call past 255
;; Entry: GETBYT = HL at the expression's first character, CONINT = the value is in the FAC
GTBYTC:
    RST 2                               ; CHRGTR

GETBYT:
    CALL FRMEVL

CONINT:
    CALL INTFR2
    JNZ FCERR                           ; past 255
    DCX H                               ; flags for the character after it
    RST 2                               ; CHRGTR
    MOV A,E
    RET
