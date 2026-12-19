; COMMODORE 128 BASIC 7.0: THE STATEMENTS ($50E2-$61A7)

; LIST to KEY: the statements BASIC 7.0 shares with the 64's BASIC, and the 128's own (RENUMBER, DELETE, TRAP,
; RESUME, DO and LOOP, KEY, HELP, AUTO...).

;; The LIST statement: LIST [first][-[last]]. RANGE parses the line range, then each line from the first one up to the
;; last requested line number is printed with P1LINE, each preceded by a carriage return and a STOP-key check. Ends
;; with a final carriage return.
;; In: A = character after LIST, zero = set if nothing follows
LIST:
    JSR RANGE
LIST_LINE_LOOP:
    LDY #1
    JSR INDLOW
    BNE LIST_CHECK_LAST
    DEY
    JSR INDLOW
    BEQ GORDY2
LIST_CHECK_LAST:
    JSR IS_STOP_KEY_DOWN
    JSR CRDO
    LDY #2
    JSR INDLOW
    TAX
    INY
    JSR INDLOW
    CMP LINNUM+1
    BNE LIST_PAST_RANGE
    CPX LINNUM
    BEQ LIST_PRINT_LINE
LIST_PAST_RANGE:
    BCS GORDY2
LIST_PRINT_LINE:
    JSR P1LINE
    LDY #0
    JSR INDLOW
    TAX
    INY
    JSR INDLOW
    STX LOWTR
    STA LOWTR+1
    JMP LIST_LINE_LOOP

;; Common exit of LIST and P1LINE: prints a carriage return and returns. P1LINE also bails out here if its line index
;; wraps past 255 bytes (mangled program text).
GORDY2:
    JMP CRDO

;; Prints one program line: its number, a space, then the line's text with tokens expanded to keywords. A quote flag
;; (DORES) keeps tokens inside quoted strings from being expanded. Each byte goes through the IQPLOP vector (normally
;; NQPLOP), and when HELPER bit 7 is set (HELP) HELPSB is called before every byte so the faulty part is highlighted.
;; Called by LIST and HELP.
;; In: X = line number low byte, A = line number high byte, LOWTR = address of the line's link bytes
P1LINE:
    LDY #3
    STY LSTPNT
    STY DORES
    JSR LINPRT
    LDA #' '
P1L010:
    LDY LSTPNT
    AND #$7F

;; P1LINE's loop: prints the character in A as it is, toggles the quote flag on a quote, then fetches the next byte of
;; the line.
;; In: A = character, Y = its offset in the line (the next byte is read from Y + 1)
P1L015:
    JSR OUTDO
    CMP #'"'
    BNE P1L019
    LDA DORES
    EOR #$FF
    STA DORES
P1L019:
    INY
    BEQ GORDY2
    BIT HELPER
    BPL P1L020
    JSR HELPSB
P1L020:
    JSR INDLOW
    BEQ P1LRTS
    JMP (IQPLOP)

;; Default target of the IQPLOP vector: prints one byte of a line being listed. Plain characters, pi and anything
;; inside quotes are printed as they are; a token is looked up in the keyword list RESLST (escape tokens in
;; ESC_CMD_LST or ESC_FN_LST) and its keyword text is printed.
;; In: A = text byte, negative = bit 7 of that byte, Y = offset of the byte in the line
NQPLOP:
    BPL P1L015
    CMP #PI
    BEQ P1L015
    BIT DORES
    BMI P1L015
    CMP #ESC_CMD_TK
    BEQ PRINT_ESC_CMD
    CMP #ESC_FN_TK
    BEQ PRINT_ESC_FN
    TAX
    STY LSTPNT
    LDA #>RESLST
    LDY #<RESLST
P1L026:
    STA INDEX1+1
    STY INDEX1
    LDY #0
P1L030:
    DEX
    BPL P1L070
P1L040:
    LDA (INDEX1),Y
    PHA
    INC INDEX1
    BNE P1L050
    INC INDEX1+1
P1L050:
    PLA
    BPL P1L040
    BMI P1L030
P1L060:
    INY
P1L070:
    LDA (INDEX1),Y
    BMI P1L010
    JSR OUTDO
    BNE P1L060
P1LRTS:
    RTS

;; Lists a two-byte escape command token: if the second byte is one of BASIC's own escape commands, its keyword is
;; printed from ESC_CMD_LST, otherwise the token is offered to the IESCPR vector.
PRINT_ESC_CMD:
    TAX
    INY
    JSR INDLOW
    BEQ P1L015
    STY LSTPNT
    CMP #LOWEST_ESC_CMD_TK
    BCC PRINT_FOREIGN_ESC
    CMP #HIGHEST_ESC_CMD_TK+1
    BCS PRINT_FOREIGN_ESC
    ADC #$80-LOWEST_ESC_CMD_TK
    TAX
    LDY #<ESC_CMD_LST
    LDA #>ESC_CMD_LST
    BNE P1L026

;; Lists a two-byte escape function token the same way, using ESC_FN_LST.
PRINT_ESC_FN:
    TAX
    INY
    JSR INDLOW
    BEQ P1L015
    STY LSTPNT
    CMP #LOWEST_ESC_FN_TK
    BCC PRINT_FOREIGN_ESC
    CMP #HIGHEST_ESC_FN_TK+1
    BCS PRINT_FOREIGN_ESC
    ADC #$80-LOWEST_ESC_FN_TK
    TAX
    LDY #<ESC_FN_LST
    LDA #>ESC_FN_LST
    BNE P1L026

;; An escape token BASIC does not know: jumps through the IESCPR vector with carry set so that an extension can claim
;; it.
;; Out: carry = set (unclaimed), X = 0 for an escape command or $FF for an escape function, A = the token's second
;; byte
PRINT_FOREIGN_ESC:
    CPX #ESC_CMD_TK
    BNE PRINT_FOREIGN_ESC_FN
    LDX #0
    .byte $2C
PRINT_FOREIGN_ESC_FN:
    LDX #$FF
    SEC
    JMP (IESCPR)

;; Default target of the IESCPR vector. With carry still set nobody claimed the escape token, so the second byte is
;; simply printed as a character. With carry clear, a wedge has set INDEX1 to the keyword text it wants printed (last
;; character with bit 7 set, in RAM bank 0) and that text is printed.
;; In: carry = set if unclaimed, A = token's second byte, INDEX1 = keyword text when carry is clear
NESCPR:
    BCS NESCPR_UNCLAIMED
    LDY #0
    BEQ P1L070
NESCPR_UNCLAIMED:
    JMP P1L015

;; The NEW statement. Anything following NEW makes it return without doing anything (the interpreter then reports the
;; syntax error); otherwise it falls into SCRTCH.
;; In: zero = set if NEW is followed by end of statement
NEW:
    BEQ SCRTCH
    RTS

;; Erases the program: zeroes the first link, turns TRACE off, sets TEXT_TOP just past the empty link and falls into
;; RUNC to clear variables. Also used by the cold start (INIT_STORAGE).
SCRTCH:
    LDA #0
    TAY
    STA (TXTTAB),Y
    INY
    STA (TXTTAB),Y
    STA TRCFLG
    LDA TXTTAB
    CLC
    ADC #2
    STA TEXT_TOP
    LDA TXTTAB+1
    ADC #0
    STA TEXT_TOP+1

;; Points TXTPTR at the start of the program (via STXTPT) and falls into CLEAR with A = 0, so that all variables, the
;; stacks and the DATA pointer are reset. Used by RUN and after loading a program.
RUNC:
    JSR STXTPT
    LDA #0

;; The CLR statement. If anything follows CLR it returns at once (the interpreter reports the syntax error); otherwise
;; it falls into CLEARC.
;; In: zero = set if CLR is followed by end of statement
;; Also: CLR (M128)
CLEAR:
    BNE STKRTS

;; Clears all program state without touching the text: closes all files, forgets DS$, turns TRAP off, resets the error
;; status (ERRNUM, ERRLIN), empties string space (FRETOP = MAX_MEM_1) and the runtime stack (TOS = STKBOT), discards
;; all variables and arrays (ARYTAB = STREND = VARTAB), restores the PRINT USING characters from PUDEFS, then resets
;; the DATA pointer and the stack (FLOAD, STKINI). Called by RUN with a line number.
CLEARC:
    JSR K_CLALL
    LDY #0
    STY DSDESC
    DEY
    STY TRAPNO+1
    STY ERRLIN
    STY ERRLIN+1
    STY ERRNUM
    LDA MAX_MEM_1
    LDY MAX_MEM_1+1
    STA FRETOP
    STY FRETOP+1
    LDA #<STKBOT
    LDY #>STKBOT
    STA TOS
    STY TOS+1
    LDA VARTAB
    LDY VARTAB+1
    STA ARYTAB
    STY ARYTAB+1
    STA STREND
    STY STREND+1
    LDX #PUMONY-PUCHRS
CLEARC_PUDEF_LOOP:
    LDA PUDEFS,X
    STA PUCHRS,X
    DEX
    BPL CLEARC_PUDEF_LOOP

;; Resets the DATA pointer to the start of the program and falls into STKINI. Reached by CLEARC and by a jump from the
;; LOAD code.
FLOAD:
    JSR RESTORE_1

;; Resets the 6502 stack to $01FA, keeping only the caller's return address, empties the string temporary stack, and
;; clears OLDTXT+1 (so CONT is refused), SUBFLG and BITS. Called by CLEARC, the warm start and the error handler.
STKINI:
    LDX #TEMPST
    STX TEMPPT
    PLA
    TAY
    PLA
    LDX #STKEND-257
    TXS
    PHA
    TYA
    PHA
    LDA #0
    STA OLDTXT+1
    STA SUBFLG
    STA BITS
STKRTS:
    RTS

;; The default PRINT USING characters copied into PUCHRS by CLR: fill (space), comma, decimal point and money symbol.
PUDEFS:
    .byte " ,.$"

;; Sets TXTPTR to the byte before the start of the program text (TXTTAB - 1), so that the next CHRGET reads the first
;; link byte.
;; Out: TXTPTR = TXTTAB - 1
STXTPT:
    CLC
    LDA TXTTAB
    ADC #$FF
    STA TXTPTR
    LDA TXTTAB+1
    ADC #$FF
    STA TXTPTR+1
    RTS

;; The RETURN statement. First drops one surplus return address from the 6502 stack (left there by the way statements
;; and collision/trap handlers are entered), then finds the most recent GOSUB entry on the runtime stack (RETURN
;; WITHOUT GOSUB if none), pops it, restores TXTPTR and CURLIN from it and skips the rest of the GOSUB statement via
;; DATA (needed after ON ... GOSUB).
RETURN:
    PLA
    PLA
    LDA #GOSUTK
    JSR SEARCH
    BEQ RET010
    LDX #ERRRG
    JMP ERROR
RET010:
    JSR MOVFND
    LDY #LENGOS
    JSR RLSSTK
    DEY
    LDA (FNDPNT),Y
    STA TXTPTR+1
    DEY
    LDA (FNDPNT),Y
    STA TXTPTR
    DEY
    LDA (FNDPNT),Y
    JSR RETPAT
    LDA (FNDPNT),Y
    STA CURLIN
    JMP DATA

