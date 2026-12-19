; COMMODORE 128 BASIC 7.0: EXPRESSIONS AND VARIABLES ($77D7-$7FFF)

; The type checks, the expression evaluator, variable and array lookup, -04's patches at $7E82, and the lower chip's
; last bytes.

;; Evaluates the expression at TXTPTR with FRMEVL and then insists that the result is numeric, giving ?TYPE MISMATCH
;; ERROR for a string.
;; Out: FAC1 = value, VALTYP = 0, TXTPTR at the terminator
FRMNUM:
    JSR FRMEVL

;; Gives ?TYPE MISMATCH ERROR unless the last value evaluated (VALTYP) is numeric.
;; In: VALTYP
;; Out: carry = clear
CHKNUM:
    CLC
    BCC CHKVAL

;; Gives ?TYPE MISMATCH ERROR unless the last value evaluated (VALTYP) is a string.
;; In: VALTYP
;; Out: carry = set
CHKSTR:
    SEC

;; Common type check: carry says which type is wanted and VALTYP says which type was produced; a mismatch ends in
;; ?TYPE MISMATCH ERROR, otherwise it simply returns.
;; In: carry = set to require a string, clear to require a number, VALTYP
;; Out: carry = unchanged
CHKVAL:
    BIT VALTYP
    BMI DOCSTR
    BCS CHKERR
CHKOK:
    RTS
DOCSTR:
    BCS CHKOK

;; Reports ?TYPE MISMATCH ERROR. Also jumped to directly by statements that find the wrong type.
CHKERR:
    LDX #ERRTM
    .byte $2C

;; Reports ?FORMULA TOO COMPLEX ERROR; LPOPER branches here when recursion has left too little system stack.
STERR:
    LDX #ERRST
    JMP ERROR

;; The expression evaluator. Backs TXTPTR up one byte, pushes a dummy precedence of 0 and parses terms (through EVAL)
;; and binary and relational operators, using the precedence and dispatch addresses in OPTAB, until a character that
;; is not an operator ends the expression. Pending operators wait on the stack as their routine's address, the left
;; operand (sign and rounded FAC1) and the precedence/relation mask. Handles both numbers and strings.
;; In: TXTPTR = address of the first character of the expression
;; Out: FAC1 = numeric result, or FACMO/FACMO+1 = pointer to a string descriptor, VALTYP = $FF for a string or 0 for a
;; number, TXTPTR at the terminating character, A = FACEXP (not the terminator)
FRMEVL:
    LDX TXTPTR
    BNE FRMEVL_DEC_TXTPTR_LO
    DEC TXTPTR+1
FRMEVL_DEC_TXTPTR_LO:
    DEC TXTPTR
    LDX #0
    .byte $24

;; Pushes a relation mask and an operator precedence, checks that at least 44 bytes of system stack remain (else
;; ?FORMULA TOO COMPLEX ERROR), evaluates the next term with EVAL and then scans for operators. Relational characters
;; (greater, equal, less) are collected as the values 1, 2 and 4 (bits 0-2) of OPMASK; a repeated one is a syntax
;; error.
;; In: A = relation mask (not pushed when entered from FRMEVL), X = precedence of the pending operator
LPOPER:
    PHA
    TXA
    PHA
    TSX
    CPX #<(SYSSTK+44)
    BCC STERR
    JSR EVAL
    LDA #0
    STA OPMASK

;; Re-enters the operator scan after an operand has been produced, by re-reading the current character. String
;; concatenation (CAT) jumps here after joining two strings so that the rest of the expression is evaluated.
TSTOP:
    JSR CHRGOT
LOPREL:
    SEC
    SBC #GREATK
    BCC ENDREL
    CMP #LESSTK-GREATK+1
    BCS ENDREL
    CMP #1
    ROL
    EOR #1
    EOR OPMASK
    CMP OPMASK
    BCC SNERR5
    STA OPMASK
    JSR CHRGET
    JMP LOPREL
ENDREL:
    LDX OPMASK
    BNE FINREL
    BCS QOP
    ADC #GREATK-PLUSTK
    BCC QOP
    ADC VALTYP
    BNE *+5
    JMP CAT
    ADC #$FF
    STA INDEX1
    ASL
    ADC INDEX1
    TAY
QPREC:
    PLA
    CMP OPTAB,Y
    BCS QCHNUM
    JSR CHKNUM
DOPREC:
    PHA

;; Pushes the operator at OPTAB offset Y together with FAC1 (through DOPRE1), then pops precedences and applies
;; pending operators whose precedence is not lower. Used for binary operators and, from GONPRC, for unary minus and
;; NOT. On entry: Y = offset of the operator's OPTAB entry, stack = previous precedence.
NEGPRC:
    JSR DOPRE1
    PLA
    LDY OPPTR
    BPL QPREC1
    TAX
    BEQ QOPGO
    BNE PULSTK
FINREL:
    LSR VALTYP
    TXA
    ROL
    LDX TXTPTR
    BNE FINRE2
    DEC TXTPTR+1
FINRE2:
    DEC TXTPTR
    LDY #PTDORL-OPTAB
    STA OPMASK
    BNE QPREC
QPREC1:
    CMP OPTAB,Y
    BCS PULSTK
    BCC DOPREC