;; The DATA statement; the BEND token is dispatched here as well. Moves TXTPTR to the ':' or end of line that ends the
;; statement, honoring quotes.
DATA:
    JSR DATAN

;; Adds Y to TXTPTR.
;; In: Y = number of bytes to skip
ADDON:
    TYA
    CLC
    ADC TXTPTR
    STA TXTPTR
    BCC REMRTS
    INC TXTPTR+1
REMRTS:
    RTS

;; The REM statement: moves TXTPTR to the end of the line. Also used by IF, ELSE and FIND_BEND to discard the rest of
;; a line.
REM:
    JSR REMN
    BEQ ADDON

;; Finds the end of the current statement: scans from TXTPTR for ':' or a zero byte, ignoring ':' inside quotes.
;; TXTPTR is not changed.
;; Out: Y = offset of the terminator from TXTPTR, A = the terminator, zero = set
DATAN:
    LDX #':'
    .byte $2C

;; Finds the end of the current line (only a zero byte ends it). TXTPTR is not changed.
;; Out: Y = offset of the terminating zero from TXTPTR, A = 0, zero = set
REMN:
    LDX #0
    STX CHARAC
    LDY #0
    STY ENDCHR
EXCHQT:
    LDA ENDCHR
    LDX CHARAC
    STA CHARAC
    STX ENDCHR
REMER:
    JSR INDTXT
    BEQ REMRTS
    CMP ENDCHR
    BEQ REMRTS
    INY
    CMP #'"'
    BNE REMER
    BEQ EXCHQT

;; The IF statement: IF expr THEN ... | IF expr GOTO ... [: ELSE ...]. Evaluates the condition and requires THEN or
;; GOTO after it; a nonzero value goes to IF_TRUE, zero falls into IF_FALSE.
IF:
    JSR FRMEVL
    JSR CHRGOT
    CMP #GOTOTK
    BEQ IF_TEST_RESULT
    LDA #THENTK
    JSR SYNCHR
IF_TEST_RESULT:
    LDA FACEXP
    BNE IF_TRUE

;; The condition was false. If the THEN part starts with BEGIN, the block is skipped with FIND_BEND. Then the rest of
;; the line is scanned statement by statement for ELSE; if one is found its clause is executed through IF_TRUE,
;; otherwise the rest of the line is skipped.
IF_FALSE:
    JSR CHRGOT
    CMP #ESC_CMD_TK
    BNE IF_FALSE_SCAN_ELSE
    INY
    JSR INDTXT
    CMP #BEGINTK
    BNE IF_FALSE_SCAN_ELSE
    JSR FIND_BEND
IF_FALSE_SCAN_ELSE:
    JSR DATA
    LDY #0
    JSR INDTXT
    BEQ REM
    JSR CHRGET
    CMP #ELSETK
    BNE IF_FALSE_SCAN_ELSE
    JSR CHRGET

;; Executes the clause after THEN or ELSE: a line number becomes a GOTO, a BEGIN token pair is skipped, and anything
;; else is executed as a statement (XEQCM3).
IF_TRUE:
    JSR CHRGOT
    BEQ IF_TRUE_EXECUTE
    BCS IF_TRUE_CHECK_BEGIN
    JMP GOTO
IF_TRUE_CHECK_BEGIN:
    CMP #ESC_CMD_TK
    BNE IF_TRUE_EXECUTE
    INY
    JSR INDTXT
    CMP #BEGINTK
    BNE IF_TRUE_EXECUTE
    JSR CHRGET
    JSR CHRGET
IF_TRUE_EXECUTE:
    JSR CHRGOT
    JMP XEQCM3

;; Skips a BEGIN ... BEND block: scans forward for the matching BEND, skipping strings and REM statements and
;; recursing for nested BEGIN blocks. In program mode the scan continues across lines, updating CURLIN; reaching the
;; end of the program, or the end of the line in direct mode, gives BEND NOT FOUND. Called by IF and ELSE.
;; Out: TXTPTR = the BEND token's second byte
FIND_BEND:
    JSR CHRGET
    BNE FIND_BEND_CHECK_QUOTE
FIND_BEND_END_STMT:
    CMP #':'
    BEQ FIND_BEND
FIND_BEND_NEXT_LINE:
    BIT RUNMOD
    BPL FIND_BEND_NOT_FOUND
    LDY #2
    JSR INDTXT
    BEQ FIND_BEND_NOT_FOUND
    INY
    JSR INDTXT
    STA CURLIN
    INY
    JSR INDTXT
    STA CURLIN+1
    TYA
    CLC
    ADC TXTPTR
    STA TXTPTR
    BCC FIND_BEND
    INC TXTPTR+1
    BNE FIND_BEND
FIND_BEND_CHECK_QUOTE:
    CMP #'"'
    BNE FIND_BEND_CHECK_REM
    JSR UN_QUOTE
    BEQ FIND_BEND_END_STMT
    BNE FIND_BEND
FIND_BEND_CHECK_REM:
    CMP #REMTK
    BNE FIND_BEND_CHECK_ESC
    JSR REM
    JMP FIND_BEND_NEXT_LINE
FIND_BEND_CHECK_ESC:
    CMP #ESC_CMD_TK
    BNE FIND_BEND
    JSR CHRGET
    CMP #BENDTK
    BEQ FIND_BEND_FOUND
    CMP #BEGINTK
    BNE FIND_BEND
    JSR FIND_BEND
    JMP FIND_BEND
FIND_BEND_FOUND:
    RTS
FIND_BEND_NOT_FOUND:
    LDX #ERR_NO_BEND
    JMP ERROR

;; Skips a quoted string: advances TXTPTR to the closing quote and reads the character after it with CHRGET. If the
;; line ends first, returns at the zero byte.
;; In: TXTPTR = the opening quote
;; Out: A = next character, zero = set at end of statement or line
UN_QUOTE:
    LDY #0
UN_QUOTE_ADVANCE:
    INC TXTPTR
    BNE UN_QUOTE_TEST_CHAR
    INC TXTPTR+1
UN_QUOTE_TEST_CHAR:
    JSR INDTXT
    BEQ UN_QUOTE_END_OF_LINE
    CMP #'"'
    BNE UN_QUOTE_ADVANCE
    JMP CHRGET
UN_QUOTE_END_OF_LINE:
    RTS

;; The ELSE statement, reached when the THEN part has been executed and ELSE follows on the same line: skips an ELSE
;; BEGIN block with FIND_BEND, then skips the rest of the line.
;; In: A = character after ELSE
ELSE:
    CMP #ESC_CMD_TK
    BNE ELSE_SKIP_LINE
    INY
    JSR INDTXT
    CMP #BEGINTK
    BNE ELSE_SKIP_LINE
    JSR FIND_BEND
ELSE_SKIP_LINE:
    JMP REM

;; The ON statement: ON expr GOTO|GOSUB line[,line...]. Counts down the line number list; the n-th number is reached
;; with TXTPTR before it and the GOTO or GOSUB token is executed (XEQCM2). An index of 0 or one beyond the list falls
;; through to the next statement.
ONGOTO:
    JSR GETBYT
    PHA
    CMP #GOSUTK
    BEQ ONGOTO_COUNT_DOWN
    CMP #GOTOTK
    BEQ ONGOTO_COUNT_DOWN
    JMP SNERR
ONGOTO_COUNT_DOWN:
    DEC FACLO
    BNE ONGOTO_SKIP_NUMBER
    PLA
    JMP XEQCM2
ONGOTO_SKIP_NUMBER:
    JSR CHRGET
    JSR LINGET
    CMP #','
    BEQ ONGOTO_COUNT_DOWN
    PLA
    RTS

;; The LET statement and implied assignment: var = expression. Gets the variable's address into FORPNT, requires '=',
;; evaluates the expression, checks its type against the variable, then stores a number through QINTGR or a string
;; through INPCOM. Also used by FOR to assign the start value.
LET:
    JSR PTRGET
    STA FORPNT
    STY FORPNT+1
    LDA #EQULTK
    JSR SYNCHR
    LDA INTFLG
    PHA
    LDA VALTYP
    PHA
    JSR FRMEVL
    PLA
    ROL
    JSR CHKVAL
    BNE COPSTR
    PLA

;; Stores FAC1 into a numeric variable in bank 1: as a rounded two-byte integer (high byte first) when A has bit 7
;; set, otherwise as a five-byte float. Also used by INPUT/READ and RREG.
;; In: A = the variable's INTFLG (bit 7 set for an integer variable), FAC1 = value, FORPNT = variable's address
QINTGR:
    BPL COPFLT
    JSR ROUND
    JSR AYINT
    LDY #0
    LDA FACMO
    STA SW_ROM_RAM1
    STA (FORPNT),Y
    INY
    LDA FACLO
    STA (FORPNT),Y
    RTS
COPFLT:
    LDX FORPNT
    LDY FORPNT+1
    STA SW_ROM_RAM1
    JMP MOVMF
COPSTR:
    PLA

;; Assigns a string result to the string variable at FORPNT. TI$ is recognized by its address (PTRGET points it at
;; ZERO): its value must be exactly six digits HHMMSS, which are converted to jiffies and given to the Kernal's
;; SETTIM. Any other variable goes through GETSPT/COPY to decide whether the string must be copied. Also used by
;; INPUT/READ and SPRSAV.
;; In: FACMO = address of the string's descriptor, FORPNT = variable's address
INPCOM:
    LDY FORPNT+1
    CPY #>ZERO
    BNE GETSPT
    JSR FREFAC
    CMP #6
    BNE FCERR2
    LDY #0
    STY FACEXP
    STY FACSGN
TIMELP:
    STY FBUFPT
    JSR TIMNUM
    JSR MUL10
    INC FBUFPT
    LDY FBUFPT
    JSR TIMNUM
    JSR MOVAF
    TAX
    BEQ NOML6
    INX
    TXA
    JSR FINML6
NOML6:
    LDY FBUFPT
    INY
    CPY #6
    BNE TIMELP
    JSR MUL10
    JSR QINT
    LDX FACMO
    LDY FACMOH
    LDA FACLO
    JMP _SETTIM

;; Adds one decimal digit of the TI$ string to FAC1; ILLEGAL QUANTITY if the character is not a digit.
;; In: Y = offset in the string, INDEX1 = string data in bank 1
TIMNUM:
    JSR INDIN1_RAM1
    JSR QNUM
    BCC GOTNUM
FCERR2:
    JMP FCERR
GOTNUM:
    SBC #$2F
    JMP FINLOG
DSKX1:
    PLA
    INY
DSKX2:
    CMP FRETOP+1
    BCC DNTCPY
    BNE QVARIA
    DEY
    JSR INDFMO
    CMP FRETOP
    BCC DNTCPY
QVARIA:
    LDY FACLO
    CPY VARTAB+1
    BCC DNTCPY
    BNE COPY
    LDA FACMO
    CMP VARTAB
    BCS COPY
DNTCPY:
    LDA FACMO
    LDY FACMO+1
    JMP COPYC

;; Decides whether an assigned string must be copied into fresh string space: always when it is the current DS$ string
;; (non-empty), never when it lies below FRETOP, and when it is already in string space only if its descriptor belongs
;; to a variable rather than being a temporary.
GETSPT:
    LDY #2
    JSR INDFMO
    CMP DSDESC+2
    BNE DSKX2
    PHA
    DEY
    JSR INDFMO
    CMP DSDESC+1
    BNE DSKX1
    LDA DSDESC
    BEQ DSKX1
    PLA

;; Copies the string whose descriptor FACMO points to into newly allocated string space, frees the temporary, then
;; falls into COPYC with the new descriptor. Also called by the graphics shape code.
;; In: FACMO = address of the source descriptor, FORPNT = variable's descriptor
COPY:
    LDY #0
    JSR INDFMO
    JSR STRINI
    LDA DSCPNT
    LDY DSCPNT+1
    STA STRNG1
    STY STRNG1+1
    JSR MOVINS
    LDA STRNG1
    LDY STRNG1+1
    JSR FRETMS
    LDA #<DSCTMP
    LDY #>DSCTMP

;; Installs a string in a variable: writes the variable's address into the new string's back-link bytes, marks the
;; variable's old string as garbage ($FF and its length), and copies the three-byte descriptor into the variable.
;; In: A = descriptor address low, Y = high, FORPNT = the variable's descriptor (bank 1)
COPYC:
    STA DSCPNT
    STY DSCPNT+1
    STA INDEX
    STY INDEX+1
    JSR FRETMS
    JSR STRADJ
    BCC COPYC_FREE_OLD
    LDY #0
    LDA FORPNT
    STA SW_ROM_RAM1
    STA (INDEX),Y
    INY
    LDA FORPNT+1
    STA (INDEX),Y
COPYC_FREE_OLD:
    LDA FORPNT
    STA INDEX
    LDA FORPNT+1
    STA INDEX+1
    JSR STRADJ
    BCC COPYC_SET_DESCRIPTOR
    DEY
    LDA #$FF
    STA SW_ROM_RAM1
    STA (INDEX),Y
    DEY
    TXA
    STA (INDEX),Y
COPYC_SET_DESCRIPTOR:
    LDY #2
COPYC_DESCRIPTOR_LOOP:
    LDA #DSCPNT
    JSR INDSUB_RAM1
    STA (FORPNT),Y
    DEY
    BPL COPYC_DESCRIPTOR_LOOP
    RTS

;; Finds a string's back-link bytes. If the string described at INDEX is in dynamic string space (FRETOP up to
;; MAX_MEM_1, and not the DS$ string), points INDEX just past its data, where the two link bytes are. Used by COPYC
;; and FRETMP.
;; In: INDEX = address of a descriptor in bank 1
;; Out: carry = set if the string is in string space, then INDEX = address of the link bytes, X = length; carry =
;; clear otherwise
STRADJ:
    LDY #0
    JSR INDIN1_RAM1
    PHA
    BEQ SADJ8
    INY
    JSR INDIN1_RAM1
    TAX
    INY
    JSR INDIN1_RAM1
    CMP MAX_MEM_1+1
    BCC SADJ2
    BNE SADJ8
    CPX MAX_MEM_1
    BCS SADJ8
SADJ2:
    JSR INDIN1_RAM1
    CMP FRETOP+1
    BCC SADJ8
    BNE SADJ3
    CPX FRETOP
    BCC SADJ8
SADJ3:
    CMP DSDESC+2
    BNE SADJ4
    CPX DSDESC+1
    BEQ SADJ8
SADJ4:
    STX INDEX
    STA INDEX+1
    PLA
    TAX
    CLC
    ADC INDEX
    STA INDEX
    BCC SADJ6
    INC INDEX+1
SADJ6:
    SEC
    RTS
SADJ8:
    PLA
    CLC
    RTS

;; The PRINT# statement: performs CMD, then restores the default channels (IODONE).
PRINTN:
    JSR CMD
    JMP IODONE

;; The CMD statement: CMD channel[,list]. Makes the channel the output channel (CHANNL, Kernal CHKOUT) and prints the
;; list with PRINT; with no list only a carriage return is sent.
CMD:
    JSR GETBYT
    BEQ SAVEIT
    LDA #','
    JSR SYNCHR
SAVEIT:
    PHP
    STX CHANNL
    JSR COOUT
    PLP
    JMP PRINT
STRDON:
    JSR STRPRT
NEWCHR:
    JSR CHRGOT

;; The PRINT statement. An empty statement prints a carriage return, USING goes to the PRINT USING code, and otherwise
;; each item is handled by PRINTC.
;; In: A = character after PRINT, zero = set at end of statement
PRINT:
    BEQ CRDO
    CMP #USETK
    BNE PRINTC
    JMP USING

;; Prints the items of a PRINT list: TAB( and SPC(, ',' (to the next 10-column zone), ';', strings, and numbers
;; (converted with FOUT and followed by a cursor-right or space). Ending the statement right after ',' or ';'
;; suppresses the final carriage return.
;; In: A = current character, zero = set at end of statement
PRINTC:
    BEQ PRTRTS
    CMP #TABTK
    BEQ TABER
    CMP #SPCTK
    CLC
    BEQ TABER
    CMP #','
    BEQ COMPRT
    CMP #';'
    BEQ NOTABR
    JSR FRMEVL
    BIT VALTYP
    BMI STRDON
    JSR FOUT
    JSR STRLIT
    JSR STRPRT
    JSR OUTSPC
    BNE NEWCHR

;; End of line input (jumped to from INLIN): terminates the buffer with a zero and, when input came from the keyboard,
;; prints a carriage return.
;; In: X = length of the input
;; Out: X = $FF, Y = $01 (pointer to $01FF, just before BUF)
FININL:
    LDA #0
    STA BUF,X
    LDX #<ZZ5
    LDY #>ZZ5
    LDA CHANNL
    BNE PRTRTS

;; Prints a carriage return, plus a line feed when the current output channel is a logical file of 128 or more.
;; Out: A = nonzero, zero = clear
CRDO:
    LDA #CR
    JSR OUTDO
    BIT CHANNL
    BPL CRFIN
    LDA #LF
    JSR OUTDO

;; Complements A and returns. STRPRT calls it after printing a carriage return, where it changes nothing visible; this
;; looks like a leftover from older BASICs.
CRFIN:
    EOR #$FF
PRTRTS:
    RTS

;; PRINT's comma: reads the cursor column with the Kernal's PLOT and prints enough spaces (cursor-rights on the
;; screen) to reach the next multiple of 10 columns.
COMPRT:
    SEC
    JSR K_JPLOT
    TYA
    SEC
MORCO1:
    SBC #COLUMN_WIDTH
    BCS MORCO1
    EOR #$FF
    ADC #1
    BNE ASPAC

;; PRINT's TAB( and SPC(: reads the argument and the closing ')'. SPC prints that many spaces (cursor-rights on the
;; screen); TAB prints spaces up to that column and does nothing if the cursor is already past it.
;; In: carry = set for TAB, clear for SPC
TABER:
    PHP
    SEC
    JSR K_JPLOT
    STY TRMPOS
    JSR GTBYTC
    CMP #')'
    BNE SNERR4
    PLP
    BCC XSPAC
    TXA
    SBC TRMPOS
    BCC NOTABR
ASPAC:
    TAX
XSPAC:
    INX
XSPAC2:
    DEX
    BNE XSPAC1
NOTABR:
    JSR CHRGET
    JMP PRINTC
SNERR4:
    JMP SNERR
XSPAC1:
    JSR OUTSPC
    BNE XSPAC2

;; Prints a zero-terminated string from memory. Used by LINPRT.
;; In: A = address low, Y = address high
STROUT:
    JSR STRLIT

;; Prints the string described by FAC1 (freeing it if it is a temporary), reading the characters from bank 1.
;; In: FACMO = address of the string's descriptor
STRPRT:
    JSR FREFAC
    TAX
    LDY #0
    INX

;; STRPRT's character loop.
;; In: X = characters left plus one, Y = offset in the string
STRPR2:
    DEX
    BEQ PRTRTS
    JSR INDIN1_RAM1
    JSR OUTDO
    INY
    CMP #CR
    BNE STRPR2
    JSR CRFIN
    JMP STRPR2

;; Prints a space if output goes to a file, or a cursor-right (code 29) on the screen.
OUTSPC:
    LDA CHANNL
    BEQ CRTSKP

;; Prints a space.
REALSP:
    LDA #' '
    .byte $2C
CRTSKP:
    LDA #29
    .byte $2C

;; Prints a question mark.
OUTQST:
    LDA #'?'

;; Prints the character in A on the current output channel (OUTCH reports an I/O error if the Kernal fails).
;; In: A = character
;; Out: zero = set only if A is zero
OUTDO:
    JSR OUTCH
    AND #$FF
    RTS

;; The GET statement, including GETKEY and GET#. Remembers which form is used in Z_P_TEMP_1 for INLOOP; not allowed in
;; direct mode.
;; In: A = character after GET
GET:
    JSR ERRDIR
    STA Z_P_TEMP_1
    CMP #'#'
    BEQ GETN
    CMP #KEYTK
    BNE GETTTY
    JSR CHRGET
    JMP GETTTY
GETN:
    JSR CHRGET
    JSR GETBYT
    LDA #','
    JSR SYNCHR
    STX CHANNL
    JSR COIN

;; Reads characters for GET/GETKEY through the INPUT/READ variable loop with INPFLG = $40, then restores the default
;; channels if GET# was used.
GETTTY:
    LDX #<ZZ2
    LDY #>ZZ3
    LDA #0
    STA BUF+1
    LDA #64
    JSR INPCO1
    LDX CHANNL
    BNE IORELE
    RTS

;; The INPUT# statement: makes the given channel the input channel, performs INPUT without a prompt, then restores the
;; default channels.
INPUTN:
    JSR GETBYT
    LDA #','
    JSR SYNCHR
    STX CHANNL
    JSR COIN
    JSR NOTQTI

;; Restores the default input/output channels (Kernal CLRCHN) and resets CHANNL to 0.
;; Out: X = 0
IODONE:
    LDA CHANNL
IORELE:
    JSR K_CLRCH
    LDX #0
    STX CHANNL
    RTS

;; The INPUT statement: prints an optional quoted prompt (which must be followed by ';') and falls into NOTQTI.
;; In: A = character after INPUT
INPUT:
    CMP #'"'
    BNE NOTQTI
    JSR STRTXT
    LDA #';'
    JSR SYNCHR
    JSR STRPRT

;; The body of INPUT and INPUT#; not allowed in direct mode. Reads a line, prompting with '? ' on the screen. An empty
;; line typed at the keyboard leaves the variables unchanged and ends the statement; on a file an empty line is read
;; again, and a timeout (status bit 1) restores the default channels and ends the statement. Otherwise the variables
;; are filled by INLOOP with INPFLG = 0.
NOTQTI:
    JSR ERRDIR
    LDA #','
    STA BUF-1
GETAGN:
    JSR QINLIN
    LDA CHANNL
    BEQ BUFFUL
    JSR K_READST
    AND #2
    BEQ BUFFUL
    JSR IODONE
    JMP DATA