;; Pushes the address (minus one) of the routine for the operator at OPTAB offset Y, saves FAC1 on the stack with
;; PUSHF1 and goes on to evaluate the right-hand operand through LPOPER. When that operand is complete, the final RTS
;; of the operator loop lands in the operator routine.
;; In: Y = OPTAB offset of the operator
DOPRE1:
    LDA OPTAB+2,Y
    PHA
    LDA OPTAB+1,Y
    PHA
    JSR PUSHF1
    LDA OPMASK
    JMP LPOPER
SNERR5:
    JMP SNERR

;; Pushes FAC1 on the stack below the caller's return address: it takes its own return address off the stack, pushes
;; FACSGN, rounds FAC1 and pushes FACLO, FACMO, FACMOH, FACHO and FACEXP, then jumps back to the caller.
;; In: Y = OPTAB offset (its precedence byte is loaded into X), FAC1
PUSHF1:
    LDA FACSGN
    LDX OPTAB,Y
    TAY
    CLC
    PLA
    ADC #1
    STA INDEX1
    PLA
    ADC #0
    STA INDEX1+1
    TYA
    PHA
    JSR ROUND
    LDA FACLO
    PHA
    LDA FACMO
    PHA
    LDA FACMOH
    PHA
    LDA FACHO
    PHA
    LDA FACEXP
    PHA
    JMP (INDEX1)
QOP:
    LDY #255
    PLA
QOPGO:
    BEQ QOPRTS
QCHNUM:
    CMP #100
    BEQ UNPSTK
    JSR CHKNUM
UNPSTK:
    STY OPPTR
PULSTK:
    PLA
    LSR
    STA DOMASK
    PLA
    STA ARGEXP
    PLA
    STA ARGHO
    PLA
    STA ARGMOH
    PLA
    STA ARGMO
    PLA
    STA ARGLO
    PLA
    STA ARGSGN
    EOR FACSGN
    STA ARISGN
QOPRTS:
    LDA FACEXP
    RTS

;; Evaluates one term (a constant, variable, string literal, function call, unary operator or parenthesised
;; expression) by jumping through the IEVAL vector, normally to NEVAL.
;; Out: FAC1 = value or FACMO/FACMO+1 = string descriptor pointer, VALTYP
EVAL:
    JMP (IEVAL)

;; Default handler of the IEVAL vector. Reads the next character and dispatches: a digit or '.' goes to FIN (text
;; bank), a letter to IS_VARIABLE, the pi token loads PIVAL, unary minus and NOT go through the operator code, a
;; leading '+' is skipped, a quote makes a string literal, FN calls FNDOER, function tokens go to ISFUN and anything
;; else must be a parenthesised expression. On exit: FAC1 or string descriptor pointer in FACMO/FACMO+1, VALTYP.
NEVAL:
    LDA #0
    STA VALTYP
EVAL0:
    JSR CHRGET
    BCS EVAL2
EVAL1:
    LDX #0
    JMP FIN
EVAL2:
    JSR ISLETC
    BCC *+5
    JMP IS_VARIABLE
    CMP #PI
    BNE QDOT
    LDA #<PIVAL
    LDY #>PIVAL
    JSR MOVFM
    JMP CHRGET

;; The constant pi as a five-byte packed float ($82 $49 $0F $DA $A1), loaded by the pi token.
PIVAL:
    .byte 130,73,15,218,161
QDOT:
    CMP #'.'
    BEQ EVAL1
    CMP #MINUTK
    BEQ DOMIN
    CMP #PLUSTK
    BEQ EVAL0
    CMP #'"'
    BNE EVAL3

;; Makes a string descriptor for a quoted literal in program text, then moves TXTPTR past it. Called from EVAL and
;; INPUT with TXTPTR on the opening quote.
;; In: TXTPTR = address of the opening quote, carry = set (adds one to skip the quote)
;; Out: FACMO/FACMO+1 = pointer to a temporary descriptor (through STRLIT), TXTPTR past the closing quote or at the
;; end of the line
STRTXT:
    LDA TXTPTR
    LDY TXTPTR+1
    ADC #0
    BCC STRTX2
    INY
STRTX2:
    JSR STRLIT

;; Sets TXTPTR to STRNG2, the end of the string just scanned by STRLIT or STRLT2.
;; In: STRNG2
;; Out: TXTPTR = STRNG2, X = its low byte, Y = its high byte
ST2TXT:
    LDX STRNG2
    LDY STRNG2+1
    STX TXTPTR
    STY TXTPTR+1
    RTS
EVAL3:
    CMP #NOTTK
    BNE EVAL4
    LDY #24
    BNE GONPRC

;; The NOT operator (dispatched from OPTAB): converts FAC1 to a signed 16-bit integer, complements both bytes and
;; floats the result back.
;; In: FAC1
;; Out: FAC1 = NOT of the value, VALTYP = 0
NOTOP:
    JSR AYINT
    LDA FACLO
    EOR #$FF
    TAY
    LDA FACMO
    EOR #$FF

;; Converts a signed 16-bit integer to floating point in FAC1 (through STOINT and FLOATS). Also reached through the
;; BASIC jump table.
;; In: A = high byte, Y = low byte
;; Out: FAC1 = value, VALTYP = 0
GIVAYF:
    JSR STOINT
    JMP FLOATS