BUFFUL:
    LDA BUF
    BNE INPCON
    LDA CHANNL
    BNE GETAGN
    JSR DATAN
    JMP ADDON

;; Reads a line into BUF with INLIN, first printing '? ' when input comes from the keyboard.
;; Out: X/Y = pointer to just before BUF (from FININL)
QINLIN:
    LDA CHANNL
    BNE GINLIN
    JSR OUTQST
    JSR REALSP
GINLIN:
    JMP INLIN

;; The READ statement: fills the variables from DATA statements, starting at DATPTR, with INPFLG = $98.
READ:
    LDX DATPTR
    LDY DATPTR+1
    LDA #$98
    .byte $2C
INPCON:
    LDA #0

;; Common entry for GET, INPUT and READ: stores the mode and the data pointer, then fills each variable in the list
;; (INLOOP).
;; In: A = INPFLG (0 INPUT, $40 GET, $98 READ), X/Y = pointer to the data to read
INPCO1:
    STA INPFLG
    STX INPPTR
    STY INPPTR+1

;; Assigns one variable of a GET/INPUT/READ list. When the current data is used up it gets more: GET reads one key
;; (GETKEY waits for a nonzero key), READ moves to the next DATA statement (DATLOP), INPUT prints '??' and reads
;; another line. The item is then parsed as a string or a number and assigned.
INLOOP:
    JSR PTRGET
    STA FORPNT
    STY FORPNT+1
    LDX #1
INLOOP_SWAP_POINTERS:
    LDA TXTPTR,X
    STA VARTXT,X
    LDA INPPTR,X
    STA TXTPTR,X
    DEX
    BPL INLOOP_SWAP_POINTERS
    JSR CHRGOT
    BNE DATBK1
    BIT INPFLG
    BVC QDATA
    LDA Z_P_TEMP_1
    CMP #KEYTK
    BNE INLOP1
INLOOP_GETKEY_WAIT:
    JSR CGETL
    TAX
    BEQ INLOOP_GETKEY_WAIT
    BNE INLOP2
INLOP1:
    JSR CGETL
INLOP2:
    STA BUF
    LDX #<ZZ4
    LDY #>ZZ4
    BNE DATBK
QDATA:
    BPL QDATA1
    JMP DATLOP
QDATA1:
    LDA CHANNL
    BNE GETNTH
    JSR OUTQST
GETNTH:
    JSR QINLIN
DATBK:
    STX TXTPTR
    STY TXTPTR+1

;; Parses one data item at TXTPTR for INLOOP. For a string variable GET takes the single character as it is, a quoted
;; item ends at the closing quote, and an unquoted one ends at ',' or ':'; numbers are converted with FIN.
DATBK1:
    JSR CHRGET
    BIT VALTYP
    BPL NUMINS
    BIT INPFLG
    BVC SETQUT
    INX
    STX TXTPTR
    LDA #0
    STA CHARAC
    BEQ RESETC
SETQUT:
    STA CHARAC
    CMP #'"'
    BEQ NOWGET
    LDA #':'
    STA CHARAC
    LDA #','
RESETC:
    CLC
NOWGET:
    STA ENDCHR
    LDA TXTPTR
    LDY TXTPTR+1
    ADC #0
    BCC NOWGE1
    INY
NOWGE1:
    JSR STRLT2
    JSR ST2TXT
    JSR INPCOM
    JMP STRDN2
NUMINS:
    LDX #0
    JSR FIN
    LDA INTFLG
    JSR QINTGR

;; Checks what follows a data item. Anything but ',' or end gives TYPE MISMATCH for READ (and for GET from the
;; keyboard), FILE DATA for input from a file, and '?REDO FROM START' with a restart of the statement for keyboard
;; INPUT.
STRDN2:
    JSR CHRGOT
    BEQ TRMOK
    CMP #','
    BEQ TRMOK
    LDA INPFLG
    BEQ TRMN01
    BMI TMERR
    LDX CHANNL
    BNE TRMN02
TMERR:
    LDX #ERRTM
    BNE TRMN03
TRMN01:
    LDA CHANNL
    BEQ DOAGIN
TRMN02:
    LDX #ERRBD
TRMN03:
    JMP ERROR

;; Prints '?REDO FROM START' and restarts the INPUT statement from OLDTXT.
DOAGIN:
    JSR K_PRIMM
    .byte "?REDO FROM START",CR,0
    LDA OLDTXT
    LDY OLDTXT+1
    STA TXTPTR
    STY TXTPTR+1
    RTS

;; A data item was accepted: moves on to the next variable, or when the list is done stores the new DATA pointer
;; (READ) or prints '?EXTRA IGNORED' if keyboard input has data left over.
TRMOK:
    LDX #1
TRMOK_SWAP_POINTERS:
    LDA TXTPTR,X
    STA INPPTR,X
    LDA VARTXT,X
    STA TXTPTR,X
    DEX
    BPL TRMOK_SWAP_POINTERS
    JSR CHRGOT
    BEQ TRMOK_ALL_DONE
    JSR CHKCOM
    JMP INLOOP
TRMOK_ALL_DONE:
    LDA INPPTR
    LDY INPPTR+1
    LDX INPFLG
    BPL TRMOK_CHECK_EXTRA
    STA DATPTR
    STY DATPTR+1
    RTS
TRMOK_CHECK_EXTRA:
    LDY #0
    LDA #INPPTR
    JSR INDSUB_RAM0
    BEQ INPRTS
    LDA CHANNL
    BNE INPRTS
    JSR K_PRIMM
    .byte "?EXTRA IGNORED",CR,0
INPRTS:
    RTS

;; Searches forward for the next DATA statement for READ, updating DATLIN with each line passed; OUT OF DATA at the
;; end of the program.
DATLOP:
    JSR DATAN
    INY
    TAX
    BNE NOWLIN
    LDX #ERROD
    INY
    JSR INDTXT
    BEQ NEXT25
    INY
    JSR INDTXT
    STA DATLIN
    INY
    JSR INDTXT
    INY
    STA DATLIN+1
NOWLIN:
    JSR ADDON
    JSR CHRGOT
    TAX
    CPX #DATATK
    BNE DATLOP
    JMP DATBK1

;; The NEXT statement: NEXT [var[,var...]]. Finds the FOR entry for the variable on the runtime stack (the innermost
;; one if no variable is given; NEXT WITHOUT FOR if none), adds the step to the variable and compares the result with
;; the limit. If the loop continues, CURLIN and TXTPTR are reloaded from the entry; if it is finished the entry is
;; removed and the next variable in the list, if any, is handled.
;; In: A = character after NEXT, zero = set if no variable follows
NEXT:
    BNE NEXT10
    LDY #$FF
    BNE NEXT20
NEXT50:
    LDY #LENFOR
    JSR RLSSTK
    JSR CHRGOT
    CMP #','
    BNE NEXT45
    JSR CHRGET
NEXT10:
    JSR PTRGET
    STA FORPNT
NEXT20:
    STY FORPNT+1
    LDA #FORTK
    JSR SEARCH
    BEQ NEXT30
    LDX #ERRNF
NEXT25:
    JMP ERROR
NEXT30:
    JSR MOVFND
    LDA FNDPNT
    CLC
    ADC #3
    LDY FNDPNT+1
    BCC NEXT35
    INY
NEXT35:
    JSR MOVFM
    LDY #8
    LDA (FNDPNT),Y
    STA FACSGN
    LDY #1
    LDA (FNDPNT),Y
    PHA
    TAX
    INY
    LDA (FNDPNT),Y
    PHA
    TAY
    TXA
    JSR FADD
    PLA
    TAY
    PLA
    TAX
    STA SW_ROM_RAM1
    JSR MOVMF
    LDA FNDPNT
    CLC
    ADC #9
    LDY FNDPNT+1
    BCC NEXT40
    INY
NEXT40:
    STA SW_ROM_RAM0
    JSR FCOMP
    LDY #8
    SEC
    SBC (FNDPNT),Y
    BEQ NEXT50
    LDY #17
    LDA (FNDPNT),Y
    STA TXTPTR
    DEY
    LDA (FNDPNT),Y
    STA TXTPTR+1
    DEY
    LDA (FNDPNT),Y
    STA CURLIN+1
    DEY
    LDA (FNDPNT),Y
    STA CURLIN
NEXT45:
    RTS
DIM3:
    JSR CHKCOM

;; The DIM statement: creates each array in the list with PTRGT1.
;; In: A = first character of the list (nonzero, used as the DIM flag)
DIM:
    TAX
    JSR PTRGT1
    JSR CHRGOT
    BNE DIM3
    RTS

;; The SYS statement: SYS address[,a[,x[,y[,s]]]]. Stores the address, the current BANK and any given register values
;; in the Kernal's register save area and calls the code with the Kernal's far JSR, which also saves the registers on
;; return for RREG.
SYS:
    JSR GETWRD
    LDA LINNUM
    STA _PCLO
    LDA LINNUM+1
    STA _PCHI
    LDA CURRENT_BANK
    STA _BANK
    JSR OPTBYT
    BCC SYS_GET_X
    STX _A_REG
SYS_GET_X:
    JSR OPTBYT
    BCC SYS_GET_Y
    STX _X_REG
SYS_GET_Y:
    JSR OPTBYT
    BCC SYS_GET_S
    STX _Y_REG
SYS_GET_S:
    JSR OPTBYT
    BCC SYS_CALL
    STX _S_REG
SYS_CALL:
    JMP _JJSR

;; The TRON statement: turns trace mode on (TRCFLG = $FF).
TRON:
    LDA #$FF
    .byte $2C

;; The TROFF statement: turns trace mode off (TRCFLG = 0).
TROFF:
    LDA #0
    STA TRCFLG
    RTS

;; The RREG statement: RREG [a][,[x][,[y][,s]]]. Copies the A, X, Y and status values saved by the last SYS into
;; numeric variables; a position may be left empty. A string variable gives TYPE MISMATCH.
RREG:
    LDA #0
    STA COUNT
RREG_NEXT_ITEM:
    JSR CHRGOT
    BEQ RREG_DONE
    CMP #','
    BEQ RREG_NEXT_REGISTER
    JSR PTRGET
    STA FORPNT
    STY FORPNT+1
    LDA VALTYP
    BNE RREG_TYPE_ERROR
    LDY COUNT
    LDA a:_A_REG,Y
    CPY #3
    BNE RREG_ASSIGN
    LDA _S_REG
RREG_ASSIGN:
    TAY
    LDA #0
    JSR GIVAYF
    LDA INTFLG
    JSR QINTGR
RREG_NEXT_REGISTER:
    INC COUNT
    LDA COUNT
    CMP #4
    BCS RREG_DONE
    JSR CHRGOT
    BEQ RREG_DONE
    JSR CHRGET
    BNE RREG_NEXT_ITEM
RREG_DONE:
    RTS
RREG_TYPE_ERROR:
    JMP CHKERR

;; MID$ used as a statement: MID$(var$,start[,length]) = expression. Overwrites characters of the variable's string in
;; place with those of the expression; the count is the smaller of the given length and the expression's length.
;; ILLEGAL QUANTITY if the replaced part would run past the end of the variable's string (or the start is 0 and
;; something is to be copied). Reached through the address MIDWRK (MIDD2 - 1) that XEQMID pushes for the RTS dispatch.
MIDD2:
    JSR CHKOPN
    JSR PTRGET
    STA FORPNT
    STY FORPNT+1
    JSR CHKSTR
    JSR COMBYT
    DEX
    STX HULP
    CMP #')'
    BEQ MIDD2_DEFAULT_LENGTH
    JSR COMBYT
    .byte $2C
MIDD2_DEFAULT_LENGTH:
    LDX #$FF
    STX Z_P_TEMP_1
    JSR CHKCLS
    LDA #EQULTK
    JSR SYNCHR
    JSR FRMEVL
    JSR CHKSTR
    LDY #2
MIDD2_GET_DESCRIPTORS:
    LDA #FORPNT
    JSR INDSUB_RAM1
    STA a:STR1,Y
    JSR INDFMO
    STA a:STR2,Y
    DEY
    BPL MIDD2_GET_DESCRIPTORS
    SEC
    LDA STR2+1
    SBC HULP
    STA STR2+1
    BCS *+4
    DEC STR2+2
    LDA Z_P_TEMP_1
    CMP STR2
    BCC *+4
    LDA STR2
    TAX
    BEQ MIDD2_DONE
    CLC
    ADC HULP
    BCS MIDD2_RANGE_ERROR
    CMP STR1
    BCC *+4
    BNE MIDD2_RANGE_ERROR
    LDY HULP
MIDD2_COPY_LOOP:
    LDA #STR2+1
    JSR INDSUB_RAM1
    STA (STR1+1),Y
    INY
    DEX
    BNE MIDD2_COPY_LOOP
MIDD2_DONE:
    JMP FREFAC
MIDD2_RANGE_ERROR:
    JMP FCERR

;; The AUTO statement (direct mode only): AUTO [increment]. Stores the line number increment for automatic line
;; numbering in AUTINC (0 or no argument turns it off) and goes to READY.
AUTO:
    JSR ERRIND
    JSR LINGET
    LDA LINNUM
    STA AUTINC
    LDA LINNUM+1
    STA AUTINC+1
    JMP READY

;; The HELP statement: if an error has occurred in a program line, lists that line with the part from the error
;; position onward highlighted (HELPER bit 7 set during P1LINE); always ends with a carriage return.
HELP:
    LDX ERRNUM
    INX
    BEQ HELP_DONE
    LDA ERRLIN
    LDY ERRLIN+1
    STA LINNUM
    STY LINNUM+1
    JSR FNDLIN
    BCC HELP_DONE
    ROR HELPER
    JSR CRDO
    LDX LINNUM
    LDA LINNUM+1
    JSR P1LINE
    LSR HELPER
HELP_DONE:
    JMP CRDO

;; Called by P1LINE before each byte while HELPER bit 7 is set. Once the listing has passed the error position ERRTXT,
;; it prints reverse-on (40 columns) or underline-on (80 columns) once and clears HELPER. It only compares positions
;; in the same page as ERRTXT, so if ERRTXT is the last byte of a page the highlight is apparently never switched on.
;; In: Y = offset in the line, LOWTR = line address
HELPSB:
    LDX LOWTR+1
    TYA
    CLC
    ADC LOWTR
    BCC HELPSB_COMPARE
    INX
HELPSB_COMPARE:
    CPX ERRTXT+1
    BNE HELPSB_RTS
    CMP ERRTXT
    BCC HELPSB_RTS
    BEQ HELPSB_RTS
    LSR HELPER
    LDA #$12
    BIT _MODE
    BPL HELPSB_PRINT_ATTRIBUTE
    LDA #$02
HELPSB_PRINT_ATTRIBUTE:
    JMP OUTDO
HELPSB_RTS:
    RTS

;; The GOSUB statement: pushes a GOSUB entry (GOSUB_SUB), performs GOTO and continues at NEWSTT.
GOSUB:
    JSR GOSUB_SUB
    JSR CHRGOT
    JSR GOTO
    JMP NEWSTT

;; The GOTO statement (also GO TO and THEN line). Reads the line number (SYNTAX ERROR if there is none) and falls into
;; GOTO_1.
GOTO:
    JSR LINGET
    LDA ENDCHR
    BEQ NO_NUMBER_ERROR

;; Transfers control to the line in LINNUM: searches from the line after the current one when the target is further
;; on, otherwise from the start of the program; UNDEF'D STATEMENT if it does not exist. Used from direct mode it
;; switches to run mode (SETEXC). Also used by the interrupt (collision) dispatcher.
;; In: LINNUM = line number
GOTO_1:
    JSR REMN
    SEC
    LDA CURLIN
    SBC LINNUM
    LDA CURLIN+1
    SBC LINNUM+1
    BCS LUK4IT
    TYA
    SEC
    ADC TXTPTR
    LDX TXTPTR+1
    BCC LUKALL
    INX
    BCS LUKALL

;; Searches for the line in LINNUM from the start of the program and makes it the next line to execute (see GOTO_1).
;; Used by RESUME line and by TRAP handling.
;; In: LINNUM = line number
LUK4IT:
    LDA TXTTAB
    LDX TXTTAB+1
LUKALL:
    JSR FNDLNC
    BCC USERR
    LDA LOWTR
    SBC #1
    STA TXTPTR
    LDA LOWTR+1
    SBC #0
    STA TXTPTR+1
    BIT RUNMOD
    BPL SETEXC
    RTS

;; Reports UNDEF'D STATEMENT.
USERR:
    LDX #ERRUS
    JMP ERROR
NO_NUMBER_ERROR:
    JMP SNERR

;; Pushes a five-byte GOSUB entry on the runtime stack: the GOSUB token, CURLIN and TXTPTR. Also used by the interrupt
;; (collision) dispatcher.
GOSUB_SUB:
    LDA #LENGOS
    JSR GETSTK
    LDY #LENGOS-1
    LDA TXTPTR+1
    STA (TOS),Y
    DEY
    LDA TXTPTR
    STA (TOS),Y
    DEY
    LDA CURLIN+1
    STA (TOS),Y
    DEY
    LDA CURLIN
    STA (TOS),Y
    DEY
    LDA #GOSUTK
    STA (TOS),Y
    RTS

;; The GO statement: GO TO line is treated as GOTO; GO 64 asks 'ARE YOU SURE?' in direct mode and, if confirmed,
;; switches to C64 mode through the Kernal's GO64. Any other number is a SYNTAX ERROR.
;; Also: GO (M128)
GO_WITHOUT_TO:
    JSR CHRGET
    CMP #TOTK
    BNE GO_CHECK_64
    JSR CHRGET
    JMP GOTO
GO_CHECK_64:
    JSR GETBYT
    CPX #64
    BEQ GO_64_CONFIRM
    JMP SNERR
GO_64_CONFIRM:
    JSR ARE_YOU_SURE
    BNE GO_64_CANCELLED
    JSR PUT_IO_IN_MAP
    JMP _GO_64
GO_64_CANCELLED:
    RTS

;; The CONT statement: resumes a program halted by STOP, END or the STOP key, restoring TXTPTR and CURLIN from OLDTXT
;; and OLDLIN. CAN'T CONTINUE if nothing was saved; does nothing when used inside a running program.
;; In: zero = set if nothing follows CONT
CONT:
    BNE CONT_RTS
    BIT RUNMOD
    BMI CONT_RTS
    LDX #ERRCN
    LDY OLDTXT+1
    BNE CONT_RESTORE_POINTERS
    JMP ERROR
CONT_RESTORE_POINTERS:
    LDA OLDTXT
    STA TXTPTR
    STY TXTPTR+1
    LDA OLDLIN
    LDY OLDLIN+1
    STA CURLIN
    STY CURLIN+1

;; Switches to run mode: sets RUNMOD to $80, turns AUTO and the auto-insert mode off, resets the collision interrupt
;; flags and turns Kernal messages off (SETMSG with 0).
SETEXC:
    LDA #$80
    STA RUNMOD
    ASL
    STA AUTINC
    STA AUTINC+1
    STA INTVAL
    STA _AUTOINSERT
    LDX #2
SETEXC_CLEAR_TRIPS:
    STA INT_TRIP_FLAG,X
    DEX
    BPL SETEXC_CLEAR_TRIPS
    JMP _SETMSG
CONT_RTS:
    RTS

;; The RUN statement: RUN, RUN line, or RUN "file" [options]. A file name loads the program with DLOAD (RUNMOD = $40
;; tells it not to return to READY) and continues at RUN_A_PROGRAM; a line number clears the variables and starts
;; there; no argument clears and starts from the first line.
;; In: A = character after RUN, zero = set if none, carry = clear if a digit
RUN:
    BEQ RUN_10
    BCC RUN_20
    LDA #$40
    STA RUNMOD
    JSR DLOAD

;; Starts a program that is already in memory: run mode, clear variables, relink the lines, print a carriage return
;; and execute from the start. Also the target of the JRUN_A_PROGRAM jump table entry.
RUN_A_PROGRAM:
    JSR SETEXC
    JSR RUNC
    JSR LNKPRG
    JSR CRDO
    JMP NEWSTT
RUN_10:
    JSR SETEXC
    JMP RUNC
RUN_20:
    JSR CLEARC
    JSR CHRGOT
    JSR GOTO
    JSR SETEXC
    JMP NEWSTT