EVAL4:
    CMP #FNTK
    BNE *+5
    JMP FNDOER
    CMP #ONEFUN
    BCC PARCHK
    JMP ISFUN

;; Evaluates a parenthesised expression: requires '(', evaluates with FRMEVL, then requires ')'.
;; Out: FAC1 or string descriptor pointer, VALTYP, A = character after the ')', TXTPTR advanced past it
PARCHK:
    JSR CHKOPN
    JSR FRMEVL

;; Requires ')' at TXTPTR and steps past it (SYNCHR), else ?SYNTAX ERROR.
;; Out: A = next character (from CHRGET)
CHKCLS:
    LDA #')'
    .byte $2C

;; Requires '(' at TXTPTR and steps past it (SYNCHR), else ?SYNTAX ERROR.
;; Out: A = next character (from CHRGET)
CHKOPN:
    LDA #'('
    .byte $2C

;; Requires ',' at TXTPTR and steps past it (SYNCHR), else ?SYNTAX ERROR.
;; Out: A = next character (from CHRGET)
CHKCOM:
    LDA #','

;; Compares the character at TXTPTR (read from the text bank) with A; if they differ it gives ?SYNTAX ERROR, otherwise
;; it advances with CHRGET.
;; In: A = required character, TXTPTR
;; Out: A = next character, carry = clear for a digit, zero = set at end of statement, Y = 0
SYNCHR:
    LDY #0
    STA SYNTMP
    JSR INDTXT
    CMP SYNTMP
    BNE SNERR
    JMP CHRGET

;; Reports ?SYNTAX ERROR.
SNERR:
    LDX #ERRSN
    JMP ERROR
DOMIN:
    LDY #NEGOFF
GONPRC:
    PLA
    PLA
    JMP NEGPRC

;; EVAL's handler for a name: finds the variable with PTRGET and loads its value. A string variable leaves its
;; descriptor pointer in FACMO; numbers are loaded into FAC1 (integers are floated). The reserved variables TI$, DS$,
;; TI, ST, DS, ER and EL are computed here instead: DS$ by its name alone, the others when PTRGET returned the pointer
;; to ZERO (an undefined name). On exit: FAC1 or FACMO/FACMO+1 = descriptor pointer, VALTYP.
IS_VARIABLE:
    JSR PTRGET

;; The return point of IS_VARIABLE's PTRGET call; NOTFNS recognises EVAL as its caller by the return address on the
;; stack (NOTFNS_EVAL_RETURN = ISVRET-1). Saves the value pointer in FACMO and, for strings, builds TI$ (six digits
;; HHMMSS from the jiffy clock via FOUTIM and TIMSTR) when the name is TI$ and the pointer is ZERO.
;; In: A/Y = pointer from PTRGET, VARNAM, VALTYP
ISVRET:
    STA FACMO
    STY FACMO+1
    LDX VARNAM
    LDY VARNAM+1
    LDA VALTYP
    BEQ IS_NUMERIC
    LDA #0
    STA FACOV
    CPX #'T'
    BNE ISVDS
    CPY #$C9
    BNE STRRTS_1
    LDA FACMO
    CMP #<ZERO
    BNE STRRTS_1
    LDA FACMO+1
    CMP #>ZERO
    BNE STRRTS_1
    JSR GETTIM
    STY TENEXP
    DEY
    STY FBUFPT
    LDY #6
    STY DECCNT
    LDY #FDCEND-FOUTBL
    JSR FOUTIM
    JMP TIMSTR
STRRTS_1:
    RTS

;; String-variable path for DS$: makes sure a disk status string exists (CHKDS), then copies it from bank 1 into a new
;; temporary string, measuring its length up to the terminating zero byte rather than trusting the descriptor.
;; Out: FACMO/FACMO+1 = pointer to the temporary descriptor (PUTNEW)
ISVDS:
    CPX #'D'
    BNE STRRTS_1
    CPY #$D3
    BNE STRRTS_1
    JSR CHKDS
    LDY #$FF
ISVDS_COUNT_LEN:
    INY
    LDA #DSDESC+1
    JSR INDSUB_RAM1
    CMP #0
    BNE ISVDS_COUNT_LEN
    TYA
    JSR STRINI
    TAY
    BEQ ISVDS_PUSH_TEMP
ISVDS_COPY_CHAR:
    DEY
    LDA #DSDESC+1
    JSR INDSUB_RAM1
    STA (FRESPC),Y
    TYA
    BNE ISVDS_COPY_CHAR
    JSR MVDONE
ISVDS_PUSH_TEMP:
    JMP PUTNEW

;; Makes sure the disk status string DS$ is present: if its length byte DSDESC is zero it jumps to ERRCHL to read the
;; drive's error channel.
;; In: DSDESC
CHKDS:
    LDA DSDESC
    BNE STRRTS
    JMP ERRCHL

;; Numeric-variable path: an integer variable's two bytes (high, low) are read from bank 1 and floated with GIVAYF; a
;; floating one goes on to IS_FLOATING.
;; In: FACMO/FACMO+1 = pointer to the value, INTFLG
IS_NUMERIC:
    BIT INTFLG
    BPL IS_FLOATING
    LDY #0
    JSR INDFMO
    TAX
    INY
    JSR INDFMO
    TAY
    TXA
    JMP GIVAYF

;; Floating-variable path: if the pointer is not ZERO the five bytes are loaded with MOVFRM. Otherwise the name is
;; checked for TI (jiffy clock), ST (I/O status), DS (the number at the start of DS$), ER (last error number) and EL
;; (last error line); any other undefined name reads as 0.
;; In: FACMO/FACMO+1 = value pointer, X/Y = VARNAM
IS_FLOATING:
    LDA FACMO+1
    CMP #>ZERO
    BNE GOMOVF
    LDA FACMO
    CMP #<ZERO
    BNE GOMOVF
    CPX #'T'
    BNE QSTATV
    CPY #'I'
    BNE GOMOVF
    JSR GETTIM
    TYA
    LDX #160
    JMP FLOATB

;; Reads the jiffy clock with the Kernal RDTIM call into the mantissa of FAC1 (FACMOH, FACMO, FACLO), with FACHO = 0.
;; Out: Y = 0
GETTIM:
    JSR _RDTIM
    STX FACMO
    STY FACMOH
    STA FACLO
    LDY #0
    STY FACHO
STRRTS:
    RTS

;; Handles ST: reads the Kernal I/O status and floats it. In -02 this called READST ($FFB7) directly with BASIC's RAM
;; bank 1 configuration in context, so after RS-232 I/O ST was read wrongly and a zero was written to $0A14 of bank 1
;; (release note 3); -04 calls K_READST, which brings in the I/O and system bank first.
QSTATV:
    CPX #'S'
    BNE QDSAV
    CPY #'T'
    BNE GOMOVF
.if REVISION = 2
    JSR _READST
.else
    JSR K_READST
.endif
    JMP FLOAT
QDSAV:
    CPX #'D'
    BNE QERLIN
    CPY #'S'
    BNE GOMOVF
    JSR CHKDS
    LDY #0
    LDA #DSDESC+1
    JSR INDSUB_RAM1
    AND #$0F
    ASL
    STA GARBFL
    ASL
    ASL
    ADC GARBFL
    STA GARBFL
    INY
    LDA #DSDESC+1
    JSR INDSUB_RAM1
    AND #$0F
    ADC GARBFL
    JMP FLOAT
QERLIN:
    CPX #'E'
    BNE GOMOVF
    CPY #'R'
    BEQ QNUMER
    CPY #'L'
    BNE GOMOVF
    STA SW_ROM_RAM0
    LDA ERRLIN+1
    LDY ERRLIN
    JMP NOSFLT
QNUMER:
    STA SW_ROM_RAM0
    LDA ERRNUM
    JMP FLOAT
GOMOVF:
    LDA FACMO
    LDY FACMO+1

;; Loads FAC1 from a five-byte packed float in RAM bank 1 (exponent, sign/mantissa bytes), unpacking the sign into
;; FACSGN and clearing FACOV. Reached through the BASIC jump table (JMOVFRM).
;; In: A = address low, Y = address high
;; Out: FAC1 = value, INDEX1 = address
MOVFRM:
    STA INDEX1
    STY INDEX1+1
    LDY #0
    JSR INDIN1_RAM1
    STA FACEXP
    STY FACOV
    INY
    JSR INDIN1_RAM1
    STA FACSGN
    ORA #$80
    STA FACHO
    INY
    JSR INDIN1_RAM1
    STA FACMOH
    INY
    JSR INDIN1_RAM1
    STA FACMO
    INY
    JSR INDIN1_RAM1
    STA FACLO
    RTS

;; Reads a variable name at TXTPTR and finds it, creating it when needed. Only the first two characters count; '$'
;; marks a string (second name byte gets bit 7) and '%' an integer (both bytes get bit 7). A name followed by '(' goes
;; to IS_ARRAY; otherwise the scalar table from VARTAB to ARYTAB in bank 1 is searched in seven-byte steps and a new
;; entry is made by VAROK if necessary. On entry: TXTPTR at the first character of the name.
;; Out: A = low, Y = high of VARPNT (pointer to the value, two bytes past the name), VARNAM, VALTYP = $FF string or 0
;; numeric, INTFLG = $80 integer or 0, TXTPTR after the name; an undefined name looked up by EVAL or POINTER returns
;; A/Y = ZERO without creating anything
PTRGET:
    LDX #0
    JSR CHRGOT

;; PTRGET entry with a caller-supplied DIMFLG; DIM passes the first letter of the name, whose bit 6 tells the array
;; code that it is dimensioning.
;; In: A = first character of the name (current character), X = DIMFLG value
PTRGT1:
    STX DIMFLG

;; PTRGET entry that keeps the current DIMFLG; used by FN definitions with SUBFLG set to forbid array and integer
;; names.
;; In: A = first character of the name (current character), SUBFLG
PTRGT2:
    STA VARNAM
    JSR CHRGOT
    JSR ISLETC
    BCS PTRGT3
INTERR:
    JMP SNERR
PTRGT3:
    LDX #0
    STX VALTYP
    STX INTFLG
    JSR CHRGET
    BCC ISSEC
    JSR ISLETC
    BCC NOSEC
ISSEC:
    TAX
EATEM:
    JSR CHRGET
    BCC EATEM
    JSR ISLETC
    BCS EATEM