;; The RESTORE statement: RESTORE [line]. Points the DATA pointer at the start of the program or at the given line
;; (UNDEF'D STATEMENT if it does not exist).
;; Also: RESTORE (M128)
RESTOR:
    BEQ RESTORE_1
    JSR GETWRD
    STY LINNUM
    STA LINNUM+1
    JSR FNDLIN
    BCS RESTOR_FOUND_LINE
    JMP USERR
RESTOR_FOUND_LINE:
    LDA LOWTR
    LDY LOWTR+1
    BCS RESTORE_2

;; Sets DATPTR to the byte before the start of the program, so READ starts at the first DATA statement.
RESTORE_1:
    SEC
    LDA TXTTAB
    LDY TXTTAB+1
RESTORE_2:
    SBC #1
    BCS RESTORE_SET_DATPTR
    DEY
RESTORE_SET_DATPTR:
    STA DATPTR
    STY DATPTR+1
    RTS

;; The eight tokens after which RENUMBER expects line numbers: GOTO, RUN, GOSUB, THEN, RESTORE, RESUME, TRAP and ELSE.
;; GO TO and the line argument of COLLISION are recognized separately.
TESTWD:
    .byte GOTOTK,RUNTK,GOSUTK,THENTK,RESTTK,RESUTK,TRAPTK,ELSETK

;; The RENUMBER statement (direct mode only): RENUMBER [new[,[step][,old]]] with defaults 10, 10 and the first line.
;; ILLEGAL QUANTITY for a step of 0 or if the new numbers would overlap lines before old. Pass 1 checks that no line
;; would exceed 63999, pass 2 checks memory and unresolved references without changing anything, pass 3 rewrites the
;; line numbers inside statements and pass 4 renumbers the lines themselves; the program is then relinked through
;; NOTDEL.
;; Also: RENUMBER (M128)
RENUM:
    JSR ERRIND
    LDA #0
    LDX #10
    STX RENUM_TMP_1
    STA RENUM_TMP_1+1
    STX RENUM_TMP_2
    STA RENUM_TMP_2+1
    STA HIGHTR
    STA HIGHTR+1
    JSR CHRGOT
    BEQ REN_PASS_1
    JSR LINGET
    LDA ENDCHR
    BEQ RENUM_10
    LDA LINNUM
    LDX LINNUM+1
    STA RENUM_TMP_1
    STX RENUM_TMP_1+1
RENUM_10:
    JSR OPTWRD
    BCC RENUM_30
    STY RENUM_TMP_2
    STA RENUM_TMP_2+1
    ORA RENUM_TMP_2
    BNE RENUM_30
RENUM_20:
    JMP FCERR
RENUM_30:
    JSR OPTWRD
    BCC REN_PASS_1
    STY HIGHTR
    STY LINNUM
    STA HIGHTR+1
    STA LINNUM+1
    JSR FNDLIN
    LDA LOWTR
    LDX LOWTR+1
    STA HIGHDS
    STX HIGHDS+1
    LDA RENUM_TMP_1
    LDX RENUM_TMP_1+1
    STA LINNUM
    STX LINNUM+1
    JSR FNDLIN
    SEC
    LDA LOWTR
    SBC HIGHDS
    LDA LOWTR+1
    SBC HIGHDS+1
    BCC RENUM_20

;; RENUMBER pass 1: walks the lines to be renumbered adding the step, and reports LINE NUMBER TOO LARGE if a number
;; would wrap or exceed the limit. Only the high byte is compared with that of 63999, so numbers from 63744 to 63999
;; are rejected as well.
REN_PASS_1:
    JSR N1_RESET
    JSR CHARGT
    INY
    JSR INDTXT
    BEQ REN_PASS_2
R_PASS1_10:
    INY
    JSR INDTXT
    SEC
    SBC HIGHTR
    INY
    JSR INDTXT
    SBC HIGHTR+1
    BCS R_PASS1_20
    JSR SET_NEXT
    BNE R_PASS1_10
    BEQ REN_PASS_2
R_PASS1_20:
    JSR SET_NEXT
    BEQ REN_PASS_2
    JSR NEW_NUM
    BCS R_PASS1_30
    CMP #>63999
    BCC R_PASS1_20
R_PASS1_30:
    LDX #ERR_TOO_LARGE
    JMP ERROR

;; Moves TXTPTR to the next line through the current line's link, unless the link's high byte is zero.
;; Out: zero = set at the end of the program
SET_NEXT:
    LDY #$00
    JSR INDTXT
    TAX
    INY
    JSR INDTXT
    BEQ SET_END
    STX TXTPTR
    STA TXTPTR+1
SET_END:
    RTS

;; RENUMBER pass 2: runs IMBED_LINES with Z_P_TEMP_1 = 1, which only measures, keeping a simulated end of text in
;; FNDPNT.
REN_PASS_2:
    LDA #$01
    STA Z_P_TEMP_1
    LDA TEXT_TOP
    LDX TEXT_TOP+1
    STA FNDPNT
    STX FNDPNT+1
    JSR IMBED_LINES

;; RENUMBER pass 3: runs IMBED_LINES with Z_P_TEMP_1 = 0, which rewrites the line number references.
REN_PASS_3:
    DEC Z_P_TEMP_1
    JSR IMBED_LINES

;; RENUMBER pass 4: gives each line from the start line on its new number.
REN_PASS_4:
    JSR CHARGT_X2
    BEQ REN_EXIT
    JSR CHARGT
    STA LINNUM
    INY
    JSR INDTXT
    SEC
    SBC HIGHTR+1
    BCC R_PASS4_20
    BNE R_PASS4_10
    LDA LINNUM
    SBC HIGHTR
    BCC R_PASS4_20
R_PASS4_10:
    LDA FACHO
    STA (TXTPTR),Y
    DEY
    LDA FACHO+1
    STA (TXTPTR),Y
    JSR CHARGT
    JSR LINE_INC
    BEQ REN_PASS_4
R_PASS4_20:
    JSR CHARGT
    JSR SCAN_THRU
    BEQ REN_PASS_4
REN_EXIT:
    JMP NOTDEL

;; Scans the whole program for line number references (after the TESTWD tokens, GO TO, and COLLISION's line argument,
;; including the lists of ON ... GOTO), skipping strings. Each number is translated by FORM_LINE and then either
;; measured (P2CODE, pass 2) or written into the text (P3CODE, pass 3).
;; In: Z_P_TEMP_1 = 1 for pass 2, 0 for pass 3
IMBED_LINES:
    JSR STXTPT
NEXT_LINE:
    JSR CHARGT_X2
    BNE RENUM_LINE_HEADER
    JMP N1_RESET
RENUM_LINE_HEADER:
    JSR CHARGT
    STA FORPNT
    JSR CHARGT
    STA FORPNT+1
NEXT_CHAR:
    JSR CHARGT
CHK_QUOTE:
    CMP #'"'
    BNE NOT_QUOTE
RENUM_SKIP_STRING:
    JSR CHARGT
    BEQ NEXT_LINE
    CMP #'"'
    BNE RENUM_SKIP_STRING
    BEQ NEXT_CHAR
NOT_QUOTE:
    TAX
    BEQ NEXT_LINE
    BPL NEXT_CHAR
    LDX #8
RENUM_TOKEN_LOOP:
    CMP TESTWD-1,X
    BEQ ILINE_10
    DEX
    BNE RENUM_TOKEN_LOOP
    CMP #GOTK
    BNE CHK_ESCAPE
HOP_1:
    JSR CHRGET
    BEQ NEXT_LINE
    CMP #TOTK
    BEQ ILINE_10
    BNE NEXT_CHAR
CHK_ESCAPE:
    CMP #ESC_CMD_TK
    BNE NEXT_CHAR
    JSR CHRGET
    BEQ HOP_1
    CMP #COLLISION_TK
    BNE NEXT_CHAR
RENUM_SKIP_COLLISION_ARG:
    JSR CHRGET
    BEQ HOP_1
    CMP #','
    BNE RENUM_SKIP_COLLISION_ARG

;; Handles one line number reference for IMBED_LINES. In -04 pass 2 goes through P2CODE_PATCH, which re-reads the
;; current character after P2CODE. In -02 P2CODE was called directly, so when the new number had more digits than the
;; old one it came back with A = 0, and the rest of that line (for example further numbers of an ON ... GOTO list) was
;; skipped, making the out-of-memory check unreliable (release note 5).
ILINE_10:
    LDA TXTPTR
    STA OLDLIN
    LDA TXTPTR+1
    STA OLDLIN+1
    JSR CHRGET
    BCS CHK_QUOTE
    JSR LINGET
    JSR FORM_LINE
    LDA OLDLIN
    STA TXTPTR
    LDA OLDLIN+1
    STA TXTPTR+1
    JSR CHRGET
    LDA TXTPTR
    BNE ILINE_15
    DEC TXTPTR+1
ILINE_15:
    DEC TXTPTR
    LDX #$FF
    LDA Z_P_TEMP_1
    BEQ P3CODE
.if REVISION = 2
    JSR P2CODE
.else
    JSR P2CODE_PATCH
.endif

;; After a reference: a ',' means another line number follows (ON ... GOTO lists); otherwise scanning continues.
;; In: A = character after the number
ILINE_20:
    CMP #','
    BEQ ILINE_10
    BNE CHK_QUOTE

;; RENUMBER pass 2 for one reference: compares the new number's digits in FBUFFR with the old ones in the text and
;; moves the simulated end of text in FNDPNT up or down accordingly, reporting OUT OF MEMORY if it would pass
;; MAX_MEM_0.
;; In: X = $FF, TXTPTR = byte before the old number
;; Out: A = character after the old number, except when the new number is longer, where A = 0
P2CODE:
    INX
    LDA FBUFFR+1,X
    BEQ P2CD30
    JSR CHRGET
    BCC P2CODE
P2CD10:
    INC FNDPNT
    BNE P2CD20
    INC FNDPNT+1
P2CD20:
    SEC
    LDA FNDPNT
    SBC MAX_MEM_0
    LDA FNDPNT+1
    SBC MAX_MEM_0+1
    BCS P2CD60
    INX
    LDA FBUFFR+1,X
    BNE P2CD10
    RTS
P2CD30:
    JSR CHRGET
    BCS P2CD50
    LDA FNDPNT
    BNE P2CD40
    DEC FNDPNT+1
P2CD40:
    DEC FNDPNT
    BCC P2CD30
P2CD50:
    RTS
P2CD60:
    JMP OMERR

;; RENUMBER pass 3 for one reference: writes the new number's digits over the old ones, opening up the text one byte
;; at a time when the new number is longer and closing it when shorter, adjusting TEXT_TOP.
P3CODE:
    INX
P3CD10:
    LDA FBUFFR+1,X
    BEQ P3CD30
    PHA
    JSR CHARGT
    CMP #':'
    BCS P3CD15
    CMP #' '
    BEQ P3CD15
    SEC
    SBC #'0'
    SEC
    SBC #$D0
    BCC P3CD20
P3CD15:
    JSR MOVE_INIT
    INC ARGMO
    JSR MOVEUP_20
    INC TEXT_TOP
    BNE P3CD20
    INC TEXT_TOP+1
P3CD20:
    PLA
    LDY #0
    STA (TXTPTR),Y
    INX
    BNE P3CD10
P3CD30:
    JSR CHRGET
    BCS ILINE_20
P3CD40:
    JSR MOVE_INIT
    DEC ARGMO
    JSR MOVEDOWN_10
    LDA TEXT_TOP
    BNE P3CD40_DEC_LOW
    DEC TEXT_TOP+1
P3CD40_DEC_LOW:
    DEC TEXT_TOP
    JSR CHRGOT
    BCC P3CD40
    JMP ILINE_20

;; Finds the new number for the line referenced in LINNUM and formats it as text with FOUT (digits at FBUFFR+1). A
;; line before the renumber start keeps its number. If the line does not exist, reports UNRESOLVED REFERENCE in the
;; line that contains the reference (FORPNT).
;; In: LINNUM = referenced line, FORPNT = number of the line being scanned
FORM_LINE:
    JSR N1_RESET
FIND_IT:
    JSR CHARGT_X2
    BNE FIND_IT_CHECK_LINE
    LDX #ERR_REF
    LDA FORPNT
    STA CURLIN
    LDA FORPNT+1
    STA CURLIN+1
    JMP ERROR
FIND_IT_CHECK_LINE:
    JSR CHARGT
    STA HIGHDS
    CMP LINNUM
    BNE FIND_IT_SKIP_HIGH
    JSR CHARGT
    STA HIGHDS+1
    CMP LINNUM+1
    BNE FIND_IT_NEXT_LINE
    SEC
    SBC HIGHTR+1
    BCC FIND_IT_KEEP_NUMBER
    BNE FIND_IT_FORMAT
    LDA LINNUM
    SBC HIGHTR
    BCS FIND_IT_FORMAT
FIND_IT_KEEP_NUMBER:
    LDA LINNUM
    STA FACHO+1
    LDA LINNUM+1
    STA FACHO
FIND_IT_FORMAT:
    LDX #$90
    SEC
    JSR FLOATC
    JMP FOUT
FIND_IT_SKIP_HIGH:
    JSR CHARGT
    STA HIGHDS+1
FIND_IT_NEXT_LINE:
    JSR LINE_ADD
    BEQ FIND_IT

;; Loads the first new line number into FACHO (high byte first) and points TXTPTR before the start of the program.
N1_RESET:
    LDA RENUM_TMP_1
    STA FACHO+1
    LDA RENUM_TMP_1+1
    STA FACHO
    JMP STXTPT

;; Advances the simulated new line number by the step if the line just passed (HIGHDS) is at or after the renumber
;; start, then skips to the end of the line.
LINE_ADD:
    LDA HIGHDS
    SEC
    SBC HIGHTR
    LDA HIGHDS+1
    SBC HIGHTR+1
    BCC SCAN_THRU

;; Adds the step to the new line number in FACHO and skips to the end of the line.
LINE_INC:
    JSR NEW_NUM

;; Advances TXTPTR to the zero byte that ends the current line.
;; Out: A = 0, Y = 0, zero = set
SCAN_THRU:
    JSR CHARGT
    BNE SCAN_THRU
    RTS

;; Adds the RENUMBER step to the new line number in FACHO (high byte) / FACHO+1 (low byte).
;; Out: A = new high byte, carry = set if the number wrapped past 65535
NEW_NUM:
    LDA FACHO+1
    CLC
    ADC RENUM_TMP_2
    STA FACHO+1
    LDA FACHO
    ADC RENUM_TMP_2+1
    STA FACHO
    RTS

;; Advances TXTPTR by two bytes and returns the second (see CHARGT).
CHARGT_X2:
    JSR CHARGT

;; Advances TXTPTR by one and reads the byte there from bank 0, without skipping spaces like CHRGET.
;; Out: A = byte, Y = 0, zero = set if the byte is zero
CHARGT:
    LDY #0
    INC TXTPTR
    BNE CHARGT_FETCH
    INC TXTPTR+1
CHARGT_FETCH:
    JMP INDTXT

;; Sets up the RENUMBER text moves: INDEX1 = TXTPTR, INDEX2 = TEXT_TOP, COUNT = ARGMO = 0.
;; Out: Y = 0
MOVE_INIT:
    LDA TXTPTR
    STA INDEX1
    LDA TXTPTR+1
    STA INDEX1+1
    LDA TEXT_TOP
    STA INDEX2
    LDA TEXT_TOP+1
    STA INDEX2+1
    LDY #0
    STY COUNT
    STY ARGMO
    RTS
MOVEDOWN:
    INC INDEX1
    BNE MOVEDOWN_10
    INC INDEX1+1

;; Closes up the program text by one byte at TXTPTR: moves every byte above it down by one until INDEX1 reaches
;; INDEX2.
;; In: COUNT = 0, ARGMO = $FF (set up by MOVE_INIT and a DEC)
MOVEDOWN_10:
    LDY COUNT
    INY
    JSR INDIN1
    LDY ARGMO
    INY
    STA (INDEX1),Y
    JSR COMPARE
    BNE MOVEDOWN
    RTS
MOVEUP:
    LDA INDEX2
    BNE MOVEUP_10
    DEC INDEX2+1
MOVEUP_10:
    DEC INDEX2

;; Opens a one-byte gap in the program text: moves the bytes from INDEX2 down to TXTPTR up by one, working downward
;; from the end of text.
;; In: COUNT = 0, ARGMO = 1 (set up by MOVE_INIT and an INC)
MOVEUP_20:
    LDY COUNT
    JSR INDIN2
    LDY ARGMO
    STA (INDEX2),Y
    JSR COMPARE
    BNE MOVEUP
    RTS

;; Compares INDEX1 with INDEX2.
;; Out: zero = set if equal
COMPARE:
    LDA INDEX1
    CMP INDEX2
    BNE COMPARE_DONE
    LDA INDEX1+1
    CMP INDEX2+1
COMPARE_DONE:
    RTS

;; The FOR statement: FOR var = start TO limit [STEP step]. Assigns the start value with LET, reuses an existing FOR
;; entry for the same variable or allocates a new 18-byte one, and stores in it the variable's address, the step and
;; its sign, the limit, the current line number and the text position after the statement.
FOR:
    LDA #$80
    STA SUBFLG
    JSR LET
    LDA #FORTK
    JSR SEARCH
    BEQ FOR010
    LDA #LENFOR
    JSR GETSTK
    JSR MOVTOS
FOR010:
    JSR MOVFND
    JSR DATAN
    TYA
    LDY #LENFOR-1
    CLC
    ADC TXTPTR
    STA (TOS),Y
    LDA TXTPTR+1
    ADC #0
    DEY
    STA (TOS),Y
    LDA CURLIN+1
    DEY
    STA (TOS),Y
    LDA CURLIN
    DEY
    STA (TOS),Y
    LDA #TOTK
    JSR SYNCHR
    JSR CHKNUM
    JSR FRMNUM
    LDA FACSGN
    ORA #$7F
    AND FACHO
    STA FACHO
    LDX #4
    LDY #LENFOR-5
FOR020:
    LDA FACEXP,X
    STA (TOS),Y
    DEX
    DEY
    BPL FOR020
    LDA #<FONE
    LDY #>FONE
    JSR MOVFM
    JSR CHRGOT
    CMP #STEPTK
    BNE FOR030
    JSR CHRGET
    JSR FRMNUM
FOR030:
    JSR SIGN
    PHA
    JSR ROUND
    PLA
    LDY #LENFOR-10
    LDX #5
FOR040:
    STA (TOS),Y
    LDA FACEXP-1,X
    DEY
    DEX
    BPL FOR040
    LDA FORPNT+1
    STA (TOS),Y
    LDA FORPNT
    DEY
    STA (TOS),Y
    LDA #FORTK
    DEY
    STA (TOS),Y
    RTS

;; DELETE with no range: SYNTAX ERROR.
NRANGE:
    JMP SNERR

;; The DELETE statement (direct mode only): DELETE [first][-[last]]. Removes the lines in the range by moving the rest
;; of the program down, then relinks and sets TEXT_TOP (NOTDEL).
DELETE:
    JSR ERRIND
    JSR CHRGOT
    BEQ NRANGE
    JSR RANGE
    LDA LOWTR
    LDX LOWTR+1
    STA INDEX2
    STX INDEX2+1
    JSR FNDLIN
    BCC DEL300
    LDY #1
    JSR INDLOW
    DEY
    TAX
    BNE NOTEOS
    JSR INDLOW
    BEQ DEL300
NOTEOS:
    JSR INDLOW
    STA LOWTR
    STX LOWTR+1
DEL300:
    LDA INDEX2
    SEC
    SBC LOWTR
    TAX
    LDA INDEX2+1
    SBC LOWTR+1
    TAY
    BCS NOTDEL
    TXA
    CLC
    ADC TEXT_TOP
    STA TEXT_TOP
    TYA
    ADC TEXT_TOP+1
    STA TEXT_TOP+1
    LDY #0

;; DELETE's move loop. In -04 it copies byte by byte and stops at TEXT_TOP (the test is in DELETE_PATCH). In -02 it
;; copied whole pages until it passed TEXT_TOP's page, so deleting near the top of bank 0 could write into the MMU
;; registers (release note 6).
DEL500:
    JSR INDLOW
    STA (INDEX2),Y
.if REVISION = 2
    INY
    BNE DEL500
    INC LOWTR+1
    INC INDEX2+1
    LDA TEXT_TOP+1
    CMP INDEX2+1
    BCS DEL500
.else
    INC LOWTR
    BNE DEL500_CHECK_END
    INC LOWTR+1
DEL500_CHECK_END:
    JSR DELETE_PATCH
    BCC DEL500
    NOP
    NOP
    NOP
.endif

;; Relinks the program and sets TEXT_TOP to just past the final link. In -04 it returns, so a direct-mode line can go
;; on after DELETE or RENUMBER; in -02 it jumped to READY instead (release note 6).
NOTDEL:
    JSR LNKPRG
    LDA INDEX1
    LDX INDEX1+1
    CLC
    ADC #2
    STA TEXT_TOP
    BCC NOT500
    INX
NOT500:
    STX TEXT_TOP+1
.if REVISION = 2
    JMP READY
.else
    RTS
    .byte $00,$00
.endif

;; Parses a line range for LIST and DELETE: [first][-[last]]. A range that starts with '-' must have something after
;; the '-'. Leaves LOWTR at the first line to process and LINNUM at the last line number ($FFFF if open-ended; equal
;; to the first if only one number is given). SYNTAX ERROR for anything else. In -02 a first character that was
;; neither a digit nor '-' was passed on to LINGET with carry clear (left by the compare with the minus token), so it
;; was taken as a digit: LIST A listed a made-up line number instead of reporting an error (release note 1).
;; In: A = current character, zero = set at end of statement, carry = clear for a digit
;; Out: LOWTR = address of the first line, LINNUM = last line number
RANGE:
    BEQ RANGE_GET_FIRST
    BCC RANGE_GET_FIRST
    CMP #MINUTK
.if REVISION = 2
    BNE RANGE_GET_FIRST
.else
    BNE RNGERR
.endif
    LDY #1
    JSR INDTXT
    BEQ RNGERR
    CMP #':'
    BEQ RNGERR
    SEC
RANGE_GET_FIRST:
    JSR LINGET
    JSR FNDLIN
    JSR CHRGOT
    BEQ RANGE_CHECK_LAST
    CMP #MINUTK
    BNE RNGERR
    JSR CHRGET
    JSR LINGET
    BNE RNGERR
RANGE_CHECK_LAST:
    LDA ENDCHR
    BNE RNGRTS
    LDA #$FF
    STA LINNUM
    STA LINNUM+1
RNGRTS:
    RTS
RNGERR:
    JMP SNERR

;; The PUDEF statement: PUDEF string. Copies 1 to 4 characters into PUCHRS, replacing PRINT USING's fill, comma,
;; decimal point and money characters in that order; ILLEGAL QUANTITY for an empty or longer string.
;; Also: PUDEF (M128)
PUCTRL:
    JSR FRMSTR
    TAY
    DEY
    CPY #4
    BCC PUCTRL_COPY_LOOP
    JMP FCERR
PUCTRL_COPY_LOOP:
    JSR INDIN1_RAM1
    STA SW_ROM_RAM0
    STA PUCHRS,Y
    DEY
    BPL PUCTRL_COPY_LOOP
    RTS

;; The TRAP statement (not in direct mode): TRAP [line]. Sets the line to go to on an error, or turns error trapping
;; off when no line is given (TRAPNO+1 = $FF).
TRAP:
    JSR ERRDIR
    JSR CHRGOT
    BEQ TRAP_OFF
    JSR GETWRD
    STY TRAPNO
    .byte $2C
TRAP_OFF:
    LDA #$FF
    STA TRAPNO+1
    RTS

;; The RESUME statement (not in direct mode): RESUME, RESUME NEXT or RESUME line. Continues after a trapped error: at
;; the statement that failed, at the statement after it, or at the given line. CAN'T RESUME if no error is pending.
;; Error trapping is turned back on.
RESUME:
    JSR ERRDIR
    LDX ERRLIN+1
    INX
    BEQ RESCNT
    JSR CHRGOT
    BEQ RESSWP
    BCC RESNUM
    CMP #NEXTTK
    BNE RESSNR
    JSR RESSWP
    LDY #0
    JSR INDTXT
    BNE RESUME_SKIP_STATEMENT
    INY
    JSR INDTXT
    BNE RESUME_NEXT_LINE
    INY
    JSR INDTXT
    BNE RESUME_NEXT_LINE
    JMP READY
RESUME_NEXT_LINE:
    LDY #3
    JSR INDTXT
    STA CURLIN
    INY
    JSR INDTXT
    STA CURLIN+1
    TYA
    CLC
    ADC TXTPTR
    STA TXTPTR
    BCC RESUME_SKIP_STATEMENT
    INC TXTPTR+1
RESUME_SKIP_STATEMENT:
    JSR CHRGET
    JMP DATA
RESNUM:
    JSR GETWRD
    STA LINNUM+1
    JSR RESEND
    JMP LUK4IT

;; Makes the failed statement current again (CURLIN = ERRLIN, TXTPTR = ERRTXT) and falls into RESEND.
RESSWP:
    LDX #1
RESSWP_LOOP:
    LDA ERRLIN,X
    STA CURLIN,X
    LDA ERRTXT,X
    STA TXTPTR,X
    DEX
    BPL RESSWP_LOOP

;; Clears the pending error (ERRNUM and ERRLIN = $FF) and turns the trap back on from TMPTRP.
RESEND:
    LDX #$FF
    STX ERRNUM
    STX ERRLIN
    STX ERRLIN+1
    LDX TMPTRP
    STX TRAPNO+1
    RTS
RESSNR:
    JMP SNERR

;; Reports CAN'T RESUME.
RESCNT:
    LDX #ERRCR
    JMP ERROR

;; The DO statement: DO [WHILE expr | UNTIL expr]. Saves the statement's position in TMPTXT/TMPLIN. If there is no
;; condition or it allows the loop to run, a five-byte DO entry (DO token, line number, text position) is pushed on
;; the runtime stack; otherwise execution skips past the matching LOOP (DONO). LOOP jumps back here to test the
;; condition again.
DO:
    LDY #1
DO_SAVE_POSITION:
    LDA a:TXTPTR,Y
    STA TMPTXT,Y
    LDA a:CURLIN,Y
    STA TMPLIN,Y
    DEY
    BPL DO_SAVE_POSITION
    JSR CHRGOT
    BEQ DOYES
    CMP #UNTLTK
    BEQ DO10
    CMP #WHILTK
    BNE SNRJMP
    JSR FRMJMP
    LDA FACEXP
    BNE DOYES

;; Skips a DO loop that is not to be run: scans for the matching LOOP and continues after its statement.
DONO:
    JSR CHRGOT
    JMP FND010
DO10:
    JSR FRMJMP
    LDA FACEXP
    BNE DONO
DOYES:
    LDA #5
    JSR GETSTK
    STA SW_ROM_RAM0
    LDY #4
    LDA TMPTXT+1
    STA (TOS),Y
    DEY
    LDA TMPTXT
    STA (TOS),Y
    DEY
    LDA TMPLIN+1
    STA (TOS),Y
    DEY
    LDA TMPLIN
    STA (TOS),Y
    DEY
    LDA #DOTK
    STA (TOS),Y
    RTS

;; The EXIT statement: removes the innermost DO entry (LOOP WITHOUT DO if none) and continues after the matching LOOP.
EXIT:
    JSR POPDGO
    JSR CHRGOT
    BEQ FND010
SNRJMP:
    JMP SNERR

;; Scans forward for the LOOP that matches the current DO, skipping strings and nested DO ... LOOP blocks. In program
;; mode the scan continues across lines; reaching the end of the program, or the end of the line in direct mode, gives
;; LOOP NOT FOUND in the line of the last DO (TMPLIN). REM and DATA text is not skipped (FIND_BEND skips REM), so a
;; stray byte equal to the DO or LOOP token there might confuse it (not verified).
FNDEND:
    JSR CHRGET

;; FNDEND's test of the current character; entry used by DONO and EXIT with the character already in A.
;; In: A = current character, zero = set at end of statement
FND010:
    BEQ FND50
    CMP #LOOPTK
    BEQ FND60
    CMP #'"'
    BEQ FND40
    CMP #DOTK
    BNE FNDEND
    JSR FNDEND
    JMP DONO
FND40:
    JSR UN_QUOTE
    BNE FNDEND
FND50:
    CMP #':'
    BEQ FNDEND
    BIT RUNMOD
    BPL FNDERR
    LDY #2
    JSR INDTXT
    BEQ FNDERR
    INY
    JSR INDTXT
    STA CURLIN
    INY
    JSR INDTXT
    STA CURLIN+1
    TYA
    CLC
    ADC TXTPTR
    STA TXTPTR
    BCC FNDEND
    INC TXTPTR+1
    BNE FNDEND
FND60:
    JMP DATA

;; The LOOP statement: LOOP [WHILE expr | UNTIL expr]. When the loop is to repeat, the DO entry is popped and control
;; goes back to the DO statement, which tests its own condition again and pushes a new entry; otherwise the entry is
;; popped and execution continues after LOOP.
;; In: A = character after LOOP, zero = set if none
LOOP:
    BEQ POPNGO
    CMP #WHILTK
    BEQ LOOP10
    CMP #UNTLTK
    BNE SNRJMP
    JSR FRMJMP
    LDA FACEXP
    BEQ POPNGO

;; Finds the innermost DO entry on the runtime stack (LOOP WITHOUT DO if none) and pops it.
;; Out: FNDPNT = the popped entry, Y = 5
POPDGO:
    LDA #DOTK
    JSR SEARCH
    BNE POPERR
    JSR MOVFND
    LDY #5
    JMP RLSSTK
FNDERR:
    LDA TMPLIN
    LDX TMPLIN+1
    STA CURLIN
    STX CURLIN+1
    LDX #ERRLNF
    .byte $2C
POPERR:
    LDX #ERRLWD
    JMP ERROR
LOOP10:
    JSR FRMJMP
    BEQ POPDGO
POPNGO:
    JSR POPDGO
    DEY
    LDA (FNDPNT),Y
    STA TXTPTR+1
    DEY
    LDA (FNDPNT),Y
    STA TXTPTR
    DEY
    LDA (FNDPNT),Y
    JSR RETPAT
    LDA (FNDPNT),Y
    STA CURLIN
    JMP DO

;; Skips the WHILE or UNTIL token with CHRGET and evaluates the condition with FRMEVL.
;; Out: FAC1 = value, A = FACEXP, zero = set if the value is zero
FRMJMP:
    JSR CHRGET
    JMP FRMEVL

;; KEY n, string: assigns the string to function key 1 to 8 through the Kernal's DOAKEY (ILLEGAL QUANTITY for another
;; key number, OUT OF MEMORY if the key buffer is full).
CHGKEY:
    JSR GETBYT
    DEX
    CPX #8
    BCC CHGKEY_GET_STRING
    JMP FCERR