NOSEC:
    CMP #'$'
    BNE NOTSTR
    LDA #$FF
    STA VALTYP
    BNE TURNON
NOTSTR:
    CMP #'%'
    BNE STRNAM
    LDA SUBFLG
    BNE INTERR
    LDA #$80
    STA INTFLG
    ORA VARNAM
    STA VARNAM
TURNON:
    TXA
    ORA #$80
    TAX
    JSR CHRGET
STRNAM:
    STX VARNAM+1
    SEC
    ORA SUBFLG
    SBC #'('
    BNE STRNAM_FIND_SCALAR
    JMP IS_ARRAY
STRNAM_FIND_SCALAR:
    LDY #0
    STY SUBFLG
    LDA VARTAB
    LDX VARTAB+1
STXFND:
    STX LOWTR+1
LOPFND:
    STA LOWTR
    CPX ARYTAB+1
    BNE LOPFN
    CMP ARYTAB
    BEQ NOTFNS
LOPFN:
    JSR INDLOW_RAM1
    CMP VARNAM
    BNE NOTIT
    INY
    JSR INDLOW_RAM1
    CMP VARNAM+1
    BNE LOPFN_NAME_MISMATCH
    JMP FINPTR
LOPFN_NAME_MISMATCH:
    DEY
NOTIT:
    CLC
    LDA LOWTR
    ADC #7
    BCC LOPFND
    INX
    BNE STXFND

;; Tests whether A is an upper-case letter A-Z.
;; In: A = character
;; Out: carry = set for a letter, clear otherwise
;; Keeps: X, Y
ISLETC:
    CMP #'A'
    BCC ISLETC_DONE
    SBC #$5B
    SEC
    SBC #165
ISLETC_DONE:
    RTS

;; Reached when a scalar is not found. If PTRGET was called from EVAL (IS_VARIABLE) or from the POINTER function, it
;; returns a pointer to ZERO so that reading an undefined variable creates nothing. The caller is identified by
;; comparing only the high byte of the return address on the stack (page $79 for EVAL, page $83 for POINTER).
NOTFNS:
    TSX
    LDA $102,X
    CMP #>POINTER_RET
    BEQ LDZR
    CMP #>NOTFNS_EVAL_RETURN
    BNE NOTEVL

;; Returns the pointer to the shared zero constant ZERO in A (low) and Y (high).
LDZR:
    LDA #<ZERO
    LDY #>ZERO
    RTS
QST001:
    CPY #$C9
    BEQ LDZR
    CPY #$49
    BNE VAROK
    BEQ GOBADV
QST004:
    CPY #$D3
    BEQ GOBADV
    CPY #'S'
    BNE VAROK
    BEQ GOBADV
QST002:
    CPY #'T'
    BNE VAROK
    BEQ GOBADV
QST003:
    CPY #'R'
    BEQ GOBADV
    CPY #'L'
    BNE VAROK
GOBADV:
    JMP SNERR

;; Before a new scalar is created, rejects the reserved names TI, ST, ER, EL, DS and DS$ with ?SYNTAX ERROR; TI$ is
;; let through as the ZERO pointer, which the assignment code recognises.
NOTEVL:
    LDA VARNAM
    LDY VARNAM+1
    CMP #'T'
    BEQ QST001
    CMP #'S'
    BEQ QST002
    CMP #'E'
    BEQ QST003
    CMP #'D'
    BEQ QST004

;; Creates a new scalar: moves the array table up seven bytes in bank 1 with BLTU, advances ARYTAB, adds 7 to the back
;; pointer of every string held in a string array (their descriptors moved), then stores the name and five zero bytes
;; in the gap.
VAROK:
    LDA ARYTAB
    LDY ARYTAB+1
    STA LOWTR
    STY LOWTR+1
    LDA STREND
    LDY STREND+1
    STA HIGHTR
    STY HIGHTR+1
    CLC
    ADC #7
    BCC NOTEVE
    INY
NOTEVE:
    STA HIGHDS
    STY HIGHDS+1
    JSR BLTU
    LDA HIGHDS
    LDY HIGHDS+1
    INY
    STA ARYTAB
    STY ARYTAB+1
    STA ARYPNT
    STY ARYPNT+1
ARYVA2:
    LDA ARYPNT
    LDX ARYPNT+1
ARYVA3:
    CPX STREND+1
    BNE ARYVGO
    CMP STREND
    BNE ARYVGO
    BEQ ARYDON
ARYVGO:
    STA INDEX1
    STX INDEX1+1
    LDY #0
    JSR INDIN1_RAM1
    TAX
    INY
    JSR INDIN1_RAM1
    PHP
    INY
    JSR INDIN1_RAM1
    ADC ARYPNT
    STA ARYPNT
    INY
    JSR INDIN1_RAM1
    ADC ARYPNT+1
    STA ARYPNT+1
    PLP
    BPL ARYVA2
    TXA
    BMI ARYVA2
    INY
    JSR INDIN1_RAM1
    LDY #0
    ASL
    ADC #5
    ADC INDEX1
    STA INDEX1
    BCC ARYGET
    INC INDEX1+1
ARYGET:
    LDX INDEX1+1
    CPX ARYPNT+1
    BNE GOGO
    CMP ARYPNT
    BEQ ARYVA3