CHGKEY_GET_STRING:
    STX Z_P_TEMP_1
    JSR CHKCOM
    JSR FRMSTR
    TAY
    LDA #1
    STA INDEX+2
    LDA #INDEX
    LDX Z_P_TEMP_1
    INX
    JSR PUT_IO_IN_MAP
    JSR _DOAKEY
    BCS CHGKEY_NO_ROOM
    RTS
CHGKEY_NO_ROOM:
    JMP OMERR

;; The KEY statement. Without arguments lists the definitions of all eight function keys as KEY n,"..." lines, showing
;; carriage return, shifted return, quote and escape as CHR$(n). KEY ON and KEY OFF give UNIMPLEMENTED COMMAND;
;; anything else defines a key (CHGKEY).
;; In: A = character after KEY, zero = set if none
KEY:
    BEQ KEY_LIST_ALL
    CMP #ONTK
    BEQ KEY_ON_OFF
    CMP #ESC_CMD_TK
    BNE CHGKEY
    JSR CHRGET
    CMP #OFF_TK
    BEQ KEY_ON_OFF
    JMP SNERR
KEY_ON_OFF:
    JMP BAD_COMMAND
KEY_LIST_ALL:
    LDX #0
    LDY #0
LSTKY1:
    INX
    LDA _PKY_LENGTHS-1,X
    BEQ LSTEST
    STA KEYSIZ
    STX Z_P_TEMP_1
    LDX #5
LSTKY1_PREAMBLE_LOOP:
    LDA PREAMB,X
    DEX
    BNE LSTKY1_PRINT_PREAMBLE
    ORA Z_P_TEMP_1
LSTKY1_PRINT_PREAMBLE:
    JSR K_BSOUT
    TXA
    BPL LSTKY1_PREAMBLE_LOOP
    LDX #7
LSLOOP:
    LDA _PKY_BUFFER,Y
    INY
    PHA
    STX SYNTMP
    LDX #4
LSLOOP_CHECK_SPECIAL:
    CMP KEYCHR-1,X
    BEQ LIST_SPECIAL
    DEX
    BNE LSLOOP_CHECK_SPECIAL
    LDX SYNTMP
    CPX #8
    BCC LSLOOP_OPEN_QUOTE
    BNE LSLOOP_PRINT_CHAR
    LDA #'+'
    JSR K_BSOUT
LSLOOP_OPEN_QUOTE:
    LDA #'"'
    JSR K_BSOUT
LSLOOP_PRINT_CHAR:
    PLA
    JSR K_BSOUT
    LDX #9
LSTND:
    DEC KEYSIZ
    BNE LSLOOP
    CPX #9
    BCC LSTND_END_KEY
    LDA #'"'
    JSR K_BSOUT
LSTND_END_KEY:
    LDA #$8D
    JSR K_BSOUT
    LDX Z_P_TEMP_1
LSTEST:
    CPX #8
    BNE LSTKY1
    RTS
LIST_SPECIAL:
    LDX SYNTMP
LIST_SPECIAL_PREFIX:
    LDA KEYDAT-3,X
    JSR K_BSOUT
    DEX
    CPX #3
    BCS LIST_SPECIAL_PREFIX
    PLA
    JSR PRTDEC
    LDA #')'
    JSR K_BSOUT
    LDX #8
    BNE LSTND

;; The text '"+CHR$(' stored backward. The KEY listing prints it from index 4, 5 or 6 down to 0, giving CHR$(, +CHR$(
;; or "+CHR$( in front of a special character's code, depending on whether it starts the definition, follows another
;; special character or follows quoted text.
KEYDAT:
    .byte $28,$24,$52,$48,$43,$2B,$22

;; The four characters that the KEY listing shows as CHR$(n): carriage return, shifted return, quote and escape.
KEYCHR:
    .byte CR,$8D,$22,$1B