GOGO:
    LDY #0
    JSR INDIN1_RAM1
    BEQ DVARTS
    STA SYNTMP
    INY
    JSR INDIN1_RAM1
    CLC
    ADC SYNTMP
    STA HIGHTR
    INY
    JSR INDIN1_RAM1
    ADC #0
    STA HIGHTR+1
    LDY #0
    JSR INDHTR_RAM1
    ADC #7
    STA (HIGHTR),Y
    INY
    JSR INDHTR_RAM1
    ADC #0
    STA (HIGHTR),Y
DVARTS:
    LDA #STRSIZ
    CLC
    ADC INDEX1
    STA INDEX1
    BCC ARYGET
    INC INDEX1+1
    BNE ARYGET
ARYDON:
    LDY #0
    LDA VARNAM
    STA SW_ROM_RAM1
    STA (LOWTR),Y
    INY
    LDA VARNAM+1
    STA (LOWTR),Y
    LDA #0
ARYDON_ZERO_VALUE:
    INY
    STA (LOWTR),Y
    CPY #6
    BNE ARYDON_ZERO_VALUE

;; Sets VARPNT to the value of the variable entry at LOWTR (two bytes past the name).
;; In: LOWTR
;; Out: VARPNT, A = low, Y = high
FINPTR:
    LDA LOWTR
    CLC
    ADC #2
    LDY LOWTR+1
    BCC FINPTR_SET_VARPNT
    INY
FINPTR_SET_VARPNT:
    STA VARPNT
    STY VARPNT+1
    RTS

;; Block transfer upward in RAM bank 1: after checking room with REASON and setting STREND to A/Y, moves the bytes
;; from LOWTR up to HIGHTR-1 so that they end just below HIGHDS, copying from the top down.
;; In: LOWTR = start, HIGHTR = end + 1 of the block, HIGHDS = new end + 1, A/Y = new top of storage for REASON
;; Out: HIGHDS = new start - 256 (callers add one page back), STREND = A/Y
BLTU:
    JSR REASON
    STA STREND
    STY STREND+1
    SEC
    LDA HIGHTR
    SBC LOWTR
    STA INDEX
    TAY
    LDA HIGHTR+1
    SBC LOWTR+1
    TAX
    INX
    TYA
    BEQ DECBLT
    LDA HIGHTR
    SEC
    SBC INDEX
    STA HIGHTR
    BCS BLTU_ADJUST_DEST
    DEC HIGHTR+1
    SEC
BLTU_ADJUST_DEST:
    LDA HIGHDS
    SBC INDEX
    STA HIGHDS
    BCS MOREN1
    DEC HIGHDS+1
    BCC MOREN1
BLTLP:
    JSR INDHTR_RAM1
    STA (HIGHDS),Y
MOREN1:
    DEY
    BNE BLTLP
    JSR INDHTR_RAM1
    STA (HIGHDS),Y
DECBLT:
    DEC HIGHTR+1
    DEC HIGHDS+1
    DEX
    BNE MOREN1
    RTS

;; Finds or creates an array element. Each subscript is evaluated with INTIDX and kept on the stack, the closing ')'
;; is checked, and the array table from ARYTAB to STREND in bank 1 is searched by name. A found array goes to GETDEF
;; (?REDIM'D ARRAY ERROR when dimensioning it again, ?BAD SUBSCRIPT ERROR when the number of subscripts differs); a
;; missing one is built at NOTFDD. On entry: VARNAM, VALTYP, INTFLG, DIMFLG from PTRGET, TXTPTR after the '('. On
;; exit: VARPNT and A/Y = address of the element, except under DIM.
IS_ARRAY:
    LDA DIMFLG
    ORA INTFLG
    PHA
    LDA VALTYP
    PHA
    LDY #0
INDLOP:
    TYA
    PHA
    LDA VARNAM+1
    PHA
    LDA VARNAM
    PHA
    JSR INTIDX
    PLA
    STA VARNAM
    PLA
    STA VARNAM+1
    PLA
    TAY
    TSX
    LDA 258,X
    PHA
    LDA 257,X
    PHA
    LDA INDICE
    STA 258,X
    LDA INDICE+1
    STA 257,X
    INY
    STY COUNT
    JSR CHRGOT
    LDY COUNT
    CMP #','
    BEQ INDLOP
    JSR CHKCLS
    PLA
    STA VALTYP
    PLA
    STA INTFLG
    AND #$7F
    STA DIMFLG
    LDX ARYTAB
    LDA ARYTAB+1
LOPFDA:
    STX LOWTR
    STA LOWTR+1
    CMP STREND+1
    BNE LOPFDV
    CPX STREND
    BEQ NOTFDD
LOPFDV:
    LDY #0
    JSR INDLOW_RAM1
    INY
    CMP VARNAM
    BNE NMARY1
    JSR INDLOW_RAM1
    CMP VARNAM+1
    BEQ GOTARY
NMARY1:
    INY
    JSR INDLOW_RAM1
    CLC
    ADC LOWTR
    TAX
    INY
    JSR INDLOW_RAM1
    ADC LOWTR+1
    BCC LOPFDA

;; Reports ?BAD SUBSCRIPT ERROR.
BSERR:
    LDX #ERRBS
    .byte $2C

;; Reports ?ILLEGAL QUANTITY ERROR; used throughout BASIC.
FCERR:
    LDX #ERRFC
ERRGO3:
    JMP ERROR
GOTARY:
    LDX #ERRDD
    LDA DIMFLG
    BNE ERRGO3
    JSR FMAPTR
    LDY #4
    JSR INDLOW_RAM1
    STA SYNTMP
    LDA COUNT
    CMP SYNTMP
    BNE BSERR
    JMP GETDEF

;; Builds a new array at the end of the array table: name, total length, number of dimensions, and for each dimension
;; its size (the DIM bound plus one, or 11 by default) stored high byte first, then clears the elements (5 bytes each
;; for float, 2 for integer, 3 for string). Under DIM it returns; otherwise the element is located as for a found
;; array. Too large a size gives ?OUT OF MEMORY ERROR.
NOTFDD:
    JSR FMAPTR
    JSR REASON
    LDY #0
    STY CURTOL+1
    LDX #5
    LDA VARNAM
    STA SW_ROM_RAM1
    STA (LOWTR),Y
    BPL NOTFLT
    DEX
NOTFLT:
    INY
    LDA VARNAM+1
    STA (LOWTR),Y
    BPL STOMLT
    DEX
    DEX
STOMLT:
    STX CURTOL
    LDA COUNT
    INY
    INY
    INY
    STA (LOWTR),Y
LOPPTA:
    LDX #11
    LDA #0
    BIT DIMFLG
    BVC NOTDIM
    PLA
    CLC
    ADC #1
    TAX
    PLA
    ADC #0
NOTDIM:
    INY
    STA (LOWTR),Y
    INY
    TXA
    STA (LOWTR),Y
    JSR UMULT
    STX CURTOL
    STA CURTOL+1
    LDY INDEX
    DEC COUNT
    BNE LOPPTA
    ADC ARYPNT+1
    BCS OMERR1
    STA ARYPNT+1
    TAY
    TXA
    ADC ARYPNT
    BCC GREASE
    INY
    BEQ OMERR1
GREASE:
    JSR REASON
    STA STREND
    STY STREND+1
    LDA #0
    INC CURTOL+1
    LDY CURTOL
    BEQ DECCUR
ZERITA:
    DEY
    STA (ARYPNT),Y
    BNE ZERITA
DECCUR:
    DEC ARYPNT+1
    DEC CURTOL+1
    BNE ZERITA
    INC ARYPNT+1
    SEC
    LDA STREND
    SBC LOWTR
    LDY #2
    STA (LOWTR),Y
    LDA STREND+1
    INY
    SBC LOWTR+1
    STA (LOWTR),Y
    LDA DIMFLG
    BNE DIMRTS
    INY

;; Computes the address of an element: each subscript on the stack is checked against its dimension (?BAD SUBSCRIPT
;; ERROR if too large) and folded into a row-major index with UMULT, which is then multiplied by the element size and
;; added to ARYPNT.
;; In: LOWTR = array header, Y = offset of the dimension count, ARYPNT = first element, subscripts on the stack
;; Out: VARPNT and A = low, Y = high of the element address
GETDEF:
    JSR INDLOW_RAM1
    STA COUNT
    LDA #0
    STA CURTOL
INLPNM:
    STA CURTOL+1
    INY
    PLA
    TAX
    STA INDICE
    JSR INDLOW_RAM1
    STA SYNTMP
    PLA
    STA INDICE+1
    CMP SYNTMP
    BCC INLPN2
    BNE BSERR7
    INY
    JSR INDLOW_RAM1
    STA SYNTMP
    CPX SYNTMP
    BCC INLPN1
BSERR7:
    JMP BSERR
OMERR1:
    JMP OMERR
INLPN2:
    INY
INLPN1:
    LDA CURTOL+1
    ORA CURTOL
    CLC
    BEQ ADDIND
    JSR UMULT
    TXA
    ADC INDICE
    TAX
    TYA
    LDY INDEX1
ADDIND:
    ADC INDICE+1
    STX CURTOL
    DEC COUNT
    BNE INLPNM
    STA CURTOL+1
    LDX #5
    LDA VARNAM
    BPL NOTFL1
    DEX
NOTFL1:
    LDA VARNAM+1
    BPL NOTFL1_SET_ELEM_SIZE
    DEX
    DEX
NOTFL1_SET_ELEM_SIZE:
    STX ADDEND
    LDA #0
    JSR UMULTD
    TXA
    ADC ARYPNT
    STA VARPNT
    TYA
    ADC ARYPNT+1
    STA VARPNT+1
    TAY
    LDA VARPNT
DIMRTS:
    RTS

;; Unsigned 16-bit multiply for array sizes: CURTOL times the dimension size stored in the array header at (LOWTR),Y
;; (low byte) and Y-1 (high byte). Overflow gives ?OUT OF MEMORY ERROR.
;; In: Y = header offset of the size's low byte, CURTOL
;; Out: X = product low, A = Y = product high, INDEX = Y on entry, CURTOL = 0
UMULT:
    STY INDEX
    JSR INDLOW_RAM1
    STA ADDEND
    DEY
    JSR INDLOW_RAM1

;; Second entry of UMULT with the multiplier already in place.
;; In: A = multiplier high byte, ADDEND = multiplier low byte, CURTOL = multiplicand
;; Out: X = product low, A = Y = product high
UMULTD:
    STA ADDEND+1
    LDA #16
    STA DECCNT
    LDX #0
    LDY #0
UMULTC:
    TXA
    ASL
    TAX
    TYA
    ROL
    TAY
    BCS OMERR1
    ASL CURTOL
    ROL CURTOL+1
    BCC UMLCNT
    CLC
    TXA
    ADC ADDEND
    TAX
    TYA
    ADC ADDEND+1
    TAY
    BCS OMERR1
UMLCNT:
    DEC DECCNT
    BNE UMULTC
    RTS

;; Sets ARYPNT to the first element of the array at LOWTR: LOWTR + 5 + 2 * COUNT (number of dimensions).
;; In: LOWTR, COUNT
;; Out: ARYPNT, A = low, Y = high
FMAPTR:
    LDA COUNT
    ASL
    ADC #5
    ADC LOWTR
    LDY LOWTR+1
    BCC FMAPTR_SET_ARYPNT
    INY
FMAPTR_SET_ARYPNT:
    STA ARYPNT
    STY ARYPNT+1
    RTS
.if REVISION = 4

;; -04 patch for CHAR on the 80-column screen: brings the I/O block in before the Kernal PLOT call. -02 called
;; K_JPLOT, which only switched to the RAM 0 configuration, so the VDC cursor writes landed in RAM at $D600-$D601 of
;; bank 0 (release note 4).
;; In: X = row, Y = column, carry = clear
CHAR_PATCH:
    JSR PUT_IO_IN_MAP
    JMP _JPLOT

;; -04 patch for CHAR: prints a character through the Editor's PRINT routine with the I/O block in context. -02 called
;; _PRINT directly for the reverse-on and reverse-off codes (release note 4).
;; In: A = character
K_PRINT:
    JSR PUT_IO_IN_MAP
    JMP _PRINT

;; -04 patch for RENUMBER: runs pass 2 (P2CODE, the trial run that checks for room) and then re-reads the current text
;; character with CHRGOT, so the comma test that follows sees the program text. In -02 A was left holding whatever
;; P2CODE last loaded, which the release notes describe only as a flawed pass 2 (note 5).
;; Out: A = current character (CHRGOT)
P2CODE_PATCH:
    JSR P2CODE
    JMP CHRGOT

;; -04 patch for DELETE's move-down loop: advances the destination pointer INDEX2 and compares it with the new
;; TEXT_TOP. -02 copied whole pages until the destination page passed TEXT_TOP's, overrunning the end of text and
;; possibly reaching the MMU registers near the top of memory (release note 6).
;; In: INDEX2 = destination
;; Out: carry = set when the move is done, clear to continue
DELETE_PATCH:
    INC INDEX2
    BNE DELETE_PATCH_CHECK_TOP
    INC INDEX2+1
DELETE_PATCH_CHECK_TOP:
    SEC
    LDA INDEX2
    SBC TEXT_TOP
    LDA INDEX2+1
    SBC TEXT_TOP+1
    RTS

;; -04 patch for PLAY: fetches the SID frequency for note X. On NTSC it returns the SCALEH byte (the caller has
;; already stored the SCALEL byte in PITCH); on PAL (bit 7 of the Kernal's PAL_NTSC flag) it stores the low byte from
;; SCALELP in PITCH and returns the high byte from SCALEHP. -02 used the NTSC table only, with less exact values
;; (release note 7).
;; In: X = note number 0-11
;; Out: A = frequency high byte, PITCH = low byte
PLAY_PAL:
    BIT _PAL_NTSC
    BMI PLAY_PAL_USE_PAL_TABLE
    LDA SCALEH,X
    RTS
PLAY_PAL_USE_PAL_TABLE:
    LDA SCALELP,X
    STA PITCH
    LDA SCALEHP,X
    RTS

;; Low bytes of the PAL SID frequencies of the twelve notes C to B of PLAY's top octave (-04 only).
SCALELP:
    .byte $9C,$BF,$22,$C8,$B4,$EB
    .byte $71,$4C,$7F,$12,$08,$68

;; High bytes of the PAL SID frequencies of the twelve notes C to B of PLAY's top octave (-04 only).
SCALEHP:
    .byte $45,$49,$4E,$52,$57,$5C
    .byte $62,$68,$6E,$75,$7C,$83

;; -04 patch for the error handler when TRAP takes an error: disables further traps (TRAPNO+1 = $FF) and discards
;; pending string temporaries by resetting TEMPPT to TEMPST. -02 only stored TRAPNO+1, so temporaries could pile up
;; over trapped errors (release note 8).
;; In: X = $FF
;; Out: X = TEMPST
ERROR_PATCH:
    STX TRAPNO+1
    LDX #TEMPST
    STX TEMPPT
    RTS
.endif
    .res $7FC0-*,$FF
.if REVISION = 4
    .byte "(C)1986 COMMODORE ELECTRONICS, LTD. ALL RIGHTS RESERVED."
.endif
    .res $7FFC-*,$FF
.if REVISION = 2
    .byte $FF,$FF,$00,$4C
.else
    .byte $EF,$8D,$01,$61
.endif
